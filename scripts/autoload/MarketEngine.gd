extends Node

## Core deterministic tick-based financial market, order book, margin, dividend,
## crypto perpetual futures, and AMM liquidity pool simulation engine.

signal tick_advanced(tick: int)
signal market_updated()
signal order_executed(order: Dictionary)
signal margin_call_triggered(margin_ratio: float)
signal position_liquidated(position: Dictionary, loss: float)
signal ex_dividend_triggered(symbol: String, div_per_share: float, wht_rate: float)
signal dividend_paid(symbol: String, net_amount: float, wht_paid: float)
signal rug_pull_occurred(symbol: String, loss_usd: float)
signal log_event(category: String, message: String)

const STARTING_CASH: float = 250000.0
const MAX_CANDLES: int = 160
const MAINTENANCE_MARGIN_RATE: float = 0.065
const HOURS_PER_YEAR: float = 8760.0
const TRADING_HOURS_PER_YEAR: float = 2016.0 # 252 * 8

var sim_seed: int = 20250401
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var current_tick: int = 9 # Start Day 1 (Monday) at 09:00 market open
var speed_multiplier: int = 1 # 0 = Pause, 1, 5, 20
var _tick_accumulator: float = 0.0
var is_frozen: bool = false # Set true if domestic accounts are frozen during audit
var is_game_over: bool = false

var cash: float = STARTING_CASH
var assets: Dictionary = {} # symbol -> Dictionary
var positions: Array = [] # Array of open position Dictionaries
var pending_orders: Array = [] # Limit & Stop-Loss orders
var pending_dividends: Array = [] # Standard dividend receivables awaiting payment_date
var amm_positions: Array = [] # Active DeFi LP positions
var event_log: Array = [] # Recent timestamped events

var _next_id: int = 1
var _margin_call_active: bool = false
var _last_autosave_ms: int = 0


func _ready() -> void:
	reset_simulation(sim_seed)


func reset_simulation(new_seed: int = 20250401) -> void:
	sim_seed = new_seed
	rng = RandomNumberGenerator.new()
	rng.seed = sim_seed
	current_tick = 9
	speed_multiplier = 1
	_tick_accumulator = 0.0
	is_frozen = false
	is_game_over = false
	cash = STARTING_CASH
	positions.clear()
	pending_orders.clear()
	pending_dividends.clear()
	amm_positions.clear()
	event_log.clear()
	_next_id = 1
	_margin_call_active = false
	_last_autosave_ms = Time.get_ticks_msec()

	assets = AssetGenerator.generate_all_assets(sim_seed)
	for sym: String in assets.keys():
		assets[sym]["lob_imbalance"] = rng.randf_range(-0.3, 0.3)

	_push_log("DESK", "Frankfurt session open. Desk allocation: $%.0f" % cash)
	market_updated.emit()


func _process(delta: float) -> void:
	if speed_multiplier <= 0 or is_game_over:
		return
	var ticks_per_sec: float = float(speed_multiplier)
	_tick_accumulator += delta * ticks_per_sec
	var steps: int = int(floor(_tick_accumulator))
	if steps > 0:
		_tick_accumulator -= float(steps)
		steps = mini(steps, 10) # Cap per-frame work for smooth WebGL FPS
		for _i: int in range(steps):
			advance_tick(false)
			if is_game_over:
				break
		market_updated.emit()
		_maybe_autosave()


func _maybe_autosave() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_autosave_ms >= 30000:
		_last_autosave_ms = now_ms
		if SaveManager != null:
			SaveManager.save_game()


func set_speed(mult: int) -> void:
	speed_multiplier = clampi(mult, 0, 20)


func skip_to_next_ex_div() -> void:
	if is_game_over:
		return
	var target_tick: int = get_next_ex_div_tick()
	if target_tick <= current_tick:
		return
	# Stop 4 ticks before the ex-dividend market open
	var stop_tick: int = maxi(current_tick + 1, target_tick - 4)
	var max_jump: int = 240
	var steps: int = mini(stop_tick - current_tick, max_jump)
	for _i: int in range(steps):
		advance_tick(false)
		if is_game_over or _margin_call_active:
			break
	market_updated.emit()
	_maybe_autosave()


func get_next_ex_div_tick() -> int:
	var best: int = 999999999
	for sym: String in assets.keys():
		var a: Dictionary = assets[sym]
		if a["asset_class"] == "EQUITY":
			var ex_t: int = int(a["ex_dividend_date"])
			if ex_t > current_tick and ex_t < best:
				best = ex_t
	return best if best < 999999999 else current_tick


