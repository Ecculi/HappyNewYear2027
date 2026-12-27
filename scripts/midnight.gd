class_name Midnight
extends RefCounted
## The turn of the year. The sky gets busier during the last hour. The old year hangs
## in the sky while the last ten seconds are counted down, breaks at midnight into
## sparks that gather into the new year, and a finale of a few minutes follows. The very
## last minute of it is the barrage.
##
## Everything follows the local wall clock, so a show that is opened in the middle
## joins the others at the right moment.

## The part that belongs to this class alone, in seconds from midnight.
const BEGIN := -12.0
const BARRAGE_FROM := 150.0
const BARRAGE_END := BARRAGE_FROM + Barrage.SECONDS
# The great shell and the rainbows that end the barrage have the sky for themselves.
const END := BARRAGE_END + Barrage.FINISH_SECONDS
const COUNT_FROM := 10
const HOUR := 3600.0
# How long the sky calms down after the finale.
const AFTERGLOW := 600.0
# An event missed by more than this, as in a tab that was asleep, is left out.
const MAX_DELAY := 0.8
# The sparks of the old year fly this long before they turn towards the new one.
const GATHER_SECONDS := 1.3
const YEAR_SECONDS := 7.0
const LAST_YEAR_SECONDS := 6.0

const KIND := Fireworks.Kind.GLYPH
const WHITE := Color(1.0, 0.95, 0.85)
# From one figure to the next, in heights of a figure.
const ADVANCE := 0.82

var _show: Fireworks
## Midnight on the clock of the show, and the year that begins then.
var _strike := INF
var _year := 0
var _previewing := false
var _barrage: Barrage
var _last := -INF
# Events of the program: {time, action}, in the order of time.
var _program: Array[Dictionary] = []
# The stars of the old year while it is in the sky.
var _old_year := PackedInt32Array()


func _init(show: Fireworks) -> void:
	_show = show
	_barrage = Barrage.new(show)
	_build_program()


## The year whose beginning is the closest one to this local time.
static func nearest_year(local: float) -> int:
	return Time.get_datetime_dict_from_unix_time(int(local + 182.0 * 86400.0)).year


static func start_of(year: int) -> float:
	return Time.get_unix_time_from_datetime_dict({year = year, month = 1, day = 1, hour = 0, minute = 0, second = 0})


## Call when a show starts.
func begin(clock: float) -> void:
	_year = nearest_year(clock + _show.time_zone)
	_strike = start_of(_year) - _show.time_zone
	_previewing = false
	_old_year.clear()
	_barrage.reset()
	_last = clock - _strike


## For testing: midnight comes in a moment, or the program goes on from another `time`.
func preview(clock: float, time := BEGIN) -> void:
	begin(clock)
	_strike = clock - time
	_last = time
	_previewing = true


## Seconds from midnight, negative before it.
func age(clock: float) -> float:
	return clock - _strike


func is_active(clock: float) -> bool:
	return age(clock) >= BEGIN and age(clock) < END


func is_counting(clock: float) -> bool:
	return age(clock) >= BEGIN and age(clock) < 0.0


## Multiplies the pauses between the ordinary rockets.
func pace(clock: float) -> float:
	var t := age(clock)
	if t < -HOUR or t >= END + AFTERGLOW:
		return 1.0
	if t < 0.0:
		return lerpf(1.0, 0.5, (t + HOUR) / HOUR)
	if t < END:
		return lerpf(0.6, 0.5, t / END)
	return lerpf(0.55, 1.0, (t - END) / AFTERGLOW)


func advance(clock: float) -> void:
	var t := age(clock)
	if _previewing and t >= END:
		begin(clock)
		return
	if is_counting(clock) and t > BEGIN + 0.5 and t < -1.5 and _old_year.is_empty():
		_show_old_year(-t)
	for event in _program:
		if event.time > _last and event.time <= t and t - event.time < MAX_DELAY:
			event.action.call()
	if t >= BARRAGE_FROM and t < BARRAGE_END:
		_barrage.advance(t - BARRAGE_FROM)
	_last = t


