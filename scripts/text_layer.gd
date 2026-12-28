class_name TextLayer
extends Node2D
## Draws the message centred, wrapped and as large as fits, and on its own page the
## logo below it.

const MEASURE_SIZE := 100
# White, so that it takes the color of the letters.
const LOGO := preload("res://images/logo.svg")
# The largest size of the logo and the gap above it, as parts of the screen.
const LOGO_AREA := Vector2(0.5, 0.2)
const LOGO_GAP := 0.02
# How much of the height the text may fill, alone and together with the logo.
const TEXT_HEIGHT := 0.56
const TOTAL_HEIGHT := 0.72

var color := Color.BLACK
var font: Font
var lines := PackedStringArray()
var font_size := 1
## The text and the logo together.
var bounds := Rect2()
## Whether the logo is shown below a text.
var with_logo := false
## Empty when the logo is not shown.
var logo_rect := Rect2()
var _area := Vector2.ONE


func fit(message: String, area: Vector2) -> void:
	_area = area
	var logo := Vector2.ZERO
	var gap := 0.0
	if with_logo and not message.is_empty():
		# The logo is drawn smaller than its picture.
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var picture := LOGO.get_size()
		var most := area * LOGO_AREA
		logo = picture * minf(most.x / picture.x, most.y / picture.y)
		gap = area.y * LOGO_GAP
	var box := area * Vector2(0.86, TEXT_HEIGHT)
	box.y = minf(box.y, area.y * TOTAL_HEIGHT - logo.y - gap)
	var low := 8
	var high := maxi(9, int(minf(area.y * 0.32, area.x * 0.3)))
	# Largest size whose wrapped lines still fit the box.
	while low < high:
		var middle := (low + high + 1) >> 1
		var size := _block_size(_wrap(message, box.x, middle), middle)
		if size.x <= box.x and size.y <= box.y:
			low = middle
		else:
			high = middle - 1
	font_size = low
	lines = _wrap(message, box.x, font_size)
	var block := _block_size(lines, font_size)
	var total := Vector2(maxf(block.x, logo.x), block.y + gap + logo.y)
	bounds = Rect2((area - total) * 0.5, total)
	logo_rect = Rect2(Vector2((area.x - logo.x) * 0.5, bounds.end.y - logo.y), logo)
	queue_redraw()


func _draw() -> void:
	var y := bounds.position.y + font.get_ascent(font_size)
	for line in lines:
		var x := (_area.x - _width(line, font_size)) * 0.5
		draw_string(font, Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		y += font.get_height(font_size)
	if logo_rect.has_area():
		draw_texture_rect(LOGO, logo_rect, false, color)


func _width(line: String, size: int) -> float:
	return font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_SIZE).x * size / MEASURE_SIZE


func _block_size(wrapped: PackedStringArray, size: int) -> Vector2:
	var width := 0.0
	for line in wrapped:
		width = maxf(width, _width(line, size))
	return Vector2(width, font.get_height(MEASURE_SIZE) * size / MEASURE_SIZE * wrapped.size())


func _wrap(message: String, width: float, size: int) -> PackedStringArray:
	var result := PackedStringArray()
	for paragraph in message.split("\n"):
		var line := ""
		for word in paragraph.split(" ", false):
			var candidate := word if line.is_empty() else line + " " + word
			if not line.is_empty() and _width(candidate, size) > width:
				result.append(line)
				line = word
			else:
				line = candidate
		result.append(line)
	return result
