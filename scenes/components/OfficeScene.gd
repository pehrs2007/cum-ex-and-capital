class_name OfficeScene
extends Control

## Full-screen first-person cozy pixel-art office desk.
## Uses res://assets/office_desk.png with crisp nearest-neighbor rendering,
## smooth camera zoom/pan tweens on click, subtle first-person mouse parallax,
## and lightweight cozy 60 FPS animations (coffee steam, floating dust motes,
## warm brass desk lamp, day/night window ambiance, PC tower LED, and click ripples).

signal desk_item_clicked(action_id: String)
signal cozy_toast(message: String)

const BG_TEX: Texture2D = preload("res://assets/office_desk.png")

# Camera transform state (smoothly tweened on click + subtle parallax)
var _cam_scale: float = 1.0
var _cam_focus: Vector2 = Vector2(0.5, 0.5) # Normalized focus point (0..1)
var _cam_tween: Tween
var _parallax: Vector2 = Vector2.ZERO
var _target_parallax: Vector2 = Vector2.ZERO
var _is_zoomed: bool = false

# Cozy animation state
var _time: float = 0.0
var _lamp_on: bool = true
var _lamp_alpha: float = 1.0
var _hovered_id: String = ""
var _hover_alpha: Dictionary = {} # action_id -> float (0..1 smooth fade)
var _click_ripples: Array[Dictionary] = [] # {pos: Vector2, age: float, col: Color}
var _steam_bursts: Array[Dictionary] = [] # Extra cozy steam puffs when coffee clicked
var _dust_motes: Array[Dictionary] = []

# Normalized (0..1) interactive desk hotspots matching assets/office_desk.png
var _hotspots: Array[Dictionary] = [
	{
		"id": "MARKETS",
		"label": "MONITOR — Market Quotes",
		"rect": Rect2(0.270, 0.175, 0.280, 0.455),
		"focus": Vector2(0.415, 0.380),
		"zoom": 1.62,
	},
	{
		"id": "TRADE",
		"label": "KEYBOARD & PAD — Order Ticket",
		"rect": Rect2(0.285, 0.695, 0.415, 0.245),
		"focus": Vector2(0.440, 0.460),
		"zoom": 1.48,
	},
	{
		"id": "DESK",
		"label": "WOODEN IN-TRAY — Corporate Actions",
		"rect": Rect2(0.745, 0.280, 0.230, 0.365),
		"focus": Vector2(0.845, 0.460),
		"zoom": 1.52,
	},
	{
		"id": "PORTFOLIO",
		"label": "DESK PHONE — Book & Compliance",
		"rect": Rect2(0.015, 0.550, 0.170, 0.265),
		"focus": Vector2(0.145, 0.650),
		"zoom": 1.48,
	},
	{
		"id": "CALENDAR",
		"label": "DESK CALENDAR — Skip to Next Ex-Date",
		"rect": Rect2(0.108, 0.420, 0.098, 0.145),
		"focus": Vector2(0.5, 0.5),
		"zoom": 1.0,
	},
	{
		"id": "COFFEE",
		"label": "COFFEE MUG — Take a Sip",
		"rect": Rect2(0.180, 0.655, 0.092, 0.175),
		"focus": Vector2(0.5, 0.5),
		"zoom": 1.0,
	},
	{
		"id": "LAMP",
		"label": "BRASS LAMP — Toggle Light",
		"rect": Rect2(0.010, 0.095, 0.180, 0.330),
		"focus": Vector2(0.5, 0.5),
		"zoom": 1.0,
	},
]


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	for hs: Dictionary in _hotspots:
		_hover_alpha[String(hs["id"])] = 0.0
	_init_dust_motes()


func _init_dust_motes() -> void:
	_dust_motes.clear()
	for i: int in range(14):
		_dust_motes.append({
			"x": 0.56 + fmod(float(i) * 0.173, 0.42),
			"y": 0.05 + fmod(float(i) * 0.291, 0.72),
			"speed": 0.010 + fmod(float(i) * 0.007, 0.012),
			"phase": float(i) * 1.13,
			"size": 2.0 if (i % 3 == 0) else 1.5,
		})


