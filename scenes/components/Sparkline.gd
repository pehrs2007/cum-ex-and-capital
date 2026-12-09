class_name Sparkline
extends Control

## Lightweight custom _draw() sparkline for mobile market ticker rows.

var points: PackedFloat64Array = PackedFloat64Array()
var line_color: Color = ThemeHelper.COL_GREEN


func set_data(prices: PackedFloat64Array, is_positive: bool) -> void:
	points = prices
	line_color = ThemeHelper.COL_GREEN if is_positive else ThemeHelper.COL_RED
	queue_redraw()


func _draw() -> void:
	if points.size() < 2:
		return
	var w: float = size.x
	var h: float = size.y
	if w <= 2.0 or h <= 2.0:
		return

	var min_v: float = points[0]
	var max_v: float = points[0]
	for p: float in points:
		if p < min_v:
			min_v = p
		if p > max_v:
			max_v = p
	var span: float = maxf(0.00001, max_v - min_v)
	var pad_y: float = 3.0
	var usable_h: float = maxf(2.0, h - pad_y * 2.0)

	var poly: PackedVector2Array = PackedVector2Array()
	var count: int = points.size()
	for i: int in range(count):
		var x: float = (float(i) / float(count - 1)) * w
		var norm: float = (points[i] - min_v) / span
		var y: float = pad_y + (1.0 - norm) * usable_h
		poly.append(Vector2(x, y))

	draw_polyline(poly, line_color, 1.5, false)
