extends Node

## Multi-party clearinghouse simulator modeling T+2 settlement lag,
## Withholding Tax (WHT) certificates, Cum-Cum / Cum-Ex arbitrage carousels,
## defense retainers, offshore structuring, Audit Heat, and Dawn Raid events.

signal settlement_updated()
signal deal_status_changed(deal: Dictionary)
signal audit_heat_changed(heat: float)
signal dawn_raid_triggered(raid_info: Dictionary)

const T2_SETTLEMENT_TICKS: int = 48 # 2 full days (T+2 clearing lag)
const MAX_RETAINER_LEVEL: int = 5

var audit_heat: float = 0.0 # 0.0 to 100.0
var regulatory_scrutiny: float = 1.0 # Multiplier on heat generation
var offshore_stash: float = 0.0
var total_tax_reclaimed: float = 0.0
var deals_completed: int = 0
var dawn_raid_active: bool = false

var lawyer_level: int = 0
var custodian_level: int = 0
var lobbyist_level: int = 0

var active_deals: Array = [] # Array of deal Dictionaries
var _next_deal_id: int = 1


func _ready() -> void:
	if MarketEngine != null:
		MarketEngine.tick_advanced.connect(_on_tick_advanced)
		MarketEngine.ex_dividend_triggered.connect(_on_ex_dividend_triggered)


func reset_state() -> void:
	audit_heat = 0.0
	regulatory_scrutiny = 1.0
	offshore_stash = 0.0
	total_tax_reclaimed = 0.0
	deals_completed = 0
	dawn_raid_active = false
	lawyer_level = 0
	custodian_level = 0
	lobbyist_level = 0
	active_deals.clear()
	_next_deal_id = 1
	audit_heat_changed.emit(audit_heat)
	settlement_updated.emit()


func _on_tick_advanced(tick: int) -> void:
	if MarketEngine.is_game_over or dawn_raid_active:
		return

	# Lobbyist passive heat decay + retainer upkeep
	if lobbyist_level > 0 and audit_heat > 0.0:
		var decay: float = 0.045 * float(lobbyist_level)
		audit_heat = maxf(0.0, audit_heat - decay)
		regulatory_scrutiny = maxf(1.0, regulatory_scrutiny - 0.0015 * float(lobbyist_level))

	# Weekly retainer upkeep every 168 ticks (7 days)
	if tick > 24 and (tick % 168) == 0:
		var weekly_fee: float = get_weekly_retainer_cost()
		if weekly_fee > 0.0:
			if MarketEngine.cash >= weekly_fee:
				MarketEngine.cash -= weekly_fee
				MarketEngine._push_log("OPS", "Paid weekly advisory & custody retainers: $%.0f" % weekly_fee)
			elif offshore_stash >= weekly_fee:
				offshore_stash -= weekly_fee
				MarketEngine._push_log("OPS", "Paid retainers from Zurich custody reserve: $%.0f" % weekly_fee)
			else:
				_add_audit_heat(4.0)
				MarketEngine._push_log("COMPLIANCE", "Unpaid external counsel invoice. Review index +4.0%")

	# Advance T+2 clearing settlement for deals that crossed Ex-Div
	var changed: bool = false
	for deal: Dictionary in active_deals:
		if String(deal["status"]) == "EX_DIV_CROSSED" and tick >= int(deal["settle_tick"]):
			deal["status"] = "CERTS_ISSUED"
			# Return hedged principal collateral on T+2 settlement
			MarketEngine.cash += float(deal["collateral_usd"])
			deal["collateral_returned"] = true
			changed = true
			var cert_desc: String = "§45a WHT Vouchers (Omnibus)" if String(deal["deal_type"]) == "CUM_EX" else "Treaty WHT Credit"
			MarketEngine._push_log("CLEARING", "T+2 Settled [%s]: Collateral released & %s ready to file." % [
				String(deal["symbol"]), cert_desc
			])
			deal_status_changed.emit(deal)

	if changed:
		settlement_updated.emit()


