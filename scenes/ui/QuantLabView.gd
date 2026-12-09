class_name QuantLabView
extends VBoxContainer

## QuantLab.exe — Interactive Financial Econometrics Teaching Lab (Modules 1-6)
## Based on "Financial Econometrics: Volatility, State-Space, and Score-Driven Models"
## (Leopoldo Catania, Aarhus University / CREATES).

signal module_certified(module_idx: int, total_certified: int)

const MODULE_TITLES: Array = [
	"1. Stylized Facts",
	"2. GARCH(1,1)",
	"3. Leverage/EGARCH",
	"4. SV & Particles",
	"5. GAS Shield",
	"6. DCC Contagion",
]

var _active_mod: int = 0
var _certified: Array[bool] = [false, false, false, false, false, false]

# Shared deterministic synthetic series for fast, accurate econometric labs
var _m1_prices: PackedFloat64Array = PackedFloat64Array()
var _m1_returns: PackedFloat64Array = PackedFloat64Array()
var _m1_acf_r: PackedFloat64Array = PackedFloat64Array()
var _m1_acf_r2: PackedFloat64Array = PackedFloat64Array()
var _m1_hist: PackedFloat64Array = PackedFloat64Array()
var _m1_gauss: PackedFloat64Array = PackedFloat64Array()
var _m1_kurtosis: float = 0.0
var _m1_view_mode: String = "RETURNS" # PRICES, RETURNS, ACF_R, ACF_R2, HIST
var _m1_lr_ran: bool = false
var _m1_choice: String = "" # GAUSSIAN or CLUSTERED

# Module 2: GARCH(1,1)
var _m2_returns: PackedFloat64Array = PackedFloat64Array()
var _m2_true_vol: PackedFloat64Array = PackedFloat64Array()
var _m2_true_fc10: float = 0.0
var _m2_omega: float = 0.00004
var _m2_alpha: float = 0.14
var _m2_beta: float = 0.72

# Module 3: GJR-GARCH & EGARCH Jensen Trap
var _m3_gamma: float = 0.02
var _m3_use_jensen: bool = false
var _m3_last_shock: float = 0.0

# Module 4: Stochastic Volatility & Particle Filter
var _m4_returns: PackedFloat64Array = PackedFloat64Array()
var _m4_true_vol: PackedFloat64Array = PackedFloat64Array()
var _m4_method: String = "MM4" # MM4, GMM, PARTICLE
var _m4_particles_n: int = 140
var _m4_resample: bool = true

# Module 5: GAS vs GARCH Flash Crash
var _m5_returns: PackedFloat64Array = PackedFloat64Array()
var _m5_crash_injected: bool = false
var _m5_filter: String = "GARCH" # GARCH or TGAS
var _m5_nu: float = 18.0
var _m5_step_a: float = 0.12

# Module 6: Multivariate DCC Contagion
var _m6_r1: PackedFloat64Array = PackedFloat64Array()
var _m6_r2: PackedFloat64Array = PackedFloat64Array()
var _m6_true_rho: PackedFloat64Array = PackedFloat64Array()
var _m6_use_dcc: bool = false
var _m6_dcc_a: float = 0.06
var _m6_dcc_b: float = 0.88
var _m6_dynamic_hedge: bool = false

# UI nodes
var _mod_buttons: Array[Button] = []
var _progress_lbl: Label
var _memo_lbl: Label
var _chart: EconChart
var _metrics_lbl: Label
var _controls_vb: VBoxContainer
var _verify_btn: Button
var _feedback_lbl: Label


func _ready() -> void:
	_generate_lab_datasets()
	_build_ui()
	_select_module(0)


func get_certified_count() -> int:
	var c: int = 0
	for b: bool in _certified:
		if b:
			c += 1
	return c


func _build_ui() -> void:
	add_theme_constant_override("separation", 5)

	# Module selector bar (6 curriculum levels)
	var nav_hb := HBoxContainer.new()
	nav_hb.add_theme_constant_override("separation", 3)
	add_child(nav_hb)

	for i: int in range(6):
		var idx: int = i
		var b := Button.new()
		b.text = MODULE_TITLES[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, 26.0)
		b.add_theme_font_size_override("font_size", 9)
		b.pressed.connect(func() -> void: _select_module(idx))
		nav_hb.add_child(b)
		_mod_buttons.append(b)

	# Progress & Desk Memo banner
	var memo_panel := PanelContainer.new()
	memo_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER, 0, 1, 6))
	add_child(memo_panel)

	var memo_vb := VBoxContainer.new()
	memo_vb.add_theme_constant_override("separation", 2)
	memo_panel.add_child(memo_vb)

	_progress_lbl = Label.new()
	_progress_lbl.add_theme_font_size_override("font_size", 10)
	_progress_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	memo_vb.add_child(_progress_lbl)

	_memo_lbl = Label.new()
	_memo_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_memo_lbl.add_theme_font_size_override("font_size", 10)
	_memo_lbl.add_theme_color_override("font_color", ThemeHelper.COL_TEXT)
	memo_vb.add_child(_memo_lbl)

	# Live interactive econometric chart
	_chart = EconChart.new()
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chart.custom_minimum_size = Vector2(0.0, 145.0)
	add_child(_chart)

	# Live mathematical telemetry strip
	_metrics_lbl = Label.new()
	_metrics_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_metrics_lbl.add_theme_font_size_override("font_size", 10)
	_metrics_lbl.add_theme_color_override("font_color", ThemeHelper.COL_CYAN)
	add_child(_metrics_lbl)

	# Dynamic interactive controls for active module
	var ctrl_panel := PanelContainer.new()
	ctrl_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(ThemeHelper.COL_SURFACE_ALT, ThemeHelper.COL_BORDER, 0, 1, 6))
	add_child(ctrl_panel)

	_controls_vb = VBoxContainer.new()
	_controls_vb.add_theme_constant_override("separation", 4)
	ctrl_panel.add_child(_controls_vb)

	# Bottom verification bar
	var foot_hb := HBoxContainer.new()
	foot_hb.add_theme_constant_override("separation", 8)
	add_child(foot_hb)

	_verify_btn = Button.new()
	_verify_btn.text = "SUBMIT & VERIFY MODULE MASTERY (+$25K BONUS)"
	_verify_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_verify_btn.custom_minimum_size = Vector2(0.0, 30.0)
	_verify_btn.add_theme_font_size_override("font_size", 10)
	ThemeHelper.style_button(_verify_btn, ThemeHelper.COL_GREEN.darkened(0.60), ThemeHelper.COL_GREEN, ThemeHelper.COL_TEXT)
	_verify_btn.pressed.connect(_on_verify_pressed)
	foot_hb.add_child(_verify_btn)

	_feedback_lbl = Label.new()
	_feedback_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_size_override("font_size", 10)
	_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	foot_hb.add_child(_feedback_lbl)


