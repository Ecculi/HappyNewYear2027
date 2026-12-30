class_name Embers
extends MultiMeshInstance2D
## Sparks that fall in the plane of the text, bounce off the letters and come to rest
## on top of them and inside their holes, where they slowly burn out.
##
## The number of sparks is fixed, so nothing is allocated while the show runs.
## Positions and speeds are in pixels of the collision mask.

const COUNT := 384
const DRAG := 1.3
const GRAVITY := 270.0
const BOUNCE := 0.38
const FRICTION := 0.8
# Slower than this (world units per second), a spark stays where it lands.
const REST_SPEED := 42.0

enum { FREE, FLYING, RESTING }

## The number of sparks lying on the letters.
var resting := 0

var _mask := PackedByteArray()
var _mask_size := Vector2i.ZERO
# Mask pixels in a world unit, and screen pixels in a mask pixel.
var _unit := 1.0
var _pixel := 2.0
var _material := ShaderMaterial.new()
var _free := PackedInt32Array()
# The sparks in use, so that a frame need not look at the free ones.
var _active := PackedInt32Array()
var _state := PackedByteArray()
# Whether the spark has left the front of the letter it broke on.
var _loose := PackedByteArray()
var _position := PackedVector2Array()
var _velocity := PackedVector2Array()
var _end := PackedFloat64Array()
# Start and length of the burning, as the shader gets them.
var _burning := PackedVector2Array()
# Draws one frame although no spark is in use; see warm_up().
var _warm := 0


func _init() -> void:
	_state.resize(COUNT)
	_loose.resize(COUNT)
	_position.resize(COUNT)
	_velocity.resize(COUNT)
	_end.resize(COUNT)
	_burning.resize(COUNT)
	_material.shader = preload("res://shaders/embers.gdshader")
	material = _material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = Quad.build()
	multimesh.instance_count = COUNT
	clear()


func _ready() -> void:
	# Instance transforms hold more than a place, so automatic culling would be wrong.
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, Rect2(-1e6, -1e6, 2e6, 2e6))


func clear() -> void:
	_state.fill(FREE)
	_free.resize(COUNT)
	for i in COUNT:
		_free[i] = i
		multimesh.set_instance_custom_data(i, Color(0.0, 0.0, 0.0, 0.0))
	_active.clear()
	resting = 0
	visible = false


## Draws the layer once with nothing in it, which compiles its shader ahead of time.
func warm_up() -> void:
	_warm = 1
	visible = true


func set_mask(mask: PackedByteArray, mask_size: Vector2i, unit: float, pixel: float) -> void:
	clear()
	_mask = mask
	_mask_size = mask_size
	_unit = unit
	_pixel = pixel
	_material.set_shader_parameter("view_scale", unit * pixel)


## A letter is gone from this part of the mask, and the sparks lying on it fall on.
func remove_letter(mask: PackedByteArray, rect: Rect2) -> void:
	_mask = mask
	for i in COUNT:
		if _state[i] == RESTING and rect.has_point(_position[i]):
			_state[i] = FLYING
			resting -= 1


## `at` and `velocity` are in world units. Does nothing while all sparks are in use.
func add(at: Vector2, velocity: Vector2, color: Color, size: float, now: float) -> void:
	if _free.is_empty() or _mask.is_empty():
		return
	var i := _free[-1]
	_free.resize(_free.size() - 1)
	_active.append(i)
	_position[i] = at * _unit + Vector2(_mask_size) * 0.5
	_velocity[i] = velocity * _unit
	_state[i] = FLYING
	_loose[i] = 0
	multimesh.set_instance_color(i, Color(color.r, color.g, color.b, size))
	_burn(i, now, randf_range(2.6, 4.2), false)
	visible = true


func advance(delta: float, now: float) -> void:
	if not visible:
		return
	_material.set_shader_parameter("now", now)
	var slowdown := exp(-DRAG * delta)
	var pull := GRAVITY * _unit * delta
	for k in range(_active.size() - 1, -1, -1):
		var i := _active[k]
		if now >= _end[i]:
			_release(i)
		elif _state[i] == FLYING:
			_velocity[i] = _velocity[i] * slowdown + Vector2(0.0, pull)
			_fly(i, delta, now)
		if _state[i] == FREE:
			_active[k] = _active[-1]
			_active.resize(_active.size() - 1)
	if _warm > 0:
		_warm -= 1
	elif _active.is_empty():
		visible = false


func _fly(i: int, delta: float, now: float) -> void:
	var p := _position[i]
	var v := _velocity[i]
	# At most one pixel at a time, so that not even a thin line is jumped over.
	var steps := ceili(v.length() * delta)
	var part := delta / maxi(steps, 1)
	# The test of _is_letter() written out: this loop is the hot spot of a frame.
	var width := _mask_size.x
	var height := _mask_size.y
	for step in steps:
		var next := p + v * part
		if next.x < 0.0 or next.y < 0.0 or next.x >= width or next.y >= height \
				or _mask[int(next.y) * width + int(next.x)] <= 127:
			_loose[i] = 1
			p = next
			continue
		if _loose[i] == 0:
			# Still falling in front of the letter.
			p = next
			continue
		var normal := _normal(next)
		var inward := v.dot(normal)
		if inward < 0.0:
			v -= normal * inward * (1.0 + BOUNCE * randf_range(0.6, 1.3))
			v -= (v - normal * v.dot(normal)) * (1.0 - FRICTION)
		if normal.y < -0.55 and v.length() < REST_SPEED * _unit:
			_position[i] = p
			_velocity[i] = Vector2.ZERO
			_state[i] = RESTING
			resting += 1
			_burn(i, now, randf_range(7.0, 15.0), true)
			return
		# The rest of this frame goes in the new direction.
		if _is_letter(p.x + v.x * part, p.y + v.y * part):
			break
	_position[i] = p
	_velocity[i] = v
	if p.y > _mask_size.y + 10.0 or p.x < -10.0 or p.x > _mask_size.x + 10.0:
		_release(i)
	else:
		_place(i, _burning[i])


## The direction out of the letter around a point on its edge.
func _normal(p: Vector2) -> Vector2:
	var sum := Vector2.ZERO
	for y in range(-3, 4):
		for x in range(-3, 4):
			if not _is_letter(p.x + x, p.y + y):
				sum += Vector2(x, y)
	return sum.normalized() if sum.length_squared() > 0.01 else Vector2.UP


func _is_letter(x: float, y: float) -> bool:
	if x < 0.0 or y < 0.0 or x >= _mask_size.x or y >= _mask_size.y:
		return false
	return _mask[int(y) * _mask_size.x + int(x)] > 127


func _burn(i: int, now: float, life: float, at_rest: bool) -> void:
	_end[i] = now + life
	_burning[i] = Vector2(now, life)
	multimesh.set_instance_custom_data(i, Color(1.0, 1.0 if at_rest else 0.0, randf(), 0.0))
	_place(i, _burning[i])


func _place(i: int, burning: Vector2) -> void:
	multimesh.set_instance_transform_2d(i, Transform2D(_velocity[i] * _pixel, burning, _position[i] * _pixel))


func _release(i: int) -> void:
	if _state[i] == RESTING:
		resting -= 1
	_state[i] = FREE
	_free.append(i)
	multimesh.set_instance_custom_data(i, Color(0.0, 0.0, 0.0, 0.0))
