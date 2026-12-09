extends Control

## First-person institutional workstation shell for Rhein-Main Capital AG.
## Diegetic GUIs dynamically match whatever physical object you click on the desk:
## - Monitor / Keyboard -> Classic Windows 2000/XP Office PC GUI
## - Wooden In-Tray     -> Physical Manila Folder & Cream Bond Paper Dossier
## - Grey Desk Phone    -> Office Phone LCD Header & Printed Risk Ledger

@onready var _office_scene: OfficeScene = $OfficeScene
@onready var _app_backdrop: ColorRect = $AppBackdrop
@onready var _app_window_margin: MarginContainer = $AppWindowMargin
@onready var _app_window: PanelContainer = $AppWindowMargin/AppWindow
@onready var _window_bar: HBoxContainer = $AppWindowMargin/AppWindow/AppWindowVBox/WindowBar
@onready var _top_hud_panel: PanelContainer = $TopHudPanel
@onready var _desk_dock: PanelContainer = $DeskDock

@onready var _views_stack: Control = $AppWindowMargin/AppWindow/AppWindowVBox/ViewsStack
@onready var _markets_view: MarketsView = $AppWindowMargin/AppWindow/AppWindowVBox/ViewsStack/MarketsView
@onready var _trade_view: TradeView = $AppWindowMargin/AppWindow/AppWindowVBox/ViewsStack/TradeView
@onready var _desk_view: Control = $AppWindowMargin/AppWindow/AppWindowVBox/ViewsStack/CumExDeskView
@onready var _portfolio_view: Control = $AppWindowMargin/AppWindow/AppWindowVBox/ViewsStack/PortfolioView
var _quant_lab_view: QuantLabView
var _mail_view: MailView

var _active_tab: String = "MARKETS"
var _panel_open: bool = false
var _last_speed_mult: int = -1
var _last_hud_ms: int = 0
var _dock_buttons: Dictionary = {}
var _speed_buttons: Dictionary = {}
var _panel_tween: Tween
var _toast_tween: Tween

# Diegetic window header containers (swapped depending on PC / Paper / Phone)
var _pc_header: VBoxContainer
var _pc_title_lbl: Label
var _pc_btn_mail: Button
var _pc_btn_quotes: Button
var _pc_btn_order: Button
var _pc_btn_quant: Button
var _paper_header: PanelContainer
var _paper_title_lbl: Label
var _phone_header: PanelContainer
var _phone_lcd_lbl: Label

var _nw_lbl: Label
var _time_lbl: Label
var _heat_lbl: Label
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _alert_banner: Label

var _modal_backdrop: ColorRect
var _modal_title: Label
var _modal_body: Label
var _modal_actions: VBoxContainer

var _tutorial_panel: PanelContainer
var _tutorial_step_lbl: Label
var _tutorial_body_lbl: Label
var _tutorial_next_btn: Button
var _tutorial_active: bool = false
var _tutorial_step: int = 0


func _ready() -> void:
	_build_top_hud()
	_build_diegetic_headers()
	_build_desk_dock()
	_build_toast()
	_build_modal_overlay()

	_app_backdrop.gui_input.connect(_on_backdrop_input)

	_office_scene.desk_item_clicked.connect(_open_app_tab)
	_office_scene.cozy_toast.connect(_show_toast)
	_markets_view.asset_selected.connect(_on_asset_selected)
	MarketEngine.market_updated.connect(_on_hud_signal)
	MarketEngine.margin_call_triggered.connect(_on_margin_call)
	MarketEngine.rug_pull_occurred.connect(_on_rug_pull)
	SettlementEngine.settlement_updated.connect(func() -> void:
		_check_mail_triggers()
		_refresh_hud(true)
	)
	SettlementEngine.dawn_raid_triggered.connect(_on_dawn_raid)

	var is_fresh: bool = true
	if SaveManager.has_save():
		is_fresh = not SaveManager.load_game()

	_set_active_view_nodes("MARKETS")
	_refresh_hud(true)
	if is_fresh:
		_show_toast("New email from Dr. Klaus Weber — Click Mail (3) for desk orientation.")


