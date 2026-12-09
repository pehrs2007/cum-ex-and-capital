class_name AssetGenerator
extends RefCounted

## Deterministic procedural generator for 20 realistic equities (with WHT jurisdictions)
## and 8 cryptocurrency / DeFi assets with AMM pool parameters and initial OHLCV history.

const INITIAL_HISTORY_BARS: int = 96


static func generate_all_assets(seed_value: int = 20250401) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	var assets: Dictionary = {}
	var equity_specs: Array[Dictionary] = _get_equity_specs()
	var crypto_specs: Array[Dictionary] = _get_crypto_specs()

	for spec: Dictionary in equity_specs:
		var asset: Dictionary = _build_equity_asset(spec, rng)
		assets[asset["symbol"]] = asset

	for spec: Dictionary in crypto_specs:
		var asset: Dictionary = _build_crypto_asset(spec, rng)
		assets[asset["symbol"]] = asset

	return assets


static func _get_equity_specs() -> Array[Dictionary]:
	return [
		{
			"symbol": "DBK", "name": "Deutsche Bank AG", "sector": "Banking",
			"jurisdiction": "DE", "wht_rate": 0.26375, "price": 16.40,
			"mu": 0.08, "sigma": 0.34, "div_yield": 0.048, "ex_div_offset": 36,
			"borrow_apr": 0.032, "depth": 850000.0
		},
		{
			"symbol": "ALV", "name": "Allianz SE", "sector": "Banking",
			"jurisdiction": "DE", "wht_rate": 0.26375, "price": 284.50,
			"mu": 0.09, "sigma": 0.21, "div_yield": 0.052, "ex_div_offset": 60,
			"borrow_apr": 0.018, "depth": 1400000.0
		},
		{
			"symbol": "SIE", "name": "Siemens AG", "sector": "Industrials",
			"jurisdiction": "DE", "wht_rate": 0.26375, "price": 182.20,
			"mu": 0.11, "sigma": 0.24, "div_yield": 0.031, "ex_div_offset": 108,
			"borrow_apr": 0.015, "depth": 1600000.0
		},
		{
			"symbol": "SAP", "name": "SAP SE", "sector": "Tech",
			"jurisdiction": "DE", "wht_rate": 0.26375, "price": 218.80,
			"mu": 0.14, "sigma": 0.26, "div_yield": 0.018, "ex_div_offset": 156,
			"borrow_apr": 0.012, "depth": 2200000.0
		},
		{
			"symbol": "VOW", "name": "Volkswagen AG", "sector": "Industrials",
			"jurisdiction": "DE", "wht_rate": 0.26375, "price": 94.60,
			"mu": 0.04, "sigma": 0.36, "div_yield": 0.082, "ex_div_offset": 84,
			"borrow_apr": 0.048, "depth": 950000.0
		},
		{
			"symbol": "BAS", "name": "BASF SE", "sector": "Industrials",
			"jurisdiction": "DE", "wht_rate": 0.26375, "price": 46.10,
			"mu": 0.05, "sigma": 0.29, "div_yield": 0.074, "ex_div_offset": 132,
			"borrow_apr": 0.035, "depth": 1100000.0
		},
		{
			"symbol": "UBSG", "name": "UBS Group AG", "sector": "Banking",
			"jurisdiction": "CH", "wht_rate": 0.35, "price": 31.20,
			"mu": 0.10, "sigma": 0.28, "div_yield": 0.041, "ex_div_offset": 56,
			"borrow_apr": 0.025, "depth": 1500000.0
		},
		{
			"symbol": "NESN", "name": "Nestle SA", "sector": "Consumer",
			"jurisdiction": "CH", "wht_rate": 0.35, "price": 86.90,
			"mu": 0.06, "sigma": 0.16, "div_yield": 0.036, "ex_div_offset": 128,
			"borrow_apr": 0.010, "depth": 2400000.0
		},
		{
			"symbol": "ROG", "name": "Roche Holding", "sector": "Healthcare",
			"jurisdiction": "CH", "wht_rate": 0.35, "price": 272.00,
			"mu": 0.07, "sigma": 0.19, "div_yield": 0.039, "ex_div_offset": 180,
			"borrow_apr": 0.012, "depth": 1900000.0
		},
		{
			"symbol": "BNP", "name": "BNP Paribas SA", "sector": "Banking",
			"jurisdiction": "FR", "wht_rate": 0.25, "price": 63.40,
			"mu": 0.08, "sigma": 0.27, "div_yield": 0.068, "ex_div_offset": 44,
			"borrow_apr": 0.029, "depth": 1350000.0
		},
		{
			"symbol": "TTE", "name": "TotalEnergies SE", "sector": "Energy",
			"jurisdiction": "FR", "wht_rate": 0.25, "price": 61.80,
			"mu": 0.09, "sigma": 0.25, "div_yield": 0.056, "ex_div_offset": 104,
			"borrow_apr": 0.018, "depth": 1800000.0
		},
		{
			"symbol": "MC", "name": "LVMH Moet Hennessy", "sector": "Consumer",
			"jurisdiction": "FR", "wht_rate": 0.25, "price": 642.00,
			"mu": 0.12, "sigma": 0.26, "div_yield": 0.024, "ex_div_offset": 204,
			"borrow_apr": 0.014, "depth": 2100000.0
		},
		{
			"symbol": "NOVO", "name": "Novo Nordisk A/S", "sector": "Healthcare",
			"jurisdiction": "DK", "wht_rate": 0.27, "price": 112.50,
			"mu": 0.16, "sigma": 0.31, "div_yield": 0.022, "ex_div_offset": 80,
			"borrow_apr": 0.021, "depth": 2300000.0
		},
		{
			"symbol": "MAERSK", "name": "A.P. Moller-Maersk", "sector": "Industrials",
			"jurisdiction": "DK", "wht_rate": 0.27, "price": 1480.00,
			"mu": 0.06, "sigma": 0.38, "div_yield": 0.075, "ex_div_offset": 148,
			"borrow_apr": 0.044, "depth": 800000.0
		},
		{
			"symbol": "ABI", "name": "AB InBev SA", "sector": "Consumer",
			"jurisdiction": "BE", "wht_rate": 0.30, "price": 58.20,
			"mu": 0.07, "sigma": 0.23, "div_yield": 0.038, "ex_div_offset": 76,
			"borrow_apr": 0.022, "depth": 1250000.0
		},
		{
			"symbol": "ASML", "name": "ASML Holding NV", "sector": "Tech",
			"jurisdiction": "NL", "wht_rate": 0.15, "price": 738.00,
			"mu": 0.17, "sigma": 0.35, "div_yield": 0.014, "ex_div_offset": 172,
			"borrow_apr": 0.016, "depth": 2600000.0
		},
		{
			"symbol": "EBS", "name": "Erste Group Bank", "sector": "Banking",
			"jurisdiction": "AT", "wht_rate": 0.275, "price": 51.90,
			"mu": 0.09, "sigma": 0.26, "div_yield": 0.059, "ex_div_offset": 124,
			"borrow_apr": 0.031, "depth": 750000.0
		},
		{
			"symbol": "NVDA", "name": "Nvidia Corp", "sector": "Tech",
			"jurisdiction": "US", "wht_rate": 0.30, "price": 138.40,
			"mu": 0.22, "sigma": 0.48, "div_yield": 0.006, "ex_div_offset": 196,
			"borrow_apr": 0.015, "depth": 5000000.0
		},
		{
			"symbol": "JPM", "name": "JPMorgan Chase", "sector": "Banking",
			"jurisdiction": "US", "wht_rate": 0.30, "price": 236.50,
			"mu": 0.11, "sigma": 0.22, "div_yield": 0.029, "ex_div_offset": 152,
			"borrow_apr": 0.011, "depth": 4200000.0
		},
		{
			"symbol": "HSBA", "name": "HSBC Holdings plc", "sector": "Banking",
			"jurisdiction": "UK", "wht_rate": 0.00, "price": 8.95,
			"mu": 0.07, "sigma": 0.24, "div_yield": 0.064, "ex_div_offset": 96,
			"borrow_apr": 0.017, "depth": 1900000.0
		},
	]


