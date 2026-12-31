class_name Dragon
extends Node2D
## A dragon of golden sparks rises from the ground and winds once around the text: behind
## the letters to the right and in front of them to the left. Then it breathes fire and
## bursts, and its body burns up like a fuse from the neck to the tail.
##
## Its places are in units of its own: x forward from the neck, y up and z to the side.

## From the ground to the burst.
const SECONDS := 9.6
const FIRE_SECONDS := 1.5
const BURN_SECONDS := 1.0
# It slows down to this part of its speed while it breathes fire.
const BRAKED := 0.3
const LENGTH := 800.0
const JOINTS := 64
# Distance between the points of the way.
const STEP := 8.0
# How the body winds up and down on its way.
const WAVE_HEIGHT := 32.0
const WAVE_LENGTH := 350.0
const NOSE := 94.0
const RED := Color(1.0, 0.13, 0.04)
const ORANGE := Color(1.0, 0.4, 0.06)
const GOLD := Color(1.0, 0.68, 0.2)
const PALE := Color(1.0, 0.86, 0.55)

## Draws what is behind the text; the node itself draws what is in front of it.
var back := MultiMeshInstance2D.new()

var _show: Fireworks
var _front := MultiMeshInstance2D.new()
var _materials: Array[ShaderMaterial] = []
var _flying := false
var _launched := 0.0
var _scale := 1.0
var _way := PackedVector3Array()
var _light := {}
var _burst_done := false
# Sparks due but not yet lit.
var _shed := 0.0
var _flames := 0.0
var _burned_to := 0.0
var _roared := false
# Frames left to draw although nothing flies; see warm_up().
var _warm := 0


func _init(show: Fireworks) -> void:
	_show = show
	for layer: MultiMeshInstance2D in [back, _front]:
		var layer_material := ShaderMaterial.new()
		layer_material.shader = preload("res://shaders/dragon.gdshader")
		layer_material.set_shader_parameter("side", 1.0 if layer == _front else -1.0)
		layer_material.set_shader_parameter("camera_distance", Fireworks.CAMERA_DISTANCE)
		layer.material = layer_material
		layer.visible = false
		_materials.append(layer_material)
	add_child(_front)


func _ready() -> void:
	var sparks := MultiMesh.new()
	sparks.transform_format = MultiMesh.TRANSFORM_2D
	sparks.use_colors = true
	sparks.use_custom_data = true
	sparks.mesh = Quad.build()
	var body := build()
	sparks.instance_count = body.size()
	for i in body.size():
		var spark := body[i]
		sparks.set_instance_transform_2d(i, Transform2D(Vector2(spark.at.x, spark.at.y),
				Vector2(spark.at.z, spark.flutter), spark.facing))
		sparks.set_instance_custom_data(i, Color(spark.number, spark.jaw, spark.scale, 0.0))
		sparks.set_instance_color(i, Color(spark.color.r, spark.color.g, spark.color.b, spark.size))
	for layer: MultiMeshInstance2D in [back, _front]:
		layer.multimesh = sparks
		# Instance transforms hold places on the body, so automatic culling would be wrong.
		RenderingServer.canvas_item_set_custom_rect(layer.get_canvas_item(), true, Rect2(-1e6, -1e6, 2e6, 2e6))


func clear() -> void:
	_flying = false
	_light = {}
	_warm = 0
	back.visible = false
	_front.visible = false


## Draws the layers once with nothing in them, which compiles the shader ahead of time.
func warm_up() -> void:
	if _flying:
		return
	_warm = 2
	_set_parameter("burned", 1.0e6)
	back.visible = true
	_front.visible = true