func is_equity_market_open(tick: int = -1) -> bool:
	var t: int = current_tick if tick < 0 else tick
	var day: int = t / 24
	var hour: int = t % 24
	var weekday: int = day % 7 # 0=Mon .. 4=Fri, 5=Sat, 6=Sun
	return weekday < 5 and hour >= 9 and hour < 18


func format_tick_time(tick: int = -1) -> String:
	var t: int = current_tick if tick < 0 else tick
	var day: int = (t / 24) + 1
	var hour: int = t % 24
	var weekdays: PackedStringArray = PackedStringArray(["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"])
	var wd: String = weekdays[(t / 24) % 7]
	return "D%d %s %02d:00" % [day, wd, hour]


func advance_tick(emit_ui: bool = true) -> void:
	if is_game_over:
		return
	current_tick += 1
	var eq_open: bool = is_equity_market_open(current_tick)

	for sym: String in assets.keys():
		var a: Dictionary = assets[sym]
		if a["asset_class"] == "EQUITY":
			if eq_open:
				_step_equity_tick(a)
		else:
			_step_crypto_tick(a)

	_process_pending_dividends()
	_process_pending_orders()
	_process_position_costs_and_funding()
	_process_amm_positions()
	_check_margin_and_liquidations()

	tick_advanced.emit(current_tick)
	if emit_ui:
		market_updated.emit()


func _step_equity_tick(a: Dictionary) -> void:
	_update_regime(a, false)
	var prev_price: float = float(a["price"])
	var open_p: float = prev_price
	var ex_div_hit: bool = false

	# Mechanical ex-dividend drop at market open on ex_dividend_date
	if current_tick == int(a["ex_dividend_date"]):
		var div_ps: float = float(a["dividend_per_share"])
		var wht: float = float(a["wht_rate"])
		var net_div: float = div_ps * (1.0 - wht)
		open_p = maxf(0.10, prev_price - net_div)
		ex_div_hit = true
		_handle_equity_ex_dividend(a, div_ps, wht)

	var regime_params: Vector2 = _get_regime_multipliers(String(a["regime"]))
	var mu: float = float(a["mu"]) * regime_params.x
	var sigma: float = float(a["sigma"]) * regime_params.y
	var dt: float = 1.0 / TRADING_HOURS_PER_YEAR

	var lob_imbalance: float = float(a.get("lob_imbalance", 0.0))
	var z: float = rng.randfn(0.0, 1.0)
	var ret: float = (mu - 0.5 * sigma * sigma) * dt + sigma * sqrt(dt) * z + lob_imbalance * 0.0012
	var close_p: float = maxf(0.10, open_p * exp(ret))

	var wick: float = absf(close_p - open_p) + open_p * sigma * sqrt(dt) * rng.randf_range(0.2, 0.85)
	var high_p: float = maxf(open_p, close_p) + wick * rng.randf_range(0.15, 0.8)
	var low_p: float = maxf(0.05, minf(open_p, close_p) - wick * rng.randf_range(0.15, 0.8))
	var vol: float = float(a["lob_depth_usd"]) * rng.randf_range(0.08, 0.35) * (1.0 + absf(ret) * 40.0)

	a["price"] = close_p
	a["lob_imbalance"] = clampf(lob_imbalance * 0.65 + rng.randf_range(-0.35, 0.35), -1.0, 1.0)
	_append_candle(a, open_p, high_p, low_p, close_p, vol, ex_div_hit)


