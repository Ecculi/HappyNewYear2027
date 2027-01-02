class_name Midnight
extends RefCounted
## The turn of the year. The sky gets busier during the last hour. The last ten seconds
## are counted down with figures of stars, at midnight the sparks of the great burst
## gather into the new year, and a finale of a few minutes follows. All the figures sink
## as they burn, like the stars of any other shell. The
## last minute of it is the barrage. Then the fortunes for the new year float down, and
## four rockets write the new year once more. They come back every other minute from
## then on.
##
## Everything follows the local wall clock, so a show that is opened in the middle
## joins the others at the right moment.

## The part that belongs to this class alone, in seconds from midnight.
const BEGIN := -12.0
# Chosen so that the whole program, with the countdown, takes four minutes.
const BARRAGE_FROM := 126.6
# The last great shell before the barrage, and the breath before that.
const FINISH_AT := BARRAGE_FROM - 10.0
const BREATH_FROM := FINISH_AT - 5.5
const BARRAGE_END := BARRAGE_FROM + Barrage.SECONDS
# The great shell and the rainbows that end the barrage have the sky for themselves.
const FORTUNES_FROM := BARRAGE_END + Barrage.FINISH_SECONDS
const YEAR_ROCKETS_FROM := FORTUNES_FROM + Fortunes.SECONDS
const END := YEAR_ROCKETS_FROM + YearRockets.SECONDS
# The sky stays dark this long after the last spark, so that the end is noticed.
const REST_SECONDS := 2.0
# After the program the four rockets rise again at this second of every other minute,
# between the show of the minute and its quiet end.
const REPEAT_EVERY := 120.0
const REPEAT_AT := 35.0
# The sky calms down this long before them, so that the figures can be read.
const CALM_SECONDS := 2.5
const COUNT_FROM := 10
const LIGHT_TEXT_AT := BEGIN + 0.05
const HEARTS_AT := 39.5
const PIERCED_HEART_AT := 48.0
const RAINBOWS_AT := 64.5
# No rockets rise for this long before them.
const RAINBOWS_BREATH := 3.0
const HOUR := 3600.0
# How long the sky calms down after the finale.
const AFTERGLOW := 600.0
# An event missed by more than this, as in a tab that was asleep, is left out.
const MAX_DELAY := 0.8
# The sparks of the great burst fly this long before they turn towards the new year.
const GATHER_SECONDS := 1.3
const YEAR_SECONDS := 5.2

# It burns evenly and sinks with a short tail, every spark at a speed of its own.
const KIND := Fireworks.Kind.FIGURE
const WHITE := Color(1.0, 0.95, 0.85)
# From one figure to the next, in heights of a figure.
const ADVANCE := 0.82

var _show: Fireworks
## Midnight on the clock of the show, and the year that begins then.
var _strike := INF
var _year := 0
var _previewing := false
var _barrage: Barrage
var _rainbow_waves: RainbowWaves
var _hearts: HeartsAndSmiles
var _pierced_heart: PiercedHeart
var _last := -INF
# The sky has been calmed for the year rockets that come next.
var _calmed := false
# Events of the program: {time, action}, in the order of time.
var _program: Array[Dictionary] = []


func _init(show: Fireworks) -> void:
	_show = show
	_barrage = Barrage.new(show)
	_rainbow_waves = RainbowWaves.new(show, _barrage)
	_hearts = HeartsAndSmiles.new(show, _barrage)
	_pierced_heart = PiercedHeart.new(show, _barrage)
	_build_program()


## The year whose beginning is the closest one to this local time.
static func nearest_year(local: float) -> int:
	return Time.get_datetime_dict_from_unix_time(int(local + 182.0 * 86400.0)).year


static func start_of(year: int) -> float:
	return Time.get_unix_time_from_datetime_dict({year = year, month = 1, day = 1, hour = 0, minute = 0, second = 0})


## Whole days from this moment to the first one at the same time of day when the program
## of the new year is over; 0 if it already is. Without a `year` it is the nearest one.
static func days_until_over(clock: float, time_zone: float, year := nearest_year(clock + time_zone)) -> int:
	var over := start_of(year) - time_zone + END + REST_SECONDS
	return maxi(ceili((over - clock) / 86400.0), 0)


## Call when a show starts.
func begin(clock: float) -> void:
	_year = nearest_year(clock + _show.time_zone)
	_strike = start_of(_year) - _show.time_zone
	_previewing = false
	_barrage.reset()
	_calmed = false
	_last = clock - _strike


## Midnight comes in a moment, or for testing the program goes on from another `time`.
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


