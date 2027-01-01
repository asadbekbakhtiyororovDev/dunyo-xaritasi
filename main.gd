extends Node2D

const HS = preload("res://hs.gd")
const S := 8.0 # 1 gradus = 8 piksel
const Charts = preload("res://charts.gd")
const DATA := "https://raw.githubusercontent.com/asadbekbakhtiyororovDev/dunyo-xaritasi/data/"
const FX := "https://cbu.uz/uz/arkhiv-kursov-valyut/json/"
const WB := "https://api.worldbank.org/v2/"
const CT := "https://comtradeapi.un.org/public/v1/preview/C/A/HS?"
const YEARS := [2025, 2024, 2023]
const BUDGET := {
	"NY.GDP.MKTP.CD": "gdp",
	"GC.REV.XGRT.GD.ZS": "revenue",
	"GC.TAX.TOTL.GD.ZS": "taxes",
	"GC.XPN.TOTL.GD.ZS": "expense",
	"GC.DOD.TOTL.GD.ZS": "gdebt",
}
const SOURCES := {
	"GC.TAX.YPKG.RV.ZS": "t_income",
	"GC.TAX.GSRV.RV.ZS": "t_goods",
	"GC.TAX.INTT.RV.ZS": "t_trade",
}
const SPENDING := {
	"GC.XPN.COMP.ZS": "s_wage",
	"GC.XPN.GSRV.ZS": "s_goods",
	"GC.XPN.TRFT.ZS": "s_transfer",
	"GC.XPN.INTP.ZS": "s_interest",
}

static var lang := ""
static var keep := "" # til almashganda tanlangan davlat saqlanadi
var tr_data: Dictionary
var countries: Array = []
var by_n := {}
var selected := {}
var arrows: Array = [] # [nuqtalar, qalinlik]
var t := 0.0
var flow := "X"
var ticket := 0 # eski so'rov javoblarini tashlab yuborish uchun
var cam: Camera2D
var title: Label
var out: RichTextLabel
var chart: Control
var stamp := "" # baza yig'ilgan sana
var dots: Array = [] # dengiz bo'g'ozlari: [joy, matn]
var touches := {}
var press := Vector2.ZERO
var moved := false
var rel: Dictionary
var marks := {} # iso -> rang (munosabat rejimi)
var hover := {}
var tween: Tween
var panel: PanelContainer
var buttons := {}

func proj(lon: float, lat: float) -> Vector2:
	return Vector2(lon * S, -lat * S)

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.BLACK)
	rel = JSON.parse_string(FileAccess.get_file_as_string("res://relations.json"))
	tr_data = JSON.parse_string(FileAccess.get_file_as_string("res://i18n.json"))
	if lang == "":
		lang = FileAccess.get_file_as_string("user://lang.txt") if FileAccess.file_exists("user://lang.txt") else OS.get_locale_language()
		if not lang in tr_data.langs:
			lang = "en"
	var data: Array = []
	for i in range(1, 5):
		data.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://countries_%d.json" % i)))
	for c in data:
		var polys: Array = []
		for ring in c.p:
			var pts := PackedVector2Array()
			for q in ring:
				pts.append(proj(q[0], q[1]))
			polys.append([pts, Geometry2D.triangulate_polygon(pts)])
		var item := {"iso": c.iso, "n": int(c.n), "name": c.name[lang], "c": proj(c.c[0], c.c[1]), "polys": polys}
		countries.append(item)
		by_n[item.n] = item
	cam = Camera2D.new()
	add_child(cam)
	cam.position = Vector2(300, -150)
	_build_ui()
	load_stamp()
	DirAccess.remove_absolute("user://booting") # ilova muvaffaqiyatli ochildi
	for c in countries:
		if c.iso == keep:
			select(c)

func L(key: String) -> String:
	return tr_data.t[key][tr_data.langs.find(lang)]

func set_language(index: int) -> void:
	lang = tr_data.langs[index]
	keep = selected.get("iso", "")
	FileAccess.open("user://lang.txt", FileAccess.WRITE).store_string(lang)
	get_tree().reload_current_scene()

