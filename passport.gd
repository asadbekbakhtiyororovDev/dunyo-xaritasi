extends "res://clean.gd"
# Davlat pasporti: World Bank (poytaxt, aholi, maydon), Unicode CLDR (til, valyuta), flag-icons (bayroq)

const CLDR := "https://raw.githubusercontent.com/unicode-org/cldr-json/46.0.0/cldr-json/"
const FLAG := "https://raw.githubusercontent.com/lipis/flag-icons/v7.2.3/flags/4x3/%s.svg"
# tartib: uz, en, ru, zh, ko, es
const P := {
	"tab": ["Pasport", "Passport", "Паспорт", "概况", "개요", "Ficha"],
	"capital": ["Poytaxt", "Capital", "Столица", "首都", "수도", "Capital"],
	"people": ["Aholi", "Population", "Население", "人口", "인구", "Población"],
	"area": ["Maydoni, km²", "Area, km²", "Площадь, км²", "面积（平方公里）", "면적 (km²)", "Superficie, km²"],
	"money": ["Valyuta", "Currency", "Валюта", "货币", "통화", "Moneda"],
	"tongue": ["Rasmiy tillar", "Official languages", "Официальные языки", "官方语言", "공용어", "Idiomas oficiales"],
}

func Q(key: String) -> String:
	return P[key][tr_data.langs.find(lang)]

func _build_ui() -> void:
	super()
	var btn := Button.new()
	btn.text = Q("tab")
	btn.toggle_mode = true
	btn.button_group = buttons["budget"].button_group
	btn.custom_minimum_size = Vector2(104, 44)
	btn.pressed.connect(show_passport)
	buttons["budget"].get_parent().add_child(btn)

func dig(data: Variant, keys: Array) -> Variant:
	for k in keys:
		if not (data is Dictionary and data.has(k)):
			return {}
		data = data[k]
	return data

# CLDR dan rasmiy tillar va amaldagi valyuta
func facts(code: String, terr: Variant, cur: Variant, lang_names: Variant, cur_names: Variant) -> Array:
	var tongues: Array = []
	var pops: Dictionary = dig(terr, ["supplemental", "territoryInfo", code, "languagePopulation"])
	for k in pops:
		if str(pops[k].get("_officialStatus", "")) in ["official", "de_facto_official"]:
			var id: String = k.split("_")[0]
			var name: String = dig(lang_names, ["main", lang, "localeDisplayNames", "languages"]).get(id, id)
			if not tongues.has(name):
				tongues.append(name)
	var coins: Array = []
	var history: Variant = dig(cur, ["supplemental", "currencyData", "region"]).get(code, [])
	for entry in history:
		for k in entry:
			if not entry[k].has("_to") and str(entry[k].get("_tender", "")) != "false":
				var name: String = dig(cur_names, ["main", lang, "numbers", "currencies", k]).get("displayName", k)
				coins.append("%s (%s)" % [name, k])
	return [", ".join(PackedStringArray(tongues)), ", ".join(PackedStringArray(coins))]

func flag(code: String) -> Texture2D:
	var path := "user://flag_%s.svg" % code
	if not FileAccess.file_exists(path):
		var http := HTTPRequest.new()
		http.timeout = 15
		add_child(http)
		if http.request(FLAG % code) != OK:
			http.queue_free()
			return null
		var res: Array = await http.request_completed
		http.queue_free()
		if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200:
			return null
		FileAccess.open(path, FileAccess.WRITE).store_buffer(res[3])
	var img := Image.new()
	if img.load_svg_from_buffer(FileAccess.get_file_as_bytes(path), 0.5) != OK:
		return null
	return ImageTexture.create_from_image(img)

func show_passport() -> void:
	if selected.is_empty():
		return
	var mine := start()
	var info: Variant = await fetch(WB + "country/%s?format=json" % selected.iso)
	if mine != ticket:
		return
	if not (info is Array and info.size() > 1 and info[1] is Array and not info[1].is_empty()):
		out.text = L("na")
		return
	var c: Dictionary = info[1][0]
	var code: String = c.get("iso2Code", "")
	var nums: Variant = await fetch(WB + "country/%s/indicator/SP.POP.TOTL;AG.SRF.TOTL.K2?source=2&format=json&per_page=100&date=2018:2026" % selected.iso)
	var terr: Variant = await fetch(CLDR + "cldr-core/supplemental/territoryInfo.json")
	var cur: Variant = await fetch(CLDR + "cldr-core/supplemental/currencyData.json")
	var lang_names: Variant = await fetch(CLDR + "cldr-localenames-full/main/%s/languages.json" % lang)
	var cur_names: Variant = await fetch(CLDR + "cldr-numbers-full/main/%s/currencies.json" % lang)
	var tex: Texture2D = await flag(code.to_lower())
	if mine != ticket:
		return
	var latest := {}
	if nums is Array and nums.size() > 1 and nums[1] is Array:
		for r in nums[1]:
			if r.value != null and (not latest.has(r.indicator.id) or int(r.date) > latest[r.indicator.id][1]):
				latest[r.indicator.id] = [float(r.value), int(r.date)]
	var f := facts(code, terr, cur, lang_names, cur_names)
	var rows := [[Q("capital"), c.get("capitalCity", "")]]
	for pair in [["people", "SP.POP.TOTL"], ["area", "AG.SRF.TOTL.K2"]]:
		rows.append([Q(pair[0]), "%.0f (%d)" % latest[pair[1]] if latest.has(pair[1]) else ""])
	rows.append([Q("money"), f[1]])
	rows.append([Q("tongue"), f[0]])
	out.text = ""
	if tex:
		out.add_image(tex, 200)
		out.append_text("\n\n")
	for r in rows:
		out.append_text("[b]%s:[/b] %s\n" % [r[0], r[1] if r[1] != "" else L("na")])
	out.append_text("\n%s: World Bank, Unicode CLDR, flag-icons" % L("source"))