func _on_ex_dividend_triggered(symbol: String, _div_per_share: float, _wht_rate: float) -> void:
	var changed: bool = false
	for deal: Dictionary in active_deals:
		if String(deal["symbol"]) == symbol and String(deal["status"]) == "STRUCTURED":
			deal["status"] = "EX_DIV_CROSSED"
			deal["ex_div_tick"] = MarketEngine.current_tick
			deal["settle_tick"] = MarketEngine.current_tick + T2_SETTLEMENT_TICKS
			changed = true
			MarketEngine._push_log("CLEARING", "%s ex-date passed. Clearstream T+2 dividend compensation pending." % symbol)
			deal_status_changed.emit(deal)
	if changed:
		settlement_updated.emit()


func preview_deal(symbol: String, deal_type: String, collateral_usd: float) -> Dictionary:
	if not MarketEngine.assets.has(symbol):
		return {}
	var a: Dictionary = MarketEngine.assets[symbol]
	var wht: float = float(a["wht_rate"])
	var div_yield: float = float(a["dividend_yield"])
	var leverage_mult: float = 5.0 + float(custodian_level) * 1.0 if deal_type == "CUM_EX" else 4.0
	var notional: float = collateral_usd * leverage_mult
	var struct_fee: float = collateral_usd * (0.015 if deal_type == "CUM_EX" else 0.008)

	var gross_tax_pool: float = notional * div_yield * wht
	var cert_mult: float = (1.85 + float(custodian_level) * 0.25) if deal_type == "CUM_EX" else 0.72
	var expected_reclaim: float = gross_tax_pool * cert_mult

	var base_heat: float = (13.5 + (notional / 300000.0) * 6.5) if deal_type == "CUM_EX" else (2.5 + (notional / 500000.0) * 2.5)
	var defense_mitigation: float = maxf(0.35, 1.0 - float(lawyer_level) * 0.11 - float(custodian_level) * 0.05)
	var est_heat: float = base_heat * defense_mitigation * regulatory_scrutiny

	return {
		"symbol": symbol,
		"deal_type": deal_type,
		"collateral_usd": collateral_usd,
		"notional_usd": notional,
		"leverage_mult": leverage_mult,
		"structuring_fee": struct_fee,
		"expected_reclaim": expected_reclaim,
		"est_heat": est_heat,
		"wht_rate": wht,
		"div_yield": div_yield,
		"ex_dividend_date": int(a["ex_dividend_date"]),
	}


func structure_deal(symbol: String, deal_type: String, collateral_usd: float) -> Dictionary:
	if MarketEngine.is_game_over or MarketEngine.is_frozen:
		return {"ok": false, "error": "Domestic clearing accounts restricted."}
	if not MarketEngine.assets.has(symbol):
		return {"ok": false, "error": "Invalid equity symbol."}
	var a: Dictionary = MarketEngine.assets[symbol]
	if String(a["asset_class"]) != "EQUITY":
		return {"ok": false, "error": "Corporate action structuring applies to Equities only."}
	if float(a["wht_rate"]) <= 0.001:
		return {"ok": false, "error": "%s has 0%% WHT — no reclaim voucher applicable." % symbol}
	if int(a["ex_dividend_date"]) <= MarketEngine.current_tick:
		return {"ok": false, "error": "Ex-dividend date already passed."}
	if collateral_usd < 5000.0:
		return {"ok": false, "error": "Minimum margin collateral is $5,000."}

	var prev: Dictionary = preview_deal(symbol, deal_type, collateral_usd)
	var total_cost: float = collateral_usd + float(prev["structuring_fee"])
	if total_cost > MarketEngine.cash:
		return {"ok": false, "error": "Insufficient cash for collateral + clearing fee."}

	MarketEngine.cash -= total_cost
	var deal: Dictionary = {
		"id": _next_deal_id,
		"symbol": symbol,
		"jurisdiction": String(a["jurisdiction"]),
		"deal_type": deal_type,
		"status": "STRUCTURED",
		"collateral_usd": collateral_usd,
		"collateral_returned": false,
		"notional_usd": float(prev["notional_usd"]),
		"expected_reclaim": float(prev["expected_reclaim"]),
		"est_heat": float(prev["est_heat"]),
		"created_tick": MarketEngine.current_tick,
		"ex_div_tick": int(a["ex_dividend_date"]),
		"settle_tick": int(a["ex_dividend_date"]) + T2_SETTLEMENT_TICKS,
	}
	_next_deal_id += 1
	active_deals.append(deal)

	var label: String = "Short-Delivery T+2 Cycle" if deal_type == "CUM_EX" else "GMSLA Share Loan"
	MarketEngine._push_log("DESK", "Booked %s on %s ($%.0f notional, Est. WHT Credit $%.0f)" % [
		label, symbol, float(deal["notional_usd"]), float(deal["expected_reclaim"])
	])
	settlement_updated.emit()
	return {"ok": true, "error": "", "deal": deal}


