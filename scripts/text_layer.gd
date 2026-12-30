class_name TextLayer
extends Node2D
## Draws the message centred, wrapped and as large as fits, and on its own page the
## logo below it. The letters can also fall off the screen one by one.

## The letter that filled this part of the screen has come loose.
signal letter_dropped(rect: Rect2)
signal all_dropped

const MEASURE_SIZE := 100
# White, so that it takes the color of the letters.
const LOGO := preload("res://images/logo.svg")
# The largest size of the logo and the gap above it, as parts of the screen.
const LOGO_AREA := Vector2(0.5, 0.2)
const LOGO_GAP := 0.02
# How much of the height the text may fill, alone and together with the logo.
const TEXT_HEIGHT := 0.56
const TOTAL_HEIGHT := 0.72
# Pause between two falling letters; a long text falls faster, all of it in about DROP_SECONDS.
const DROP_PAUSE := 0.3
const DROP_SECONDS := 5.0
# A letter sways this long before it comes loose.
const SWAY_SECONDS := 0.45
# In heights of the screen per second squared.
const DROP_GRAVITY := 1.5
const APPEAR_SECONDS := 0.8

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
# Letters on their way off the screen: {glyphs, rect, time, drift, spin, loose}. The one
# without glyphs is the logo.
var _falling: Array[Dictionary] = []
var _fall_time := 0.0
var _opacity := 1.0
# Widths of the lines, measured once, so that drawing needs no letters of the measuring size.
var _widths := PackedFloat32Array()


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
	_widths.clear()
	for line in lines:
		_widths.append(_width(line, font_size))
	var block := _block_size(lines, font_size)
	var total := Vector2(maxf(block.x, logo.x), block.y + gap + logo.y)
	bounds = Rect2((area - total) * 0.5, total)
	logo_rect = Rect2(Vector2((area.x - logo.x) * 0.5, bounds.end.y - logo.y), logo)
	queue_redraw()


## The letters start to fall in a random order, or each one after the seconds that `wait`
## gives for its place on the screen. The message itself is gone at once: it must be
## fitted again to get it back.
func drop_letters(wait := Callable()) -> void:
	_falling = _split()
	_falling.shuffle()
	_fall_time = 0.0
	_opacity = 1.0
	var pause := minf(DROP_PAUSE, DROP_SECONDS / maxi(_falling.size(), 1))
	for i in _falling.size():
		_falling[i].time = SWAY_SECONDS + (i + randf_range(0.0, 0.8)) * pause
	if wait.is_valid():
		for letter in _falling:
			letter.time = wait.call(letter.rect)
		_falling.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time < b.time)
		# Those that are late already do not fall all at once.
		var earliest := SWAY_SECONDS
		for letter in _falling:
			letter.time = maxf(letter.time, earliest)
			earliest = letter.time + pause * 0.4
	lines.clear()
	logo_rect = Rect2()
	queue_redraw()


## Ends the fall, and the fading in.
func settle() -> void:
	_falling.clear()
	_opacity = 1.0
	queue_redraw()


## The text fades in.
func appear() -> void:
	settle()
	_opacity = 0.0


func advance(delta: float) -> void:
	if _opacity < 1.0:
		_opacity = minf(_opacity + delta / APPEAR_SECONDS, 1.0)
		queue_redraw()
	if _falling.is_empty():
		return
	_fall_time += delta
	for i in range(_falling.size() - 1, -1, -1):
		var letter := _falling[i]
		if _fall_time < letter.time:
			continue
		if not letter.loose:
			letter.loose = true
			letter_dropped.emit(letter.rect)
		# Turned on its side a wide one reaches higher.
		if _fallen(letter) + letter.rect.position.y > _area.y + letter.rect.size.x:
			_falling.remove_at(i)
	queue_redraw()
	if _falling.is_empty():
		all_dropped.emit()


func _fallen(letter: Dictionary) -> float:
	var age := maxf(_fall_time - letter.time, 0.0)
	return 0.5 * DROP_GRAVITY * _area.y * age * age


## Every visible letter with its place, and the logo.
func _split() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var server := TextServerManager.get_primary_interface()
	var height := font.get_height(font_size)
	var top := bounds.position.y
	for line in lines:
		var shaped := TextLine.new()
		shaped.add_string(line, font, font_size)
		var x := (_area.x - _width(line, font_size)) * 0.5
		var letter := {}
		for glyph: Dictionary in server.shaped_text_get_glyphs(shaped.get_rid()):
			# Glyphs that start at the same character, such as an accent, belong together.
			if letter.is_empty() or letter.start != glyph.start:
				letter = {start = glyph.start, glyphs = [], rect = Rect2(x, top, 0.0, height)}
				if not line.substr(glyph.start, 1).strip_edges().is_empty():
					result.append(letter)
			for i in glyph.repeat:
				letter.glyphs.append({font = glyph.font_rid, size = glyph.font_size, index = glyph.index,
						at = Vector2(x, top + font.get_ascent(font_size)) + glyph.offset})
				x += glyph.advance
			letter.rect.size.x = x - letter.rect.position.x
		top += height
	if logo_rect.has_area():
		result.append({glyphs = [], rect = logo_rect})
	for letter in result:
		letter.loose = false
		letter.drift = randf_range(-0.06, 0.06) * _area.y
		letter.spin = randf_range(0.4, 2.2) * (1.0 if randf() < 0.5 else -1.0)
	return result


func _draw_falling() -> void:
	var server := TextServerManager.get_primary_interface()
	for letter in _falling:
		var age: float = _fall_time - letter.time
		var angle := 0.0
		if age >= 0.0:
			angle = letter.spin * age
		elif age > -SWAY_SECONDS:
			angle = 0.07 * sin(age / SWAY_SECONDS * TAU * 1.5) * (1.0 + age / SWAY_SECONDS)
		var middle: Vector2 = letter.rect.get_center()
		var place := Transform2D(angle, middle + Vector2(letter.drift * maxf(age, 0.0), _fallen(letter)))
		draw_set_transform_matrix(place.translated_local(-middle))
		for glyph: Dictionary in letter.glyphs:
			server.font_draw_glyph(glyph.font, get_canvas_item(), glyph.size, glyph.at, glyph.index, color)
		if letter.glyphs.is_empty():
			draw_texture_rect(LOGO, letter.rect, false, color)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## The same lines as another layer with the same font, without fitting them again.
func copy_layout(other: TextLayer) -> void:
	_area = other._area
	lines = other.lines.duplicate()
	font_size = other.font_size
	bounds = other.bounds
	logo_rect = other.logo_rect
	texture_filter = other.texture_filter
	_widths = other._widths.duplicate()
	queue_redraw()


func _draw() -> void:
	if not _falling.is_empty():
		_draw_falling()
		return
	var ink := Color(color, color.a * _opacity)
	var y := bounds.position.y + font.get_ascent(font_size)
	for i in lines.size():
		var x := (_area.x - _widths[i]) * 0.5
		draw_string(font, Vector2(x, y), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
		y += font.get_height(font_size)
	if logo_rect.has_area():
		draw_texture_rect(LOGO, logo_rect, false, ink)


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
