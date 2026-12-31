class_name Showpieces
extends RefCounted
## Rare rockets that get the sky to themselves for a moment: a waterfall of sparks
## from the letters, a battery on the ground, figures, a spinning sun, a dud, a rocket
## that sets the text on fire, flares on parachutes, Roman candles, a rocket that
## knocks against the screen and a dragon.

enum Piece { WATERFALL, BATTERY, FIGURE, WHEEL, DUD, FIRE, FLARES, CANDLES, SCREEN, DRAGON }

## `first` and `every` are counted in ordinary rockets, `pause` is the time until the
## next one, and `room` the time that must be left before the sky falls silent.
const PLAN: Array[Dictionary] = [
	{first = Vector2i(6, 9), every = Vector2i(20, 28), pause = 6.5, room = 6.0},
	{first = Vector2i(10, 14), every = Vector2i(22, 30), pause = 3.8, room = 3.0},
	{first = Vector2i(14, 19), every = Vector2i(16, 24), pause = 2.8, room = 0.0},
	{first = Vector2i(18, 24), every = Vector2i(22, 30), pause = 5.0, room = 5.0},
	# Minutes apart, so that hardly anyone knows to expect it.
	{first = Vector2i(30, 200), every = Vector2i(120, 260), pause = 6.5, room = 4.0},
	{first = Vector2i(4, 16), every = Vector2i(45, 65), pause = 6.0, room = 20.0},
	{first = Vector2i(22, 28), every = Vector2i(24, 32), pause = 8.0, room = 14.0},
	{first = Vector2i(3, 8), every = Vector2i(20, 28), pause = 6.5, room = 9.0},
	{first = Vector2i(12, 24), every = Vector2i(28, 36), pause = 6.0, room = 5.0},
	{first = Vector2i(20, 50), every = Vector2i(70, 100), pause = 10.5, room = 12.0},
]
const SILVER := Color(0.86, 0.92, 1.0)

const POUR_SECONDS := 5.0
const POUR_STEP := 0.2
# The fire runs along the letters from the rocket to both ends in this time.
const POUR_SPREAD := 0.8
# The upper edge of the text is looked up at this many places across the screen.
const EDGE_COLUMNS := 160

const WHEEL_SECONDS := 5.5
const DUD_SECONDS := 1.0

const FLARE_SECONDS := 11.0

const BALL_SECONDS := 4.6
# In world units: the ball touches a letter at this distance from its middle.
const BALL_RADIUS := 7.0
# How much of its speed towards the letter a ball keeps in a bounce, and along it.
const BALL_BOUNCE := 0.62
const BALL_GLIDE := 0.93
# Slower than this, a ball goes out where it is.
const BALL_REST_SPEED := 75.0

var _show: Fireworks
var _due := PackedInt32Array()
var _butterfly := randf() < 0.5
# Where the waterfall pours from, in world units. Empty until it is needed.
var _edge := PackedVector2Array()


func _init(show: Fireworks) -> void:
	_show = show
	reset()


func reset() -> void:
	_due.resize(PLAN.size())
	for i in PLAN.size():
		_due[i] = randi_range(PLAN[i].first.x, PLAN[i].first.y)


## The pieces that may open a show. A dud would only look like a fault there, and the
## knock on the screen is a better surprise once the show is on.
func openings() -> Array[Piece]:
	var result: Array[Piece] = []
	for piece: Piece in Piece.values():
		if piece not in [Piece.DUD, Piece.SCREEN] and (piece != Piece.FIRE or not _show._message.is_empty()):
			result.append(piece)
	return result


func make_due(piece: Piece) -> void:
	_due[piece] = 0


## The text has moved, so its edge must be looked up again.
func forget_edge() -> void:
	_edge.clear()


## Launches a piece whose turn has come. Returns the pause after it, or 0 if there was none.
func launch_due(count: int, seconds_left: float) -> float:
	for i in PLAN.size():
		if i == Piece.FIRE and _show._message.is_empty():
			continue
		if count >= _due[i] and seconds_left >= PLAN[i].room:
			_due[i] = count + randi_range(PLAN[i].every.x, PLAN[i].every.y)
			return launch(i as Piece)
	return 0.0


