class_name Fortunes
extends Node2D
## Fortunes for the new year: four emoji are drawn by lot, most of them good ones, and
## they float down from the top of the screen on small parachutes. When the viewer shoots
## one down, a new one is drawn in its place.

const COUNT := 4
# From the top of the screen to below its lower edge.
const FALL_SECONDS := 14.0
# They come one after another, in a random order from left to right.
const STAGGER := 1.0
## Until the last one is gone.
const SECONDS := FALL_SECONDS + STAGGER * (COUNT - 1) + 1.0

# How often one of the four is a bad omen, and how often one is neither good nor bad.
# There is never more than one of each, so at least two are good.
const BAD_SHARE := 0.35
const NEUTRAL_SHARE := 0.5
# The same for the one that replaces an emoji that was shot down.
const NEW_BAD_SHARE := 0.15
const NEW_NEUTRAL_SHARE := 0.2
# How long the sky waits before the new one comes.
const NEW_DELAY := 0.4

## Every emoji of these lists has to be in the font of the show; the tests check it.
## Money, love, luck, health, success, rest, journeys and other good things.
const GOOD: Array[String] = [
	"💰", "🎰", "📜", "📈", "🪜", "💼", "🤑", "🏪", "🪙", "❤", "😍", "💍", "💒", "👶", "👯",
	"💌", "🔥", "🤝", "🤗", "🍀", "💪", "🐢", "🧘", "🦉", "🏆", "🌟", "🦁", "😂", "🕊", "🌈",
	"😴", "🌱", "🙏", "🛌", "🧳", "🏡", "✈", "🏔", "🎨", "🎓", "🐶", "🚗", "💎", "🛋", "🛶",
]
## Changes, everyday things and oddities.
const NEUTRAL: Array[String] = [
	"✌", "🔄", "📦", "🧭", "🔮", "🤔", "🚪", "🔀", "🔧", "🔑", "📱", "💇", "🍩", "🏋", "🧦",
	"📅", "🛸", "🍦", "🎥", "⏳", "🕯", "🐱", "🧖", "🍟", "🫥",
]
## Losses, sorrows, dangers and nuisances.
const BAD: Array[String] = [
	"🥾", "💳", "💸", "📉", "🧾", "💔", "😭", "😒", "🤬", "💀", "🤒", "🚑", "🐍", "😔", "🧿",
	"😈", "🥷", "🚒", "🥀", "😣", "🤫", "🪞", "😱", "⚖", "🤧", "🦷", "🅿", "🌧", "🥴", "🧟",
	"💩",
]

const FONT := Fireworks.EMOJI
# The emoji are drawn at one size and scaled, so the font keeps only one set of pictures.
const FONT_SIZE := 80
const WHITE := Color(1.0, 0.95, 0.85)
# Measures in heights of an emoji, from the lower edge of the canopy.
const CANOPY := Vector2(0.72, 0.6)
const LINES := 0.95
# The canopy is a dome of cloth panels. Each of them bulges between its seams.
const GORES := 12
const COLUMNS := GORES * 3
const RINGS := 7
# The dome reaches a little past its widest place, where the hem draws in.
const HEM_ANGLE := 1.78
# How much of the inside is seen: more of it high up in the sky.
const VIEW_FROM := 0.3
const VIEW_TO := 0.08
const TOP := CANOPY.y
const BOTTOM := LINES + 1.2

var _show: Fireworks
# Those on their way down: {emoji, color, column, birth, phase}.
var _falling: Array[Dictionary] = []
# The points of the dome around its middle, ring by ring from the top, +z towards the viewer.
var _dome := PackedVector3Array()
var _far_faces := PackedInt32Array()
var _near_faces := PackedInt32Array()


func _init(show: Fireworks) -> void:
	_show = show
	_build_dome()


## Four different ones in a random order.
static func draw_lots() -> Array[String]:
	var lots := GOOD.duplicate()
	lots.shuffle()
	lots.resize(COUNT)
	if randf() < BAD_SHARE:
		lots[0] = BAD.pick_random()
	if randf() < NEUTRAL_SHARE:
		lots[1] = NEUTRAL.pick_random()
	lots.shuffle()
	return lots


## One more to join `others`, different from them. Still at most one is bad.
static func draw_another(others: Array[String]) -> String:
	var lots := GOOD
	if randf() < NEW_BAD_SHARE and not others.any(func(one: String) -> bool: return one in BAD):
		lots = BAD
	elif randf() < NEW_NEUTRAL_SHARE and not others.any(func(one: String) -> bool: return one in NEUTRAL):
		lots = NEUTRAL
	return lots.filter(func(one: String) -> bool: return one not in others).pick_random()


func launch() -> void:
	_falling.clear()
	var lots := draw_lots()
	var order := range(COUNT)
	order.shuffle()
	var colors := Fireworks.PALETTE.duplicate()
	# The last one is as white as the other stripes of the canopy.
	colors.pop_back()
	colors.shuffle()
	for i in COUNT:
		_falling.append({emoji = lots[i], color = colors[i], column = i,
				birth = _show.now + STAGGER * order[i], phase = randf() * TAU,
				cloth = _dye(colors[i])})
	queue_redraw()