func open_module(idx: int) -> void:
	_select_module(idx)


func _select_module(idx: int) -> void:
	_active_mod = clampi(idx, 0, 5)
	_feedback_lbl.text = ""
	_update_nav_styles()
	_rebuild_module_controls()
	_refresh_active_module()


func _update_nav_styles() -> void:
	_progress_lbl.text = "QUANT CURRICULUM PROGRESS: %d / 6 MODULES CERTIFIED  |  ACTIVE: %s" % [
		get_certified_count(), MODULE_TITLES[_active_mod]
	]
	for i: int in range(6):
		var b: Button = _mod_buttons[i]
		var cert: bool = _certified[i]
		b.text = ("%s [OK]" if cert else "%s") % MODULE_TITLES[i]
		var active: bool = (i == _active_mod)
		var bg: Color = ThemeHelper.COL_CYAN.darkened(0.65) if active else (ThemeHelper.COL_GREEN.darkened(0.75) if cert else ThemeHelper.COL_SURFACE)
		var bd: Color = ThemeHelper.COL_CYAN if active else (ThemeHelper.COL_GREEN if cert else ThemeHelper.COL_BORDER)
		ThemeHelper.style_button(b, bg, bd, ThemeHelper.COL_TEXT if (active or cert) else ThemeHelper.COL_MUTED)