func _step_crypto_tick(a: Dictionary) -> void:
	if bool(a["rugged"]):
		# Rugged tokens stay near zero with tiny dead-cat bounces
		var p: float = float(a["price"])
		var c: float = maxf(0.0001, p * rng.randf_range(0.96, 1.03))
		a["price"] = c
		_append_candle(a, p, maxf(p, c) * 1.02, minf(p, c) * 0.98, c, 2500.0, false)
		return

	_update_regime(a, true)
	var open_p: float = float(a["price"])
	var regime_params: Vector2 = _get_regime_multipliers(String(a["regime"]))
	var mu: float = float(a["mu"]) * regime_params.x
	var sigma: float = float(a["sigma"]) * regime_params.y
	var kurtosis: float = float(a["kurtosis"])
	var dt: float = 1.0 / HOURS_PER_YEAR

	var z: float = rng.randfn(0.0, 1.0)
	# Fat-tail jump shocks & liquidation cascades
	if absf(z) > 2.0:
		z *= clampf(kurtosis * 0.65, 1.15, 3.2)

	var lob_imbalance: float = float(a.get("lob_imbalance", 0.0))
	var ret: float = (mu - 0.5 * sigma * sigma) * dt + sigma * sqrt(dt) * z + lob_imbalance * 0.0025

	# Liquidation cascade amplification on sharp moves
	if absf(ret) > 0.045:
		ret *= 1.38
		a["premium_index"] = clampf(float(a["premium_index"]) + signf(ret) * 0.0018, -0.005, 0.005)
	else:
		a["premium_index"] = lerpf(float(a["premium_index"]), ret * 0.15, 0.25)

	a["funding_rate"] = clampf(float(a["premium_index"]) + 0.0001, -0.003, 0.003)

	var close_p: float = maxf(0.0001, open_p * exp(ret))
	var wick: float = absf(close_p - open_p) + open_p * sigma * sqrt(dt) * rng.randf_range(0.25, 1.1)
	var high_p: float = maxf(open_p, close_p) + wick * rng.randf_range(0.2, 0.9)
	var low_p: float = maxf(0.0001, minf(open_p, close_p) - wick * rng.randf_range(0.2, 0.9))
	var vol: float = float(a["lob_depth_usd"]) * rng.randf_range(0.15, 0.65) * (1.0 + absf(ret) * 60.0)

	a["price"] = close_p
	a["lob_imbalance"] = clampf(lob_imbalance * 0.60 + rng.randf_range(-0.4, 0.4), -1.0, 1.0)
	# Keep AMM constant product x * y = k synced to external price via arbitrageurs
	var k: float = float(a["amm_k"])
	if k > 0.0:
		a["amm_reserve_usd"] = sqrt(k * close_p)
		a["amm_reserve_token"] = sqrt(k / close_p)

	_append_candle(a, open_p, high_p, low_p, close_p, vol, false)


func _update_regime(a: Dictionary, is_crypto: bool) -> void:
	var left: int = int(a["regime_ticks_left"]) - 1
	if left > 0:
		a["regime_ticks_left"] = left
		return
	var roll: float = rng.randf()
	if roll < 0.44:
		a["regime"] = "LOW_VOL_BULL"
		a["regime_ticks_left"] = rng.randi_range(24, 96)
	elif roll < 0.66:
		a["regime"] = "SIDEWAYS_CHOP"
		a["regime_ticks_left"] = rng.randi_range(18, 72)
	elif roll < 0.84:
		a["regime"] = "EARNINGS_DRIFT"
		a["regime_ticks_left"] = rng.randi_range(16, 48)
	else:
		a["regime"] = "HIGH_VOL_CRASH"
		a["regime_ticks_left"] = rng.randi_range(10, 32 if is_crypto else 24)


func _get_regime_multipliers(regime: String) -> Vector2:
	match regime:
		"LOW_VOL_BULL":
			return Vector2(1.25, 0.78)
		"HIGH_VOL_CRASH":
			return Vector2(-2.40, 2.25)
		"EARNINGS_DRIFT":
			return Vector2(1.85, 1.25)
		_:
			return Vector2(0.10, 1.05)


func _append_candle(
	a: Dictionary,
	o: float,
	h: float,
	l: float,
	c: float,
	v: float,
	ex_div: bool
) -> void:
	var candles: Array = a["candles"]
	candles.append({
		"tick": current_tick,
		"open": o,
		"high": h,
		"low": l,
		"close": c,
		"volume": v,
		"ex_div": ex_div,
	})
	if candles.size() > MAX_CANDLES + 20:
		candles = candles.slice(candles.size() - MAX_CANDLES)
		a["candles"] = candles
	var idx_24: int = maxi(0, candles.size() - 24)
	a["open_24h"] = float(candles[idx_24]["close"])


## Lazy order book builder: only computes top-2 depth when queried by the active chart view.
func get_order_book(symbol: String) -> Dictionary:
	if not assets.has(symbol):
		return {"bids": [], "asks": []}
	var a: Dictionary = assets[symbol]
	var mid: float = float(a["price"])
	var spread_half: float = mid * (float(a["spread_bps"]) / 20000.0)
	var base_depth: float = float(a["lob_depth_usd"]) * 0.2
	var imb: float = float(a.get("lob_imbalance", 0.0))
	var bid_mult: float = 1.0 + imb * 0.45
	var ask_mult: float = 1.0 - imb * 0.45
	var bids: Array = []
	var asks: Array = []
	for lvl: int in range(2):
		var step: float = float(lvl + 1) * spread_half * (1.0 + float(lvl) * 0.35)
		bids.append({"price": maxf(0.0001, mid - step), "usd": base_depth * bid_mult * (1.0 + float(lvl) * 0.3)})
		asks.append({"price": mid + step, "usd": base_depth * ask_mult * (1.0 + float(lvl) * 0.3)})
	return {"bids": bids, "asks": asks}


