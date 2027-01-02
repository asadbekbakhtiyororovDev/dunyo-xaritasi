extends "res://military.gd"
# Solishtirish, katta panel, qidiruv takliflari, eskirgan ma'lumot belgisi

# tartib: uz, en, ru, zh, ko, es
const X := {
	"cmp": ["Solishtirish", "Compare", "Сравнить", "对比", "비교", "Comparar"],
	"second": ["Xaritadan ikkinchi davlatni tanlang", "Pick a second country on the map", "Выберите вторую страну на карте", "请在地图上选择第二个国家", "지도에서 두 번째 나라를 고르세요", "Elige un segundo país en el mapa"],
	"old": ["⚠ — eskirgan maʼlumot", "⚠ — outdated data", "⚠ — устаревшие данные", "⚠ — 数据陈旧", "⚠ — 오래된 자료", "⚠ — dato antiguo"],
	"people": ["Aholi", "Population", "Население", "人口", "인구", "Población"],
}
const CMP := ["NY.GDP.MKTP.CD", "SP.POP.TOTL", "NE.EXP.GNFS.CD", "NE.IMP.GNFS.CD", "GC.REV.XGRT.GD.ZS", "GC.XPN.TOTL.GD.ZS", "GC.DOD.TOTL.GD.ZS", "MS.MIL.XPND.CD", "MS.MIL.TOTL.P1"]
var comparing := false
var big := false
var found: VBoxContainer

func W(key: String) -> String:
	return X[key][tr_data.langs.find(lang)]

func _build_ui() -> void:
	super()
	var row: Node = buttons["budget"].get_parent()
	var cmp := Button.new()
	cmp.text = W("cmp")
	cmp.custom_minimum_size = Vector2(104, 44)
	cmp.pressed.connect(func():
		if not selected.is_empty():
			start(false)
			comparing = true
			big = false
			layout()
			out.text = W("second"))
	row.add_child(cmp)
	var size_btn := Button.new()
	size_btn.text = "⇕"
	size_btn.custom_minimum_size = Vector2(56, 44)
	size_btn.pressed.connect(func():
		big = not big
		layout())
	row.add_child(size_btn)
	var ui: Node = panel.get_parent()
	found = VBoxContainer.new()
	found.position = Vector2(16, 70)
	found.size = Vector2(300, 0)
	ui.add_child(found)
	for child in ui.get_children():
		if child is LineEdit:
			child.text_changed.connect(suggest.bind(child))

func suggest(q: String, search: LineEdit) -> void:
	for old in found.get_children():
		old.queue_free()
	if q.length() < 2:
		return
	var n := 0
	for c in countries:
		if c.name.to_lower().contains(q.to_lower()):
			var b := Button.new()
			b.text = c.name
			b.pressed.connect(func():
				search.clear()
				suggest("", search)
				select(c))
			found.add_child(b)
			n += 1
			if n == 5:
				return

func layout() -> void:
	super()
	if big:
		var v := get_viewport_rect().size
		panel.position = Vector2(12, 76)
		panel.size = Vector2(v.x - 24, v.y - 88)

func select(c: Dictionary) -> void:
	if comparing and c != selected:
		comparing = false
		show_compare(selected, c)
	else:
		comparing = false
		super(c)

func show_compare(a: Dictionary, b: Dictionary) -> void:
	var mine := start()
	title.text = "%s / %s" % [a.name, b.name]
	var values := [{}, {}]
	var gdp := [[], []]
	for i in 2:
		var c: Dictionary = [a, b][i]
		var data: Variant = await fetch(WB + "country/%s/indicator/%s?source=2&format=json&per_page=1000&date=2015:2026" % [c.iso, ";".join(CMP)])
		if mine != ticket:
			return
		if data is Array and data.size() > 1 and data[1] != null:
			for r in data[1]:
				if r.value == null:
					continue
				var code: String = r.indicator.id
				var year := int(r.date)
				if not values[i].has(code) or year > values[i][code][0]:
					values[i][code] = [year, float(r.value)]
				if code == CMP[0]:
					gdp[i].push_front([year, float(r.value)])
	var names := [L("gdp"), W("people"), L("export"), L("import"), L("revenue"), L("expense"), L("debt"), M("spend"), M("troops")]
	var text := ""
	for k in CMP.size():
		text += "\n[b]%s[/b]\n" % names[k]
		for i in 2:
			var shown := L("na")
			if values[i].has(CMP[k]):
				var v: float = values[i][CMP[k]][1]
				if CMP[k].ends_with(".CD"):
					shown = money(v)
				elif CMP[k].ends_with(".ZS"):
					shown = "%.1f%%" % v
				else:
					shown = "%.0f" % v
				shown += " (%d)" % values[i][CMP[k]][0]
			text += "%s: %s\n" % [[a, b][i].name, shown]
	chart.show_lines(L("gdp"), [[a.name, Color.WHITE, gdp[0]], [b.name, Color("4cc9f0"), gdp[1]]])
	out.text = text + "\n%s: World Bank" % L("source")

func show_military() -> void:
	var mine := ticket + 1
	await super()
	if mine != ticket:
		return
	# model ro'yxatidagi sonlar yil deb o'qilmasin
	var cut := out.text.find("[url=w:")
	var head := out.text if cut < 0 else out.text.substr(0, cut)
	var re := RegEx.new()
	re.compile("\\((20\\d\\d)\\)")
	var limit: int = Time.get_date_dict_from_system().year - 4
	var hits := re.search_all(head)
	hits.reverse()
	var marked := false
	for h in hits:
		if int(h.get_string(1)) <= limit:
			head = head.insert(h.get_end(), " ⚠")
			marked = true
	if marked:
		out.text = W("old") + "\n" + head + ("" if cut < 0 else out.text.substr(cut))

# Yillar qo'lda yozilmaydi: collect.py bilan bir xil hisoblanadi
func comtrade(query: String, mine: int) -> Array:
	var now: int = Time.get_date_dict_from_system().year
	for year in [now - 2, now - 3, now - 4]:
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
