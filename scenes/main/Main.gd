extends Control

## Main institutional workstation shell for Rhein-Main Capital AG — Equity Finance Desk.
## Combines the interactive pixel-art office diorama with a fast, realistic terminal UI.

@onready var _top_hud_panel: PanelContainer = $MainLayout/TopHudPanel
@onready var _office_scene: OfficeScene = $MainLayout/OfficeScene
@onready var _bottom_nav_panel: PanelContainer = $MainLayout/BottomNavPanel
@onready var _markets_view: MarketsView = $MainLayout/ContentMargin/ViewsStack/MarketsView
@onready var _trade_view: TradeView = $MainLayout/ContentMargin/ViewsStack/TradeView
@onready var _desk_view: Control = $MainLayout/ContentMargin/ViewsStack/CumExDeskView
@onready var _portfolio_view: Control = $MainLayout/ContentMargin/ViewsStack/PortfolioView

var _active_tab: String = "MARKETS"
var _last_speed_mult: int = -1
var _last_hud_ms: int = 0
var _nav_buttons: Dictionary = {}
var _speed_buttons: Dictionary = {}

var _nw_lbl: Label
var _time_lbl: Label
var _heat_lbl: Label
var _alert_banner: Label

var _modal_backdrop: ColorRect
var _modal_title: Label
var _modal_body: Label
var _modal_actions: VBoxContainer


func _ready() -> void:
	_build_top_hud()
	_build_bottom_nav()
	_build_modal_overlay()

	_office_scene.desk_item_clicked.connect(_switch_tab)
	_markets_view.asset_selected.connect(_on_asset_selected)
	MarketEngine.market_updated.connect(_on_hud_signal)
	MarketEngine.margin_call_triggered.connect(_on_margin_call)
	MarketEngine.rug_pull_occurred.connect(_on_rug_pull)
	SettlementEngine.settlement_updated.connect(func() -> void: _refresh_hud(true))
	SettlementEngine.dawn_raid_triggered.connect(_on_dawn_raid)

	if SaveManager.has_save():
		SaveManager.load_game()

	_switch_tab("MARKETS")
	_refresh_hud(true)


func _on_hud_signal() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_hud_ms < 150:
		return
	_refresh_hud(false)


func _build_top_hud() -> void:
	_top_hud_panel.add_theme_stylebox_override(
		"panel",
		ThemeHelper.make_panel_style(ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER, 0, 1, 6)
	)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_top_hud_panel.add_child(vb)

	# Row 1: Desk Title + NAV + Time + Compliance + Speed Controls
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	vb.add_child(row1)

	var title_lbl := Label.new()
	title_lbl.text = "RHEIN-MAIN CAPITAL AG"
	title_lbl.add_theme_font_size_override("font_size", 11)
	title_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	row1.add_child(title_lbl)

	_nw_lbl = Label.new()
	_nw_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nw_lbl.add_theme_font_size_override("font_size", 12)
	_nw_lbl.add_theme_color_override("font_color", ThemeHelper.COL_TEXT)
	row1.add_child(_nw_lbl)

	_time_lbl = Label.new()
	_time_lbl.add_theme_font_size_override("font_size", 11)
	_time_lbl.add_theme_color_override("font_color", ThemeHelper.COL_CYAN)
	row1.add_child(_time_lbl)

	_heat_lbl = Label.new()
	_heat_lbl.add_theme_font_size_override("font_size", 11)
	row1.add_child(_heat_lbl)

	# Row 2: Compact session speed controls
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 4)
	vb.add_child(row2)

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
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, 26.0)
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func() -> void:
			MarketEngine.set_speed(mult)
			_update_speed_styles()
		)
		row2.add_child(b)
		_speed_buttons[mult] = b

	var btn_skip := Button.new()
	btn_skip.text = ">> Next Ex-Date"
	btn_skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_skip.custom_minimum_size = Vector2(108.0, 26.0)
	btn_skip.add_theme_font_size_override("font_size", 11)
	ThemeHelper.style_button(btn_skip, ThemeHelper.COL_GOLD.darkened(0.68), ThemeHelper.COL_GOLD, ThemeHelper.COL_TEXT)
	btn_skip.pressed.connect(func() -> void: MarketEngine.skip_to_next_ex_div())
	row2.add_child(btn_skip)

	_alert_banner = Label.new()
	_alert_banner.visible = false
	_alert_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert_banner.add_theme_font_size_override("font_size", 10)
	_alert_banner.add_theme_color_override("font_color", ThemeHelper.COL_RED)
	vb.add_child(_alert_banner)

	_update_speed_styles()