## The silence right after the program.
func is_resting(clock: float) -> bool:
	return age(clock) >= END and age(clock) < END + REST_SECONDS


## Seconds left of the program, 0 when it is not running.
func seconds_left(clock: float) -> float:
	return END - age(clock) if is_active(clock) else 0.0


## Whether the real program is over, so that it can be played once more, also in the
## middle of a replay.
func can_replay(clock: float) -> bool:
	return days_until_over(clock, _show.time_zone) == 0


## Whether the program is played as a replay or a test.
func is_previewing() -> bool:
	return _previewing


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
		return lerpf(0.45, 0.4, t / END)
	return lerpf(0.5, 1.0, (t - END) / AFTERGLOW)


func advance(clock: float) -> void:
	# A show that is left open goes on to the next new year.
	if not _previewing and nearest_year(clock + _show.time_zone) != _year:
		begin(clock)
	var t := age(clock)
	if _previewing and t >= END + REST_SECONDS:
		begin(clock)
		return
	for event in _program:
		if event.time > _last and event.time <= t and t - event.time < MAX_DELAY:
			event.action.call()
	if t >= BARRAGE_FROM and t < BARRAGE_END:
		_barrage.advance(t - BARRAGE_FROM)
	_repeat_year(t)
	_last = t


## Seconds until the sky must be calm for the next year rockets, INF if none are coming.
func until_repeat(clock: float) -> float:
	var t := age(clock)
	if _previewing or t < END:
		return INF
	return _repeat_after(t + CALM_SECONDS) - CALM_SECONDS - t


## The time of the first repeat after `t`, but not right after the program.
static func _repeat_after(t: float) -> float:
	var from := maxf(t, YEAR_ROCKETS_FROM + REPEAT_EVERY * 0.5)
	return ceilf((from - REPEAT_AT) / REPEAT_EVERY) * REPEAT_EVERY + REPEAT_AT


func _repeat_year(t: float) -> void:
	if _last < END or t - _last >= MAX_DELAY:
		_calmed = false
		return
	# The opening number of a show is left in peace.
	if _repeat_after(_last + CALM_SECONDS) <= t + CALM_SECONDS and _show._launch_count > 0:
		_calmed = true
		_calm_sky()
	if _calmed and _repeat_after(_last) <= t:
		_calmed = false
		_launch_year()


func _build_program() -> void:
	# The rocket hits the text as the countdown begins.
	_at(LIGHT_TEXT_AT, func() -> void: _show._showpieces.launch(Showpieces.Piece.FIRE))
	for number in range(COUNT_FROM, 0, -1):
		_at(-number, _count.bind(number))
	_at(-Fireworks.COMET_SECONDS, _comets)
	_at(0.0, _strike_midnight)
	_at(9.0, _volley.bind(Shells.Type.PALM, 0.0))
	_at(13.0, _corkscrews)
	_at(17.0, _volley.bind(Shells.Type.STROBE, 0.3))
	_at(22.0, func() -> void:
		_show._salvo.launch()
		_show._next_launch = _show.now + Salvo.SECONDS)
	_at(35.0, _volley.bind(Shells.Type.CROSSETTE, 0.0))
	_at(HEARTS_AT, func() -> void:
		_hearts.launch()
		# The ordinary rockets wait for the pierced heart too.
		_show._next_launch = _show.now + PIERCED_HEART_AT - HEARTS_AT + PiercedHeart.SECONDS
		_show._next_far = INF)
	_at(PIERCED_HEART_AT, func() -> void:
		_pierced_heart.launch()
		_show._next_launch = _show.now + PiercedHeart.SECONDS
		_show._next_far = INF)
	_at(PIERCED_HEART_AT + PiercedHeart.SECONDS, _corkscrews)
	_at(57.0, _volley.bind(Shells.Type.SHELL_OF_SHELLS, 0.3))
	_at(60.5, _volley.bind(Shells.Type.FISH, 0.0))
	_at(RAINBOWS_AT - RAINBOWS_BREATH, func() -> void:
		_show._next_launch = _show.now + RAINBOWS_BREATH + RainbowWaves.SECONDS
		_show._next_far = INF)
	_at(RAINBOWS_AT, func() -> void:
		_rainbow_waves.launch()
		_show._next_launch = _show.now + RainbowWaves.SECONDS)
	_at(79.0, _volley.bind(Shells.Type.COLOR_CHANGE, 0.2))
	_at(83.0, _corkscrews)
	_at(86.5, _volley.bind(Shells.Type.KAMURO, 0.35))
	_at(91.0, _volley.bind(Shells.Type.CROSSETTE, 0.0))
	# Closer and closer together towards the end.
	_at(94.5, _volley.bind(Shells.Type.RAINBOW, 0.2))
	_at(98.0, _corkscrews)
	_at(101.0, _volley.bind(Shells.Type.SATURN, 0.0))
	_at(104.0, _volley.bind(Shells.Type.PALM, 0.15))
	_at(107.0, _volley.bind(Shells.Type.CROSSETTE, 0.0))
	# A breath before the last one.
	_at(BREATH_FROM, func() -> void: _show._next_launch = _show.now + BARRAGE_FROM - BREATH_FROM)
	_at(FINISH_AT - Fireworks.COMET_SECONDS, _comets)
	_at(FINISH_AT, _finish)
	_at(BARRAGE_END, func() -> void:
		_barrage.finish()
		_show._next_launch = _show.now + Barrage.FINISH_SECONDS)
	# The ordinary rockets go on meanwhile, so that the text stands out against them.
	_at(FORTUNES_FROM, func() -> void:
		if not _show.wave_page:
			_show._fortunes.launch()
		_show._next_launch = _show.now)
	_at(YEAR_ROCKETS_FROM - CALM_SECONDS, _calm_sky)
	_at(YEAR_ROCKETS_FROM, _launch_year)


