class_name OfficeScene
extends Control

## Crisp procedural pixel-art institutional Frankfurt equity-finance office.
## Renders a cached 320x96 nearest-neighbor pixel canvas for zero-overhead WebGL performance,
## with subtle 4 FPS animations (skyline day/night cycle, typing coworkers, monitor tickers,
## coffee steam, desk lamp, and clickable workstation hotspots).

signal desk_item_clicked(tab_id: String)

const PIX_W: int = 320
const PIX_H: int = 96

var _bg_tex: ImageTexture
var _anim_accum: float = 0.0
var _anim_frame: int = 0
var _hovered_id: String = ""
var _active_tab: String = "MARKETS"

# Interactive desk hotspots in 320x96 pixel coordinates
var _hotspots: Array[Dictionary] = [
	{"id": "PORTFOLIO", "label": "DESK PHONE / BOOK", "rect": Rect2(14, 54, 48, 36)},
	{"id": "MARKETS", "label": "TERMINAL QUOTES", "rect": Rect2(68, 32, 88, 38)},
	{"id": "TRADE", "label": "ORDER TICKET PAD", "rect": Rect2(158, 62, 50, 30)},
	{"id": "DESK", "label": "IN-TRAY / CLEARING", "rect": Rect2(212, 54, 52, 34)},
]


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(320.0, 128.0)
	_bake_static_office()


func set_active_tab(tab_id: String) -> void:
	if _active_tab != tab_id:
		_active_tab = tab_id
		queue_redraw()


func _process(delta: float) -> void:
	_anim_accum += delta
	if _anim_accum >= 0.25:
		_anim_accum = 0.0
		_anim_frame = (_anim_frame + 1) % 64
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		var p: Vector2 = _to_pixel_coords(mm.position)
		var found: String = ""
		for hs: Dictionary in _hotspots:
			if (hs["rect"] as Rect2).has_point(p):
				found = String(hs["id"])
				break
		if found != _hovered_id:
			_hovered_id = found
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if found != "" else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var p: Vector2 = _to_pixel_coords(mb.position)
			for hs: Dictionary in _hotspots:
				if (hs["rect"] as Rect2).has_point(p):
					desk_item_clicked.emit(String(hs["id"]))
					accept_event()
					return


func _to_pixel_coords(local_pos: Vector2) -> Vector2:
	if size.x <= 1.0 or size.y <= 1.0:
		return Vector2.ZERO
	return Vector2(local_pos.x * float(PIX_W) / size.x, local_pos.y * float(PIX_H) / size.y)


