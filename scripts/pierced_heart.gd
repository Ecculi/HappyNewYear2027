class_name PiercedHeart
extends RefCounted
## A large heart opens in the middle of the sky, and a rocket flies through it from left to
## right and bursts into an arrowhead. Its glowing trail is the shaft of the arrow.

## From the launch of the heart until the ordinary rockets go on.
const SECONDS := 6.0
# How old the heart is when the arrow goes through it.
const PIERCED_AFTER := 1.5
const HEART_LIFE := 5.5
const HEAD_LIFE := 3.0
const HEART_COLOR := Color(1.0, 0.1, 0.24)
const PINK := Color(1.0, 0.45, 0.65)
const DEPTH := -280.0
# The height where the heart opens and where the flight ends, in parts of the half view.
const HEIGHT := -0.16
const ENDS_AT := 0.74
# How steeply the rocket climbs.
const CLIMB := 0.6
# It comes from the front of the heart and leaves behind it: depth on both sides.
const NEARER := 170.0
const FARTHER := 170.0
# From the middle of the heart to its edge along the way of the rocket, in radii.
const HOLES_AT := 0.85
# The stars of the head go on in the direction of the rocket this far, in radii of the heart.
const CARRIED := 0.55
const ROCKET_SPEED := 1100.0
const ROCKET := Fireworks.Kind.COMET

var _show: Fireworks
var _barrage: Barrage


## The rocket of the heart is a light one of the barrage.
func _init(show: Fireworks, barrage: Barrage) -> void:
	_show = show
	_barrage = barrage


func launch() -> void:
	_barrage._launch({from = 0.0, to = Vector2(0.0, HEIGHT), z = DEPTH, color = HEART_COLOR, burst = _burst})


## Half the view at the depth of the heart.
func _half() -> Vector2:
	return _show._view / _show._scale * 0.5 / _show._perspective(DEPTH)


func _burst(at: Vector3) -> void:
	const KIND := Fireworks.Kind.FIGURE
	var half := _half()
	var radius := minf(half.y * 0.6, half.x * 0.55)
	var outline := Fireworks.heart_outline()
	# Upright, or it would be hard to read with the arrow through it.
	var tilt := randf_range(-0.12, 0.12)
	for ring: Vector3 in [Vector3(1.0, 130.0, 1.5), Vector3(0.93, 110.0, 1.1), Vector3(0.6, 60.0, 1.0)]:
		var color := HEART_COLOR if ring.x > 0.7 else PINK
		for i in int(ring.y):
			var point := outline.sample_baked(outline.get_baked_length() * i / ring.y).rotated(tilt)
			_show._figure_star(at, Vector3(point.x, point.y, 0.0) * radius * ring.x * Fireworks.DRAG[KIND] * randf_range(0.99, 1.01),
					HEART_LIFE, color, ring.z)
	_show._flash(at, HEART_COLOR, HEART_COLOR, 2.0, 1.3)
	_show.shell_burst.emit(1.0, 1.0 - at.z / 600.0)
	# The heart sinks meanwhile, and the rocket hits it where it is by then.
	var center := Ballistics.position(at, Vector3.ZERO, Fireworks.DRAG[KIND], Fireworks.GRAVITY[KIND], PIERCED_AFTER)
	var direction := Vector3(1.0, -CLIMB, 0.0).normalized()
	var before := half.x * 1.05 / direction.x
	var after := minf(radius * 1.65, half.x * ENDS_AT / direction.x) - radius * CARRIED
	var from := center - direction * before + Vector3(0.0, 0.0, NEARER)
	var to := center + direction * after - Vector3(0.0, 0.0, FARTHER)
	var duration := clampf(from.distance_to(to) / ROCKET_SPEED, 1.0, 1.9)
	# It slows down a little on the way.
	var k := Fireworks.DRAG[ROCKET]
	var part := before / (before + after)
	var hit_after := -log(1.0 - part * (1.0 - exp(-k * duration))) / k
	_show._later(maxf(PIERCED_AFTER - hit_after, 0.0), _launch_rocket.bind(from, to, duration, radius))
	var halfway := radius * HOLES_AT * duration / (before + after)
	for side: float in [-1.0, 1.0]:
		_show._later(PIERCED_AFTER + halfway * side, _pierce.bind(center, direction, radius, side))