func _build_program() -> void:
	for number in range(COUNT_FROM, 0, -1):
		_at(-number, _count.bind(number))
	_at(-Fireworks.COMET_SECONDS, _comets)
	_at(0.0, _strike_midnight)
	# The northern lights are due at every full hour anyway, except in a few time zones.
	_at(8.0, func() -> void:
		if not _show.is_aurora_showing():
			_show.toggle_aurora())
	# The rocket hits the text when the new year fades from the sky.
	_at(6.5, func() -> void: _show._showpieces.launch(Showpieces.Piece.FIRE))
	_at(9.0, _volley.bind(Shells.Type.PALM, 0.0))
	_at(14.0, _corkscrews)
	_at(20.0, _volley.bind(Shells.Type.STROBE, 0.3))
	_at(26.0, func() -> void:
		_show._salvo.launch()
		_show._next_launch = _show.now + Salvo.SECONDS)
	_at(42.0, _volley.bind(Shells.Type.CROSSETTE, 0.0))
	_at(48.0, _corkscrews)
	_at(56.0, _volley.bind(Shells.Type.COLOR_CHANGE, 0.3))
	_at(66.0, _volley.bind(Shells.Type.SATURN, 0.0))
	_at(72.0, _corkscrews)
	_at(80.0, _volley.bind(Shells.Type.SHELL_OF_SHELLS, 0.3))
	_at(90.0, _volley.bind(Shells.Type.FISH, 0.0))
	_at(97.0, _corkscrews)
	_at(104.0, _volley.bind(Shells.Type.PALM, 0.25))
	_at(110.0, _volley.bind(Shells.Type.STROBE, 0.0))
	_at(116.0, _volley.bind(Shells.Type.COLOR_CHANGE, 0.2))
	_at(121.0, _corkscrews)
	_at(124.0, _volley.bind(Shells.Type.KAMURO, 0.35))
	_at(130.0, _volley.bind(Shells.Type.CROSSETTE, 0.0))
	# A breath before the last one.
	_at(134.0, func() -> void: _show._next_launch = _show.now + BARRAGE_FROM - 134.0)
	_at(140.0 - Fireworks.COMET_SECONDS, _comets)
	_at(140.0, _finish)
	_at(BARRAGE_END, func() -> void:
		_barrage.finish()
		_show._next_launch = _show.now + END - BARRAGE_END)


func _at(time: float, action: Callable) -> void:
	_program.append({time = time, action = action})


# --- The events ----------------------------------------------------------------

func _comets() -> void:
	for side: float in [0.0, -1.0, 1.0]:
		_show._launch_comet(Fireworks.COMET_SECONDS, side)


## A figure that is gone before the next one comes.
func _count(number: int) -> void:
	var half := _half()
	var height := minf(half.y * 0.85, half.x * 1.05)
	var at := Vector3(0.0, half.y * 0.14, 50.0)
	# From blue through green and gold to red.
	var color := Color.from_hsv(lerpf(0.0, 0.58, (number - 1.0) / (COUNT_FROM - 1.0)), 0.75, 1.0)
	for point in write(str(number), height, 9.0):
		var out := Vector3(point.x, point.y, 0.0)
		# It opens from half its size, so it can be read at once.
		_show._spawn(KIND, at + out * 0.5, out * 0.5 * Fireworks.DRAG[KIND], _show.now, 0.98,
				color.lerp(Color.WHITE, randf() * 0.3), randf_range(3.6, 4.8))
	_show._flash(Vector3(at.x, at.y, -150.0), color, color, 0.45, 0.8, 1.0, 0.5)
	_show.shell_burst.emit(0.6, 0.8)