static func _get_crypto_specs() -> Array[Dictionary]:
	return [
		{
			"symbol": "BTC", "name": "Bitcoin", "sector": "Blue-Chip L1",
			"price": 94200.0, "mu": 0.24, "sigma": 0.62, "kurtosis": 1.8,
			"audit_score": 0.99, "amm_apy": 0.065, "depth": 6500000.0,
			"gas_fee": 8.5, "borrow_apr": 0.045, "pool_usd": 40000000.0
		},
		{
			"symbol": "ETH", "name": "Ethereum", "sector": "Blue-Chip L1",
			"price": 3420.0, "mu": 0.22, "sigma": 0.72, "kurtosis": 2.1,
			"audit_score": 0.98, "amm_apy": 0.115, "depth": 4200000.0,
			"gas_fee": 6.0, "borrow_apr": 0.055, "pool_usd": 24000000.0
		},
		{
			"symbol": "SOL", "name": "Solana", "sector": "L1 Smart Contract",
			"price": 218.50, "mu": 0.30, "sigma": 0.94, "kurtosis": 2.6,
			"audit_score": 0.93, "amm_apy": 0.24, "depth": 2100000.0,
			"gas_fee": 0.25, "borrow_apr": 0.09, "pool_usd": 9000000.0
		},
		{
			"symbol": "AVAX", "name": "Avalanche", "sector": "L1 Smart Contract",
			"price": 42.80, "mu": 0.21, "sigma": 0.98, "kurtosis": 2.7,
			"audit_score": 0.91, "amm_apy": 0.28, "depth": 1100000.0,
			"gas_fee": 0.45, "borrow_apr": 0.10, "pool_usd": 4500000.0
		},
		{
			"symbol": "AAVE", "name": "Aave Protocol", "sector": "DeFi Blue-Chip",
			"price": 268.00, "mu": 0.20, "sigma": 0.88, "kurtosis": 2.4,
			"audit_score": 0.94, "amm_apy": 0.34, "depth": 950000.0,
			"gas_fee": 6.5, "borrow_apr": 0.11, "pool_usd": 3800000.0
		},
		{
			"symbol": "UNI", "name": "Uniswap", "sector": "DeFi DEX",
			"price": 13.80, "mu": 0.16, "sigma": 0.92, "kurtosis": 2.5,
			"audit_score": 0.95, "amm_apy": 0.31, "depth": 850000.0,
			"gas_fee": 6.5, "borrow_apr": 0.095, "pool_usd": 3200000.0
		},
		{
			"symbol": "PEPEFI", "name": "PepeFi Yield", "sector": "Micro-Cap DeFi",
			"price": 0.485, "mu": 0.35, "sigma": 1.65, "kurtosis": 4.2,
			"audit_score": 0.42, "amm_apy": 1.85, "depth": 140000.0,
			"gas_fee": 4.0, "borrow_apr": 0.42, "pool_usd": 650000.0
		},
		{
			"symbol": "RUGX", "name": "HyperRugX Vault", "sector": "Micro-Cap DeFi",
			"price": 1.92, "mu": 0.45, "sigma": 2.10, "kurtosis": 5.5,
			"audit_score": 0.18, "amm_apy": 4.20, "depth": 65000.0,
			"gas_fee": 5.0, "borrow_apr": 0.68, "pool_usd": 280000.0
		},
	]