## Returns the pause after it.
func launch(piece: Piece) -> float:
	match piece:
		Piece.WATERFALL:
			_launch_waterfall()
		Piece.BATTERY:
			_fire_battery()
		Piece.FIGURE:
			_show._launch(_show._pick_heart_target(), Fireworks.Shape.NORMAL, _burst_figure)
		Piece.WHEEL:
			_show._launch(_high_target(0.5), Fireworks.Shape.NORMAL, _spin_wheel)
		Piece.DUD:
			_show._launch(_high_target(0.6), Fireworks.Shape.NORMAL, _fizzle)
		Piece.FLARES:
			var target := _high_target(0.66)
			target.z = -60.0
			_show._launch(target, Fireworks.Shape.NORMAL, _drop_flares)
		Piece.CANDLES:
			_light_candles()
		Piece.FIRE:
			_launch_fire()
		Piece.SCREEN:
			_show._screen_rocket.launch()
		Piece.DRAGON:
			_show._dragon.launch()
	return PLAN[piece].pause


func _half_view() -> Vector2:
	return _show._view / _show._scale * 0.5


func _high_target(height: float) -> Vector3:
	var target := _show._pick_heart_target()
	target.y = -_half_view().y * height
	return target


# --- Waterfall -------------------------------------------------------------------

## A rocket flies to the upper edge of the text and sets it on fire.
func _launch_waterfall() -> void:
	var middle := edge_middle()
	_show._launch(Vector3(middle.x, middle.y, -6.0), Fireworks.Shape.NORMAL, _light_waterfall)


## The point of the upper edge that is nearest to the middle of the screen.
func edge_middle() -> Vector2:
	var edge := _find_edge()
	var middle := edge[0]
	for point in edge:
		if absf(point.x) < absf(middle.x):
			middle = point
	return middle


func _light_waterfall(at: Vector3) -> void:
	_show._flash(at, SILVER, SILVER, 1.0, 0.5)
	for i in roundi(POUR_SECONDS / POUR_STEP):
		_show._later(POUR_STEP * i, _pour.bind(at.x, POUR_STEP * i))
	for delay: float in [0.4, 2.2]:
		_show._later(delay, _glow.bind(at, SILVER))
	_show.waterfall_lit.emit()


func _glow(at: Vector3, color: Color) -> void:
	_show._add_light({time = _show.now, position = at, color = color, power = 0.55, decay = 2.2, reach = 1.6})


## The sparks of one step. Most of them fall behind the letters, which stay readable
## against the curtain; a few run down their faces.
func _pour(from_x: float, elapsed: float) -> void:
	var edge := _find_edge()
	var reach := 1.0
	for point in edge:
		reach = maxf(reach, absf(point.x - from_x))
	var strength := minf(1.0, (POUR_SECONDS - elapsed) / 1.5)
	var column := _half_view().x * 2.0 / EDGE_COLUMNS
	for i in int((260.0 + 5.5 * edge.size()) * POUR_STEP * strength):
		var point := edge[randi() % edge.size()]
		var delay := randf() * POUR_STEP
		if absf(point.x - from_x) / reach * POUR_SPREAD > elapsed + delay:
			continue
		var at := Vector3(point.x + randf_range(-0.5, 0.5) * column, point.y, -4.0)
		var v := Vector3(randf_range(-34.0, 34.0), randf_range(-95.0, 20.0), -6.0)
		if randf() < 0.14:
			at.z = 3.0
			v.z = 6.0
		_show._spawn(Fireworks.Kind.CASCADE, at, v, _show.now + delay, randf_range(2.0, 3.3),
				SILVER.lerp(Color.WHITE, randf()) * randf_range(0.55, 1.0), randf_range(1.5, 2.6))
	# Real sparks that bounce off the lower lines and stay lying on the letters.
	if not _show._message.is_empty():
		for i in 3:
			var point := edge[randi() % edge.size()]
			if absf(point.x - from_x) / reach * POUR_SPREAD <= elapsed:
				_show._embers.add(point - Vector2(0.0, 4.0), Vector2(randf_range(-90.0, 90.0), randf_range(-130.0, -40.0)),
						SILVER, randf_range(1.3, 2.0), _show.now)


