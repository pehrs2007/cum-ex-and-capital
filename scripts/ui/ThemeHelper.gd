class_name ThemeHelper
extends RefCounted

## Institutional dark-terminal fintech color palette and StyleBoxFlat builders.

const COL_BG: Color = Color(0.043, 0.059, 0.090, 1.0)       # #0B0F17
const COL_SURFACE: Color = Color(0.075, 0.102, 0.149, 1.0)  # #131A26
const COL_SURFACE_ALT: Color = Color(0.098, 0.133, 0.196, 1.0)
const COL_BORDER: Color = Color(0.145, 0.200, 0.294, 1.0)   # #25334B
const COL_TEXT: Color = Color(0.929, 0.949, 0.976, 1.0)     # #EDF2F9
const COL_MUTED: Color = Color(0.561, 0.635, 0.741, 1.0)    # #8FA2BD
const COL_GREEN: Color = Color(0.000, 0.839, 0.561, 1.0)    # #00D68F
const COL_RED: Color = Color(1.000, 0.302, 0.416, 1.0)      # #FF4D6A
const COL_GOLD: Color = Color(0.961, 0.690, 0.255, 1.0)     # #F5B041
const COL_CYAN: Color = Color(0.220, 0.741, 0.973, 1.0)     # #38BDF8
const COL_PURPLE: Color = Color(0.655, 0.455, 0.980, 1.0)   # #A774FA


static func make_panel_style(
	bg: Color = COL_SURFACE,
	border: Color = COL_BORDER,
	radius: int = 10,
	border_width: int = 1,
	pad: int = 10
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


static func style_button(
	btn: Button,
	bg: Color = COL_SURFACE_ALT,
	border: Color = COL_BORDER,
	text_col: Color = COL_TEXT,
	radius: int = 8
) -> void:
	var normal := make_panel_style(bg, border, radius, 1, 8)
	var hover := make_panel_style(bg.lightened(0.08), border.lightened(0.15), radius, 1, 8)
	var pressed := make_panel_style(bg.darkened(0.12), border, radius, 1, 8)
	var disabled := make_panel_style(COL_SURFACE.darkened(0.15), COL_BORDER.darkened(0.3), radius, 1, 8)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", COL_MUTED)


static func format_usd(val: float) -> String:
	var sign_str: String = "-" if val < 0.0 else ""
	var abs_v: float = absf(val)
	if abs_v >= 1000000000.0:
		return "%s$%.2fB" % [sign_str, abs_v / 1000000000.0]
	if abs_v >= 1000000.0:
		return "%s$%.2fM" % [sign_str, abs_v / 1000000.0]
	if abs_v >= 10000.0:
		return "%s$%.1fK" % [sign_str, abs_v / 1000.0]
	return "%s$%.2f" % [sign_str, abs_v]


static func format_price(p: float) -> String:
	if p >= 1000.0:
		return "$%.2f" % p
	if p >= 1.0:
		return "$%.2f" % p
	return "$%.4f" % p