func box_style(fill: Color, line: Color, radius := 12) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = fill
	st.border_color = line
	st.set_border_width_all(1)
	st.set_corner_radius_all(radius)
	st.set_content_margin_all(12)
	st.anti_aliasing = true
	return st

func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 19
	th.set_stylebox("panel", "PanelContainer", box_style(Color(0, 0, 0, 0.94), Color(1, 1, 1, 0.8), 16))
	th.set_stylebox("normal", "Button", box_style(Color.BLACK, Color(1, 1, 1, 0.45), 20))
	th.set_stylebox("hover", "Button", box_style(Color(1, 1, 1, 0.12), Color.WHITE, 20))
	th.set_stylebox("pressed", "Button", box_style(Color.WHITE, Color.WHITE, 20))
	th.set_stylebox("hover_pressed", "Button", box_style(Color.WHITE, Color.WHITE, 20))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_pressed_color", "Button", Color.BLACK)
	th.set_color("font_hover_pressed_color", "Button", Color.BLACK)
	th.set_stylebox("normal", "LineEdit", box_style(Color.BLACK, Color(1, 1, 1, 0.45), 20))
	th.set_stylebox("focus", "LineEdit", box_style(Color.TRANSPARENT, Color.WHITE, 20))
	return th

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	ui.theme = make_theme()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	var search := LineEdit.new()
	search.placeholder_text = L("search")
	search.position = Vector2(16, 16)
	search.size = Vector2(300, 48)
	search.text_submitted.connect(func(q: String):
		for c in countries:
			if q != "" and c.name.to_lower().begins_with(q.to_lower()):
				select(c)
				return)
	ui.add_child(search)
	var pick_lang := OptionButton.new()
	for n in tr_data.names:
		pick_lang.add_item(n)
	pick_lang.select(tr_data.langs.find(lang))
	pick_lang.position = Vector2(328, 16)
	pick_lang.size = Vector2(150, 48)
	pick_lang.item_selected.connect(set_language)
	ui.add_child(pick_lang)
	panel = PanelContainer.new()
	ui.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	title = Label.new()
	title.text = L("pick")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)
	var row := HFlowContainer.new()
	box.add_child(row)
	var group := ButtonGroup.new()
	for b in [["budget", show_budget], ["export", show_trade.bind("X")], ["import", show_trade.bind("M")], ["debt", show_debt], ["rivals", show_rivals], ["relations", show_relations], ["sea", show_sea], ["fx", show_fx]]:
		var btn := Button.new()
		btn.text = L(b[0])
		btn.toggle_mode = true
		btn.button_group = group
		btn.custom_minimum_size = Vector2(104, 44)
		btn.pressed.connect(b[1])
		row.add_child(btn)
		buttons[b[0]] = btn
	box.add_child(HSeparator.new())
	chart = Charts.new()
	chart.hide()
	box.add_child(chart)
	out = RichTextLabel.new()
	out.bbcode_enabled = true
	out.size_flags_vertical = Control.SIZE_EXPAND_FILL
	out.meta_clicked.connect(on_link)
	box.add_child(out)
	get_viewport().size_changed.connect(layout)
	layout()

# Keng ekranda panel o'ngda, tik ekranda pastda
func layout() -> void:
	var v := get_viewport_rect().size
	if v.x >= v.y:
		panel.position = Vector2(v.x * 0.62, 12)
		panel.size = Vector2(v.x * 0.38 - 12, v.y - 24)
	else:
		panel.position = Vector2(12, v.y * 0.5)
		panel.size = Vector2(v.x - 24, v.y * 0.5 - 12)

func on_link(meta: Variant) -> void:
	var m := str(meta)
	if m.begins_with("http"):
		OS.shell_open(m)
	elif m.begins_with("c:"):
		for c in countries:
			if c.iso == m.substr(2):
				select(c)
	else:
		show_product(m)

func select(c: Dictionary) -> void:
	selected = c
	title.text = c.name
	var v := get_viewport_rect().size
	var offset := Vector2(v.x * 0.19, 0) if v.x >= v.y else Vector2(0, v.y * 0.25)
	if tween:
		tween.kill()
	tween = create_tween()
	tween.tween_property(cam, "position", c.c + offset / cam.zoom.x, 0.5).set_trans(Tween.TRANS_SINE)
	buttons["budget"].button_pressed = true
	show_budget()