func _find_edge() -> PackedVector2Array:
	if _edge.is_empty():
		_edge = _upper_edge()
	return _edge


## The topmost points of the letters. Without a text there is a straight wire.
func _upper_edge() -> PackedVector2Array:
	var result := PackedVector2Array()
	var size := _show._mask_size
	if not _show._message.is_empty():
		for i in EDGE_COLUMNS:
			var x := int((i + 0.5) * size.x / EDGE_COLUMNS)
			for y in size.y:
				if _show._mask[y * size.x + x] > 127:
					result.append((Vector2(x, y) / Fireworks.MASK_SCALE - _show._view * 0.5) / _show._scale)
					break
	if result.is_empty():
		var half := _half_view()
		for i in EDGE_COLUMNS:
			result.append(Vector2(lerpf(-0.8, 0.8, i / (EDGE_COLUMNS - 1.0)) * half.x, -half.y * 0.4))
	return result


# --- Burning text ------------------------------------------------------------------

## A rocket hits the letters, and the fire spreads from there; see TextFire.
func _launch_fire() -> void:
	if _show._message.is_empty():
		return
	var middle := edge_middle()
	_show._launch(Vector3(middle.x, middle.y, -6.0), Fireworks.Shape.NORMAL, _light_text)


func _light_text(at: Vector3) -> void:
	# The letters may have been dropped while the rocket was on its way.
	if _show._message.is_empty():
		return
	var counting := _show._midnight.is_counting(_show.clock.call())
	_show._text_fire.ignite(_show.now, TextFire.COUNTDOWN_RATE if counting else 1.0)
	_show._flash(at, Fireworks.GOLD, Fireworks.GOLD, 0.8, 0.5)
	for delay: float in [1.2, 3.0, 5.0, 8.0, 11.0]:
		_show._later(delay, _glow.bind(Vector3(0.0, 0.0, -150.0), Fireworks.GOLD * 0.6))
	_show.text_lit.emit()


# --- Battery on the ground ---------------------------------------------------------

## Comets that rise from the lower edge like a fan, from left to right and back again.
func _fire_battery() -> void:
	const SHOTS := 13
	var colors := _show._shells._contrasting_pair()
	# The flames of each pass light the smoke low in the sky.
	for i in 2:
		_show._later(1.45 * i + 0.1, _glow.bind(Vector3(0.0, _half_view().y * 0.6, -200.0), colors[i]))
	for i in SHOTS * 2 - 1:
		var back := i >= SHOTS
		var step := i if not back else 2 * (SHOTS - 1) - i
		_show._later(0.12 * i, _shoot.bind(2.0 * step / (SHOTS - 1) - 1.0, colors[int(back)], i % 2 == 0))


## `lean` runs from -1 (far left) to 1 (far right).
func _shoot(lean: float, color: Color, audible: bool) -> void:
	const KIND := Fireworks.Kind.COMET
	const Z := -200.0
	var half := _half_view() / _show._perspective(Z)
	var from := Vector3(lean * half.x * 0.25, half.y + 20.0, Z)
	var target := Vector3(lean * half.x * 0.88, half.y * (1.0 - 1.65 * cos(lean * 0.95)), Z)
	var duration := randf_range(1.35, 1.5)
	var k := Fireworks.DRAG[KIND]
	var g := Fireworks.GRAVITY[KIND]
	var v := Ballistics.velocity_to_reach(from, target, k, g, duration)
	_show._spawn(KIND, from, v, _show.now, duration, color.lerp(Color.WHITE, 0.15) * 1.5, 7.5)
	for i in 40:
		var t := duration * (i + randf()) / 40.0
		_show._spawn(Fireworks.Kind.DUST, Ballistics.position(from, v, k, g, t),
				Ballistics.velocity(v, k, g, t) * 0.12 + _show._random_direction() * randf_range(10.0, 45.0),
				_show.now + t, randf_range(0.5, 1.3), color.lerp(Fireworks.GOLD, 0.6), randf_range(1.6, 2.8))
	if audible:
		_show.rocket_launched.emit(Fireworks.Flight.DRAWN, duration, 1.0 - Z / 600.0)


