class_name MarketsView
extends VBoxContainer

## Markets View: Equities & Crypto ticker list with sparklines, WHT badges,
## Ex-Dividend countdowns, and DeFi APY/Audit indicators.

signal asset_selected(symbol: String)

var _active_class: String = "EQUITY"
var _sort_mode: String = "DEFAULT" # DEFAULT, CHANGE, YIELD

var _btn_equities: Button
var _btn_crypto: Button
var _btn_sort: Button
var _status_label: Label
var _list_container: VBoxContainer
var _rows: Dictionary = {} # symbol -> Dictionary of child refs


func _ready() -> void:
	_build_ui()
	_rebuild_rows()
	MarketEngine.market_updated.connect(_refresh_rows)


func _build_ui() -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	add_child(header)

	_btn_equities = Button.new()
	_btn_equities.text = "EQUITIES (20)"
	_btn_equities.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_equities.custom_minimum_size = Vector2(0.0, 46.0)
	_btn_equities.pressed.connect(func() -> void: _set_class("EQUITY"))
	header.add_child(_btn_equities)

	_btn_crypto = Button.new()
	_btn_crypto.text = "CRYPTO & DEFI (8)"
	_btn_crypto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_crypto.custom_minimum_size = Vector2(0.0, 46.0)
	_btn_crypto.pressed.connect(func() -> void: _set_class("CRYPTO"))
	header.add_child(_btn_crypto)

	var sub_bar := HBoxContainer.new()
	sub_bar.add_theme_constant_override("separation", 8)
	add_child(sub_bar)

	_status_label = Label.new()
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", ThemeHelper.COL_MUTED)
	sub_bar.add_child(_status_label)

	_btn_sort = Button.new()
	_btn_sort.text = "Sort: A-Z"
	_btn_sort.custom_minimum_size = Vector2(124.0, 34.0)
	ThemeHelper.style_button(_btn_sort, ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER, ThemeHelper.COL_CYAN)
	_btn_sort.pressed.connect(_cycle_sort)
	sub_bar.add_child(_btn_sort)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	_list_container = VBoxContainer.new()
	_list_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_container.add_theme_constant_override("separation", 6)
	scroll.add_child(_list_container)

	_update_tab_styles()


func _set_class(cls: String) -> void:
	if _active_class == cls:
		return
	_active_class = cls
	_update_tab_styles()
	_rebuild_rows()


func _cycle_sort() -> void:
	if _sort_mode == "DEFAULT":
		_sort_mode = "CHANGE"
		_btn_sort.text = "Sort: 24h %"
	elif _sort_mode == "CHANGE":
		_sort_mode = "YIELD"
		_btn_sort.text = "Sort: ExDiv/APY"
	else:
		_sort_mode = "DEFAULT"
		_btn_sort.text = "Sort: A-Z"
	_rebuild_rows()


func _update_tab_styles() -> void:
	if _active_class == "EQUITY":
		ThemeHelper.style_button(_btn_equities, ThemeHelper.COL_CYAN.darkened(0.65), ThemeHelper.COL_CYAN, ThemeHelper.COL_TEXT)
		ThemeHelper.style_button(_btn_crypto, ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER, ThemeHelper.COL_MUTED)
	else:
		ThemeHelper.style_button(_btn_equities, ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER, ThemeHelper.COL_MUTED)
		ThemeHelper.style_button(_btn_crypto, ThemeHelper.COL_PURPLE.darkened(0.65), ThemeHelper.COL_PURPLE, ThemeHelper.COL_TEXT)


func _get_ordered_symbols() -> Array[String]:
	var syms: Array[String] = MarketEngine.get_sorted_symbols(_active_class)
	if _sort_mode == "CHANGE":
		syms.sort_custom(func(a: String, b: String) -> bool:
			return _get_change_pct(MarketEngine.assets[a]) > _get_change_pct(MarketEngine.assets[b])
		)
	elif _sort_mode == "YIELD":
		if _active_class == "EQUITY":
			syms.sort_custom(func(a: String, b: String) -> bool:
				return int(MarketEngine.assets[a]["ex_dividend_date"]) < int(MarketEngine.assets[b]["ex_dividend_date"])
			)
		else:
			syms.sort_custom(func(a: String, b: String) -> bool:
				return float(MarketEngine.assets[a]["amm_apy"]) > float(MarketEngine.assets[b]["amm_apy"])
			)
	return syms


