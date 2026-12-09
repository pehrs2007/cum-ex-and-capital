extends Control

## Main mobile-first application shell for CUM-EX & CAPITAL.
## Manages top telemetry/speed HUD, 4 thumb-zone navigation tabs (>=80px height),
## view switching, alert banner, and the Dawn Raid / Game Over modal overlay.

@onready var _top_hud_panel: PanelContainer = $MainLayout/TopHudPanel
@onready var _bottom_nav_panel: PanelContainer = $MainLayout/BottomNavPanel
@onready var _markets_view: MarketsView = $MainLayout/ContentMargin/ViewsStack/MarketsView
@onready var _trade_view: TradeView = $MainLayout/ContentMargin/ViewsStack/TradeView
@onready var _desk_view: Control = $MainLayout/ContentMargin/ViewsStack/CumExDeskView
@onready var _portfolio_view: Control = $MainLayout/ContentMargin/ViewsStack/PortfolioView

var _active_tab: String = "MARKETS"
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

	_markets_view.asset_selected.connect(_on_asset_selected)
	MarketEngine.market_updated.connect(_refresh_hud)
	MarketEngine.margin_call_triggered.connect(_on_margin_call)
	MarketEngine.rug_pull_occurred.connect(_on_rug_pull)
	SettlementEngine.settlement_updated.connect(_refresh_hud)
	SettlementEngine.dawn_raid_triggered.connect(_on_dawn_raid)

	if SaveManager.has_save():
		SaveManager.load_game()

	_switch_tab("MARKETS")
	_refresh_hud()


func _build_top_hud() -> void:
	_top_hud_panel.add_theme_stylebox_override(
		"panel",
		ThemeHelper.make_panel_style(ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER, 0, 1, 8)
	)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	_top_hud_panel.add_child(vb)

	# Row 1: Net worth + Time + Heat
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	vb.add_child(row1)

	_nw_lbl = Label.new()
	_nw_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nw_lbl.add_theme_font_size_override("font_size", 13)
	_nw_lbl.add_theme_color_override("font_color", ThemeHelper.COL_TEXT)
	row1.add_child(_nw_lbl)

	_time_lbl = Label.new()
	_time_lbl.add_theme_font_size_override("font_size", 12)
	_time_lbl.add_theme_color_override("font_color", ThemeHelper.COL_CYAN)
	row1.add_child(_time_lbl)

	_heat_lbl = Label.new()
	_heat_lbl.add_theme_font_size_override("font_size", 12)
	row1.add_child(_heat_lbl)

	# Row 2: Speed controls (Pause, 1x, 5x, 20x, Next Ex-Div)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 5)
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
		b.custom_minimum_size = Vector2(0.0, 34.0)
		b.pressed.connect(func() -> void:
			MarketEngine.set_speed(mult)
			_update_speed_styles()
		)
		row2.add_child(b)
		_speed_buttons[mult] = b

	var btn_skip := Button.new()
	btn_skip.text = ">> Ex-Div"
	btn_skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_skip.custom_minimum_size = Vector2(96.0, 34.0)
	ThemeHelper.style_button(btn_skip, ThemeHelper.COL_GOLD.darkened(0.68), ThemeHelper.COL_GOLD, ThemeHelper.COL_TEXT)
	btn_skip.pressed.connect(func() -> void: MarketEngine.skip_to_next_ex_div())
	row2.add_child(btn_skip)

	_alert_banner = Label.new()
	_alert_banner.visible = false
	_alert_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert_banner.add_theme_font_size_override("font_size", 11)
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
		{"id": "MARKETS", "label": "MARKETS"},
		{"id": "TRADE", "label": "TRADE\nCHART"},
		{"id": "DESK", "label": "DESK\nCUM-EX"},
		{"id": "PORTFOLIO", "label": "PORTFOLIO\n& RISK"},
	]
	for t: Dictionary in tabs:
		var tab_id: String = String(t["id"])
		var btn := Button.new()
		btn.text = String(t["label"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 80.0) # Mobile thumb zone >= 80px
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(func() -> void: _switch_tab(tab_id))
		hb.add_child(btn)
		_nav_buttons[tab_id] = btn


func _build_modal_overlay() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.02, 0.03, 0.05, 0.86)
	_modal_backdrop.visible = false
	add_child(_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460.0, 0.0)
	card.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_SURFACE, ThemeHelper.COL_RED, 12, 2, 16))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	_modal_title = Label.new()
	_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_title.add_theme_font_size_override("font_size", 18)
	_modal_title.add_theme_color_override("font_color", ThemeHelper.COL_RED)
	vb.add_child(_modal_title)

	_modal_body = Label.new()
	_modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_body.add_theme_font_size_override("font_size", 13)
	_modal_body.add_theme_color_override("font_color", ThemeHelper.COL_TEXT)
	vb.add_child(_modal_body)

	_modal_actions = VBoxContainer.new()
	_modal_actions.add_theme_constant_override("separation", 8)
	vb.add_child(_modal_actions)


func _switch_tab(tab_id: String) -> void:
	_active_tab = tab_id
	_markets_view.visible = (tab_id == "MARKETS")
	_trade_view.visible = (tab_id == "TRADE")
	_desk_view.visible = (tab_id == "DESK")
	_portfolio_view.visible = (tab_id == "PORTFOLIO")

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
	for mult: int in _speed_buttons.keys():
		var b: Button = _speed_buttons[mult]
		var active: bool = (mult == MarketEngine.speed_multiplier)
		ThemeHelper.style_button(
			b,
			ThemeHelper.COL_GREEN.darkened(0.60) if active else ThemeHelper.COL_SURFACE_ALT,
			ThemeHelper.COL_GREEN if active else ThemeHelper.COL_BORDER
		)