# --- Figures -----------------------------------------------------------------------

## A butterfly or a snowflake, in turns. Like the heart, all stars share one drag, so
## the figure keeps its shape as it grows, but it frays as it sinks.
func _burst_figure(at: Vector3) -> void:
	_butterfly = not _butterfly
	var size := randf_range(0.95, 1.2)
	if _butterfly:
		var pair := _show._shells._contrasting_pair()
		_burst_butterfly(at, pair[0], size, 1.0, pair[1])
	else:
		var ice := Color(0.45, 0.8, 1.0)
		var pose := Basis(Vector3.UP, randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, randf() * TAU)
		_open_figure(at, snowflake(ice), pose, size, ice, 1.0)


## `power` is how strongly it lights the sky and sounds. The spots on the wings get a
## colour far from that of the wings when none is given.
func _burst_butterfly(at: Vector3, wing: Color, size: float, power: float, spots := Color.TRANSPARENT) -> void:
	if spots == Color.TRANSPARENT:
		spots = Color.from_hsv(fposmod(wing.h + 0.42, 1.0), 0.8, 1.0)
	var pose := Basis(Vector3.UP, randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, randf_range(-0.35, 0.35))
	_open_figure(at, butterfly(wing, spots), pose, size, wing, power)


func _open_figure(at: Vector3, stars: Array[Dictionary], pose: Basis, size: float, light: Color, power: float) -> void:
	var speed := 340.0 * size * Fireworks.DRAG[Fireworks.Kind.FIGURE]
	for star in stars:
		var v := pose * Vector3(star.at.x, star.at.y, 0.0) * speed * randf_range(0.99, 1.01)
		_show._figure_star(at, v, 3.4, star.color.lerp(Color.WHITE, 0.15), lerpf(0.9, 1.4, minf(size, 1.0)))
	_show._flash(at, light, light, 1.2, power)
	_show.shell_burst.emit(power, 1.0 - at.z / 600.0)


## Two wings on both sides, a body and feelers, within a circle of radius 1.
static func butterfly(wing: Color, spots: Color) -> Array[Dictionary]:
	var stars: Array[Dictionary] = []
	var body := Color(1.0, 0.92, 0.75)
	for side: float in [-1.0, 1.0]:
		# Direction, length, width and the number of stars on the outline.
		for lobe: Array in [[-0.72, 1.0, 0.36, 36], [0.72, 0.74, 0.27, 26]]:
			var along := Vector2.from_angle(lobe[0])
			for ring: Vector2 in [Vector2(1.0, 1.0), Vector2(0.5, 0.45)]:
				var count := int(lobe[3] * ring.y)
				for i in count:
					var a := TAU * (i + 0.5) / count
					# A drop with its tip at the body.
					var drop := Vector2((1.0 - cos(a)) * 0.5, sin(a) * sin(a * 0.5))
					if ring.x < 1.0:
						drop = Vector2(0.62, 0.0) + (drop - Vector2(0.62, 0.0)) * ring.x
					var p := along * drop.x * float(lobe[1]) + along.orthogonal() * drop.y * float(lobe[2])
					stars.append({at = Vector2((p.x + 0.04) * side, p.y), color = wing if ring.x == 1.0 else spots})
		for i in range(1, 7):
			var t := i / 6.0
			stars.append({at = Vector2(side * 0.24 * t * t, -0.26 - 0.44 * t), color = body})
	for i in 11:
		stars.append({at = Vector2(0.0, lerpf(-0.26, 0.44, i / 10.0)), color = body})
	return stars


## Six arms with two pairs of branches, within a circle of radius 1.
static func snowflake(ice: Color) -> Array[Dictionary]:
	var stars: Array[Dictionary] = [{at = Vector2.ZERO, color = Color.WHITE}]
	for arm in 6:
		var angle := TAU * arm / 6.0
		var along := Vector2.from_angle(angle)
		for i in range(1, 13):
			stars.append({at = along * i / 12.0, color = Color.WHITE.lerp(ice, i / 12.0)})
		for branch: Vector2 in [Vector2(0.42, 0.26), Vector2(0.68, 0.24)]:
			for side: float in [-1.0, 1.0]:
				for i in range(1, 5):
					var out := Vector2.from_angle(angle + side * PI / 3.0) * branch.y * i / 4.0
					stars.append({at = along * branch.x + out, color = ice})
	return stars