func estimate_slippage_bps(symbol: String, notional_usd: float) -> float:
	if not assets.has(symbol):
		return 0.0
	var a: Dictionary = assets[symbol]
	var depth: float = maxf(10000.0, float(a["lob_depth_usd"]))
	var base_spread: float = float(a["spread_bps"]) * 0.5
	var impact_bps: float = (notional_usd / depth) * 140.0
	return base_spread + impact_bps


func _handle_equity_ex_dividend(a: Dictionary, div_ps: float, wht: float) -> void:
	var sym: String = String(a["symbol"])
	var pay_tick: int = int(a["payment_date"])

	for pos: Dictionary in positions:
		if String(pos["symbol"]) != sym:
			continue
		var qty: float = float(pos["qty"])
		var gross_div: float = qty * div_ps
		if String(pos["side"]) == "LONG":
			var wht_tax: float = gross_div * wht
			var net_div: float = gross_div - wht_tax
			pending_dividends.append({
				"symbol": sym,
				"pay_tick": pay_tick,
				"net_amount": net_div,
				"wht_paid": wht_tax,
			})
			_push_log("DIVIDEND", "%s Ex-Div! Receivable: +$%.2f (WHT $%.2f) on %s" % [
				sym, net_div, wht_tax, format_tick_time(pay_tick)
			])
		else:
			# Short sellers owe manufactured dividend on ex-div date
			cash -= gross_div
			_push_log("SHORT", "Short %s owed $%.2f manufactured dividend on Ex-Div" % [sym, gross_div])

	ex_dividend_triggered.emit(sym, div_ps, wht)


func _process_pending_dividends() -> void:
	var remaining: Array = []
	for item: Dictionary in pending_dividends:
		if current_tick >= int(item["pay_tick"]):
			var net_amt: float = float(item["net_amount"])
			var wht_amt: float = float(item["wht_paid"])
			cash += net_amt
			dividend_paid.emit(String(item["symbol"]), net_amt, wht_amt)
			_push_log("DIVIDEND", "%s dividend paid: +$%.2f" % [String(item["symbol"]), net_amt])
		else:
			remaining.append(item)
	pending_dividends = remaining

	# Roll forward dividend schedules after payment_date
	for sym: String in assets.keys():
		var a: Dictionary = assets[sym]
		if a["asset_class"] == "EQUITY" and current_tick >= int(a["payment_date"]):
			var next_ex: int = AssetGenerator._align_to_market_open(
				int(a["ex_dividend_date"]) + int(a["div_cycle_ticks"])
			)
			a["ex_dividend_date"] = next_ex
			a["declaration_date"] = next_ex - 24
			a["payment_date"] = next_ex + 72
			a["dividend_per_share"] = maxf(0.05, snappedf(float(a["price"]) * float(a["dividend_yield"]), 0.01))


## Places Market, Limit, Stop-Loss, or Short-Sell orders.
## Returns {"ok": bool, "error": String, "order": Dictionary}
func submit_order(
	symbol: String,
	order_type: String,
	side: String,
	margin_usd: float,
	leverage: float,
	trigger_price: float = 0.0
) -> Dictionary:
	if is_game_over:
		return {"ok": false, "error": "Simulation ended."}
	if is_frozen:
		return {"ok": false, "error": "Domestic accounts frozen by Finanzamt!"}
	if not assets.has(symbol):
		return {"ok": false, "error": "Unknown symbol."}
	var a: Dictionary = assets[symbol]
	if a["asset_class"] == "EQUITY" and order_type in ["MARKET", "SHORT_SELL"] and not is_equity_market_open():
		return {"ok": false, "error": "Equity market closed (Mon-Fri 09:00-18:00). Use Limit or wait."}
	if margin_usd < 100.0:
		return {"ok": false, "error": "Minimum order margin is $100."}
	var lev: float = clampf(leverage, 1.0, 10.0)
	var gas: float = float(a["gas_fee"])
	if margin_usd + gas > cash:
		return {"ok": false, "error": "Insufficient cash."}

	var effective_side: String = "SHORT" if order_type == "SHORT_SELL" else side

	if order_type in ["LIMIT", "STOP_LOSS"]:
		if trigger_price <= 0.0:
			return {"ok": false, "error": "Invalid trigger price."}
		var ord: Dictionary = {
			"id": _next_id,
			"symbol": symbol,
			"order_type": order_type,
			"side": effective_side,
			"margin_usd": margin_usd,
			"leverage": lev,
			"trigger_price": trigger_price,
			"created_tick": current_tick,
		}
		_next_id += 1
		pending_orders.append(ord)
		_push_log("ORDER", "Queued %s %s %s @ $%.2f ($%.0f x%.0f)" % [
			order_type, effective_side, symbol, trigger_price, margin_usd, lev
		])
		market_updated.emit()
		return {"ok": true, "error": "", "order": ord}

	return _execute_immediate_order(symbol, effective_side, margin_usd, lev)