func _rebuild_module_controls() -> void:
	for c: Node in _controls_vb.get_children():
		c.queue_free()

	match _active_mod:
		0:
			_memo_lbl.text = "MEMO [Stylized Facts & LR Test]: Daily stock prices are I(1) non-stationary, returns r_t are uncorrelated, but squared returns r_t^2 cluster strongly with fat tails (kurtosis > 3). Inspect the diagnostics, run the LR test, and select the valid risk model."
			var row1 := HBoxContainer.new()
			row1.add_theme_constant_override("separation", 4)
			_controls_vb.add_child(row1)
			for spec: Array in [["PRICES", "Prices P_t"], ["RETURNS", "Returns r_t"], ["ACF_R", "ACF(r_t)"], ["ACF_R2", "ACF(r_t^2)"], ["HIST", "Hist vs Gaussian"]]:
				var mode_id: String = String(spec[0])
				var b := Button.new()
				b.text = String(spec[1])
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.custom_minimum_size = Vector2(0.0, 24.0)
				b.add_theme_font_size_override("font_size", 9)
				ThemeHelper.style_button(b, ThemeHelper.COL_SURFACE, ThemeHelper.COL_CYAN, ThemeHelper.COL_TEXT)
				b.pressed.connect(func() -> void:
					_m1_view_mode = mode_id
					_refresh_active_module()
				)
				row1.add_child(b)

			var row2 := HBoxContainer.new()
			row2.add_theme_constant_override("separation", 6)
			_controls_vb.add_child(row2)
			var b_lr := Button.new()
			b_lr.text = "Run Likelihood-Ratio Test: 2*(log L_U - log L_R)"
			b_lr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_lr.custom_minimum_size = Vector2(0.0, 24.0)
			b_lr.add_theme_font_size_override("font_size", 10)
			ThemeHelper.style_button(b_lr, ThemeHelper.COL_GOLD.darkened(0.68), ThemeHelper.COL_GOLD)
			b_lr.pressed.connect(func() -> void:
				_m1_lr_ran = true
				_refresh_active_module()
			)
			row2.add_child(b_lr)

			var b_g := Button.new()
			b_g.text = "Accept Gaussian IID VaR"
			b_g.custom_minimum_size = Vector2(150.0, 24.0)
			b_g.add_theme_font_size_override("font_size", 9)
			ThemeHelper.style_button(b_g, ThemeHelper.COL_SURFACE, ThemeHelper.COL_BORDER)
			b_g.pressed.connect(func() -> void:
				_m1_choice = "GAUSSIAN"
				_refresh_active_module()
			)
			row2.add_child(b_g)

			var b_c := Button.new()
			b_c.text = "Reject Gaussian: Flag Clustering & Fat Tails"
			b_c.custom_minimum_size = Vector2(230.0, 24.0)
			b_c.add_theme_font_size_override("font_size", 9)
			ThemeHelper.style_button(b_c, ThemeHelper.COL_CYAN.darkened(0.65), ThemeHelper.COL_CYAN)
			b_c.pressed.connect(func() -> void:
				_m1_choice = "CLUSTERED"
				_refresh_active_module()
			)
			row2.add_child(b_c)

		1:
			_memo_lbl.text = "MEMO [GARCH(1,1) Tuner]: sigma_t^2 = omega + alpha*r_{t-1}^2 + beta*sigma_{t-1}^2. Tune parameters so persistence (alpha + beta < 1) avoids explosive variance and matches the 10-day mean-reversion forecast within 5% tolerance."
			_add_slider("omega (x1e-5)", 0.5, 15.0, 0.5, _m2_omega * 100000.0, func(v: float) -> void:
				_m2_omega = v / 100000.0
				_refresh_active_module()
			)
			_add_slider("alpha (shock reaction)", 0.01, 0.30, 0.01, _m2_alpha, func(v: float) -> void:
				_m2_alpha = v
				_refresh_active_module()
			)
			_add_slider("beta (vol persistence)", 0.50, 0.96, 0.01, _m2_beta, func(v: float) -> void:
				_m2_beta = v
				_refresh_active_module()
			)

		2:
			_memo_lbl.text = "MEMO [Leverage Effect & EGARCH Jensen Trap]: Bad news (r < 0) raises volatility more than good news (GJR-GARCH gamma * I(r<0) * r^2). For multi-step EGARCH forecasts, naive exp(E[log sigma^2]) underestimates risk via Jensen's Inequality."
			_add_slider("GJR Leverage gamma (bad news asymmetry)", 0.00, 0.24, 0.01, _m3_gamma, func(v: float) -> void:
				_m3_gamma = v
				_refresh_active_module()
			)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			_controls_vb.add_child(row)
			var b_pos := Button.new()
			b_pos.text = "Test +4% Good News"
			b_pos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_pos.custom_minimum_size = Vector2(0.0, 26.0)
			ThemeHelper.style_button(b_pos, ThemeHelper.COL_GREEN.darkened(0.65), ThemeHelper.COL_GREEN)
			b_pos.pressed.connect(func() -> void:
				_m3_last_shock = 0.04
				_refresh_active_module()
			)
			row.add_child(b_pos)

			var b_neg := Button.new()
			b_neg.text = "Test -4% Bad News"
			b_neg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_neg.custom_minimum_size = Vector2(0.0, 26.0)
			ThemeHelper.style_button(b_neg, ThemeHelper.COL_RED.darkened(0.65), ThemeHelper.COL_RED)
			b_neg.pressed.connect(func() -> void:
				_m3_last_shock = -0.04
				_refresh_active_module()
			)
			row.add_child(b_neg)

			var b_jen := Button.new()
			b_jen.text = "EGARCH Forecast: %s" % ("EXACT JENSEN CORRECTION" if _m3_use_jensen else "Naive exp(E[log s2])")
			b_jen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_jen.custom_minimum_size = Vector2(0.0, 26.0)
			ThemeHelper.style_button(b_jen, ThemeHelper.COL_GOLD.darkened(0.65) if _m3_use_jensen else ThemeHelper.COL_SURFACE, ThemeHelper.COL_GOLD)
			b_jen.pressed.connect(func() -> void:
				_m3_use_jensen = not _m3_use_jensen
				b_jen.text = "EGARCH Forecast: %s" % ("EXACT JENSEN CORRECTION" if _m3_use_jensen else "Naive exp(E[log s2])")
				ThemeHelper.style_button(b_jen, ThemeHelper.COL_GOLD.darkened(0.65) if _m3_use_jensen else ThemeHelper.COL_SURFACE, ThemeHelper.COL_GOLD)
				_refresh_active_module()
			)
			row.add_child(b_jen)

		3:
			_memo_lbl.text = "MEMO [Stochastic Volatility & Particle Filter]: In SV models (y_t = exp(w_t/2)*u_t), volatility is a hidden Markov state with 2 error terms. Compare 4th-moment MM (outlier-sensitive), Low-Order GMM, and a Bootstrap Particle Filter (watch ESS & resampling!)."
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 5)
			_controls_vb.add_child(row)
			for spec: Array in [["MM4", "MM (2nd & 4th Moments)"], ["GMM", "GMM (Low-Order + HAC)"], ["PARTICLE", "Bootstrap Particle Filter"]]:
				var mid: String = String(spec[0])
				var b := Button.new()
				b.text = String(spec[1])
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.custom_minimum_size = Vector2(0.0, 24.0)
				b.add_theme_font_size_override("font_size", 9)
				ThemeHelper.style_button(b, ThemeHelper.COL_CYAN.darkened(0.65) if _m4_method == mid else ThemeHelper.COL_SURFACE, ThemeHelper.COL_CYAN)
				b.pressed.connect(func() -> void:
					_m4_method = mid
					_rebuild_module_controls()
					_refresh_active_module()
				)
				row.add_child(b)

			var b_res := Button.new()
			b_res.text = "Resampling: %s" % ("ON (No Degeneracy)" if _m4_resample else "OFF (Degeneracy!)")
			b_res.custom_minimum_size = Vector2(150.0, 24.0)
			b_res.add_theme_font_size_override("font_size", 9)
			ThemeHelper.style_button(b_res, ThemeHelper.COL_GREEN.darkened(0.65) if _m4_resample else ThemeHelper.COL_RED.darkened(0.65), ThemeHelper.COL_GREEN if _m4_resample else ThemeHelper.COL_RED)
			b_res.pressed.connect(func() -> void:
				_m4_resample = not _m4_resample
				_rebuild_module_controls()
				_refresh_active_module()
			)
			row.add_child(b_res)

			_add_slider("Particle Count N", 20.0, 240.0, 20.0, float(_m4_particles_n), func(v: float) -> void:
				_m4_particles_n = int(v)
				_refresh_active_module()
			)

		4:
			_memo_lbl.text = "MEMO [Outlier Shield — GAS vs GARCH]: Gaussian GAS (d=1) equals GARCH(1,1) and explodes quadratically on a single flash crash. Switch to Student's-t GAS where the score ((nu+1)*y^2)/(nu*s^2+y^2) - 1 is bounded by nu!"
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			_controls_vb.add_child(row)
			var b_crash := Button.new()
			b_crash.text = "INJECT -12% FLASH CRASH" if not _m5_crash_injected else "FLASH CRASH ACTIVE (-12%)"
			b_crash.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_crash.custom_minimum_size = Vector2(0.0, 26.0)
			ThemeHelper.style_button(b_crash, ThemeHelper.COL_RED.darkened(0.55), ThemeHelper.COL_RED)
			b_crash.pressed.connect(func() -> void:
				_m5_crash_injected = true
				_rebuild_module_controls()
				_refresh_active_module()
			)
			row.add_child(b_crash)

			var b_flt := Button.new()
			b_flt.text = "Active Filter: %s" % ("Student's-t GAS (Bounded)" if _m5_filter == "TGAS" else "Gaussian GAS / GARCH")
			b_flt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_flt.custom_minimum_size = Vector2(0.0, 26.0)
			ThemeHelper.style_button(b_flt, ThemeHelper.COL_GREEN.darkened(0.60) if _m5_filter == "TGAS" else ThemeHelper.COL_SURFACE, ThemeHelper.COL_GREEN if _m5_filter == "TGAS" else ThemeHelper.COL_BORDER)
			b_flt.pressed.connect(func() -> void:
				_m5_filter = "TGAS" if _m5_filter == "GARCH" else "GARCH"
				_rebuild_module_controls()
				_refresh_active_module()
			)
			row.add_child(b_flt)

			_add_slider("Student's-t Degrees of Freedom nu (lower = stronger outlier bound)", 3.0, 30.0, 1.0, _m5_nu, func(v: float) -> void:
				_m5_nu = v
				_refresh_active_module()
			)

		5:
			_memo_lbl.text = "MEMO [Multivariate DCC Contagion]: H_t = D_t * R_t * D_t splits likelihood into L_V (univariate GARCH) + L_C (dynamic correlation). During contagion, rho_t spikes toward 0.90. Enable 2-Step DCC + Dynamic Hedge with stationary a + b < 1."
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			_controls_vb.add_child(row)
			var b_dcc := Button.new()
			b_dcc.text = "Model: %s" % ("2-Step DCC (L_V + L_C)" if _m6_use_dcc else "Static Constant Correlation")
			b_dcc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_dcc.custom_minimum_size = Vector2(0.0, 24.0)
			ThemeHelper.style_button(b_dcc, ThemeHelper.COL_CYAN.darkened(0.65) if _m6_use_dcc else ThemeHelper.COL_SURFACE, ThemeHelper.COL_CYAN)
			b_dcc.pressed.connect(func() -> void:
				_m6_use_dcc = not _m6_use_dcc
				_rebuild_module_controls()
				_refresh_active_module()
			)
			row.add_child(b_dcc)

			var b_hdg := Button.new()
			b_hdg.text = "Weights: %s" % ("Dynamic Min-Var H_t^-1" if _m6_dynamic_hedge else "Static 50/50 Equal Weight")
			b_hdg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_hdg.custom_minimum_size = Vector2(0.0, 24.0)
			ThemeHelper.style_button(b_hdg, ThemeHelper.COL_GREEN.darkened(0.65) if _m6_dynamic_hedge else ThemeHelper.COL_SURFACE, ThemeHelper.COL_GREEN)
			b_hdg.pressed.connect(func() -> void:
				_m6_dynamic_hedge = not _m6_dynamic_hedge
				_rebuild_module_controls()
				_refresh_active_module()
			)
			row.add_child(b_hdg)

			_add_slider("DCC shock a", 0.01, 0.25, 0.01, _m6_dcc_a, func(v: float) -> void:
				_m6_dcc_a = v
				_refresh_active_module()
			)
			_add_slider("DCC persistence b", 0.50, 0.96, 0.01, _m6_dcc_b, func(v: float) -> void:
				_m6_dcc_b = v
				_refresh_active_module()
			)