# --- Spinning sun ------------------------------------------------------------------

## Four nozzles on the rim throw sparks along the tangent. As the powder runs out, the
## wheel slows down and the sparks grow fewer, shorter and redder.
func _spin_wheel(at: Vector3) -> void:
	const NOZZLES := 4
	const SPARKS := 1100
	const RIM := 42.0
	const SLOWING := 2.4
	const HUB := Fireworks.Kind.SWIRL
	var spin := randf_range(7.0, 8.5) * (1.0 if randf() < 0.5 else -1.0)
	var speed := minf(_half_view().x * 1.4, 560.0)
	var start := randf() * TAU
	for i in SPARKS:
		# Ever fewer towards the end.
		var moment := 1.0 - sqrt(1.0 - randf())
		var t := moment * WHEEL_SECONDS
		var angle := start + TAU * (i % NOZZLES) / NOZZLES + spin * SLOWING * (1.0 - exp(-t / SLOWING))
		var out := Vector3(cos(angle), sin(angle), 0.0)
		var tangent := Vector3(-out.y, out.x, 0.0) * signf(spin)
		var hub := Ballistics.position(at, Vector3.ZERO, Fireworks.DRAG[HUB], Fireworks.GRAVITY[HUB], t)
		var v := (tangent * 0.85 + out * 0.5) * speed * lerpf(1.0, 0.3, moment) * randf_range(0.85, 1.0) \
				+ _show._random_direction() * 14.0
		v.z = 0.0
		var color := Color(1.0, 0.82, 0.45).lerp(Color(1.0, 0.36, 0.1), moment)
		_show._spawn(Fireworks.Kind.DRIP, hub + out * RIM, v, _show.now + t, randf_range(0.6, 1.4) * lerpf(1.0, 0.7, moment),
				color.lerp(Color.WHITE, randf_range(0.0, 0.35)), randf_range(1.8, 3.2))
	_show._spawn(HUB, at, Vector3.ZERO, _show.now, WHEEL_SECONDS * 1.05, Color(1.0, 0.75, 0.4), 8.0)
	_show._flash(at, Fireworks.GOLD, Fireworks.GOLD, 2.6, 0.8)
	_show.wheel_lit.emit(1.0 - at.z / 600.0)


# --- Dud ---------------------------------------------------------------------------

## Only a puff at the top, and the shell drops. It goes off after all, a moment later.
func _fizzle(at: Vector3) -> void:
	const KIND := Fireworks.Kind.ROCKET
	var k := Fireworks.DRAG[KIND]
	var g := Fireworks.GRAVITY[KIND]
	var v := Vector3(randf_range(-45.0, 45.0), 0.0, 0.0)
	for i in 18:
		_show._spawn(Fireworks.Kind.EMBER, at, _show._random_direction() * randf_range(30.0, 130.0), _show.now,
				randf_range(0.2, 0.6), Fireworks.GOLD * 0.7, randf_range(1.2, 2.0))
	var index := _show._spawn(KIND, at, v, _show.now, DUD_SECONDS * 2.0, Fireworks.GOLD * 0.35, 2.0)
	_show._end[index] = DUD_SECONDS
	_show._write_motion(index)
	for i in 24:
		var t := DUD_SECONDS * i / 24.0
		_show._smoke(Ballistics.position(at, v, k, g, t), Ballistics.velocity(v, k, g, t), _show.now + t, 0.8)
	_show.rocket_fizzled.emit()
	_show._later(DUD_SECONDS, _burst_giant.bind(Ballistics.position(at, v, k, g, DUD_SECONDS)))


