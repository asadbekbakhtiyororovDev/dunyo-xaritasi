"""Eng yangi hisobotda model nomi bo'lmasa, oldingi yillardan oladi"""
import json, os, subprocess
import military as m

path = "out/military.json"
data = json.load(open(path, encoding="utf-8"))
slugs = {m.iso(c.get("name_en", "")): c.get("countryname_slug") for c in json.loads(m.get(m.UN + "/api/country-list/"))}
added = 0
for code, row in data["countries"].items():
    if row["items"] or not slugs.get(code):
        continue
    for year in range(row["items_year"] - 1, row["items_year"] - 5, -1):
        try:
            found = m.items(m.get(f"{m.UN}/en/{slugs[code]}/report/{year}/").decode("utf-8", "ignore"))
        except Exception:
            continue
        if found:
            row["items"], row["items_year"] = found, year
            added += 1
            break
print("models added:", added)
json.dump(data, open(path, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
if os.environ.get("PUBLISH"):
    subprocess.run("cd out && git add -A && git commit -qm 'data: models' ; git push -q origin HEAD:data", shell=True)
