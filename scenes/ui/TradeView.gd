class_name TradeView
extends Control

## Trade / Chart View: Interactive touch CandlestickChart, live Limit Order Book
## preview, and a slide-up Order Execution Drawer with quick-% sizing, leverage
## slider, Crypto AMM Liquidity mode, and Hold-to-Execute confirmation.

var current_symbol: String = "DBK"
var _drawer_open: bool = true
var _mode: String = "TRADE" # TRADE or AMM
var _order_type: String = "MARKET" # MARKET, LIMIT, STOP_LOSS, SHORT_SELL
var _side: String = "LONG" # LONG or SHORT
var _margin_pct: float = 0.25
var _leverage: float = 2.0

var _asset_title: Label
var _asset_price: Label
var _asset_meta: Label
var _chart: CandlestickChart
var _lob_bids_lbl: Label
var _lob_asks_lbl: Label
var _feedback_lbl: Label

var _drawer_panel: PanelContainer
var _drawer_toggle_btn: Button
var _drawer_body: VBoxContainer
var _btn_mode_trade: Button
var _btn_mode_amm: Button
var _type_buttons: Dictionary = {}
var _btn_side_long: Button
var _btn_side_short: Button
var _trigger_row: HBoxContainer
var _trigger_spin: SpinBox
var _pct_buttons: Dictionary = {}
var _lev_row: VBoxContainer
var _lev_label: Label
var _lev_slider: HSlider
var _preview_lbl: Label
var _hold_btn: HoldButton


func _ready() -> void:
	_build_ui()
	select_symbol(current_symbol)
	MarketEngine.market_updated.connect(_refresh_view)


func select_symbol(sym: String) -> void:
	if not MarketEngine.assets.has(sym):
		return
	current_symbol = sym
	var a: Dictionary = MarketEngine.assets[sym]
	if String(a["asset_class"]) != "CRYPTO" and _mode == "AMM":
		_mode = "TRADE"
	_trigger_spin.value = float(a["price"])
	_update_drawer_controls()
	_refresh_view()