func zoom_to_target(action_id: String) -> void:
	var target_focus: Vector2 = Vector2(0.5, 0.5)
	var target_zoom: float = 1.0
	for hs: Dictionary in _hotspots:
		if String(hs["id"]) == action_id:
			target_focus = hs["focus"]
			target_zoom = float(hs["zoom"])
			break
	_is_zoomed = (target_zoom > 1.01)
	_hovered_id = ""
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_animate_camera(target_focus, target_zoom, 0.30)


func zoom_out_to_desk() -> void:
	_is_zoomed = false
	_animate_camera(Vector2(0.5, 0.5), 1.0, 0.26)


func _animate_camera(target_focus: Vector2, target_zoom: float, duration: float) -> void:
	if _cam_tween != null and _cam_tween.is_valid():
		_cam_tween.kill()
	_cam_tween = create_tween()
	_cam_tween.set_parallel(true)
	_cam_tween.set_trans(Tween.TRANS_CUBIC)
	_cam_tween.set_ease(Tween.EASE_OUT)
	_cam_tween.tween_property(self, "_cam_scale", target_zoom, duration)
	_cam_tween.tween_property(self, "_cam_focus", target_focus, duration)


func _process(delta: float) -> void:
	_time += delta

	# Smooth first-person mouse parallax (disabled while zoomed into an app)
	var desired_p: Vector2 = Vector2.ZERO if _is_zoomed else _target_parallax
	_parallax = _parallax.lerp(desired_p, minf(1.0, delta * 6.0))

	# Smooth lamp glow fade
	var target_lamp: float = 1.0 if _lamp_on else 0.0
	_lamp_alpha = lerpf(_lamp_alpha, target_lamp, minf(1.0, delta * 8.0))

	# Smooth hover highlight fades
	for hid: String in _hover_alpha.keys():
		var target_h: float = 1.0 if (hid == _hovered_id and not _is_zoomed) else 0.0
		_hover_alpha[hid] = lerpf(float(_hover_alpha[hid]), target_h, minf(1.0, delta * 12.0))

	# Advance click ripples
	var active_ripples: Array[Dictionary] = []
	for rip: Dictionary in _click_ripples:
		rip["age"] = float(rip["age"]) + delta
		if float(rip["age"]) < 0.42:
			active_ripples.append(rip)
	_click_ripples = active_ripples

	# Advance coffee sip steam bursts
	var active_bursts: Array[Dictionary] = []
	for b: Dictionary in _steam_bursts:
		b["age"] = float(b["age"]) + delta
		if float(b["age"]) < 1.35:
			active_bursts.append(b)
	_steam_bursts = active_bursts

	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if _is_zoomed:
		return

	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if size.x > 1.0 and size.y > 1.0:
			var norm_m: Vector2 = Vector2(mm.position.x / size.x, mm.position.y / size.y)
			_target_parallax = (norm_m - Vector2(0.5, 0.5)) * Vector2(-12.0, -7.0)
		var uv: Vector2 = _screen_to_uv(mm.position)
		var found: String = ""
		for hs: Dictionary in _hotspots:
			if (hs["rect"] as Rect2).has_point(uv):
				found = String(hs["id"])
				break
		if found != _hovered_id:
			_hovered_id = found
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if found != "" else Control.CURSOR_ARROW

	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var uv: Vector2 = _screen_to_uv(mb.position)
			for hs: Dictionary in _hotspots:
				if (hs["rect"] as Rect2).has_point(uv):
					var hid: String = String(hs["id"])
					_spawn_click_ripple(uv, ThemeHelper.COL_GOLD)
					_handle_hotspot_click(hid)
					accept_event()
					return


