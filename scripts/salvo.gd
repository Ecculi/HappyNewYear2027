class_name Salvo
extends RefCounted
## The salvo of every twelfth minute, in the colours of a photograph: large shells
## whose long drooping strands turn from red to green, a pink burst with curling
## orange branches, and a deep blue night sky behind them.

const RED := Color(1.0, 0.16, 0.24)
const GREEN := Color(0.3, 1.0, 0.36)
const ORANGE := Color(1.0, 0.5, 0.16)
const PINK := Color(1.0, 0.26, 0.72)
const NIGHT := Color(0.02, 0.03, 0.42)
## From the first launch until the ordinary rockets go on.
const SECONDS := 13.0

const KIND := Fireworks.Kind.WILLOW

var _show: Fireworks


func _init(show: Fireworks) -> void:
	_show = show


static func is_due(time: float) -> bool:
	return posmod(floori(time / 60.0 + 0.01), 12) == 0


## Positions are parts of the half view, so that the group fits every screen.
func launch() -> void:
	for delay: float in [1.5, 5.5, 9.0]:
		_show._later(delay, _glow)
	_rocket(0.0, Vector3(-0.32, -0.34, -300.0), _red_green.bind(1.0))
	_rocket(0.5, Vector3(0.24, -0.08, -240.0), _red_green.bind(1.1))
	_rocket(1.2, Vector3(0.4, -0.66, -340.0), _pink_orange)
	_rocket(2.0, Vector3(-0.72, 0.42, -2400.0), _red_green.bind(0.9))
	_rocket(4.2, Vector3(0.36, -0.36, -300.0), _red_green.bind(1.0))
	_rocket(4.9, Vector3(-0.42, -0.62, -340.0), _pink_orange)
	_rocket(7.0, Vector3(-0.44, -0.12, -260.0), _red_green.bind(1.05))
	_rocket(7.15, Vector3(0.44, -0.2, -260.0), _red_green.bind(1.05))
	_rocket(7.3, Vector3(0.0, -0.6, -340.0), _pink_orange)


func _rocket(delay: float, place: Vector3, burst: Callable) -> void:
	_show._later(delay, func() -> void:
		var half := _show._view / _show._scale * 0.5 / _show._perspective(place.z)
		var target := Vector3(place.x * half.x, place.y * half.y, place.z)
		_show._launch(target, Fireworks.Shape.NORMAL, burst))


## Narrow screens get smaller shells.
func _radius() -> float:
	return clampf(_show._view.x / _show._scale * 0.55, 330.0, 450.0)


## The strands leave long trails, so red inner parts still glow when the tips have
## already turned green.
func _red_green(at: Vector3, size: float) -> void:
	const STARS := 120
	var speed := _radius() * size * Fireworks.DRAG[KIND]
	for i in STARS:
		var v := _away(_show._sphere_direction(i, STARS) * speed * randf_range(0.8, 1.06))
		var turn := randf_range(0.5, 0.75)
		var index := _show._spawn(KIND, at, v, _show.now, 3.2, (RED if i % 4 else ORANGE) * 1.3, 4.6)
		_show._end[index] = turn
		_show._write_motion(index)
		_show._spawn(KIND, _position(at, v, turn), _velocity(v, turn), _show.now + turn,
				randf_range(2.0, 2.7), (GREEN if i % 3 else RED) * 1.3, 4.8)
	_open(at, RED.lerp(GREEN, 0.35), 1.0)


## A dense pink core with a few branches that bend over and shed glitter.
func _pink_orange(at: Vector3) -> void:
	const BRANCHES := 26
	var speed := _radius() * 0.72 * Fireworks.DRAG[KIND]
	for i in BRANCHES:
		var v := _away(_show._sphere_direction(i, BRANCHES) * speed * randf_range(0.85, 1.05))
		v.y -= speed * 0.12
		_show._spawn(KIND, at, v, _show.now, randf_range(2.7, 3.2), ORANGE * 1.3, 5.2)
		for j in 9:
			var t := randf_range(0.5, 2.4)
			_show._spawn(Fireworks.Kind.DUST, _position(at, v, t),
					_velocity(v, t) * 0.3 + _show._random_direction() * 26.0, _show.now + t,
					randf_range(0.5, 1.2), ORANGE.lerp(Color(1.0, 0.8, 0.4), randf()), randf_range(1.3, 2.2))
	for i in 80:
		var v := _away(_show._sphere_direction(i, 80) * speed * randf_range(0.3, 0.5))
		_show._spawn(Fireworks.Kind.CHRYSANTHEMUM, at, v, _show.now, randf_range(1.5, 2.1), PINK * 1.2, 3.8)
	_open(at, PINK, 0.8)


func _open(at: Vector3, color: Color, strength: float) -> void:
	_show._flash(at, color, color, 0.7, 0.3)
	_show.shell_burst.emit(strength, 1.0 - at.z / 600.0)


## The deep blue of the sky, dark enough to let the colours stand out.
func _glow() -> void:
	_show._lights.append({time = _show.now, position = Vector3(0.0, 0.0, -100.0), color = NIGHT,
			power = 0.8, decay = 3.5, reach = 2.6})
	if _show._lights.size() > Fireworks.MAX_LIGHTS:
		_show._lights.pop_front()


## Away from the text: these shells are to be seen whole behind it.
func _away(v: Vector3) -> Vector3:
	return Vector3(v.x, v.y, -absf(v.z))


func _position(at: Vector3, v: Vector3, t: float) -> Vector3:
	return Ballistics.position(at, v, Fireworks.DRAG[KIND], Fireworks.GRAVITY[KIND], t)


func _velocity(v: Vector3, t: float) -> Vector3:
	return Ballistics.velocity(v, Fireworks.DRAG[KIND], Fireworks.GRAVITY[KIND], t)