func _ensure_quant_lab() -> QuantLabView:
	if _quant_lab_view == null:
		_quant_lab_view = QuantLabView.new()
		_quant_lab_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_quant_lab_view.visible = false
		_views_stack.add_child(_quant_lab_view)
		_quant_lab_view.module_certified.connect(func(_idx: int, total: int) -> void:
			_show_toast("Econometrics Module Certified! Curriculum Progress: %d / 6" % total)
			_check_mail_triggers()
			_refresh_hud(true)
		)
	return _quant_lab_view


func _ensure_mail_view() -> MailView:
	if _mail_view == null:
		_mail_view = MailView.new()
		_mail_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_mail_view.visible = false
		_views_stack.add_child(_mail_view)
		_mail_view.unread_changed.connect(func(_c: int) -> void: _refresh_hud(true))
		_mail_view.jump_requested.connect(func(target_tab: String, quant_mod: int) -> void:
			if target_tab == "QUANTLAB" and quant_mod >= 0:
				_ensure_quant_lab().open_module(quant_mod)
			_open_app_tab(target_tab)
		)
	return _mail_view


func _check_mail_triggers() -> void:
	var cert_n: int = _quant_lab_view.get_certified_count() if _quant_lab_view != null else 0
	var subj: String = _ensure_mail_view().check_progress_triggers(cert_n)
	if subj != "":
		_show_toast("New email from Dr. Weber: %s" % subj)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and ke.keycode == KEY_ESCAPE and _panel_open:
			_close_app_panel()
			get_viewport().set_input_as_handled()


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and _panel_open:
			_close_app_panel()


func _on_hud_signal() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_hud_ms < 150:
		return
	_refresh_hud(false)


func _build_top_hud() -> void:
	_top_hud_panel.add_theme_stylebox_override(
		"panel",
		ThemeHelper.make_panel_style(Color(0.075, 0.086, 0.106, 0.88), ThemeHelper.COL_BORDER, 0, 1, 5)
	)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	_top_hud_panel.add_child(vb)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)

	var title_lbl := Label.new()
	title_lbl.text = "RHEIN-MAIN CAPITAL AG"
	title_lbl.add_theme_font_size_override("font_size", 11)
	title_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	row.add_child(title_lbl)

	_nw_lbl = Label.new()
	_nw_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nw_lbl.add_theme_font_size_override("font_size", 11)
	_nw_lbl.add_theme_color_override("font_color", ThemeHelper.COL_TEXT)
	row.add_child(_nw_lbl)

	_time_lbl = Label.new()
	_time_lbl.add_theme_font_size_override("font_size", 11)
	_time_lbl.add_theme_color_override("font_color", ThemeHelper.COL_CYAN)
	row.add_child(_time_lbl)

	_heat_lbl = Label.new()
	_heat_lbl.add_theme_font_size_override("font_size", 11)
	row.add_child(_heat_lbl)

	var speeds: Array[Dictionary] = [
		{"label": "||", "mult": 0},
		{"label": "1x", "mult": 1},
		{"label": "5x", "mult": 5},
		{"label": "20x", "mult": 20},
	]
	for sp: Dictionary in speeds:
		var mult: int = int(sp["mult"])
		var b := Button.new()
		b.text = String(sp["label"])
		b.custom_minimum_size = Vector2(30.0, 22.0)
		b.add_theme_font_size_override("font_size", 10)
		b.pressed.connect(func() -> void:
			_bounce_control(b)
			MarketEngine.set_speed(mult)
			_update_speed_styles()
		)
		row.add_child(b)
		_speed_buttons[mult] = b

	var btn_skip := Button.new()
	btn_skip.text = ">> Ex-Date"
	btn_skip.custom_minimum_size = Vector2(78.0, 22.0)
	btn_skip.add_theme_font_size_override("font_size", 10)
	ThemeHelper.style_button(btn_skip, ThemeHelper.COL_GOLD.darkened(0.68), ThemeHelper.COL_GOLD, ThemeHelper.COL_TEXT)
	btn_skip.pressed.connect(func() -> void:
		_bounce_control(btn_skip)
		MarketEngine.skip_to_next_ex_div()
	)
	row.add_child(btn_skip)

	var btn_guide := Button.new()
	btn_guide.text = "? Mail"
	btn_guide.custom_minimum_size = Vector2(54.0, 22.0)
	btn_guide.add_theme_font_size_override("font_size", 10)
	ThemeHelper.style_button(btn_guide, ThemeHelper.COL_CYAN.darkened(0.72), ThemeHelper.COL_CYAN, ThemeHelper.COL_TEXT)
	btn_guide.pressed.connect(func() -> void:
		_bounce_control(btn_guide)
		_open_app_tab("MAIL")
	)
	row.add_child(btn_guide)

	_alert_banner = Label.new()
	_alert_banner.visible = false
	_alert_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert_banner.add_theme_font_size_override("font_size", 10)
	_alert_banner.add_theme_color_override("font_color", ThemeHelper.COL_RED)
	vb.add_child(_alert_banner)

	_update_speed_styles()


