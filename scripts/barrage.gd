class_name Barrage
extends RefCounted
## A minute of utter madness that ends the program of the new year: hundreds of quick
## rockets in fans, sweeps, crossings and walls, faster and faster until the last shell.
##
## The rockets are lighter than the ordinary ones: they have no smoke and fewer sparks,
## and their stars stay behind the text, because every hit would cost a dozen more.

enum Figure { FAN, SWEEP, CROSSING, WALL, CHAOS }

const SECONDS := 60.0
# Rockets per second at the beginning, before the last rush and during it.
const RATE_FROM := 9.0
const RATE_TO := 16.0
const RATE_RUSH := 24.0
const RUSH_SECONDS := 10.0
# From the last great shell until the last rainbow has faded.
const FINISH_SECONDS := 13.0
# Every so often one of the rockets carries a much larger shell.
const HEAVY_EVERY := 14
# A rocket that is late by more than this, as after a pause, is left out.
const MAX_DELAY := 0.5
# There are far more rockets than voices, so only some of them are heard.
const LAUNCH_SOUND_GAP := 0.3
const BOOM_SOUND_GAP := 0.2
const LIGHT_GAP := 0.14

const KIND := Fireworks.Kind.COMET
const WHITE := Color(1.0, 0.95, 0.85)

var _show: Fireworks
# Rockets waiting for their turn: {time, from, to, z, color}. Places are parts of the
# half view, so that the figures fit every screen.
var _shots: Array[Dictionary] = []
var _next_figure := 0.0
var _count := 0
# Dealt like cards, so that all figures turn up before any repeats.
var _deck: Array[Figure] = []
var _last_launch_sound := -INF
var _last_boom_sound := -INF
var _last_light := -INF


func _init(show: Fireworks) -> void:
	_show = show


func reset() -> void:
	_shots.clear()
	_next_figure = 0.0


## Rockets per second at `t` seconds from the beginning.
static func rate(t: float) -> float:
	if t >= SECONDS - RUSH_SECONDS:
		return RATE_RUSH
	return lerpf(RATE_FROM, RATE_TO, t / (SECONDS - RUSH_SECONDS))


## Call on every frame of the barrage, `t` seconds from its beginning.
func advance(t: float) -> void:
	# The ordinary rockets wait until this is over.
	_show._next_launch = maxf(_show._next_launch, _show.now + 1.0)
	if _show.now >= _next_figure:
		_add_figure(1.0 / rate(t))
	while not _shots.is_empty() and _show.now >= _shots[0].time:
		var shot: Dictionary = _shots.pop_front()
		if _show.now - shot.time < MAX_DELAY:
			_launch(shot)


## The last great shell fills the sky, with a ring of shells in the colours of the rainbow.
## Then come rainbow shells: in pairs and alone, and in the end a whole row of them.
func finish() -> void:
	_shots.clear()
	_show._change_color(_show._burst_giant(), _show._pick_turn_color())
	var half := _show._view / _show._scale * 0.5
	const SHELLS := 10
	for i in SHELLS:
		var angle := TAU * i / SHELLS - PI * 0.5
		var spot := Vector3(cos(angle) * half.x * 0.75, sin(angle) * half.y * 0.65 - 40.0, -260.0)
		_show._later(0.6 + 0.12 * i, _show._burst_hour_shell.bind(spot, Color.from_hsv(float(i) / SHELLS, 0.85, 1.0)))
	for shell: Vector3 in [Vector3(-0.55, -0.35, 2.2), Vector3(0.55, -0.35, 2.2), Vector3(0.0, -0.55, 3.2),
			Vector3(-0.7, 0.0, 4.1), Vector3(0.7, 0.0, 4.1), Vector3(-0.3, -0.6, 5.0), Vector3(0.3, -0.6, 5.0)]:
		_rainbow(shell.z, Vector2(shell.x, shell.y), 1.0)
	for i in 5:
		var place := lerpf(-0.8, 0.8, i / 4.0)
		_rainbow(6.8, Vector2(place, -0.55 + 0.45 * place * place), 1.25)


