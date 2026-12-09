extends ScrollContainer

## Portfolio & Risk View: Net worth, margin health bar, Audit Heat gauge,
## offshore stash transfers, open positions, pending orders, DeFi AMM pools,
## save/load controls, and live event log.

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
	_refresh_all()
	MarketEngine.market_updated.connect(_refresh_all)
	SettlementEngine.settlement_updated.connect(_refresh_all)


func _build_ui() -> void:
	_root_vb = VBoxContainer.new()
	_root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vb.add_theme_constant_override("separation", 10)
	add_child(_root_vb)

	# 1. Net Worth & Risk Gauges
	var risk_vb := _make_section_card("PORTFOLIO & RISK TELEMETRY")
	_summary_lbl = Label.new()
	_summary_lbl.add_theme_font_size_override("font_size", 13)
	_summary_lbl.add_theme_color_override("font_color", ThemeHelper.COL_TEXT)
	risk_vb.add_child(_summary_lbl)

	_margin_lbl = Label.new()
	_margin_lbl.add_theme_font_size_override("font_size", 11)
	risk_vb.add_child(_margin_lbl)

	_margin_bar = ProgressBar.new()
	_margin_bar.min_value = 0.0
	_margin_bar.max_value = 100.0
	_margin_bar.show_percentage = false
	_margin_bar.custom_minimum_size = Vector2(0.0, 14.0)
	risk_vb.add_child(_margin_bar)

	_heat_lbl = Label.new()
	_heat_lbl.add_theme_font_size_override("font_size", 11)
	risk_vb.add_child(_heat_lbl)

	_heat_bar = ProgressBar.new()
	_heat_bar.min_value = 0.0
	_heat_bar.max_value = 100.0
	_heat_bar.show_percentage = false
	_heat_bar.custom_minimum_size = Vector2(0.0, 14.0)
	risk_vb.add_child(_heat_bar)

	# 2. Offshore Stash Controls
	var off_vb := _make_section_card("OFFSHORE STASH (ZURICH / CAYMAN)")
	_offshore_lbl = Label.new()
	_offshore_lbl.add_theme_font_size_override("font_size", 12)
	off_vb.add_child(_offshore_lbl)

	var off_hb := HBoxContainer.new()
	off_hb.add_theme_constant_override("separation", 8)
	off_vb.add_child(off_hb)

	var btn_wire := Button.new()
	btn_wire.text = "WIRE 25% CASH OFFSHORE"
	btn_wire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_wire.custom_minimum_size = Vector2(0.0, 42.0)
	ThemeHelper.style_button(btn_wire, ThemeHelper.COL_CYAN.darkened(0.65), ThemeHelper.COL_CYAN)
	btn_wire.pressed.connect(func() -> void:
		var r: Dictionary = SettlementEngine.transfer_to_offshore(MarketEngine.cash * 0.25)
		_set_status(bool(r["ok"]), "Wired offshore!" if bool(r["ok"]) else String(r["error"]))
	)
	off_hb.add_child(btn_wire)

	var btn_repat := Button.new()
	btn_repat.text = "REPATRIATE 50%"
	btn_repat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_repat.custom_minimum_size = Vector2(0.0, 42.0)
	ThemeHelper.style_button(btn_repat, ThemeHelper.COL_SURFACE_ALT, ThemeHelper.COL_GOLD)
	btn_repat.pressed.connect(func() -> void:
		var r: Dictionary = SettlementEngine.repatriate_from_offshore(SettlementEngine.offshore_stash * 0.50)
		_set_status(bool(r["ok"]), "Repatriated funds!" if bool(r["ok"]) else String(r["error"]))
	)
	off_hb.add_child(btn_repat)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	off_vb.add_child(_status_lbl)

	# 3. Open Positions
	var pos_card := _make_section_card("OPEN POSITIONS (EQUITIES, SHORTS & PERPS)")
	_positions_vb = VBoxContainer.new()
	_positions_vb.add_theme_constant_override("separation", 6)
	pos_card.add_child(_positions_vb)

	# 4. Pending Limit / Stop Orders
	var ord_card := _make_section_card("PENDING LIMIT / STOP ORDERS")
	_orders_vb = VBoxContainer.new()
	_orders_vb.add_theme_constant_override("separation", 6)
	ord_card.add_child(_orders_vb)

	# 5. Active AMM Liquidity Pools
	var amm_card := _make_section_card("ACTIVE DEFI AMM POOLS (x*y=k)")
	_amm_vb = VBoxContainer.new()
	_amm_vb.add_theme_constant_override("separation", 6)
	amm_card.add_child(_amm_vb)

	# 6. Save / Load / Reset (IndexedDB on HTML5)
	var save_card := _make_section_card("PERSISTENCE (INDEXEDDB / LOCAL SAVE)")
	var save_hb := HBoxContainer.new()
	save_hb.add_theme_constant_override("separation", 6)
	save_card.add_child(save_hb)

	var btn_save := Button.new()
	btn_save.text = "SAVE"
	btn_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_save.custom_minimum_size = Vector2(0.0, 40.0)
	ThemeHelper.style_button(btn_save, ThemeHelper.COL_GREEN.darkened(0.65), ThemeHelper.COL_GREEN)
	btn_save.pressed.connect(func() -> void:
		var ok: bool = SaveManager.save_game()
		_set_status(ok, "Saved to user:// storage!" if ok else "Save failed.")
	)
	save_hb.add_child(btn_save)

	var btn_load := Button.new()
	btn_load.text = "LOAD"
	btn_load.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_load.custom_minimum_size = Vector2(0.0, 40.0)
	ThemeHelper.style_button(btn_load, ThemeHelper.COL_CYAN.darkened(0.65), ThemeHelper.COL_CYAN)
	btn_load.pressed.connect(func() -> void:
		var ok: bool = SaveManager.load_game()
		_set_status(ok, "Loaded save!" if ok else "No save found.")
	)
	save_hb.add_child(btn_load)

	var btn_reset := Button.new()
	btn_reset.text = "NEW GAME"
	btn_reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_reset.custom_minimum_size = Vector2(0.0, 40.0)
	ThemeHelper.style_button(btn_reset, ThemeHelper.COL_RED.darkened(0.65), ThemeHelper.COL_RED)
	btn_reset.pressed.connect(func() -> void:
		SaveManager.reset_new_game()
		_set_status(true, "Started new simulation.")
	)
	save_hb.add_child(btn_reset)

	# 7. Event Log
	var log_card := _make_section_card("TERMINAL EVENT LOG")
	_log_vb = VBoxContainer.new()
	_log_vb.add_theme_constant_override("separation", 3)
	log_card.add_child(_log_vb)