func _execute_immediate_order(
	symbol: String,
	side: String,
	margin_usd: float,
	leverage: float
) -> Dictionary:
	var a: Dictionary = assets[symbol]
	var notional: float = margin_usd * leverage
	var gas: float = float(a["gas_fee"])
	var slip_bps: float = estimate_slippage_bps(symbol, notional)
	var mid: float = float(a["price"])
	var fill_price: float = mid * (1.0 + slip_bps / 10000.0) if side == "LONG" else mid * maxf(0.5, 1.0 - slip_bps / 10000.0)

	# Short locate fee for equities / crypto shorts
	var locate_fee: float = notional * 0.0008 if side == "SHORT" else 0.0
	var total_debit: float = margin_usd + gas + locate_fee
	if total_debit > cash:
		return {"ok": false, "error": "Insufficient cash for margin + fees."}

	cash -= total_debit
	var qty: float = notional / maxf(0.0001, fill_price)

	var pos: Dictionary = {
		"id": _next_id,
		"symbol": symbol,
		"asset_class": String(a["asset_class"]),
		"side": side,
		"qty": qty,
		"entry_price": fill_price,
		"margin_usd": margin_usd,
		"leverage": leverage,
		"opened_tick": current_tick,
		"accrued_fees": locate_fee + gas,
	}
	_next_id += 1
	positions.append(pos)

	# Price impact from large market order eating the LOB
	var impact_dir: float = 1.0 if side == "LONG" else -1.0
	var price_shift: float = clampf((notional / maxf(50000.0, float(a["lob_depth_usd"]))) * 0.015, 0.0, 0.06)
	a["price"] = maxf(0.0001, mid * (1.0 + impact_dir * price_shift))

	_push_log("TRADE", "%s %s %.4f @ $%.2f (%.0fx, slip %.1fbps)" % [
		side, symbol, qty, fill_price, leverage, slip_bps
	])
	order_executed.emit(pos)
	market_updated.emit()
	return {"ok": true, "error": "", "order": pos}


func cancel_pending_order(order_id: int) -> void:
	for i: int in range(pending_orders.size()):
		if int(pending_orders[i]["id"]) == order_id:
			var ord: Dictionary = pending_orders[i]
			pending_orders.remove_at(i)
			_push_log("ORDER", "Cancelled %s %s" % [String(ord["order_type"]), String(ord["symbol"])])
			market_updated.emit()
			return


func close_position(position_id: int) -> Dictionary:
	if is_frozen:
		return {"ok": false, "error": "Domestic accounts frozen!"}
	for i: int in range(positions.size()):
		if int(positions[i]["id"]) == position_id:
			var pos: Dictionary = positions[i]
			var sym: String = String(pos["symbol"])
			var a: Dictionary = assets[sym]
			if a["asset_class"] == "EQUITY" and not is_equity_market_open():
				return {"ok": false, "error": "Equity market closed."}
			var pnl: float = get_position_pnl(pos)
			var gas: float = float(a["gas_fee"])
			var returned_cash: float = maxf(0.0, float(pos["margin_usd"]) + pnl - gas)
			cash += returned_cash
			positions.remove_at(i)
			_push_log("CLOSE", "Closed %s %s | PnL: %s$%.2f" % [
				String(pos["side"]), sym, "+" if pnl >= 0.0 else "", pnl
			])
			market_updated.emit()
			return {"ok": true, "pnl": pnl}
	return {"ok": false, "error": "Position not found."}


