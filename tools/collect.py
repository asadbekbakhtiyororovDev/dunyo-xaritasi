"""Rasmiy manbalardan ma'lumot yig'adi. Natija: out/ papkasi (data tarmog'iga yuboriladi).
Fayl nomi = ilova so'raydigan URL'ning md5 qiymati, shuning uchun ilova avval shu yerdan o'qiydi."""
import datetime, glob, hashlib, json, os, subprocess, sys, time, urllib.parse, urllib.request

OUT = "out"
WB = "https://api.worldbank.org/v2/"
CT = "https://comtradeapi.un.org/public/v1/preview/C/A/HS?"
CTQ = "partner2Code=0&motCode=0&customsCode=C00&"
PW = "https://services9.arcgis.com/weJ1QsnbMYJlCHdG/arcgis/rest/services/"
Y = datetime.date.today().year
YEARS = [Y - 2, Y - 3, Y - 4]
CODES = ["NY.GDP.MKTP.CD", "GC.REV.XGRT.GD.ZS", "GC.TAX.TOTL.GD.ZS", "GC.XPN.TOTL.GD.ZS", "GC.DOD.TOTL.GD.ZS",
         "GC.TAX.YPKG.RV.ZS", "GC.TAX.GSRV.RV.ZS", "GC.TAX.INTT.RV.ZS",
         "GC.XPN.COMP.ZS", "GC.XPN.GSRV.ZS", "GC.XPN.TRFT.ZS", "GC.XPN.INTP.ZS"]
PRIORITY = ["UZB", "KAZ", "KGZ", "TJK", "TKM", "RUS", "CHN", "USA", "TUR", "KOR", "DEU", "IND"]
DEADLINE = time.time() + 270 * 60
status = {"collected": datetime.date.today().isoformat(), "ok": {}, "errors": {}}


def get(url, kind, tries=3):
    for i in range(tries):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "dunyo-xaritasi"})
            with urllib.request.urlopen(req, timeout=60) as r:
                data = json.loads(r.read().decode("utf-8-sig"))
            status["ok"][kind] = status["ok"].get(kind, 0) + 1
            return data
        except Exception as e:  # xato jurnalga yoziladi, eski fayl saqlanib qoladi
            err = str(e)[:150]
            if i < tries - 1:
                time.sleep(20 if "429" in err else 5)
    errs = status["errors"].setdefault(kind, [0, ""])
    errs[0] += 1
    errs[1] = err
    return None


def save(name, data):
    with open(os.path.join(OUT, name), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))


def keep(url, data):
    save(hashlib.md5(url.encode()).hexdigest() + ".json", data)


def publish(stage):
    status["stage"] = stage
    save("meta.json", status)
    if os.environ.get("PUBLISH"):
        cmd = f"cd {OUT} && git add -A && git commit -qm 'data: {stage}' ; git push -q origin HEAD:data"
        subprocess.run(cmd, shell=True)
    print(stage, json.dumps(status["ok"]), json.dumps(status["errors"]), flush=True)


def countries():
    rows = []
    for f in sorted(glob.glob("countries_*.json")):
        rows += json.load(open(f, encoding="utf-8"))
    rows.sort(key=lambda c: PRIORITY.index(c["iso"]) if c["iso"] in PRIORITY else 99)
    return rows


def arcgis(service, params):
    params = dict(params, f="json")
    return get(PW + service + "/FeatureServer/0/query?" + urllib.parse.urlencode(params), "portwatch")


def arcgis_all(service, params):
    rows, offset = [], 0
    while True:
        d = arcgis(service, dict(params, resultOffset=offset, resultRecordCount=1000))
        if not d or "features" not in d:
            if d:
                status["errors"]["portwatch_query"] = [1, json.dumps(d)[:200]]
            return rows
        rows += [x["attributes"] for x in d["features"]]
        if not d.get("exceededTransferLimit") or not d["features"]:
            return rows
        offset += len(d["features"])


def day(v):
    if isinstance(v, (int, float)):
        return datetime.datetime.fromtimestamp(v / 1000, datetime.timezone.utc).date().isoformat()
    return str(v)[:10]