func launch() -> void:
	if _flying:
		return
	_flying = true
	_warm = 0
	_launched = _show.now
	_burst_done = false
	_roared = false
	_shed = 0.0
	_flames = 0.0
	_burned_to = -NOSE
	var half := _show._view / _show._scale * 0.5
	_scale = clampf(half.x / 850.0, 0.55, 1.0) * 1.3
	_way = build_way(half, 1.0 if randf() < 0.5 else -1.0)
	_set_parameter("scale", _scale)
	_set_parameter("spacing", LENGTH * _scale / (JOINTS - 2))
	_set_parameter("jaw", 0.0)
	_light = {time = _show.now, position = _way[0], color = GOLD, power = 0.0, decay = 1.0, reach = 0.75}
	_show._add_light(_light)
	_place(0.0)
	back.visible = true
	_front.visible = true
	_show.rocket_launched.emit(Fireworks.Flight.SPIRAL, 3.0, 1.2)


func advance(delta: float) -> void:
	if _warm > 0:
		_warm -= 1
		if _warm == 0:
			clear()
	if not _flying:
		return
	var age := _show.now - _launched
	if age >= SECONDS + BURN_SECONDS:
		_light.power = 0.0
		clear()
		return
	_place(age)
	_shed_sparks(delta)
	if age < SECONDS:
		var before := SECONDS - age
		var fire := smoothstep(FIRE_SECONDS + 0.35, FIRE_SECONDS, before) * smoothstep(0.0, 0.2, before)
		_set_parameter("jaw", 0.1 + 0.06 * sin(age * 3.0) + 0.5 * fire)
		if before < FIRE_SECONDS:
			_breathe_fire(delta)
	else:
		if not _burst_done:
			_burst_done = true
			_burst(_joint(0.0))
		_burn_up((age - SECONDS) / BURN_SECONDS)


## Moves the spine to where it is at this age.
func _place(age: float) -> void:
	var joints := PackedVector4Array()
	joints.resize(JOINTS)
	for i in JOINTS:
		var p := _spine(age, LENGTH * _scale * i / (JOINTS - 2))
		joints[i] = Vector4(p.x, p.y, p.z, 0.0)
	_set_parameter("spine", joints)
	_set_parameter("now", _show.now)
	_set_parameter("center", _show._view * 0.5)
	_set_parameter("view_scale", _show._scale)
	_set_parameter("burned", _burned_to if age >= SECONDS else -1000.0)
	# Its fire lights the smoke of the sky all the way.
	_light.time = _show.now - 0.06
	_light.position = _spine(age, 200.0 * _scale)
	_light.power = 0.5 * minf(age, 1.0) * (0.85 + 0.15 * sin(age * 11.0)) * clampf(1.0 - (age - SECONDS) / BURN_SECONDS, 0.0, 1.0)


## The point of the spine this far behind the neck.
func _spine(age: float, behind: float) -> Vector3:
	# The way ends at the nose. When the head has burst the rest slows down.
	var full := (_way.size() - 1) * STEP
	var flown := full * progress(minf(age / SECONDS, 1.0))
	if age > SECONDS:
		flown += _speed() * BRAKED * 0.4 * (1.0 - exp(-(age - SECONDS) / 0.4))
	var distance := flown - behind
	var p := sample(_way, distance)
	# The wave moves slowly backwards along the body.
	p.y += WAVE_HEIGHT * _scale * sin(TAU * distance / (WAVE_LENGTH * _scale) - age * 1.4)
	return p


## The point of the spine this far behind the neck, right now, in units of the dragon.
func _joint(behind: float) -> Vector3:
	return _spine(_show.now - _launched, behind * _scale)


## Which way the body goes there.
func _heading(behind: float) -> Vector3:
	return (_joint(behind - 8.0) - _joint(behind + 8.0)).normalized()


## Speed before it brakes, in units per second.
func _speed() -> float:
	return (_way.size() - 1) * STEP * progress(0.5) * 2.0 / SECONDS


## The part of the way that is behind after this part of the time.
static func progress(part: float) -> float:
	const BRAKING := FIRE_SECONDS / SECONDS
	var late := maxf(part - (1.0 - BRAKING), 0.0)
	var slowed := (1.0 - BRAKED) * late * late / (2.0 * BRAKING)
	return (part - slowed) / (1.0 - (1.0 - BRAKED) * BRAKING * 0.5)