func _draw() -> void:
	var w := 1.1 / cam.zoom.x
	for c in countries:
		var fill := Color.BLACK
		if marks.has(c.iso):
			fill = marks[c.iso]
		if c == hover:
			fill = fill.lerp(Color.WHITE, 0.12)
		if c == selected:
			fill = Color(0.28, 0.28, 0.28)
		for p in c.polys:
			if not p[1].is_empty():
				draw_colored_polygon(p[0], fill)
			var line: PackedVector2Array = p[0].duplicate()
			line.append(line[0])
			draw_polyline(line, Color(1, 1, 1, 0.7), w, true)
	if not selected.is_empty():
		for p in selected.polys:
			var line: PackedVector2Array = p[0].duplicate()
			line.append(line[0])
			draw_polyline(line, Color.WHITE, w * 2.5, true)
	for d in dots:
		var pulse := 1.0 + 0.25 * sin(t * 3.0)
		draw_circle(d[0], 6.0 * pulse / cam.zoom.x, Color("4cc9f0"), false, 1.5 / cam.zoom.x, true)
		draw_string(ThemeDB.fallback_font, d[0] + Vector2(9, 4) / cam.zoom.x, d[1], HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(1, int(13 / cam.zoom.x)), Color("4cc9f0"))
	var color := Color.WHITE
	for a in arrows:
		var pts: PackedVector2Array = a[0]
		draw_polyline(pts, Color(color, 0.45), a[1] / cam.zoom.x, true)
		for k in 3:
			var f := fposmod(t * 0.35 + k / 3.0, 1.0)
			if flow == "M": # import: sherikdan tanlangan davlatga
				f = 1.0 - f
			var i := int(f * (pts.size() - 1))
			var pos := pts[i].lerp(pts[min(i + 1, pts.size() - 1)], f * (pts.size() - 1) - i)
			draw_circle(pos, (a[1] + 2.0) / cam.zoom.x, color, true, -1.0, true)

func _process(delta: float) -> void:
	t += delta
	if not arrows.is_empty() or not dots.is_empty():
		queue_redraw()

func set_arrows(partners: Array, total: float) -> void:
	arrows.clear()
	for p in partners.slice(0, 10):
		if not by_n.has(p[0]):
			continue
		var a: Vector2 = selected.c
		var b: Vector2 = by_n[p[0]].c
		var mid := (a + b) / 2 + Vector2(0, -a.distance_to(b) * 0.25)
		var pts := PackedVector2Array()
		for i in 33:
			var f := i / 32.0
			pts.append(a.lerp(mid, f).lerp(mid.lerp(b, f), f))
		arrows.append([pts, 1.5 + 6.0 * p[1] / max(total, 1.0)])
	queue_redraw()

# ---------- Boshqaruv ----------
func _zoom(f: float) -> void:
	cam.zoom = Vector2.ONE * clampf(cam.zoom.x * f, 0.4, 12.0)
	queue_redraw()

func _unhandled_input(e: InputEvent) -> void:
	# Telefonda bosish sichqoncha hodisasiga aylanadi; ikki barmoq - masshtab.
	if e is InputEventScreenTouch:
		if e.pressed:
			touches[e.index] = e.position
			if touches.size() > 1:
				moved = true
		else:
			touches.erase(e.index)
	elif e is InputEventScreenDrag:
		if touches.size() == 2:
			var other: Vector2 = touches[touches.keys().filter(func(k): return k != e.index)[0]]
			var before: float = other.distance_to(touches[e.index])
			if before > 10:
				_zoom(other.distance_to(e.position) / before)
		touches[e.index] = e.position
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom(1.15)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom(1.0 / 1.15)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				press = e.position
				moved = false
			elif not moved:
				pick(get_global_mouse_position())
	elif e is InputEventMouseMotion and e.button_mask == 0:
		var h := country_at(get_global_mouse_position())
		if h != hover:
			hover = h
			queue_redraw()
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and touches.size() < 2:
		if e.position.distance_to(press) > 8:
			moved = true
		if moved:
			if tween:
				tween.kill()
			cam.position -= e.relative / cam.zoom.x

