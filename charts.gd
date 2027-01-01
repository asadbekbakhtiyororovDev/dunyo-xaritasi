extends Control
# Oddiy chiziqli va ustunli grafik
var lines: Array = [] # [nom, rang, [[x_matn, qiymat]]]
var bars: Array = []  # [nom, qiymat, matn]
var heading := ""

func clear() -> void:
	lines = []
	bars = []
	hide()

func show_lines(title: String, data: Array) -> void:
	heading = title
	bars = []
	lines = data.filter(func(l): return l[2].size() > 1)
	visible = not lines.is_empty()
	custom_minimum_size.y = 190
	queue_redraw()

func show_bars(title: String, data: Array) -> void:
	heading = title
	lines = []
	bars = data.slice(0, 6)
	visible = not bars.is_empty()
	custom_minimum_size.y = 34 + bars.size() * 30
	queue_redraw()

func text(pos: Vector2, s: String, color := Color.WHITE, width := -1.0) -> void:
	draw_string(get_theme_default_font(), pos, s, HORIZONTAL_ALIGNMENT_LEFT, width, 14, color)

func _draw() -> void:
	text(Vector2(0, 14), heading)
	if not bars.is_empty():
		var top: float = 0.0
		for b in bars:
			top = maxf(top, b[1])
		for i in bars.size():
			var y := 26.0 + i * 30
			var w: float = (size.x * 0.4) * bars[i][1] / maxf(top, 1e-9)
			text(Vector2(0, y + 17), bars[i][0], Color.WHITE, size.x * 0.36)
			draw_rect(Rect2(size.x * 0.38, y + 4, maxf(w, 2), 16), Color(1, 1, 1, 0.85))
			text(Vector2(size.x * 0.38 + w + 8, y + 17), bars[i][2])
		return
	var lo := INF
	var hi := -INF
	var keys := {}
	for l in lines:
		for p in l[2]:
			keys[p[0]] = true
			lo = minf(lo, p[1])
			hi = maxf(hi, p[1])
	if keys.is_empty():
		return
	var xs: Array = keys.keys()
	xs.sort()
	lo = minf(lo, 0.0) if lo < hi * 0.5 else lo * 0.95
	if hi - lo < 1e-9:
		hi = lo + 1.0
	var r := Rect2(48, 26, size.x - 56, size.y - 68)
	for k in 3:
		var y := r.end.y - r.size.y * k / 2.0
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(1, 1, 1, 0.18), 1.0)
		var v := lo + (hi - lo) * k / 2.0
		text(Vector2(0, y + 5), String.humanize_size(int(v)) if v > 1e6 else "%.0f" % v, Color(1, 1, 1, 0.6))
	for l in lines:
		var pts := PackedVector2Array()
		for p in l[2]:
			var x := r.position.x + r.size.x * xs.find(p[0]) / maxf(xs.size() - 1, 1.0)
			pts.append(Vector2(x, r.end.y - r.size.y * (p[1] - lo) / (hi - lo)))
		draw_polyline(pts, l[1], 2.0, true)
	text(Vector2(r.position.x, r.end.y + 18), str(xs[0]), Color(1, 1, 1, 0.6))
	text(Vector2(r.end.x - 70, r.end.y + 18), str(xs[-1]), Color(1, 1, 1, 0.6))
	var x := 0.0
	for l in lines:
		draw_rect(Rect2(x, size.y - 12, 10, 10), l[1])
		text(Vector2(x + 14, size.y - 2), l[0])
		x += 28 + get_theme_default_font().get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
