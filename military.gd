extends "res://main.gd"
# "Harbiy" bo'limi: byudjet va qo'shin (World Bank), texnika (UNROCA), yadro (SIPRI), mojarolar (UCDP)

const MIL := {
	"MS.MIL.XPND.CD": "spend", "MS.MIL.XPND.GD.ZS": "gdpshare", "MS.MIL.TOTL.P1": "troops",
	"MS.MIL.MPRT.KD": "arms_in", "MS.MIL.XPRT.KD": "arms_out",
}
# SIPRI Yearbook 2026, 2026-yil yanvar holatiga jami zaxira (taxminiy baho)
const NUKES := {"RUS": 5420, "USA": 5042, "CHN": 620, "FRA": 370, "GBR": 225, "IND": 190, "PAK": 170, "ISR": 90, "PRK": 60}
const NUKE_URL := "https://www.sipri.org/media/press-release/2026/increasing-focus-nuclear-weapons-amid-heightened-escalation-risks-new-sipri-yearbook-out-now"
# tartib: uz, en, ru, zh, ko, es
const T := {
	"tab": ["Harbiy", "Military", "Армия", "军事", "군사", "Militar"],
	"spend": ["Harbiy xarajat", "Military spending", "Военные расходы", "军费", "국방비", "Gasto militar"],
	"gdpshare": ["YaIMga nisbatan, %", "Share of GDP, %", "Доля ВВП, %", "占GDP %", "GDP 대비 %", "% del PIB"],
	"troops": ["Harbiy xizmatchilar", "Armed forces personnel", "Личный состав", "军人数量", "병력", "Personal militar"],
	"arms_in": ["Qurol importi (SIPRI TIV)", "Arms imports (SIPRI TIV)", "Импорт оружия (TIV)", "武器进口 (TIV)", "무기 수입 (TIV)", "Importación de armas (TIV)"],
	"arms_out": ["Qurol eksporti (SIPRI TIV)", "Arms exports (SIPRI TIV)", "Экспорт оружия (TIV)", "武器出口 (TIV)", "무기 수출 (TIV)", "Exportación de armas (TIV)"],
	"hold": ["Texnika (davlatning BMTga hisoboti)", "Equipment (reported to the UN)", "Техника (отчёт в ООН)", "装备（向联合国申报）", "장비 (UN 신고)", "Equipo (declarado a la ONU)"],
	"none": ["Bu davlat BMTga maʼlumot bermagan yoki hali yigʻilmagan", "Not reported to the UN or not collected yet", "Нет отчёта в ООН или данные ещё не собраны", "未申报或尚未收集", "신고하지 않았거나 아직 수집 전", "Sin informe o aún no recopilado"],
	"bt": ["Tanklar", "Battle tanks", "Танки", "坦克", "전차", "Tanques"],
	"acv": ["Zirhli mashinalar", "Armoured vehicles", "Бронемашины", "装甲车", "장갑차", "Blindados"],
	"lcas": ["Yirik kalibrli artilleriya", "Large-calibre artillery", "Артиллерия", "大口径火炮", "대구경 화포", "Artillería"],
	"ca_gen": ["Jangovar samolyotlar va dronlar", "Combat aircraft and UCAV", "Боевые самолёты и БПЛА", "作战飞机和无人机", "전투기·무인기", "Aviones de combate y drones"],
	"ah_gen": ["Hujum vertolyotlari", "Attack helicopters", "Ударные вертолёты", "攻击直升机", "공격 헬기", "Helicópteros de ataque"],
	"ws": ["Harbiy kemalar", "Warships", "Корабли", "军舰", "군함", "Buques de guerra"],
	"mml_gen": ["Raketa va uchirgichlar", "Missiles and launchers", "Ракеты и пусковые установки", "导弹及发射器", "미사일·발사대", "Misiles y lanzadores"],
	"models": ["Modellar (bosing: Vikipediya, rasmiy manba emas)", "Models (tap: Wikipedia, not official)", "Модели (Википедия, неофициально)", "型号（维基百科，非官方）", "기종 (위키백과, 비공식)", "Modelos (Wikipedia, no oficial)"],
	"nuke": ["Yadro kallaklari (SIPRI bahosi, 2026-yanvar)", "Nuclear warheads (SIPRI estimate, Jan 2026)", "Ядерные боезаряды (оценка SIPRI, 01.2026)", "核弹头（SIPRI估计，2026年1月）", "핵탄두 (SIPRI 추정, 2026.1)", "Ojivas nucleares (SIPRI, ene 2026)"],
	"bombs": ["Oddiy bombalar soni boʻyicha ochiq rasmiy maʼlumot yoʻq.", "There is no open official data on conventional bomb stocks.", "Открытых данных о числе обычных бомб нет.", "常规炸弹数量没有公开官方数据。", "재래식 폭탄 수량의 공개 자료는 없습니다.", "No hay datos oficiales sobre bombas convencionales."],
	"war": ["Qurolli mojarolar (UCDP)", "Armed conflicts (UCDP)", "Вооружённые конфликты (UCDP)", "武装冲突 (UCDP)", "무력 분쟁 (UCDP)", "Conflictos armados (UCDP)"],
	"nowar": ["Qayd etilgan mojaro yoʻq yoki maʼlumot hali yigʻilmagan", "No recorded conflict, or not collected yet", "Конфликтов нет или данные не собраны", "无记录或尚未收集", "기록 없음 또는 수집 전", "Sin conflictos o sin datos"],
}

