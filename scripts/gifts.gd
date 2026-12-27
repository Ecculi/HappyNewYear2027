class_name Gifts
extends Node2D
## Presents that fall out of Santa's sleigh and burst into small fireworks.

const DRAG := 0.5
const GRAVITY := 430.0
# Just behind the text, so that some of the stars break on the letters.
const DEPTH := -40.0
# Side of a present in world units. Larger than in the sack, to be seen at all.
const SIZE := 19.0
## Wrapping and ribbon; the burst has the same colours.
const WRAPS: Array[PackedColorArray] = [
	[Color(0.86, 0.12, 0.12), Color(1.0, 0.78, 0.25)],
	[Color(0.12, 0.5, 0.85), Color(1.0, 0.85, 0.4)],
	[Color(0.15, 0.65, 0.25), Color(1.0, 0.3, 0.25)],
	[Color(0.9, 0.35, 0.65), Color(1.0, 0.95, 0.9)],
	[Color(0.5, 0.25, 0.8), Color(0.55, 0.95, 1.0)],
]

var _show: Fireworks
var _falling: Array[Dictionary] = []


func _init(show: Fireworks) -> void:
	_show = show


func clear() -> void:
	_falling.clear()
	queue_redraw()


## `from` and `flight_velocity` are the place and the speed of the sack in the world.
func drop(from: Vector3, flight_velocity: Vector3) -> void:
	var wraps := WRAPS.duplicate()
	wraps.shuffle()
	var count := randi_range(4, 5)
	for i in count:
		# Tossed up and spread out to both sides.
		var side := lerpf(-1.0, 1.0, float(i) / (count - 1))
		var v := flight_velocity * 0.6 + Vector3(side * 150.0 + randf_range(-30.0, 30.0), randf_range(-170.0, -70.0), 0.0)
		var fuse := randf_range(0.95, 1.7)
		_falling.append({
			from = from, velocity = v, birth = _show.now, fuse = fuse, wrap = wraps[i],
			angle = randf_range(-0.5, 0.5), spin = randf_range(1.5, 4.0) * (1.0 if side > 0.0 else -1.0),
		})
		var sparks := int(fuse * 22.0)
		for j in sparks:
			var t := fuse * (j + randf()) / sparks
			_show._spawn(Fireworks.Kind.DUST, Ballistics.position(from, v, DRAG, GRAVITY, t),
					Ballistics.velocity(v, DRAG, GRAVITY, t) * 0.15 + _flat_direction() * 15.0, _show.now + t,
					randf_range(0.4, 0.9), wraps[i][1], randf_range(0.8, 1.4))
	# A puff of stardust where the sleigh was hit.
	for i in 24:
		_show._spawn(Fireworks.Kind.DUST, from, _flat_direction() * randf_range(40.0, 170.0), _show.now,
				randf_range(0.3, 0.8), Fireworks.GOLD.lerp(Color.WHITE, randf() * 0.7), randf_range(0.9, 1.6))


func advance() -> void:
	if _falling.is_empty():
		return
	for i in range(_falling.size() - 1, -1, -1):
		var gift := _falling[i]
		if _show.now >= gift.birth + gift.fuse:
			_falling.remove_at(i)
			_burst(Ballistics.position(gift.from, gift.velocity, DRAG, GRAVITY, gift.fuse), gift.wrap)
	queue_redraw()


func _burst(at: Vector3, wrap: PackedColorArray) -> void:
	const STARS := 44
	var kind := Fireworks.Kind.CRACKLE if randf() < 0.3 else Fireworks.Kind.PEONY
	var speed := randf_range(120.0, 165.0) * Fireworks.DRAG[kind]
	for i in STARS:
		var inner := i % 3 == 0
		_show._star(kind, at, _show._sphere_direction(i, STARS) * speed * (0.55 if inner else 1.0),
				1.2, wrap[1] if inner else wrap[0].lightened(0.15), 0.8)
	_show._flash(at, wrap[1], wrap[0], 0.5, 0.35, 0.5, 0.45)
	_show.shell_burst.emit(0.35, 1.0)


func _draw() -> void:
	for gift in _falling:
		var age: float = _show.now - gift.birth
		var at := Ballistics.position(gift.from, gift.velocity, DRAG, GRAVITY, age)
		# Small in the sack, full size once it has come out.
		var side := SIZE * lerpf(0.25, 1.0, smoothstep(0.0, 0.35, age))
		draw_set_transform(_show._to_screen(at), gift.angle + gift.spin * age,
				Vector2.ONE * side * _show._scale * _show._perspective(at.z))
		var paper: Color = gift.wrap[0]
		var ribbon: Color = gift.wrap[1]
		draw_rect(Rect2(-0.5, -0.4, 1.0, 0.9), paper)
		draw_rect(Rect2(-0.1, -0.4, 0.2, 0.9), ribbon)
		# The lid, a little wider than the box, and the bow on top of it.
		draw_rect(Rect2(-0.57, -0.45, 1.14, 0.25), paper.lightened(0.2))
		draw_rect(Rect2(-0.1, -0.45, 0.2, 0.25), ribbon)
		for wing: float in [-1.0, 1.0]:
			draw_colored_polygon(PackedVector2Array([
					Vector2(0.0, -0.45), Vector2(0.38 * wing, -0.78), Vector2(0.42 * wing, -0.5)]), ribbon)


func _flat_direction() -> Vector3:
	var angle := randf() * TAU
	return Vector3(cos(angle), sin(angle), 0.0)