func _burst_giant(at: Vector3) -> void:
	var half := _half_view()
	var radius := clampf(minf(half.x, half.y) * 1.8, 560.0, 860.0)
	var colors := _show._shells._contrasting_pair()
	for i in 300:
		_show._star(Fireworks.Kind.CHRYSANTHEMUM, at,
				_show._sphere_direction(i, 300) * radius * Fireworks.DRAG[Fireworks.Kind.CHRYSANTHEMUM] * randf_range(0.94, 1.04),
				3.8, colors[0], 1.7)
	for i in 180:
		_show._star(Fireworks.Kind.PEONY, at,
				_show._sphere_direction(i, 180) * radius * 0.6 * Fireworks.DRAG[Fireworks.Kind.PEONY],
				3.0, colors[1], 1.6)
	for i in 120:
		_show._star(Fireworks.Kind.CRACKLE, at,
				_show._sphere_direction(i, 120) * radius * 0.35 * Fireworks.DRAG[Fireworks.Kind.CRACKLE],
				2.5, Color(1.0, 0.95, 0.85), 1.5)
	_show._flash(at, colors[0], colors[0].lerp(colors[1], 0.3), 2.6, 1.9, 1.9)
	_show._spawn(Fireworks.Kind.FLASH, at, Vector3.ZERO, _show.now, 0.8, Color(1.0, 0.95, 0.85), 150.0)
	_show.giant_burst.emit()


# --- Flares on parachutes ------------------------------------------------------------

## Bright lights that sink slowly. Those in front of the text light the letters, those
## behind it show them as silhouettes, and all of them light their own smoke.
func _drop_flares(at: Vector3) -> void:
	const KIND := Fireworks.Kind.FLARE
	const FLARES := 4
	var k := Fireworks.DRAG[KIND]
	var g := Fireworks.GRAVITY[KIND]
	var color: Color = [Color(1.0, 0.93, 0.8), Color(1.0, 0.78, 0.5), Color(1.0, 0.36, 0.28), Color(0.6, 1.0, 0.7)].pick_random()
	var width := minf(_half_view().x * 0.62, 480.0)
	var first := randi() % 2
	for i in FLARES:
		# Side by side, by turns in front of the text and behind it.
		var way := Vector3(lerpf(-width, width, i / (FLARES - 1.0)) + randf_range(-40.0, 40.0), randf_range(-70.0, 50.0),
				(150.0 if (i + first) % 2 == 0 else -170.0) - at.z)
		way.x -= at.x * 0.5
		var v := way * k
		var burn := FLARE_SECONDS * randf_range(0.88, 1.0)
		_show._spawn(KIND, at, v, _show.now, burn, color.lerp(Color.WHITE, 0.35) * 1.5, 9.0)
		_show._add_light({time = _show.now, position = at, velocity = v, burn = burn, color = color, power = 0.42, reach = 0.62})
		for j in int(burn * 5.0):
			var t := (j + randf()) / 5.0
			var spot := Ballistics.position(at, v, k, g, t)
			_show._smoke(spot, Vector3.ZERO, _show.now + t, 1.5)
			# Burning drops fall off the flare.
			_show._spawn(Fireworks.Kind.DRIP, spot, _show._random_direction() * 22.0, _show.now + t,
					randf_range(0.4, 0.9), color.lerp(Fireworks.GOLD, 0.5) * 0.8, randf_range(1.2, 2.0))
	_show._flash(at, color, color, 0.8, 0.6)
	_show.shell_burst.emit(0.6, 1.0 - at.z / 600.0)


# --- Roman candles -------------------------------------------------------------------

## Tubes at the lower edge toss up balls one after another. The balls fly in the plane
## of the text and bounce off the letters.
func _light_candles() -> void:
	const SHOTS := 20
	const TUBES: Array[float] = [-0.94, 0.94, -0.5, 0.5, 0.0]
	var colors := Fireworks.PALETTE.duplicate()
	colors.shuffle()
	for i in SHOTS:
		var color: Color = colors[i % colors.size()]
		_show._later(0.23 * i, _toss_ball.bind(TUBES[i % TUBES.size()], color))
		if i % 5 == 0:
			_show._later(0.23 * i, _glow.bind(Vector3(0.0, _half_view().y * 0.7, -100.0), color))


