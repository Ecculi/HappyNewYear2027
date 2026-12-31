class_name PiercedHeart
extends RefCounted
## A large heart opens in the middle of the sky, and a rocket in the shape of an arrow
## flies through it from left to right. The arrow bursts into small hearts.

## From the launch of the heart until the ordinary rockets go on.
const SECONDS := 5.5
# How old the heart is when the arrow goes through it.
const PIERCED_AFTER := 1.5
const HEART_LIFE := 4.2
const HEART_COLOR := Color(1.0, 0.1, 0.24)
const PINK := Color(1.0, 0.45, 0.65)
const DEPTH := -280.0
# The height where the heart opens and where the flight ends, in parts of the half view.
const HEIGHT := -0.16
const ENDS_AT := 0.72
# How steeply the arrow climbs.
const CLIMB := 0.38
# It comes from the front of the heart and leaves behind it: depth on both sides.
const NEARER := 170.0
const FARTHER := 170.0
const ARROW_SPEED := 1000.0
const ARROW := Fireworks.Kind.ARROW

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
	const KIND := Fireworks.Kind.PEONY
	var half := _half()
	var radius := minf(half.y * 0.6, half.x * 0.72)
	var outline := Fireworks.heart_outline()
	# Upright, or it would be hard to read together with the arrow.
	var tilt := randf_range(-0.12, 0.12)
	for ring: Vector3 in [Vector3(1.0, 130.0, 1.5), Vector3(0.93, 110.0, 1.1), Vector3(0.6, 60.0, 1.0)]:
		var color := HEART_COLOR if ring.x > 0.7 else PINK
		for i in int(ring.y):
			var point := outline.sample_baked(outline.get_baked_length() * i / ring.y).rotated(tilt)
			_show._star(KIND, at, Vector3(point.x, point.y, 0.0) * radius * ring.x * Fireworks.DRAG[KIND] * randf_range(0.99, 1.01),
					HEART_LIFE, color, ring.z)
	_show._flash(at, HEART_COLOR, HEART_COLOR, 2.0, 1.3)
	_show.shell_burst.emit(1.0, 1.0 - at.z / 600.0)
	# The heart sinks meanwhile, and the arrow hits it where it is by then.
	var center := Ballistics.position(at, Vector3.ZERO, Fireworks.DRAG[KIND], Fireworks.GRAVITY[KIND], PIERCED_AFTER)
	var direction := Vector3(1.0, -CLIMB, 0.0).normalized()
	var length := radius * 1.45
	var before := (half.x + length) / direction.x
	var after := half.x * ENDS_AT / direction.x
	var from := center - direction * before + Vector3(0.0, 0.0, NEARER)
	var to := center + direction * after - Vector3(0.0, 0.0, FARTHER)
	var duration := clampf(from.distance_to(to) / ARROW_SPEED, 1.0, 2.0)
	# A straight line, but it slows down a little on the way.
	var k := Fireworks.DRAG[ARROW]
	var part := before / (before + after)
	var hit_after := -log(1.0 - part * (1.0 - exp(-k * duration))) / k
	_show._later(maxf(PIERCED_AFTER - hit_after, 0.0), _launch_arrow.bind(from, to, duration, direction, length))
	_show._later(PIERCED_AFTER, _pierce.bind(center, direction, radius))


func _launch_arrow(from: Vector3, to: Vector3, duration: float, direction: Vector3, length: float) -> void:
	var k := Fireworks.DRAG[ARROW]
	var v := Ballistics.velocity_to_reach(from, to, k, 0.0, duration)
	for spark in arrow_points(length):
		var color := Fireworks.GOLD.lerp(Color.WHITE, 0.35)
		if spark.z > 0.0:
			color = Color(1.0, 0.95, 0.85)
		elif spark.z < 0.0:
			color = PINK
		var place := Vector3(direction.x * spark.x - direction.y * spark.y, direction.y * spark.x + direction.x * spark.y, 0.0)
		# A longer lifetime than the flight keeps it bright until it bursts.
		var index := _show._spawn(ARROW, from + place, v, _show.now, duration * 1.6, color, 6.0 if spark.z > 0.0 else 5.0)
		_show._end[index] = duration
		_show._write_motion(index)
	# Glitter falls from its tail along the whole way.
	var steps := int(duration * 90.0)
	for i in steps:
		var t := duration * (i + randf()) / steps
		var tail := Ballistics.position(from, v, k, 0.0, t) - direction * length * 0.5
		var along := Ballistics.velocity(v, k, 0.0, t) * 0.08
		_show._spawn(Fireworks.Kind.DUST, tail, along + _show._random_direction() * randf_range(5.0, 30.0), _show.now + t,
				randf_range(1.0, 2.0), Fireworks.GOLD.lerp(PINK, randf()), randf_range(1.4, 2.4))
		if i % 2 == 0:
			_show._spawn(Fireworks.Kind.EMBER, tail, along + _show._random_direction() * randf_range(20.0, 90.0), _show.now + t,
					randf_range(0.4, 0.9), Fireworks.GOLD, randf_range(1.4, 2.2))
	_show.rocket_launched.emit(Fireworks.Flight.DRAWN, duration, 1.0 - DEPTH / 600.0)
	_show._later(duration, _end.bind(to, direction, length))


## Sparks fly out where the arrow goes in and where it comes out.
func _pierce(center: Vector3, direction: Vector3, radius: float) -> void:
	for side: float in [-1.0, 1.0]:
		var hole := center + direction * radius * 0.7 * side
		for i in 34:
			var v := direction * side * randf_range(120.0, 620.0) + _show._random_direction() * randf_range(40.0, 260.0)
			v.z = 0.0
			_show._spawn(Fireworks.Kind.EMBER, hole, v, _show.now, randf_range(0.5, 1.2), PINK if i % 2 == 0 else Fireworks.GOLD, randf_range(1.8, 3.0))
	_show._flash(center, PINK, HEART_COLOR, 0.8, 1.2)
	_show.shell_burst.emit(0.7, 1.0 - center.z / 600.0)


func _end(at: Vector3, direction: Vector3, length: float) -> void:
	var side := Vector3(-direction.y, direction.x, 0.0)
	var size := length / 1.45 / 330.0
	_show._burst_heart(at, PINK, size * 0.42, 0.5)
	for turn: float in [-1.0, 1.0]:
		_show._later(0.18, _show._burst_heart.bind(at + side * turn * length * 0.4 - direction * length * 0.15,
				HEART_COLOR, size * 0.28, 0.35))


## The sparks of an arrow that points to the right, with its middle at the origin: a shaft,
## a head and feathers. `z` is 1 in the head, -1 in the feathers and 0 in the shaft.
static func arrow_points(length: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	var tip := length * 0.5
	var shaft := 46
	for i in shaft:
		points.append(Vector3(lerpf(-tip, tip, float(i) / (shaft - 1)), 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		for i in range(1, 13):
			var part := i / 12.0
			points.append(Vector3(tip - length * 0.17 * part, side * length * 0.1 * part, 1.0))
		for i in range(1, 7):
			# The back of the head, bent inwards.
			var part := i / 7.0
			points.append(Vector3(tip - length * lerpf(0.12, 0.17, part), side * length * 0.1 * part, 1.0))
		for feather in 4:
			var root := -tip + length * (0.045 * feather + 0.06)
			for i in range(1, 7):
				var part := i / 6.0
				points.append(Vector3(root - length * 0.075 * part, side * length * 0.075 * part, -1.0))
	return points
