class_name MailView
extends HBoxContainer

## Mail.exe — Classic Office Email Client (Outlook Express / Windows 2000 style).
## Dr. Klaus Weber (MD, Head of Equity Finance & Quantitative Risk) sends progressive
## realistic corporate emails that teach both the Financial Econometrics curriculum
## (Modules 1-6) and desk operations (trading, Clearstream T+2 dossier, compliance).

signal jump_requested(target_tab: String, quant_module: int)
signal unread_changed(unread_count: int)

var _emails: Array[Dictionary] = []
var _selected_id: String = "welcome"

var _inbox_vb: VBoxContainer
var _inbox_buttons: Dictionary = {} # email_id -> Button
var _from_lbl: Label
var _subj_lbl: Label
var _date_lbl: Label
var _body_lbl: Label
var _action_btn: Button
var _status_lbl: Label
var _current_action_tab: String = ""
var _current_action_mod: int = -1


func _ready() -> void:
	_init_emails()
	_build_ui()
	_refresh_inbox()
	_select_email("welcome")


func get_unread_count() -> int:
	var n: int = 0
	for em: Dictionary in _emails:
		if bool(em["unlocked"]) and not bool(em["read"]):
			n += 1
	return n


func unlock_email(email_id: String) -> bool:
	for em: Dictionary in _emails:
		if String(em["id"]) == email_id and not bool(em["unlocked"]):
			em["unlocked"] = true
			em["date"] = MarketEngine.format_tick_time()
			_refresh_inbox()
			unread_changed.emit(get_unread_count())
			return true
	return false


func check_progress_triggers(certified_count: int) -> String:
	var newly_unlocked_subject: String = ""
	if certified_count >= 1 and unlock_email("mod2_garch"):
		newly_unlocked_subject = "Re: Volatility Forecasting Mandate (GARCH & Leverage)"
	if (not SettlementEngine.active_deals.is_empty() or SettlementEngine.deals_completed > 0 or certified_count >= 2) and unlock_email("compliance_note"):
		newly_unlocked_subject = "Private: Compliance Index & Zurich Custody Buffer"
	if certified_count >= 3 and unlock_email("mod4_advanced"):
		newly_unlocked_subject = "Senior Quant Track: SV Particle Filters, GAS & DCC"
	if certified_count >= 6 and unlock_email("promotion"):
		newly_unlocked_subject = "Congratulations: Senior Quantitative Strategist"
	return newly_unlocked_subject