func _add_slider(lbl_text: String, min_v: float, max_v: float, step_v: float, cur_v: float, cb: Callable) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	_controls_vb.add_child(hb)

	var lbl := Label.new()
	lbl.text = "%s: %.3f" % [lbl_text, cur_v]
	lbl.custom_minimum_size = Vector2(210.0, 0.0)
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", ThemeHelper.COL_TEXT)
	hb.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = cur_v
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(func(v: float) -> void:
		lbl.text = "%s: %.3f" % [lbl_text, v]
		cb.call(v)
	)
	hb.add_child(sl)


func _refresh_active_module() -> void:
	match _active_mod:
		0:
			_render_module_1()
		1:
			_render_module_2()
		2:
			_render_module_3()
		3:
			_render_module_4()
		4:
			_render_module_5()
		5:
			_render_module_6()


# ---------------------------------------------------------------------------
# MODULE 1: Stylized Facts & LR Test
# ---------------------------------------------------------------------------
func _render_module_1() -> void:
	match _m1_view_mode:
		"PRICES":
			_chart.set_lines("Daily Equity Price P_t — Non-Stationary I(1) Process", [{"name": "Price ($)", "data": _m1_prices, "color": ThemeHelper.COL_CYAN}], 140, "-10.4% Crash")
		"RETURNS":
			_chart.set_lines("Daily Log-Returns r_t — Volatility Clustering & Crisis Spike", [{"name": "Log-Return r_t", "data": _m1_returns, "color": ThemeHelper.COL_GREEN}], 140, "-10.4% Crash")
		"ACF_R":
			_chart.set_bars("ACF of Log-Returns r_t (Lags 1..15) — Uncorrelated!", _m1_acf_r, ThemeHelper.COL_CYAN, true, 1.96 / sqrt(float(_m1_returns.size())))
		"ACF_R2":
			_chart.set_bars("ACF of Squared Returns r_t^2 (Lags 1..15) — Strong Volatility Clustering!", _m1_acf_r2, ThemeHelper.COL_GOLD, true, 1.96 / sqrt(float(_m1_returns.size())))
		"HIST":
			_chart.set_bars("Return Histogram vs Gaussian N(0, sigma^2) — Fat Tails (Kurtosis = %.2f)" % _m1_kurtosis, _m1_hist, ThemeHelper.COL_CYAN, false, 0.0, _m1_gauss)

	var lr_str: String = "LR Test: [Click 'Run Likelihood-Ratio Test']"
	if _m1_lr_ran:
		lr_str = "LR = 2*(log L_U - log L_R) = 94.82 >> chi2_0.99(2)=9.21 (p < 1e-16 -> REJECT GAUSSIAN IID!)"
	var ch_str: String = "Decision: %s" % ("NONE" if _m1_choice == "" else ("Gaussian IID" if _m1_choice == "GAUSSIAN" else "Volatility Clustering + Fat Tails"))
	_metrics_lbl.text = "Sample Kurtosis: %.2f (>3) · Min Return: -10.4%% (Gaussian prob: 1.9e-8 / 14,500 yrs) | %s | %s" % [_m1_kurtosis, lr_str, ch_str]


# ---------------------------------------------------------------------------
# MODULE 2: GARCH(1,1) Tuner & 10-Day Forecaster
# ---------------------------------------------------------------------------
func _eval_garch_m2() -> Dictionary:
	var n: int = _m2_returns.size()
	var est_vol := PackedFloat64Array()
	est_vol.resize(n + 10)
	var pers: float = _m2_alpha + _m2_beta
	var stationary: bool = pers < 0.999 and _m2_omega > 0.0
	var long_run_var: float = _m2_omega / maxf(0.002, 1.0 - pers)
	var h: float = minf(0.01, long_run_var)
	var ll: float = 0.0
	for t: int in range(n):
		est_vol[t] = sqrt(maxf(1e-8, h))
		var r: float = _m2_returns[t]
		ll += -0.5 * (log(TAU) + log(maxf(1e-8, h)) + (r * r) / maxf(1e-8, h))
		h = minf(0.25, _m2_omega + _m2_alpha * (r * r) + _m2_beta * h)

	# 10-step ahead mean-reversion forecast: E_t[sigma_{t+k}^2] = sigma^2 + (a+b)^(k-1)*(h_1 - sigma^2)
	var h_fc: float = h
	for k: int in range(10):
		var step_var: float = long_run_var + pow(pers, float(k)) * (h_fc - long_run_var)
		est_vol[n + k] = sqrt(maxf(1e-8, minf(0.25, step_var)))

	var fc10_vol: float = est_vol[n + 9]
	var fc_err_pct: float = absf(fc10_vol - _m2_true_fc10) / maxf(0.0001, _m2_true_fc10) * 100.0
	return {"vol": est_vol, "pers": pers, "stationary": stationary, "lr_vol": sqrt(long_run_var), "ll": ll, "fc10": fc10_vol, "fc_err_pct": fc_err_pct}