func country_at(at: Vector2) -> Dictionary:
	for c in countries:
		for p in c.polys:
			if Geometry2D.is_point_in_polygon(at, p[0]):
				return c
	return {}

func pick(at: Vector2) -> void:
	var c := country_at(at)
	if not c.is_empty():
		select(c)

# ---------- Ma'lumot olish ----------
func request(url: String, timeout := 30.0) -> String:
	var http := HTTPRequest.new()
	http.timeout = timeout
	add_child(http)
	var result: Array = [0, 0, [], PackedByteArray()]
	if http.request(url) == OK:
		result = await http.request_completed
	http.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
		return ""
	return result[3].get_string_from_utf8()

# Tartib: qurilma keshi, GitHub'dagi baza, jonli manba, eski kesh (internetsiz)
func fetch(url: String, base := "") -> Variant:
	var key := url.md5_text()
	var path := "user://%s.json" % key
	if FileAccess.file_exists(path) and Time.get_unix_time_from_system() - FileAccess.get_modified_time(path) < 86400:
		return JSON.parse_string(FileAccess.get_file_as_string(path))
	var text := await request(base if base != "" else DATA + key + ".json", 8.0)
	if text == "" and base == "":
		text = await request(url)
	var data: Variant = JSON.parse_string(text) if text != "" else null
	if data != null:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_string(text)
	elif FileAccess.file_exists(path):
		data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data

func load_stamp() -> void:
	var meta: Variant = await fetch(DATA + "meta.json", DATA + "meta.json")
	if meta is Dictionary:
		stamp = str(meta.get("collected", ""))

func stamp_text() -> String:
	return "\n%s: %s" % [L("collected"), stamp] if stamp != "" else ""

func start(loading := true) -> int:
	ticket += 1
	chart.clear()
	dots.clear()
	arrows.clear()
	marks.clear()
	queue_redraw()
	if loading:
		out.text = L("loading")
	return ticket

func money(v: float) -> String:
	if v >= 1e9:
		return "$%.1f mlrd" % (v / 1e9)
	return "$%.1f mln" % (v / 1e6)

func show_budget() -> void:
	if selected.is_empty():
		return
	var mine := start()
	var codes: Array = BUDGET.keys() + SOURCES.keys() + SPENDING.keys()
	var data: Variant = await fetch(WB + "country/%s/indicator/%s?source=2&format=json&per_page=1000&date=2015:2026" % [selected.iso, ";".join(codes)])
	if mine != ticket:
		return
	if not (data is Array) or data.size() < 2 or data[1] == null:
		out.text = L("nodata")
		return
	var series := {}
	var last := {} # kod -> [yil, qiymat]
	for r in data[1]:
		var code: String = r.indicator.id
		if r.value != null:
			if not series.has(code):
				series[code] = []
			series[code].push_front([int(r.date), float(r.value)])
		if r.value != null and (not last.has(code) or int(r.date) > last[code][0]):
			last[code] = [int(r.date), float(r.value)]
	var gdp: Array = last.get("NY.GDP.MKTP.CD", [0, 0.0])
	var text := ""
	for group in [["yearly", BUDGET], ["sources", SOURCES], ["spending", SPENDING]]:
		text += "\n[b]%s[/b]\n" % L(group[0])
		for code in group[1]:
			var label: String = L(group[1][code])
			if not last.has(code):
				text += "%s: %s\n" % [label, L("na")]
				continue
			var year: int = last[code][0]
			var v: float = last[code][1]
			if code == "NY.GDP.MKTP.CD":
				text += "%s: %s (%d)\n" % [label, money(v), year]
			elif group[1] == BUDGET:
				var usd := " ≈ " + money(gdp[1] * v / 100.0) if year == gdp[0] else ""
				text += "%s: %s%s (%d)\n" % [label, L("of_gdp") % v, usd, year]
			else:
				text += "%s: %.1f%% (%d)\n" % [label, v, year]
	for code in series:
		series[code].sort_custom(func(a, b): return a[0] < b[0])
	chart.show_lines(L("pct_gdp"), [[L("revenue"), Color("5fd38d"), series.get("GC.REV.XGRT.GD.ZS", [])],
		[L("expense"), Color("ffffff"), series.get("GC.XPN.TOTL.GD.ZS", [])],
		[L("debt"), Color("ff6b6b"), series.get("GC.DOD.TOTL.GD.ZS", [])]])
	if not chart.visible:
		chart.show_lines(L("gdp"), [[L("gdp"), Color.WHITE, series.get("NY.GDP.MKTP.CD", [])]])
	out.text = text + "\n" + L("src_wb") + stamp_text()