func clear() -> void:
	_falling.clear()
	queue_redraw()


func advance() -> void:
	if _falling.is_empty():
		return
	_falling = _falling.filter(func(one: Dictionary) -> bool: return _show.now < one.birth + FALL_SECONDS)
	queue_redraw()


## A rocket of the viewer bursts at this place on the screen. It shoots down the closest
## one within `reach`, or `prey` if the rocket was aimed at one, because that has sunk
## during the flight. A new one sets off from the top. Returns whether it hit.
func hit(at: Vector2, reach: float, prey := {}) -> bool:
	var closest := -1
	for i in _falling.size():
		var middle := _middle(_falling[i])
		if not prey.is_empty() and is_same(_falling[i], prey):
			closest = i
			break
		if _show.now < _falling[i].birth or not Rect2(Vector2.ZERO, _show._view).has_point(middle):
			continue
		var distance := middle.distance_to(at)
		if distance < reach:
			reach = distance
			closest = i
	if closest < 0:
		return false
	var shot := _falling[closest]
	_shatter(_middle(shot), shot.color)
	var others: Array[String] = []
	for one in _falling:
		others.append(one.emoji)
	# The one that was shot is still among them, so it does not come back at once.
	_falling[closest] = {emoji = draw_another(others), color = shot.color, column = shot.column,
			birth = _show.now + NEW_DELAY, phase = randf() * TAU, cloth = shot.cloth}
	return true


## The one that is under the pointer, or an empty dictionary.
func under(at: Vector2) -> Dictionary:
	var size := size_for(_show._view.x / _show._scale * 0.5) * _show._scale
	# A little more than the picture: they are small and on the move.
	for one in _falling:
		if _show.now >= one.birth and _middle(one).distance_to(at) < size * 1.8:
			return one
	return {}


## Sparks in the colour of the canopy, in front of the text.
func _shatter(at: Vector2, color: Color) -> void:
	const SPARKS := 60
	var from := _show._under_pointer(at, 50.0)
	for i in SPARKS:
		var angle := randf() * TAU
		_show._spawn(Fireworks.Kind.EMBER, from, Vector3(cos(angle), sin(angle), 0.0) * randf_range(80.0, 420.0),
				_show.now, randf_range(0.6, 1.4), color if i % 2 == 0 else WHITE, randf_range(1.6, 2.8))
	_show._spawn(Fireworks.Kind.FLASH, from, Vector3.ZERO, _show.now, 0.35, color.lerp(Color.WHITE, 0.5), 45.0)


## Where the middle of the parachute and its emoji is on the screen.
func _middle(one: Dictionary) -> Vector2:
	var half := _show._view / _show._scale * 0.5
	var at := place(one.column, _show.now - one.birth, half)
	at.y += (BOTTOM - TOP) * 0.5 * size_for(half.x)
	return _show._view * 0.5 + at * _show._scale


## Height of an emoji in world units, on a view of this half width.
static func size_for(half_width: float) -> float:
	return minf(half_width * 0.135, 75.0)


## The middle of the lower edge of the canopy in world units, `age` seconds after the start.
static func place(column: int, age: float, half: Vector2) -> Vector2:
	var size := size_for(half.x)
	var spacing := minf(half.x * 0.48, 390.0)
	return Vector2((column - (COUNT - 1) * 0.5) * spacing,
			lerpf(-half.y - BOTTOM * size, half.y + TOP * size, age / FALL_SECONDS))


