class_name WorldYear
extends RefCounted
## New Year's Eve around the world. Whenever the year changes somewhere, shells burst in
## the colours of that place's flag, and stars write its name above the message and the
## new year below it.
##
## The names are written as on a map in Latin letters, because the viewer of a shared
## link has not chosen a language.

const RED := Color(1.0, 0.16, 0.2)
const WHITE := Color(1.0, 0.97, 0.92)
const BLUE := Color(0.25, 0.45, 1.0)
const SKY := Color(0.4, 0.78, 1.0)
const GREEN := Color(0.2, 0.95, 0.38)
const YELLOW := Color(1.0, 0.82, 0.18)
const ORANGE := Color(1.0, 0.52, 0.14)

## One place for each time of the change, from the first to the last. `offset` is the
## difference from UTC in hours at the turn of the year, summer time included.
const PLACES: Array[Dictionary] = [
	{offset = 14.0, name = "KIRITIMATI", colors = [RED, YELLOW, BLUE]},
	{offset = 13.0, name = "AUCKLAND", colors = [BLUE, RED, WHITE]},
	{offset = 12.0, name = "FIJI", colors = [SKY, RED, WHITE]},
	{offset = 11.0, name = "SYDNEY", colors = [BLUE, RED, WHITE]},
	{offset = 10.5, name = "ADELAIDE", colors = [BLUE, RED, WHITE]},
	{offset = 10.0, name = "BRISBANE", colors = [BLUE, RED, WHITE]},
	{offset = 9.0, name = "TOKYO", colors = [RED, WHITE]},
	{offset = 8.0, name = "BEIJING", colors = [RED, YELLOW]},
	{offset = 7.0, name = "BANGKOK", colors = [RED, WHITE, BLUE]},
	{offset = 6.5, name = "YANGON", colors = [YELLOW, GREEN, RED]},
	{offset = 6.0, name = "DHAKA", colors = [GREEN, RED]},
	{offset = 5.75, name = "KATHMANDU", colors = [RED, BLUE, WHITE]},
	{offset = 5.5, name = "DELHI", colors = [ORANGE, WHITE, GREEN]},
	{offset = 5.0, name = "KARACHI", colors = [GREEN, WHITE]},
	{offset = 4.0, name = "DUBAI", colors = [RED, GREEN, WHITE]},
	{offset = 3.5, name = "TEHRAN", colors = [GREEN, WHITE, RED]},
	{offset = 3.0, name = "ISTANBUL", colors = [RED, WHITE]},
	{offset = 2.0, name = "HELSINKI", colors = [BLUE, WHITE]},
	{offset = 1.0, name = "PARIS", colors = [BLUE, WHITE, RED]},
	{offset = 0.0, name = "LONDON", colors = [BLUE, WHITE, RED]},
	{offset = -1.0, name = "PRAIA", colors = [BLUE, WHITE, RED]},
	{offset = -2.0, name = "NUUK", colors = [WHITE, RED]},
	{offset = -3.0, name = "RIO DE JANEIRO", colors = [GREEN, YELLOW, BLUE]},
	{offset = -3.5, name = "NEWFOUNDLAND", colors = [BLUE, WHITE, RED]},
	{offset = -4.0, name = "CARACAS", colors = [YELLOW, BLUE, RED]},
	{offset = -5.0, name = "NEW YORK", colors = [RED, WHITE, BLUE]},
	{offset = -6.0, name = "MEXICO CITY", colors = [GREEN, WHITE, RED]},
	{offset = -7.0, name = "DENVER", colors = [RED, WHITE, BLUE]},
	{offset = -8.0, name = "LOS ANGELES", colors = [RED, WHITE, BLUE]},
	{offset = -9.0, name = "ANCHORAGE", colors = [BLUE, YELLOW]},
	{offset = -10.0, name = "HONOLULU", colors = [RED, WHITE, BLUE]},
	{offset = -11.0, name = "PAGO PAGO", colors = [BLUE, WHITE, RED]},
]
## A show that opens within this time from a change still gets to see it.
const RECENT_SECONDS := 3600.0
## Room that the latest place needs before the sky falls silent, and the pause after it.
const ROOM := 11.0
const PAUSE := 9.0
# Ordinary rockets before the latest place is shown.
const FIRST_LAUNCHES := 8
const HOLD_SECONDS := 6.5
const KIND := Fireworks.Kind.GLYPH

var _show: Fireworks
# Whether this show has already had a place, live or afterwards.
var _shown := false
var _preview := 0


func _init(show: Fireworks) -> void:
	_show = show


## Call when a show starts.
func reset() -> void:
	_shown = false


## The place where the year changes within a second before this time, or an empty
## dictionary. The place of the viewer is left out: midnight has its own program.
static func place_at(time: float, time_zone: float) -> Dictionary:
	return _latest(time, time_zone, 1.0)


