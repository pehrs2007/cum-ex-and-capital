extends ScrollContainer

## Book & Risk View: Desk P&L, margin ratio, compliance review index,
## Zurich/Luxembourg custody reserve, open positions, pending orders,
## liquidity pools, save controls, and institutional audit log.
## Optimized with visibility gating, throttling, and structural dirty checks.

var _dirty: bool = true
var _last_refresh_ms: int = 0
var _pos_sig: String = ""
var _ord_sig: String = ""
var _amm_sig: String = ""
var _log_sig: String = ""

var _pos_labels: Dictionary = {}
var _amm_labels: Dictionary = {}

var _root_vb: VBoxContainer
var _summary_lbl: Label
var _margin_bar: ProgressBar
var _margin_lbl: Label
var _heat_bar: ProgressBar
var _heat_lbl: Label
var _offshore_lbl: Label
var _positions_vb: VBoxContainer
var _orders_vb: VBoxContainer
var _amm_vb: VBoxContainer
var _log_vb: VBoxContainer
var _status_lbl: Label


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

	# 1. Book Summary & Risk Metrics
	var risk_vb := _make_section_card("BOOK SUMMARY & COMPLIANCE")
	_summary_lbl = Label.new()
	_summary_lbl.add_theme_font_size_override("font_size", 12)
	_summary_lbl.add_theme_color_override("font_color", ThemeHelper.COL_TEXT)
	risk_vb.add_child(_summary_lbl)

	_margin_lbl = Label.new()
	_margin_lbl.add_theme_font_size_override("font_size", 10)
	risk_vb.add_child(_margin_lbl)

	_margin_bar = ProgressBar.new()
	_margin_bar.min_value = 0.0
	_margin_bar.max_value = 100.0
	_margin_bar.show_percentage = false
	_margin_bar.custom_minimum_size = Vector2(0.0, 12.0)
	risk_vb.add_child(_margin_bar)

	_heat_lbl = Label.new()
	_heat_lbl.add_theme_font_size_override("font_size", 10)
	risk_vb.add_child(_heat_lbl)

	_heat_bar = ProgressBar.new()
	_heat_bar.min_value = 0.0
	_heat_bar.max_value = 100.0
	_heat_bar.show_percentage = false
	_heat_bar.custom_minimum_size = Vector2(0.0, 12.0)
	risk_vb.add_child(_heat_bar)

	# 2. Zurich / Luxembourg Custody Reserve
	var off_vb := _make_section_card("ZURICH / LUXEMBOURG CUSTODY RESERVE")
	_offshore_lbl = Label.new()
	_offshore_lbl.add_theme_font_size_override("font_size", 11)
	off_vb.add_child(_offshore_lbl)

	var off_hb := HBoxContainer.new()
	off_hb.add_theme_constant_override("separation", 6)
	off_vb.add_child(off_hb)

	var btn_wire := Button.new()
	btn_wire.text = "ALLOCATE 25% TO RESERVE"
	btn_wire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_wire.custom_minimum_size = Vector2(0.0, 34.0)
	ThemeHelper.style_button(btn_wire, ThemeHelper.COL_CYAN.darkened(0.65), ThemeHelper.COL_CYAN)
	btn_wire.pressed.connect(func() -> void:
		var r: Dictionary = SettlementEngine.transfer_to_offshore(MarketEngine.cash * 0.25)
		_set_status(bool(r["ok"]), "Allocated to Zurich reserve." if bool(r["ok"]) else String(r["error"]))
	)
	off_hb.add_child(btn_wire)

	var btn_repat := Button.new()
	btn_repat.text = "RECALL 50%"
	btn_repat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_repat.custom_minimum_size = Vector2(0.0, 34.0)
	ThemeHelper.style_button(btn_repat, ThemeHelper.COL_SURFACE_ALT, ThemeHelper.COL_GOLD)
	btn_repat.pressed.connect(func() -> void:
		var r: Dictionary = SettlementEngine.repatriate_from_offshore(SettlementEngine.offshore_stash * 0.50)
		_set_status(bool(r["ok"]), "Recalled funds to Frankfurt desk." if bool(r["ok"]) else String(r["error"]))
	)
	off_hb.add_child(btn_repat)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 10)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	off_vb.add_child(_status_lbl)

	# 3. Open Positions
	var pos_card := _make_section_card("OPEN POSITIONS (EQUITIES, SHORTS & PERPS)")
	_positions_vb = VBoxContainer.new()
	_positions_vb.add_theme_constant_override("separation", 5)
	pos_card.add_child(_positions_vb)

	# 4. Pending Limit / Stop Orders
	var ord_card := _make_section_card("WORKING LIMIT / STOP ORDERS")
	_orders_vb = VBoxContainer.new()
	_orders_vb.add_theme_constant_override("separation", 5)
	ord_card.add_child(_orders_vb)

	# 5. Active Liquidity Pools
	var amm_card := _make_section_card("ACTIVE LIQUIDITY POOLS (AMM)")
	_amm_vb = VBoxContainer.new()
	_amm_vb.add_theme_constant_override("separation", 5)
	amm_card.add_child(_amm_vb)

	# 6. Workstation State Save/Load
	var save_card := _make_section_card("WORKSTATION SESSION")
	var save_hb := HBoxContainer.new()
	save_hb.add_theme_constant_override("separation", 6)
	save_card.add_child(save_hb)

	var btn_save := Button.new()
	btn_save.text = "SAVE"
	btn_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_save.custom_minimum_size = Vector2(0.0, 32.0)
	ThemeHelper.style_button(btn_save, ThemeHelper.COL_GREEN.darkened(0.65), ThemeHelper.COL_GREEN)
	btn_save.pressed.connect(func() -> void:
		var ok: bool = SaveManager.save_game()
		_set_status(ok, "Session saved." if ok else "Save failed.")
	)
	save_hb.add_child(btn_save)

	var btn_load := Button.new()
	btn_load.text = "LOAD"
	btn_load.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_load.custom_minimum_size = Vector2(0.0, 32.0)
	ThemeHelper.style_button(btn_load, ThemeHelper.COL_CYAN.darkened(0.65), ThemeHelper.COL_CYAN)
	btn_load.pressed.connect(func() -> void:
		var ok: bool = SaveManager.load_game()
		_set_status(ok, "Session restored." if ok else "No saved session found.")
	)
	save_hb.add_child(btn_load)

	var btn_reset := Button.new()
	btn_reset.text = "NEW DESK"
	btn_reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_reset.custom_minimum_size = Vector2(0.0, 32.0)
	ThemeHelper.style_button(btn_reset, ThemeHelper.COL_RED.darkened(0.65), ThemeHelper.COL_RED)
	btn_reset.pressed.connect(func() -> void:
		SaveManager.reset_new_game()
		_set_status(true, "Initialized new desk session.")
	)
	save_hb.add_child(btn_reset)

	# 7. Audit & Execution Log
	var log_card := _make_section_card("DESK EXECUTION & COMPLIANCE LOG")
	_log_vb = VBoxContainer.new()
	_log_vb.add_theme_constant_override("separation", 2)
	log_card.add_child(_log_vb)