func _build_diegetic_headers() -> void:
	# 1. Classic Office PC OS Header (Windows 2000 / XP style titlebar + toolbar)
	_pc_header = VBoxContainer.new()
	_pc_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pc_header.add_theme_constant_override("separation", 3)
	_window_bar.add_child(_pc_header)

	var title_bar := PanelContainer.new()
	title_bar.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_PC_TITLE, ThemeHelper.COL_PC_DARK, 0, 1, 4))
	_pc_header.add_child(title_bar)

	var tb_hb := HBoxContainer.new()
	tb_hb.add_theme_constant_override("separation", 4)
	title_bar.add_child(tb_hb)

	_pc_title_lbl = Label.new()
	_pc_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pc_title_lbl.add_theme_font_size_override("font_size", 11)
	_pc_title_lbl.add_theme_color_override("font_color", Color.WHITE)
	tb_hb.add_child(_pc_title_lbl)

	for sym: String in ["_", "[]", "X"]:
		var wb := Button.new()
		wb.text = sym
		wb.custom_minimum_size = Vector2(22.0, 20.0)
		wb.add_theme_font_size_override("font_size", 10)
		ThemeHelper.style_button(wb, ThemeHelper.COL_PC_CHROME, ThemeHelper.COL_PC_DARK, ThemeHelper.COL_INK)
		if sym == "X" or sym == "_":
			wb.pressed.connect(func() -> void:
				_bounce_control(wb)
				_close_app_panel()
			)
		tb_hb.add_child(wb)

	var menu_bar := HBoxContainer.new()
	menu_bar.add_theme_constant_override("separation", 6)
	_pc_header.add_child(menu_bar)

	var menu_lbl := Label.new()
	menu_lbl.text = "File   View   Orders   Market   Help"
	menu_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_lbl.add_theme_font_size_override("font_size", 10)
	menu_lbl.add_theme_color_override("font_color", ThemeHelper.COL_INK)
	menu_bar.add_child(menu_lbl)

	_pc_btn_mail = Button.new()
	_pc_btn_mail.text = "Mail.exe (3)"
	_pc_btn_mail.custom_minimum_size = Vector2(88.0, 22.0)
	_pc_btn_mail.add_theme_font_size_override("font_size", 10)
	_pc_btn_mail.pressed.connect(func() -> void:
		_bounce_control(_pc_btn_mail)
		_open_app_tab("MAIL")
	)
	menu_bar.add_child(_pc_btn_mail)

	_pc_btn_quotes = Button.new()
	_pc_btn_quotes.text = "Quotes.exe"
	_pc_btn_quotes.custom_minimum_size = Vector2(84.0, 22.0)
	_pc_btn_quotes.add_theme_font_size_override("font_size", 10)
	_pc_btn_quotes.pressed.connect(func() -> void:
		_bounce_control(_pc_btn_quotes)
		_open_app_tab("MARKETS")
	)
	menu_bar.add_child(_pc_btn_quotes)

	_pc_btn_order = Button.new()
	_pc_btn_order.text = "OrderTicket.exe"
	_pc_btn_order.custom_minimum_size = Vector2(96.0, 22.0)
	_pc_btn_order.add_theme_font_size_override("font_size", 10)
	_pc_btn_order.pressed.connect(func() -> void:
		_bounce_control(_pc_btn_order)
		_open_app_tab("TRADE")
	)
	menu_bar.add_child(_pc_btn_order)

	_pc_btn_quant = Button.new()
	_pc_btn_quant.text = "QuantLab.exe (0/6)"
	_pc_btn_quant.custom_minimum_size = Vector2(114.0, 22.0)
	_pc_btn_quant.add_theme_font_size_override("font_size", 10)
	_pc_btn_quant.pressed.connect(func() -> void:
		_bounce_control(_pc_btn_quant)
		_open_app_tab("QUANTLAB")
	)
	menu_bar.add_child(_pc_btn_quant)

	# 2. Physical Manila Folder Tab Header (Wooden In-Tray Paper Dossier)
	_paper_header = PanelContainer.new()
	_paper_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paper_header.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_PAPER_ALT, ThemeHelper.COL_MANILA_EDGE, 0, 1, 5))
	_window_bar.add_child(_paper_header)

	var ph_hb := HBoxContainer.new()
	ph_hb.add_theme_constant_override("separation", 8)
	_paper_header.add_child(ph_hb)

	_paper_title_lbl = Label.new()
	_paper_title_lbl.text = "DOSSIER §45a-EStG  |  CLEARSTREAM T+2 CORPORATE ACTIONS & LENDING"
	_paper_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paper_title_lbl.add_theme_font_size_override("font_size", 11)
	_paper_title_lbl.add_theme_color_override("font_color", ThemeHelper.COL_INK)
	ph_hb.add_child(_paper_title_lbl)

	var btn_close_paper := Button.new()
	btn_close_paper.text = "RETURN TO IN-TRAY [ESC]"
	btn_close_paper.custom_minimum_size = Vector2(154.0, 24.0)
	btn_close_paper.add_theme_font_size_override("font_size", 10)
	ThemeHelper.style_button(btn_close_paper, ThemeHelper.COL_PAPER, ThemeHelper.COL_STAMP_NAVY, ThemeHelper.COL_STAMP_NAVY)
	btn_close_paper.pressed.connect(func() -> void:
		_bounce_control(btn_close_paper)
		_close_app_panel()
	)
	ph_hb.add_child(btn_close_paper)

	# 3. Physical Grey Desk Phone LCD Header (Book & Compliance Ledger)
	_phone_header = PanelContainer.new()
	_phone_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_phone_header.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_PHONE_BODY, Color("20252b"), 0, 1, 5))
	_window_bar.add_child(_phone_header)

	var phone_hb := HBoxContainer.new()
	phone_hb.add_theme_constant_override("separation", 8)
	_phone_header.add_child(phone_hb)

	var lcd_panel := PanelContainer.new()
	lcd_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lcd_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_PHONE_LCD, Color("2c362c"), 0, 1, 4))
	phone_hb.add_child(lcd_panel)

	_phone_lcd_lbl = Label.new()
	_phone_lcd_lbl.text = "LINE 1 ACTIVE · EXT. 4412 · RISK, CUSTODY & COMPLIANCE DESK"
	_phone_lcd_lbl.add_theme_font_size_override("font_size", 11)
	_phone_lcd_lbl.add_theme_color_override("font_color", Color("182418"))
	lcd_panel.add_child(_phone_lcd_lbl)

	var btn_hangup := Button.new()
	btn_hangup.text = "HANG UP [ESC]"
	btn_hangup.custom_minimum_size = Vector2(114.0, 24.0)
	btn_hangup.add_theme_font_size_override("font_size", 10)
	ThemeHelper.style_button(btn_hangup, Color(0.58, 0.18, 0.18, 1.0), Color(0.85, 0.40, 0.40, 1.0), Color.WHITE)
	btn_hangup.pressed.connect(func() -> void:
		_bounce_control(btn_hangup)
		_close_app_panel()
	)
	phone_hb.add_child(btn_hangup)