static func _latest(time: float, time_zone: float, within: float) -> Dictionary:
	# Halfway through the year at the latest, so the date line does not matter.
	var start := Midnight.start_of(Midnight.nearest_year(time))
	var found := {}
	for place in PLACES:
		var age: float = time - (start - place.offset * 3600.0)
		if age >= 0.0 and age < within:
			found = place
			within = age
	# Near the viewer's own midnight an older place would be old news.
	return {} if found and is_equal_approx(found.offset * 3600.0, time_zone) else found


## The strike itself, on top of the big shell. Its stars turn into the colours of the flag.
func celebrate(place: Dictionary, stars := PackedInt32Array()) -> void:
	_shown = true
	var colors: Array = place.colors
	var parts: Array[PackedInt32Array] = []
	for color in colors:
		parts.append(PackedInt32Array())
	for i in stars.size():
		parts[i % colors.size()].append(stars[i])
	for i in colors.size():
		_show._change_color(parts[i], colors[i])
	var half := _half()
	const SHELLS := 8
	for i in SHELLS:
		var angle := TAU * i / SHELLS - PI * 0.5
		var spot := Vector3(cos(angle) * half.x * 0.72, sin(angle) * half.y * 0.62 - 40.0, -260.0 if i % 2 == 0 else 90.0)
		_show._later(1.1 + 0.24 * i, _show._burst_hour_shell.bind(spot, colors[i % colors.size()]))
	_show._later(3.6, _write.bind(place))


## For those who came after the strike: once in a show, a rocket brings the latest place.
## Returns the pause after it, or 0 if there was none.
func launch_due(count: int, seconds_left: float) -> float:
	if _shown or count < FIRST_LAUNCHES or seconds_left < ROOM:
		return 0.0
	var place := _latest(_show.clock.call(), _show.time_zone, RECENT_SECONDS)
	if place.is_empty():
		return 0.0
	_launch(place)
	return PAUSE


## For testing: the next place on the list.
func launch_next() -> void:
	_launch(PLACES[_preview])
	_preview = (_preview + 1) % PLACES.size()


func _launch(place: Dictionary) -> void:
	_shown = true
	var half := _half()
	_show._launch(Vector3(0.0, -half.y * 0.7, -120.0), Fireworks.Shape.NORMAL, func(_at: Vector3) -> void:
		_write(place)
		for side: int in [-1, 1]:
			var spot := Vector3(side * half.x * 0.62, -half.y * 0.2, -280.0)
			_show._later(0.35 + 0.2 * side, _show._burst_hour_shell.bind(spot, place.colors[maxi(side, 0)])))


func _write(place: Dictionary) -> void:
	var half := _half()
	var year := str(Midnight.nearest_year(_show.clock.call()))
	# Above and below the message, which takes the middle of the screen.
	_write_line(place.name, -0.77, 0.27, place.colors)
	_write_line(year, 0.77, 0.27, [Fireworks.GOLD])
	_show._flash(Vector3(0.0, -half.y * 0.6, -200.0), Fireworks.GOLD, place.colors[0], 1.8, 0.9, 1.4, 0.6)
	_show.shell_burst.emit(1.0, 1.0)


## `height` and `place` are parts of half the view; a long name is written smaller.
func _write_line(line: String, place: float, height: float, colors: Array) -> void:
	var half := _half()
	var letter := minf(half.y * height, half.x * 1.8 / width_of(line))
	var center := Vector3(0.0, half.y * place, 50.0)
	var x := -0.5 * width_of(line)
	for i in line.length():
		var advance := advance_of(line[i])
		var color: Color = colors[i % colors.size()]
		var shift := Vector2(x + advance * 0.5, 0.0)
		x += advance
		var points := Midnight.sample(strokes(line[i]), shift, letter, maxf(letter / 13.0, 6.5))
		for j in points.size():
			var out := Vector3(points[j].x, points[j].y, 0.0)
			var hold := HOLD_SECONDS + randf_range(-0.4, 0.4)
			# It opens from a third of its size, and the drag stops the stars in place.
			var index := _show._spawn(KIND, center + out * 0.3, out * 0.7 * Fireworks.DRAG[KIND], _show.now, HOLD_SECONDS * 1.8,
					color.lerp(WHITE, randf() * 0.3), randf_range(3.0, 3.8))
			_show._end[index] = hold
			_show._write_motion(index)
			# In the end it runs down as glitter.
			if j % 2 == 0:
				_show._spawn(Fireworks.Kind.DRIP, center + out, Vector3(randf_range(-25.0, 25.0), randf_range(-30.0, 20.0), 0.0),
						_show.now + hold, randf_range(1.0, 2.0), color, randf_range(2.0, 3.0))


func _half() -> Vector2:
	return _show._view / _show._scale * 0.5


# --- Letters -------------------------------------------------------------------

## From the left edge of a letter to that of the next one, in heights of a letter.
static func advance_of(letter: String) -> float:
	match letter:
		"I":
			return 0.4
		" ":
			return 0.5
		"M", "W":
			return 0.98
		_:
			return Midnight.ADVANCE