func _handle_hotspot_click(hid: String) -> void:
	match hid:
		"LAMP":
			_lamp_on = not _lamp_on
			cozy_toast.emit("Desk lamp switched %s." % ("on" if _lamp_on else "off"))
		"COFFEE":
			for i: int in range(6):
				_steam_bursts.append({
					"age": -float(i) * 0.06,
					"dx": randf_range(-0.014, 0.014),
					"speed": randf_range(0.06, 0.10),
				})
			cozy_toast.emit("Fresh black coffee. Quiet morning at the Frankfurt desk.")
		"CALENDAR":
			MarketEngine.skip_to_next_ex_div()
			cozy_toast.emit("Advanced calendar to upcoming dividend ex-date.")
		_:
			zoom_to_target(hid)
			desk_item_clicked.emit(hid)


func _spawn_click_ripple(uv: Vector2, col: Color) -> void:
	_click_ripples.append({"uv": uv, "age": 0.0, "col": col})


func _get_draw_rect() -> Rect2:
	# Maintain full coverage with smooth camera scale, focus pan, and subtle parallax
	var base_w: float = size.x * 1.03 # Slight overscan so parallax never shows edges
	var base_h: float = size.y * 1.03
	var scaled_w: float = base_w * _cam_scale
	var scaled_h: float = base_h * _cam_scale

	var fx: float = _cam_focus.x * scaled_w
	var fy: float = _cam_focus.y * scaled_h
	var pos_x: float = (size.x * 0.5) - fx + _parallax.x
	var pos_y: float = (size.y * 0.5) - fy + _parallax.y

	# Clamp edges so background always fills viewport cleanly
	pos_x = clampf(pos_x, size.x - scaled_w, 0.0)
	pos_y = clampf(pos_y, size.y - scaled_h, 0.0)
	return Rect2(Vector2(pos_x, pos_y), Vector2(scaled_w, scaled_h))


func _screen_to_uv(screen_pos: Vector2) -> Vector2:
	var r: Rect2 = _get_draw_rect()
	if r.size.x <= 1.0 or r.size.y <= 1.0:
		return Vector2(-1.0, -1.0)
	return Vector2((screen_pos.x - r.position.x) / r.size.x, (screen_pos.y - r.position.y) / r.size.y)


func _uv_to_screen(uv: Vector2, draw_r: Rect2) -> Vector2:
	return draw_r.position + Vector2(uv.x * draw_r.size.x, uv.y * draw_r.size.y)


func _draw() -> void:
	if size.x < 10.0 or size.y < 10.0:
		return

	var dr: Rect2 = _get_draw_rect()

	# 1. Crisp first-person pixel-art desk backdrop
	draw_texture_rect(BG_TEX, dr, false)

	# 2. Live subtle monitor screen activity (green/amber flicker & cursor when market open)
	_draw_monitor_activity(dr)

	# 3. PC tower blinking HDD LED & desk phone status LED
	_draw_hardware_leds(dr)

	# 4. In-tray subtle golden pulse when §45a WHT vouchers are ready to file
	_draw_intray_indicator(dr)

	# 5. Cozy rising coffee steam (ambient + click bursts)
	_draw_coffee_steam(dr)

	# 6. Daytime window sunbeam & gently drifting dust motes
	_draw_daylight_and_motes(dr)

	# 7. Warm brass desk lamp golden glow
	_draw_lamp_glow(dr)

	# 8. Smooth hover highlights & floating tooltip labels
	if not _is_zoomed:
		_draw_hover_highlights(dr)

	# 9. Smooth click ripple feedback
	for rip: Dictionary in _click_ripples:
		var age: float = float(rip["age"])
		var t: float = clampf(age / 0.42, 0.0, 1.0)
		var ease_t: float = 1.0 - pow(1.0 - t, 3.0)
		var p: Vector2 = _uv_to_screen(rip["uv"], dr)
		var col: Color = rip["col"]
		col.a = (1.0 - t) * 0.75
		draw_arc(p, 8.0 + ease_t * 34.0, 0.0, TAU, 24, col, 2.0, true)