func _bake_static_office() -> void:
	var img: Image = Image.create(PIX_W, PIX_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0)) # Transparent where sky shows through window

	# Palette (muted, realistic corporate Frankfurt bank office)
	var col_ceil := Color("b8bbb6")
	var col_ceil_grid := Color("9fa39e")
	var col_light := Color("eef3ea")
	var col_wall := Color("cfd1cc")
	var col_wall_shade := Color("b4b7b1")
	var col_trim := Color("596068")
	var col_frame := Color("3b424a")
	var col_glass := Color("8ca1ad", 0.35)
	var col_desk_top := Color("73573f")
	var col_desk_mid := Color("5c4430")
	var col_desk_edge := Color("3f2d1f")
	var col_blotter := Color("242b33")
	var col_cab := Color("8e9499")
	var col_cab_dark := Color("697077")
	var col_mon_case := Color("2e3338")
	var col_mon_bevel := Color("495159")
	var col_mon_scr := Color("12191e")
	var col_paper := Color("e8e6dc")
	var col_wood_tray := Color("4f3622")

	# 1. Ceiling (y: 0..9)
	_fill_rect(img, 0, 0, PIX_W, 10, col_ceil)
	for x: int in range(0, PIX_W, 32):
		_fill_rect(img, x, 0, 1, 10, col_ceil_grid)
	_fill_rect(img, 0, 9, PIX_W, 1, col_ceil_grid)
	# Recessed fluorescent panels
	for lx: int in [36, 144, 252]:
		_fill_rect(img, lx, 2, 28, 5, col_light)
		_fill_rect(img, lx, 2, 28, 1, Color("ffffff"))

	# 2. Back wall (leave window opening x: 10..104, y: 14..54 transparent for live sky)
	_fill_rect(img, 0, 10, PIX_W, 4, col_wall)
	_fill_rect(img, 0, 14, 10, 46, col_wall)
	_fill_rect(img, 104, 14, PIX_W - 104, 46, col_wall)
	_fill_rect(img, 0, 54, 104, 6, col_wall_shade)
	# Subtle dado rail / wall wainscoting
	_fill_rect(img, 104, 48, PIX_W - 104, 12, col_wall_shade)
	_fill_rect(img, 104, 47, PIX_W - 104, 1, col_trim)

	# 3. Window aluminum frame & mullions (x: 10..104, y: 14..54)
	_stroke_rect(img, 9, 13, 96, 42, col_frame)
	_fill_rect(img, 41, 14, 2, 40, col_frame)
	_fill_rect(img, 73, 14, 2, 40, col_frame)
	_fill_rect(img, 10, 54, 94, 2, col_trim) # Window sill

	# 4. Office Whiteboard (x: 112..164, y: 16..42)
	_fill_rect(img, 112, 16, 52, 26, Color("e6e8e4"))
	_stroke_rect(img, 112, 16, 52, 26, col_trim)
	# Faint schedule / chart lines on whiteboard
	_fill_rect(img, 116, 20, 18, 1, Color("708294"))
	_fill_rect(img, 116, 23, 14, 1, Color("9ba7b2"))
	_fill_rect(img, 116, 26, 20, 1, Color("9ba7b2"))
	# Tiny trend line on whiteboard
	for i: int in range(14):
		var wy: int = 36 - int(sin(float(i) * 0.45) * 4.0 + float(i) * 0.35)
		img.set_pixel(142 + i, clampi(wy, 20, 39), Color("4c7899"))
	_fill_rect(img, 115, 42, 46, 2, col_trim) # Marker tray

	# 5. Glass partition into adjacent trading floor (x: 172..248, y: 14..56)
	_fill_rect(img, 172, 14, 76, 42, Color("9aa6ad")) # Distant office wall
	_fill_rect(img, 172, 34, 76, 22, Color("7f8a91")) # Cubicle divider behind glass
	# Distant coworker desks & CRT backs
	_fill_rect(img, 180, 38, 22, 10, Color("5a626a"))
	_fill_rect(img, 214, 38, 22, 10, Color("5a626a"))
	_fill_rect(img, 186, 32, 10, 7, Color("3c434a")) # Distant monitor 1
	_fill_rect(img, 220, 32, 10, 7, Color("3c434a")) # Distant monitor 2
	# Glass sheen stripes & aluminum framing
	_fill_rect(img, 172, 14, 76, 42, col_glass)
	_stroke_rect(img, 172, 14, 76, 42, col_frame)
	_fill_rect(img, 210, 14, 2, 42, col_frame)

	# 6. Filing cabinets + Potted Ficus + Shredder (right side x: 254..316)
	# Tall 3-drawer filing cabinet
	_fill_rect(img, 256, 22, 26, 38, col_cab)
	_stroke_rect(img, 256, 22, 26, 38, col_frame)
	for dy: int in [25, 36, 47]:
		_fill_rect(img, 259, dy, 20, 9, col_cab_dark)
		_fill_rect(img, 266, dy + 2, 6, 2, Color("d4c49c")) # Label holder
		_fill_rect(img, 267, dy + 6, 4, 1, Color("30353a")) # Handle
	# Potted plant
	_fill_rect(img, 290, 44, 12, 12, Color("8c4d36")) # Pot
	_fill_rect(img, 289, 43, 14, 2, Color("a15b42"))
	_fill_rect(img, 295, 34, 2, 10, Color("4c3828")) # Stem
	_fill_rect(img, 288, 26, 16, 10, Color("3d6b47")) # Leaves
	_fill_rect(img, 291, 22, 10, 6, Color("4d8258"))
	_fill_rect(img, 290, 29, 6, 4, Color("2e5236"))
	# Office paper shredder (tucked right)
	_fill_rect(img, 304, 42, 13, 16, Color("434950"))
	_fill_rect(img, 305, 43, 11, 2, Color("25292e")) # Paper slot
	_fill_rect(img, 306, 47, 9, 9, Color("363b40"))

	# 7. Foreground Trading Desk (y: 58..96)
	_fill_rect(img, 0, 58, PIX_W, 3, Color("8a6a4e")) # Desk top highlight
	_fill_rect(img, 0, 61, PIX_W, 25, col_desk_top)
	_fill_rect(img, 0, 86, PIX_W, 4, col_desk_mid)
	_fill_rect(img, 0, 90, PIX_W, 6, col_desk_edge)
	# Leather desk blotter
	_fill_rect(img, 76, 65, 132, 20, col_blotter)
	_stroke_rect(img, 76, 65, 132, 20, Color("36404a"))

	# 8. Dual Institutional Monitors (x: 70..154, y: 34..66)
	# Monitor stands
	_fill_rect(img, 88, 60, 8, 6, col_mon_case)
	_fill_rect(img, 83, 65, 18, 2, col_mon_bevel)
	_fill_rect(img, 130, 60, 8, 6, col_mon_case)
	_fill_rect(img, 125, 65, 18, 2, col_mon_bevel)
	# Left Monitor
	_fill_rect(img, 71, 34, 41, 27, col_mon_case)
	_stroke_rect(img, 71, 34, 41, 27, col_mon_bevel)
	_fill_rect(img, 74, 37, 35, 21, col_mon_scr)
	# Right Monitor
	_fill_rect(img, 114, 34, 41, 27, col_mon_case)
	_stroke_rect(img, 114, 34, 41, 27, col_mon_bevel)
	_fill_rect(img, 117, 37, 35, 21, col_mon_scr)

	# 9. Keyboard & Yellow Order Ticket Pad (x: 158..206, y: 66..84)
	_fill_rect(img, 96, 70, 56, 11, Color("c7c5bc")) # Classic mechanical keyboard
	_stroke_rect(img, 96, 70, 56, 11, Color("7d7b73"))
	for ky: int in [72, 75, 78]:
		for kx: int in range(99, 149, 4):
			_fill_rect(img, kx, ky, 3, 2, Color("99978e"))
	# Order pad & pen
	_fill_rect(img, 162, 68, 26, 15, Color("e6d893")) # Legal pad yellow
	_fill_rect(img, 162, 68, 26, 2, Color("94423b")) # Red header strip
	for py: int in [72, 75, 78, 80]:
		_fill_rect(img, 165, py, 20, 1, Color("c7b873"))
	_fill_rect(img, 192, 72, 12, 2, Color("26466d")) # Blue pen

	# 10. Desk Phone & Banker's Lamp (left desk x: 14..62)
	# Banker's desk lamp
	_fill_rect(img, 18, 56, 10, 3, Color("a68b44")) # Brass base
	_fill_rect(img, 22, 44, 2, 12, Color("a68b44")) # Stem
	_fill_rect(img, 16, 40, 14, 5, Color("2c6b47")) # Classic green shade
	# Multi-line desk phone
	_fill_rect(img, 32, 60, 26, 18, Color("2c3138"))
	_stroke_rect(img, 32, 60, 26, 18, Color("48505a"))
	_fill_rect(img, 34, 62, 7, 14, Color("1f2328")) # Handset
	_fill_rect(img, 44, 63, 11, 5, Color("5c756c")) # LCD display
	for by: int in [70, 73]:
		for bx: int in [44, 48, 52]:
			_fill_rect(img, bx, by, 2, 2, Color("808891"))

	# 11. Wooden In-Tray & Clearing Documents (right desk x: 214..262)
	_fill_rect(img, 216, 62, 42, 18, col_wood_tray)
	_stroke_rect(img, 216, 62, 42, 18, Color("382516"))
	_fill_rect(img, 220, 65, 34, 12, col_paper) # Base paper stack
	_fill_rect(img, 223, 68, 20, 1, Color("a8a69e"))
	_fill_rect(img, 223, 71, 26, 1, Color("a8a69e"))
	_fill_rect(img, 223, 74, 16, 1, Color("a8a69e"))

	# 12. Ceramic Coffee Mug (far right desk x: 274..290)
	_fill_rect(img, 276, 66, 11, 12, Color("dedcd2"))
	_fill_rect(img, 287, 69, 3, 6, Color("dedcd2"))
	_fill_rect(img, 287, 70, 2, 4, col_desk_top)
	_fill_rect(img, 277, 67, 9, 2, Color("422c1d")) # Black coffee

	_bg_tex = ImageTexture.create_from_image(img)


