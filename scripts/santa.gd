class_name Santa
extends Node2D
## Santa's sleigh crossing the sky above the text, waving.

## Emitted while flying, at the back of the sleigh in screen coordinates.
signal dust_dropped(at: Vector2, flight_velocity: Vector2)

const FIRST_FLIGHT := 15.0
const FLIGHT_SECONDS := 12.0
const DUST_PER_SECOND := 45.0

# Pixel positions on the canvas that both drawings share.
const CENTER := Vector2(670, 385)
const SIZE := Vector2(940, 430)
const BODY_CORNER := Vector2(200, 170)
const ARM_CORNER := Vector2(480, 232)
const SHOULDER := Vector2(498, 318)
const TAIL := Vector2(235, 500)
const SACK := Vector2(315, 300)
# Santa is small and on the move, so a click this close (in screen units) hits too.
const HIT_MARGIN := 40.0

# The legs of the reindeer, in pixels of the body drawing. Each reaches up under the
# body, which hides the joint. `swing` is the angle from the stretched pose of the
# drawing to the gathered one, `lag` the part of a stride the leg comes later.
const LEGS_CORNER := Vector2(450, 230)
const STRIDES_PER_SECOND := 1.9
const LEGS: Array[Dictionary] = [
	# The far reindeer: front, front, hind, hind.
	{joint = Vector2(872, 254), swing = 0.8, lag = 0.42, shape = [858, 244, 876, 246, 904, 245, 914, 268, 922, 296, 918, 327, 902, 324, 897, 300, 903, 265, 872, 266, 858, 262]},
	{joint = Vector2(826, 268), swing = 0.8, lag = 0.33, shape = [806, 250, 846, 256, 882, 266, 886, 284, 870, 320, 846, 344, 834, 338, 838, 318, 850, 306, 862, 283, 806, 282]},
	{joint = Vector2(640, 296), swing = -0.6, lag = 0.38, shape = [622, 300, 654, 300, 641, 322, 627, 347, 604, 376, 593, 370, 596, 352, 606, 340, 621, 318]},
	{joint = Vector2(684, 296), swing = -0.6, lag = 0.30, shape = [664, 300, 694, 300, 680, 322, 670, 350, 652, 373, 640, 368, 642, 350, 651, 341, 662, 320]},
	# The near one: front, front, hind, hind.
	{joint = Vector2(746, 288), swing = 0.8, lag = 0.09, shape = [722, 272, 746, 280, 782, 280, 802, 308, 819, 346, 816, 360, 792, 354, 788, 330, 768, 302, 740, 300, 722, 296]},
	{joint = Vector2(712, 302), swing = 0.85, lag = 0.0, shape = [684, 282, 720, 290, 752, 299, 764, 314, 785, 346, 793, 376, 784, 383, 764, 372, 759, 350, 737, 320, 684, 320]},
	{joint = Vector2(590, 312), swing = -0.65, lag = 0.08, shape = [566, 298, 614, 300, 604, 320, 586, 334, 562, 346, 546, 378, 526, 406, 510, 404, 511, 386, 520, 376, 536, 352, 540, 338, 574, 326]},
	{joint = Vector2(562, 300), swing = -0.6, lag = 0.0, shape = [533, 292, 592, 292, 592, 312, 574, 326, 540, 338, 520, 344, 506, 362, 494, 390, 472, 410, 458, 404, 460, 382, 470, 374, 488, 350, 502, 324, 531, 308]},
]

var flying := false
## On the screen, per second.
var velocity := Vector2.ZERO

var _material := ShaderMaterial.new()
var _arm := Sprite2D.new()
var _legs: Array[Polygon2D] = []
var _view := Vector2.ONE
var _sky_height := 1.0
var _direction := 1.0
var _time := 0.0
var _wait := INF
var _dust := 0.0
# Draws one frame although not flying; see warm_up().
var _warm := 0