func _draw_monitor_activity(dr: Rect2) -> void:
	if not MarketEngine.is_equity_market_open():
		# Subtle dim screen tint after market hours
		var scr: Rect2 = Rect2(
			_uv_to_screen(Vector2(0.287, 0.205), dr),
			Vector2(0.250 * dr.size.x, 0.308 * dr.size.y)
		)
		draw_rect(scr, Color(0.05, 0.08, 0.14, 0.22), true)
		return

	# Subtle live blinking cursor / spreadsheet cells inside the monitor window
	var pulse: float = 0.5 + 0.5 * sin(_time * 3.5)
	var cell_pos: Vector2 = _uv_to_screen(Vector2(0.365, 0.345), dr)
	draw_rect(Rect2(cell_pos, Vector2(0.022 * dr.size.x, 0.014 * dr.size.y)), Color(0.22, 0.80, 0.46, 0.28 * pulse), true)
	var cell2: Vector2 = _uv_to_screen(Vector2(0.415, 0.395), dr)
	draw_rect(Rect2(cell2, Vector2(0.030 * dr.size.x, 0.012 * dr.size.y)), Color(0.90, 0.68, 0.25, 0.24 * (1.0 - pulse)), true)


func _draw_hardware_leds(dr: Rect2) -> void:
	# Dell PC tower power LED (steady soft blue-white) + HDD activity LED (flickering green)
	var pwr: Vector2 = _uv_to_screen(Vector2(0.607, 0.478), dr)
	draw_rect(Rect2(pwr, Vector2(3.0 * _cam_scale, 3.0 * _cam_scale)), Color(0.55, 0.85, 1.0, 0.85), true)
	if fmod(_time * 7.0, 3.0) < 0.8:
		var hdd: Vector2 = _uv_to_screen(Vector2(0.607, 0.494), dr)
		draw_rect(Rect2(hdd, Vector2(3.0 * _cam_scale, 2.5 * _cam_scale)), Color(0.25, 0.90, 0.48, 0.85), true)

	# Desk phone status LED (green normally, subtle warm amber pulse when compliance >= 55%)
	var heat: float = SettlementEngine.audit_heat
	var led_col: Color = ThemeHelper.COL_GREEN
	if heat >= 55.0:
		var blink: float = 0.4 + 0.6 * absf(sin(_time * 3.2))
		led_col = ThemeHelper.COL_GOLD if heat < 85.0 else ThemeHelper.COL_RED
		led_col.a = blink
	else:
		led_col.a = 0.75
	var phone_led: Vector2 = _uv_to_screen(Vector2(0.123, 0.603), dr)
	draw_rect(Rect2(phone_led, Vector2(4.0 * _cam_scale, 3.0 * _cam_scale)), led_col, true)


func _draw_intray_indicator(dr: Rect2) -> void:
	var ready_certs: int = 0
	for deal: Dictionary in SettlementEngine.active_deals:
		if String(deal["status"]) == "CERTS_ISSUED":
			ready_certs += 1
	if ready_certs <= 0:
		return

	# Gentle golden glow along the middle manila folder in the wooden in-tray
	var pulse: float = 0.35 + 0.65 * (0.5 + 0.5 * sin(_time * 3.0))
	var folder_r: Rect2 = Rect2(
		_uv_to_screen(Vector2(0.790, 0.435), dr),
		Vector2(0.155 * dr.size.x, 0.055 * dr.size.y)
	)
	draw_rect(folder_r, Color(0.95, 0.78, 0.32, 0.20 * pulse), true)
	draw_rect(folder_r, Color(0.95, 0.78, 0.32, 0.75 * pulse), false, 1.5)

	# Small crisp badge pill on tray corner
	var bpos: Vector2 = _uv_to_screen(Vector2(0.925, 0.300), dr)
	draw_rect(Rect2(bpos, Vector2(22.0, 18.0)), ThemeHelper.COL_GREEN.darkened(0.25), true)
	draw_rect(Rect2(bpos, Vector2(22.0, 18.0)), ThemeHelper.COL_TEXT, false, 1.0)
	draw_string(ThemeDB.fallback_font, bpos + Vector2(6.0, 13.0), str(ready_certs), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeHelper.COL_TEXT)