func _draw() -> void:
	if _bg_tex == null or size.x < 10.0 or size.y < 10.0:
		return

	var sx: float = size.x / float(PIX_W)
	var sy: float = size.y / float(PIX_H)

	# 1. Dynamic Frankfurt Skyline behind window (x: 10..104, y: 14..54)
	_draw_skyline(sx, sy)

	# 2. Static baked pixel office layer
	draw_texture_rect(_bg_tex, Rect2(Vector2.ZERO, size), false)

	# 3. Dynamic animated pixel details
	_draw_coworkers(sx, sy)
	_draw_monitor_screens(sx, sy)
	_draw_desk_status_details(sx, sy)
	_draw_coffee_steam(sx, sy)

	# 4. Subtle pixel highlight for hovered or active desk workstation object
	var font: Font = ThemeDB.fallback_font
	for hs: Dictionary in _hotspots:
		var hid: String = String(hs["id"])
		var r: Rect2 = hs["rect"]
		var sr: Rect2 = Rect2(r.position.x * sx, r.position.y * sy, r.size.x * sx, r.size.y * sy)
		if hid == _hovered_id:
			draw_rect(sr, Color(0.90, 0.72, 0.30, 0.16), true)
			draw_rect(sr, ThemeHelper.COL_GOLD, false, 1.5)
			var lbl: String = String(hs["label"])
			draw_rect(Rect2(sr.position.x, maxf(2.0, sr.position.y - 16.0), float(lbl.length()) * 6.5 + 8.0, 15.0), Color(0.08, 0.10, 0.12, 0.92), true)
			draw_string(font, Vector2(sr.position.x + 4.0, maxf(13.0, sr.position.y - 4.0)), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeHelper.COL_GOLD)
		elif hid == _active_tab:
			draw_rect(sr, Color(0.33, 0.68, 0.82, 0.35), false, 1.0)