func _process_pending_orders() -> void:
	var remaining: Array = []
	for ord: Dictionary in pending_orders:
		var sym: String = String(ord["symbol"])
		var a: Dictionary = assets[sym]
		if a["asset_class"] == "EQUITY" and not is_equity_market_open():
			remaining.append(ord)
			continue
		var price: float = float(a["price"])
		var trig: float = float(ord["trigger_price"])
		var otype: String = String(ord["order_type"])
		var side: String = String(ord["side"])
		var should_fill: bool = false
		if otype == "LIMIT":
			should_fill = (side == "LONG" and price <= trig) or (side == "SHORT" and price >= trig)
		elif otype == "STOP_LOSS":
			should_fill = (side == "LONG" and price >= trig) or (side == "SHORT" and price <= trig)

		if should_fill:
			var res: Dictionary = _execute_immediate_order(
				sym, side, float(ord["margin_usd"]), float(ord["leverage"])
			)
			if not bool(res["ok"]):
				_push_log("ORDER", "Pending %s %s failed: %s" % [otype, sym, String(res["error"])])
		else:
			remaining.append(ord)
	pending_orders = remaining


func _process_position_costs_and_funding() -> void:
	var is_funding_tick: bool = (current_tick % 8) == 0
	for pos: Dictionary in positions:
		var sym: String = String(pos["symbol"])
		var a: Dictionary = assets[sym]
		var notional: float = float(pos["qty"]) * float(a["price"])

		# Short borrow fee (Cost-to-Borrow APR)
		if String(pos["side"]) == "SHORT":
			var borrow_tick_fee: float = notional * (float(a["borrow_apr"]) / HOURS_PER_YEAR)
			pos["accrued_fees"] = float(pos["accrued_fees"]) + borrow_tick_fee
			cash -= borrow_tick_fee

		# Margin interest on leveraged portion
		var lev: float = float(pos["leverage"])
		if lev > 1.0:
			var borrowed: float = float(pos["margin_usd"]) * (lev - 1.0)
			var margin_int: float = borrowed * (0.075 / HOURS_PER_YEAR)
			pos["accrued_fees"] = float(pos["accrued_fees"]) + margin_int
			cash -= margin_int

		# Crypto perpetual futures funding every 8 ticks
		if is_funding_tick and String(a["asset_class"]) == "CRYPTO":
			var fr: float = float(a["funding_rate"])
			# Positive funding: longs pay shorts; negative: shorts pay longs
			var payment: float = notional * fr
			if String(pos["side"]) == "LONG":
				cash -= payment
				pos["accrued_fees"] = float(pos["accrued_fees"]) + payment
			else:
				cash += payment
				pos["accrued_fees"] = float(pos["accrued_fees"]) - payment


## AMM Liquidity Pool (x * y = k)
func add_amm_liquidity(symbol: String, usd_amount: float) -> Dictionary:
	if is_game_over or is_frozen:
		return {"ok": false, "error": "Account unavailable."}
	if not assets.has(symbol):
		return {"ok": false, "error": "Unknown asset."}
	var a: Dictionary = assets[symbol]
	if String(a["asset_class"]) != "CRYPTO":
		return {"ok": false, "error": "AMM pools are for Crypto assets only."}
	if bool(a["rugged"]):
		return {"ok": false, "error": "Pool exploited / rugged!"}
	var gas: float = float(a["gas_fee"]) * 2.0
	if usd_amount < 250.0 or usd_amount + gas > cash:
		return {"ok": false, "error": "Insufficient cash (min $250 + gas)."}

	cash -= (usd_amount + gas)
	var lp: Dictionary = {
		"id": _next_id,
		"symbol": symbol,
		"initial_usd": usd_amount,
		"entry_price": float(a["price"]),
		"accrued_fees": 0.0,
		"opened_tick": current_tick,
	}
	_next_id += 1
	amm_positions.append(lp)
	_push_log("DEFI", "Added $%.0f LP to %s/USD pool (%.0f%% APY)" % [
		usd_amount, symbol, float(a["amm_apy"]) * 100.0
	])
	market_updated.emit()
	return {"ok": true, "error": "", "lp": lp}