func _build_ui() -> void:
	var root_vb := VBoxContainer.new()
	root_vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_vb.add_theme_constant_override("separation", 6)
	add_child(root_vb)

	# Asset header card
	var hdr_card := PanelContainer.new()
	hdr_card.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER, 8, 1, 8))
	root_vb.add_child(hdr_card)

	var hdr_vb := VBoxContainer.new()
	hdr_vb.add_theme_constant_override("separation", 2)
	hdr_card.add_child(hdr_vb)

	var top_line := HBoxContainer.new()
	hdr_vb.add_child(top_line)

	_asset_title = Label.new()
	_asset_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_asset_title.add_theme_font_size_override("font_size", 16)
	_asset_title.add_theme_color_override("font_color", ThemeHelper.COL_TEXT)
	top_line.add_child(_asset_title)

	_asset_price = Label.new()
	_asset_price.add_theme_font_size_override("font_size", 16)
	top_line.add_child(_asset_price)

	_asset_meta = Label.new()
	_asset_meta.add_theme_font_size_override("font_size", 11)
	_asset_meta.add_theme_color_override("font_color", ThemeHelper.COL_MUTED)
	hdr_vb.add_child(_asset_meta)

	# Chart toolbar (+ / - / Reset for desktop & quick touch zoom)
	var chart_tools := HBoxContainer.new()
	chart_tools.add_theme_constant_override("separation", 6)
	root_vb.add_child(chart_tools)

	var hint_lbl := Label.new()
	hint_lbl.text = "1-Finger Pan/Crosshair · 2-Finger Pinch Zoom"
	hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", ThemeHelper.COL_MUTED)
	chart_tools.add_child(hint_lbl)

	var btn_zoom_out := Button.new()
	btn_zoom_out.text = " - "
	btn_zoom_out.custom_minimum_size = Vector2(40.0, 30.0)
	ThemeHelper.style_button(btn_zoom_out)
	btn_zoom_out.pressed.connect(func() -> void: _chart.zoom_out())
	chart_tools.add_child(btn_zoom_out)

	var btn_zoom_in := Button.new()
	btn_zoom_in.text = " + "
	btn_zoom_in.custom_minimum_size = Vector2(40.0, 30.0)
	ThemeHelper.style_button(btn_zoom_in)
	btn_zoom_in.pressed.connect(func() -> void: _chart.zoom_in())
	chart_tools.add_child(btn_zoom_in)

	var btn_reset := Button.new()
	btn_reset.text = "1:1"
	btn_reset.custom_minimum_size = Vector2(44.0, 30.0)
	ThemeHelper.style_button(btn_reset)
	btn_reset.pressed.connect(func() -> void: _chart.reset_view())
	chart_tools.add_child(btn_reset)

	# Interactive Candlestick Chart
	_chart = CandlestickChart.new()
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chart.custom_minimum_size = Vector2(0.0, 210.0)
	root_vb.add_child(_chart)

	# Mini Limit Order Book (LOB) Depth strip
	var lob_card := PanelContainer.new()
	lob_card.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER, 6, 1, 6))
	root_vb.add_child(lob_card)

	var lob_hb := HBoxContainer.new()
	lob_hb.add_theme_constant_override("separation", 10)
	lob_card.add_child(lob_hb)

	_lob_bids_lbl = Label.new()
	_lob_bids_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lob_bids_lbl.add_theme_font_size_override("font_size", 11)
	_lob_bids_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GREEN)
	lob_hb.add_child(_lob_bids_lbl)

	_lob_asks_lbl = Label.new()
	_lob_asks_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lob_asks_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lob_asks_lbl.add_theme_font_size_override("font_size", 11)
	_lob_asks_lbl.add_theme_color_override("font_color", ThemeHelper.COL_RED)
	lob_hb.add_child(_lob_asks_lbl)

	# Slide-up Order Execution Drawer
	_drawer_panel = PanelContainer.new()
	_drawer_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_SURFACE_ALT, ThemeHelper.COL_BORDER, 12, 1, 10))
	root_vb.add_child(_drawer_panel)

	var drawer_root := VBoxContainer.new()
	drawer_root.add_theme_constant_override("separation", 6)
	_drawer_panel.add_child(drawer_root)

	_drawer_toggle_btn = Button.new()
	_drawer_toggle_btn.text = "▼ ORDER EXECUTION TICKET"
	_drawer_toggle_btn.custom_minimum_size = Vector2(0.0, 34.0)
	ThemeHelper.style_button(_drawer_toggle_btn, ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER, ThemeHelper.COL_GOLD)
	_drawer_toggle_btn.pressed.connect(_toggle_drawer)
	drawer_root.add_child(_drawer_toggle_btn)

	_drawer_body = VBoxContainer.new()
	_drawer_body.add_theme_constant_override("separation", 6)
	drawer_root.add_child(_drawer_body)

	# Mode row (Trade vs AMM LP for Crypto)
	var mode_hb := HBoxContainer.new()
	mode_hb.add_theme_constant_override("separation", 6)
	_drawer_body.add_child(mode_hb)

	_btn_mode_trade = Button.new()
	_btn_mode_trade.text = "ORDER BOOK TRADE"
	_btn_mode_trade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_mode_trade.custom_minimum_size = Vector2(0.0, 36.0)
	_btn_mode_trade.pressed.connect(func() -> void:
		_mode = "TRADE"
		_update_drawer_controls()
	)
	mode_hb.add_child(_btn_mode_trade)

	_btn_mode_amm = Button.new()
	_btn_mode_amm.text = "AMM LP (x*y=k)"
	_btn_mode_amm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_mode_amm.custom_minimum_size = Vector2(0.0, 36.0)
	_btn_mode_amm.pressed.connect(func() -> void:
		_mode = "AMM"
		_update_drawer_controls()
	)
	mode_hb.add_child(_btn_mode_amm)

	# Order Type buttons
	var type_hb := HBoxContainer.new()
	type_hb.add_theme_constant_override("separation", 4)
	_drawer_body.add_child(type_hb)

	for otype: String in ["MARKET", "LIMIT", "STOP_LOSS", "SHORT_SELL"]:
		var b := Button.new()
		b.text = otype.replace("_", " ")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, 34.0)
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func() -> void:
			_order_type = otype
			if otype == "SHORT_SELL":
				_side = "SHORT"
			_update_drawer_controls()
		)
		type_hb.add_child(b)
		_type_buttons[otype] = b

	# Side buttons (LONG / SHORT)
	var side_hb := HBoxContainer.new()
	side_hb.add_theme_constant_override("separation", 6)
	_drawer_body.add_child(side_hb)

	_btn_side_long = Button.new()
	_btn_side_long.text = "BUY / LONG"
	_btn_side_long.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_side_long.custom_minimum_size = Vector2(0.0, 38.0)
	_btn_side_long.pressed.connect(func() -> void:
		_side = "LONG"
		if _order_type == "SHORT_SELL":
			_order_type = "MARKET"
		_update_drawer_controls()
	)
	side_hb.add_child(_btn_side_long)

	_btn_side_short = Button.new()
	_btn_side_short.text = "SELL / SHORT"
	_btn_side_short.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_side_short.custom_minimum_size = Vector2(0.0, 38.0)
	_btn_side_short.pressed.connect(func() -> void:
		_side = "SHORT"
		_update_drawer_controls()
	)
	side_hb.add_child(_btn_side_short)

	# Trigger price row (visible for Limit / Stop-Loss)
	_trigger_row = HBoxContainer.new()
	_trigger_row.add_theme_constant_override("separation", 8)
	_drawer_body.add_child(_trigger_row)

	var trig_lbl := Label.new()
	trig_lbl.text = "Trigger Price ($):"
	trig_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trig_lbl.add_theme_font_size_override("font_size", 12)
	_trigger_row.add_child(trig_lbl)

	_trigger_spin = SpinBox.new()
	_trigger_spin.min_value = 0.01
	_trigger_spin.max_value = 500000.0
	_trigger_spin.step = 0.1
	_trigger_spin.custom_minimum_size = Vector2(150.0, 34.0)
	_trigger_row.add_child(_trigger_spin)

	# Quick % buttons
	var pct_hb := HBoxContainer.new()
	pct_hb.add_theme_constant_override("separation", 6)
	_drawer_body.add_child(pct_hb)

	var pct_specs: Array[Dictionary] = [
		{"label": "10%", "val": 0.10},
		{"label": "25%", "val": 0.25},
		{"label": "50%", "val": 0.50},
		{"label": "MAX", "val": 0.95},
	]
	for spec: Dictionary in pct_specs:
		var val: float = float(spec["val"])
		var pb := Button.new()
		pb.text = String(spec["label"])
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0.0, 36.0)
		pb.pressed.connect(func() -> void:
			_margin_pct = val
			_update_drawer_controls()
		)
		pct_hb.add_child(pb)
		_pct_buttons[val] = pb

	# Leverage slider
	_lev_row = VBoxContainer.new()
	_lev_row.add_theme_constant_override("separation", 2)
	_drawer_body.add_child(_lev_row)

	_lev_label = Label.new()
	_lev_label.add_theme_font_size_override("font_size", 12)
	_lev_label.add_theme_color_override("font_color", ThemeHelper.COL_TEXT)
	_lev_row.add_child(_lev_label)

	_lev_slider = HSlider.new()
	_lev_slider.min_value = 1.0
	_lev_slider.max_value = 10.0
	_lev_slider.step = 1.0
	_lev_slider.value = _leverage
	_lev_slider.custom_minimum_size = Vector2(0.0, 26.0)
	_lev_slider.value_changed.connect(func(v: float) -> void:
		_leverage = v
		_update_preview_text()
	)
	_lev_row.add_child(_lev_slider)

	# Preview & Hold-to-Execute
	_preview_lbl = Label.new()
	_preview_lbl.add_theme_font_size_override("font_size", 11)
	_preview_lbl.add_theme_color_override("font_color", ThemeHelper.COL_MUTED)
	_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_drawer_body.add_child(_preview_lbl)

	_hold_btn = HoldButton.new()
	_hold_btn.custom_minimum_size = Vector2(0.0, 52.0)
	_hold_btn.confirmed.connect(_on_execute_confirmed)
	_drawer_body.add_child(_hold_btn)

	_feedback_lbl = Label.new()
	_feedback_lbl.add_theme_font_size_override("font_size", 12)
	_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drawer_body.add_child(_feedback_lbl)