func _draw_skyline(sx: float, sy: float) -> void:
	var hour: int = MarketEngine.current_tick % 24
	var sky_top: Color
	var sky_bot: Color
	var is_night: bool = (hour < 6 or hour >= 20)
	if hour >= 6 and hour < 9:
		sky_top = Color("5a6f8c")
		sky_bot = Color("d99b72")
	elif hour >= 9 and hour < 17:
		sky_top = Color("5986b3")
		sky_bot = Color("a7c4db")
	elif hour >= 17 and hour < 20:
		sky_top = Color("3b486b")
		sky_bot = Color("c97b5d")
	else:
		sky_top = Color("111829")
		sky_bot = Color("1f2c42")

	# 2-band pixel sky
	_px_rect(10, 14, 94, 20, sky_top, sx, sy)
	_px_rect(10, 34, 94, 20, sky_bot, sx, sy)

	# Drifting clouds (daytime) or faint stars (night)
	if not is_night:
		var cx: int = 12 + ((_anim_frame / 2) % 72)
		_px_rect(cx, 18, 12, 3, Color(1.0, 1.0, 1.0, 0.35), sx, sy)
		_px_rect(((cx + 40) % 78) + 12, 23, 9, 2, Color(1.0, 1.0, 1.0, 0.25), sx, sy)
	else:
		for star_pos: Vector2i in [Vector2i(18, 17), Vector2i(32, 21), Vector2i(54, 16), Vector2i(82, 19), Vector2i(95, 22)]:
			_px_rect(star_pos.x, star_pos.y, 1, 1, Color("d8e2f0"), sx, sy)

	# Frankfurt skyscraper silhouettes
	var b_col: Color = Color("26303d") if is_night else Color("5c6b7a")
	var b_hi: Color = Color("1c232e") if is_night else Color("4a5766")
	var towers: Array[Rect2i] = [
		Rect2i(14, 30, 10, 24),
		Rect2i(26, 22, 12, 32), # Main Tower / Commerzbank silhouette
		Rect2i(44, 34, 9, 20),
		Rect2i(56, 26, 13, 28),
		Rect2i(76, 31, 11, 23),
		Rect2i(89, 27, 11, 27),
	]
	for i: int in range(towers.size()):
		var tr: Rect2i = towers[i]
		_px_rect(tr.position.x, tr.position.y, tr.size.x, tr.size.y, b_col if (i % 2 == 0) else b_hi, sx, sy)
		if is_night:
			# Tiny lit skyscraper office windows
			for wy: int in range(tr.position.y + 3, 52, 4):
				for wx: int in range(tr.position.x + 2, tr.position.x + tr.size.x - 2, 3):
					if ((wx * 7 + wy * 13 + i) % 5) != 0:
						_px_rect(wx, wy, 1, 2, Color("d9c073"), sx, sy)