func _draw_coffee_steam(dr: Rect2) -> void:
	var cup_top: Vector2 = _uv_to_screen(Vector2(0.232, 0.672), dr)
	# 7 cozy curling steam wisps
	for i: int in range(7):
		var cycle: float = fmod(_time * 0.34 + float(i) * 0.143, 1.0)
		var rise: float = cycle * 0.115 * dr.size.y
		var sway: float = sin(_time * 1.9 + float(i) * 1.7 + cycle * 4.0) * 6.0 * _cam_scale
		var alpha: float = sin(cycle * PI) * 0.34
		var sz: float = (4.0 + cycle * 7.0) * _cam_scale
		var p: Vector2 = cup_top + Vector2(sway + (float(i % 3) - 1.0) * 5.0 * _cam_scale, -rise)
		draw_rect(Rect2(p - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz * 0.7)), Color(0.96, 0.94, 0.90, alpha), true)

	# Extra steam puffs when coffee mug was clicked
	for b: Dictionary in _steam_bursts:
		var age: float = float(b["age"])
		if age < 0.0:
			continue
		var t: float = clampf(age / 1.35, 0.0, 1.0)
		var rise: float = t * float(b["speed"]) * 1.6 * dr.size.y
		var sway: float = float(b["dx"]) * dr.size.x * t * 2.5 + sin(t * 7.0) * 5.0
		var sz: float = (5.0 + t * 10.0) * _cam_scale
		var alpha: float = sin(t * PI) * 0.52
		var p: Vector2 = cup_top + Vector2(sway, -rise)
		draw_rect(Rect2(p - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz * 0.75)), Color(1.0, 0.98, 0.92, alpha), true)


func _draw_daylight_and_motes(dr: Rect2) -> void:
	var hour: int = MarketEngine.current_tick % 24

	# Subtle room day/night color grading
	if hour >= 19 or hour < 6:
		# Cozy evening / night twilight blue tint
		draw_rect(dr, Color(0.06, 0.10, 0.22, 0.34), true)
	elif hour >= 16 and hour < 19:
		# Warm golden hour afternoon tint
		draw_rect(dr, Color(0.95, 0.62, 0.25, 0.10), true)
	elif hour >= 6 and hour < 9:
		# Soft morning rose-gold tint
		draw_rect(dr, Color(0.92, 0.74, 0.56, 0.07), true)

	# Sunbeams & floating dust motes during daytime (07:00..17:59)
	if hour >= 7 and hour < 18:
		var beam_col := Color(1.0, 0.96, 0.82, 0.055)
		var poly := PackedVector2Array([
			_uv_to_screen(Vector2(0.70, 0.02), dr),
			_uv_to_screen(Vector2(0.98, 0.02), dr),
			_uv_to_screen(Vector2(0.84, 0.88), dr),
			_uv_to_screen(Vector2(0.52, 0.88), dr),
		])
		draw_colored_polygon(poly, beam_col)

		for m: Dictionary in _dust_motes:
			var mx: float = fmod(float(m["x"]) - _time * float(m["speed"]) * 0.35 + 1.0, 0.44) + 0.54
			var my: float = fmod(float(m["y"]) + _time * float(m["speed"]) * 0.55, 0.78) + 0.04
			var wobble: float = sin(_time * 1.4 + float(m["phase"])) * 0.008
			var alpha: float = 0.20 + 0.25 * (0.5 + 0.5 * sin(_time * 1.8 + float(m["phase"])))
			var pos: Vector2 = _uv_to_screen(Vector2(mx + wobble, my), dr)
			var sz: float = float(m["size"]) * _cam_scale
			draw_rect(Rect2(pos, Vector2(sz, sz)), Color(1.0, 0.96, 0.80, alpha), true)