func _show_old_year(seconds: float) -> void:
	var half := _half()
	var height := minf(half.y * 0.32, half.x * 0.5)
	var at := Vector3(0.0, -half.y * 0.66, 50.0)
	for point in write(str(_year - 1), height, 8.0):
		var out := Vector3(point.x, point.y, 0.0)
		var index := _show._spawn(KIND, at + out * 0.3, out * 0.7 * Fireworks.DRAG[KIND], _show.now, seconds * 2.0,
				Fireworks.GOLD.lerp(WHITE, randf() * 0.4), randf_range(2.6, 3.4))
		# A little longer than needed: midnight ends it.
		_show._end[index] = seconds + 0.5
		_show._write_motion(index)
		_old_year.append(index)


func _strike_midnight() -> void:
	_show._burst_giant()
	_show._next_launch = _show.now + GATHER_SECONDS + YEAR_SECONDS - 1.5
	var sparks := PackedVector3Array()
	for index in _old_year:
		var age_now := _show.now - _show._birth[index]
		_show._end[index] = age_now
		_show._write_motion(index)
		sparks.append(Ballistics.position(_show._p0[index], _show._v0[index],
				Fireworks.DRAG[KIND], Fireworks.GRAVITY[KIND], age_now))
	_old_year.clear()
	_gather(sparks, YEAR_SECONDS)


## Sparks fly apart from the given places, turn around and form the new year. Without
## places, as when the show was opened too late for the old year, they come from the
## middle of the great burst. All of it is known in advance, so it is spawned at once.
func _gather(places: PackedVector3Array, seconds: float) -> void:
	const SPARK := Fireworks.Kind.DRIFT
	var half := _half()
	var height := minf(half.y * 0.72, half.x * 0.56)
	var points := write(str(_year), height, 10.0)
	var sources := PackedVector3Array()
	for i in maxi(places.size(), 200):
		var from := places[i] if i < places.size() else \
				(places[randi() % places.size()] if not places.is_empty() else Vector3(0.0, -60.0, 50.0))
		var v := _show._random_direction() * randf_range(150.0, 520.0)
		# It stays in front of the text and does not hit it.
		v.z = 0.0
		var index := _show._spawn(SPARK, from, v, _show.now, GATHER_SECONDS * 2.5, Fireworks.GOLD, randf_range(2.4, 3.4))
		_show._end[index] = GATHER_SECONDS
		_show._write_motion(index)
		sources.append(Ballistics.position(from, v, Fireworks.DRAG[SPARK], Fireworks.GRAVITY[SPARK], GATHER_SECONDS))
	var birth := _show.now + GATHER_SECONDS
	for i in points.size():
		var from := sources[i % sources.size()]
		var target := Vector3(points[i].x, points[i].y - half.y * 0.08, 50.0)
		# The drag brings the star to a stop exactly at its place.
		var hold := seconds + randf_range(-0.4, 0.4)
		var color := WHITE.lerp(Fireworks.GOLD, randf() * 0.35)
		var index := _show._spawn(KIND, from, (target - from) * Fireworks.DRAG[KIND], birth, seconds * 1.8, color, randf_range(4.0, 5.2))
		_show._end[index] = hold
		_show._write_motion(index)
		# In the end the figures run down as glitter.
		_show._spawn(Fireworks.Kind.DRIP, target, Vector3(randf_range(-25.0, 25.0), randf_range(-30.0, 20.0), 0.0),
				birth + hold, randf_range(1.2, 2.6), Fireworks.GOLD, randf_range(2.4, 3.6))


## Shells of one kind side by side; `stagger` is the pause between them.
func _volley(type: Shells.Type, stagger: float) -> void:
	var half := _half()
	var count := 3 if half.x > 600.0 else 2
	var z := -280.0
	for i in count:
		var place := lerpf(-0.62, 0.62, float(i) / (count - 1))
		var lift := 0.5 if i % 2 == 1 else 0.28
		var target := Vector3(place * half.x, -lift * half.y, z)
		_show._later(stagger * i, func() -> void:
			_show._launch(target, Fireworks.Shape.NORMAL, func(at: Vector3) -> void: _show._shells.burst(type, at)))


func _corkscrews() -> void:
	_show._corkscrew.launch([Corkscrew.Formation.CROSSING, Corkscrew.Formation.TWINS, Corkscrew.Formation.FLOCK].pick_random())


