class_name Snow
extends Node
## Snow that floats down at every other display of the sky; the northern lights have
## the ones in between, and now and then both come together. Follows from the clock like them and never opens a show.
##
## The flakes are written once. The graphics card moves them, so a snowfall neither
## allocates memory nor costs anything while it does not snow.

const COUNT := 720
const FADE_IN := 22.0
const FADE_OUT := 18.0
const MANUAL_FADE_IN := 4.0
const HIDE_SECONDS := 2.0
const SHARED_ONE_IN := 4

## Behind the text, and in front of it.
var back := MultiMeshInstance2D.new()
var front := MultiMeshInstance2D.new()

## Strength of the snowfall right now, 0 to 1.
var strength := 0.0

var _material := ShaderMaterial.new()
var _display := -1
var _duration := 0.0
var _amount := 1.0
var _phase := 0.0
var _first_period := 0
var _skipped_period := -1
var _manual := false
var _manual_start := 0.0
var _manual_display := 0
var _hide_start := INF
# Draws one frame although it does not snow; see warm_up().
var _warm := 0


static func is_turn(period: int) -> bool:
	return posmod(period, 2) == 1 or is_shared(period)


## Whether it snows under northern lights: at random, one display in SHARED_ONE_IN.
## The same for all viewers, as it follows from the number of the period alone.
static func is_shared(period: int) -> bool:
	var random := RandomNumberGenerator.new()
	random.seed = hash("both %d" % period)
	return random.randi() % SHARED_ONE_IN == 0


func _init() -> void:
	_material.shader = preload("res://shaders/snow.gdshader")
	# A flake in front of the text is close to the viewer: large, soft and faint.
	_fill(back, COUNT * 3 / 4, 0.0, 0.62)
	_fill(front, COUNT / 4, 0.5, 1.0)


func _ready() -> void:
	for layer: MultiMeshInstance2D in [back, front]:
		RenderingServer.canvas_item_set_custom_rect(layer.get_canvas_item(), true, Rect2(-1e6, -1e6, 2e6, 2e6))


func layout(view: Vector2, view_scale: float) -> void:
	_material.set_shader_parameter("view", view)
	_material.set_shader_parameter("view_scale", view_scale)


func set_lights(positions: PackedVector4Array, colors: PackedVector4Array, count: int) -> void:
	if not back.visible:
		return
	_material.set_shader_parameter("light_pos", positions)
	_material.set_shader_parameter("light_color", colors)
	_material.set_shader_parameter("light_count", count)


## Call when a show starts.
func begin(clock: float) -> void:
	_manual = false
	_hide_start = INF
	_first_period = ceili((clock + Aurora.DARK_START) / Aurora.PERIOD)
	stop()


func stop() -> void:
	strength = 0.0
	back.visible = false
	front.visible = false


func is_showing() -> bool:
	return back.visible and _hide_start == INF


## For testing: starts or ends a snowfall right now.
func toggle(clock: float) -> void:
	if is_showing():
		_hide_start = clock
		return
	_manual = true
	_manual_start = clock
	_manual_display = randi()
	_hide_start = INF


## Draws both layers once with no flakes showing, which compiles their shader ahead of time.
func warm_up() -> void:
	_warm = 1


func advance(clock: float) -> void:
	var level := _level(clock)
	strength = level * _amount
	back.visible = level > 0.0 or _warm > 0
	front.visible = back.visible
	_warm = maxi(_warm - 1, 0)
	if back.visible:
		_material.set_shader_parameter("amount", strength)
		_material.set_shader_parameter("time", _phase + clock - (_manual_start if _manual else _display * Aurora.PERIOD))


func _level(clock: float) -> float:
	var period := floori(clock / Aurora.PERIOD)
	if clock - _hide_start >= HIDE_SECONDS or (_manual and clock - _manual_start >= _duration and _display == _manual_display):
		# The rest of a scheduled snowfall must not pop up after one started by hand.
		_manual = false
		_hide_start = INF
		_skipped_period = period
	if not _manual and (not is_turn(period) or period < _first_period or period == _skipped_period):
		return 0.0
	var display := _manual_display if _manual else period
	if display != _display:
		_display = display
		var random := RandomNumberGenerator.new()
		random.seed = hash(display)
		_duration = random.randf_range(90.0, 140.0)
		_amount = random.randf_range(0.6, 1.0)
		_phase = random.randf() * 200.0
	var age := clock - _manual_start if _manual else fposmod(clock, Aurora.PERIOD)
	var level := smoothstep(0.0, MANUAL_FADE_IN if _manual else FADE_IN, age) \
			* (1.0 - smoothstep(_duration - FADE_OUT, _duration, age))
	if _hide_start != INF:
		level *= 1.0 - smoothstep(0.0, HIDE_SECONDS, clock - _hide_start)
	return level


## Every flake gets a place, a nearness (0 far, 1 close) and random numbers for good.
func _fill(layer: MultiMeshInstance2D, count: int, nearness_from: float, nearness_to: float) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = count
	var flakes := MultiMesh.new()
	flakes.transform_format = MultiMesh.TRANSFORM_2D
	flakes.use_custom_data = true
	flakes.mesh = Quad.build()
	flakes.instance_count = count
	for i in count:
		# Most flakes are far away.
		var nearness := lerpf(nearness_from, nearness_to, pow(random.randf(), 1.7))
		flakes.set_instance_transform_2d(i, Transform2D(
				Vector2(nearness, float(i) / count), Vector2(random.randf(), random.randf()),
				Vector2(random.randf(), random.randf())))
		flakes.set_instance_custom_data(i, Color(random.randf(), random.randf(), random.randf(), random.randf()))
	layer.multimesh = flakes
	layer.material = _material
	layer.visible = false