func _init_emails() -> void:
	_emails = [
		{
			"id": "welcome",
			"from": "Dr. Klaus Weber <k.weber@rheinmain-capital.de>",
			"subject": "Welcome to Rhein-Main Capital — Desk Orientation",
			"date": "D1 Mon 09:00",
			"unlocked": true,
			"read": false,
			"action_label": "OPEN QUOTES.EXE (MARKET MONITOR)",
			"action_tab": "MARKETS",
			"action_mod": -1,
			"body":
				"Welcome aboard.\n\n" +
				"You are seated at Desk 14 in our Frankfurt Equity Finance & Quantitative Risk group. " +
				"Everything you need is right in front of you on your desk:\n\n" +
				"  • PC MONITOR — Live market quotes (Quotes.exe), order execution (OrderTicket.exe), " +
				"and our quantitative risk training suite (QuantLab.exe).\n" +
				"  • WOODEN IN-TRAY (right) — Physical corporate action & dividend settlement folders.\n" +
				"  • DESK PHONE (left) — Direct line to Risk, Compliance & Zurich Custody Ledger.\n" +
				"  • DESK CALENDAR (left) — Fast-forward to the next equity ex-dividend date.\n" +
				"  • COFFEE MUG & LAMP — Take a breather whenever you need.\n\n" +
				"Start by checking today's European equity quotes, then read my second email on our Risk Committee mandate.\n\n" +
				"— Klaus"
		},
		{
			"id": "mod1_facts",
			"from": "Dr. Klaus Weber <k.weber@rheinmain-capital.de>",
			"subject": "URGENT: Why Gaussian VaR Failed Yesterday (Module 1)",
			"date": "D1 Mon 09:05",
			"unlocked": true,
			"read": false,
			"action_label": "LAUNCH QUANTLAB.EXE — MODULE 1",
			"action_tab": "QUANTLAB",
			"action_mod": 0,
			"body":
				"Before I let you allocate serious desk capital, the Risk Committee requires all new analysts to " +
				"complete our 6-module Financial Econometrics certification in QuantLab.exe.\n\n" +
				"ASSIGNMENT 1 (Stylized Facts & LR Testing):\n" +
				"Open QuantLab.exe -> Module 1. Inspect the price path (non-stationary I(1)) vs. daily log-returns. " +
				"Notice how ACF(r_t) is near zero, yet ACF(r_t^2) shows strong VOLATILITY CLUSTERING.\n\n" +
				"Under a naive Gaussian model, a -10.4% daily drop happens once every 14,500 years — yet it just hit our sample.\n" +
				"1. Inspect the diagnostics & Histogram vs. Gaussian.\n" +
				"2. Run the Likelihood-Ratio Test: LR = 2*(log L_U - log L_R).\n" +
				"3. Reject Gaussian IID VaR and click Verify (+$25K desk research bonus).\n\n" +
				"— Klaus"
		},
		{
			"id": "dividend_desk",
			"from": "Dr. Klaus Weber <k.weber@rheinmain-capital.de>",
			"subject": "Q2 Dividend Season: Clearstream T+2 & §45a Vouchers",
			"date": "D1 Mon 09:15",
			"unlocked": true,
			"read": false,
			"action_label": "PULL PAPER DOSSIER FROM WOODEN IN-TRAY",
			"action_tab": "DESK",
			"action_mod": -1,
			"body":
				"A quick briefing on our Corporate Actions folder sitting in your wooden in-tray on the right.\n\n" +
				"European equities (DE 26.4%, CH 35%) deduct Withholding Tax (KapESt) on dividend ex-dates. " +
				"Our desk structures two hedged settlement cycles before an issuer's ex-date:\n\n" +
				"  1. GMSLA Share Loan (Treaty) — Standard cross-border stock loan over record date. Clean, low review footprint.\n" +
				"  2. Short-Delivery T+2 (Omnibus) — Cum-dividend short sale settled T+2 ex-dividend through Clearstream omnibus " +
				"sub-custody. Produces separate §45a EStG tax vouchers with substantially higher credit yield.\n\n" +
				"HOW TO PROCESS A FOLDER:\n" +
				"  Step 1: Pick an upcoming issuer in Form 1 before Ex hits 0h.\n" +
				"  Step 2: Choose structure & collateral in Form 2, then HOLD to stamp & book.\n" +
				"  Step 3: Advance time (20x or click Desk Calendar) past Ex-Date + 48h T+2 settlement.\n" +
				"  Step 4: When your in-tray glows gold, open Form 3 and file the §45a voucher.\n\n" +
				"— Klaus"
		},
		{
			"id": "mod2_garch",
			"from": "Dr. Klaus Weber <k.weber@rheinmain-capital.de>",
			"subject": "Re: Volatility Forecasting Mandate (GARCH & Leverage)",
			"date": "Locked",
			"unlocked": false,
			"read": false,
			"action_label": "LAUNCH QUANTLAB.EXE — MODULE 2",
			"action_tab": "QUANTLAB",
			"action_mod": 1,
			"body":
				"Good work on Module 1. Now let's model conditional variance properly.\n\n" +
				"ASSIGNMENT 2 (GARCH(1,1) Tuner):\n" +
				"In sigma_t^2 = omega + alpha*r_{t-1}^2 + beta*sigma_{t-1}^2, keep persistence (alpha + beta < 1) " +
				"so variance mean-reverts to sigma^2 = omega / (1 - alpha - beta) rather than exploding. " +
				"Tune the sliders until your 10-day forecast error is <= 5%.\n\n" +
				"ASSIGNMENT 3 (Leverage Effect & EGARCH Jensen Trap):\n" +
				"Equity sell-offs (-4% bad news) spike volatility far more than +4% rallies. Calibrate GJR-GARCH gamma >= 0.08 " +
				"on the News Impact Curve, and enable the Exact EGARCH Jensen Convexity Correction so multi-step forecasts " +
				"don't systematically underestimate tail risk.\n\n" +
				"— Klaus"
		},
		{
			"id": "compliance_note",
			"from": "Dr. Klaus Weber <k.weber@rheinmain-capital.de>",
			"subject": "Private: Compliance Index & Zurich Custody Buffer",
			"date": "Locked",
			"unlocked": false,
			"read": false,
			"action_label": "PICK UP DESK PHONE (RISK LEDGER)",
			"action_tab": "PORTFOLIO",
			"action_mod": -1,
			"body":
				"Strictly between us — keep an eye on the COMP % readout in the top bar.\n\n" +
				"Heavy §45a omnibus voucher filings attract BZSt review. If COMP hits 100%, domestic Frankfurt clearing " +
				"accounts will be frozen under a formal audit notice.\n\n" +
				"Two institutional safeguards every senior desk maintains:\n" +
				"  • Form 4 (In-Tray Dossier): Retain External Tax Counsel (lowers review impact), expand your LU/CH " +
				"Sub-Custodian Network (higher clearing capacity), and retain Brussels Regulatory Affairs (gradual COMP decay).\n" +
				"  • Desk Phone (Left): Wire a portion of desk profits into our Zurich / Luxembourg Custody Reserve so " +
				"capital remains ring-fenced if domestic accounts are ever restricted.\n\n" +
				"— Klaus"
		},
		{
			"id": "mod4_advanced",
			"from": "Dr. Klaus Weber <k.weber@rheinmain-capital.de>",
			"subject": "Senior Quant Track: SV Particle Filters, GAS & DCC",
			"date": "Locked",
			"unlocked": false,
			"read": false,
			"action_label": "LAUNCH QUANTLAB.EXE — MODULE 4",
			"action_tab": "QUANTLAB",
			"action_mod": 3,
			"body":
				"You're ready for our three senior quantitative risk modules in QuantLab.exe:\n\n" +
				"  • MODULE 4 (Stochastic Volatility): Volatility is a hidden Markov state with 2 error shocks. " +
				"Use the Bootstrap Particle Filter with Systematic Resampling ON (try toggling it OFF to see particle degeneracy!).\n" +
				"  • MODULE 5 (GAS Outlier Shield): Inject the -12% Flash Crash. Standard GARCH (= Gaussian GAS) explodes " +
				"quadratically for weeks. Switch to bounded Student's-t GAS and lower nu to shield desk VaR.\n" +
				"  • MODULE 6 (Multivariate DCC Contagion): During crises, correlations surge toward 0.90. " +
				"Activate 2-Step DCC (L_V + L_C) with stationary a + b < 1 and Dynamic Min-Var Weights.\n\n" +
				"— Klaus"
		},
		{
			"id": "promotion",
			"from": "Dr. Klaus Weber <k.weber@rheinmain-capital.de>",
			"subject": "Congratulations: Senior Quantitative Strategist",
			"date": "Locked",
			"unlocked": false,
			"read": false,
			"action_label": "OPEN QUOTES.EXE",
			"action_tab": "MARKETS",
			"action_mod": -1,
			"body":
				"Outstanding work — all 6 Financial Econometrics modules are now certified on your desk record.\n\n" +
				"You've mastered stylized facts, GARCH(1,1) forecasting, asymmetric GJR/EGARCH & Jensen's Inequality, " +
				"latent Stochastic Volatility particle filtering, bounded Student's-t GAS score updates, and 2-step " +
				"multivariate DCC contagion hedging.\n\n" +
				"The Frankfurt desk is yours to run. Keep your VaR tight, watch the dividend calendar, and don't let " +
				"the BZSt catch you off guard.\n\n" +
				"— Dr. Klaus Weber, Managing Director"
		},
	]