func _rainbow(delay: float, to: Vector2, size: float) -> void:
	_show._later(delay, _launch.bind({from = to.x * 0.6, to = to, z = -300.0, color = WHITE,
			burst = _burst_rainbow.bind(size)}))


# --- Figures -------------------------------------------------------------------

func _add_figure(gap: float) -> void:
	if _deck.is_empty():
		_deck.assign(Figure.values())
		_deck.shuffle()
	var start := _show.now
	var side := 1.0 if randf() < 0.5 else -1.0
	var color: Color = Fireworks.PALETTE.pick_random()
	var second: Color = Fireworks.PALETTE.pick_random()
	var z := randf_range(-420.0, -220.0)
	var count := 0
	match _deck.pop_back():
		Figure.FAN:
			# All at once from one place.
			count = 9
			var from := randf_range(-0.5, 0.5)
			for i in count:
				var angle := lerpf(-1.0, 1.0, float(i) / (count - 1))
				_add(start, from, Vector2(clampf(from + angle * 0.95, -0.95, 0.95), -0.75 + 0.6 * angle * angle), z,
						color if i % 2 == 0 else second)
		Figure.SWEEP:
			# From one edge to the other, leaning the way it goes.
			count = 14
			for i in count:
				var place := side * lerpf(-0.95, 0.8, float(i) / (count - 1))
				_add(start + gap * i, place, Vector2(place + side * 0.15, randf_range(-0.7, -0.4)), z,
						Color.from_hsv(float(i) / count, 0.8, 1.0))
		Figure.CROSSING:
			# In pairs from both lower corners, higher and higher.
			count = 12
			for i in count:
				var from := 0.95 if i % 2 == 0 else -0.95
				var step := floorf(i * 0.5) / (count * 0.5 - 1.0)
				_add(start + gap * 2.0 * floorf(i * 0.5), from,
						Vector2(-from * lerpf(0.9, 0.2, step), lerpf(0.0, -0.8, step)), z, color if i % 2 == 0 else second)
		Figure.WALL:
			# A row that opens side by side at the same moment.
			count = 8
			var height := randf_range(-0.7, -0.2)
			for i in count:
				var place := lerpf(-0.88, 0.88, float(i) / (count - 1))
				_add(start, place, Vector2(place, height), z, color if i % 2 == 0 else second)
		Figure.CHAOS:
			count = 16
			for i in count:
				_add(start + gap * i, randf_range(-1.0, 1.0), Vector2(randf_range(-0.92, 0.92), randf_range(-0.85, 0.3)),
						randf_range(-1300.0, -200.0), Fireworks.PALETTE.pick_random())
	_next_figure = start + gap * count


## In the order of time.
func _add(time: float, from: float, to: Vector2, z: float, color: Color) -> void:
	_shots.append({time = time, from = from, to = to, z = z, color = color})


# --- Rockets -------------------------------------------------------------------

func _launch(shot: Dictionary) -> void:
	var z: float = shot.z
	var half := _show._view / _show._scale * 0.5 / _show._perspective(z)
	var from := Vector3(shot.from * half.x, half.y + 30.0, z)
	var target := Vector3(shot.to.x * half.x, shot.to.y * half.y, z)
	var duration := randf_range(0.75, 0.85)
	var k := Fireworks.DRAG[KIND]
	var g := Fireworks.GRAVITY[KIND]
	var v := Ballistics.velocity_to_reach(from, target, k, g, duration)
	var color: Color = shot.color
	# A longer lifetime than the flight keeps it bright until it bursts.
	var index := _show._spawn(KIND, from, v, _show.now, duration * 3.0, color.lerp(WHITE, 0.5), 3.2)
	_show._end[index] = duration
	_show._write_motion(index)
	const SPARKS := 12
	for i in SPARKS:
		var t := duration * (i + randf()) / SPARKS
		_show._spawn(Fireworks.Kind.EMBER, Ballistics.position(from, v, k, g, t),
				Ballistics.velocity(v, k, g, t) * 0.1 + _show._random_direction() * randf_range(10.0, 50.0),
				_show.now + t, randf_range(0.25, 0.6), Fireworks.GOLD, randf_range(1.0, 1.7))
	_count += 1
	# Not among the rockets of the show, so that there is still room for those of the viewer.
	var burst := _burst.bind(color)
	if shot.has("burst"):
		burst = shot.burst
	elif _count % HEAVY_EVERY == 0:
		burst = _burst_heavy
	_show._later(duration, func() -> void: burst.call(target))
	if _show.now - _last_launch_sound >= LAUNCH_SOUND_GAP:
		_last_launch_sound = _show.now
		_show.rocket_launched.emit(Fireworks.Flight.DRAWN, duration, 1.0 - z / 600.0)


