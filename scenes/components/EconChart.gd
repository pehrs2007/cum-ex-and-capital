class_name EconChart
extends Control

## Lightweight pixel-art econometric plotting canvas for QuantLab.exe.
## Supports:
## - "LINES": Up to 3 overlaid time-series lines + optional shaded particles / vertical event line
## - "BARS": Autocorrelation (ACF) or Return Histogram with optional Gaussian overlay curve
## - "NIC": Asymmetric News Impact Curve (shock r_{t-1} on X-axis vs conditional vol on Y-axis)

var mode: String = "LINES" # LINES, BARS, NIC
var title: String = ""
var x_label: String = ""
var y_label: String = ""

# Series data
var lines: Array[Dictionary] = [] # [{name, data: PackedFloat64Array, color: Color, dashed: bool}]
var bars: PackedFloat64Array = PackedFloat64Array()
var bar_color: Color = ThemeHelper.COL_CYAN
var bar_ref_curve: PackedFloat64Array = PackedFloat64Array()
var bar_ref_color: Color = ThemeHelper.COL_RED
var bar_zero_line: bool = false
var bar_conf_band: float = 0.0 # +/- 1.96/sqrt(T) band for ACF

# Optional particle cloud for SV Bootstrap Particle Filter: Array of Vector2(t_norm, val)
var particles: PackedVector2Array = PackedVector2Array()
var event_idx: int = -1
var event_label: String = ""

# NIC data
var nic_shocks: PackedFloat64Array = PackedFloat64Array()
var nic_vals_a: PackedFloat64Array = PackedFloat64Array()
var nic_vals_b: PackedFloat64Array = PackedFloat64Array()
var nic_label_a: String = ""
var nic_label_b: String = ""


func _ready() -> void:
	clip_contents = true
	custom_minimum_size = Vector2(300.0, 170.0)


func set_lines(p_title: String, p_lines: Array[Dictionary], p_event_idx: int = -1, p_event_lbl: String = "", p_particles: PackedVector2Array = PackedVector2Array()) -> void:
	mode = "LINES"
	title = p_title
	lines = p_lines
	event_idx = p_event_idx
	event_label = p_event_lbl
	particles = p_particles
	queue_redraw()


func set_bars(p_title: String, p_bars: PackedFloat64Array, p_col: Color, p_zero_line: bool = false, p_conf_band: float = 0.0, p_ref_curve: PackedFloat64Array = PackedFloat64Array()) -> void:
	mode = "BARS"
	title = p_title
	bars = p_bars
	bar_color = p_col
	bar_zero_line = p_zero_line
	bar_conf_band = p_conf_band
	bar_ref_curve = p_ref_curve
	queue_redraw()


func set_nic(p_title: String, shocks: PackedFloat64Array, vals_a: PackedFloat64Array, lbl_a: String, vals_b: PackedFloat64Array, lbl_b: String) -> void:
	mode = "NIC"
	title = p_title
	nic_shocks = shocks
	nic_vals_a = vals_a
	nic_label_a = lbl_a
	nic_vals_b = vals_b
	nic_label_b = lbl_b
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 40.0 or h < 40.0:
		return

	# Crisp CRT plot background
	draw_rect(Rect2(Vector2.ZERO, size), ThemeHelper.COL_BG, true)
	draw_rect(Rect2(Vector2.ZERO, size), ThemeHelper.COL_BORDER, false, 1.0)

	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(8.0, 15.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeHelper.COL_GOLD)

	var pad_l: float = 42.0
	var pad_r: float = 10.0
	var pad_t: float = 24.0
	var pad_b: float = 18.0
	var pw: float = maxf(20.0, w - pad_l - pad_r)
	var ph: float = maxf(20.0, h - pad_t - pad_b)

	# Subtle grid
	var grid_col := Color(0.18, 0.22, 0.28, 0.7)
	for g: int in range(5):
		var gy: float = pad_t + (float(g) / 4.0) * ph
		draw_line(Vector2(pad_l, gy), Vector2(pad_l + pw, gy), grid_col, 1.0)

	match mode:
		"LINES":
			_draw_lines_mode(font, pad_l, pad_t, pw, ph)
		"BARS":
			_draw_bars_mode(font, pad_l, pad_t, pw, ph)
		"NIC":
			_draw_nic_mode(font, pad_l, pad_t, pw, ph)


