extends ScrollContainer

## Desk View (Cum-Ex & Structuring): Ex-Dividend target radar, Cum-Cum / Cum-Ex
## short-carousel deal builder, T+2 clearing pipeline, WHT certificate reclaims,
## and Tax Lawyer / Offshore Custodian / Lobbyist retainers.

var _selected_symbol: String = "DBK"
var _deal_type: String = "CUM_EX" # CUM_CUM or CUM_EX
var _collat_pct: float = 0.25

var _root_vb: VBoxContainer
var _target_grid: GridContainer
var _btn_cum_cum: Button
var _btn_cum_ex: Button
var _pct_buttons: Dictionary = {}
var _preview_lbl: Label
var _hold_structure_btn: HoldButton
var _feedback_lbl: Label
var _pipeline_vb: VBoxContainer
var _retainer_buttons: Dictionary = {}
var _retainer_info_lbl: Label


func _ready() -> void:
	_build_ui()
	_refresh_all()
	MarketEngine.market_updated.connect(_refresh_all)
	SettlementEngine.settlement_updated.connect(_refresh_all)


func _build_ui() -> void:
	_root_vb = VBoxContainer.new()
	_root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vb.add_theme_constant_override("separation", 10)
	add_child(_root_vb)

	# 1. Ex-Div Radar Card
	var radar_card := _make_section_card("1. UPCOMING EX-DIVIDEND TARGETS (TAP TO SELECT)")
	_target_grid = GridContainer.new()
	_target_grid.columns = 2
	_target_grid.add_theme_constant_override("h_separation", 6)
	_target_grid.add_theme_constant_override("v_separation", 6)
	radar_card.add_child(_target_grid)

	# 2. Deal Builder Card
	var builder_card := _make_section_card("2. ARBITRAGE DEAL STRUCTURER")

	var mode_hb := HBoxContainer.new()
	mode_hb.add_theme_constant_override("separation", 6)
	builder_card.add_child(mode_hb)

	_btn_cum_cum = Button.new()
	_btn_cum_cum.text = "CUM-CUM (GRAY)"
	_btn_cum_cum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_cum_cum.custom_minimum_size = Vector2(0.0, 42.0)
	_btn_cum_cum.pressed.connect(func() -> void:
		_deal_type = "CUM_CUM"
		_refresh_builder()
	)
	mode_hb.add_child(_btn_cum_cum)

	_btn_cum_ex = Button.new()
	_btn_cum_ex.text = "CUM-EX CAROUSEL (ILLEGAL)"
	_btn_cum_ex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_cum_ex.custom_minimum_size = Vector2(0.0, 42.0)
	_btn_cum_ex.pressed.connect(func() -> void:
		_deal_type = "CUM_EX"
		_refresh_builder()
	)
	mode_hb.add_child(_btn_cum_ex)

	var pct_hb := HBoxContainer.new()
	pct_hb.add_theme_constant_override("separation", 6)
	builder_card.add_child(pct_hb)

	for pct: float in [0.10, 0.25, 0.50, 0.75]:
		var pb := Button.new()
		pb.text = "%d%% Cash" % int(pct * 100.0)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0.0, 36.0)
		pb.pressed.connect(func() -> void:
			_collat_pct = pct
			_refresh_builder()
		)
		pct_hb.add_child(pb)
		_pct_buttons[pct] = pb

	_preview_lbl = Label.new()
	_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_lbl.add_theme_font_size_override("font_size", 12)
	_preview_lbl.add_theme_color_override("font_color", ThemeHelper.COL_TEXT)
	builder_card.add_child(_preview_lbl)

	_hold_structure_btn = HoldButton.new()
	_hold_structure_btn.custom_minimum_size = Vector2(0.0, 52.0)
	_hold_structure_btn.confirmed.connect(_on_structure_confirmed)
	builder_card.add_child(_hold_structure_btn)

	_feedback_lbl = Label.new()
	_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_lbl.add_theme_font_size_override("font_size", 12)
	builder_card.add_child(_feedback_lbl)

	# 3. T+2 Clearing & WHT Certificates Pipeline
	var pipe_card := _make_section_card("3. T+2 CLEARING & WHT CERTIFICATES")
	_pipeline_vb = VBoxContainer.new()
	_pipeline_vb.add_theme_constant_override("separation", 6)
	pipe_card.add_child(_pipeline_vb)

	# 4. Defense & Offshore Retainers
	var def_card := _make_section_card("4. LEGAL DEFENSE, CUSTODIANS & LOBBYISTS")
	_retainer_info_lbl = Label.new()
	_retainer_info_lbl.add_theme_font_size_override("font_size", 11)
	_retainer_info_lbl.add_theme_color_override("font_color", ThemeHelper.COL_MUTED)
	def_card.add_child(_retainer_info_lbl)

	var roles: Array[Dictionary] = [
		{"id": "LAWYER", "title": "Tax Lawyers (Legal Opinions, -Heat)"},
		{"id": "CUSTODIAN", "title": "Offshore Custodians (+WHT Mult, -Wire Fee)"},
		{"id": "LOBBYIST", "title": "EU Lobbyists (Passive Heat Decay)"},
	]
	for r: Dictionary in roles:
		var role_id: String = String(r["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0.0, 46.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void: _on_upgrade_retainer(role_id))
		def_card.add_child(btn)
		_retainer_buttons[role_id] = btn


func _make_section_card(title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER, 10, 1, 10))
	_root_vb.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	vb.add_child(lbl)
	return vb


func _refresh_all() -> void:
	_refresh_targets()
	_refresh_builder()
	_refresh_pipeline()
	_refresh_retainers()


func _refresh_targets() -> void:
	for c: Node in _target_grid.get_children():
		c.queue_free()

	var upcoming: Array = SettlementEngine.get_upcoming_ex_div_equities()
	var limit: int = mini(6, upcoming.size())
	if limit > 0 and not MarketEngine.assets.has(_selected_symbol):
		_selected_symbol = String(upcoming[0]["symbol"])

	for i: int in range(limit):
		var item: Dictionary = upcoming[i]
		var sym: String = String(item["symbol"])
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 50.0)
		btn.add_theme_font_size_override("font_size", 11)
		btn.text = "%s (%s %.0f%% WHT)\nDiv %.1f%% · ExDiv %dh" % [
			sym,
			String(item["jurisdiction"]),
			float(item["wht_rate"]) * 100.0,
			float(item["dividend_yield"]) * 100.0,
			int(item["ticks_until"])
		]
		var active: bool = (sym == _selected_symbol)
		ThemeHelper.style_button(
			btn,
			ThemeHelper.COL_GOLD.darkened(0.68) if active else ThemeHelper.COL_SURFACE_ALT,
			ThemeHelper.COL_GOLD if active else ThemeHelper.COL_BORDER
		)
		btn.pressed.connect(func() -> void:
			_selected_symbol = sym
			_refresh_targets()
			_refresh_builder()
		)
		_target_grid.add_child(btn)


