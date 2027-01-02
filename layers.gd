extends "res://extra.gd"
# Xarita qatlamlari va top-20 reyting (World Bank)

# kod, [uz, en, ru, zh, ko, es]
const LAYERS := {
	"NY.GDP.MKTP.CD": ["YaIM", "GDP", "ВВП", "GDP", "GDP", "PIB"],
	"NY.GDP.PCAP.CD": ["Aholi jon boshiga YaIM", "GDP per capita", "ВВП на душу", "人均GDP", "1인당 GDP", "PIB per cápita"],
	"SP.POP.TOTL": ["Aholi", "Population", "Население", "人口", "인구", "Población"],
	"GC.DOD.TOTL.GD.ZS": ["Davlat qarzi, YaIMga %", "Government debt, % GDP", "Госдолг, % ВВП", "政府债务占GDP %", "정부부채 GDP 대비 %", "Deuda pública, % PIB"],
	"MS.MIL.XPND.CD": ["Harbiy xarajat", "Military spending", "Военные расходы", "军费", "국방비", "Gasto militar"],
	"MS.MIL.XPND.GD.ZS": ["Harbiy xarajat, YaIMga %", "Military spending, % GDP", "Военные расходы, % ВВП", "军费占GDP %", "국방비 GDP 대비 %", "Gasto militar, % PIB"],
}
const MENU := ["Qatlamlar", "Layers", "Слои", "图层", "지도 레이어", "Capas"]

func _build_ui() -> void:
	super()
	var btn := Button.new()
	btn.text = MENU[tr_data.langs.find(lang)]
	btn.custom_minimum_size = Vector2(104, 44)
	btn.pressed.connect(show_menu)
	buttons["budget"].get_parent().add_child(btn)

func show_menu() -> void:
	start(false)
	comparing = false
	title.text = MENU[tr_data.langs.find(lang)]
	var text := ""
	for code in LAYERS:
		text += "[url=l:%s]%s[/url]\n\n" % [code, LAYERS[code][tr_data.langs.find(lang)]]
	out.text = text

func on_link(meta: Variant) -> void:
	if str(meta).begins_with("l:"):
		show_layer(str(meta).substr(2))
	else:
		super(meta)

func show_layer(code: String) -> void:
	var mine := start()
	var data: Variant = await fetch(WB + "country/all/indicator/%s?format=json&per_page=20000&date=2018:2026" % code)
	if mine != ticket:
		return
	if data is Array and data.size() > 1 and data[1] != null:
		paint(code, data[1])
	else:
		out.text = L("na")

func paint(code: String, rows: Array) -> void:
	var by_iso := {}
	for c in countries:
		by_iso[c.iso] = c
	var latest := {} # iso -> [qiymat, yil]
	for r in rows:
		var iso: String = r.get("countryiso3code", "")
		if r.value != null and by_iso.has(iso) and (not latest.has(iso) or int(r.date) > latest[iso][1]):
			latest[iso] = [float(r.value), int(r.date)]
	var order := latest.keys()
	order.sort_custom(func(a, b): return latest[a][0] > latest[b][0])
	selected = {}
	var text := ""
	for i in order.size():
		var iso: String = order[i]
		# o'rniga qarab: 1-o'rin eng yorqin
		marks[iso] = Color(0.04, 0.06, 0.09).lerp(Color(0.35, 0.75, 1.0), pow(1.0 - float(i) / order.size(), 1.6))
		if i < 20:
			var v: float = latest[iso][0]
			var shown := "%.1f%%" % v if code.ends_with(".ZS") else ("%.1f mln" % (v / 1e6) if code == "SP.POP.TOTL" else ("$%.0f" % v if code == "NY.GDP.PCAP.CD" else money(v)))
			text += "%d. [url=c:%s]%s[/url] — %s (%d)\n" % [i + 1, iso, by_iso[iso].name, shown, latest[iso][1]]
	title.text = LAYERS[code][tr_data.langs.find(lang)]
	out.text = text + "\n%s: World Bank" % L("source")
	queue_redraw()