func get_amm_position_stats(lp: Dictionary) -> Dictionary:
	var sym: String = String(lp["symbol"])
	var a: Dictionary = assets[sym]
	var init_usd: float = float(lp["initial_usd"])
	var entry_p: float = maxf(0.0001, float(lp["entry_price"]))
	var cur_p: float = maxf(0.0001, float(a["price"]))
	var ratio: float = cur_p / entry_p
	var hodl_val: float = init_usd * 0.5 * (1.0 + ratio)
	var lp_val: float = init_usd * sqrt(ratio)
	if bool(a["rugged"]):
		lp_val *= 0.08
	var il_usd: float = lp_val - hodl_val
	var fees: float = float(lp["accrued_fees"])
	return {
		"lp_value": lp_val,
		"hodl_value": hodl_val,
		"il_usd": il_usd,
		"accrued_fees": fees,
		"total_value": lp_val + fees,
		"net_pnl": (lp_val + fees) - init_usd,
	}


func withdraw_amm_liquidity(lp_id: int) -> Dictionary:
	if is_frozen:
		return {"ok": false, "error": "Accounts frozen."}
	for i: int in range(amm_positions.size()):
		if int(amm_positions[i]["id"]) == lp_id:
			var lp: Dictionary = amm_positions[i]
			var stats: Dictionary = get_amm_position_stats(lp)
			var sym: String = String(lp["symbol"])
			var gas: float = float(assets[sym]["gas_fee"]) * 2.0
			var payout: float = maxf(0.0, float(stats["total_value"]) - gas)
			cash += payout
			amm_positions.remove_at(i)
			_push_log("DEFI", "Withdrew %s LP: $%.2f (IL: $%.2f, Fees: +$%.2f)" % [
				sym, payout, float(stats["il_usd"]), float(stats["accrued_fees"])
			])
			market_updated.emit()
			return {"ok": true, "payout": payout}
	return {"ok": false, "error": "LP not found."}


func _process_amm_positions() -> void:
	# Check probabilistic rug pulls on low-audit crypto pools
	for sym: String in assets.keys():
		var a: Dictionary = assets[sym]
		if String(a["asset_class"]) == "CRYPTO" and not bool(a["rugged"]):
			var audit: float = float(a["audit_score"])
			if audit < 0.80:
				# Higher rug probability for lower audit score
				var rug_prob: float = pow(1.0 - audit, 3.0) * 0.0045
				if rng.randf() < rug_prob:
					a["rugged"] = true
					a["price"] = maxf(0.0001, float(a["price"]) * 0.12)
					a["amm_apy"] = 0.0
					var total_loss: float = 0.0
					for lp: Dictionary in amm_positions:
						if String(lp["symbol"]) == sym:
							total_loss += float(lp["initial_usd"]) * 0.90
					_push_log("RUGPULL", "EXPLOIT! %s smart contract drained (-88%%)!" % sym)
					rug_pull_occurred.emit(sym, total_loss)

	for lp: Dictionary in amm_positions:
		var sym: String = String(lp["symbol"])
		var a: Dictionary = assets[sym]
		if bool(a["rugged"]):
			continue
		var stats: Dictionary = get_amm_position_stats(lp)
		var fee_tick: float = float(stats["lp_value"]) * (float(a["amm_apy"]) / HOURS_PER_YEAR)
		lp["accrued_fees"] = float(lp["accrued_fees"]) + fee_tick


func get_position_pnl(pos: Dictionary) -> float:
	var sym: String = String(pos["symbol"])
	if not assets.has(sym):
		return 0.0
	var cur_p: float = float(assets[sym]["price"])
	var entry_p: float = float(pos["entry_price"])
	var qty: float = float(pos["qty"])
	if String(pos["side"]) == "LONG":
		return (cur_p - entry_p) * qty
	return (entry_p - cur_p) * qty


func get_total_position_equity() -> float:
	var total: float = 0.0
	for pos: Dictionary in positions:
		total += float(pos["margin_usd"]) + get_position_pnl(pos)
	return total


func get_total_amm_value() -> float:
	var total: float = 0.0
	for lp: Dictionary in amm_positions:
		total += float(get_amm_position_stats(lp)["total_value"])
	return total


func get_total_notional_exposure() -> float:
	var total: float = 0.0
	for pos: Dictionary in positions:
		var sym: String = String(pos["symbol"])
		total += float(pos["qty"]) * float(assets[sym]["price"])
	return total


func get_maintenance_margin_required() -> float:
	return get_total_notional_exposure() * MAINTENANCE_MARGIN_RATE


func get_margin_health_ratio() -> float:
	var req: float = get_maintenance_margin_required()
	if req <= 1.0:
		return 10.0
	var equity: float = maxf(0.0, cash + get_total_position_equity())
	return equity / req