func _build_bottom_nav() -> void:
	_bottom_nav_panel.add_theme_stylebox_override(
		"panel",
		ThemeHelper.make_panel_style(ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER, 0, 1, 4)
	)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	_bottom_nav_panel.add_child(hb)

	var tabs: Array[Dictionary] = [
		{"id": "MARKETS", "label": "QUOTES"},
		{"id": "TRADE", "label": "ORDER"},
		{"id": "DESK", "label": "CORP ACTIONS"},
		{"id": "PORTFOLIO", "label": "BOOK & RISK"},
	]
	for t: Dictionary in tabs:
		var tab_id: String = String(t["id"])
		var btn := Button.new()
		btn.text = String(t["label"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 48.0)
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(func() -> void: _switch_tab(tab_id))
		hb.add_child(btn)
		_nav_buttons[tab_id] = btn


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
	card.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_SURFACE, ThemeHelper.COL_GOLD, 0, 2, 16))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	_modal_title = Label.new()
	_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_title.add_theme_font_size_override("font_size", 15)
	_modal_title.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	vb.add_child(_modal_title)

	_modal_body = Label.new()
	_modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_body.add_theme_font_size_override("font_size", 12)
	_modal_body.add_theme_color_override("font_color", ThemeHelper.COL_TEXT)
	vb.add_child(_modal_body)

	_modal_actions = VBoxContainer.new()
	_modal_actions.add_theme_constant_override("separation", 6)
	vb.add_child(_modal_actions)


func _switch_tab(tab_id: String) -> void:
	_active_tab = tab_id
	_markets_view.visible = (tab_id == "MARKETS")
	_trade_view.visible = (tab_id == "TRADE")
	_desk_view.visible = (tab_id == "DESK")
	_portfolio_view.visible = (tab_id == "PORTFOLIO")
	_office_scene.set_active_tab(tab_id)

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

	for tid: String in _nav_buttons.keys():
		var btn: Button = _nav_buttons[tid]
		var active: bool = (tid == tab_id)
		ThemeHelper.style_button(
			btn,
			ThemeHelper.COL_CYAN.darkened(0.65) if active else ThemeHelper.COL_SURFACE_ALT,
			ThemeHelper.COL_CYAN if active else ThemeHelper.COL_BORDER,
			ThemeHelper.COL_TEXT if active else ThemeHelper.COL_MUTED
		)


func _on_asset_selected(symbol: String) -> void:
	_trade_view.select_symbol(symbol)
	_switch_tab("TRADE")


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
	var desk_btn: Button = _nav_buttons["DESK"]
	desk_btn.text = "CORP ACTIONS (%d)" % ready_certs if ready_certs > 0 else "CORP ACTIONS"

	_update_speed_styles()


func _on_margin_call(health: float) -> void:
	_alert_banner.visible = true
	_alert_banner.text = "MARGIN NOTICE: Coverage %.2fx — Reduce leveraged exposure in Book & Risk." % health


func _on_rug_pull(symbol: String, loss_usd: float) -> void:
	_alert_banner.visible = true
	_alert_banner.text = "PROTOCOL INCIDENT: %s liquidity pool drained (-88%%). Loss: %s" % [symbol, ThemeHelper.format_usd(loss_usd)]


func _on_dawn_raid(raid_info: Dictionary) -> void:
	_modal_backdrop.visible = true
	_modal_title.text = "FORMAL AUDIT NOTICE — BZSt & STAATSANWALTSCHAFT"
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
	btn_settle.custom_minimum_size = Vector2(0.0, 42.0)
	btn_settle.disabled = not bool(raid_info["can_settle"])
	ThemeHelper.style_button(btn_settle, ThemeHelper.COL_GOLD.darkened(0.65), ThemeHelper.COL_GOLD)
	btn_settle.pressed.connect(func() -> void:
		SettlementEngine.resolve_dawn_raid("SETTLE")
		_modal_backdrop.visible = false
	)
	_modal_actions.add_child(btn_settle)

	var btn_flee := Button.new()
	btn_flee.text = "WIND DOWN DESK & RELOCATE TO ZURICH ENTITY (Need $125K Reserve + Lv1)"
	btn_flee.custom_minimum_size = Vector2(0.0, 42.0)
	btn_flee.disabled = not bool(raid_info["can_flee"])
	ThemeHelper.style_button(btn_flee, ThemeHelper.COL_CYAN.darkened(0.65), ThemeHelper.COL_CYAN)
	btn_flee.pressed.connect(func() -> void:
		SettlementEngine.resolve_dawn_raid("FLEE")
		_modal_backdrop.visible = false
	)
	_modal_actions.add_child(btn_flee)

	var btn_prison := Button.new()
	btn_prison.text = "CONTEST ASSESSMENT IN COURT (END CAREER)"
	btn_prison.custom_minimum_size = Vector2(0.0, 42.0)
	ThemeHelper.style_button(btn_prison, ThemeHelper.COL_RED.darkened(0.65), ThemeHelper.COL_RED)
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
	btn_restart.custom_minimum_size = Vector2(0.0, 44.0)
	ThemeHelper.style_button(btn_restart, ThemeHelper.COL_GREEN.darkened(0.60), ThemeHelper.COL_GREEN)
	btn_restart.pressed.connect(func() -> void:
		SaveManager.reset_new_game()
		_modal_backdrop.visible = false
		_alert_banner.visible = false
		_switch_tab("MARKETS")
	)
	_modal_actions.add_child(btn_restart)