# Comtrade: eng so'nggi mavjud yil. [yil, qatorlar] yoki []
func comtrade(query: String, mine: int) -> Array:
	for year in YEARS:
		var data: Variant = await fetch(CT + "reporterCode=%d&period=%d&partner2Code=0&motCode=0&customsCode=C00&%s" % [selected.n, year, query])
		if mine != ticket:
			return []
		if data == null:
			out.text = L("ct_fail")
			return []
		if not data.get("data", []).is_empty():
			return [year, data.data]
		await get_tree().create_timer(1.2).timeout
		if mine != ticket:
			return []
	out.text = L("ct_none")
	return []

func partners_text(rows: Array) -> String:
	var total := 0.0
	var list: Array = []
	for r in rows:
		var code := int(r.partnerCode)
		if code == 0:
			total = float(r.primaryValue)
		else:
			list.append([code, float(r.primaryValue)])
	list.sort_custom(func(a, b): return a[1] > b[1])
	set_arrows(list, total)
	var text := "%s: %s\n" % [L("total"), money(total)]
	for p in list.slice(0, 10):
		var label: String = by_n[p[0]].name if by_n.has(p[0]) else L("area") % p[0]
		text += "%s: %s (%.1f%%)\n" % [label, money(p[1]), 100.0 * p[1] / max(total, 1.0)]
	if rows.size() >= 500:
		text += L("limit") + "\n"
	return text

func show_trade(direction: String) -> void:
	if selected.is_empty():
		return
	flow = direction
	var mine := start()
	var partners := await comtrade("flowCode=%s&cmdCode=TOTAL" % flow, mine)
	if partners.is_empty():
		return
	await get_tree().create_timer(1.2).timeout
	if mine != ticket:
		return
	var goods := await comtrade("flowCode=%s&cmdCode=AG2&partnerCode=0" % flow, mine)
	if goods.is_empty():
		return
	var word := L("export") if flow == "X" else L("import")
	var text := "[b]%s, %d: %s[/b]\n" % [word, partners[0], L("partners")] + partners_text(partners[1])
	var rows: Array = goods[1]
	rows.sort_custom(func(a, b): return a.primaryValue > b.primaryValue)
	text += "\n[b]%s, %d[/b] (%s)\n" % [L("products"), goods[0], L("tap")]
	for r in rows.slice(0, 10):
		text += "[url=%s]%s[/url]: %s\n" % [r.cmdCode, HS.title(str(r.cmdCode), lang), money(r.primaryValue)]
	var bars: Array = []
	for r in rows.slice(0, 6):
		bars.append([HS.title(str(r.cmdCode), lang), float(r.primaryValue), money(r.primaryValue)])
	chart.show_bars(L("products"), bars)
	out.text = text + "\n%s: UN Comtrade" % L("source") + stamp_text()

func show_product(code: String) -> void:
	var mine := start()
	var res := await comtrade("flowCode=%s&cmdCode=%s" % [flow, code], mine)
	if res.is_empty():
		return
	var head := L("sold_to") if flow == "X" else L("bought_from")
	out.text = "[b]%s: %s, %d[/b]\n" % [HS.title(code, lang), head, res[0]] + partners_text(res[1]) + "\n%s: UN Comtrade" % L("source")

