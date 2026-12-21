class_name Corkscrew
extends RefCounted
## Rockets that cross the sky sideways in a corkscrew and drip glittering balls of
## fire. The head follows an ordinary flight path with a turning offset on top; the
## offset must match helix() in shaders/stars.gdshader.

enum Formation { SINGLE, CROSSING, TWINS, FLOCK }

const KIND := Fireworks.Kind.CORKSCREW
const RADIUS := 44.0
const TURN := 14.0
const PAIRS: Array[PackedColorArray] = [
	[Color(1.0, 0.72, 0.3), Color(1.0, 0.45, 0.12)],
	[Color(0.45, 0.85, 1.0), Color(0.85, 0.95, 1.0)],
	[Color(1.0, 0.35, 0.65), Color(1.0, 0.75, 0.4)],
	[Color(0.45, 1.0, 0.5), Color(1.0, 0.9, 0.45)],
	[Color(0.75, 0.45, 1.0), Color(1.0, 0.6, 0.85)],
]

var _show: Fireworks
# Dealt like cards, so that all formations turn up before any repeats.
var _deck: Array[Formation] = []


func _init(show: Fireworks) -> void:
	_show = show


func launch_next() -> void:
	if _deck.is_empty():
		_deck.assign(Formation.values())
		_deck.shuffle()
	launch(_deck.pop_back())


func launch(formation: Formation) -> void:
	var side := 1.0 if randf() < 0.5 else -1.0
	var z := randf_range(75.0, 120.0) if randf() < 0.4 else randf_range(-380.0, -180.0)
	var colors := PAIRS.duplicate()
	colors.shuffle()
	var height := randf_range(0.0, 0.45)
	match formation:
		Formation.SINGLE:
			_fly(side, height, z, colors[0], 1.0)
		Formation.CROSSING:
			_fly(side, height, z, colors[0], 1.0)
			_fly(-side, height + randf_range(-0.1, 0.1), z, colors[1], -1.0)
		Formation.TWINS:
			# Two strands around the same path.
			var reach := randf()
			_fly(side, height, z, colors[0], 1.0, reach)
			_fly(side, height, z, colors[1], -1.0, reach)
		Formation.FLOCK:
			for i in 3:
				_show._later(0.38 * i, _fly.bind(side, height + 0.22 * (i - 1), z, colors[i], 1.0 if i % 2 == 0 else -1.0))


## `side` is the edge it comes from, `height` the start below the middle in half
## screens, and `turn` (1 or -1) the half of the corkscrew it starts on. `reach`
## (0 to 1) decides how far and how steeply it flies.
func _fly(side: float, height: float, z: float, pair: PackedColorArray, turn: float, reach := randf()) -> void:
	var half := _show._view / _show._scale * 0.5 / _show._perspective(z)
	var from := Vector3(side * (half.x + 60.0), half.y * height, z)
	var across := (half.x + 60.0) * lerpf(1.5, 1.75, reach)
	# Always clearly more sideways than up.
	var target := from + Vector3(-side * across, -minf(across * lerpf(0.35, 0.12, reach), half.y * 0.9), 0.0)
	var duration := clampf(across / 430.0, 1.9, 3.8)
	var k := Fireworks.DRAG[KIND]
	var g := Fireworks.GRAVITY[KIND]
	var v := Ballistics.velocity_to_reach(from, target, k, g, duration)
	var now := _show.now

	var index := _show._spawn(KIND, from, v, now, duration * 1.6, pair[0].lerp(Color.WHITE, 0.3), 6.0)
	_show._end[index] = duration
	_show._write_motion(index)
	# The fraction of the kind tells the shader which way the offset starts.
	_show._multimesh.set_instance_custom_data(index, Color(z, 0.0, duration * 1.6, KIND + (0.75 if turn > 0.0 else 0.25)))

	# Balls of fire that drip from the head, and the fine glitter around them.
	var drips := int(duration * 36.0)
	for i in drips:
		var t := duration * (i + randf()) / drips
		var drift := Ballistics.velocity(v, k, g, t) * randf_range(0.1, 0.3) + _show._random_direction() * 22.0
		drift.z = 0.0
		_show._spawn(Fireworks.Kind.DRIP, _head(from, v, t, turn), drift, now + t, randf_range(1.2, 2.8),
				pair[0].lerp(pair[1], randf()), randf_range(3.0, 6.0))
	var puffs := int(duration * Fireworks.SMOKE_PER_SECOND) if randf() < Fireworks.SMOKE_SHARE else 0
	for i in puffs:
		var t := duration * (i + randf()) / puffs
		_show._smoke(_head(from, v, t, turn), Ballistics.velocity(v, k, g, t), now + t, 0.9)
	var sparks := int(duration * 34.0)
	for i in sparks:
		var t := duration * (i + randf()) / sparks
		var drift := Ballistics.velocity(v, k, g, t) * 0.12 + _show._random_direction() * randf_range(15.0, 60.0)
		drift.z = 0.0
		_show._spawn(Fireworks.Kind.DUST, _head(from, v, t, turn), drift, now + t, randf_range(0.6, 1.6),
				pair[1].lerp(Color.WHITE, randf_range(0.2, 0.8)), randf_range(1.2, 2.0))

	_show._rockets.append({
		time = now + duration, position = _head(from, v, duration, turn), shape = Fireworks.Shape.NORMAL,
		burst = _finish.bind(pair), carry = Ballistics.velocity(v, k, g, duration) * 0.6,
	})
	_show.rocket_launched.emit(Fireworks.Flight.SPIRAL, duration, 1.0 - z / 600.0)


func _head(from: Vector3, v: Vector3, t: float, turn: float) -> Vector3:
	var out := turn * RADIUS * (1.0 - exp(-3.0 * t))
	return Ballistics.position(from, v, Fireworks.DRAG[KIND], Fireworks.GRAVITY[KIND], t) \
			+ Vector3(0.8 * cos(TURN * t), sin(TURN * t), 0.6 * cos(TURN * t)) * out


## Bursts into a small shower of the same glittering balls.
func _finish(at: Vector3, pair: PackedColorArray) -> void:
	for i in 60:
		var v := _show._sphere_direction(i, 60) * randf_range(120.0, 260.0) + _show._carry
		v.z = absf(v.z) * signf(at.z)
		_show._spawn(Fireworks.Kind.DRIP, at, v, _show.now, randf_range(1.0, 2.2),
				pair[i % 2], randf_range(3.0, 5.0))
	_show._flash(at, pair[0], pair[0], 0.9, 0.6, 0.8, 0.6)
	_show.shell_burst.emit(0.55, 1.0 - at.z / 600.0)