func _draw_coworkers(sx: float, sy: float) -> void:
	# Normal background office analysts sitting behind glass partition
	var market_open: bool = MarketEngine.is_equity_market_open()
	if not market_open and not SettlementEngine.dawn_raid_active:
		return
	var bob1: int = 1 if (_anim_frame % 4) == 0 else 0
	var bob2: int = 1 if ((_anim_frame + 2) % 6) == 0 else 0
	# Analyst 1
	_px_rect(188, 25 + bob1, 5, 5, Color("d4a88c"), sx, sy) # Head
	_px_rect(188, 24 + bob1, 5, 2, Color("3b2c20"), sx, sy) # Hair
	_px_rect(186, 30 + bob1, 9, 8, Color("d9dfe3"), sx, sy) # White shirt
	_px_rect(190, 31 + bob1, 1, 5, Color("294566"), sx, sy) # Tie
	# Analyst 2
	_px_rect(222, 26 + bob2, 5, 5, Color("c9997b"), sx, sy)
	_px_rect(222, 25 + bob2, 5, 2, Color("222226"), sx, sy)
	_px_rect(220, 31 + bob2, 9, 7, Color("465362"), sx, sy) # Charcoal suit

	# If formal audit / search warrant active, show two dark-suited visitors at glass partition
	if SettlementEngine.dawn_raid_active:
		_px_rect(199, 22, 5, 5, Color("cfa48a"), sx, sy)
		_px_rect(197, 27, 9, 14, Color("1c2026"), sx, sy)
		_px_rect(208, 23, 5, 5, Color("c4967a"), sx, sy)
		_px_rect(206, 28, 9, 13, Color("20252c"), sx, sy)


func _draw_monitor_screens(sx: float, sy: float) -> void:
	# Left monitor: scrolling/blinking institutional quote lines
	var is_open: bool = MarketEngine.is_equity_market_open()
	for row: int in range(6):
		var y: int = 39 + row * 3
		var w: int = 12 + ((row * 7 + _anim_frame) % 14)
		var col: Color = ThemeHelper.COL_GREEN if ((row + _anim_frame / 4) % 3 != 0) else ThemeHelper.COL_GOLD
		if not is_open:
			col = Color("465766")
		_px_rect(76, y, w, 1, col, sx, sy)
		_px_rect(98, y, 8, 1, ThemeHelper.COL_MUTED, sx, sy)

	# Right monitor: mini live candlestick bars
	for b: int in range(9):
		var bx: int = 120 + b * 3
		var bh: int = 3 + ((b * 5 + _anim_frame / 2) % 9)
		var by: int = 53 - bh
		var bcol: Color = ThemeHelper.COL_GREEN if ((b + _anim_frame / 8) % 2 == 0) else ThemeHelper.COL_RED
		_px_rect(bx, by, 2, bh, bcol, sx, sy)


