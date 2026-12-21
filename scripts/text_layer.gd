class_name TextLayer
extends Node2D
## Draws the message centred, wrapped and as large as fits.

const MEASURE_SIZE := 100

var color := Color.BLACK
var font: Font
var lines := PackedStringArray()
var font_size := 1
var bounds := Rect2()
var _area := Vector2.ONE


func fit(message: String, area: Vector2) -> void:
	_area = area
	var box := area * Vector2(0.86, 0.56)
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
	bounds = Rect2((area - block) * 0.5, block)
	queue_redraw()


func _draw() -> void:
	var y := bounds.position.y + font.get_ascent(font_size)
	for line in lines:
		var x := (_area.x - _width(line, font_size)) * 0.5
		draw_string(font, Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		y += font.get_height(font_size)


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