func _toggle_drawer() -> void:
	_drawer_open = not _drawer_open
	_drawer_body.visible = _drawer_open
	_drawer_toggle_btn.text = "▼ ORDER EXECUTION TICKET" if _drawer_open else "▲ EXPAND ORDER TICKET"


func _update_drawer_controls() -> void:
	var a: Dictionary = MarketEngine.assets.get(current_symbol, {})
	var is_crypto: bool = String(a.get("asset_class", "EQUITY")) == "CRYPTO"
	_btn_mode_amm.visible = is_crypto
	if not is_crypto:
		_mode = "TRADE"

	var is_trade: bool = (_mode == "TRADE")
	ThemeHelper.style_button(
		_btn_mode_trade,
		ThemeHelper.COL_CYAN.darkened(0.65) if is_trade else ThemeHelper.COL_SURFACE,
		ThemeHelper.COL_CYAN if is_trade else ThemeHelper.COL_BORDER
	)
	ThemeHelper.style_button(
		_btn_mode_amm,
		ThemeHelper.COL_PURPLE.darkened(0.65) if not is_trade else ThemeHelper.COL_SURFACE,
		ThemeHelper.COL_PURPLE if not is_trade else ThemeHelper.COL_BORDER
	)

	for otype: String in _type_buttons.keys():
		var b: Button = _type_buttons[otype]
		b.visible = is_trade
		var active: bool = (otype == _order_type)
		ThemeHelper.style_button(
			b,
			ThemeHelper.COL_GOLD.darkened(0.68) if active else ThemeHelper.COL_SURFACE,
			ThemeHelper.COL_GOLD if active else ThemeHelper.COL_BORDER
		)

	_btn_side_long.visible = is_trade
	_btn_side_short.visible = is_trade
	ThemeHelper.style_button(
		_btn_side_long,
		ThemeHelper.COL_GREEN.darkened(0.62) if _side == "LONG" else ThemeHelper.COL_SURFACE,
		ThemeHelper.COL_GREEN if _side == "LONG" else ThemeHelper.COL_BORDER
	)
	ThemeHelper.style_button(
		_btn_side_short,
		ThemeHelper.COL_RED.darkened(0.62) if _side == "SHORT" else ThemeHelper.COL_SURFACE,
		ThemeHelper.COL_RED if _side == "SHORT" else ThemeHelper.COL_BORDER
	)

	_trigger_row.visible = is_trade and (_order_type in ["LIMIT", "STOP_LOSS"])
	_lev_row.visible = is_trade

	for val: float in _pct_buttons.keys():
		var pb: Button = _pct_buttons[val]
		var active: bool = is_equal_approx(val, _margin_pct)
		ThemeHelper.style_button(
			pb,
			ThemeHelper.COL_CYAN.darkened(0.65) if active else ThemeHelper.COL_SURFACE,
			ThemeHelper.COL_CYAN if active else ThemeHelper.COL_BORDER
		)

	_update_preview_text()