func _refresh_builder() -> void:
	ThemeHelper.style_button(
		_btn_cum_cum,
		ThemeHelper.COL_CYAN.darkened(0.65) if _deal_type == "CUM_CUM" else ThemeHelper.COL_SURFACE_ALT,
		ThemeHelper.COL_CYAN if _deal_type == "CUM_CUM" else ThemeHelper.COL_BORDER
	)
	ThemeHelper.style_button(
		_btn_cum_ex,
		ThemeHelper.COL_RED.darkened(0.62) if _deal_type == "CUM_EX" else ThemeHelper.COL_SURFACE_ALT,
		ThemeHelper.COL_RED if _deal_type == "CUM_EX" else ThemeHelper.COL_BORDER
	)

	for pct: float in _pct_buttons.keys():
		var pb: Button = _pct_buttons[pct]
		var active: bool = is_equal_approx(pct, _collat_pct)
		ThemeHelper.style_button(
			pb,
			ThemeHelper.COL_GOLD.darkened(0.68) if active else ThemeHelper.COL_SURFACE_ALT,
			ThemeHelper.COL_GOLD if active else ThemeHelper.COL_BORDER
		)

	var collat: float = maxf(0.0, MarketEngine.cash * _collat_pct)
	var prev: Dictionary = SettlementEngine.preview_deal(_selected_symbol, _deal_type, collat)
	if prev.is_empty():
		_preview_lbl.text = "Select an equity with upcoming Ex-Dividend date."
		return

	var ex_in: int = maxi(0, int(prev["ex_dividend_date"]) - MarketEngine.current_tick)
	_preview_lbl.text = (
		"Target: %s (Ex-Div in %dh · WHT %.1f%% · Div %.1f%%)\n" +
		"Collateral: %s -> Hedged Notional: %s (%.0fx)\n" +
		"Structuring Fee: %s  |  Est. Finanzamt Reclaim: +%s\n" +
		"Projected Audit Heat: +%.1f%% (Current Heat: %.1f%%)"
	) % [
		_selected_symbol, ex_in, float(prev["wht_rate"]) * 100.0, float(prev["div_yield"]) * 100.0,
		ThemeHelper.format_usd(collat), ThemeHelper.format_usd(float(prev["notional_usd"])), float(prev["leverage_mult"]),
		ThemeHelper.format_usd(float(prev["structuring_fee"])), ThemeHelper.format_usd(float(prev["expected_reclaim"])),
		float(prev["est_heat"]), SettlementEngine.audit_heat
	]

	var col: Color = ThemeHelper.COL_RED if _deal_type == "CUM_EX" else ThemeHelper.COL_CYAN
	_hold_structure_btn.set_button_style(
		"HOLD TO STRUCTURE %s ON %s" % [_deal_type.replace("_", "-"), _selected_symbol],
		col
	)


func _on_structure_confirmed() -> void:
	var collat: float = maxf(0.0, MarketEngine.cash * _collat_pct)
	var res: Dictionary = SettlementEngine.structure_deal(_selected_symbol, _deal_type, collat)
	if bool(res.get("ok", false)):
		_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GREEN)
		_feedback_lbl.text = "Structured %s on %s! Awaiting Ex-Div & T+2 clearing." % [_deal_type.replace("_", "-"), _selected_symbol]
	else:
		_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_RED)
		_feedback_lbl.text = "Failed: %s" % String(res.get("error", ""))
	_refresh_all()