func get_net_worth() -> float:
	var offshore: float = 0.0
	if SettlementEngine != null:
		offshore = SettlementEngine.offshore_stash
	return cash + get_total_position_equity() + get_total_amm_value() + offshore


func _check_margin_and_liquidations() -> void:
	if positions.is_empty():
		_margin_call_active = false
		return

	# Check per-position wipeout first (isolated-style protection + cross margin)
	var survived: Array = []
	for pos: Dictionary in positions:
		var pos_eq: float = float(pos["margin_usd"]) + get_position_pnl(pos)
		var notional: float = float(pos["qty"]) * float(assets[String(pos["symbol"])]["price"])
		if pos_eq <= notional * MAINTENANCE_MARGIN_RATE * 0.65:
			var loss: float = float(pos["margin_usd"])
			_push_log("LIQUIDATION", "FORCED LIQUIDATION: %s %s wiped ($%.0f lost)" % [
				String(pos["side"]), String(pos["symbol"]), loss
			])
			position_liquidated.emit(pos, loss)
		else:
			survived.append(pos)
	positions = survived

	var health: float = get_margin_health_ratio()
	if health < 1.25 and not positions.is_empty():
		if not _margin_call_active:
			_margin_call_active = true
			_push_log("MARGIN", "MARGIN CALL! Health ratio %.2fx — add funds or close risk!" % health)
			margin_call_triggered.emit(health)
	else:
		_margin_call_active = false

	# Cross-margin forced liquidation if total account equity < maintenance margin
	if health < 1.0 and not positions.is_empty():
		var worst_idx: int = 0
		var worst_pnl: float = 1e18
		for i: int in range(positions.size()):
			var p_val: float = get_position_pnl(positions[i])
			if p_val < worst_pnl:
				worst_pnl = p_val
				worst_idx = i
		var liq_pos: Dictionary = positions[worst_idx]
		positions.remove_at(worst_idx)
		var leftover: float = maxf(0.0, float(liq_pos["margin_usd"]) + worst_pnl)
		cash += leftover
		_push_log("LIQUIDATION", "MARGIN LIQUIDATION: %s %s closed automatically" % [
			String(liq_pos["side"]), String(liq_pos["symbol"])
		])
		position_liquidated.emit(liq_pos, maxf(0.0, float(liq_pos["margin_usd"]) - leftover))


func _push_log(category: String, message: String) -> void:
	event_log.push_front({
		"tick": current_tick,
		"time": format_tick_time(current_tick),
		"category": category,
		"message": message,
	})
	if event_log.size() > 80:
		event_log.pop_back()
	log_event.emit(category, message)


func get_sorted_symbols(asset_class: String) -> Array[String]:
	var out: Array[String] = []
	for sym: String in assets.keys():
		if String(assets[sym]["asset_class"]) == asset_class:
			out.append(sym)
	out.sort()
	return out


func serialize_state() -> Dictionary:
	var compact_assets: Dictionary = {}
	for sym: String in assets.keys():
		var a: Dictionary = assets[sym].duplicate(false)
		var candles: Array = a.get("candles", [])
		if candles.size() > 60:
			a["candles"] = candles.slice(candles.size() - 60)
		a.erase("order_book")
		compact_assets[sym] = a
	return {
		"sim_seed": sim_seed,
		"current_tick": current_tick,
		"cash": cash,
		"is_frozen": is_frozen,
		"is_game_over": is_game_over,
		"assets": compact_assets,
		"positions": positions,
		"pending_orders": pending_orders,
		"pending_dividends": pending_dividends,
		"amm_positions": amm_positions,
		"event_log": event_log.slice(0, mini(30, event_log.size())),
		"_next_id": _next_id,
	}


func deserialize_state(data: Dictionary) -> void:
	sim_seed = int(data.get("sim_seed", 20250401))
	current_tick = int(data.get("current_tick", 9))
	cash = float(data.get("cash", STARTING_CASH))
	is_frozen = bool(data.get("is_frozen", false))
	is_game_over = bool(data.get("is_game_over", false))
	assets = data.get("assets", {})
	positions = data.get("positions", [])
	pending_orders = data.get("pending_orders", [])
	pending_dividends = data.get("pending_dividends", [])
	amm_positions = data.get("amm_positions", [])
	event_log = data.get("event_log", [])
	_next_id = int(data.get("_next_id", 1))
	market_updated.emit()