func _draw_desk_status_details(sx: float, sy: float) -> void:
	var hour: int = MarketEngine.current_tick % 24
	# Turn on warm banker's lamp glow in late afternoon / evening
	if hour >= 17 or hour < 8:
		_px_rect(15, 45, 16, 11, Color(0.95, 0.80, 0.38, 0.22), sx, sy)
		_px_rect(18, 45, 10, 2, Color("f5e08e"), sx, sy)

	# Desk phone status LED (subtle green normally, subtle amber blink when review index >= 60%)
	var heat: float = SettlementEngine.audit_heat
	var led_col: Color = ThemeHelper.COL_GREEN
	if heat >= 60.0 and (_anim_frame % 4) < 2:
		led_col = ThemeHelper.COL_GOLD if heat < 85.0 else ThemeHelper.COL_RED
	_px_rect(54, 61, 2, 2, led_col, sx, sy)

	# In-tray manila folder when any §45a WHT voucher is ready to file
	var ready_certs: int = 0
	for deal: Dictionary in SettlementEngine.active_deals:
		if String(deal["status"]) == "CERTS_ISSUED":
			ready_certs += 1
	if ready_certs > 0:
		_px_rect(222, 63, 30, 12, Color("d4b472"), sx, sy) # Manila folder
		_px_rect(222, 61, 12, 2, Color("d4b472"), sx, sy) # Folder tab
		_px_rect(246, 65, 3, 2, ThemeHelper.COL_GREEN, sx, sy) # Tiny green status clip

	# Subtle BZSt inquiry envelope on desk corner when review index >= 50%
	if heat >= 50.0:
		_px_rect(256, 76, 14, 9, Color("d6c9a8"), sx, sy)
		_px_rect(258, 78, 8, 1, Color("6e5d46"), sx, sy)
		_px_rect(258, 81, 10, 1, Color("8f4a44"), sx, sy)


func _draw_coffee_steam(sx: float, sy: float) -> void:
	var phase: int = _anim_frame % 8
	var y1: int = 64 - (phase / 2)
	var x1: int = 279 + (1 if (phase % 4) < 2 else 0)
	_px_rect(x1, y1, 1, 2, Color(0.92, 0.94, 0.96, 0.45), sx, sy)
	_px_rect(283 - (1 if (phase % 4) < 2 else 0), y1 - 2, 1, 2, Color(0.92, 0.94, 0.96, 0.30), sx, sy)


func _px_rect(x: int, y: int, w: int, h: int, col: Color, sx: float, sy: float) -> void:
	draw_rect(Rect2(float(x) * sx, float(y) * sy, float(w) * sx, float(h) * sy), col, true)


static func _fill_rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	var x0: int = clampi(x, 0, PIX_W)
	var y0: int = clampi(y, 0, PIX_H)
	var x1: int = clampi(x + w, 0, PIX_W)
	var y1: int = clampi(y + h, 0, PIX_H)
	for py: int in range(y0, y1):
		for px: int in range(x0, x1):
			if col.a < 0.999:
				img.set_pixel(px, py, img.get_pixel(px, py).blend(col))
			else:
				img.set_pixel(px, py, col)


static func _stroke_rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	_fill_rect(img, x, y, w, 1, col)
	_fill_rect(img, x, y + h - 1, w, 1, col)
	_fill_rect(img, x, y, 1, h, col)
	_fill_rect(img, x + w - 1, y, 1, h, col)