## The last great shell before the barrage, and the new year once more for those who came late.
func _finish() -> void:
	_show._burst_giant()
	_gather(PackedVector3Array(), LAST_YEAR_SECONDS)
	_show._next_launch = _show.now + BARRAGE_FROM - 140.0


# --- Figures -------------------------------------------------------------------

func _half() -> Vector2:
	return _show._view / _show._scale * 0.5


## Points along the strokes of a number, centred on the origin and about `spacing` apart.
static func write(number: String, height: float, spacing: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in number.length():
		var shift := Vector2((i - (number.length() - 1) * 0.5) * ADVANCE, 0.0)
		points.append_array(sample(_strokes(int(number[i])), shift, height, spacing))
	return points


## Points along the strokes of one letter or figure, moved by `shift` before scaling.
static func sample(strokes: Array[PackedVector2Array], shift: Vector2, height: float, spacing: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for stroke in strokes:
		var curve := Curve2D.new()
		for point in stroke:
			curve.add_point((point + shift) * height)
		var length := curve.get_baked_length()
		var steps := maxi(roundi(length / spacing), 1)
		# The last point of a closed stroke is also its first.
		var closed := stroke[0].distance_to(stroke[-1]) < 0.001
		for j in (steps if closed else steps + 1):
			points.append(curve.sample_baked(length * j / steps))
	return points


## The figures are one high and 0.6 wide around the origin; y points down.
static func _strokes(digit: int) -> Array[PackedVector2Array]:
	match digit:
		0:
			return [_arc(Vector2.ZERO, Vector2(0.3, 0.5), 0.0, 360.0)]
		1:
			return [PackedVector2Array([Vector2(-0.16, -0.3), Vector2(0.06, -0.5), Vector2(0.06, 0.5)])]
		2:
			return [_arc(Vector2(0.0, -0.22), Vector2(0.29, 0.28), 190.0, 395.0)
					+ PackedVector2Array([Vector2(-0.3, 0.5), Vector2(0.3, 0.5)])]
		3:
			return [_arc(Vector2(0.0, -0.25), Vector2(0.26, 0.25), 200.0, 450.0),
					_arc(Vector2(0.0, 0.25), Vector2(0.3, 0.25), 275.0, 515.0)]
		4:
			return [PackedVector2Array([Vector2(0.12, 0.5), Vector2(0.12, -0.5), Vector2(-0.32, 0.2), Vector2(0.32, 0.2)])]
		5:
			return [PackedVector2Array([Vector2(0.26, -0.5), Vector2(-0.22, -0.5), Vector2(-0.25, -0.05)])
					+ _arc(Vector2(0.0, 0.19), Vector2(0.3, 0.31), 218.0, 505.0)]
		6:
			return _six()
		7:
			return [PackedVector2Array([Vector2(-0.3, -0.5), Vector2(0.3, -0.5), Vector2(-0.08, 0.5)])]
		8:
			return [_arc(Vector2(0.0, -0.26), Vector2(0.24, 0.24), 90.0, 450.0),
					_arc(Vector2(0.0, 0.24), Vector2(0.3, 0.26), 280.0, 620.0)]
		_:
			# A six upside down.
			var strokes: Array[PackedVector2Array] = []
			for stroke in _six():
				for i in stroke.size():
					stroke[i] = -stroke[i]
				strokes.append(stroke)
			return strokes


static func _six() -> Array[PackedVector2Array]:
	return [_arc(Vector2(0.0, 0.2), Vector2(0.29, 0.3), 180.0, 540.0),
			_arc(Vector2(0.25, 0.2), Vector2(0.54, 0.7), 186.0, 265.0)]


## Angles in degrees, clockwise on the screen from the right.
static func _arc(center: Vector2, radius: Vector2, from: float, to: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	const STEPS := 32
	for i in STEPS + 1:
		var angle := deg_to_rad(lerpf(from, to, float(i) / STEPS))
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points
