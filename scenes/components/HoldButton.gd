class_name HoldButton
extends Control

## Hold-to-Execute confirmation button supporting both dark PC terminal mode
## and diegetic paper rubber-stamp mode.

signal confirmed()

@export var label_text: String = "HOLD TO EXECUTE"
@export var accent_color: Color = ThemeHelper.COL_GREEN
@export var paper_mode: bool = false
@export var hold_duration: float = 0.50
@export var disabled: bool = false

var _is_holding: bool = false
var _hold_elapsed: float = 0.0
var _fired_this_press: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(180.0, 42.0)


func set_button_style(text: String, color: Color) -> void:
	label_text = text
	accent_color = color
	queue_redraw()


func _process(delta: float) -> void:
	if _is_holding and not disabled and not _fired_this_press:
		_hold_elapsed += delta
		if _hold_elapsed >= hold_duration:
			_hold_elapsed = hold_duration
			_fired_this_press = true
			_is_holding = false
			confirmed.emit()
		queue_redraw()
	elif _hold_elapsed > 0.0 and not _is_holding:
		_hold_elapsed = maxf(0.0, _hold_elapsed - delta * 4.0)
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_holding = true
				_fired_this_press = false
				_hold_elapsed = 0.0
				queue_redraw()
			else:
				_is_holding = false
				queue_redraw()
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			_is_holding = true
			_fired_this_press = false
			_hold_elapsed = 0.0
			queue_redraw()
		else:
			_is_holding = false
			queue_redraw()


func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	var bg_col: Color
	var border_col: Color
	var text_col: Color

	if paper_mode:
		bg_col = ThemeHelper.COL_PAPER_ALT if not disabled else ThemeHelper.COL_PAPER
		border_col = accent_color if not disabled else ThemeHelper.COL_PAPER_LINE
		text_col = accent_color if not disabled else ThemeHelper.COL_INK_MUTED
	else:
		bg_col = ThemeHelper.COL_SURFACE_ALT if not disabled else ThemeHelper.COL_SURFACE.darkened(0.2)
		border_col = accent_color if not disabled else ThemeHelper.COL_BORDER
		text_col = ThemeHelper.COL_TEXT if not disabled else ThemeHelper.COL_MUTED

	draw_rect(rect, bg_col, true)
	var ratio: float = clampf(_hold_elapsed / maxf(0.05, hold_duration), 0.0, 1.0)
	if ratio > 0.0:
		var fill_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(size.x * ratio, size.y))
		draw_rect(fill_rect, Color(accent_color.r, accent_color.g, accent_color.b, 0.28 if paper_mode else 0.45), true)

	draw_rect(rect, border_col, false, 2.0)
	if paper_mode:
		# Inner rubber-stamp double border
		draw_rect(Rect2(Vector2(3.0, 3.0), size - Vector2(6.0, 6.0)), Color(border_col.r, border_col.g, border_col.b, 0.45), false, 1.0)

	var font: Font = ThemeDB.fallback_font
	var font_size: int = 12
	var display_text: String = label_text if not _is_holding else ("STAMPING... %.0f%%" % (ratio * 100.0) if paper_mode else "HOLDING... %.0f%%" % (ratio * 100.0))
	var text_sz: Vector2 = font.get_string_size(display_text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	var pos: Vector2 = Vector2((size.x - text_sz.x) * 0.5, (size.y + text_sz.y * 0.55) * 0.5)
	draw_string(font, pos, display_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_col)