func _apply_diegetic_frame(tab_id: String) -> void:
	var is_pc: bool = (tab_id == "MARKETS" or tab_id == "TRADE" or tab_id == "QUANTLAB" or tab_id == "MAIL")
	var is_paper: bool = (tab_id == "DESK")
	var is_phone: bool = (tab_id == "PORTFOLIO")

	_pc_header.visible = is_pc
	_paper_header.visible = is_paper
	_phone_header.visible = is_phone

	if is_pc:
		_app_window.add_theme_stylebox_override("panel", ThemeHelper.make_bevel_style(ThemeHelper.COL_PC_CHROME, 6, false))
		var exe_name: String = "Quotes.exe"
		if tab_id == "TRADE":
			exe_name = "OrderTicket.exe"
		elif tab_id == "QUANTLAB":
			exe_name = "QuantLab.exe — Financial Econometrics"
		elif tab_id == "MAIL":
			exe_name = "Mail.exe — Inbox (Rhein-Main Capital)"
		_pc_title_lbl.text = "Rhein-Main Workstation v4.3 — [%s]" % exe_name
		ThemeHelper.style_button(
			_pc_btn_mail,
			ThemeHelper.COL_PC_LIGHT if tab_id == "MAIL" else ThemeHelper.COL_PC_CHROME,
			ThemeHelper.COL_PC_DARK,
			ThemeHelper.COL_INK
		)
		ThemeHelper.style_button(
			_pc_btn_quotes,
			ThemeHelper.COL_PC_LIGHT if tab_id == "MARKETS" else ThemeHelper.COL_PC_CHROME,
			ThemeHelper.COL_PC_DARK,
			ThemeHelper.COL_INK
		)
		ThemeHelper.style_button(
			_pc_btn_order,
			ThemeHelper.COL_PC_LIGHT if tab_id == "TRADE" else ThemeHelper.COL_PC_CHROME,
			ThemeHelper.COL_PC_DARK,
			ThemeHelper.COL_INK
		)
		ThemeHelper.style_button(
			_pc_btn_quant,
			ThemeHelper.COL_PC_LIGHT if tab_id == "QUANTLAB" else ThemeHelper.COL_PC_CHROME,
			ThemeHelper.COL_PC_DARK,
			ThemeHelper.COL_INK
		)
	elif is_paper:
		_app_window.add_theme_stylebox_override(
			"panel",
			ThemeHelper.make_panel_style(ThemeHelper.COL_MANILA, ThemeHelper.COL_MANILA_EDGE, 0, 2, 10)
		)
	elif is_phone:
		_app_window.add_theme_stylebox_override(
			"panel",
			ThemeHelper.make_panel_style(ThemeHelper.COL_PHONE_BODY, Color("20252b"), 0, 2, 8)
		)


