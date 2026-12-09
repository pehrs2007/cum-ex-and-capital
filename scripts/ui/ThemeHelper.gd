class_name ThemeHelper
extends RefCounted

## Diegetic color palettes & cached StyleBoxFlat builders:
## - Classic Institutional PC Terminal (Windows 2000/XP chrome + dark CRT workspace)
## - Physical Manila Folder & Cream Bond Paper Dossier (Corporate Actions)
## - Printed Risk & Compliance Ledger + Office Phone Bezel (Book & Risk)

# Dark PC Terminal palette
const COL_BG: Color = Color(0.075, 0.086, 0.102, 1.0)
const COL_SURFACE: Color = Color(0.106, 0.122, 0.145, 1.0)
const COL_SURFACE_ALT: Color = Color(0.141, 0.161, 0.192, 1.0)
const COL_BORDER: Color = Color(0.243, 0.278, 0.329, 1.0)
const COL_TEXT: Color = Color(0.878, 0.898, 0.918, 1.0)
const COL_MUTED: Color = Color(0.541, 0.588, 0.643, 1.0)
const COL_GREEN: Color = Color(0.220, 0.788, 0.463, 1.0)
const COL_RED: Color = Color(0.878, 0.329, 0.349, 1.0)
const COL_GOLD: Color = Color(0.898, 0.663, 0.231, 1.0)
const COL_CYAN: Color = Color(0.329, 0.682, 0.824, 1.0)
const COL_PURPLE: Color = Color(0.588, 0.510, 0.788, 1.0)

# Classic Office PC OS Chrome palette (Windows 2000 / XP Classic)
const COL_PC_CHROME: Color = Color(0.831, 0.816, 0.784, 1.0)     # #D4D0C8
const COL_PC_TITLE: Color = Color(0.102, 0.267, 0.545, 1.0)      # #1A448B Classic Navy Titlebar
const COL_PC_DARK: Color = Color(0.35, 0.35, 0.35, 1.0)
const COL_PC_LIGHT: Color = Color(0.96, 0.96, 0.95, 1.0)

# Physical Paper & Manila Folder palette
const COL_MANILA: Color = Color(0.847, 0.725, 0.482, 1.0)        # #D8B97B Manila Folder
const COL_MANILA_EDGE: Color = Color(0.545, 0.435, 0.247, 1.0)   # #8B6F3F
const COL_PAPER: Color = Color(0.957, 0.937, 0.882, 1.0)         # #F4EFE1 Cream Bond Paper
const COL_PAPER_ALT: Color = Color(0.914, 0.886, 0.816, 1.0)     # #E9E2D0 Ruled Section
const COL_PAPER_LINE: Color = Color(0.745, 0.698, 0.592, 1.0)    # #BEB297 Paper Rule
const COL_INK: Color = Color(0.125, 0.137, 0.165, 1.0)           # #20232A Charcoal Typewriter Ink
const COL_INK_MUTED: Color = Color(0.380, 0.365, 0.325, 1.0)     # #615D53 Faded Ink
const COL_STAMP_NAVY: Color = Color(0.145, 0.263, 0.451, 1.0)    # #254373 Blue Ink Stamp
const COL_STAMP_GREEN: Color = Color(0.133, 0.431, 0.247, 1.0)   # #226E3F Green Ink Stamp
const COL_STAMP_RED: Color = Color(0.647, 0.180, 0.176, 1.0)     # #A52E2D Red Ink Stamp

# Office Desk Phone & Printed Ledger palette
const COL_PHONE_BODY: Color = Color(0.247, 0.275, 0.314, 1.0)    # #3F4650 Grey Desk Phone
const COL_PHONE_LCD: Color = Color(0.569, 0.643, 0.561, 1.0)     # #91A48F Backlit Monochrome LCD
const COL_LEDGER_BG: Color = Color(0.933, 0.922, 0.886, 1.0)     # #EEEBE2 Ledger Sheet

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
	sb.set_corner_radius_all(0)
	sb.anti_aliasing = false
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	_style_cache[key] = sb
	return sb


static func make_bevel_style(
	bg: Color = COL_PC_CHROME,
	pad: int = 4,
	sunken: bool = false
) -> StyleBoxFlat:
	var key: String = "bevel|%d|%d|%s" % [bg.to_rgba32(), pad, str(sunken)]
	if _style_cache.has(key):
		return _style_cache[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.anti_aliasing = false
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = COL_PC_DARK if sunken else COL_PC_LIGHT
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
	var hover := make_panel_style(bg.lightened(0.06), border.lightened(0.12), radius, 1, 6)
	var pressed := make_panel_style(bg.darkened(0.08), border, radius, 1, 6)
	var disabled := make_panel_style(bg.darkened(0.12), border.darkened(0.2), radius, 1, 6)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", text_col.lerp(bg, 0.45))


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