static func _build_equity_asset(spec: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var base_price: float = float(spec["price"])
	var sigma: float = float(spec["sigma"])
	var mu: float = float(spec["mu"])
	var candles: Array = _generate_initial_candles(base_price, mu, sigma, 1.0, rng)
	var current_price: float = float(candles[candles.size() - 1]["close"])
	var div_yield: float = float(spec["div_yield"])
	var div_per_share: float = maxf(0.05, snappedf(current_price * div_yield, 0.01))

	var ex_div_tick: int = int(spec["ex_div_offset"])
	# Align ex_div_tick to a weekday 09:00 market open
	ex_div_tick = _align_to_market_open(ex_div_tick)
	var decl_tick: int = maxi(0, ex_div_tick - 24)
	var pay_tick: int = ex_div_tick + 72

	var asset: Dictionary = {
		"symbol": spec["symbol"],
		"name": spec["name"],
		"asset_class": "EQUITY",
		"sector": spec["sector"],
		"jurisdiction": spec["jurisdiction"],
		"wht_rate": float(spec["wht_rate"]),
		"price": current_price,
		"open_24h": float(candles[maxi(0, candles.size() - 24)]["close"]),
		"mu": mu,
		"sigma": sigma,
		"kurtosis": 1.15,
		"regime": "LOW_VOL_BULL",
		"regime_ticks_left": rng.randi_range(30, 120),
		"dividend_yield": div_yield,
		"dividend_per_share": div_per_share,
		"declaration_date": decl_tick,
		"ex_dividend_date": ex_div_tick,
		"payment_date": pay_tick,
		"div_cycle_ticks": 336, # 14 in-game days between dividend cycles for engaging gameplay
		"borrow_apr": float(spec["borrow_apr"]),
		"lob_depth_usd": float(spec["depth"]),
		"spread_bps": 6.0,
		"audit_score": 1.0,
		"amm_apy": 0.0,
		"amm_reserve_usd": 0.0,
		"amm_reserve_token": 0.0,
		"amm_k": 0.0,
		"funding_rate": 0.0,
		"premium_index": 0.0,
		"gas_fee": 0.0,
		"rugged": false,
		"candles": candles,
		"order_book": {"bids": [], "asks": []},
	}
	return asset


static func _build_crypto_asset(spec: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var base_price: float = float(spec["price"])
	var sigma: float = float(spec["sigma"])
	var mu: float = float(spec["mu"])
	var kurtosis: float = float(spec["kurtosis"])
	var candles: Array = _generate_initial_candles(base_price, mu, sigma, kurtosis, rng)
	var current_price: float = float(candles[candles.size() - 1]["close"])

	var pool_usd: float = float(spec["pool_usd"])
	var pool_token: float = pool_usd / maxf(0.0001, current_price)

	var asset: Dictionary = {
		"symbol": spec["symbol"],
		"name": spec["name"],
		"asset_class": "CRYPTO",
		"sector": spec["sector"],
		"jurisdiction": "ONCHAIN",
		"wht_rate": 0.0,
		"price": current_price,
		"open_24h": float(candles[maxi(0, candles.size() - 24)]["close"]),
		"mu": mu,
		"sigma": sigma,
		"kurtosis": kurtosis,
		"regime": "LOW_VOL_BULL",
		"regime_ticks_left": rng.randi_range(18, 72),
		"dividend_yield": 0.0,
		"dividend_per_share": 0.0,
		"declaration_date": -1,
		"ex_dividend_date": -1,
		"payment_date": -1,
		"div_cycle_ticks": 0,
		"borrow_apr": float(spec["borrow_apr"]),
		"lob_depth_usd": float(spec["depth"]),
		"spread_bps": 14.0 if float(spec["audit_score"]) > 0.8 else 45.0,
		"audit_score": float(spec["audit_score"]),
		"amm_apy": float(spec["amm_apy"]),
		"amm_reserve_usd": pool_usd,
		"amm_reserve_token": pool_token,
		"amm_k": pool_usd * pool_token,
		"funding_rate": 0.0001,
		"premium_index": 0.0,
		"gas_fee": float(spec["gas_fee"]),
		"rugged": false,
		"candles": candles,
		"order_book": {"bids": [], "asks": []},
	}
	return asset


static func _generate_initial_candles(
	base_price: float,
	mu: float,
	sigma: float,
	kurtosis: float,
	rng: RandomNumberGenerator
) -> Array:
	var candles: Array = []
	var dt: float = 1.0 / (252.0 * 8.0)
	var price: float = base_price * rng.randf_range(0.92, 1.06)

	for i: int in range(INITIAL_HISTORY_BARS):
		var o: float = price
		var z: float = rng.randfn(0.0, 1.0)
		if absf(z) > 2.2:
			z *= clampf(kurtosis * 0.55, 1.0, 2.4)
		var ret: float = (mu - 0.5 * sigma * sigma) * dt + sigma * sqrt(dt) * z
		var c: float = maxf(0.0001, o * exp(ret))
		var wick_scale: float = absf(c - o) + o * sigma * sqrt(dt) * rng.randf_range(0.25, 0.9)
		var h: float = maxf(o, c) + wick_scale * rng.randf_range(0.2, 0.85)
		var l: float = maxf(0.0001, minf(o, c) - wick_scale * rng.randf_range(0.2, 0.85))
		var vol: float = rng.randf_range(12000.0, 250000.0) * (1.0 + absf(ret) * 45.0)
		candles.append({
			"tick": i - INITIAL_HISTORY_BARS,
			"open": o,
			"high": h,
			"low": l,
			"close": c,
			"volume": vol,
			"ex_div": false,
		})
		price = c

	return candles


static func _align_to_market_open(raw_tick: int) -> int:
	var day: int = raw_tick / 24
	var weekday: int = day % 7
	if weekday == 5:
		day += 2
	elif weekday == 6:
		day += 1
	return day * 24 + 9