func _refresh_hud() -> void:
	_nw_lbl.text = "NW %s · Cash %s" % [
		ThemeHelper.format_usd(MarketEngine.get_net_worth()),
		ThemeHelper.format_usd(MarketEngine.cash)
	]
	_time_lbl.text = "%s %s" % [
		MarketEngine.format_tick_time(),
		"OPEN" if MarketEngine.is_equity_market_open() else "24/7"
	]
	var heat: float = SettlementEngine.audit_heat
	_heat_lbl.text = "HEAT %.0f%%" % heat
	_heat_lbl.add_theme_color_override(
		"font_color",
		ThemeHelper.COL_CYAN if heat < 35.0 else (ThemeHelper.COL_GOLD if heat < 75.0 else ThemeHelper.COL_RED)
	)

	# Show badge on DESK tab when WHT certificates are ready to claim
	var ready_certs: int = 0
	for deal: Dictionary in SettlementEngine.active_deals:
		if String(deal["status"]) == "CERTS_ISSUED":
			ready_certs += 1
	var desk_btn: Button = _nav_buttons["DESK"]
	desk_btn.text = "DESK (%d!)\nCUM-EX" % ready_certs if ready_certs > 0 else "DESK\nCUM-EX"

	_update_speed_styles()


func _on_margin_call(health: float) -> void:
	_alert_banner.visible = true
	_alert_banner.text = "MARGIN CALL! Health %.2fx — Close leveraged positions in Portfolio!" % health


func _on_rug_pull(symbol: String, loss_usd: float) -> void:
	_alert_banner.visible = true
	_alert_banner.text = "DEFI EXPLOIT: %s rugged (-88%%)! LP Loss: %s" % [symbol, ThemeHelper.format_usd(loss_usd)]


func _on_dawn_raid(raid_info: Dictionary) -> void:
	_modal_backdrop.visible = true
	_modal_title.text = "DAWN RAID — FINANZAMT INVESTIGATION"
	var fine: float = float(raid_info["clawback_fine"])
	_modal_body.text = (
		"Audit Heat reached 100%! Federal prosecutors and Finanzamt investigators have raided your desk and frozen domestic accounts.\n\n" +
		"Clawback & Penalty Demand: %s\n" +
		"Protected Offshore Stash: %s\n" +
		"Tax Lawyers: Lv%d  |  Offshore Custodians: Lv%d"
	) % [
		ThemeHelper.format_usd(fine),
		ThemeHelper.format_usd(float(raid_info["offshore_stash"])),
		int(raid_info["lawyer_level"]),
		int(raid_info["custodian_level"])
	]

	for c: Node in _modal_actions.get_children():
		c.queue_free()

	var btn_settle := Button.new()
	btn_settle.text = "PAY CLAWBACK & SETTLE (%s)" % ThemeHelper.format_usd(fine)
	btn_settle.custom_minimum_size = Vector2(0.0, 48.0)
	btn_settle.disabled = not bool(raid_info["can_settle"])
	ThemeHelper.style_button(btn_settle, ThemeHelper.COL_GOLD.darkened(0.65), ThemeHelper.COL_GOLD)
	btn_settle.pressed.connect(func() -> void:
		SettlementEngine.resolve_dawn_raid("SETTLE")
		_modal_backdrop.visible = false
	)
	_modal_actions.add_child(btn_settle)

	var btn_flee := Button.new()
	btn_flee.text = "FLEE VIA OFFSHORE CUSTODIAN (Need $125K Offshore + Lv1)"
	btn_flee.custom_minimum_size = Vector2(0.0, 48.0)
	btn_flee.disabled = not bool(raid_info["can_flee"])
	ThemeHelper.style_button(btn_flee, ThemeHelper.COL_CYAN.darkened(0.65), ThemeHelper.COL_CYAN)
	btn_flee.pressed.connect(func() -> void:
		SettlementEngine.resolve_dawn_raid("FLEE")
		_modal_backdrop.visible = false
	)
	_modal_actions.add_child(btn_flee)

	var btn_prison := Button.new()
	btn_prison.text = "ACCEPT INDICTMENT (PRISON — GAME OVER)"
	btn_prison.custom_minimum_size = Vector2(0.0, 48.0)
	ThemeHelper.style_button(btn_prison, ThemeHelper.COL_RED.darkened(0.65), ThemeHelper.COL_RED)
	btn_prison.pressed.connect(func() -> void:
		SettlementEngine.resolve_dawn_raid("PRISON")
		_show_game_over_modal()
	)
	_modal_actions.add_child(btn_prison)


func _show_game_over_modal() -> void:
	_modal_title.text = "CONVICTED — GAME OVER"
	_modal_body.text = (
		"Your Cum-Ex short-selling carousel was dismantled by investigators.\n" +
		"Total WHT Reclaimed: %s across %d structured deals.\n" +
		"Final Net Worth: %s"
	) % [
		ThemeHelper.format_usd(SettlementEngine.total_tax_reclaimed),
		SettlementEngine.deals_completed,
		ThemeHelper.format_usd(MarketEngine.get_net_worth())
	]

	for c: Node in _modal_actions.get_children():
		c.queue_free()

	var btn_restart := Button.new()
	btn_restart.text = "START NEW CAREER"
	btn_restart.custom_minimum_size = Vector2(0.0, 52.0)
	ThemeHelper.style_button(btn_restart, ThemeHelper.COL_GREEN.darkened(0.60), ThemeHelper.COL_GREEN)
	btn_restart.pressed.connect(func() -> void:
		SaveManager.reset_new_game()
		_modal_backdrop.visible = false
		_alert_banner.visible = false
		_switch_tab("MARKETS")
	)
	_modal_actions.add_child(btn_restart)
