class_name Aurora
extends SubViewport
## Northern lights that slowly rise at every tenth minute of the clock and last
## one to two minutes; it snows at the fifth minutes in between, and now and then both
## come together. Everything follows from the clock, so all viewers see the same display. A show never opens with the lights: one that starts during a display, or
## just before it, waits for the next.

const PERIOD := 300.0
const FADE_IN := 25.0
const FADE_OUT := 20.0
# The dark sky a show has at least before its first display.
const DARK_START := 30.0
const MAX_WIDTH := 480.0
# The lights move so slowly that every second frame is enough for them.
const FRAMES_PER_PICTURE := 2
# Displays started and hidden by hand appear and vanish quickly.
const MANUAL_FADE_IN := 3.0
const HIDE_SECONDS := 1.5
# They make way for the program of the new year, and come back slowly after it.
const GIVE_WAY_SECONDS := 6.0
const RETURN_SECONDS := 12.0

## Four independent smooth noises in one tiling texture for the smoke of the sky.
var noise_map := _build_noise()
## The sky belongs to something else for now, so the lights fade out until it is over.
var gives_way := false

var _material := ShaderMaterial.new()
var _canvas := ColorRect.new()
var _display := -1
var _duration := 0.0
var _brightness := 1.0
var _amount := 0.5
# How strongly the display swells and fades while it lasts, and its rhythm.
var _swell := 0.3
var _phase := 0.0
var _pace := 1.0
var _start := 0.0

var _manual := false
var _manual_start := 0.0
var _manual_display := 0
var _hiding := false
var _hide_gain := 1.0
var _way_gain := 1.0
# Started by hand while the lights should give way: then they show all the same.
var _insists := false
var _skipped_period := -1
var _first_period := 0
var _last_clock := 0.0
var _showing := false
var _frame := 0
# Draws one picture although no display is on; see warm_up().
var _warm := 0


static func is_turn(period: int) -> bool:
	return posmod(period, 2) == 0 or Snow.is_shared(period)


func _ready() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_material.shader = preload("res://shaders/aurora.gdshader")
	_material.set_shader_parameter("cells", _build_cells())
	_canvas.material = _material
	add_child(_canvas)


## `sharpness` makes the picture smaller on slow computers.
func layout(view: Vector2, sharpness := 1.0) -> void:
	# The lights are soft, so a small picture is enough.
	var factor := minf(MAX_WIDTH * sharpness / maxf(view.x, view.y), 1.0)
	size = Vector2i((view * factor).ceil()).max(Vector2i(2, 2))
	_canvas.size = size
	_material.set_shader_parameter("aspect", view.x / view.y)


## Call when a show starts.
func begin(clock: float) -> void:
	_manual = false
	_insists = false
	_hiding = false
	_hide_gain = 1.0
	_first_period = ceili((clock + DARK_START) / PERIOD)
	stop()


func stop() -> void:
	_showing = false
	render_target_update_mode = SubViewport.UPDATE_DISABLED


## Draws one dark picture, which compiles the shader ahead of time.
func warm_up() -> void:
	_warm = 1


## Returns whether the lights are visible at this moment of the wall clock.
func advance(clock: float) -> bool:
	if _warm > 0:
		_warm -= 1
		_material.set_shader_parameter("strength", 0.0)
		render_target_update_mode = SubViewport.UPDATE_ONCE
		return false
	var delta := clampf(clock - _last_clock, 0.0, 0.1)
	_last_clock = clock
	_way_gain = move_toward(_way_gain, 0.0 if gives_way else 1.0, delta / (GIVE_WAY_SECONDS if gives_way else RETURN_SECONDS))
	var period := floori(clock / PERIOD)
	if _hiding:
		_hide_gain -= delta / HIDE_SECONDS
		if _hide_gain <= 0.0:
			_end_manual(period)
	if _manual and clock - _manual_start >= _duration and _display == _manual_display:
		_end_manual(period)
	if not _manual and (not is_turn(period) or period == _skipped_period or period < _first_period):
		stop()
		return false

	var age := clock - _manual_start if _manual else fposmod(clock, PERIOD)
	var display := _manual_display if _manual else period
	var fade_in := MANUAL_FADE_IN if _manual else FADE_IN
	if display != _display:
		_display = display
		_choose_look(display)
	var level := _hide_gain * smoothstep(0.0, fade_in, age) * (1.0 - smoothstep(_duration - FADE_OUT, _duration, age))
	if not _insists:
		level *= smoothstep(0.0, 1.0, _way_gain)
	if level <= 0.0:
		stop()
		return false
	# Uneven swelling, never the same twice.
	var wave := 0.6 * sin(age * 0.17 + _phase) + 0.4 * sin(age * 0.43 + _phase * 2.7)
	level *= exp(wave * _swell)
	var spread := 0.12 * sin(age * 0.11 + _phase * 1.9)
	_material.set_shader_parameter("amount", clampf(_amount + spread, 0.0, 1.0))
	_material.set_shader_parameter("strength", level * _brightness)
	_material.set_shader_parameter("time", _start + age * _pace)
	_frame += 1
	if not _showing or _frame % FRAMES_PER_PICTURE == 0:
		render_target_update_mode = SubViewport.UPDATE_ONCE
	_showing = true
	return true


