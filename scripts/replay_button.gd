class_name ReplayButton
extends Button
## A small star inside a turning arrow, drawn like the speaker next to it. It plays the
## turn of the year once more. It is bright until it is pressed, and again when it next
## appears.

const BRIGHT_COLOR := Color(0.85, 0.85, 0.9)

var _bright := true


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Näytä vuodenvaihde uudestaan"
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	pressed.connect(_set_bright.bind(false))
	visibility_changed.connect(func() -> void:
		if not visible:
			_set_bright(true))


func _set_bright(bright: bool) -> void:
	_bright = bright
	queue_redraw()


func _draw() -> void:
	const RADIUS := 12.0
	const ARROW_ANGLE := -0.5
	var color := SpeakerButton.HOVER_COLOR if is_hovered() else SpeakerButton.COLOR
	if _bright:
		color = Color.WHITE if is_hovered() else BRIGHT_COLOR
	var unit := minf(size.x, size.y) / 40.0
	var c := size * 0.5
	var width := 2.0 * unit
	draw_arc(c, RADIUS * unit, ARROW_ANGLE - TAU * 0.84, ARROW_ANGLE, 32, color, width, true)
	# The arrow points clockwise, along the circle.
	var out := Vector2.from_angle(ARROW_ANGLE) * unit
	var ahead := out.orthogonal() * -1.0
	var tip := c + out * RADIUS
	draw_colored_polygon(PackedVector2Array([tip - out * 4.5, tip + out * 4.5, tip + ahead * 6.5]), color)
	for i in 8:
		var ray := Vector2.from_angle(TAU * i / 8.0) * unit
		draw_line(c + ray * 2.0, c + ray * (6.5 if i % 2 == 0 else 5.0), color, 1.6 * unit, true)
