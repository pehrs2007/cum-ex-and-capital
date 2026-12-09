class_name ThemeHelper
extends RefCounted

## Institutional CRT workstation & pixel-art office color palette with cached StyleBoxFlat builders.

const COL_BG: Color = Color(0.075, 0.086, 0.102, 1.0)        # #13161A Dark CRT Slate
const COL_SURFACE: Color = Color(0.106, 0.122, 0.145, 1.0)   # #1B1F25 Terminal Panel
const COL_SURFACE_ALT: Color = Color(0.141, 0.161, 0.192, 1.0)
const COL_BORDER: Color = Color(0.243, 0.278, 0.329, 1.0)    # #3E4754 Crisp Pixel Border
const COL_TEXT: Color = Color(0.878, 0.898, 0.918, 1.0)      # #E0E5EA Office Paper White
const COL_MUTED: Color = Color(0.541, 0.588, 0.643, 1.0)     # #8A96A4 Muted Steel
const COL_GREEN: Color = Color(0.220, 0.788, 0.463, 1.0)     # #38C976 Phosphor Green
const COL_RED: Color = Color(0.878, 0.329, 0.349, 1.0)       # #E05459 Terminal Red
const COL_GOLD: Color = Color(0.898, 0.663, 0.231, 1.0)      # #E5A93B Bloomberg Amber
const COL_CYAN: Color = Color(0.329, 0.682, 0.824, 1.0)      # #54AED2 Institutional Blue
const COL_PURPLE: Color = Color(0.588, 0.510, 0.788, 1.0)    # #9682C9 Digital Asset Slate

static var _style_cache: Dictionary = {}


static func make_panel_style(
	bg: Color = COL_SURFACE,
	border: Color = COL_BORDER,
	radius: int = 0,
	border_width: int = 1,
	pad: int = 8
) -> StyleBoxFlat:
	var key: String = "%d|%d|%d|%d|%d" % [bg.to_rgba32(), border.to_rgba32(), radius, border_width, pad]
	if _style_cache.has(key):
		return _style_cache[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(0) # Crisp pixel-art square edges
	sb.anti_aliasing = false
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	_style_cache[key] = sb
	return sb


static func style_button(
	btn: Button,
	bg: Color = COL_SURFACE_ALT,
	border: Color = COL_BORDER,
	text_col: Color = COL_TEXT,
	radius: int = 0
) -> void:
	var normal := make_panel_style(bg, border, radius, 1, 6)
	var hover := make_panel_style(bg.lightened(0.08), border.lightened(0.15), radius, 1, 6)
	var pressed := make_panel_style(bg.darkened(0.12), border, radius, 1, 6)
	var disabled := make_panel_style(COL_SURFACE.darkened(0.15), COL_BORDER.darkened(0.3), radius, 1, 6)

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