func _make_section_card(title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER, 10, 1, 10))
	_root_vb.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	vb.add_child(lbl)
	return vb


func _set_status(ok: bool, msg: String) -> void:
	_status_lbl.text = msg
	_status_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GREEN if ok else ThemeHelper.COL_RED)


func _refresh_all() -> void:
	var nw: float = MarketEngine.get_net_worth()
	var pos_eq: float = MarketEngine.get_total_position_equity()
	var amm_val: float = MarketEngine.get_total_amm_value()
	_summary_lbl.text = (
		"Net Worth: %s   |   Domestic Cash: %s\n" +
		"Positions Equity: %s   |   DeFi LP: %s\n" +
		"Total WHT Reclaimed: %s (%d deals)"
	) % [
		ThemeHelper.format_usd(nw),
		ThemeHelper.format_usd(MarketEngine.cash),
		ThemeHelper.format_usd(pos_eq),
		ThemeHelper.format_usd(amm_val),
		ThemeHelper.format_usd(SettlementEngine.total_tax_reclaimed),
		SettlementEngine.deals_completed
	]

	# Margin Health
	var health: float = MarketEngine.get_margin_health_ratio()
	var health_pct: float = clampf((health / 3.0) * 100.0, 0.0, 100.0)
	_margin_bar.value = health_pct
	var m_col: Color = ThemeHelper.COL_GREEN if health >= 2.0 else (ThemeHelper.COL_GOLD if health >= 1.25 else ThemeHelper.COL_RED)
	_margin_bar.add_theme_stylebox_override("fill", ThemeHelper.make_panel_style(m_col, m_col, 4, 0, 0))
	_margin_lbl.text = "Margin Health: %s (Maint. Req: %s)" % [
		"SAFE" if health >= 9.9 else "%.2fx (Liq < 1.0x)" % health,
		ThemeHelper.format_usd(MarketEngine.get_maintenance_margin_required())
	]
	_margin_lbl.add_theme_color_override("font_color", m_col)

	# Audit Heat
	var heat: float = SettlementEngine.audit_heat
	_heat_bar.value = heat
	var h_col: Color = ThemeHelper.COL_CYAN if heat < 35.0 else (ThemeHelper.COL_GOLD if heat < 75.0 else ThemeHelper.COL_RED)
	_heat_bar.add_theme_stylebox_override("fill", ThemeHelper.make_panel_style(h_col, h_col, 4, 0, 0))
	var heat_status: String = "CLEAN" if heat < 25.0 else ("SCRUTINY" if heat < 60.0 else ("FINANZAMT WATCH" if heat < 85.0 else "IMMINENT DAWN RAID!"))
	_heat_lbl.text = "Audit Heat: %.1f%% — %s" % [heat, heat_status]
	_heat_lbl.add_theme_color_override("font_color", h_col)

	# Offshore
	var fee_pct: float = maxf(1.0, (0.045 - float(SettlementEngine.custodian_level) * 0.007) * 100.0)
	_offshore_lbl.text = "Protected Offshore Balance: %s  |  Wire Structuring Fee: %.1f%%" % [
		ThemeHelper.format_usd(SettlementEngine.offshore_stash), fee_pct
	]

	_refresh_positions()
	_refresh_orders()
	_refresh_amm()
	_refresh_log()


