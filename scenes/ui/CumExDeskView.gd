extends ScrollContainer

## Physical Paper Dossier — Corporate Actions & Securities Lending (Wooden In-Tray).
## Styled as cream bond paper forms inside a manila folder with dark charcoal ink
## and rubber-stamp action buttons.

var _selected_symbol: String = "DBK"
var _deal_type: String = "CUM_CUM"
var _collat_pct: float = 0.25
var _dirty: bool = true
var _last_refresh_ms: int = 0
var _pipeline_sig: String = ""

var _root_vb: VBoxContainer
var _target_grid: GridContainer
var _target_buttons: Array[Button] = []
var _target_symbols: Array[String] = []
var _btn_cum_cum: Button
var _btn_cum_ex: Button
var _mode_desc_lbl: Label
var _pct_buttons: Dictionary = {}
var _preview_lbl: Label
var _hold_structure_btn: HoldButton
var _feedback_lbl: Label
var _pipeline_vb: VBoxContainer
var _pipeline_labels: Dictionary = {}
var _retainer_buttons: Dictionary = {}
var _retainer_info_lbl: Label


func _ready() -> void:
	_build_ui()
	_refresh_all(true)
	MarketEngine.market_updated.connect(_on_data_updated)
	SettlementEngine.settlement_updated.connect(_on_settlement_updated)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree() and _dirty:
		_refresh_all(true)


func _on_data_updated() -> void:
	_dirty = true
	if not is_visible_in_tree():
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_refresh_ms < 250:
		return
	_refresh_all(false)


func _on_settlement_updated() -> void:
	_dirty = true
	if is_visible_in_tree():
		_refresh_all(true)


func refresh_if_dirty() -> void:
	if _dirty:
		_refresh_all(true)


