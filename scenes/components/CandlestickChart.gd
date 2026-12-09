class_name CandlestickChart
extends Control

## Custom _draw() interactive candlestick chart supporting:
## - 1-finger pan (scrubbing historical candles with crosshair & OHLCV readout)
## - 2-finger pinch-to-zoom (plus programmatic zoom_in / zoom_out for desktop buttons)
## - Volume histogram, 12-period EMA line, current price dashed line, and Ex-Div markers.

var symbol: String = "DBK"
var candles: Array = []

var visible_count: int = 48
var min_visible: int = 16
var max_visible: int = 140
var scroll_offset: int = 0 # Number of candles shifted left from the latest bar

var _active_touches: Dictionary = {} # touch_index -> Vector2
var _is_mouse_dragging: bool = false
var _last_drag_x: float = 0.0
var _last_pinch_dist: float = 0.0
var _crosshair_active: bool = false
var _crosshair_pos: Vector2 = Vector2.ZERO
var _pan_pixel_accum: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	custom_minimum_size = Vector2(300.0, 260.0)


func set_symbol_and_candles(sym: String, candle_list: Array) -> void:
	if sym != symbol:
		symbol = sym
		scroll_offset = 0
		_crosshair_active = false
	candles = candle_list
	var max_scroll: int = maxi(0, candles.size() - visible_count)
	scroll_offset = clampi(scroll_offset, 0, max_scroll)
	queue_redraw()


func zoom_in() -> void:
	visible_count = clampi(int(round(float(visible_count) * 0.8)), min_visible, max_visible)
	var max_scroll: int = maxi(0, candles.size() - visible_count)
	scroll_offset = clampi(scroll_offset, 0, max_scroll)
	queue_redraw()


func zoom_out() -> void:
	visible_count = clampi(int(round(float(visible_count) * 1.25)), min_visible, max_visible)
	var max_scroll: int = maxi(0, candles.size() - visible_count)
	scroll_offset = clampi(scroll_offset, 0, max_scroll)
	queue_redraw()


func reset_view() -> void:
	visible_count = 48
	scroll_offset = 0
	_crosshair_active = false
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			_active_touches[st.index] = st.position
			if _active_touches.size() == 1:
				_crosshair_active = true
				_crosshair_pos = st.position
				_pan_pixel_accum = 0.0
			elif _active_touches.size() == 2:
				_last_pinch_dist = _get_pinch_distance()
		else:
			_active_touches.erase(st.index)
			if _active_touches.is_empty():
				_crosshair_active = false
		queue_redraw()
		accept_event()

	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		_active_touches[sd.index] = sd.position
		if _active_touches.size() == 1:
			_crosshair_active = true
			_crosshair_pos = sd.position
			_apply_pan_delta(sd.relative.x)
		elif _active_touches.size() >= 2:
			var dist: float = _get_pinch_distance()
			if _last_pinch_dist > 10.0 and dist > 10.0:
				var factor: float = _last_pinch_dist / dist
				visible_count = clampi(int(round(float(visible_count) * factor)), min_visible, max_visible)
				var max_scroll: int = maxi(0, candles.size() - visible_count)
				scroll_offset = clampi(scroll_offset, 0, max_scroll)
			_last_pinch_dist = dist
		queue_redraw()
		accept_event()

	elif event is InputEventMagnifyGesture:
		var mg: InputEventMagnifyGesture = event
		if mg.factor > 0.01:
			visible_count = clampi(int(round(float(visible_count) / mg.factor)), min_visible, max_visible)
			var max_scroll: int = maxi(0, candles.size() - visible_count)
			scroll_offset = clampi(scroll_offset, 0, max_scroll)
			queue_redraw()
			accept_event()

	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_is_mouse_dragging = mb.pressed
			_last_drag_x = mb.position.x
			_crosshair_active = mb.pressed
			_crosshair_pos = mb.position
			_pan_pixel_accum = 0.0
			queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_in()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_out()

	elif event is InputEventMouseMotion and _is_mouse_dragging:
		var mm: InputEventMouseMotion = event
		var dx: float = mm.position.x - _last_drag_x
		_last_drag_x = mm.position.x
		_crosshair_active = true
		_crosshair_pos = mm.position
		_apply_pan_delta(dx)
		queue_redraw()