func _build_desk_dock() -> void:
	_desk_dock.offset_left = -380.0
	_desk_dock.offset_right = 380.0
	_desk_dock.add_theme_stylebox_override(
		"panel",
		ThemeHelper.make_panel_style(Color(0.075, 0.086, 0.106, 0.80), Color(0.35, 0.31, 0.24, 0.85), 0, 1, 4)
	)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	_desk_dock.add_child(hb)

	var items: Array[Dictionary] = [
		{"id": "MAIL", "label": "Mail (3)"},
		{"id": "QUANTLAB", "label": "Quant Lab (0/6)"},
		{"id": "MARKETS", "label": "PC: Quotes"},
		{"id": "TRADE", "label": "PC: Order"},
		{"id": "DESK", "label": "In-Tray: Dossier"},
		{"id": "PORTFOLIO", "label": "Phone: Ledger"},
	]
	for it: Dictionary in items:
		var tab_id: String = String(it["id"])
		var btn := Button.new()
		btn.text = String(it["label"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 24.0)
		btn.add_theme_font_size_override("font_size", 10)
		ThemeHelper.style_button(btn, Color(0.12, 0.13, 0.15, 0.90), ThemeHelper.COL_BORDER, ThemeHelper.COL_TEXT)
		btn.pressed.connect(func() -> void:
			_bounce_control(btn)
			_office_scene.zoom_to_target(tab_id)
			_open_app_tab(tab_id)
		)
		hb.add_child(btn)
		_dock_buttons[tab_id] = btn


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override(
		"panel",
		ThemeHelper.make_panel_style(Color(0.09, 0.10, 0.12, 0.92), ThemeHelper.COL_GOLD, 0, 1, 6)
	)
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_panel.offset_left = -200.0
	_toast_panel.offset_right = 200.0
	_toast_panel.offset_top = -74.0
	_toast_panel.offset_bottom = -46.0
	add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 11)
	_toast_lbl.add_theme_color_override("font_color", ThemeHelper.COL_TEXT)
	_toast_panel.add_child(_toast_lbl)


func _show_toast(msg: String) -> void:
	_toast_lbl.text = msg
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_toast_tween.tween_callback(func() -> void: _toast_panel.visible = false)