func _build_ui() -> void:
	_root_vb = VBoxContainer.new()
	_root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vb.add_theme_constant_override("separation", 8)
	add_child(_root_vb)

	# 1. Dividend Record-Date Schedule (Paper Form Section)
	var radar_card := _make_paper_section("FORM 1 — DIVIDEND RECORD-DATE SCHEDULE (SELECT ISSUER)")
	_target_grid = GridContainer.new()
	_target_grid.columns = 3
	_target_grid.add_theme_constant_override("h_separation", 5)
	_target_grid.add_theme_constant_override("v_separation", 5)
	radar_card.add_child(_target_grid)

	for i: int in range(6):
		var idx: int = i
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 40.0)
		btn.add_theme_font_size_override("font_size", 10)
		btn.pressed.connect(func() -> void:
			if idx < _target_symbols.size():
				_selected_symbol = _target_symbols[idx]
				_refresh_targets()
				_refresh_builder()
		)
		_target_grid.add_child(btn)
		_target_buttons.append(btn)

	# 2. Securities Lending & Settlement Instruction Sheet
	var builder_card := _make_paper_section("FORM 2 — SECURITIES LENDING & SETTLEMENT INSTRUCTION")

	var mode_hb := HBoxContainer.new()
	mode_hb.add_theme_constant_override("separation", 6)
	builder_card.add_child(mode_hb)

	_btn_cum_cum = Button.new()
	_btn_cum_cum.text = "GMSLA SHARE LOAN (TREATY)"
	_btn_cum_cum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_cum_cum.custom_minimum_size = Vector2(0.0, 32.0)
	_btn_cum_cum.add_theme_font_size_override("font_size", 11)
	_btn_cum_cum.pressed.connect(func() -> void:
		_deal_type = "CUM_CUM"
		_refresh_builder()
	)
	mode_hb.add_child(_btn_cum_cum)

	_btn_cum_ex = Button.new()
	_btn_cum_ex.text = "SHORT-DELIVERY T+2 (OMNIBUS)"
	_btn_cum_ex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_cum_ex.custom_minimum_size = Vector2(0.0, 32.0)
	_btn_cum_ex.add_theme_font_size_override("font_size", 11)
	_btn_cum_ex.pressed.connect(func() -> void:
		_deal_type = "CUM_EX"
		_refresh_builder()
	)
	mode_hb.add_child(_btn_cum_ex)

	_mode_desc_lbl = Label.new()
	_mode_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_desc_lbl.add_theme_font_size_override("font_size", 10)
	_mode_desc_lbl.add_theme_color_override("font_color", ThemeHelper.COL_INK_MUTED)
	builder_card.add_child(_mode_desc_lbl)

	var pct_hb := HBoxContainer.new()
	pct_hb.add_theme_constant_override("separation", 6)
	builder_card.add_child(pct_hb)

	for pct: float in [0.10, 0.25, 0.50, 0.75]:
		var pb := Button.new()
		pb.text = "%d%% Cash" % int(pct * 100.0)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0.0, 28.0)
		pb.add_theme_font_size_override("font_size", 10)
		pb.pressed.connect(func() -> void:
			_collat_pct = pct
			_refresh_builder()
		)
		pct_hb.add_child(pb)
		_pct_buttons[pct] = pb

	_preview_lbl = Label.new()
	_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_lbl.add_theme_font_size_override("font_size", 11)
	_preview_lbl.add_theme_color_override("font_color", ThemeHelper.COL_INK)
	builder_card.add_child(_preview_lbl)

	_hold_structure_btn = HoldButton.new()
	_hold_structure_btn.paper_mode = true
	_hold_structure_btn.custom_minimum_size = Vector2(0.0, 40.0)
	_hold_structure_btn.confirmed.connect(_on_structure_confirmed)
	builder_card.add_child(_hold_structure_btn)

	_feedback_lbl = Label.new()
	_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_lbl.add_theme_font_size_override("font_size", 11)
	builder_card.add_child(_feedback_lbl)

	# 3. Clearstream T+2 Settlement & §45a Tax Vouchers
	var pipe_card := _make_paper_section("FORM 3 — CLEARSTREAM T+2 SETTLEMENT & §45a TAX VOUCHERS")
	_pipeline_vb = VBoxContainer.new()
	_pipeline_vb.add_theme_constant_override("separation", 5)
	pipe_card.add_child(_pipeline_vb)

	# 4. External Counsel & Custody Engagements
	var def_card := _make_paper_section("FORM 4 — EXTERNAL COUNSEL, SUB-CUSTODY & LIAISON")
	_retainer_info_lbl = Label.new()
	_retainer_info_lbl.add_theme_font_size_override("font_size", 10)
	_retainer_info_lbl.add_theme_color_override("font_color", ThemeHelper.COL_INK_MUTED)
	def_card.add_child(_retainer_info_lbl)

	var roles: Array[Dictionary] = [
		{"id": "LAWYER", "title": "External Tax Counsel"},
		{"id": "CUSTODIAN", "title": "Sub-Custodian Network (LU/CH)"},
		{"id": "LOBBYIST", "title": "Regulatory Affairs (Brussels)"},
	]
	for r: Dictionary in roles:
		var role_id: String = String(r["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0.0, 34.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(func() -> void: _on_upgrade_retainer(role_id))
		def_card.add_child(btn)
		_retainer_buttons[role_id] = btn


func _make_paper_section(title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_PAPER, ThemeHelper.COL_PAPER_LINE, 0, 1, 8))
	_root_vb.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", ThemeHelper.COL_STAMP_NAVY)
	vb.add_child(lbl)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.color = ThemeHelper.COL_PAPER_LINE
	vb.add_child(sep)
	return vb


func _refresh_all(force_pipeline: bool = false) -> void:
	_dirty = false
	_last_refresh_ms = Time.get_ticks_msec()
	_refresh_targets()
	_refresh_builder()
	_refresh_pipeline(force_pipeline)
	_refresh_retainers()


func _refresh_targets() -> void:
	var upcoming: Array = SettlementEngine.get_upcoming_ex_div_equities()
	var limit: int = mini(6, upcoming.size())
	_target_symbols.clear()
	if limit > 0 and not MarketEngine.assets.has(_selected_symbol):
		_selected_symbol = String(upcoming[0]["symbol"])

	for i: int in range(6):
		var btn: Button = _target_buttons[i]
		if i >= limit:
			btn.visible = false
			continue
		btn.visible = true
		var item: Dictionary = upcoming[i]
		var sym: String = String(item["symbol"])
		_target_symbols.append(sym)
		btn.text = "%s (%s %.0f%% WHT)\nDiv %.1f%% · Ex %dh" % [
			sym,
			String(item["jurisdiction"]),
			float(item["wht_rate"]) * 100.0,
			float(item["dividend_yield"]) * 100.0,
			int(item["ticks_until"])
		]
		var active: bool = (sym == _selected_symbol)
		ThemeHelper.style_button(
			btn,
			Color(0.96, 0.90, 0.68, 1.0) if active else ThemeHelper.COL_PAPER_ALT,
			ThemeHelper.COL_STAMP_NAVY if active else ThemeHelper.COL_PAPER_LINE,
			ThemeHelper.COL_INK
		)


func _refresh_builder() -> void:
	ThemeHelper.style_button(
		_btn_cum_cum,
		Color(0.84, 0.89, 0.95, 1.0) if _deal_type == "CUM_CUM" else ThemeHelper.COL_PAPER_ALT,
		ThemeHelper.COL_STAMP_NAVY if _deal_type == "CUM_CUM" else ThemeHelper.COL_PAPER_LINE,
		ThemeHelper.COL_STAMP_NAVY if _deal_type == "CUM_CUM" else ThemeHelper.COL_INK_MUTED
	)
	ThemeHelper.style_button(
		_btn_cum_ex,
		Color(0.95, 0.88, 0.72, 1.0) if _deal_type == "CUM_EX" else ThemeHelper.COL_PAPER_ALT,
		ThemeHelper.COL_MANILA_EDGE if _deal_type == "CUM_EX" else ThemeHelper.COL_PAPER_LINE,
		ThemeHelper.COL_INK if _deal_type == "CUM_EX" else ThemeHelper.COL_INK_MUTED
	)

	if _deal_type == "CUM_CUM":
		_mode_desc_lbl.text = "GMSLA stock loan transferring beneficial ownership over record date to capture WHT treaty differential."
	else:
		_mode_desc_lbl.text = "Cum-dividend short sale settled T+2 ex-dividend via Clearstream omnibus sub-custody (§45a EStG voucher cycle)."

	for pct: float in _pct_buttons.keys():
		var pb: Button = _pct_buttons[pct]
		var active: bool = is_equal_approx(pct, _collat_pct)
		ThemeHelper.style_button(
			pb,
			Color(0.84, 0.89, 0.95, 1.0) if active else ThemeHelper.COL_PAPER_ALT,
			ThemeHelper.COL_STAMP_NAVY if active else ThemeHelper.COL_PAPER_LINE,
			ThemeHelper.COL_INK
		)

	var collat: float = maxf(0.0, MarketEngine.cash * _collat_pct)
	var prev: Dictionary = SettlementEngine.preview_deal(_selected_symbol, _deal_type, collat)
	if prev.is_empty():
		_preview_lbl.text = "Select an issuer with an upcoming dividend record date."
		return

	var ex_in: int = maxi(0, int(prev["ex_dividend_date"]) - MarketEngine.current_tick)
	_preview_lbl.text = (
		"Issuer: %s (Ex-Date in %dh · WHT %.1f%% · Div %.1f%%)\n" +
		"Margin Collateral: %s -> Hedged Notional: %s (%.0fx)\n" +
		"Clearing Fee: %s  |  Est. §45a WHT Credit: +%s\n" +
		"Est. BZSt Review Impact: +%.1f%% (Current Index: %.1f%%)"
	) % [
		_selected_symbol, ex_in, float(prev["wht_rate"]) * 100.0, float(prev["div_yield"]) * 100.0,
		ThemeHelper.format_usd(collat), ThemeHelper.format_usd(float(prev["notional_usd"])), float(prev["leverage_mult"]),
		ThemeHelper.format_usd(float(prev["structuring_fee"])), ThemeHelper.format_usd(float(prev["expected_reclaim"])),
		float(prev["est_heat"]), SettlementEngine.audit_heat
	]

	var label_name: String = "T+2 SHORT-DELIVERY" if _deal_type == "CUM_EX" else "GMSLA LOAN"
	var col: Color = ThemeHelper.COL_STAMP_NAVY if _deal_type == "CUM_CUM" else ThemeHelper.COL_STAMP_RED
	_hold_structure_btn.set_button_style("HOLD TO STAMP & BOOK %s (%s)" % [label_name, _selected_symbol], col)


func _on_structure_confirmed() -> void:
	var collat: float = maxf(0.0, MarketEngine.cash * _collat_pct)
	var res: Dictionary = SettlementEngine.structure_deal(_selected_symbol, _deal_type, collat)
	if bool(res.get("ok", false)):
		_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_STAMP_GREEN)
		_feedback_lbl.text = "STAMPED & FILED: %s booked for Clearstream T+2 settlement." % _selected_symbol
	else:
		_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_STAMP_RED)
		_feedback_lbl.text = "REJECTED: %s" % String(res.get("error", ""))
	_refresh_all(true)