func _get_pinch_distance() -> float:
	var keys: Array = _active_touches.keys()
	if keys.size() < 2:
		return 0.0
	var p1: Vector2 = _active_touches[keys[0]]
	var p2: Vector2 = _active_touches[keys[1]]
	return p1.distance_to(p2)


func _apply_pan_delta(dx: float) -> void:
	var chart_w: float = maxf(40.0, size.x - 66.0)
	var candle_step: float = chart_w / float(maxi(1, visible_count))
	_pan_pixel_accum += dx
	var shift_bars: int = int(_pan_pixel_accum / maxf(2.0, candle_step))
	if shift_bars != 0:
		_pan_pixel_accum -= float(shift_bars) * candle_step
		var max_scroll: int = maxi(0, candles.size() - visible_count)
		scroll_offset = clampi(scroll_offset + shift_bars, 0, max_scroll)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 40.0 or h < 40.0:
		return

	# Background & frame
	draw_rect(Rect2(Vector2.ZERO, size), ThemeHelper.COL_BG, true)
	draw_rect(Rect2(Vector2.ZERO, size), ThemeHelper.COL_BORDER, false, 1.0)

	if candles.is_empty():
		return

	var pad_top: float = 28.0
	var pad_bottom: float = 22.0
	var pad_left: float = 6.0
	var pad_right: float = 66.0
	var chart_w: float = maxf(20.0, w - pad_left - pad_right)
	var price_h: float = maxf(40.0, (h - pad_top - pad_bottom) * 0.78)
	var vol_top: float = pad_top + price_h + 6.0
	var vol_h: float = maxf(16.0, h - pad_bottom - vol_top)

	var total_n: int = candles.size()
	var end_idx: int = maxi(1, total_n - scroll_offset)
	var start_idx: int = maxi(0, end_idx - visible_count)
	var count: int = end_idx - start_idx
	if count <= 0:
		return

	var min_p: float = 1e18
	var max_p: float = -1e18
	var max_vol: float = 1.0
	for i: int in range(start_idx, end_idx):
		var c: Dictionary = candles[i]
		min_p = minf(min_p, float(c["low"]))
		max_p = maxf(max_p, float(c["high"]))
		max_vol = maxf(max_vol, float(c["volume"]))

	var p_span: float = maxf(0.0001, max_p - min_p)
	min_p -= p_span * 0.06
	max_p += p_span * 0.06
	p_span = maxf(0.0001, max_p - min_p)

	var font: Font = ThemeDB.fallback_font
	var grid_col: Color = Color(0.14, 0.19, 0.27, 0.65)

	# Horizontal price grid lines & right-axis labels
	for g: int in range(5):
		var frac: float = float(g) / 4.0
		var gy: float = pad_top + frac * price_h
		var gp: float = max_p - frac * p_span
		draw_line(Vector2(pad_left, gy), Vector2(pad_left + chart_w, gy), grid_col, 1.0)
		draw_string(
			font,
			Vector2(pad_left + chart_w + 4.0, gy + 4.0),
			ThemeHelper.format_price(gp),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			11,
			ThemeHelper.COL_MUTED
		)

	# Compute 12-period EMA across slice
	var ema_pts: PackedVector2Array = PackedVector2Array()
	var ema_val: float = float(candles[start_idx]["close"])
	var alpha: float = 2.0 / 13.0

	var step_x: float = chart_w / float(count)
	var body_w: float = clampf(step_x * 0.65, 2.0, 14.0)

	for idx: int in range(count):
		var c: Dictionary = candles[start_idx + idx]
		var o: float = float(c["open"])
		var hi: float = float(c["high"])
		var lo: float = float(c["low"])
		var cl: float = float(c["close"])
		var vol: float = float(c["volume"])
		var is_bull: bool = cl >= o
		var col: Color = ThemeHelper.COL_GREEN if is_bull else ThemeHelper.COL_RED

		var cx: float = pad_left + (float(idx) + 0.5) * step_x
		var y_o: float = pad_top + (1.0 - (o - min_p) / p_span) * price_h
		var y_c: float = pad_top + (1.0 - (cl - min_p) / p_span) * price_h
		var y_h: float = pad_top + (1.0 - (hi - min_p) / p_span) * price_h
		var y_l: float = pad_top + (1.0 - (lo - min_p) / p_span) * price_h

		# Ex-Dividend vertical marker
		if bool(c.get("ex_div", false)):
			draw_line(Vector2(cx, pad_top), Vector2(cx, pad_top + price_h), ThemeHelper.COL_GOLD, 1.5)
			draw_string(font, Vector2(cx - 12.0, pad_top + 12.0), "EX", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeHelper.COL_GOLD)

		# Wick
		draw_line(Vector2(cx, y_h), Vector2(cx, y_l), col, 1.5)
		# Body
		var top_y: float = minf(y_o, y_c)
		var rect_h: float = maxf(2.0, absf(y_c - y_o))
		draw_rect(Rect2(cx - body_w * 0.5, top_y, body_w, rect_h), col, true)

		# Volume bar
		var vh: float = (vol / max_vol) * vol_h
		var vcol: Color = Color(col.r, col.g, col.b, 0.35)
		draw_rect(Rect2(cx - body_w * 0.5, vol_top + vol_h - vh, body_w, vh), vcol, true)

		# EMA point
		ema_val = cl * alpha + ema_val * (1.0 - alpha)
		var y_ema: float = pad_top + (1.0 - (ema_val - min_p) / p_span) * price_h
		ema_pts.append(Vector2(cx, y_ema))

	if ema_pts.size() >= 2:
		draw_polyline(ema_pts, ThemeHelper.COL_CYAN, 1.5, false)

	# Latest price dashed line
	var last_c: Dictionary = candles[end_idx - 1]
	var last_p: float = float(last_c["close"])
	var y_last: float = clampf(pad_top + (1.0 - (last_p - min_p) / p_span) * price_h, pad_top, pad_top + price_h)
	draw_dashed_line(Vector2(pad_left, y_last), Vector2(pad_left + chart_w, y_last), ThemeHelper.COL_GOLD, 1.0, 5.0)
	draw_rect(Rect2(pad_left + chart_w + 1.0, y_last - 9.0, pad_right - 2.0, 18.0), ThemeHelper.COL_GOLD, true)
	draw_string(font, Vector2(pad_left + chart_w + 4.0, y_last + 4.0), ThemeHelper.format_price(last_p), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeHelper.COL_BG)

	# Crosshair & OHLCV readout bar at top
	var inspect_idx: int = end_idx - 1
	if _crosshair_active:
		var rel_x: float = clampf(_crosshair_pos.x - pad_left, 0.0, chart_w - 1.0)
		var local_i: int = clampi(int(rel_x / step_x), 0, count - 1)
		inspect_idx = start_idx + local_i
		var snap_x: float = pad_left + (float(local_i) + 0.5) * step_x
		var snap_y: float = clampf(_crosshair_pos.y, pad_top, pad_top + price_h)
		draw_line(Vector2(snap_x, pad_top), Vector2(snap_x, h - pad_bottom), Color(1.0, 1.0, 1.0, 0.35), 1.0)
		draw_line(Vector2(pad_left, snap_y), Vector2(pad_left + chart_w, snap_y), Color(1.0, 1.0, 1.0, 0.35), 1.0)

	var ic: Dictionary = candles[inspect_idx]
	var ohlc_text: String = "%s  O:%.2f  H:%.2f  L:%.2f  C:%.2f  EMA12" % [
		symbol, float(ic["open"]), float(ic["high"]), float(ic["low"]), float(ic["close"])
	]
	draw_string(font, Vector2(8.0, 17.0), ohlc_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeHelper.COL_TEXT)