func _build_ui() -> void:
	add_theme_constant_override("separation", 6)

	# Left pane: Inbox message list (classic Outlook Express white list)
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(235.0, 0.0)
	left_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color("f4f3ee"), ThemeHelper.COL_PC_DARK, 0, 1, 4))
	add_child(left_panel)

	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 4)
	left_panel.add_child(left_vb)

	var inbox_hdr := Label.new()
	inbox_hdr.text = "INBOX — k.weber@rheinmain-capital.de"
	inbox_hdr.add_theme_font_size_override("font_size", 10)
	inbox_hdr.add_theme_color_override("font_color", ThemeHelper.COL_PC_TITLE)
	left_vb.add_child(inbox_hdr)

	var scroll_in := ScrollContainer.new()
	scroll_in.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_in.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_vb.add_child(scroll_in)

	_inbox_vb = VBoxContainer.new()
	_inbox_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inbox_vb.add_theme_constant_override("separation", 3)
	scroll_in.add_child(_inbox_vb)

	# Right pane: Reading pane
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel_style(Color("fbfaf6"), ThemeHelper.COL_PC_DARK, 0, 1, 10))
	add_child(right_panel)

	var right_vb := VBoxContainer.new()
	right_vb.add_theme_constant_override("separation", 6)
	right_panel.add_child(right_vb)

	_subj_lbl = Label.new()
	_subj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subj_lbl.add_theme_font_size_override("font_size", 13)
	_subj_lbl.add_theme_color_override("font_color", ThemeHelper.COL_PC_TITLE)
	right_vb.add_child(_subj_lbl)

	var meta_hb := HBoxContainer.new()
	right_vb.add_child(meta_hb)

	_from_lbl = Label.new()
	_from_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_from_lbl.add_theme_font_size_override("font_size", 10)
	_from_lbl.add_theme_color_override("font_color", ThemeHelper.COL_INK_MUTED)
	meta_hb.add_child(_from_lbl)

	_date_lbl = Label.new()
	_date_lbl.add_theme_font_size_override("font_size", 10)
	_date_lbl.add_theme_color_override("font_color", ThemeHelper.COL_INK_MUTED)
	meta_hb.add_child(_date_lbl)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.color = ThemeHelper.COL_PAPER_LINE
	right_vb.add_child(sep)

	var body_scroll := ScrollContainer.new()
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_vb.add_child(body_scroll)

	_body_lbl = Label.new()
	_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.add_theme_font_size_override("font_size", 11)
	_body_lbl.add_theme_color_override("font_color", ThemeHelper.COL_INK)
	body_scroll.add_child(_body_lbl)

	var foot_hb := HBoxContainer.new()
	foot_hb.add_theme_constant_override("separation", 8)
	right_vb.add_child(foot_hb)

	_action_btn = Button.new()
	_action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_btn.custom_minimum_size = Vector2(0.0, 32.0)
	_action_btn.add_theme_font_size_override("font_size", 10)
	ThemeHelper.style_button(_action_btn, ThemeHelper.COL_PC_TITLE, ThemeHelper.COL_PC_DARK, Color.WHITE)
	_action_btn.pressed.connect(func() -> void:
		if _current_action_tab != "":
			jump_requested.emit(_current_action_tab, _current_action_mod)
	)
	foot_hb.add_child(_action_btn)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 10)
	_status_lbl.add_theme_color_override("font_color", ThemeHelper.COL_INK_MUTED)
	foot_hb.add_child(_status_lbl)