func _burst(at: Vector3, color: Color) -> void:
	var kind: Fireworks.Kind = [Fireworks.Kind.PEONY, Fireworks.Kind.PEONY, Fireworks.Kind.CHRYSANTHEMUM,
			Fireworks.Kind.CHRYSANTHEMUM, Fireworks.Kind.WILLOW, Fireworks.Kind.CRACKLE].pick_random()
	if kind == Fireworks.Kind.WILLOW:
		color = Fireworks.GOLD
	var stars := 48 if kind == Fireworks.Kind.CRACKLE else 76
	var speed := randf_range(230.0, 340.0) * Fireworks.DRAG[kind]
	var core := randf() < 0.4
	for i in stars:
		var inner := core and i % 4 == 0
		var v := _show._sphere_direction(i, stars) * speed * randf_range(0.93, 1.05) * (0.45 if inner else 1.0)
		v.z = -absf(v.z)
		_show._star(kind, at, v, 1.6, WHITE if inner else color, 1.15)
	# The sky remembers only a few lights, and one that is pushed out goes out at once.
	if _show.now - _last_light >= LIGHT_GAP:
		_last_light = _show.now
		_show._flash(at, color, color, 0.5, 0.7)
	else:
		_show._spawn(Fireworks.Kind.FLASH, at, Vector3.ZERO, _show.now, 0.28, color.lerp(Color.WHITE, 0.6) * 0.9, 40.0)
	if _show.now - _last_boom_sound >= BOOM_SOUND_GAP:
		_last_boom_sound = _show.now
		_show.shell_burst.emit(randf_range(0.45, 0.75), 1.0 - at.z / 600.0)


func _burst_heavy(at: Vector3) -> void:
	_last_light = _show.now
	_last_boom_sound = _show.now
	_show._burst_charged(at, randf_range(0.3, 0.8))


## The colours of the rainbow run around the shell, from any place on.
func _burst_rainbow(at: Vector3, size: float) -> void:
	const STARS := 150
	const RAINBOW := Fireworks.Kind.CHRYSANTHEMUM
	var half := _show._view / _show._scale * 0.5
	var speed := clampf(minf(half.x, half.y) * 0.8, 280.0, 400.0) * size * Fireworks.DRAG[RAINBOW]
	var turn := randf()
	for i in STARS:
		var v := _show._sphere_direction(i, STARS) * speed * randf_range(0.93, 1.05)
		v.z = -absf(v.z)
		var hue := fposmod(Vector2(v.x, v.y).angle() / TAU + turn, 1.0)
		_show._star(RAINBOW, at, v, 3.0, Color.from_hsv(hue, 0.85, 1.0), 1.4)
	for i in 24:
		var v := _show._sphere_direction(i, 24) * speed * 0.3
		v.z = -absf(v.z)
		_show._star(Fireworks.Kind.CRACKLE, at, v, 2.2, WHITE, 1.2)
	var light := Color.from_hsv(turn, 0.6, 1.0)
	_show._flash(at, light, light, 0.8, 0.6)
	_show.shell_burst.emit(1.0, 1.0 - at.z / 600.0)