func _make_section_card(title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER, 0, 1, 8))
	_root_vb.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	vb.add_child(lbl)
	return vb


func _set_status(ok: bool, msg: String) -> void:
	_status_lbl.text = msg
	_status_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GREEN if ok else ThemeHelper.COL_RED)


func _refresh_all(force_rebuild: bool = false) -> void:
	_dirty = false
	_last_refresh_ms = Time.get_ticks_msec()

	var nw: float = MarketEngine.get_net_worth()
	var pos_eq: float = MarketEngine.get_total_position_equity()
	var amm_val: float = MarketEngine.get_total_amm_value()
	_summary_lbl.text = (
		"Desk NAV: %s   |   Clearing Cash: %s\n" +
		"Open Positions: %s   |   Liquidity Pools: %s\n" +
		"Total §45a WHT Credited: %s (%d filings)"
	) % [
		ThemeHelper.format_usd(nw),
		ThemeHelper.format_usd(MarketEngine.cash),
		ThemeHelper.format_usd(pos_eq),
		ThemeHelper.format_usd(amm_val),
		ThemeHelper.format_usd(SettlementEngine.total_tax_reclaimed),
		SettlementEngine.deals_completed
	]

	var health: float = MarketEngine.get_margin_health_ratio()
	var health_pct: float = clampf((health / 3.0) * 100.0, 0.0, 100.0)
	_margin_bar.value = health_pct
	var m_col: Color = ThemeHelper.COL_GREEN if health >= 2.0 else (ThemeHelper.COL_GOLD if health >= 1.25 else ThemeHelper.COL_RED)
	_margin_bar.add_theme_stylebox_override("fill", ThemeHelper.make_panel_style(m_col, m_col, 0, 0, 0))
	_margin_lbl.text = "Margin Coverage: %s (Maint. Req: %s)" % [
		"ADEQUATE" if health >= 9.9 else "%.2fx (Call < 1.25x)" % health,
		ThemeHelper.format_usd(MarketEngine.get_maintenance_margin_required())
	]
	_margin_lbl.add_theme_color_override("font_color", m_col)

	var heat: float = SettlementEngine.audit_heat
	_heat_bar.value = heat
	var h_col: Color = ThemeHelper.COL_CYAN if heat < 35.0 else (ThemeHelper.COL_GOLD if heat < 75.0 else ThemeHelper.COL_RED)
	_heat_bar.add_theme_stylebox_override("fill", ThemeHelper.make_panel_style(h_col, h_col, 0, 0, 0))
	var heat_status: String = "ROUTINE" if heat < 25.0 else ("ELEVATED" if heat < 60.0 else ("BZSt INQUIRY" if heat < 85.0 else "SPECIAL AUDIT PENDING"))
	_heat_lbl.text = "Compliance Review Index: %.1f%% — %s" % [heat, heat_status]
	_heat_lbl.add_theme_color_override("font_color", h_col)

	var fee_pct: float = maxf(1.0, (0.045 - float(SettlementEngine.custodian_level) * 0.007) * 100.0)
	_offshore_lbl.text = "Zurich / LU Reserve Balance: %s  |  Custody Wire Fee: %.1f%%" % [
		ThemeHelper.format_usd(SettlementEngine.offshore_stash), fee_pct
	]

	_refresh_positions(force_rebuild)
	_refresh_orders(force_rebuild)
	_refresh_amm(force_rebuild)
	_refresh_log(force_rebuild)