func _draw_lamp_glow(dr: Rect2) -> void:
	if _lamp_alpha <= 0.01:
		return
	var hour: int = MarketEngine.current_tick % 24
	var is_evening: bool = (hour >= 17 or hour < 8)
	var strength: float = _lamp_alpha * (1.0 if is_evening else 0.55)
	var flicker: float = 0.96 + 0.04 * sin(_time * 4.2)
	var bulb: Vector2 = _uv_to_screen(Vector2(0.155, 0.255), dr)

	# Soft layered warm golden light cone from brass lamp
	draw_circle(bulb, 44.0 * _cam_scale, Color(1.0, 0.88, 0.52, 0.14 * strength * flicker))
	draw_circle(bulb + Vector2(8.0 * _cam_scale, 38.0 * _cam_scale), 95.0 * _cam_scale, Color(1.0, 0.82, 0.42, 0.09 * strength * flicker))
	draw_circle(bulb + Vector2(18.0 * _cam_scale, 105.0 * _cam_scale), 160.0 * _cam_scale, Color(1.0, 0.78, 0.36, 0.06 * strength * flicker))


func _draw_hover_highlights(dr: Rect2) -> void:
	var font: Font = ThemeDB.fallback_font
	for hs: Dictionary in _hotspots:
		var hid: String = String(hs["id"])
		var a: float = float(_hover_alpha.get(hid, 0.0))
		if a <= 0.02:
			continue
		var r_uv: Rect2 = hs["rect"]
		var p0: Vector2 = _uv_to_screen(r_uv.position, dr)
		var sz: Vector2 = Vector2(r_uv.size.x * dr.size.x, r_uv.size.y * dr.size.y)
		var sr: Rect2 = Rect2(p0, sz)

		# Soft warm highlight fill + crisp corner brackets
		draw_rect(sr, Color(1.0, 0.90, 0.58, 0.12 * a), true)
		var col := Color(1.0, 0.86, 0.48, 0.90 * a)
		var cl: float = 12.0
		# Top-left
		draw_line(p0, p0 + Vector2(cl, 0), col, 2.0)
		draw_line(p0, p0 + Vector2(0, cl), col, 2.0)
		# Top-right
		draw_line(p0 + Vector2(sz.x, 0), p0 + Vector2(sz.x - cl, 0), col, 2.0)
		draw_line(p0 + Vector2(sz.x, 0), p0 + Vector2(sz.x, cl), col, 2.0)
		# Bottom-left
		draw_line(p0 + Vector2(0, sz.y), p0 + Vector2(cl, sz.y), col, 2.0)
		draw_line(p0 + Vector2(0, sz.y), p0 + Vector2(0, sz.y - cl), col, 2.0)
		# Bottom-right
		draw_line(p0 + sz, p0 + sz - Vector2(cl, 0), col, 2.0)
		draw_line(p0 + sz, p0 + sz - Vector2(0, cl), col, 2.0)

		# Floating pixel-art tooltip pill
		if a > 0.25:
			var lbl: String = String(hs["label"])
			var tw: float = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 14.0
			var tx: float = clampf(p0.x + (sz.x - tw) * 0.5, 8.0, size.x - tw - 8.0)
			var ty: float = maxf(44.0, p0.y - 24.0)
			var pill := Rect2(Vector2(tx, ty), Vector2(tw, 20.0))
			draw_rect(pill, Color(0.08, 0.09, 0.11, 0.90 * a), true)
			draw_rect(pill, Color(0.90, 0.68, 0.25, 0.85 * a), false, 1.0)
			draw_string(font, Vector2(tx + 7.0, ty + 14.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.93, 0.88, a))