func show_debt() -> void:
	if selected.is_empty():
		return
	var mine := start()
	var data: Variant = await fetch(WB + "sources/6/country/%s/series/DT.DOD.DPPG.CD/counterpart-area/all/time/all?format=json&per_page=20000" % selected.iso)
	if mine != ticket:
		return
	var years := {} # yil -> [[kreditor, qiymat]]
	if data is Dictionary and data.get("source") is Dictionary:
		for r in data.source.get("data", []):
			if r.value == null or float(r.value) <= 0:
				continue
			var who := ""
			var id := ""
			var year := 0
			for v in r.variable:
				if v.concept == "Counterpart-Area":
					who = v.value
					id = v.id
				elif v.concept == "Time":
					year = int(v.value)
			if not years.has(year):
				years[year] = []
			years[year].append([who, float(r.value), id])
	if years.is_empty():
		out.text = L("debt_none")
		return
	var y: int = years.keys().max()
	var total := 0.0
	var list: Array = []
	for row in years[y]:
		if row[2] == "WLD":
			total = row[1]
		else:
			list.append(row)
	list.sort_custom(func(a, b): return a[1] > b[1])
	if total == 0.0:
		for row in list:
			total += row[1]
	var text := "[b]%s, %d[/b]\n%s: %s\n\n[b]%s[/b]\n" % [L("debt_head"), y, L("total"), money(total), L("owed")]
	for row in list.slice(0, 15):
		text += "%s: %s\n" % [row[0], money(row[1])]
	out.text = text + "\n%s: World Bank (IDS)" % L("source")

# ---------- Raqobat ----------
func show_rivals() -> void:
	if selected.is_empty():
		return
	var mine := start()
	var goods := await comtrade("flowCode=X&cmdCode=AG2&partnerCode=0", mine)
	if goods.is_empty():
		return
	var year: int = goods[0]
	var rows: Array = goods[1]
	rows.sort_custom(func(a, b): return a.primaryValue > b.primaryValue)
	var score := {} # kod -> umumiy mahsulotlar bo'yicha kesishma
	var details := ""
	for r in rows.slice(0, 4):
		await get_tree().create_timer(1.2).timeout
		if mine != ticket:
			return
		var data: Variant = await fetch(CT + "period=%d&partnerCode=0&partner2Code=0&motCode=0&customsCode=C00&flowCode=X&cmdCode=%s" % [year, r.cmdCode])
		if mine != ticket:
			return
		if data == null or data.get("data", []).is_empty():
			continue
		var list: Array = data.data
		list.sort_custom(func(a, b): return a.primaryValue > b.primaryValue)
		var own := float(r.primaryValue)
		var rank := 1
		var ahead := {}
		for o in list:
			var code := int(o.reporterCode)
			if code == selected.n:
				continue
			score[code] = score.get(code, 0.0) + minf(own, float(o.primaryValue))
			if float(o.primaryValue) > own:
				rank += 1
				ahead = o
		var lead: Dictionary = list[0]
		details += "\n[b]%s[/b]\n%s\n" % [HS.title(str(r.cmdCode), lang), L("rank") % [rank, money(own)]]
		details += "%s: %s, %s\n" % [L("leader"), nation(int(lead.reporterCode)), money(lead.primaryValue)]
		if not ahead.is_empty() and rank > 2:
			details += "%s: %s, %s\n" % [L("ahead"), nation(int(ahead.reporterCode)), money(ahead.primaryValue)]
	if score.is_empty():
		out.text = L("no_rival")
		return
	var codes: Array = score.keys()
	codes.sort_custom(func(a, b): return score[a] > score[b])
	var text := "[b]%s, %d[/b]\n" % [L("overlap"), year]
	for code in codes.slice(0, 3):
		text += "%s\n" % nation(code)
		if by_n.has(code):
			marks[by_n[code].iso] = Color(0.45, 0.1, 0.1)
	text += "\n[i]%s[/i]\n" % L("rival_note")
	out.text = text + details + "\n%s: UN Comtrade" % L("source")
	queue_redraw()

func nation(code: int) -> String:
	return by_n[code].name if by_n.has(code) else L("area") % code

# ---------- Munosabatlar ----------
func members(list: Array) -> Array:
	if list == ["EU"]:
		for b in rel.blocs:
			if b.get("id") == "EU":
				return b.m
	return list