func submit_tax_reclaim(deal_id: int) -> Dictionary:
	if MarketEngine.is_frozen or dawn_raid_active:
		return {"ok": false, "error": "Clearing accounts restricted pending audit."}
	for i: int in range(active_deals.size()):
		var deal: Dictionary = active_deals[i]
		if int(deal["id"]) == deal_id:
			if String(deal["status"]) != "CERTS_ISSUED":
				return {"ok": false, "error": "T+2 settlement not complete yet."}

			var payout: float = float(deal["expected_reclaim"])
			var heat_add: float = float(deal["est_heat"])
			MarketEngine.cash += payout
			total_tax_reclaimed += payout
			deals_completed += 1
			active_deals.remove_at(i)

			if String(deal["deal_type"]) == "CUM_EX":
				regulatory_scrutiny = minf(2.5, regulatory_scrutiny + 0.08)

			MarketEngine._push_log("TAX", "§45a WHT Reclaim Credited [%s]: +$%.0f" % [
				String(deal["symbol"]), payout
			])
			_add_audit_heat(heat_add)
			settlement_updated.emit()
			return {"ok": true, "payout": payout, "heat_added": heat_add}
	return {"ok": false, "error": "Deal not found."}


func _add_audit_heat(amount: float) -> void:
	audit_heat = clampf(audit_heat + amount, 0.0, 100.0)
	audit_heat_changed.emit(audit_heat)
	if audit_heat >= 100.0 and not dawn_raid_active:
		_trigger_dawn_raid()


func _trigger_dawn_raid() -> void:
	dawn_raid_active = true
	MarketEngine.is_frozen = true
	MarketEngine.set_speed(0)

	var legal_discount: float = maxf(0.45, 1.0 - float(lawyer_level) * 0.11)
	var clawback_fine: float = maxf(120000.0, total_tax_reclaimed * 0.65 * legal_discount)
	var can_settle: bool = (MarketEngine.cash + offshore_stash) >= clawback_fine
	var can_flee: bool = offshore_stash >= 125000.0 and custodian_level >= 1

	var raid_info: Dictionary = {
		"clawback_fine": clawback_fine,
		"can_settle": can_settle,
		"can_flee": can_flee,
		"offshore_stash": offshore_stash,
		"lawyer_level": lawyer_level,
		"custodian_level": custodian_level,
	}
	MarketEngine._push_log("AUDIT", "BZSt & Staatsanwaltschaft special audit initiated. Assessment: $%.0f" % clawback_fine)
	dawn_raid_triggered.emit(raid_info)
	settlement_updated.emit()