func _format_pos_text(pos: Dictionary) -> String:
	var sym: String = String(pos["symbol"])
	var pnl: float = MarketEngine.get_position_pnl(pos)
	var margin: float = float(pos["margin_usd"])
	var roe: float = (pnl / maxf(1.0, margin)) * 100.0
	return "%s %s (%.0fx) · Entry %s\nPnL: %s (%.1f%%) · Fees %s" % [
		String(pos["side"]), sym, float(pos["leverage"]),
		ThemeHelper.format_price(float(pos["entry_price"])),
		ThemeHelper.format_usd(pnl), roe,
		ThemeHelper.format_usd(float(pos["accrued_fees"]))
	]


func _refresh_positions(force_rebuild: bool = false) -> void:
	var sig_parts := PackedStringArray()
	for pos: Dictionary in MarketEngine.positions:
		sig_parts.append(str(int(pos["id"])))
	var new_sig: String = ",".join(sig_parts)

	if not force_rebuild and new_sig == _pos_sig:
		for pos: Dictionary in MarketEngine.positions:
			var pid: int = int(pos["id"])
			if _pos_labels.has(pid):
				var lbl: Label = _pos_labels[pid]
				var pnl: float = MarketEngine.get_position_pnl(pos)
				lbl.text = _format_pos_text(pos)
				lbl.add_theme_color_override("font_color", ThemeHelper.COL_GREEN if pnl >= 0.0 else ThemeHelper.COL_RED)
		return

	_pos_sig = new_sig
	_pos_labels.clear()
	for c: Node in _positions_vb.get_children():
		c.queue_free()
	if MarketEngine.positions.is_empty():
		_add_muted_label(_positions_vb, "No open positions.")
		return

	for pos: Dictionary in MarketEngine.positions:
		var pos_id: int = int(pos["id"])
		var pnl: float = MarketEngine.get_position_pnl(pos)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_positions_vb.add_child(row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.text = _format_pos_text(pos)
		lbl.add_theme_color_override("font_color", ThemeHelper.COL_GREEN if pnl >= 0.0 else ThemeHelper.COL_RED)
		row.add_child(lbl)
		_pos_labels[pos_id] = lbl

		var btn := Button.new()
		btn.text = "CLOSE"
		btn.custom_minimum_size = Vector2(68.0, 32.0)
		ThemeHelper.style_button(btn, ThemeHelper.COL_SURFACE_ALT, ThemeHelper.COL_RED)
		btn.pressed.connect(func() -> void:
			var r: Dictionary = MarketEngine.close_position(pos_id)
			if not bool(r.get("ok", false)):
				_set_status(false, String(r.get("error", "")))
		)
		row.add_child(btn)


func _refresh_orders(force_rebuild: bool = false) -> void:
	var sig_parts := PackedStringArray()
	for ord: Dictionary in MarketEngine.pending_orders:
		sig_parts.append(str(int(ord["id"])))
	var new_sig: String = ",".join(sig_parts)
	if not force_rebuild and new_sig == _ord_sig:
		return
	_ord_sig = new_sig

	for c: Node in _orders_vb.get_children():
		c.queue_free()
	if MarketEngine.pending_orders.is_empty():
		_add_muted_label(_orders_vb, "No working limit/stop orders.")
		return

	for ord: Dictionary in MarketEngine.pending_orders:
		var oid: int = int(ord["id"])
		var row := HBoxContainer.new()
		_orders_vb.add_child(row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.text = "%s %s %s @ %s (%s x%.0f)" % [
			String(ord["order_type"]), String(ord["side"]), String(ord["symbol"]),
			ThemeHelper.format_price(float(ord["trigger_price"])),
			ThemeHelper.format_usd(float(ord["margin_usd"])), float(ord["leverage"])
		]
		row.add_child(lbl)

		var btn := Button.new()
		btn.text = "CANCEL"
		btn.custom_minimum_size = Vector2(68.0, 28.0)
		ThemeHelper.style_button(btn, ThemeHelper.COL_SURFACE_ALT, ThemeHelper.COL_BORDER)
		btn.pressed.connect(func() -> void: MarketEngine.cancel_pending_order(oid))
		row.add_child(btn)


func _format_amm_text(lp: Dictionary) -> String:
	var stats: Dictionary = MarketEngine.get_amm_position_stats(lp)
	return "%s/USD LP · Val %s (PnL %s)\nIL: %s · Fees: +%s" % [
		String(lp["symbol"]),
		ThemeHelper.format_usd(float(stats["total_value"])),
		ThemeHelper.format_usd(float(stats["net_pnl"])),
		ThemeHelper.format_usd(float(stats["il_usd"])),
		ThemeHelper.format_usd(float(stats["accrued_fees"]))
	]


func _refresh_amm(force_rebuild: bool = false) -> void:
	var sig_parts := PackedStringArray()
	for lp: Dictionary in MarketEngine.amm_positions:
		sig_parts.append(str(int(lp["id"])))
	var new_sig: String = ",".join(sig_parts)

	if not force_rebuild and new_sig == _amm_sig:
		for lp: Dictionary in MarketEngine.amm_positions:
			var lid: int = int(lp["id"])
			if _amm_labels.has(lid):
				var lbl: Label = _amm_labels[lid]
				lbl.text = _format_amm_text(lp)
		return

	_amm_sig = new_sig
	_amm_labels.clear()
	for c: Node in _amm_vb.get_children():
		c.queue_free()
	if MarketEngine.amm_positions.is_empty():
		_add_muted_label(_amm_vb, "No active liquidity pool allocations.")
		return

	for lp: Dictionary in MarketEngine.amm_positions:
		var lp_id: int = int(lp["id"])
		var row := HBoxContainer.new()
		_amm_vb.add_child(row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.text = _format_amm_text(lp)
		lbl.add_theme_color_override("font_color", ThemeHelper.COL_PURPLE)
		row.add_child(lbl)
		_amm_labels[lp_id] = lbl

		var btn := Button.new()
		btn.text = "WITHDRAW"
		btn.custom_minimum_size = Vector2(78.0, 32.0)
		ThemeHelper.style_button(btn, ThemeHelper.COL_SURFACE_ALT, ThemeHelper.COL_PURPLE)
		btn.pressed.connect(func() -> void: MarketEngine.withdraw_amm_liquidity(lp_id))
		row.add_child(btn)


func _refresh_log(force_rebuild: bool = false) -> void:
	var top_msg: String = ""
	if not MarketEngine.event_log.is_empty():
		top_msg = "%d:%s" % [MarketEngine.event_log.size(), String(MarketEngine.event_log[0]["message"])]
	if not force_rebuild and top_msg == _log_sig:
		return
	_log_sig = top_msg

	for c: Node in _log_vb.get_children():
		c.queue_free()
	var count: int = mini(12, MarketEngine.event_log.size())
	for i: int in range(count):
		var ev: Dictionary = MarketEngine.event_log[i]
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", ThemeHelper.COL_MUTED)
		lbl.text = "[%s] [%s] %s" % [String(ev["time"]), String(ev["category"]), String(ev["message"])]
		_log_vb.add_child(lbl)


func _add_muted_label(parent: Node, txt: String) -> void:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", ThemeHelper.COL_MUTED)
	parent.add_child(lbl)