func _refresh_pipeline() -> void:
	for c: Node in _pipeline_vb.get_children():
		c.queue_free()

	if SettlementEngine.active_deals.is_empty():
		var empty := Label.new()
		empty.text = "No active clearing deals. Structure a deal above before Ex-Div!"
		empty.add_theme_font_size_override("font_size", 12)
		empty.add_theme_color_override("font_color", ThemeHelper.COL_MUTED)
		_pipeline_vb.add_child(empty)
		return

	for deal: Dictionary in SettlementEngine.active_deals:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_SURFACE_ALT, ThemeHelper.COL_BORDER, 8, 1, 8))
		_pipeline_vb.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var status: String = String(deal["status"])
		var deal_id: int = int(deal["id"])
		var status_text: String = ""
		if status == "STRUCTURED":
			var wait_ex: int = maxi(0, int(deal["ex_div_tick"]) - MarketEngine.current_tick)
			status_text = "Awaiting Ex-Div (%dh)" % wait_ex
		elif status == "EX_DIV_CROSSED":
			var wait_t2: int = maxi(0, int(deal["settle_tick"]) - MarketEngine.current_tick)
			status_text = "T+2 Clearing Lag (%dh left)" % wait_t2
		else:
			status_text = "WHT CERTIFICATES ISSUED — READY!"

		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.text = "[%s] %s (%s) · %s\nReclaim: +%s · Heat: +%.1f%%" % [
			String(deal["deal_type"]).replace("_", "-"),
			String(deal["symbol"]),
			String(deal["jurisdiction"]),
			status_text,
			ThemeHelper.format_usd(float(deal["expected_reclaim"])),
			float(deal["est_heat"])
		]
		vb.add_child(lbl)

		if status == "CERTS_ISSUED":
			var claim_btn := Button.new()
			claim_btn.text = "SUBMIT WHT RECLAIM TO FINANZAMT (+%s)" % ThemeHelper.format_usd(float(deal["expected_reclaim"]))
			claim_btn.custom_minimum_size = Vector2(0.0, 42.0)
			ThemeHelper.style_button(claim_btn, ThemeHelper.COL_GREEN.darkened(0.55), ThemeHelper.COL_GREEN, ThemeHelper.COL_TEXT)
			claim_btn.pressed.connect(func() -> void:
				var r: Dictionary = SettlementEngine.submit_tax_reclaim(deal_id)
				if bool(r.get("ok", false)):
					_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GREEN)
					_feedback_lbl.text = "Finanzamt Paid +%s!" % ThemeHelper.format_usd(float(r["payout"]))
				_refresh_all()
			)
			vb.add_child(claim_btn)


func _refresh_retainers() -> void:
	_retainer_info_lbl.text = "Weekly Retainer Upkeep: %s  |  Scrutiny Mult: %.2fx" % [
		ThemeHelper.format_usd(SettlementEngine.get_weekly_retainer_cost()),
		SettlementEngine.regulatory_scrutiny
	]
	var specs: Array[Dictionary] = [
		{"id": "LAWYER", "name": "Tax Lawyers", "lvl": SettlementEngine.lawyer_level},
		{"id": "CUSTODIAN", "name": "Offshore Custodians", "lvl": SettlementEngine.custodian_level},
		{"id": "LOBBYIST", "name": "EU Lobbyists", "lvl": SettlementEngine.lobbyist_level},
	]
	for s: Dictionary in specs:
		var role_id: String = String(s["id"])
		var lvl: int = int(s["lvl"])
		var cost: float = SettlementEngine.get_retainer_upgrade_cost(role_id)
		var btn: Button = _retainer_buttons[role_id]
		if cost < 0.0:
			btn.text = "%s — MAX LEVEL (Lv%d)" % [String(s["name"]), lvl]
			btn.disabled = true
			ThemeHelper.style_button(btn, ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER, ThemeHelper.COL_MUTED)
		else:
			btn.disabled = false
			btn.text = "%s (Lv%d -> Lv%d) · Hire %s" % [String(s["name"]), lvl, lvl + 1, ThemeHelper.format_usd(cost)]
			var can_afford: bool = MarketEngine.cash >= cost
			ThemeHelper.style_button(
				btn,
				ThemeHelper.COL_SURFACE_ALT if can_afford else ThemeHelper.COL_SURFACE,
				ThemeHelper.COL_CYAN if can_afford else ThemeHelper.COL_BORDER,
				ThemeHelper.COL_TEXT if can_afford else ThemeHelper.COL_MUTED
			)


func _on_upgrade_retainer(role_id: String) -> void:
	var res: Dictionary = SettlementEngine.upgrade_retainer(role_id)
	if bool(res.get("ok", false)):
		_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_CYAN)
		_feedback_lbl.text = "Retainer upgraded!"
	else:
		_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_RED)
		_feedback_lbl.text = String(res.get("error", ""))
	_refresh_all()