func _draw() -> void:
	var half := _show._view / _show._scale * 0.5
	var size := size_for(half.x)
	for one in _falling:
		var age: float = _show.now - one.birth
		if age < 0.0:
			continue
		# It swings below the canopy, which drifts a little to the other side.
		var swing := sin(age * 1.5 + one.phase)
		var at := place(one.column, age, half) + Vector2(swing * size * 0.1, 0.0)
		var hung := Transform2D(swing * 0.13, Vector2.ONE * size * _show._scale, 0.0, _show._view * 0.5 + at * _show._scale)
		draw_set_transform_matrix(hung)
		_draw_parachute(one.cloth, age, one.phase)
		# The emoji hangs loose and follows the swing a little late.
		var lag := 0.07 * sin(age * 1.5 + one.phase - 0.9)
		draw_set_transform_matrix(hung * Transform2D(lag, Vector2(0.0, LINES))
				* Transform2D(0.0, Vector2.ONE / FONT_SIZE, 0.0, Vector2(0.0, 0.5)))
		var width := FONT.get_string_size(one.emoji, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var baseline := (FONT.get_ascent(FONT_SIZE) - FONT.get_descent(FONT_SIZE)) * 0.5
		draw_string(FONT, Vector2(-width * 0.5, baseline), one.emoji, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
				WHITE.lerp(one.color, 0.15))


## In heights of an emoji, with the middle of the lower edge of the canopy at the origin.
## `cloth` has the colours of the points: first those of the outside, then of the inside.
func _draw_parachute(cloth: Array[PackedColorArray], age: float, phase: float) -> void:
	# The air makes the canopy breathe.
	var breath := 0.025 * sin(age * 3.7 + phase)
	var view := lerpf(VIEW_FROM, VIEW_TO, clampf(age / FALL_SECONDS, 0.0, 1.0))
	var points := PackedVector2Array()
	points.resize(_dome.size())
	for i in _dome.size():
		var p := _dome[i]
		# Seen from below, what is near appears higher.
		points[i] = Vector2(p.x * (1.0 + breath), p.y * (1.0 - breath) - p.z * view)
	var hem := COLUMNS * RINGS
	_draw_lines(points, hem, false)
	var item := get_canvas_item()
	RenderingServer.canvas_item_add_triangle_array(item, _far_faces, points, cloth[1])
	RenderingServer.canvas_item_add_triangle_array(item, _near_faces, points, cloth[0])
	# Soft edges: over the top from side to side, and the seam around the hem.
	var outline := PackedVector2Array()
	var shades := PackedColorArray()
	# The swelling cloth next to the outermost seams reaches the farthest.
	for ring in range(RINGS, 0, -1):
		outline.append(points[ring * COLUMNS + COLUMNS / 2 - 1])
		shades.append(cloth[0][ring * COLUMNS + COLUMNS / 2 - 1])
	for ring in RINGS + 1:
		outline.append(points[ring * COLUMNS + 1])
		shades.append(cloth[0][ring * COLUMNS + 1])
	draw_polyline_colors(outline, shades, 0.022, true)
	for inside: int in [1, 0]:
		var edge := PackedVector2Array()
		var tint := PackedColorArray()
		for i in COLUMNS / 2 + 1:
			var at := hem + (i + inside * COLUMNS / 2) % COLUMNS
			edge.append(points[at])
			tint.append(cloth[inside][at].darkened(0.25))
		draw_polyline_colors(edge, tint, 0.016, true)
	_draw_lines(points, hem, true)
	# Two straps carry the emoji.
	for side: float in [-1.0, 1.0]:
		draw_line(Vector2(side * 0.055, LINES - 0.16), Vector2(side * 0.03, LINES + 0.03), Color(0.5, 0.47, 0.42), 0.026, true)


## The cords from the seams of the hem to the straps, on the near or on the far side.
func _draw_lines(points: PackedVector2Array, hem: int, near: bool) -> void:
	for i in GORES:
		var column := i * 3
		if (column <= COLUMNS / 2) != near:
			continue
		var from := points[hem + column]
		var strap := Vector2(0.055 if from.x > 0.0 else -0.055, LINES - 0.16)
		draw_line(from, strap, Color(0.82, 0.8, 0.74, 0.6 if near else 0.3), 0.01, true)


func _build_dome() -> void:
	for ring in RINGS + 1:
		var angle := HEM_ANGLE * ring / RINGS
		for column in COLUMNS:
			var turn := TAU * column / COLUMNS
			# The seams are drawn in and the cloth between them swells, most of all at the hem.
			var swell := 1.0 - (0.07 * float(ring) / RINGS if column % 3 == 0 else 0.0)
			var radius := sin(angle) * CANOPY.x * swell
			# Between the cords the hem arches up.
			var lift := 0.05 * pow(float(ring) / RINGS, 4.0) if column % 3 != 0 else 0.0
			_dome.append(Vector3(cos(turn) * radius, -cos(angle) * CANOPY.y - lift, sin(turn) * radius))
	for ring in RINGS:
		for column in COLUMNS:
			var next := (column + 1) % COLUMNS
			var a := ring * COLUMNS + column
			var b := ring * COLUMNS + next
			var quad := PackedInt32Array([a, b, b + COLUMNS, a, b + COLUMNS, a + COLUMNS])
			if column < COLUMNS / 2:
				_near_faces.append_array(quad)
			else:
				_far_faces.append_array(quad)


## The colours of the outside and of the inside at every point of the dome: coloured and
## white panels, lit softly from the upper left.
func _dye(color: Color) -> Array[PackedColorArray]:
	var outside := PackedColorArray()
	var inside := PackedColorArray()
	# Nylon is duller than a burning star.
	var grey := color.get_luminance()
	var nylon := color.lerp(Color(grey, grey, grey), 0.25)
	var light := Vector3(-0.5, -0.65, 0.57).normalized()
	for ring in RINGS + 1:
		var angle := HEM_ANGLE * ring / RINGS
		for column in COLUMNS:
			var turn := TAU * column / COLUMNS
			var normal := Vector3(cos(turn) * sin(angle), -cos(angle), sin(turn) * sin(angle))
			var panel := nylon if (column / 3) % 2 == 0 else Color(0.86, 0.84, 0.78)
			if column % 3 == 0:
				# A seam between two panels.
				panel = nylon.lerp(Color(0.86, 0.84, 0.78), 0.5).darkened(0.35)
			# Some light always comes through the thin cloth.
			var bright := 0.26 + 0.74 * maxf(normal.dot(light), 0.0)
			outside.append(Color(panel.r * bright, panel.g * bright, panel.b * bright))
			var dim := 0.16 + 0.2 * float(ring) / RINGS
			inside.append(Color(panel.r * dim, panel.g * dim, panel.b * dim))
	return [outside, inside]