func _at(time: float, action: Callable) -> void:
	_program.append({time = time, action = action})


# --- The events ----------------------------------------------------------------

func _calm_sky() -> void:
	_show._next_launch = _show.now + CALM_SECONDS + YearRockets.SECONDS
	_show._next_far = INF


func _launch_year() -> void:
	_show._year_rockets.launch(_year)
	_show._next_launch = _show.now + YearRockets.SECONDS


func _comets() -> void:
	for side: float in [0.0, -1.0, 1.0]:
		_show._launch_comet(Fireworks.COMET_SECONDS, side)


## A figure that sinks and burns out while the next one opens above it.
func _count(number: int) -> void:
	var half := _half()
	var height := minf(half.y * 0.8, half.x * 1.05)
	var at := Vector3(0.0, -half.y * 0.12, 50.0)
	# From blue through green and gold to red.
	var color := Color.from_hsv(lerpf(0.0, 0.58, (number - 1.0) / (COUNT_FROM - 1.0)), 0.75, 1.0)
	for point in write(str(number), height, 9.0):
		var out := Vector3(point.x, point.y, 0.0)
		# It opens from half its size, so it can be read at once.
		_show._spawn(KIND, at + out * 0.5, out * 0.6 * Fireworks.DRAG[KIND] * randf_range(0.97, 1.03) + _stray(), _show.now,
				burn_time(0.7, 1.6), color.lerp(Color.WHITE, randf() * 0.3), randf_range(3.6, 4.8))
	_show._flash(Vector3(at.x, at.y, -150.0), color, color, 0.45, 0.8, 1.0, 0.5)
	_show.shell_burst.emit(0.6, 0.8)


func _strike_midnight() -> void:
	_show._burst_giant()
	_show.drop_text_at_midnight()
	_gather()
	_show._next_launch = _show.now + GATHER_SECONDS + YEAR_SECONDS - 1.5


## Sparks fly apart from the middle of the great burst, turn around and form the new
## year. All of it is known in advance, so it is spawned at once.
func _gather() -> void:
	const SPARK := Fireworks.Kind.DRIFT
	var half := _half()
	var height := minf(half.y * 0.72, half.x * 0.56)
	var points := write(str(_year), height, 10.0)
	var sources := PackedVector3Array()
	for i in 200:
		var from := Vector3(0.0, -60.0, 50.0)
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
		# High up, because the year sinks a good way while it burns.
		var target := Vector3(points[i].x, points[i].y - half.y * 0.42, 50.0)
		# The drag alone would bring the star to its place; gravity pulls it down meanwhile.
		_show._spawn(KIND, from, (target - from) * Fireworks.DRAG[KIND] + _stray(), birth, burn_time(0.45, 1.0) * YEAR_SECONDS,
				WHITE.lerp(Fireworks.GOLD, randf() * 0.35), randf_range(4.0, 5.2))


## The sparks of a figure go out one by one: a few early and most of them near the end.
static func burn_time(shortest: float, longest: float) -> float:
	return lerpf(shortest, longest, sqrt(randf()))


## No two sparks fly quite alike, so the figures fray as they fall.
func _stray() -> Vector3:
	return Vector3(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0), 0.0)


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
	_gather()
	_show._next_launch = _show.now + BARRAGE_FROM - FINISH_AT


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