func _bounce_control(ctrl: Control) -> void:
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw: Tween = create_tween()
	tw.tween_property(ctrl, "scale", Vector2(0.95, 0.95), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _open_app_tab(tab_id: String) -> void:
	var was_open: bool = _panel_open
	_panel_open = true
	_set_active_view_nodes(tab_id)
	_apply_diegetic_frame(tab_id)
	_office_scene.zoom_to_target(tab_id)

	if was_open:
		var active_node: Control = _get_view_node(tab_id)
		active_node.modulate.a = 0.0
		var tw: Tween = create_tween()
		tw.tween_property(active_node, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		return

	_app_backdrop.visible = true
	_app_backdrop.modulate.a = 0.0
	_app_window_margin.visible = true
	_app_window.modulate.a = 0.0
	var win_sz: Vector2 = _app_window.size if _app_window.size.x > 10.0 else Vector2(maxf(200.0, size.x - 96.0), maxf(200.0, size.y - 58.0))
	_app_window.pivot_offset = win_sz * 0.5
	_app_window.scale = Vector2(0.90, 0.90)
	_desk_dock.visible = false

	if _panel_tween != null and _panel_tween.is_valid():
		_panel_tween.kill()
	_panel_tween = create_tween()
	_panel_tween.set_parallel(true)
	_panel_tween.set_trans(Tween.TRANS_CUBIC)
	_panel_tween.set_ease(Tween.EASE_OUT)
	# Brief 0.10s lead-in so you see the hand reaching for the object before the GUI unfolds!
	_panel_tween.tween_property(_app_backdrop, "modulate:a", 1.0, 0.24).set_delay(0.08)
	_panel_tween.tween_property(_app_window, "modulate:a", 1.0, 0.24).set_delay(0.08)
	_panel_tween.tween_property(_app_window, "scale", Vector2.ONE, 0.28).set_delay(0.08).set_trans(Tween.TRANS_BACK)


func _close_app_panel() -> void:
	if not _panel_open:
		return
	_panel_open = false
	_office_scene.zoom_out_to_desk()

	if _panel_tween != null and _panel_tween.is_valid():
		_panel_tween.kill()
	_panel_tween = create_tween()
	_panel_tween.set_parallel(true)
	_panel_tween.set_trans(Tween.TRANS_CUBIC)
	_panel_tween.set_ease(Tween.EASE_IN)
	_panel_tween.tween_property(_app_backdrop, "modulate:a", 0.0, 0.18)
	_panel_tween.tween_property(_app_window, "modulate:a", 0.0, 0.18)
	_panel_tween.tween_property(_app_window, "scale", Vector2(0.92, 0.92), 0.18)
	_panel_tween.chain().tween_callback(func() -> void:
		_app_backdrop.visible = false
		_app_window_margin.visible = false
		_desk_dock.visible = true
	)


func _get_view_node(tab_id: String) -> Control:
	match tab_id:
		"TRADE":
			return _trade_view
		"DESK":
			return _desk_view
		"PORTFOLIO":
			return _portfolio_view
		"QUANTLAB":
			return _ensure_quant_lab()
		"MAIL":
			return _ensure_mail_view()
		_:
			return _markets_view


func _set_active_view_nodes(tab_id: String) -> void:
	_active_tab = tab_id
	_markets_view.visible = (tab_id == "MARKETS")
	_trade_view.visible = (tab_id == "TRADE")
	_desk_view.visible = (tab_id == "DESK")
	_portfolio_view.visible = (tab_id == "PORTFOLIO")
	if tab_id == "QUANTLAB":
		_ensure_quant_lab().visible = true
	elif _quant_lab_view != null:
		_quant_lab_view.visible = false
	if tab_id == "MAIL":
		_ensure_mail_view().visible = true
	elif _mail_view != null:
		_mail_view.visible = false

	match tab_id:
		"MARKETS":
			_markets_view.refresh_if_dirty()
		"TRADE":
			_trade_view.refresh_if_dirty()
		"DESK":
			if _desk_view.has_method("refresh_if_dirty"):
				_desk_view.call("refresh_if_dirty")
		"PORTFOLIO":
			if _portfolio_view.has_method("refresh_if_dirty"):
				_portfolio_view.call("refresh_if_dirty")


func _on_asset_selected(symbol: String) -> void:
	_trade_view.select_symbol(symbol)
	_open_app_tab("TRADE")


func _update_speed_styles() -> void:
	if _last_speed_mult == MarketEngine.speed_multiplier:
		return
	_last_speed_mult = MarketEngine.speed_multiplier
	for mult: int in _speed_buttons.keys():
		var b: Button = _speed_buttons[mult]
		var active: bool = (mult == MarketEngine.speed_multiplier)
		ThemeHelper.style_button(
			b,
			ThemeHelper.COL_GREEN.darkened(0.60) if active else ThemeHelper.COL_SURFACE_ALT,
			ThemeHelper.COL_GREEN if active else ThemeHelper.COL_BORDER
		)


func _refresh_hud(_force: bool = false) -> void:
	_last_hud_ms = Time.get_ticks_msec()
	_nw_lbl.text = "NAV %s · Cash %s" % [
		ThemeHelper.format_usd(MarketEngine.get_net_worth()),
		ThemeHelper.format_usd(MarketEngine.cash)
	]
	_time_lbl.text = "%s · %s" % [
		MarketEngine.format_tick_time(),
		"XETRA OPEN" if MarketEngine.is_equity_market_open() else "AFTER-HOURS"
	]
	var heat: float = SettlementEngine.audit_heat
	_heat_lbl.text = "COMP %.0f%%" % heat
	_heat_lbl.add_theme_color_override(
		"font_color",
		ThemeHelper.COL_MUTED if heat < 35.0 else (ThemeHelper.COL_GOLD if heat < 75.0 else ThemeHelper.COL_RED)
	)

	var ready_certs: int = 0
	for deal: Dictionary in SettlementEngine.active_deals:
		if String(deal["status"]) == "CERTS_ISSUED":
			ready_certs += 1
	var dock_desk_btn: Button = _dock_buttons["DESK"]
	dock_desk_btn.text = "In-Tray (%d)" % ready_certs if ready_certs > 0 else "In-Tray: Dossier"

	var cert_n: int = _quant_lab_view.get_certified_count() if _quant_lab_view != null else 0
	_pc_btn_quant.text = "QuantLab.exe (%d/6)" % cert_n
	var dock_q_btn: Button = _dock_buttons["QUANTLAB"]
	dock_q_btn.text = "Quant Lab (%d/6)" % cert_n

	var unread_n: int = _mail_view.get_unread_count() if _mail_view != null else 3
	_office_scene.unread_mail_count = unread_n
	_pc_btn_mail.text = "Mail.exe (%d)" % unread_n if unread_n > 0 else "Mail.exe"
	var dock_m_btn: Button = _dock_buttons["MAIL"]
	dock_m_btn.text = "Mail (%d)" % unread_n if unread_n > 0 else "Mail"

	_update_speed_styles()


func _build_modal_overlay() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.03, 0.04, 0.05, 0.88)
	_modal_backdrop.visible = false
	add_child(_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460.0, 0.0)
	card.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_PAPER, ThemeHelper.COL_STAMP_RED, 0, 2, 16))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	_modal_title = Label.new()
	_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_title.add_theme_font_size_override("font_size", 15)
	_modal_title.add_theme_color_override("font_color", ThemeHelper.COL_STAMP_RED)
	vb.add_child(_modal_title)

	_modal_body = Label.new()
	_modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_body.add_theme_font_size_override("font_size", 12)
	_modal_body.add_theme_color_override("font_color", ThemeHelper.COL_INK)
	vb.add_child(_modal_body)

	_modal_actions = VBoxContainer.new()
	_modal_actions.add_theme_constant_override("separation", 6)
	vb.add_child(_modal_actions)