func _refresh_positions() -> void:
	for c: Node in _positions_vb.get_children():
		c.queue_free()
	if MarketEngine.positions.is_empty():
		_add_muted_label(_positions_vb, "No open positions.")
		return

	for pos: Dictionary in MarketEngine.positions:
		var pos_id: int = int(pos["id"])
		var sym: String = String(pos["symbol"])
		var pnl: float = MarketEngine.get_position_pnl(pos)
		var margin: float = float(pos["margin_usd"])
		var roe: float = (pnl / maxf(1.0, margin)) * 100.0

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_positions_vb.add_child(row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.text = "%s %s (%.0fx) · Entry %s\nPnL: %s (%.1f%%) · Fees %s" % [
			String(pos["side"]), sym, float(pos["leverage"]),
			ThemeHelper.format_price(float(pos["entry_price"])),
			ThemeHelper.format_usd(pnl), roe,
			ThemeHelper.format_usd(float(pos["accrued_fees"]))
		]
		lbl.add_theme_color_override("font_color", ThemeHelper.COL_GREEN if pnl >= 0.0 else ThemeHelper.COL_RED)
		row.add_child(lbl)

		var btn := Button.new()
		btn.text = "CLOSE"
		btn.custom_minimum_size = Vector2(74.0, 38.0)
		ThemeHelper.style_button(btn, ThemeHelper.COL_SURFACE_ALT, ThemeHelper.COL_RED)
		btn.pressed.connect(func() -> void:
			var r: Dictionary = MarketEngine.close_position(pos_id)
			if not bool(r.get("ok", false)):
				_set_status(false, String(r.get("error", "")))
		)
		row.add_child(btn)


func _refresh_orders() -> void:
	for c: Node in _orders_vb.get_children():
		c.queue_free()
	if MarketEngine.pending_orders.is_empty():
		_add_muted_label(_orders_vb, "No pending Limit/Stop orders.")
		return

	for ord: Dictionary in MarketEngine.pending_orders:
		var oid: int = int(ord["id"])
		var row := HBoxContainer.new()
		_orders_vb.add_child(row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.text = "%s %s %s @ %s (%s x%.0f)" % [
			String(ord["order_type"]), String(ord["side"]), String(ord["symbol"]),
			ThemeHelper.format_price(float(ord["trigger_price"])),
			ThemeHelper.format_usd(float(ord["margin_usd"])), float(ord["leverage"])
		]
		row.add_child(lbl)

		var btn := Button.new()
		btn.text = "CANCEL"
		btn.custom_minimum_size = Vector2(74.0, 34.0)
		ThemeHelper.style_button(btn, ThemeHelper.COL_SURFACE_ALT, ThemeHelper.COL_BORDER)
		btn.pressed.connect(func() -> void: MarketEngine.cancel_pending_order(oid))
		row.add_child(btn)


func _refresh_amm() -> void:
	for c: Node in _amm_vb.get_children():
		c.queue_free()
	if MarketEngine.amm_positions.is_empty():
		_add_muted_label(_amm_vb, "No active AMM liquidity pools.")
		return

	for lp: Dictionary in MarketEngine.amm_positions:
		var lp_id: int = int(lp["id"])
		var stats: Dictionary = MarketEngine.get_amm_position_stats(lp)
		var row := HBoxContainer.new()
		_amm_vb.add_child(row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.text = "%s/USD LP · Val %s (PnL %s)\nIL: %s · Fees: +%s" % [
			String(lp["symbol"]),
			ThemeHelper.format_usd(float(stats["total_value"])),
			ThemeHelper.format_usd(float(stats["net_pnl"])),
			ThemeHelper.format_usd(float(stats["il_usd"])),
			ThemeHelper.format_usd(float(stats["accrued_fees"]))
		]
		lbl.add_theme_color_override("font_color", ThemeHelper.COL_PURPLE)
		row.add_child(lbl)

		var btn := Button.new()
		btn.text = "PULL LP"
		btn.custom_minimum_size = Vector2(78.0, 38.0)
		ThemeHelper.style_button(btn, ThemeHelper.COL_SURFACE_ALT, ThemeHelper.COL_PURPLE)
		btn.pressed.connect(func() -> void: MarketEngine.withdraw_amm_liquidity(lp_id))
		row.add_child(btn)


func _refresh_log() -> void:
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
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", ThemeHelper.COL_MUTED)
	parent.add_child(lbl)
