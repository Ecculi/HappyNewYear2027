class_name LettersButton
extends Button
## A letter with an arrow below it, drawn like the speaker next to it. It drops the
## letters of the message off the screen, and brings them back.

var dropped := false:
	set(value):
		if value == dropped and tooltip_text:
			return
		dropped = value
		tooltip_text = "Näytä teksti" if value else "Pudota teksti pois"
		queue_redraw()


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	dropped = dropped
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var color := SpeakerButton.HOVER_COLOR if is_hovered() else SpeakerButton.COLOR
	var unit := minf(size.x, size.y) / 40.0
	var c := size * 0.5
	var width := 2.4 * unit
	draw_line(c + Vector2(-8.0, -11.0) * unit, c + Vector2(8.0, -11.0) * unit, color, width, true)
	draw_line(c + Vector2(0.0, -11.0) * unit, c + Vector2(0.0, 2.0) * unit, color, width, true)
	# Down while the text is there, up when it can come back.
	var tip := 5.0 if dropped else 11.0
	var base := 11.0 if dropped else 5.0
	draw_polyline(PackedVector2Array([c + Vector2(-6.0, base) * unit, c + Vector2(0.0, tip) * unit,
			c + Vector2(6.0, base) * unit]), color, width, true)