## `place` runs from -1 (left edge) to 1 (right edge).
func _toss_ball(place: float, color: Color) -> void:
	const KIND := Fireworks.Kind.BALL
	var half := _half_view()
	var from := Vector3(place * half.x, half.y + 12.0, 2.0)
	# Aimed over the text, at the top of the letters. Many a ball hits them from below.
	var edge := _find_edge()
	var aim := edge[randi() % edge.size()]
	for i in 2:
		var other := edge[randi() % edge.size()]
		if absf(other.x - from.x) < absf(aim.x - from.x):
			aim = other
	var v := Ballistics.velocity_to_reach(from, Vector3(aim.x, aim.y, from.z),
			Fireworks.DRAG[KIND], Fireworks.GRAVITY[KIND], randf_range(2.2, 2.5))
	for i in 14:
		_show._spawn(Fireworks.Kind.EMBER, from, v * randf_range(0.1, 0.5) + _show._random_direction() * 60.0,
				_show.now, randf_range(0.3, 0.8), Fireworks.GOLD, randf_range(1.3, 2.2))
	_show.candle_popped.emit()
	_fly_ball(from, v, _show.now, BALL_SECONDS, color)


## Flies until the next letter in the way. The bounce is worked out when it happens.
func _fly_ball(from: Vector3, v: Vector3, birth: float, burn: float, color: Color) -> void:
	const KIND := Fireworks.Kind.BALL
	var k := Fireworks.DRAG[KIND]
	var g := Fireworks.GRAVITY[KIND]
	var floor_y := _half_view().y + 80.0
	var at := from
	var speed := v
	var t := 0.0
	var normal := Vector2.ZERO
	while t < burn and at.y < floor_y:
		# A few units at a time, so that no letter is jumped over.
		var next_t := t + 4.0 / maxf(speed.length(), 100.0)
		var next := Ballistics.position(from, v, k, g, next_t)
		var way_out := _way_out(Vector2(next.x, next.y))
		if way_out.x * speed.x + way_out.y * speed.y < 0.0:
			normal = way_out
			break
		at = next
		t = next_t
		speed = Ballistics.velocity(v, k, g, t)
	var index := _show._spawn(KIND, from, v, birth, burn, color.lerp(Color.WHITE, 0.1) * 1.4, 8.0)
	_show._end[index] = minf(t, burn)
	_show._write_motion(index)
	if normal != Vector2.ZERO:
		var hit := birth + t
		_show._later(hit - _show.now, _bounce_ball.bind(at, bounce(speed, normal), hit, burn - t, color))


static func bounce(v: Vector3, normal: Vector2) -> Vector3:
	var flat := Vector2(v.x, v.y)
	var inward := normal * flat.dot(normal)
	flat = (flat - inward) * BALL_GLIDE - inward * BALL_BOUNCE
	return Vector3(flat.x, flat.y, 0.0)


func _bounce_ball(at: Vector3, v: Vector3, birth: float, burn: float, color: Color) -> void:
	var speed := v.length()
	if speed > 130.0:
		_show.text_hit.emit()
		_show._spawn(Fireworks.Kind.FLASH, at, Vector3.ZERO, _show.now, 0.2, color.lerp(Color.WHITE, 0.5), 9.0)
		for i in 6:
			_show._spawn(Fireworks.Kind.FRAGMENT, at, v * 0.4 + _show._random_direction() * randf_range(60.0, 190.0),
					_show.now, randf_range(0.4, 0.9), color.lerp(Color.WHITE, 0.3), randf_range(1.4, 2.2))
	if speed < BALL_REST_SPEED or burn < 0.1:
		# What is left of it stays glowing on the letters.
		for i in 3:
			_show._embers.add(Vector2(at.x, at.y), Vector2(v.x, v.y) + Vector2(randf_range(-30.0, 30.0), -20.0),
					color, randf_range(1.6, 2.4), _show.now)
		return
	_fly_ball(at, v, birth, burn, color)


## The direction away from the letters that a ball at this place touches, or zero.
func _way_out(at: Vector2) -> Vector2:
	const SAMPLES := 12
	var sum := Vector2.ZERO
	var touching := _show._is_letter(at)
	for i in SAMPLES:
		var out := Vector2.from_angle(TAU * i / SAMPLES)
		if _show._is_letter(at + out * BALL_RADIUS):
			touching = true
			sum -= out
	if not touching:
		return Vector2.ZERO
	return sum.normalized() if sum.length_squared() > 0.01 else Vector2.UP