func resolve_dawn_raid(choice: String) -> Dictionary:
	if not dawn_raid_active:
		return {"ok": false, "error": "No active audit notice."}
	var legal_discount: float = maxf(0.45, 1.0 - float(lawyer_level) * 0.11)
	var clawback_fine: float = maxf(120000.0, total_tax_reclaimed * 0.65 * legal_discount)

	match choice:
		"SETTLE":
			if MarketEngine.cash + offshore_stash < clawback_fine:
				return {"ok": false, "error": "Insufficient funds to settle assessment."}
			if MarketEngine.cash >= clawback_fine:
				MarketEngine.cash -= clawback_fine
			else:
				var rem: float = clawback_fine - MarketEngine.cash
				MarketEngine.cash = 0.0
				offshore_stash = maxf(0.0, offshore_stash - rem)
			dawn_raid_active = false
			MarketEngine.is_frozen = false
			audit_heat = 35.0
			regulatory_scrutiny = maxf(1.0, regulatory_scrutiny * 0.8)
			MarketEngine._push_log("AUDIT", "Tax assessment settled ($%.0f). Clearing accounts restored." % clawback_fine)
			audit_heat_changed.emit(audit_heat)
			settlement_updated.emit()
			return {"ok": true, "outcome": "SETTLED"}

		"FLEE":
			if offshore_stash < 125000.0 or custodian_level < 1:
				return {"ok": false, "error": "Need >= $125k Zurich reserve & Sub-Custodian Lv1+."}
			# Wind down Frankfurt entity, resume under Zurich subsidiary
			MarketEngine.cash = offshore_stash * 0.85
			offshore_stash = 0.0
			MarketEngine.positions.clear()
			MarketEngine.pending_orders.clear()
			active_deals.clear()
			dawn_raid_active = false
			MarketEngine.is_frozen = false
			audit_heat = 18.0
			regulatory_scrutiny = 1.0
			MarketEngine._push_log("AUDIT", "Desk wound down. Operations transferred to Zurich entity ($%.0f)." % MarketEngine.cash)
			audit_heat_changed.emit(audit_heat)
			settlement_updated.emit()
			return {"ok": true, "outcome": "FLED"}

		_:
			dawn_raid_active = false
			MarketEngine.is_game_over = true
			MarketEngine._push_log("AUDIT", "Indictment upheld by Landgericht Bonn. Trading license revoked.")
			settlement_updated.emit()
			return {"ok": true, "outcome": "PRISON"}


## Defense Retainers
func get_retainer_upgrade_cost(role: String) -> float:
	var lvl: int = 0
	match role:
		"LAWYER":
			lvl = lawyer_level
		"CUSTODIAN":
			lvl = custodian_level
		"LOBBYIST":
			lvl = lobbyist_level
	if lvl >= MAX_RETAINER_LEVEL:
		return -1.0
	return 35000.0 * pow(2.1, float(lvl))


func get_weekly_retainer_cost() -> float:
	return float(lawyer_level + custodian_level + lobbyist_level) * 4500.0


func upgrade_retainer(role: String) -> Dictionary:
	if MarketEngine.is_frozen or MarketEngine.is_game_over:
		return {"ok": false, "error": "Accounts frozen."}
	var cost: float = get_retainer_upgrade_cost(role)
	if cost < 0.0:
		return {"ok": false, "error": "Already at max level."}
	if MarketEngine.cash < cost:
		return {"ok": false, "error": "Need $%.0f cash." % cost}
	MarketEngine.cash -= cost
	match role:
		"LAWYER":
			lawyer_level += 1
			MarketEngine._push_log("OPS", "Engaged External Tax Counsel Lv%d (§45a comfort opinions)" % lawyer_level)
		"CUSTODIAN":
			custodian_level += 1
			MarketEngine._push_log("OPS", "Expanded Sub-Custodian Network Lv%d (LU/CH omnibus lines)" % custodian_level)
		"LOBBYIST":
			lobbyist_level += 1
			MarketEngine._push_log("OPS", "Retained Brussels Regulatory Affairs Lv%d (BaFin liaison)" % lobbyist_level)
	settlement_updated.emit()
	return {"ok": true, "error": ""}