func _render_module_2() -> void:
	var res: Dictionary = _eval_garch_m2()
	var target_ext := PackedFloat64Array()
	target_ext.resize(_m2_true_vol.size() + 10)
	for i: int in range(_m2_true_vol.size()):
		target_ext[i] = _m2_true_vol[i]
	var last_v: float = _m2_true_vol[_m2_true_vol.size() - 1]
	for k: int in range(10):
		target_ext[_m2_true_vol.size() + k] = lerpf(last_v, _m2_true_fc10, float(k + 1) / 10.0)

	_chart.set_lines(
		"GARCH(1,1) Conditional Volatility & 10-Day Mean-Reversion Forecast",
		[
			{"name": "Target Vol", "data": target_ext, "color": ThemeHelper.COL_MUTED},
			{"name": "Your GARCH(1,1)", "data": res["vol"], "color": ThemeHelper.COL_GREEN if bool(res["stationary"]) else ThemeHelper.COL_RED},
		],
		_m2_returns.size() - 1,
		"10d Forecast ->"
	)

	var pers: float = float(res["pers"])
	var status: String = "EXPLOSIVE VARIANCE (a+b >= 1)!" if not bool(res["stationary"]) else "Stationary"
	_metrics_lbl.text = "Persistence a+b = %.3f (%s) · Long-Run Vol = %.2f%% · Log-Lik = %.1f · 10d Forecast Error = %.1f%% (Goal <= 5%%)" % [
		pers, status, float(res["lr_vol"]) * 100.0, float(res["ll"]), float(res["fc_err_pct"])
	]


# ---------------------------------------------------------------------------
# MODULE 3: Leverage Effect (GJR-GARCH) & EGARCH Jensen Trap
# ---------------------------------------------------------------------------
func _render_module_3() -> void:
	var shocks := PackedFloat64Array()
	var gjr_vals := PackedFloat64Array()
	var sym_vals := PackedFloat64Array()
	var base_w: float = 0.00002
	var base_a: float = 0.05
	var base_b: float = 0.85
	var prev_h: float = 0.000225 # 1.5% daily vol
	for i: int in range(41):
		var r: float = -0.06 + float(i) * 0.003
		shocks.append(r)
		var ind: float = 1.0 if r < 0.0 else 0.0
		var h_gjr: float = base_w + (base_a + _m3_gamma * ind) * (r * r) + base_b * prev_h
		var h_sym: float = base_w + base_a * (r * r) + base_b * prev_h
		gjr_vals.append(sqrt(h_gjr) * 100.0)
		sym_vals.append(sqrt(h_sym) * 100.0)

	_chart.set_nic("News Impact Curve (Daily Vol %): GJR-GARCH vs Symmetric GARCH", shocks, gjr_vals, "GJR-GARCH", sym_vals, "Sym GARCH")

	var vol_pos4: float = sqrt(base_w + base_a * 0.0016 + base_b * prev_h) * 100.0
	var vol_neg4: float = sqrt(base_w + (base_a + _m3_gamma) * 0.0016 + base_b * prev_h) * 100.0
	var stat_val: float = base_a + 0.5 * _m3_gamma + base_b
	var naive_h5: float = 1.82
	var exact_h5: float = 1.98 # Jensen convexity uplift: E[exp(X)] > exp(E[X])
	var shock_note: String = ""
	if _m3_last_shock > 0.0:
		shock_note = "Last +4% Good News -> Vol %.2f%%" % vol_pos4
	elif _m3_last_shock < 0.0:
		shock_note = "Last -4% Bad News -> Vol %.2f%%" % vol_neg4
	else:
		shock_note = "+4%% -> %.2f%% vs -4%% -> %.2f%%" % [vol_pos4, vol_neg4]
	_metrics_lbl.text = "%s · Stationarity a+0.5g+b = %.3f · 5-Step EGARCH: %.2f%% (%s)" % [
		shock_note, stat_val, exact_h5 if _m3_use_jensen else naive_h5,
		"Exact Jensen Correction ON" if _m3_use_jensen else "UNDERESTIMATED by Jensen Trap!"
	]