func _ready() -> void:
	_material.shader = preload("res://shaders/santa.gdshader")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	# The arm is the far one, so the body hides its cut edge.
	_arm.texture = preload("res://images/santa_arm.png")
	_arm.centered = false
	_arm.position = SHOULDER - CENTER + Vector2(-6, 2)
	_arm.offset = ARM_CORNER - SHOULDER
	_arm.material = _material
	add_child(_arm)

	for leg in LEGS:
		var outline := PackedVector2Array()
		for i in range(0, leg.shape.size(), 2):
			outline.append(Vector2(leg.shape[i], leg.shape[i + 1]))
		var part := Polygon2D.new()
		part.texture = preload("res://images/santa_legs.png")
		part.polygon = outline * Transform2D(0.0, leg.joint)
		part.uv = outline * Transform2D(0.0, LEGS_CORNER)
		part.position = BODY_CORNER + leg.joint - CENTER
		part.material = _material
		add_child(part)
		_legs.append(part)

	var body := Sprite2D.new()
	body.texture = preload("res://images/santa.png")
	body.centered = false
	body.position = BODY_CORNER - CENTER
	# Imported at half size, because it is never shown larger than that.
	body.scale = SIZE / body.texture.get_size()
	body.material = _material
	add_child(body)
	visible = false


## Draws the sleigh once, far too small to cover a pixel, which compiles its shader
## ahead of time. Culling would skip it off the screen or fully transparent.
func warm_up() -> void:
	_warm = 1
	visible = true
	position = Vector2(0.1, 0.1)
	scale = Vector2.ONE * 0.0001


## Starts waiting for the first flight.
func reset() -> void:
	stop()
	_wait = FIRST_FLIGHT


## For testing: takes off right now, unless already flying.
func fly_now() -> void:
	_wait = 0.0


func stop() -> void:
	flying = false
	visible = false
	_wait = INF


## `sky_height` is the free space between the top of the screen and the text.
func layout(view: Vector2, sky_height: float) -> void:
	_view = view
	_sky_height = sky_height


func is_hit(at: Vector2) -> bool:
	return flying and Rect2(BODY_CORNER - CENTER, SIZE).grow(HIT_MARGIN / absf(scale.y)) \
			.has_point(transform.affine_inverse() * at)


## Where the sack of presents is on the screen.
func sack_position() -> Vector2:
	return transform * (SACK - CENTER)


## The presents that fall from the sleigh are lit in the same way.
func light_material() -> ShaderMaterial:
	return _material


func set_lights(positions: PackedVector4Array, colors: PackedVector4Array, count: int) -> void:
	_material.set_shader_parameter("light_pos", positions)
	_material.set_shader_parameter("light_color", colors)
	_material.set_shader_parameter("light_count", count)


func advance(delta: float) -> void:
	if _warm > 0:
		_warm -= 1
		return
	if not flying:
		visible = false
		_wait -= delta
		if _wait > 0.0:
			return
		flying = true
		visible = true
		_time = 0.0
		_direction = [-1.0, 1.0].pick_random()
	_time += delta
	var progress := _time / FLIGHT_SECONDS
	if progress >= 1.0:
		stop()
		_wait = randf_range(45.0, 90.0)
		return

	var height := clampf(_sky_height * 0.8, _view.y * 0.13, _view.y * 0.26)
	var size := minf(height / SIZE.y, _view.x * 0.62 / SIZE.x) / 6.0
	var travel := _view.x + SIZE.x * size * 1.3
	var swing := _sky_height * 0.08
	var phase := _time * 1.5
	var middle := maxf(_sky_height * 0.5, SIZE.y * size * 0.62 + swing)
	position = Vector2(
			_view.x * 0.5 + _direction * (progress - 0.5) * travel,
			middle + sin(phase) * swing)
	scale = Vector2(size * _direction, size)
	# Tilt along the direction of flight.
	var speed := Vector2(_direction * travel / FLIGHT_SECONDS, cos(phase) * 1.5 * swing)
	velocity = speed
	rotation = _direction * atan2(speed.y, absf(speed.x))
	_arm.rotation = 0.05 + sin(_time * 7.5) * 0.3
	# A flying gallop: all legs gather under the body and stretch out again.
	for i in LEGS.size():
		var stride: float = _time * STRIDES_PER_SECOND - LEGS[i].lag
		_legs[i].rotation = LEGS[i].swing * (0.5 - 0.5 * cos(stride * TAU))

	_dust += delta * DUST_PER_SECOND
	while _dust >= 1.0:
		_dust -= 1.0
		var spot := TAIL + Vector2(randf_range(0.0, 60.0), randf_range(-110.0, 70.0))
		dust_dropped.emit(transform * (spot - CENTER), speed)