func M(key: String) -> String:
	return T[key][tr_data.langs.find(lang)]

func _build_ui() -> void:
	super()
	var btn := Button.new()
	btn.text = M("tab")
	btn.toggle_mode = true
	btn.button_group = buttons["budget"].button_group
	btn.custom_minimum_size = Vector2(104, 44)
	btn.pressed.connect(show_military)
	buttons["budget"].get_parent().add_child(btn)

func on_link(meta: Variant) -> void:
	var m := str(meta)
	if m.begins_with("w:"):
		OS.shell_open("https://en.wikipedia.org/w/index.php?search=" + m.substr(2).uri_encode())
	else:
		super(meta)

func show_military() -> void:
	if selected.is_empty():
		return
	var mine := start()
	var wb: Variant = await fetch(WB + "country/%s/indicator/%s?source=2&format=json&per_page=1000&date=2010:2026" % [selected.iso, ";".join(MIL.keys())])
	if mine != ticket:
		return
	var db: Variant = await fetch(DATA + "military.json", DATA + "military.json")
	if mine != ticket:
		return
	var series := {}
	if wb is Array and wb.size() > 1 and wb[1] != null:
		for r in wb[1]:
			if r.value != null:
				if not series.has(r.indicator.id):
					series[r.indicator.id] = []
				series[r.indicator.id].append([int(r.date), float(r.value)])
	var text := ""
	for code in MIL:
		var s: Array = series.get(code, [])
		s.sort_custom(func(a, b): return a[0] < b[0])
		if s.is_empty():
			text += "%s: %s\n" % [M(MIL[code]), L("na")]
			continue
		var v: float = s[-1][1]
		var shown := money(v) if code == "MS.MIL.XPND.CD" else ("%.1f" % v if code == "MS.MIL.XPND.GD.ZS" else "%.0f" % v)
		text += "%s: %s (%d)\n" % [M(MIL[code]), shown, s[-1][0]]
	chart.show_lines(M("spend"), [[M("spend"), Color("ff6b6b"), series.get("MS.MIL.XPND.CD", [])]])
	if NUKES.has(selected.iso):
		text += "\n[b]%s[/b]: %d  [url=%s]SIPRI[/url]\n" % [M("nuke"), NUKES[selected.iso], NUKE_URL]
	var army: Dictionary = db.get("countries", {}).get(selected.iso, {}) if db is Dictionary else {}
	text += "\n[b]%s[/b]\n" % M("hold")
	if army.get("hold", []).is_empty():
		text += M("none") + "\n"
	else:
		for h in army.hold: # [toifa, soni, yil]
			text += "%s: %d (%d)\n" % [M(h[0]), int(h[1]), int(h[2])]
	if not army.get("items", []).is_empty():
		text += "\n[b]%s[/b] %d\n" % [M("models"), int(army.items_year)]
		for i in army.items: # [toifa, soni, nomi]
			text += "%s: [url=w:%s]%s[/url] (%d)\n" % [M(i[0]), i[2], i[2], int(i[1])]
	text += M("bombs") + "\n\n[b]%s[/b]\n" % M("war")
	var wars: Array = db.get("conflicts", {}).get(selected.iso, []) if db is Dictionary else []
	if wars.is_empty():
		text += M("nowar") + "\n"
	for w in wars: # [A tomon, B tomon, hudud, yil]
		text += "• %s — %s (%s, %d)\n" % [w[0], w[1], w[2], int(w[3])]
		marks[selected.iso] = Color(0.45, 0.1, 0.1)
	out.text = text + "\n%s: World Bank (SIPRI, IISS), UNROCA, UCDP/PRIO (CC BY 4.0)" % L("source")
	queue_redraw()