## An ordinary bright rocket, but the glitter behind it stays to be the shaft of the arrow.
func _launch_rocket(from: Vector3, to: Vector3, duration: float, radius: float) -> void:
	var k := Fireworks.DRAG[ROCKET]
	var g := Fireworks.GRAVITY[ROCKET]
	var v := Ballistics.velocity_to_reach(from, to, k, g, duration)
	# A longer lifetime than the flight keeps it bright until it bursts.
	var index := _show._spawn(ROCKET, from, v, _show.now, duration * 3.0, Color(1.0, 0.86, 0.6), 6.0)
	_show._end[index] = duration
	_show._write_motion(index)
	var steps := int(duration * 190.0)
	for i in steps:
		var t := duration * (i + randf()) / steps
		var at := Ballistics.position(from, v, k, g, t)
		var along := Ballistics.velocity(v, k, g, t) * 0.03
		# The shaft burns out together with the head; what is far behind goes out sooner.
		var shaft := at.distance_to(to) < radius * 3.3
		var life := duration - t + HEAD_LIFE * randf_range(0.7, 1.0) if shaft else randf_range(0.6, 1.3)
		# Sparks of the same kind as in the heart and the head, so that they sink together.
		var spark := _show._spawn(Fireworks.Kind.FIGURE, at, along + _show._random_direction() * randf_range(1.0, 14.0), _show.now + t,
				life, Fireworks.GOLD.lerp(Color(1.0, 0.95, 0.85), randf() * 0.6), randf_range(1.6, 2.6))
		_show.even_out(spark)
		if i % 3 == 0:
			_show._spawn(Fireworks.Kind.EMBER, at, along + _show._random_direction() * randf_range(20.0, 80.0), _show.now + t,
					randf_range(0.4, 0.9), Fireworks.GOLD, randf_range(1.2, 2.0))
	_show.rocket_launched.emit(Fireworks.Flight.DRAWN, duration, 1.0 - DEPTH / 600.0)
	var heading := Ballistics.velocity(v, k, g, duration)
	_show._later(duration, _burst_head.bind(to, Vector2(heading.x, heading.y).angle(), radius * 0.72, radius * CARRIED))


## Sparks fly out where the rocket goes in (`side` -1) and where it comes out (1).
func _pierce(center: Vector3, direction: Vector3, radius: float, side: float) -> void:
	var hole := center + direction * radius * HOLES_AT * side
	for i in 34:
		var v := direction * side * randf_range(120.0, 620.0) + _show._random_direction() * randf_range(40.0, 260.0)
		v.z = 0.0
		_show._spawn(Fireworks.Kind.EMBER, hole, v, _show.now, randf_range(0.5, 1.2), PINK if i % 2 == 0 else Fireworks.GOLD, randf_range(1.8, 3.0))
	_show._flash(hole, PINK, HEART_COLOR, 0.8, 0.8, 1.0, 0.35)
	_show.shell_burst.emit(0.5, 1.0 - center.z / 600.0)


## The rocket bursts into the head of the arrow, which points where the rocket was going.
## The stars keep a part of its speed: they fly on, slow down in the air and fall.
func _burst_head(at: Vector3, angle: float, length: float, carried: float) -> void:
	var k := Fireworks.DRAG[Fireworks.Kind.FIGURE]
	var ahead := Vector3(cos(angle), sin(angle), 0.0) * carried
	for point in head_points(length):
		var out := point.rotated(angle)
		_show._figure_star(at, (Vector3(out.x, out.y, 0.0) * randf_range(0.97, 1.03) + ahead * randf_range(0.96, 1.04)) * k,
				HEAD_LIFE, Color(1.0, 0.8, 0.45).lerp(Color.WHITE, randf() * 0.4), 1.15)
	# Some stars lose their speed sooner and reach from the shaft to the head.
	for i in 34:
		_show._figure_star(at, ahead * (i + randf()) / 34.0 * 0.9 * k, HEAD_LIFE * 0.9, Fireworks.GOLD, 0.8)
	_show._flash(at, Fireworks.GOLD, Fireworks.GOLD, 1.0, 1.0)
	_show.shell_burst.emit(0.9, 1.0 - at.z / 600.0)


## The stars of an arrowhead that points to the right, around the place where the rocket
## bursts: the outline, and a smaller one inside it.
static func head_points(length: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for ring: Vector2 in [Vector2(1.0, 26.0), Vector2(0.55, 14.0)]:
		var tip := Vector2(0.6, 0.0) * length * ring.x
		var notch := Vector2(-0.12, 0.0) * length * ring.x
		for side: float in [-1.0, 1.0]:
			var barb := Vector2(-0.4, 0.42 * side) * length * ring.x
			for i in int(ring.y):
				points.append(tip.lerp(barb, i / ring.y))
			for i in int(ring.y * 0.5):
				points.append(barb.lerp(notch, i / (ring.y * 0.5)))
	return points