func _draw_lines_mode(font: Font, pad_l: float, pad_t: float, pw: float, ph: float) -> void:
	if lines.is_empty():
		return
	var min_v: float = 1e18
	var max_v: float = -1e18
	var max_n: int = 2
	for s: Dictionary in lines:
		var arr: PackedFloat64Array = s["data"]
		max_n = maxi(max_n, arr.size())
		for v: float in arr:
			if v < min_v:
				min_v = v
			if v > max_v:
				max_v = v
	for pt: Vector2 in particles:
		min_v = minf(min_v, pt.y)
		max_v = maxf(max_v, pt.y)

	var span: float = maxf(0.00001, max_v - min_v)
	min_v -= span * 0.08
	max_v += span * 0.08
	span = maxf(0.00001, max_v - min_v)

	# Y-axis labels
	for g: int in range(3):
		var frac: float = float(g) / 2.0
		var gy: float = pad_t + frac * ph
		var gv: float = max_v - frac * span
		draw_string(font, Vector2(4.0, gy + 4.0), _fmt_val(gv), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeHelper.COL_MUTED)

	# Optional particle cloud (for Bootstrap Particle Filter)
	if not particles.is_empty():
		var p_col := Color(0.35, 0.72, 0.90, 0.26)
		for pt: Vector2 in particles:
			var px: float = pad_l + clampf(pt.x, 0.0, 1.0) * pw
			var py: float = pad_t + (1.0 - clampf((pt.y - min_v) / span, 0.0, 1.0)) * ph
			draw_rect(Rect2(px - 1.0, py - 1.0, 2.0, 2.0), p_col, true)

	# Optional vertical shock/event line
	if event_idx >= 0 and max_n > 1:
		var ex: float = pad_l + (float(event_idx) / float(max_n - 1)) * pw
		draw_line(Vector2(ex, pad_t), Vector2(ex, pad_t + ph), ThemeHelper.COL_RED, 1.5)
		if event_label != "":
			draw_string(font, Vector2(minf(ex + 4.0, pad_l + pw - 90.0), pad_t + 11.0), event_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeHelper.COL_RED)

	# Draw series polylines + legend
	var leg_x: float = pad_l + pw - 8.0
	for s_idx: int in range(lines.size() - 1, -1, -1):
		var s: Dictionary = lines[s_idx]
		var arr: PackedFloat64Array = s["data"]
		var col: Color = s["color"]
		var n: int = arr.size()
		if n >= 2:
			var poly := PackedVector2Array()
			poly.resize(n)
			for i: int in range(n):
				var x: float = pad_l + (float(i) / float(max_n - 1)) * pw
				var y: float = pad_t + (1.0 - (arr[i] - min_v) / span) * ph
				poly[i] = Vector2(x, y)
			draw_polyline(poly, col, 1.6, false)

		var nm: String = String(s.get("name", ""))
		if nm != "":
			var tw: float = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			leg_x -= (tw + 14.0)
			draw_rect(Rect2(leg_x, 8.0, 7.0, 7.0), col, true)
			draw_string(font, Vector2(leg_x + 10.0, 15.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeHelper.COL_TEXT)


func _draw_bars_mode(font: Font, pad_l: float, pad_t: float, pw: float, ph: float) -> void:
	var n: int = bars.size()
	if n == 0:
		return
	var min_v: float = 0.0 if not bar_zero_line else -0.35
	var max_v: float = 0.001
	for v: float in bars:
		min_v = minf(min_v, v)
		max_v = maxf(max_v, v)
	for v: float in bar_ref_curve:
		max_v = maxf(max_v, v)
	if bar_conf_band > 0.0:
		max_v = maxf(max_v, bar_conf_band * 1.5)
		min_v = minf(min_v, -bar_conf_band * 1.5)
	max_v *= 1.12
	var span: float = maxf(0.0001, max_v - min_v)

	var zero_y: float = pad_t + (1.0 - (0.0 - min_v) / span) * ph
	draw_line(Vector2(pad_l, zero_y), Vector2(pad_l + pw, zero_y), ThemeHelper.COL_MUTED, 1.0)

	# Y-axis labels
	draw_string(font, Vector2(4.0, pad_t + 5.0), _fmt_val(max_v), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeHelper.COL_MUTED)
	draw_string(font, Vector2(4.0, pad_t + ph), _fmt_val(min_v), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeHelper.COL_MUTED)

	# 95% confidence band for ACF
	if bar_conf_band > 0.0:
		var y_hi: float = pad_t + (1.0 - (bar_conf_band - min_v) / span) * ph
		var y_lo: float = pad_t + (1.0 - (-bar_conf_band - min_v) / span) * ph
		draw_dashed_line(Vector2(pad_l, y_hi), Vector2(pad_l + pw, y_hi), ThemeHelper.COL_GOLD, 1.0, 4.0)
		draw_dashed_line(Vector2(pad_l, y_lo), Vector2(pad_l + pw, y_lo), ThemeHelper.COL_GOLD, 1.0, 4.0)

	var step: float = pw / float(n)
	var bw: float = maxf(2.0, step * 0.72)
	for i: int in range(n):
		var vx: float = pad_l + float(i) * step + (step - bw) * 0.5
		var vy: float = pad_t + (1.0 - (bars[i] - min_v) / span) * ph
		var top_y: float = minf(vy, zero_y)
		var bh: float = maxf(1.5, absf(vy - zero_y))
		draw_rect(Rect2(vx, top_y, bw, bh), bar_color, true)

	# Optional Gaussian reference curve overlay
	if bar_ref_curve.size() >= 2:
		var rn: int = bar_ref_curve.size()
		var poly := PackedVector2Array()
		poly.resize(rn)
		for i: int in range(rn):
			var rx: float = pad_l + (float(i) / float(rn - 1)) * pw
			var ry: float = pad_t + (1.0 - (bar_ref_curve[i] - min_v) / span) * ph
			poly[i] = Vector2(rx, ry)
		draw_polyline(poly, bar_ref_color, 2.0, false)
		draw_string(font, Vector2(pad_l + pw - 108.0, 15.0), "Red = Gaussian N(0,s2)", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, bar_ref_color)


func _draw_nic_mode(font: Font, pad_l: float, pad_t: float, pw: float, ph: float) -> void:
	var n: int = nic_shocks.size()
	if n < 2:
		return
	var min_v: float = 1e18
	var max_v: float = -1e18
	for v: float in nic_vals_a:
		min_v = minf(min_v, v)
		max_v = maxf(max_v, v)
	for v: float in nic_vals_b:
		min_v = minf(min_v, v)
		max_v = maxf(max_v, v)
	var span: float = maxf(0.00001, max_v - min_v)
	min_v = maxf(0.0, min_v - span * 0.08)
	max_v += span * 0.12
	span = maxf(0.00001, max_v - min_v)

	# Center vertical axis at shock = 0
	var mid_x: float = pad_l + pw * 0.5
	draw_line(Vector2(mid_x, pad_t), Vector2(mid_x, pad_t + ph), ThemeHelper.COL_MUTED, 1.0)
	draw_string(font, Vector2(pad_l + 4.0, pad_t + ph + 13.0), "-6% Bad News", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeHelper.COL_RED)
	draw_string(font, Vector2(mid_x - 8.0, pad_t + ph + 13.0), "0%", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeHelper.COL_MUTED)
	draw_string(font, Vector2(pad_l + pw - 74.0, pad_t + ph + 13.0), "+6% Good News", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeHelper.COL_GREEN)

	var poly_a := PackedVector2Array()
	var poly_b := PackedVector2Array()
	poly_a.resize(n)
	poly_b.resize(n)
	for i: int in range(n):
		var x: float = pad_l + (float(i) / float(n - 1)) * pw
		poly_a[i] = Vector2(x, pad_t + (1.0 - (nic_vals_a[i] - min_v) / span) * ph)
		poly_b[i] = Vector2(x, pad_t + (1.0 - (nic_vals_b[i] - min_v) / span) * ph)

	draw_polyline(poly_b, ThemeHelper.COL_MUTED, 1.5, false)
	draw_polyline(poly_a, ThemeHelper.COL_GOLD, 2.0, false)
	draw_string(font, Vector2(pad_l + pw - 190.0, 15.0), "%s (Gold) vs %s (Gray)" % [nic_label_a, nic_label_b], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeHelper.COL_TEXT)


func _fmt_val(v: float) -> String:
	if absf(v) >= 10.0:
		return "%.1f" % v
	if absf(v) >= 0.1:
		return "%.2f" % v
	return "%.4f" % v