## Custody Reserve Transfers (Zurich / Luxembourg)
func transfer_to_offshore(amount: float) -> Dictionary:
	if MarketEngine.is_frozen or MarketEngine.is_game_over:
		return {"ok": false, "error": "Domestic clearing accounts restricted."}
	if amount < 5000.0 or amount > MarketEngine.cash:
		return {"ok": false, "error": "Invalid amount (min $5,000)."}
	var fee_rate: float = maxf(0.01, 0.045 - float(custodian_level) * 0.007)
	var net_deposit: float = amount * (1.0 - fee_rate)
	MarketEngine.cash -= amount
	offshore_stash += net_deposit
	MarketEngine._push_log("CUSTODY", "Allocated $%.0f to Zurich reserve (%.1f%% wire fee -> +$%.0f)" % [
		amount, fee_rate * 100.0, net_deposit
	])
	settlement_updated.emit()
	MarketEngine.market_updated.emit()
	return {"ok": true, "error": ""}


func repatriate_from_offshore(amount: float) -> Dictionary:
	if MarketEngine.is_frozen or MarketEngine.is_game_over:
		return {"ok": false, "error": "Domestic clearing accounts restricted."}
	if amount < 5000.0 or amount > offshore_stash:
		return {"ok": false, "error": "Invalid amount."}
	offshore_stash -= amount
	MarketEngine.cash += amount * 0.985
	MarketEngine._push_log("CUSTODY", "Recalled $%.0f from Zurich custody reserve." % amount)
	settlement_updated.emit()
	MarketEngine.market_updated.emit()
	return {"ok": true, "error": ""}


func get_upcoming_ex_div_equities() -> Array:
	var list: Array = []
	for sym: String in MarketEngine.assets.keys():
		var a: Dictionary = MarketEngine.assets[sym]
		if String(a["asset_class"]) == "EQUITY" and float(a["wht_rate"]) > 0.0:
			var ticks_until: int = int(a["ex_dividend_date"]) - MarketEngine.current_tick
			if ticks_until > 0:
				list.append({
					"symbol": sym,
					"name": String(a["name"]),
					"jurisdiction": String(a["jurisdiction"]),
					"wht_rate": float(a["wht_rate"]),
					"div_yield": float(a["dividend_yield"]),
					"ex_dividend_date": int(a["ex_dividend_date"]),
					"ticks_until": ticks_until,
				})
	list.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		return int(x["ticks_until"]) < int(y["ticks_until"])
	)
	return list


func serialize_state() -> Dictionary:
	return {
		"audit_heat": audit_heat,
		"regulatory_scrutiny": regulatory_scrutiny,
		"offshore_stash": offshore_stash,
		"total_tax_reclaimed": total_tax_reclaimed,
		"deals_completed": deals_completed,
		"dawn_raid_active": dawn_raid_active,
		"lawyer_level": lawyer_level,
		"custodian_level": custodian_level,
		"lobbyist_level": lobbyist_level,
		"active_deals": active_deals,
		"_next_deal_id": _next_deal_id,
	}


func deserialize_state(data: Dictionary) -> void:
	audit_heat = float(data.get("audit_heat", 0.0))
	regulatory_scrutiny = float(data.get("regulatory_scrutiny", 1.0))
	offshore_stash = float(data.get("offshore_stash", 0.0))
	total_tax_reclaimed = float(data.get("total_tax_reclaimed", 0.0))
	deals_completed = int(data.get("deals_completed", 0))
	dawn_raid_active = bool(data.get("dawn_raid_active", false))
	lawyer_level = int(data.get("lawyer_level", 0))
	custodian_level = int(data.get("custodian_level", 0))
	lobbyist_level = int(data.get("lobbyist_level", 0))
	active_deals = data.get("active_deals", [])
	_next_deal_id = int(data.get("_next_deal_id", 1))
	audit_heat_changed.emit(audit_heat)
	settlement_updated.emit()
