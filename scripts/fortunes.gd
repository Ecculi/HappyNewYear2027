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
const CANOPY := Vector2(0.72, 0.62)
const GORES := 6
const LINES := 0.85
const TOP := CANOPY.y
const BOTTOM := LINES + 1.2

var _show: Fireworks
# Those on their way down: {emoji, color, column, birth, phase}.
var _falling: Array[Dictionary] = []


func _init(show: Fireworks) -> void:
	_show = show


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
				birth = _show.now + STAGGER * order[i], phase = randf() * TAU})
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
			birth = _show.now + NEW_DELAY, phase = randf() * TAU}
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
		_draw_parachute(one.color)
		draw_set_transform_matrix(hung * Transform2D(0.0, Vector2.ONE / FONT_SIZE, 0.0, Vector2(0.0, LINES + 0.5)))
		var width := FONT.get_string_size(one.emoji, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var baseline := (FONT.get_ascent(FONT_SIZE) - FONT.get_descent(FONT_SIZE)) * 0.5
		draw_string(FONT, Vector2(-width * 0.5, baseline), one.emoji, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
				WHITE.lerp(one.color, 0.15))


## In heights of an emoji, with the middle of the lower edge of the canopy at the origin.
func _draw_parachute(color: Color) -> void:
	for i in GORES + 1:
		var edge := _seam(i) * CANOPY.x
		draw_line(Vector2(edge, 0.0), Vector2(edge * 0.12, LINES), Color(0.75, 0.75, 0.8, 0.7), 0.018, true)
	const STEPS := 8
	for i in GORES:
		var left := _seam(i)
		var right := _seam(i + 1)
		# Down along one seam, along the hollow lower edge and up along the other seam.
		var gore := PackedVector2Array()
		for j in STEPS + 1:
			gore.append(_canopy(left, float(j) / STEPS))
		gore.append(Vector2((left + right) * 0.5 * CANOPY.x, -0.05))
		for j in range(STEPS, 0, -1):
			gore.append(_canopy(right, float(j) / STEPS))
		var shade := 0.95 - 0.35 * absf(left + right) * 0.5
		var cloth := color if i % 2 == 0 else WHITE
		draw_colored_polygon(gore, Color(cloth.r * shade, cloth.g * shade, cloth.b * shade))


## Where a seam meets the lower edge, from -1 to 1: closer together towards the sides.
static func _seam(i: int) -> float:
	return sin((float(i) / GORES - 0.5) * PI)


## A point of a seam, from the top of the canopy (0) to its lower edge (1).
static func _canopy(seam: float, along: float) -> Vector2:
	var angle := along * PI * 0.5
	return Vector2(seam * sin(angle) * CANOPY.x, -cos(angle) * CANOPY.y)