func _format_deal_line(deal: Dictionary) -> String:
	var status: String = String(deal["status"])
	var status_text: String = ""
	if status == "STRUCTURED":
		var wait_ex: int = maxi(0, int(deal["ex_div_tick"]) - MarketEngine.current_tick)
		status_text = "Pending Ex-Date (%dh)" % wait_ex
	elif status == "EX_DIV_CROSSED":
		var wait_t2: int = maxi(0, int(deal["settle_tick"]) - MarketEngine.current_tick)
		status_text = "Clearstream T+2 Lag (%dh left)" % wait_t2
	else:
		status_text = "§45a VOUCHER ISSUED — READY TO FILE"

	var dtype_label: String = "T+2 OMNIBUS" if String(deal["deal_type"]) == "CUM_EX" else "GMSLA LOAN"
	return "[%s] %s (%s) · %s\nEst. Credit: +%s · Compliance Impact: +%.1f%%" % [
		dtype_label,
		String(deal["symbol"]),
		String(deal["jurisdiction"]),
		status_text,
		ThemeHelper.format_usd(float(deal["expected_reclaim"])),
		float(deal["est_heat"])
	]


func _refresh_pipeline(force_rebuild: bool = false) -> void:
	var sig_parts := PackedStringArray()
	for deal: Dictionary in SettlementEngine.active_deals:
		sig_parts.append("%d:%s" % [int(deal["id"]), String(deal["status"])])
	var new_sig: String = ",".join(sig_parts)

	if not force_rebuild and new_sig == _pipeline_sig:
		for deal: Dictionary in SettlementEngine.active_deals:
			var did: int = int(deal["id"])
			if _pipeline_labels.has(did):
				var lbl: Label = _pipeline_labels[did]
				lbl.text = _format_deal_line(deal)
		return

	_pipeline_sig = new_sig
	_pipeline_labels.clear()
	for c: Node in _pipeline_vb.get_children():
		c.queue_free()

	if SettlementEngine.active_deals.is_empty():
		var empty := Label.new()
		empty.text = "No pending Clearstream vouchers in folder. Book an instruction above prior to ex-date."
		empty.add_theme_font_size_override("font_size", 11)
		empty.add_theme_color_override("font_color", ThemeHelper.COL_INK_MUTED)
		_pipeline_vb.add_child(empty)
		return

	var card_style: StyleBoxFlat = ThemeHelper.make_panel_style(ThemeHelper.COL_PAPER_ALT, ThemeHelper.COL_PAPER_LINE, 0, 1, 6)
	for deal: Dictionary in SettlementEngine.active_deals:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", card_style)
		_pipeline_vb.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var deal_id: int = int(deal["id"])
		var status: String = String(deal["status"])

		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", ThemeHelper.COL_INK)
		lbl.text = _format_deal_line(deal)
		vb.add_child(lbl)
		_pipeline_labels[deal_id] = lbl

		if status == "CERTS_ISSUED":
			var claim_btn := Button.new()
			claim_btn.text = "STAMP & FILE §45a WHT VOUCHER (+%s)" % ThemeHelper.format_usd(float(deal["expected_reclaim"]))
			claim_btn.custom_minimum_size = Vector2(0.0, 32.0)
			ThemeHelper.style_button(claim_btn, Color(0.84, 0.93, 0.85, 1.0), ThemeHelper.COL_STAMP_GREEN, ThemeHelper.COL_STAMP_GREEN)
			claim_btn.pressed.connect(func() -> void:
				var r: Dictionary = SettlementEngine.submit_tax_reclaim(deal_id)
				if bool(r.get("ok", false)):
					_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_STAMP_GREEN)
					_feedback_lbl.text = "BZSt Voucher Credited: +%s" % ThemeHelper.format_usd(float(r["payout"]))
				_refresh_all(true)
			)
			vb.add_child(claim_btn)


