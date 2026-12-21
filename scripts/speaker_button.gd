class_name SpeakerButton
extends Button
## A small, nearly black speaker that turns the sounds off and on. Waves come out of
## it while the sounds are on, a cross while they are off.

const COLOR := Color(0.13, 0.13, 0.15)
const HOVER_COLOR := Color(0.24, 0.24, 0.28)

var muted := false:
	set(value):
		muted = value
		tooltip_text = "Äänet päälle" if value else "Äänet pois"
		queue_redraw()


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	muted = muted
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var color := HOVER_COLOR if is_hovered() else COLOR
	var unit := minf(size.x, size.y) / 40.0
	var c := size * 0.5 + Vector2(-5.0, 0.0) * unit
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-8.0, -4.0) * unit, c + Vector2(-3.0, -4.0) * unit, c + Vector2(4.0, -10.0) * unit,
		c + Vector2(4.0, 10.0) * unit, c + Vector2(-3.0, 4.0) * unit, c + Vector2(-8.0, 4.0) * unit,
	]), color)
	var width := 2.0 * unit
	if muted:
		var x := c + Vector2(12.0, 0.0) * unit
		draw_line(x + Vector2(-4.0, -4.0) * unit, x + Vector2(4.0, 4.0) * unit, color, width, true)
		draw_line(x + Vector2(-4.0, 4.0) * unit, x + Vector2(4.0, -4.0) * unit, color, width, true)
	else:
		for radius: float in [8.0, 13.0]:
			draw_arc(c + Vector2(1.0, 0.0) * unit, radius * unit, -0.8, 0.8, 12, color, width, true)