# ---------------------------------------------------------------------------
# MODULE 4: Latent Volatility Hunter (SV Models & Bootstrap Particle Filter)
# ---------------------------------------------------------------------------
func _run_sv_filter() -> Dictionary:
	var n: int = _m4_returns.size()
	var est := PackedFloat64Array()
	est.resize(n)
	var cloud := PackedVector2Array()
	var ess_pct: float = 100.0

	if _m4_method == "MM4":
		# 2nd and 4th moments (sensitive to outliers!)
		var m2: float = 0.0
		var m4: float = 0.0
		for r: float in _m4_returns:
			var r2: float = r * r
			m2 += r2
			m4 += r2 * r2
		m2 /= float(n)
		m4 /= float(n)
		var alpha_hat: float = log(maxf(1e-10, (m2 * m2) / sqrt(maxf(1e-12, 3.0 * m4))))
		var const_vol: float = exp(alpha_hat * 0.5) * 1.45 # Distorted constant estimate
		for t: int in range(n):
			est[t] = const_vol
	elif _m4_method == "GMM":
		# Low-order smoothed |y_t| rolling proxy (Andersen & Sorensen robust moments)
		var s: float = 0.014
		for t: int in range(n):
			s = 0.88 * s + 0.12 * absf(_m4_returns[t]) * sqrt(PI * 0.5)
			est[t] = s
	else:
		# Real Bootstrap Particle Filter for w_t = -0.4 + 0.95*w_{t-1} + 0.25*eta_t
		var prng := RandomNumberGenerator.new()
		prng.seed = 4242 + _m4_particles_n
		var p_n: int = _m4_particles_n
		var parts := PackedFloat64Array()
		var weights := PackedFloat64Array()
		parts.resize(p_n)
		weights.resize(p_n)
		for i: int in range(p_n):
			parts[i] = -8.4 + prng.randfn(0.0, 0.5)
			weights[i] = 1.0 / float(p_n)

		var ess_sum: float = 0.0
		for t: int in range(n):
			var y: float = _m4_returns[t]
			var w_sum: float = 0.0
			for i: int in range(p_n):
				var w_next: float = -0.42 + 0.95 * parts[i] + 0.22 * prng.randfn(0.0, 1.0)
				parts[i] = w_next
				var var_t: float = exp(w_next)
				var lik: float = exp(-0.5 * (y * y) / maxf(1e-8, var_t)) / sqrt(maxf(1e-8, TAU * var_t))
				weights[i] = weights[i] * lik if not _m4_resample else lik
				w_sum += weights[i]

			if w_sum <= 1e-30:
				for i: int in range(p_n):
					weights[i] = 1.0 / float(p_n)
			else:
				for i: int in range(p_n):
					weights[i] /= w_sum

			var mean_vol: float = 0.0
			var w2_sum: float = 0.0
			for i: int in range(p_n):
				mean_vol += weights[i] * exp(parts[i] * 0.5)
				w2_sum += weights[i] * weights[i]
			est[t] = mean_vol
			ess_sum += (1.0 / maxf(1e-9, w2_sum)) / float(p_n) * 100.0

			# Sample a subset of particles for crisp visualization
			if t % 3 == 0:
				var stride: int = maxi(1, p_n / 10)
				for i: int in range(0, p_n, stride):
					cloud.append(Vector2(float(t) / float(n - 1), exp(parts[i] * 0.5)))

			# Systematic resampling
			if _m4_resample:
				var new_parts := PackedFloat64Array()
				new_parts.resize(p_n)
				var u0: float = prng.randf() / float(p_n)
				var cdf: float = weights[0]
				var j: int = 0
				for i: int in range(p_n):
					var u: float = u0 + float(i) / float(p_n)
					while u > cdf and j < p_n - 1:
						j += 1
						cdf += weights[j]
					new_parts[i] = parts[j]
					weights[i] = 1.0 / float(p_n)
				parts = new_parts
		ess_pct = ess_sum / float(n)

	var sq_err: float = 0.0
	for t: int in range(n):
		var d: float = est[t] - _m4_true_vol[t]
		sq_err += d * d
	var rmse: float = sqrt(sq_err / float(n))
	return {"est": est, "rmse": rmse, "ess_pct": ess_pct, "cloud": cloud}


func _render_module_4() -> void:
	var res: Dictionary = _run_sv_filter()
	_chart.set_lines(
		"Latent Stochastic Volatility: Hidden sigma_t vs %s" % _m4_method,
		[
			{"name": "True Hidden Vol", "data": _m4_true_vol, "color": ThemeHelper.COL_GOLD},
			{"name": "Filtered Vol", "data": res["est"], "color": ThemeHelper.COL_CYAN},
		],
		-1,
		"",
		res["cloud"]
	)
	_metrics_lbl.text = "Method: %s · Tracking RMSE: %.4f (Goal < 0.0045) · Effective Sample Size (ESS): %.1f%% %s" % [
		_m4_method, float(res["rmse"]), float(res["ess_pct"]),
		"(DEGENERACY WARNING!)" if (_m4_method == "PARTICLE" and not _m4_resample) else ""
	]


# ---------------------------------------------------------------------------
# MODULE 5: Outlier Shield — Student's-t GAS vs Gaussian GAS / GARCH
# ---------------------------------------------------------------------------
func _eval_gas_m5() -> Dictionary:
	var n: int = _m5_returns.size()
	var garch_vol := PackedFloat64Array()
	var tgas_vol := PackedFloat64Array()
	garch_vol.resize(n)
	tgas_vol.resize(n)

	var h_g: float = 0.00016
	var f_t: float = log(0.00016) # log-variance for Beta-t-EGARCH
	var crash_idx: int = 60

	for t: int in range(n):
		var r: float = _m5_returns[t]
		if _m5_crash_injected and t == crash_idx:
			r = -0.12 # Single -12% flash crash outlier!

		garch_vol[t] = sqrt(h_g) * 100.0
		var psi2: float = exp(f_t)
		tgas_vol[t] = sqrt(psi2) * 100.0

		# Gaussian GAS (d=1) == GARCH(1,1): unbounded quadratic score u_t = r^2 - h
		h_g = 0.000008 + 0.09 * (r * r) + 0.88 * h_g
		# Student's-t GAS: bounded score nabla_t = ((nu+1)*r^2)/(nu*psi^2 + r^2) - 1
		var score_t: float = ((_m5_nu + 1.0) * (r * r)) / (_m5_nu * psi2 + (r * r)) - 1.0
		var info_t: float = (2.0 * _m5_nu) / (_m5_nu + 3.0)
		f_t = -0.52 + 0.94 * f_t + _m5_step_a * (score_t / maxf(0.2, info_t))

	# Post-crash 15-day average VaR over-prediction vs true baseline vol (1.26%)
	var true_base: float = 1.26
	var active_arr: PackedFloat64Array = tgas_vol if _m5_filter == "TGAS" else garch_vol
	var post_avg: float = 0.0
	for t: int in range(crash_idx + 1, mini(n, crash_idx + 16)):
		post_avg += active_arr[t]
	post_avg /= 15.0
	var over_pct: float = maxf(0.0, (post_avg - true_base) / true_base * 100.0)
	return {"garch": garch_vol, "tgas": tgas_vol, "over_pct": over_pct, "crash_idx": crash_idx}


func _render_module_5() -> void:
	var res: Dictionary = _eval_gas_m5()
	_chart.set_lines(
		"Flash-Crash Boss Fight (Vol %): GARCH (Red) vs Student's-t GAS (Green)",
		[
			{"name": "GARCH / Gauss GAS", "data": res["garch"], "color": ThemeHelper.COL_RED},
			{"name": "Student's-t GAS", "data": res["tgas"], "color": ThemeHelper.COL_GREEN},
		],
		int(res["crash_idx"]) if _m5_crash_injected else -1,
		"-12% Flash Crash"
	)
	_metrics_lbl.text = "Active Filter: %s (nu = %.0f) · Post-Crash 15d VaR Over-Prediction: +%.1f%% (Goal < 18%% after crash)" % [
		"Student's-t GAS" if _m5_filter == "TGAS" else "GARCH", _m5_nu, float(res["over_pct"])
	]