func _shed_sparks(delta: float) -> void:
	if _burst_done:
		return
	_shed += delta * 150.0
	while _shed >= 1.0:
		_shed -= 1.0
		if randf() < 0.55:
			# The tail is the nozzle of the rocket.
			var way := _heading(LENGTH)
			_light_spark(Fireworks.Kind.DRIP, _joint(LENGTH), -way * randf_range(20.0, 150.0) + _show._random_direction() * 26.0,
					randf_range(0.6, 1.6), ORANGE.lerp(PALE, randf()), randf_range(1.6, 3.0))
		else:
			var behind := randf() * LENGTH
			_light_spark(Fireworks.Kind.DUST, _joint(behind) + _show._random_direction() * 20.0 * _scale,
					_heading(behind) * 60.0 + _show._random_direction() * 24.0,
					randf_range(0.6, 1.7), GOLD.lerp(PALE, randf()) * 0.8, randf_range(1.1, 2.0))
	if randf() < delta * 22.0:
		_show._smoke(_joint(LENGTH), Vector3.ZERO, _show.now, 1.5)


func _light_spark(kind: Fireworks.Kind, at: Vector3, v: Vector3, life: float, color: Color, size: float) -> void:
	# Sparks do not cross the plane of the text by themselves.
	v.z = 0.0
	_show._spawn(kind, at, v, _show.now, life, color, size)


## A roaring flame: soft glowing clouds that swell and redden, and sparks among them.
func _breathe_fire(delta: float) -> void:
	if not _roared:
		_roared = true
		_show.dragon_roared.emit()
	var way := _heading(-4.0)
	var mouth := _joint(0.0) + way * NOSE * 0.86 * _scale
	_flames += delta * 170.0
	while _flames >= 1.0:
		_flames -= 1.0
		var v := (way + _show._random_direction() * 0.16).normalized() * randf_range(380.0, 760.0) * _scale + way * _speed() * 0.6
		var heat := randf()
		_light_spark(Fireworks.Kind.FLAME, mouth + way * randf() * 14.0, v, randf_range(0.55, 1.15),
				Color(0.85, 0.2, 0.03).lerp(Color(1.0, 0.5, 0.12), heat), randf_range(6.0, 11.0) * _scale)
		if heat < 0.3:
			_light_spark(Fireworks.Kind.EMBER, mouth, v * randf_range(0.9, 1.7) + _show._random_direction() * 60.0,
					randf_range(0.5, 1.3), GOLD, randf_range(1.5, 2.6))


## `part` runs from 0 to 1. The skin falls off as sparks where the fire has come to.
func _burn_up(part: float) -> void:
	var to := lerpf(-NOSE, LENGTH + 90.0, part)
	for i in int((to - _burned_to) * 0.85):
		var behind := randf_range(_burned_to, to)
		var at := _joint(clampf(behind, 0.0, LENGTH)) + _show._random_direction() * 24.0 * _scale
		var v := _heading(clampf(behind, 0.0, LENGTH)) * 90.0 + _show._random_direction() * randf_range(20.0, 150.0)
		var crackling := randf() < 0.25
		_light_spark(Fireworks.Kind.DRIP if crackling else Fireworks.Kind.EMBER, at, v, randf_range(0.7, 2.0),
				RED.lerp(GOLD, randf()), randf_range(1.7, 3.0))
	_burned_to = maxf(to, _burned_to)
	_set_parameter("burned", _burned_to)


