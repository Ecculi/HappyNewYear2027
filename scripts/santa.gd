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

var flying := false

var _material := ShaderMaterial.new()
var _arm := Sprite2D.new()
var _view := Vector2.ONE
var _sky_height := 1.0
var _direction := 1.0
var _time := 0.0
var _wait := INF
var _dust := 0.0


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

	var body := Sprite2D.new()
	body.texture = preload("res://images/santa.png")
	body.centered = false
	body.position = BODY_CORNER - CENTER
	# Imported at half size, because it is never shown larger than that.
	body.scale = SIZE / body.texture.get_size()
	body.material = _material
	add_child(body)
	visible = false


## Starts waiting for the first flight.
func reset() -> void:
	stop()
	_wait = FIRST_FLIGHT


func stop() -> void:
	flying = false
	visible = false
	_wait = INF


## `sky_height` is the free space between the top of the screen and the text.
func layout(view: Vector2, sky_height: float) -> void:
	_view = view
	_sky_height = sky_height


func set_lights(positions: PackedVector4Array, colors: PackedVector4Array, count: int) -> void:
	if not visible:
		return
	_material.set_shader_parameter("light_pos", positions)
	_material.set_shader_parameter("light_color", colors)
	_material.set_shader_parameter("light_count", count)


func advance(delta: float) -> void:
	if not flying:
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
	rotation = _direction * atan2(speed.y, absf(speed.x))
	_arm.rotation = 0.05 + sin(_time * 7.5) * 0.3

	_dust += delta * DUST_PER_SECOND
	while _dust >= 1.0:
		_dust -= 1.0
		var spot := TAIL + Vector2(randf_range(0.0, 60.0), randf_range(-110.0, 70.0))
		dust_dropped.emit(transform * (spot - CENTER), speed)