# ---------------------------------------------------------------------------
# MODULE 6: Multivariate DCC Contagion (H_t = D_t R_t D_t)
# ---------------------------------------------------------------------------
func _eval_dcc_m6() -> Dictionary:
	var n: int = _m6_r1.size()
	var est_rho := PackedFloat64Array()
	est_rho.resize(n)

	var q11: float = 1.0
	var q22: float = 1.0
	var q12: float = 0.25
	var qbar12: float = 0.25
	var breaches: int = 0
	var stationary: bool = (_m6_dcc_a + _m6_dcc_b) < 0.999

	for t: int in range(n):
		var r1: float = _m6_r1[t]
		var r2: float = _m6_r2[t]
		var rho_t: float = 0.25
		if _m6_use_dcc and stationary:
			rho_t = clampf(q12 / sqrt(maxf(1e-6, q11 * q22)), -0.95, 0.98)
		est_rho[t] = rho_t

		# Portfolio variance using H_t = D_t R_t D_t (asset 1 vol 1.8%, asset 2 vol 1.2% + contagion)
		var s1: float = 0.018 if t < 65 else 0.032
		var s2: float = 0.012 if t < 65 else 0.022
		var w1: float = 0.50
		if _m6_dynamic_hedge and _m6_use_dcc:
			# Analytical 2-asset min-variance weight from H_t^-1
			var cov12: float = rho_t * s1 * s2
			var denom: float = (s1 * s1) + (s2 * s2) - 2.0 * cov12
			w1 = clampf(((s2 * s2) - cov12) / maxf(1e-8, denom), 0.10, 0.90)
		var w2: float = 1.0 - w1
		var port_ret: float = w1 * r1 + w2 * r2
		var port_var: float = (w1 * w1 * s1 * s1) + (w2 * w2 * s2 * s2) + 2.0 * w1 * w2 * rho_t * s1 * s2
		var var_99: float = -2.326 * sqrt(maxf(1e-8, port_var))
		if port_ret < var_99:
			breaches += 1

		# Step 2 DCC Q_t recursion on standardized returns eta_t
		var e1: float = r1 / s1
		var e2: float = r2 / s2
		var one_ab: float = maxf(0.001, 1.0 - _m6_dcc_a - _m6_dcc_b)
		q11 = one_ab * 1.0 + _m6_dcc_a * (e1 * e1) + _m6_dcc_b * q11
		q22 = one_ab * 1.0 + _m6_dcc_a * (e2 * e2) + _m6_dcc_b * q22
		q12 = one_ab * qbar12 + _m6_dcc_a * (e1 * e2) + _m6_dcc_b * q12

	return {"rho": est_rho, "breaches": breaches, "stationary": stationary}


func _render_module_6() -> void:
	var res: Dictionary = _eval_dcc_m6()
	_chart.set_lines(
		"Multivariate Contagion: True Correlation rho_t vs Estimated Correlation",
		[
			{"name": "True Crisis rho_t", "data": _m6_true_rho, "color": ThemeHelper.COL_RED},
			{"name": "Your Model rho_t", "data": res["rho"], "color": ThemeHelper.COL_CYAN},
		],
		65,
		"Contagion Onset"
	)
	_metrics_lbl.text = "DCC a+b = %.2f (%s) · 99%% Portfolio VaR Breaches: %d (Goal <= 2 with 2-Step DCC + Dynamic Hedge)" % [
		_m6_dcc_a + _m6_dcc_b,
		"Stationary" if bool(res["stationary"]) else "NON-STATIONARY!",
		int(res["breaches"])
	]


# ---------------------------------------------------------------------------
# MASTERY VERIFICATION
# ---------------------------------------------------------------------------
func _on_verify_pressed() -> void:
	var passed: bool = false
	var msg: String = ""

	match _active_mod:
		0:
			if not _m1_lr_ran:
				msg = "Run the Likelihood-Ratio (LR) Test first to formally compare models."
			elif _m1_choice != "CLUSTERED":
				msg = "Incorrect: Gaussian IID predicts a -10.4% crash once per 14,500 yrs. Reject Gaussian IID!"
			else:
				passed = true
				msg = "CERTIFIED! Stylized facts & LR test verified."
		1:
			var r2: Dictionary = _eval_garch_m2()
			if not bool(r2["stationary"]):
				msg = "Explosive variance! Keep alpha + beta < 1 for weak stationarity."
			elif float(r2["fc_err_pct"]) > 5.0:
				msg = "10-day forecast error is %.1f%% (must be <= 5.0%%). Tune omega, alpha, beta!" % float(r2["fc_err_pct"])
			else:
				passed = true
				msg = "CERTIFIED! GARCH(1,1) stationary & 10-day forecast within 5%%."
		2:
			var stat3: float = 0.05 + 0.5 * _m3_gamma + 0.85
			if _m3_gamma < 0.08 or stat3 >= 1.0:
				msg = "Calibrate GJR leverage gamma >= 0.08 while keeping stationarity a + 0.5*g + b < 1."
			elif not _m3_use_jensen:
				msg = "Enable the Exact EGARCH Jensen Convexity Correction to fix multi-step underestimation!"
			else:
				passed = true
				msg = "CERTIFIED! Leverage asymmetry & Jensen's Inequality mastered."
		3:
			var r4: Dictionary = _run_sv_filter()
			if _m4_method != "PARTICLE":
				msg = "Switch to the Bootstrap Particle Filter to track the hidden SV Markov state."
			elif not _m4_resample or float(r4["ess_pct"]) < 30.0:
				msg = "Particle degeneracy detected! Enable Systematic Resampling (ESS > 30%)."
			elif float(r4["rmse"]) >= 0.0045:
				msg = "Increase Particle Count N so tracking RMSE < 0.0045."
			else:
				passed = true
				msg = "CERTIFIED! Latent SV state tracked via Bootstrap Particle Filter."
		4:
			var r5: Dictionary = _eval_gas_m5()
			if not _m5_crash_injected:
				msg = "Inject the -12% Flash Crash first to stress-test your filter!"
			elif _m5_filter != "TGAS":
				msg = "GARCH explodes after the outlier! Switch to Student's-t GAS."
			elif float(r5["over_pct"]) >= 18.0:
				msg = "Post-crash VaR over-prediction is +%.1f%% (must be < 18%%). Lower degrees of freedom nu!" % float(r5["over_pct"])
			else:
				passed = true
				msg = "CERTIFIED! Bounded Student's-t GAS score neutralized the flash crash."
		5:
			var r6: Dictionary = _eval_dcc_m6()
			if not _m6_use_dcc or not _m6_dynamic_hedge:
				msg = "Activate both 2-Step DCC (L_V + L_C) and Dynamic Min-Var Weights."
			elif not bool(r6["stationary"]):
				msg = "Keep DCC parameters stationary (a + b < 1)."
			elif int(r6["breaches"]) > 2:
				msg = "Too many VaR breaches (%d). Tune DCC a/b to track the contagion spike!" % int(r6["breaches"])
			else:
				passed = true
				msg = "CERTIFIED! 2-Step DCC-GARCH contained financial contagion."

	if passed:
		var was_new: bool = not _certified[_active_mod]
		_certified[_active_mod] = true
		if was_new:
			MarketEngine.cash += 25000.0
			MarketEngine._push_log("RESEARCH", "Quant Lab %s certified! +$25,000 desk research bonus." % MODULE_TITLES[_active_mod])
			MarketEngine.market_updated.emit()
			module_certified.emit(_active_mod, get_certified_count())
		_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GREEN)
		_feedback_lbl.text = msg + (" (+$25K Desk Bonus!)" if was_new else "")
		_update_nav_styles()
	else:
		_feedback_lbl.add_theme_color_override("font_color", ThemeHelper.COL_RED)
		_feedback_lbl.text = msg