func _refresh_retainers() -> void:
	_retainer_info_lbl.text = "Weekly Advisory & Custody Fees: %s  |  Review Factor: %.2fx" % [
		ThemeHelper.format_usd(SettlementEngine.get_weekly_retainer_cost()),
		SettlementEngine.regulatory_scrutiny
	]
	var specs: Array[Dictionary] = [
		{"id": "LAWYER", "name": "External Tax Counsel", "lvl": SettlementEngine.lawyer_level},
		{"id": "CUSTODIAN", "name": "Sub-Custodian Network (LU/CH)", "lvl": SettlementEngine.custodian_level},
		{"id": "LOBBYIST", "name": "Regulatory Affairs (Brussels)", "lvl": SettlementEngine.lobbyist_level},
	]
	for s: Dictionary in specs:
		var role_id: String = String(s["id"])
		var lvl: int = int(s["lvl"])
		var cost: float = SettlementEngine.get_retainer_upgrade_cost(role_id)
		var btn: Button = _retainer_buttons[role_id]
		if cost < 0.0:
			btn.text = "%s — MAX TIER (Lv%d)" % [String(s["name"]), lvl]
			btn.disabled = true
			ThemeHelper.style_button(btn, ThemeHelper.COL_PAPER_ALT, ThemeHelper.COL_PAPER_LINE, ThemeHelper.COL_INK_MUTED)
		else:
			btn.disabled = false
			btn.text = "%s (Lv%d -> Lv%d) · Retain %s" % [String(s["name"]), lvl, lvl + 1, ThemeHelper.format_usd(cost)]
			var can_afford: bool = MarketEngine.cash >= cost
			ThemeHelper.style_button(
				btn,
				ThemeHelper.COL_PAPER_ALT if can_afford else ThemeHelper.COL_PAPER,
				ThemeHelper.COL_STAMP_NAVY if can_afford else ThemeHelper.COL_PAPER_LINE,
				ThemeHelper.COL_INK if can_afford else ThemeHelper.COL_INK_MUTED
			)


func _on_upgrade_retainer(role_id: String) -> void:
	var res: Dictionary = SettlementEngine.upgrade_retainer(role_id)
	if bool(res.get("ok", false)):
		_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_STAMP_NAVY)
		_feedback_lbl.text = "Engagement letter signed."
	else:
		_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_STAMP_RED)
		_feedback_lbl.text = String(res.get("error", ""))
	_refresh_all(true)
