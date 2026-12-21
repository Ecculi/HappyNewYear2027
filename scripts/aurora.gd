class_name Aurora
extends SubViewport
## Northern lights that slowly rise at every fifth minute of the clock and last
## one to two minutes. Everything follows from the clock, so all viewers see the same
## display. A show never opens with the lights: one that starts during a display, or
## just before it, waits for the next.

const PERIOD := 300.0
const FADE_IN := 25.0
const FADE_OUT := 20.0
# The dark sky a show has at least before its first display.
const DARK_START := 30.0
const MAX_WIDTH := 480.0
# Displays started and hidden by hand appear and vanish quickly.
const MANUAL_FADE_IN := 3.0
const HIDE_SECONDS := 1.5

## Four independent smooth noises in one tiling texture; the sky's smoke uses it too.
var noise_map := _build_noise()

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

var _manual := false
var _manual_start := 0.0
var _manual_display := 0
var _hiding := false
var _hide_gain := 1.0
var _skipped_period := -1
var _first_period := 0
var _last_clock := 0.0


func _ready() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_material.shader = preload("res://shaders/aurora.gdshader")
	_material.set_shader_parameter("noise_map", noise_map)
	_canvas.material = _material
	add_child(_canvas)


func layout(view: Vector2) -> void:
	# The lights are soft, so a small picture is enough.
	var factor := minf(MAX_WIDTH / maxf(view.x, view.y), 1.0)
	size = Vector2i((view * factor).ceil()).max(Vector2i(2, 2))
	_canvas.size = size
	_material.set_shader_parameter("aspect", view.x / view.y)


## Call when a show starts.
func begin(clock: float) -> void:
	_manual = false
	_hiding = false
	_hide_gain = 1.0
	_first_period = ceili((clock + DARK_START) / PERIOD)
	render_target_update_mode = SubViewport.UPDATE_DISABLED


## Returns whether the lights are visible at this moment of the wall clock.
func advance(clock: float) -> bool:
	var delta := clampf(clock - _last_clock, 0.0, 0.1)
	_last_clock = clock
	var period := floori(clock / PERIOD)
	if _hiding:
		_hide_gain -= delta / HIDE_SECONDS
		if _hide_gain <= 0.0:
			_end_manual(period)
	if _manual and clock - _manual_start >= _duration and _display == _manual_display:
		_end_manual(period)
	if not _manual and (period == _skipped_period or period < _first_period):
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		return false

	var age := clock - _manual_start if _manual else fposmod(clock, PERIOD)
	var display := _manual_display if _manual else period
	var fade_in := MANUAL_FADE_IN if _manual else FADE_IN
	if display != _display:
		_display = display
		_choose_look(display)
	var level := _hide_gain * smoothstep(0.0, fade_in, age) * (1.0 - smoothstep(_duration - FADE_OUT, _duration, age))
	if level <= 0.0:
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		return false
	# Uneven swelling: quiet spells and sudden flare-ups, never the same twice.
	var wave := 0.6 * sin(age * 0.17 + _phase) + 0.4 * sin(age * 0.43 + _phase * 2.7)
	level *= exp(wave * _swell)
	var spread := 0.22 * sin(age * 0.11 + _phase * 1.9)
	_material.set_shader_parameter("amount", clampf(_amount + spread, 0.0, 1.0))
	_material.set_shader_parameter("intensity", level * _brightness)
	_material.set_shader_parameter("time", age * _pace)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	return true


func is_showing() -> bool:
	return render_target_update_mode == SubViewport.UPDATE_ALWAYS and not _hiding


## For testing: hides the lights if they are showing, otherwise starts a new
## random display at once. The clock takes over again after either.
func toggle(clock: float) -> void:
	if is_showing():
		_hiding = true
		return
	_manual = true
	_manual_start = clock
	_manual_display = randi()
	_hiding = false
	_hide_gain = 1.0


## Skips the rest of the running period, so that a scheduled display does not pop
## up in the middle.
func _end_manual(period: int) -> void:
	_manual = false
	_hiding = false
	_hide_gain = 1.0
	_skipped_period = period


func _choose_look(display: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(display)
	_duration = random.randf_range(65.0, 120.0)
	# From a faint lone band to a storm that fills the sky. Rich displays tend to
	# be bright too, but not always.
	_amount = random.randf()
	_brightness = lerpf(0.5, 1.7, clampf(lerpf(_amount, random.randf(), 0.5), 0.0, 1.0))
	# Mostly in the upper part of the screen; one in seven comes further down.
	var reach := random.randf_range(22.0, 30.0) if random.randf() < 0.14 else random.randf_range(11.0, 16.0)
	_material.set_shader_parameter("reach", reach)
	_swell = random.randf_range(0.2, 0.75)
	_phase = random.randf() * TAU
	_pace = random.randf_range(0.8, 1.7)
	_material.set_shader_parameter("offset", Vector2(random.randf(), random.randf()) * 60.0)
	_material.set_shader_parameter("heading", random.randf_range(-0.7, 0.7))
	_material.set_shader_parameter("stretch", random.randf_range(0.55, 1.1))
	_material.set_shader_parameter("height", random.randf_range(0.75, 1.5))
	_material.set_shader_parameter("sharpness", random.randf_range(0.7, 1.3))
	# Oxygen glows green low down and red high up, nitrogen violet. Green is the
	# most common in nature, so most of the displays are led by it.
	var looks: Array[Array] = [
		[Color(0.16, 1.0, 0.42), Color(0.08, 0.75, 0.50), Color(0.30, 0.18, 0.70)],
		[Color(0.16, 1.0, 0.42), Color(0.08, 0.75, 0.50), Color(0.30, 0.18, 0.70)],
		[Color(0.35, 1.0, 0.35), Color(0.30, 0.70, 0.35), Color(0.85, 0.10, 0.22)],
		[Color(0.20, 0.95, 0.60), Color(0.18, 0.50, 0.85), Color(0.60, 0.15, 0.85)],
		[Color(0.40, 0.95, 0.50), Color(0.65, 0.30, 0.70), Color(0.95, 0.12, 0.45)],
	]
	var look: Array = looks[random.randi() % looks.size()]
	for i in 3:
		var color: Color = look[i]
		var parameter: String = ["low_color", "middle_color", "high_color"][i]
		_material.set_shader_parameter(parameter, Vector3(color.r, color.g, color.b))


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