func _update_preview_text() -> void:
	if not MarketEngine.assets.has(current_symbol):
		return
	var a: Dictionary = MarketEngine.assets[current_symbol]
	var margin_usd: float = maxf(0.0, MarketEngine.cash * _margin_pct)

	if _mode == "AMM":
		_preview_lbl.text = "Provide %s LP (50/50 x*y=k) · APY: %.0f%% · Audit: %.0f%% · Exposed to IL & Rug Risk" % [
			ThemeHelper.format_usd(margin_usd),
			float(a["amm_apy"]) * 100.0,
			float(a["audit_score"]) * 100.0
		]
		_hold_btn.set_button_style("HOLD TO ADD %s LIQUIDITY" % current_symbol, ThemeHelper.COL_PURPLE)
		return

	var notional: float = margin_usd * _leverage
	var slip_bps: float = MarketEngine.estimate_slippage_bps(current_symbol, notional)
	var borrow_str: String = " · Borrow %.1f%% APR" % (float(a["borrow_apr"]) * 100.0) if _side == "SHORT" else ""
	var gas_str: String = " · Gas $%.2f" % float(a["gas_fee"]) if float(a["gas_fee"]) > 0.0 else ""
	_lev_label.text = "Leverage: %.0fx   |   Margin: %s   |   Notional: %s" % [
		_leverage, ThemeHelper.format_usd(margin_usd), ThemeHelper.format_usd(notional)
	]
	_preview_lbl.text = "Est. Slippage: %.1fbps%s%s" % [slip_bps, borrow_str, gas_str]

	var col: Color = ThemeHelper.COL_GREEN if _side == "LONG" else ThemeHelper.COL_RED
	_hold_btn.set_button_style("HOLD TO %s %s %s (%.0fx)" % [_order_type.replace("_", " "), _side, current_symbol, _leverage], col)