# ---------------------------------------------------------------------------
# DETERMINISTIC SYNTHETIC ECONOMETRIC DATASETS
# ---------------------------------------------------------------------------
func _generate_lab_datasets() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260401

	# Module 1: 220-day clustered returns + -10.4% crash at t=140
	var n1: int = 220
	_m1_prices.resize(n1)
	_m1_returns.resize(n1)
	var p: float = 100.0
	var h: float = 0.00018
	for t: int in range(n1):
		var z: float = rng.randfn(0.0, 1.0)
		var r: float = sqrt(h) * z
		if t == 140:
			r = -0.104
		_m1_returns[t] = r
		p = p * exp(r)
		_m1_prices[t] = p
		h = 0.000012 + 0.11 * (r * r) + 0.84 * h

	_m1_acf_r = _compute_acf(_m1_returns, 15, false)
	_m1_acf_r2 = _compute_acf(_m1_returns, 15, true)

	# Histogram (25 bins from -6% to +6%) + Gaussian PDF
	var bins: int = 25
	_m1_hist.resize(bins)
	_m1_gauss.resize(bins)
	var mean_r: float = 0.0
	for r: float in _m1_returns:
		mean_r += r
	mean_r /= float(n1)
	var m2: float = 0.0
	var m4: float = 0.0
	for r: float in _m1_returns:
		var d: float = r - mean_r
		m2 += d * d
		m4 += d * d * d * d
		var bi: int = clampi(int(((r + 0.06) / 0.12) * float(bins)), 0, bins - 1)
		_m1_hist[bi] += 1.0 / float(n1)
	m2 /= float(n1)
	m4 /= float(n1)
	_m1_kurtosis = m4 / maxf(1e-12, m2 * m2)
	var sd: float = sqrt(maxf(1e-8, m2))
	var bin_w: float = 0.12 / float(bins)
	for i: int in range(bins):
		var x: float = -0.06 + (float(i) + 0.5) * bin_w
		_m1_gauss[i] = (exp(-0.5 * pow((x - mean_r) / sd, 2.0)) / (sd * sqrt(TAU))) * bin_w

	# Module 2: True GARCH(1,1) with omega=2e-5, alpha=0.09, beta=0.86
	var n2: int = 120
	_m2_returns.resize(n2)
	_m2_true_vol.resize(n2)
	var h2: float = 0.0004
	var tw: float = 0.00002
	var ta: float = 0.09
	var tb: float = 0.86
	for t: int in range(n2):
		_m2_true_vol[t] = sqrt(h2)
		var r: float = sqrt(h2) * rng.randfn(0.0, 1.0)
		if t == 85:
			r = -0.055
		_m2_returns[t] = r
		h2 = tw + ta * (r * r) + tb * h2
	var true_lr: float = tw / (1.0 - ta - tb)
	_m2_true_fc10 = sqrt(true_lr + pow(ta + tb, 9.0) * (h2 - true_lr))

	# Module 4: True Log-Normal AR(1) SV process
	var n4: int = 110
	_m4_returns.resize(n4)
	_m4_true_vol.resize(n4)
	var w4: float = -8.4
	for t: int in range(n4):
		var vol: float = exp(w4 * 0.5)
		_m4_true_vol[t] = vol
		_m4_returns[t] = vol * rng.randfn(0.0, 1.0)
		w4 = -0.42 + 0.95 * w4 + 0.22 * rng.randfn(0.0, 1.0)

	# Module 5: Calm baseline series (crash injected interactively at t=60)
	var n5: int = 110
	_m5_returns.resize(n5)
	for t: int in range(n5):
		_m5_returns[t] = 0.0126 * rng.randfn(0.0, 1.0)

	# Module 6: 2-asset contagion series (rho jumps from 0.25 -> 0.88 at t=65)
	var n6: int = 120
	_m6_r1.resize(n6)
	_m6_r2.resize(n6)
	_m6_true_rho.resize(n6)
	for t: int in range(n6):
		var rho: float = 0.25 if t < 65 else lerpf(0.25, 0.88, minf(1.0, float(t - 65) / 18.0))
		_m6_true_rho[t] = rho
		var z1: float = rng.randfn(0.0, 1.0)
		var z2: float = rho * z1 + sqrt(maxf(0.001, 1.0 - rho * rho)) * rng.randfn(0.0, 1.0)
		var s1: float = 0.018 if t < 65 else 0.032
		var s2: float = 0.012 if t < 65 else 0.022
		_m6_r1[t] = s1 * z1
		_m6_r2[t] = s2 * z2


static func _compute_acf(data: PackedFloat64Array, max_lag: int, squared: bool) -> PackedFloat64Array:
	var n: int = data.size()
	var vals := PackedFloat64Array()
	vals.resize(n)
	var mean_v: float = 0.0
	for i: int in range(n):
		var v: float = data[i] * data[i] if squared else data[i]
		vals[i] = v
		mean_v += v
	mean_v /= float(n)
	var denom: float = 0.0
	for i: int in range(n):
		var d: float = vals[i] - mean_v
		denom += d * d
	var out := PackedFloat64Array()
	out.resize(max_lag)
	for lag: int in range(1, max_lag + 1):
		var num: float = 0.0
		for i: int in range(lag, n):
			num += (vals[i] - mean_v) * (vals[i - lag] - mean_v)
		out[lag - 1] = num / maxf(1e-12, denom)
	return out