func _rebuild_rows() -> void:
	for child: Node in _list_container.get_children():
		child.queue_free()
	_rows.clear()

	var syms: Array[String] = _get_ordered_symbols()
	for sym: String in syms:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(0.0, 68.0)
		card.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER, 8, 1, 8))
		_list_container.add_child(card)

		var row_btn := Button.new()
		row_btn.flat = true
		row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row_btn.pressed.connect(func() -> void: asset_selected.emit(sym))
		card.add_child(row_btn)

		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_theme_constant_override("separation", 8)
		card.add_child(hb)

		# Left column: Symbol + Name/Meta
		var left_vb := VBoxContainer.new()
		left_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_vb.add_theme_constant_override("separation", 2)
		hb.add_child(left_vb)

		var sym_lbl := Label.new()
		sym_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sym_lbl.add_theme_font_size_override("font_size", 15)
		sym_lbl.add_theme_color_override("font_color", ThemeHelper.COL_TEXT)
		left_vb.add_child(sym_lbl)

		var meta_lbl := Label.new()
		meta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		meta_lbl.add_theme_font_size_override("font_size", 11)
		meta_lbl.add_theme_color_override("font_color", ThemeHelper.COL_MUTED)
		left_vb.add_child(meta_lbl)

		# Middle: Sparkline
		var spark := Sparkline.new()
		spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spark.custom_minimum_size = Vector2(88.0, 42.0)
		spark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(spark)

		# Right column: Price + 24h % + Ex-Div / APY
		var right_vb := VBoxContainer.new()
		right_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right_vb.custom_minimum_size = Vector2(118.0, 0.0)
		right_vb.add_theme_constant_override("separation", 2)
		hb.add_child(right_vb)

		var price_lbl := Label.new()
		price_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		price_lbl.add_theme_font_size_override("font_size", 15)
		price_lbl.add_theme_color_override("font_color", ThemeHelper.COL_TEXT)
		right_vb.add_child(price_lbl)

		var chg_lbl := Label.new()
		chg_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		chg_lbl.add_theme_font_size_override("font_size", 11)
		right_vb.add_child(chg_lbl)

		_rows[sym] = {
			"sym": sym_lbl,
			"meta": meta_lbl,
			"spark": spark,
			"price": price_lbl,
			"chg": chg_lbl,
		}

	_refresh_rows()


func _refresh_rows() -> void:
	if _active_class == "EQUITY":
		var is_open: bool = MarketEngine.is_equity_market_open()
		_status_label.text = "EQUITY EXCHANGE: %s · Tap row to chart & trade" % ("OPEN" if is_open else "CLOSED (24/7 Crypto active)")
	else:
		_status_label.text = "ON-CHAIN 24/7 · Perp Funding every 8h · AMM Pools active"

	for sym: String in _rows.keys():
		if not MarketEngine.assets.has(sym):
			continue
		var a: Dictionary = MarketEngine.assets[sym]
		var r: Dictionary = _rows[sym]
		var pct: float = _get_change_pct(a)
		var is_pos: bool = pct >= 0.0

		var sym_lbl: Label = r["sym"]
		var meta_lbl: Label = r["meta"]
		var spark: Sparkline = r["spark"]
		var price_lbl: Label = r["price"]
		var chg_lbl: Label = r["chg"]

		sym_lbl.text = "%s  (%s)" % [sym, String(a["jurisdiction"])]
		if String(a["asset_class"]) == "EQUITY":
			var ticks_left: int = maxi(0, int(a["ex_dividend_date"]) - MarketEngine.current_tick)
			meta_lbl.text = "WHT %.1f%% · Div %.1f%% · ExDiv %dh" % [
				float(a["wht_rate"]) * 100.0,
				float(a["dividend_yield"]) * 100.0,
				ticks_left
			]
		else:
			if bool(a["rugged"]):
				meta_lbl.text = "RUGGED / EXPLOITED"
			else:
				meta_lbl.text = "APY %.0f%% · Audit %.0f%% · FR %+.3f%%" % [
					float(a["amm_apy"]) * 100.0,
					float(a["audit_score"]) * 100.0,
					float(a["funding_rate"]) * 100.0
				]

		price_lbl.text = ThemeHelper.format_price(float(a["price"]))
		chg_lbl.text = "%+.2f%% (24h)" % pct
		chg_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GREEN if is_pos else ThemeHelper.COL_RED)

		var candles: Array = a["candles"]
		var n: int = mini(24, candles.size())
		var pts := PackedFloat64Array()
		pts.resize(n)
		var start_i: int = candles.size() - n
		for i: int in range(n):
			pts[i] = float(candles[start_i + i]["close"])
		spark.set_data(pts, is_pos)


func _get_change_pct(a: Dictionary) -> float:
	var open_24: float = maxf(0.0001, float(a["open_24h"]))
	return ((float(a["price"]) - open_24) / open_24) * 100.0