## A Chinese chrysanthemum: long red petals with golden tips and a golden heart.
func _burst(at: Vector3) -> void:
	const PETAL := Fireworks.Kind.CHRYSANTHEMUM
	const TIP := Fireworks.Kind.KAMURO
	var half := _show._view / _show._scale * 0.5
	var radius := clampf(minf(half.x, half.y) * 1.05, 360.0, 520.0)
	for i in 170:
		_show._star(PETAL, at, _show._sphere_direction(i, 170) * radius * Fireworks.DRAG[PETAL] * randf_range(0.94, 1.04),
				2.9, RED, 1.35)
	for i in 80:
		var v := Fireworks.keep_behind(TIP, at, _show._sphere_direction(i, 80) * radius * 0.72 * Fireworks.DRAG[TIP])
		_show._spawn(TIP, at, v, _show.now, randf_range(2.8, 3.8), GOLD, randf_range(2.4, 3.2))
	for i in 60:
		_show._star(Fireworks.Kind.CRACKLE, at,
				_show._sphere_direction(i, 60) * radius * 0.35 * Fireworks.DRAG[Fireworks.Kind.CRACKLE], 2.0, PALE, 1.2)
	_show._burst_smoke(at, radius)
	_show._flash(at, GOLD, RED.lerp(GOLD, 0.4), 2.2, 1.5, 1.4)
	_show.shell_burst.emit(1.3, 1.0 - at.z / 600.0)


func _set_parameter(parameter: StringName, value: Variant) -> void:
	for layer_material in _materials:
		layer_material.set_shader_parameter(parameter, value)


# --- The way -------------------------------------------------------------------------

## Points at even distances along the way, from the ground to the burst. `side` 1 starts
## from the left.
static func build_way(half: Vector2, side: float) -> PackedVector3Array:
	# In half views, as seen on the screen, and the depth.
	const KNOTS: Array[Vector3] = [
		Vector3(-0.42, 1.6, -420.0), Vector3(-0.5, 0.95, -400.0), Vector3(-0.58, 0.1, -350.0), Vector3(-0.3, -0.5, -300.0),
		Vector3(0.15, -0.42, -270.0), Vector3(0.6, -0.12, -230.0),
		# Around the right end of the text, and back in front of it.
		Vector3(0.93, 0.08, 0.0), Vector3(0.62, 0.2, 170.0), Vector3(0.0, 0.12, 200.0), Vector3(-0.6, 0.0, 170.0),
		# Around the left end, and up.
		Vector3(-0.93, -0.22, 0.0), Vector3(-0.62, -0.58, -200.0), Vector3(-0.2, -0.6, -260.0), Vector3(0.2, -0.5, -250.0),
	]
	var knots := PackedVector3Array()
	for knot in KNOTS:
		var zoom := Fireworks.CAMERA_DISTANCE / (Fireworks.CAMERA_DISTANCE - knot.z)
		knots.append(Vector3(knot.x * half.x * side / zoom, knot.y * half.y / zoom, knot.z))
	var way: PackedVector3Array = [knots[0]]
	var previous := knots[0]
	var left := STEP
	for i in knots.size() - 1:
		var before := knots[maxi(i - 1, 0)]
		var after := knots[mini(i + 2, knots.size() - 1)]
		for j in range(1, 101):
			var next := knots[i].cubic_interpolate(knots[i + 1], before, after, j / 100.0)
			var length := previous.distance_to(next)
			while length >= left:
				previous = previous.move_toward(next, left)
				way.append(previous)
				length -= left
				left = STEP
			left -= length
			previous = next
	return way


## The place at this distance along the way, which goes on straight beyond both ends.
static func sample(way: PackedVector3Array, distance: float) -> Vector3:
	var place := distance / STEP
	var i := clampi(floori(place), 0, way.size() - 2)
	return way[i] + (way[i + 1] - way[i]) * (place - i)


# --- The body ------------------------------------------------------------------------

## Radius of the body this far behind the neck.
static func girth(behind: float) -> float:
	var part := behind / LENGTH
	return lerpf(17.0, 25.0, smoothstep(0.0, 0.3, part)) * pow(1.0 - smoothstep(0.35, 1.08, part), 0.8) + 1.5


## All sparks of the dragon: {at, facing, color, size, flutter, jaw, number, scale}.
static func build() -> Array[Dictionary]:
	var sparks: Array[Dictionary] = []
	_add_scales(sparks)
	_add_fins(sparks)
	_add_legs(sparks)
	_add_head(sparks)
	return sparks