func _on_margin_call(health: float) -> void:
	_alert_banner.visible = true
	_alert_banner.text = "MARGIN NOTICE: Coverage %.2fx — Reduce leveraged exposure in Risk Ledger." % health


func _on_rug_pull(symbol: String, loss_usd: float) -> void:
	_alert_banner.visible = true
	_alert_banner.text = "PROTOCOL INCIDENT: %s liquidity pool drained (-88%%). Loss: %s" % [symbol, ThemeHelper.format_usd(loss_usd)]


func _on_dawn_raid(raid_info: Dictionary) -> void:
	_modal_backdrop.visible = true
	_modal_title.text = "OFFICIAL NOTICE — BZSt & STAATSANWALTSCHAFT"
	var fine: float = float(raid_info["clawback_fine"])
	_modal_body.text = (
		"Compliance review has escalated to a formal tax investigation into duplicate §45a EStG withholding tax vouchers. Domestic clearing accounts are temporarily restricted pending reconciliation.\n\n" +
		"Back-Tax Assessment & Penalty: %s\n" +
		"Zurich / LU Custody Reserve: %s\n" +
		"External Tax Counsel: Lv%d  |  Sub-Custodian Network: Lv%d"
	) % [
		ThemeHelper.format_usd(fine),
		ThemeHelper.format_usd(float(raid_info["offshore_stash"])),
		int(raid_info["lawyer_level"]),
		int(raid_info["custodian_level"])
	]

	for c: Node in _modal_actions.get_children():
		c.queue_free()

	var btn_settle := Button.new()
	btn_settle.text = "SETTLE TAX ASSESSMENT & PENALTIES (%s)" % ThemeHelper.format_usd(fine)
	btn_settle.custom_minimum_size = Vector2(0.0, 40.0)
	btn_settle.disabled = not bool(raid_info["can_settle"])
	ThemeHelper.style_button(btn_settle, Color(0.95, 0.89, 0.72, 1.0), ThemeHelper.COL_MANILA_EDGE, ThemeHelper.COL_INK)
	btn_settle.pressed.connect(func() -> void:
		SettlementEngine.resolve_dawn_raid("SETTLE")
		_modal_backdrop.visible = false
	)
	_modal_actions.add_child(btn_settle)

	var btn_flee := Button.new()
	btn_flee.text = "WIND DOWN DESK & RELOCATE TO ZURICH ENTITY (Need $125K Reserve + Lv1)"
	btn_flee.custom_minimum_size = Vector2(0.0, 40.0)
	btn_flee.disabled = not bool(raid_info["can_flee"])
	ThemeHelper.style_button(btn_flee, Color(0.84, 0.89, 0.95, 1.0), ThemeHelper.COL_STAMP_NAVY, ThemeHelper.COL_STAMP_NAVY)
	btn_flee.pressed.connect(func() -> void:
		SettlementEngine.resolve_dawn_raid("FLEE")
		_modal_backdrop.visible = false
	)
	_modal_actions.add_child(btn_flee)

	var btn_prison := Button.new()
	btn_prison.text = "CONTEST ASSESSMENT IN COURT (END CAREER)"
	btn_prison.custom_minimum_size = Vector2(0.0, 40.0)
	ThemeHelper.style_button(btn_prison, Color(0.95, 0.85, 0.85, 1.0), ThemeHelper.COL_STAMP_RED, ThemeHelper.COL_STAMP_RED)
	btn_prison.pressed.connect(func() -> void:
		SettlementEngine.resolve_dawn_raid("PRISON")
		_show_game_over_modal()
	)
	_modal_actions.add_child(btn_prison)


func _show_game_over_modal() -> void:
	_modal_title.text = "LANDGERICHT BONN — TRADING LICENSE REVOKED"
	_modal_body.text = (
		"The court ruled that multiple §45a withholding tax certificates were claimed on a single underlying dividend distribution.\n" +
		"Total WHT Credited: %s across %d filings.\n" +
		"Final Desk NAV: %s"
	) % [
		ThemeHelper.format_usd(SettlementEngine.total_tax_reclaimed),
		SettlementEngine.deals_completed,
		ThemeHelper.format_usd(MarketEngine.get_net_worth())
	]

	for c: Node in _modal_actions.get_children():
		c.queue_free()

	var btn_restart := Button.new()
	btn_restart.text = "START NEW DESK CAREER"
	btn_restart.custom_minimum_size = Vector2(0.0, 42.0)
	ThemeHelper.style_button(btn_restart, Color(0.84, 0.93, 0.85, 1.0), ThemeHelper.COL_STAMP_GREEN, ThemeHelper.COL_STAMP_GREEN)
	btn_restart.pressed.connect(func() -> void:
		SaveManager.reset_new_game()
		_modal_backdrop.visible = false
		_alert_banner.visible = false
		_close_app_panel()
	)
	_modal_actions.add_child(btn_restart)