func is_showing() -> bool:
	return _showing and not _hiding


## For testing: hides the lights if they are showing, otherwise starts a new
## random display at once. The clock takes over again after either.
func toggle(clock: float) -> void:
	if is_showing():
		_hiding = true
		return
	_manual = true
	_insists = gives_way
	_manual_start = clock
	_manual_display = randi()
	_hiding = false
	_hide_gain = 1.0


## Skips the rest of the running period, so that a scheduled display does not pop
## up in the middle.
func _end_manual(period: int) -> void:
	_manual = false
	_insists = false
	_hiding = false
	_hide_gain = 1.0
	_skipped_period = period


func _choose_look(display: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(display)
	_duration = random.randf_range(65.0, 120.0)
	# From a few faint stretches to two whole bands. Rich displays tend to be brighter
	# too, but not always.
	_amount = random.randf_range(0.4, 1.0)
	_brightness = lerpf(0.75, 1.35, lerpf(_amount, random.randf(), 0.5))
	_swell = random.randf_range(0.12, 0.4)
	_phase = random.randf() * TAU
	_start = random.randf() * 300.0
	# The looks of RuneDraught: a green curtain, a low turquoise arc, tall violet folds
	# and a rose glow. Green is the most common in nature.
	var looks: Array[Dictionary] = [
		{low = Vector3(0.18, 1.0, 0.45), high = Vector3(0.55, 0.22, 0.85), distance = 3.6, folds = 1.0, height = 3.2, pace = 1.0},
		{low = Vector3(0.08, 0.90, 0.85), high = Vector3(0.15, 0.48, 1.0), distance = 4.5, folds = 0.45, height = 1.8, pace = 0.6},
		{low = Vector3(0.48, 0.40, 1.0), high = Vector3(1.0, 0.22, 0.72), distance = 3.2, folds = 2.2, height = 4.1, pace = 1.25},
		{low = Vector3(1.0, 0.38, 0.48), high = Vector3(0.85, 0.22, 0.38), distance = 4.0, folds = 1.45, height = 2.7, pace = 0.82},
	]
	var look := looks[[0, 0, 0, 0, 1, 1, 2, 3][random.randi() % 8]]
	_pace = look.pace * random.randf_range(0.85, 1.2)
	_material.set_shader_parameter("low_color", look.low)
	_material.set_shader_parameter("high_color", look.high)
	_material.set_shader_parameter("distance_out", look.distance * random.randf_range(0.9, 1.1))
	_material.set_shader_parameter("folds", look.folds * random.randf_range(1.2, 2.0))
	_material.set_shader_parameter("height", look.height * random.randf_range(0.8, 1.2))
	_material.set_shader_parameter("along_offset", random.randf_range(-60.0, 60.0))
	# Mostly in the upper part of the screen; one in seven comes further down.
	_material.set_shader_parameter("lower", random.randf_range(0.12, 0.25) if random.randf() < 0.14 else 0.0)


## One random value per texel; the shader smooths between them.
static func _build_cells() -> ImageTexture:
	const SIZE := 256
	var random := RandomNumberGenerator.new()
	random.seed = 2027
	var data := PackedByteArray()
	data.resize(SIZE * SIZE)
	for i in data.size():
		data[i] = random.randi() & 255
	return ImageTexture.create_from_image(Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_R8, data))


static func _build_noise() -> ImageTexture:
	const SIZE := 256
	var channels: Array[PackedByteArray] = []
	for i in 4:
		var noise := FastNoiseLite.new()
		noise.seed = 71 + i
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		noise.fractal_octaves = 2
		noise.fractal_gain = 0.35
		noise.frequency = 0.022
		channels.append(noise.get_seamless_image(SIZE, SIZE).get_data())
	# Whole pixels at a time, which is much faster than single bytes.
	var pixels := PackedInt32Array()
	pixels.resize(SIZE * SIZE)
	var r := channels[0]
	var g := channels[1]
	var b := channels[2]
	var a := channels[3]
	for i in SIZE * SIZE:
		pixels[i] = r[i] | g[i] << 8 | b[i] << 16 | a[i] << 24
	return ImageTexture.create_from_image(Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, pixels.to_byte_array()))