func show_relations() -> void:
	if selected.is_empty():
		return
	start(false)
	var iso: String = selected.iso
	var text := ""
	var friends := ""
	for b in rel.blocs:
		if iso in b.m:
			for other in b.m:
				if other != iso:
					marks[other] = Color(0.07, 0.3, 0.17)
			friends += "\n[b]%s[/b] (%s)\n%s\n[url=%s]%s[/url]\n" % [b.name[lang], b.kind[lang], b.why[lang], b.url, L("site")]
	for x in rel.tensions:
		var a := members(x.a)
		var b := members(x.b)
		if not (iso in a or iso in b):
			continue
		var others: Array = b if iso in a else a
		for o in others:
			marks[o] = Color(0.45, 0.1, 0.1)
		var names: Array = []
		for c in countries:
			if c.iso in others and others.size() < 5:
				names.append("[url=c:%s]%s[/url]" % [c.iso, c.name])
		var who := ", ".join(names) if not names.is_empty() else str(rel.blocs[1].name[lang])
		text += "\n[b]%s: %s[/b]\n%s: %s\n" % [who, x.title[lang], L("reason"), x.why[lang]]
		for m in x.measures:
			text += "• %s\n" % m[lang]
		for src in x.src:
			text += "[url=%s]%s[/url]  " % [src[1], src[0]]
		text += "\n"
	if text == "":
		text = "\n%s\n" % L("no_tension")
	if friends == "":
		friends = "\n%s\n" % L("no_bloc")
	out.text = "%s\n\n[b]%s[/b]%s\n[b]%s[/b]%s\n%s: %s" % [L("legend"), L("tensions"), text, L("coop"), friends, L("checked"), rel.checked]
	queue_redraw()

# ---------- Dengiz savdosi (IMF PortWatch) ----------
func week_average(days: Array, column: int, back: int) -> float:
	var part := days.slice(maxi(0, days.size() - 30 * (back + 1)), maxi(0, days.size() - 30 * back))
	var total := 0.0
	for d in part:
		total += float(d[column])
	return total / maxi(part.size(), 1)

func change(now: float, before: float) -> String:
	return "%+.0f%%" % (100.0 * (now - before) / before) if before > 0 else "-"

func show_sea() -> void:
	if selected.is_empty():
		return
	var mine := start()
	var data: Variant = await fetch(DATA + "portwatch.json", DATA + "portwatch.json")
	if mine != ticket:
		return
	if not data is Dictionary:
		out.text = L("sea_none")
		return
	var text := ""
	var days: Array = data.countries.get(selected.iso, [])
	if days.is_empty():
		text += L("sea_land") + "\n"
	else:
		var lines: Array = []
		for item in [[L("import"), Color("ff6b6b"), 1], [L("export"), Color("5fd38d"), 2]]:
			var points: Array = []
			for d in days:
				points.append([d[0], float(d[item[2]])])
			lines.append([item[0], item[1], points])
			var now := week_average(days, item[2], 0)
			text += "%s: %.0f t, %s\n" % [item[0], now, change(now, week_average(days, item[2], 1))]
		chart.show_lines(L("sea_daily"), lines)
		text = "[b]%s[/b] (%s)\n%s" % [L("sea_daily"), days[-1][0], text]
	text += "\n[b]%s[/b]\n" % L("choke")
	for c in data.chokepoints:
		var now := week_average(c.days, 1, 0)
		text += "%s: %.0f, %s (%s)\n" % [c.name, now, change(now, week_average(c.days, 1, 1)), c.days[-1][0]]
		if c.get("lon") != null and c.get("lat") != null:
			dots.append([proj(c.lon, c.lat), "%s %.0f" % [c.name, now]])
	out.text = text + "\n" + L("sea_note") + "\n%s: IMF PortWatch" % L("source")
	queue_redraw()

# ---------- Valyuta kurslari (O'zbekiston Markaziy banki) ----------
func show_fx() -> void:
	var mine := start()
	var data: Variant = await fetch(FX, FX)
	if mine != ticket:
		return
	if not data is Array:
		out.text = L("fx_none")
		return
	var text := "[b]%s[/b]\n" % L("fx_head")
	var wanted := ["USD", "EUR", "RUB", "CNY", "KRW", "GBP", "JPY", "KZT", "TRY", "CHF"]
	for code in wanted:
		for r in data:
			if r.Ccy == code:
				text += "%s %s = %s so'm (%s), %s\n" % [r.get("Nominal", "1"), code, r.Rate, r.Diff, r.Date]
	out.text = text + "\n%s: cbu.uz" % L("source")