static func _add(sparks: Array[Dictionary], at: Vector3, color: Color, size: float, facing := Vector2.ZERO, flutter := 0.0, jaw := 0.0, scaly := 0.0) -> void:
	sparks.append({at = at, facing = facing, color = color, size = size, flutter = flutter, jaw = jaw, number = randf(), scale = scaly})


## Rows of scales, every other row moved by half a scale. The back is red, the sides are
## golden and the belly is pale.
static func _add_scales(sparks: Array[Dictionary]) -> void:
	const ROW := 8.0
	for row in int(LENGTH / ROW):
		var behind := row * ROW
		var radius := girth(behind)
		var count := clampi(roundi(radius * TAU / 9.4), 5, 18)
		for i in count:
			var angle := TAU * (i + 0.5 * (row % 2)) / count
			var facing := Vector2(cos(angle), sin(angle))
			var color := RED.lerp(ORANGE, 0.35).lerp(GOLD, smoothstep(0.75, 0.1, facing.x)).lerp(PALE, smoothstep(-0.55, -0.85, facing.x) * 0.7)
			if row % 2 == 0:
				color = color.lerp(ORANGE, 0.45)
			_add(sparks, Vector3(-behind, facing.x * radius, facing.y * radius), color * 0.95,
					clampf(radius * TAU / count * 0.58, 1.6, 6.2), facing, 0.0, 0.0, 1.0)


## Flames along the back, and a tuft at the end of the tail.
static func _add_fins(sparks: Array[Dictionary]) -> void:
	for i in 64:
		var behind := 26.0 + i * 11.8
		var radius := girth(behind)
		var height := 6.0 + radius * 0.62
		for j in 4:
			var q := j / 3.0
			_add(sparks, Vector3(-behind - q * q * 11.0, radius + height * q, 0.0),
					RED.lerp(GOLD, q) * lerpf(0.9, 0.6, q), lerpf(1.7, 1.0, q), Vector2.ZERO, q * 1.8)
	for strand in 9:
		var spread := (strand - 4) / 4.0
		for j in 11:
			var q := (j + 1) / 11.0
			_add(sparks, Vector3(-LENGTH - q * (84.0 - 30.0 * absf(spread)), spread * 30.0 * sin(q * 2.4), 6.0 * sin(strand * 2.0) * q),
					RED.lerp(GOLD, q) * (0.95 - 0.45 * q), lerpf(1.9, 1.0, q), Vector2.ZERO, 7.0 * q)


## Four short legs drawn back in flight, each with a tuft at the elbow and four claws.
static func _add_legs(sparks: Array[Dictionary]) -> void:
	for behind: float in [150.0, 460.0]:
		var radius := girth(behind)
		for flank: float in [-1.0, 1.0]:
			var hip := Vector3(-behind, -radius * 0.45, flank * radius * 0.85)
			var knee := hip + Vector3(-26.0, -15.0, flank * 15.0)
			var foot := knee + Vector3(20.0, -23.0, flank * 4.0)
			for part: Array in [[hip, knee, 6.0], [knee, foot, 4.0]]:
				for i in 9:
					for edge: float in [-1.0, 0.0, 1.0]:
						var at: Vector3 = part[0].lerp(part[1], i / 8.0)
						at.x += edge * part[2] * lerpf(1.0, 0.75, i / 8.0)
						_add(sparks, at, (GOLD if edge == 0.0 else ORANGE) * 0.65, 1.5, Vector2(0.0, flank))
			for claw in 4:
				var way := Vector3(12.0 - claw * 6.5, -8.0 + absf(claw - 1.0) * 1.5, flank * (claw - 1.5) * 3.0)
				for i in 4:
					_add(sparks, foot + way * (i + 1) / 4.0, PALE * 0.9, lerpf(1.6, 0.9, i / 3.0))
			for i in 5:
				_add(sparks, knee + Vector3(-6.0 * (i + 1), 1.5 * i, 0.0), RED.lerp(GOLD, i / 4.0) * 0.8, 1.3, Vector2.ZERO, 0.8 * i)


