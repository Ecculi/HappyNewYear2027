class_name ShowProgress
extends Control
## A thin golden line at the bottom of the screen that fills up during the program of the
## new year, and the time that is left. When the screen is left alone, the time goes away
## and the line dims.

const THICKNESS := 3.0
const DIM := 0.3
const FONT_SIZE := 14
const MARGIN := Vector2(12.0, 12.0)

var seconds_left := 0.0:
	set(value):
		seconds_left = value
		queue_redraw()
## From 0, dimmed, to 1.
var brightness := 1.0:
	set(value):
		brightness = value
		queue_redraw()


static func clock_text(seconds: float) -> String:
	var whole := ceili(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]


func _draw() -> void:
	var part := clampf(1.0 - seconds_left / (Midnight.END - Midnight.BEGIN), 0.0, 1.0)
	var top := size.y - THICKNESS
	draw_rect(Rect2(0.0, top, size.x, THICKNESS), Color(1.0, 1.0, 1.0, 0.12 * brightness))
	draw_rect(Rect2(0.0, top, size.x * part, THICKNESS), Color(Fireworks.GOLD, lerpf(DIM, 1.0, brightness)))
	if brightness > 0.0:
		draw_string(get_theme_default_font(), Vector2(MARGIN.x, size.y - MARGIN.y), clock_text(seconds_left),
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(0.8, 0.8, 0.85, brightness))
