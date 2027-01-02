"""UNROCA (BMT qurol registri) va UCDP mojarolari -> out/military.json"""
import csv, glob, io, json, os, re, subprocess, unicodedata, urllib.request, zipfile
from html.parser import HTMLParser

UN = "https://www.unroca.org"
UCDP = "https://ucdp.uu.se/downloads/ucdpprio/ucdp-prio-acd-261-csv.zip"
CATS = {"battle tank": "bt", "armoured combat": "acv", "large-calibre": "lcas", "large calibre": "lcas",
        "combat aircraft": "ca_gen", "attack helicopter": "ah_gen", "warship": "ws", "missile": "mml_gen"}
ALIAS = {"russian federation": "RUS", "russia": "RUS", "united states": "USA", "united states of america": "USA",
         "united kingdom": "GBR", "united kingdom of great britain and northern ireland": "GBR",
         "republic of korea": "KOR", "south korea": "KOR", "democratic peoples republic of korea": "PRK",
         "north korea": "PRK", "dr congo": "COD", "democratic republic of the congo": "COD", "myanmar": "MMR",
         "iran": "IRN", "iran islamic republic of": "IRN", "syria": "SYR", "syrian arab republic": "SYR",
         "turkiye": "TUR", "turkey": "TUR", "viet nam": "VNM", "vietnam": "VNM"}


def norm(s):
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode().lower()
    return " ".join(re.sub(r"[^a-z ]", "", s.replace("-", " ")).split())


names = {}
for f in glob.glob("countries_*.json"):
    for c in json.load(open(f, encoding="utf-8")):
        names[norm(c["name"]["en"])] = c["iso"]
names.update(ALIAS)
names.update({"china": "CHN", "rep of korea": "KOR", "dem peoples rep of korea": "PRK", "czechia": "CZE",
              "cote divoire": "CIV", "dem rep of the congo": "COD", "congo": "COG", "rep of moldova": "MDA",
              "lao peoples dem rep": "LAO", "dominican rep": "DOM", "central african rep": "CAF",
              "brunei darussalam": "BRN", "gambia": "GMB"})


def iso(name):
    return names.get(norm(name)) or names.get(norm(re.sub(r"\(.*?\)", "", name)))


def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "dunyo-xaritasi"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()


class Rows(HTMLParser):
    """'Military holdings' sarlavhasidan keyingi jadval qatorlari"""
    def __init__(self):
        super().__init__()
        self.on, self.rows, self.cell, self.row, self.head = False, [], None, [], None

    def handle_starttag(self, tag, attrs):
        if tag in ("h1", "h2", "h3", "h4", "h5"):
            self.head = ""
        elif tag == "tr":
            self.row = []
        elif tag in ("td", "th"):
            self.cell = ""

    def handle_data(self, d):
        if self.head is not None:
            self.head += d
        if self.cell is not None:
            self.cell += d

    def handle_endtag(self, tag):
        if tag in ("h1", "h2", "h3", "h4", "h5") and self.head is not None:
            self.on = "military holdings" in self.head.lower()
            self.head = None
        elif tag in ("td", "th") and self.cell is not None:
            self.row.append(" ".join(self.cell.split()))
            self.cell = None
        elif tag == "tr" and self.on:
            self.rows.append(self.row)


def items(html):
    p = Rows()
    p.feed(html)
    result = []
    for r in p.rows:
        for i in range(len(r) - 2):
            cat = next((v for k, v in CATS.items() if k in r[i].lower()), None)
            n = r[i + 1].replace(",", "")
            if cat and n.isdigit() and r[i + 2] and r[i + 2].upper() != "TOTAL":
                result.append([cat, int(n), r[i + 2][:120]])
                break
    return result


def unroca(result, log):
    for c in json.loads(get(UN + "/api/country-list/")):
        code = iso(c.get("name_en", ""))
        slug = c.get("countryname_slug")
        if not code or not slug:
            log.append("nomsiz: " + str(c.get("name_en")))
            continue
        try:
            d = json.loads(get(f"{UN}/api/{slug}/"))
            hold, years = [], []
            for m in d.get("milhold", []):
                filed = [v for v in m.get("values", []) if v.get("has_reported") and v.get("amount") is not None]
                if filed and m.get("tow_acronym") in CATS.values():
                    v = max(filed, key=lambda x: int(x["year"]))
                    hold.append([m["tow_acronym"], int(v["amount"]), int(v["year"])])
                    years.append(int(v["year"]))
            if not hold:
                continue
            row = {"hold": hold, "items": [], "items_year": max(years)}
            try:
                row["items"] = items(get(f"{UN}/en/{slug}/report/{max(years)}/").decode("utf-8", "ignore"))
            except Exception as e:
                log.append(f"{code} hisobot: {e}"[:120])
            result[code] = row
        except Exception as e:
            log.append(f"{code}: {e}"[:120])


def conflicts(result):
    z = zipfile.ZipFile(io.BytesIO(get(UCDP)))
    name = next(n for n in z.namelist() if n.endswith(".csv"))
    rows = list(csv.DictReader(io.StringIO(z.read(name).decode("utf-8-sig"))))
    last = max(int(r["year"]) for r in rows)
    for r in rows:
        if int(r["year"]) != last:
            continue
        text = ", ".join(r.get(k) or "" for k in ("side_a", "side_a_2nd", "side_b", "side_b_2nd"))
        involved = {iso(x) for x in re.findall(r"Government of ([^,]+)", text)}
        involved |= {iso(x) for x in r["location"].split(", ")}
        for code in involved - {None}:
            result.setdefault(code, []).append([r["side_a"], r["side_b"], r.get("territory_name") or r["location"], last])


if __name__ == "__main__":
    os.makedirs("out", exist_ok=True)
    data, log = {"countries": {}, "conflicts": {}}, []
    for job in (lambda: conflicts(data["conflicts"]), lambda: unroca(data["countries"], log)):
        try:
            job()
        except Exception as e:
            log.append(str(e)[:200])
    status = {"countries": len(data["countries"]), "with_models": sum(bool(c["items"]) for c in data["countries"].values()),
              "conflicts": len(data["conflicts"]), "log": log[:40]}
    print(json.dumps(status, ensure_ascii=False))
    # bo'sh natija eski faylni o'chirmasin
    path = "out/military.json"
    if os.path.exists(path):
        old = json.load(open(path, encoding="utf-8"))
        for k in data:
            data[k] = data[k] or old.get(k, {})
    json.dump(data, open(path, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    json.dump(status, open("out/military_meta.json", "w", encoding="utf-8"), ensure_ascii=False)
    if os.environ.get("PUBLISH"):
        subprocess.run("cd out && git add -A && git commit -qm 'data: military' ; git push -q origin HEAD:data", shell=True)