def portwatch():
    since = (datetime.date.today() - datetime.timedelta(days=75)).isoformat()
    where = f"date >= DATE '{since}'"
    result = {"countries": {}, "chokepoints": []}
    stats = [{"statisticType": "sum", "onStatisticField": f, "outStatisticFieldName": f + "_sum"} for f in ("import", "export")]
    rows = arcgis_all("Daily_Trade_Data", {"where": where, "groupByFieldsForStatistics": "ISO3,date",
                                           "outStatistics": json.dumps(stats), "orderByFields": "ISO3,date"})
    for r in rows:
        r = {k.lower(): v for k, v in r.items()}
        result["countries"].setdefault(r["iso3"], []).append([day(r["date"]), r.get("import_sum") or 0, r.get("export_sum") or 0])
    places = {}
    for r in arcgis_all("PortWatch_chokepoints_database", {"where": "1=1", "outFields": "*", "returnGeometry": "false"}):
        r = {k.lower(): v for k, v in r.items()}
        places[r.get("portid")] = (r.get("lon"), r.get("lat"))
    series = {}
    for r in arcgis_all("Daily_Chokepoints_Data", {"where": where, "outFields": "date,portid,portname,n_total", "orderByFields": "date"}):
        r = {k.lower(): v for k, v in r.items()}
        s = series.setdefault(r["portid"], {"name": r["portname"], "days": []})
        s["days"].append([day(r["date"]), r["n_total"]])
    for pid, s in series.items():
        s["lon"], s["lat"] = places.get(pid, (None, None))
        result["chokepoints"].append(s)
    status["portwatch_size"] = [len(result["countries"]), len(result["chokepoints"])]
    if result["countries"] or result["chokepoints"]:
        save("portwatch.json", result)


def world_bank(rows):
    for c in rows:
        url = WB + "country/%s/indicator/%s?source=2&format=json&per_page=1000&date=2015:2026" % (c["iso"], ";".join(CODES))
        d = get(url, "worldbank")
        if isinstance(d, list) and len(d) > 1 and d[1]:
            keep(url, d)
        url = WB + "sources/6/country/%s/series/DT.DOD.DPPG.CD/counterpart-area/all/time/all?format=json&per_page=20000" % c["iso"]
        d = get(url, "debt", tries=1)
        if isinstance(d, dict) and d.get("source", {}).get("data"):
            # faqat so'nggi 2 yil va musbat qiymatlar (fayl kichik bo'lsin)
            data = [r for r in d["source"]["data"] if r.get("value")]
            year = lambda r: next(v["value"] for v in r["variable"] if v["concept"] == "Time")
            last = sorted({year(r) for r in data})[-2:]
            d["source"]["data"] = [r for r in data if year(r) in last]
            keep(url, d)


def comtrade_one(url):
    time.sleep(1.5)
    d = get(url, "comtrade", tries=4)
    if d and d.get("data"):
        slim = ("partnerCode", "reporterCode", "cmdCode", "primaryValue")
        keep(url, {"data": [{k: r.get(k) for k in slim} for r in d["data"]]})
        return True
    return False


def comtrade(rows):
    failed = 0
    for n, c in enumerate(rows):
        if c["n"] <= 0:
            continue
        for q in ["flowCode=X&cmdCode=TOTAL", "flowCode=X&cmdCode=AG2&partnerCode=0",
                  "flowCode=M&cmdCode=TOTAL", "flowCode=M&cmdCode=AG2&partnerCode=0"]:
            # ilova yillarni shu tartibda so'raydi: bo'sh javob ham saqlanadi
            for year in [Y - 2, Y - 3, Y - 4]:
                url = CT + "reporterCode=%d&period=%d&%s%s" % (c["n"], year, CTQ, q)
                before = status["errors"].get("comtrade", [0])[0]
                if comtrade_one(url):
                    failed = 0
                    break
                if status["errors"].get("comtrade", [0])[0] > before:
                    failed += 1
                    break
                keep(url, {"data": []})
        if n in (len(PRIORITY), 60, 120):
            publish("comtrade %d" % n)
        if failed > 15 or time.time() > DEADLINE:
            status["stopped"] = "comtrade limit"
            return


def rivals():
    for year in YEARS[:2]:
        for chapter in range(1, 98):
            if time.time() > DEADLINE:
                return
            comtrade_one(CT + "period=%d&partnerCode=0&%sflowCode=X&cmdCode=%02d" % (year, CTQ, chapter))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    all_countries = countries()
    portwatch()
    publish("portwatch")
    world_bank(all_countries[:len(PRIORITY)])
    publish("priority worldbank")
    world_bank(all_countries[len(PRIORITY):])
    publish("worldbank")
    comtrade(all_countries)
    publish("comtrade")
    rivals()
    publish("done")