static func _add_line(sparks: Array[Dictionary], points: PackedVector3Array, gap: float, from: Color, to: Color,
		size: Vector2, facing := Vector2.ZERO, flutter := 0.0, jaw := 0.0) -> void:
	var length := 0.0
	for i in points.size() - 1:
		length += points[i].distance_to(points[i + 1])
	var passed := 0.0
	for i in points.size() - 1:
		var part := points[i].distance_to(points[i + 1])
		var count := maxi(roundi(part / gap), 1)
		for j in count:
			var q := (passed + part * j / count) / length
			_add(sparks, points[i].lerp(points[i + 1], float(j) / count), from.lerp(to, q), lerpf(size.x, size.y, q), facing, flutter * q * q, jaw)
		passed += part


## The outline of the skull from the neck over the brow to the nose, as (forward, up, half width).
const SKULL: PackedVector3Array = [
	Vector3(-6, 17, 12), Vector3(8, 25, 15), Vector3(24, 31, 16), Vector3(37, 30, 15), Vector3(46, 22, 12), Vector3(60, 16, 10),
	Vector3(74, 17, 10), Vector3(85, 21, 9), Vector3(93, 16, 7), Vector3(94, 8, 6),
]
## The upper lip from the nose back to the hinge of the jaw.
const LIP: PackedVector3Array = [
	Vector3(94, 8, 6), Vector3(84, 3, 9), Vector3(66, 2, 11), Vector3(48, 0, 13), Vector3(30, -3, 15), Vector3(16, -4, 16),
]
## The lower jaw from its hinge along the mouth to the chin and back below.
const JAW: PackedVector3Array = [
	Vector3(16, -5, 15), Vector3(32, -6, 13), Vector3(52, -5, 11), Vector3(70, -4, 9), Vector3(82, -1, 7),
	Vector3(84, -8, 6), Vector3(70, -14, 8), Vector3(48, -17, 10), Vector3(26, -18, 12), Vector3(6, -17, 13),
]