static func width_of(line: String) -> float:
	var width := 0.0
	for letter in line:
		width += advance_of(letter)
	return width


## Capital letters and figures: one high and about 0.6 wide around the origin.
static func strokes(letter: String) -> Array[PackedVector2Array]:
	if letter.is_valid_int():
		return Midnight._strokes(int(letter))
	const L := -0.28
	const R := 0.28
	match letter:
		"A":
			return [_line([-0.32, 0.5, 0.0, -0.5, 0.32, 0.5]), _line([-0.2, 0.14, 0.2, 0.14])]
		"B":
			return [_line([L, -0.5, L, 0.5]),
					_line([L, -0.5]) + Midnight._arc(Vector2(0.0, -0.26), Vector2(0.24, 0.24), -90.0, 90.0) + _line([L, -0.02]),
					Midnight._arc(Vector2(0.0, 0.24), Vector2(0.29, 0.26), -90.0, 90.0) + _line([L, 0.5])]
		"C":
			return [Midnight._arc(Vector2.ZERO, Vector2(0.31, 0.5), -45.0, -315.0)]
		"D":
			return [_line([L, -0.5, L, 0.5]),
					_line([L, -0.5]) + Midnight._arc(Vector2(-0.1, 0.0), Vector2(0.4, 0.5), -90.0, 90.0) + _line([L, 0.5])]
		"E":
			return [_line([R, -0.5, L, -0.5, L, 0.5, R, 0.5]), _line([L, 0.0, 0.2, 0.0])]
		"F":
			return [_line([R, -0.5, L, -0.5, L, 0.5]), _line([L, 0.0, 0.2, 0.0])]
		"G":
			return [Midnight._arc(Vector2.ZERO, Vector2(0.31, 0.5), -45.0, -340.0) + _line([0.3, 0.04, 0.04, 0.04])]
		"H":
			return [_line([L, -0.5, L, 0.5]), _line([R, -0.5, R, 0.5]), _line([L, 0.0, R, 0.0])]
		"I":
			return [_line([0.0, -0.5, 0.0, 0.5])]
		"J":
			return [_line([0.2, -0.5]) + Midnight._arc(Vector2(-0.05, 0.22), Vector2(0.25, 0.28), 0.0, 165.0)]
		"K":
			return [_line([L, -0.5, L, 0.5]), _line([R, -0.5, L, 0.1]), _line([-0.08, -0.08, 0.3, 0.5])]
		"L":
			return [_line([L, -0.5, L, 0.5, R, 0.5])]
		"M":
			return [_line([-0.38, 0.5, -0.38, -0.5, 0.0, 0.2, 0.38, -0.5, 0.38, 0.5])]
		"N":
			return [_line([L, 0.5, L, -0.5, R, 0.5, R, -0.5])]
		"O":
			return [Midnight._arc(Vector2.ZERO, Vector2(0.32, 0.5), 0.0, 360.0)]
		"P":
			return [_line([L, 0.5, L, -0.5]) + Midnight._arc(Vector2(0.0, -0.23), Vector2(0.28, 0.27), -90.0, 90.0) + _line([L, 0.04])]
		"Q":
			return [Midnight._arc(Vector2.ZERO, Vector2(0.32, 0.5), 0.0, 360.0), _line([0.08, 0.24, 0.32, 0.5])]
		"R":
			return [_line([L, 0.5, L, -0.5]) + Midnight._arc(Vector2(0.0, -0.23), Vector2(0.28, 0.27), -90.0, 90.0) + _line([L, 0.04]),
					_line([0.02, 0.04, 0.3, 0.5])]
		"S":
			return [Midnight._arc(Vector2(0.0, -0.25), Vector2(0.27, 0.25), -30.0, -270.0)
					+ Midnight._arc(Vector2(0.0, 0.25), Vector2(0.29, 0.25), -85.0, 150.0)]
		"T":
			return [_line([-0.32, -0.5, 0.32, -0.5]), _line([0.0, -0.5, 0.0, 0.5])]
		"U":
			return [_line([L, -0.5]) + Midnight._arc(Vector2(0.0, 0.2), Vector2(0.28, 0.3), 180.0, 0.0) + _line([R, -0.5])]
		"V":
			return [_line([-0.32, -0.5, 0.0, 0.5, 0.32, -0.5])]
		"W":
			return [_line([-0.42, -0.5, -0.22, 0.5, 0.0, -0.3, 0.22, 0.5, 0.42, -0.5])]
		"X":
			return [_line([-0.3, -0.5, 0.3, 0.5]), _line([0.3, -0.5, -0.3, 0.5])]
		"Y":
			return [_line([-0.32, -0.5, 0.0, 0.0, 0.32, -0.5]), _line([0.0, 0.0, 0.0, 0.5])]
		"Z":
			return [_line([-0.3, -0.5, 0.3, -0.5, -0.3, 0.5, 0.3, 0.5])]
		_:
			return []


static func _line(places: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0, places.size(), 2):
		points.append(Vector2(places[i], places[i + 1]))
	return points