func _refresh_inbox() -> void:
	for c: Node in _inbox_vb.get_children():
		c.queue_free()
	_inbox_buttons.clear()

	for em: Dictionary in _emails:
		if not bool(em["unlocked"]):
			continue
		var eid: String = String(em["id"])
		var unread: bool = not bool(em["read"])
		var active: bool = (eid == _selected_id)

		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, 44.0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 10)
		var prefix: String = "[NEW] " if unread else ""
		b.text = "%s%s\n%s" % [prefix, String(em["subject"]), String(em["date"])]
		var bg: Color = Color("dce7f5") if active else (Color("ffffff") if unread else Color("eceae2"))
		var bd: Color = ThemeHelper.COL_PC_TITLE if active else ThemeHelper.COL_PAPER_LINE
		ThemeHelper.style_button(b, bg, bd, ThemeHelper.COL_INK)
		b.pressed.connect(func() -> void: _select_email(eid))
		_inbox_vb.add_child(b)
		_inbox_buttons[eid] = b


func _select_email(email_id: String) -> void:
	for em: Dictionary in _emails:
		if String(em["id"]) == email_id and bool(em["unlocked"]):
			_selected_id = email_id
			var was_unread: bool = not bool(em["read"])
			em["read"] = true
			_subj_lbl.text = String(em["subject"])
			_from_lbl.text = "From: %s" % String(em["from"])
			_date_lbl.text = String(em["date"])
			_body_lbl.text = String(em["body"])
			_current_action_tab = String(em["action_tab"])
			_current_action_mod = int(em["action_mod"])
			_action_btn.text = String(em["action_label"])
			_status_lbl.text = "Unread: %d" % get_unread_count()
			_refresh_inbox()
			if was_unread:
				unread_changed.emit(get_unread_count())
			return