static func _add_head(sparks: Array[Dictionary]) -> void:
	for flank: float in [-1.0, 1.0]:
		var skin := Vector2(0.15, flank)
		var mirrored := func(line: PackedVector3Array) -> PackedVector3Array:
			var result := PackedVector3Array()
			for point in line:
				result.append(Vector3(point.x, point.y, point.z * flank))
			return result
		_add_line(sparks, mirrored.call(SKULL), 3.0, GOLD, PALE, Vector2(1.7, 1.7), skin)
		_add_line(sparks, mirrored.call(LIP), 3.0, PALE, GOLD, Vector2(1.6, 1.6), skin)
		_add_line(sparks, mirrored.call(JAW), 3.0, GOLD, GOLD, Vector2(1.6, 1.6), skin, 0.0, 1.0)
		# The skin between the brow and the lip, and that of the jaw.
		for i in 22:
			var x := 2.0 + i * 4.1
			var top := _height(SKULL, x)
			var low := _height(LIP, x) if x > 16.0 else -5.0
			for j in range(1, 6):
				var q := j / 6.0
				_add(sparks, Vector3(x + 2.0 * (j % 2), lerpf(low, top, q), flank * lerpf(15.0, 9.0, x / 94.0) * (1.0 + 0.15 * sin(q * PI))),
						RED.lerp(ORANGE, randf()) * 0.8, 3.6, skin, 0.0, 0.0, 1.0)
		for i in 16:
			var x := 14.0 + i * 4.2
			_add(sparks, Vector3(x, -9.0, flank * lerpf(14.0, 8.0, i / 15.0)), RED * 0.8, 3.4, skin, 0.0, 1.0, 1.0)
			_add(sparks, Vector3(x, -13.0, flank * lerpf(13.0, 7.0, i / 15.0)), RED * 0.7, 3.2, skin, 0.0, 1.0, 1.0)
		# Teeth, the longest ones in front.
		for i in 9:
			var x := 40.0 + i * 5.6
			var long := 7.0 if i >= 7 else 3.5
			for j in 3:
				_add(sparks, Vector3(x, _height(LIP, x) - long * j / 2.0, flank * 9.0), Color(1.0, 0.97, 0.88), 1.25 - 0.3 * j, skin)
				_add(sparks, Vector3(x - 3.0, -4.0 + long * 0.8 * j / 2.0, flank * 8.0), Color(1.0, 0.97, 0.88) * 0.8, 1.15 - 0.3 * j, skin, 0.0, 1.0)
		# An eye below a heavy brow.
		_add(sparks, Vector3(40, 19, flank * 15.5), Color(0.75, 1.0, 0.8) * 1.5, 3.4, skin)
		for i in 7:
			var a := TAU * i / 7.0
			_add(sparks, Vector3(40 + cos(a) * 5.0, 19 + sin(a) * 4.0, flank * 15.5), RED, 1.2, skin)
		_add_line(sparks, [Vector3(52, 21, flank * 14), Vector3(42, 27, flank * 17), Vector3(28, 31, flank * 19), Vector3(14, 38, flank * 22)],
				2.4, PALE, GOLD, Vector2(2.1, 1.2), Vector2.ZERO, 1.5)
		_add(sparks, Vector3(88, 15, flank * 8.0), RED, 2.2, skin)
		# Antlers that sweep back, with two tines.
		_add_line(sparks, [Vector3(20, 30, flank * 9), Vector3(6, 47, flank * 14), Vector3(-14, 59, flank * 19), Vector3(-40, 66, flank * 23), Vector3(-58, 76, flank * 25)],
				2.6, GOLD, PALE, Vector2(2.4, 1.1))
		_add_line(sparks, [Vector3(4, 48, flank * 14), Vector3(2, 62, flank * 17), Vector3(-6, 74, flank * 19)], 2.6, GOLD, PALE, Vector2(1.8, 1.0))
		_add_line(sparks, [Vector3(-20, 61, flank * 20), Vector3(-28, 78, flank * 23)], 2.6, GOLD, PALE, Vector2(1.6, 1.0))
		# A long whisker that trails from the nose.
		var whisker := PackedVector3Array()
		for i in 15:
			var q := i / 14.0
			whisker.append(Vector3(88.0 + 16.0 * sin(q * PI) - 135.0 * q * q, 13.0 + 21.0 * sin(q * 4.4), flank * (9.0 + 32.0 * q)))
		_add_line(sparks, whisker, 2.8, PALE, GOLD * 0.7, Vector2(1.7, 0.8), Vector2.ZERO, 13.0)
	# The ridge of the nose, the beard and the mane.
	for i in 24:
		var x := 2.0 + i * 3.8
		_add(sparks, Vector3(x, _height(SKULL, x) + 2.0, 0.0), ORANGE, 1.6)
	for strand in 7:
		var x := 72.0 - strand * 8.0
		_add_line(sparks, [Vector3(x, -14, 0), Vector3(x - 7, -25, strand % 3 - 1.0), Vector3(x - 21, -35, (strand % 3 - 1.0) * 3.0)],
				2.8, GOLD, RED, Vector2(1.6, 0.9), Vector2.ZERO, 5.0, 1.0)
	for strand in 34:
		var angle := TAU * strand / 34.0
		var out := Vector2(cos(angle), sin(angle))
		var long := randf_range(38.0, 66.0) * (0.75 + 0.25 * out.x)
		_add_line(sparks, [Vector3(4, out.x * 17, out.y * 15), Vector3(-long * 0.4, out.x * 31, out.y * 28), Vector3(-long, out.x * 38, out.y * 34)],
				3.4, RED, GOLD * 0.9, Vector2(2.0, 1.1), Vector2.ZERO, 6.0)


## How high the outline is at this place.
static func _height(line: PackedVector3Array, x: float) -> float:
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		if (x - a.x) * (x - b.x) <= 0.0 and a.x != b.x:
			return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
	return line[0].y if absf(x - line[0].x) < absf(x - line[-1].x) else line[-1].y