func _on_execute_confirmed() -> void:
	var margin_usd: float = maxf(0.0, MarketEngine.cash * _margin_pct)
	var res: Dictionary
	if _mode == "AMM":
		res = MarketEngine.add_amm_liquidity(current_symbol, margin_usd)
	else:
		res = MarketEngine.submit_order(
			current_symbol,
			_order_type,
			_side,
			margin_usd,
			_leverage,
			_trigger_spin.value
		)

	if bool(res.get("ok", false)):
		_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GREEN)
		_feedback_lbl.text = "Executed! %s %s (%s)" % [
			"LP Added" if _mode == "AMM" else _side,
			current_symbol,
			ThemeHelper.format_usd(margin_usd)
		]
	else:
		_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_RED)
		_feedback_lbl.text = "Rejected: %s" % String(res.get("error", "Unknown error"))
	_refresh_view()


func _refresh_view() -> void:
	if not MarketEngine.assets.has(current_symbol):
		return
	var a: Dictionary = MarketEngine.assets[current_symbol]
	var price: float = float(a["price"])
	var open_24: float = maxf(0.0001, float(a["open_24h"]))
	var pct: float = ((price - open_24) / open_24) * 100.0

	_asset_title.text = "%s · %s" % [current_symbol, String(a["name"])]
	_asset_price.text = "%s (%+.2f%%)" % [ThemeHelper.format_price(price), pct]
	_asset_price.add_theme_color_override("font_color", ThemeHelper.COL_GREEN if pct >= 0.0 else ThemeHelper.COL_RED)

	if String(a["asset_class"]) == "EQUITY":
		var hrs: int = maxi(0, int(a["ex_dividend_date"]) - MarketEngine.current_tick)
		_asset_meta.text = "%s · WHT %.1f%% · Div $%.2f (%.1f%%) · Ex-Div in %dh · Regime: %s" % [
			String(a["jurisdiction"]),
			float(a["wht_rate"]) * 100.0,
			float(a["dividend_per_share"]),
			float(a["dividend_yield"]) * 100.0,
			hrs,
			String(a["regime"])
		]
	else:
		_asset_meta.text = "24/7 Crypto · Funding %+.3f%%/8h · AMM APY %.0f%% · Audit %.0f%% · %s" % [
			float(a["funding_rate"]) * 100.0,
			float(a["amm_apy"]) * 100.0,
			float(a["audit_score"]) * 100.0,
			"RUGGED!" if bool(a["rugged"]) else String(a["regime"])
		]

	_chart.set_symbol_and_candles(current_symbol, a["candles"])

	# LOB top-2 summary
	var ob: Dictionary = a.get("order_book", {})
	var bids: Array = ob.get("bids", [])
	var asks: Array = ob.get("asks", [])
	if bids.size() >= 2 and asks.size() >= 2:
		_lob_bids_lbl.text = "BIDS: %s (%s) | %s (%s)" % [
			ThemeHelper.format_price(float(bids[0]["price"])),
			ThemeHelper.format_usd(float(bids[0]["usd"])),
			ThemeHelper.format_price(float(bids[1]["price"])),
			ThemeHelper.format_usd(float(bids[1]["usd"]))
		]
		_lob_asks_lbl.text = "ASKS: %s (%s) | %s (%s)" % [
			ThemeHelper.format_price(float(asks[0]["price"])),
			ThemeHelper.format_usd(float(asks[0]["usd"])),
			ThemeHelper.format_price(float(asks[1]["price"])),
			ThemeHelper.format_usd(float(asks[1]["usd"]))
		]

	_update_preview_text()
