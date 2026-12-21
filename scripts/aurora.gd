class_name Aurora
extends SubViewport
## Northern lights that slowly rise at every fifth minute of the clock and last
## one to two minutes. Everything follows from the clock, so a page opened in the
## middle of a display joins it, and all viewers see the same one.

const PERIOD := 300.0
const FADE_IN := 25.0
const FADE_OUT := 20.0
const MAX_WIDTH := 480.0

## Four independent smooth noises in one tiling texture; the sky's smoke uses it too.
var noise_map := _build_noise()

var _material := ShaderMaterial.new()
var _canvas := ColorRect.new()
var _display := -1
var _duration := 0.0
var _brightness := 1.0
var _pace := 1.0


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


## Returns whether the lights are visible at this moment of the wall clock.
func advance(clock: float) -> bool:
	var age := fposmod(clock, PERIOD)
	var display := floori(clock / PERIOD)
	if display != _display:
		_display = display
		_choose_look(display)
	var level := smoothstep(0.0, FADE_IN, age) * (1.0 - smoothstep(_duration - FADE_OUT, _duration, age))
	if level <= 0.0:
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		return false
	# Slow breathing of the whole display.
	level *= 1.0 + 0.16 * sin(age * 0.23) + 0.09 * sin(age * 0.61 + 1.0)
	_material.set_shader_parameter("intensity", level * _brightness)
	_material.set_shader_parameter("time", age * _pace)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	return true


func _choose_look(display: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(display)
	_duration = random.randf_range(65.0, 120.0)
	_brightness = random.randf_range(0.8, 1.25)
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
	var data := PackedByteArray()
	data.resize(SIZE * SIZE * 4)
	for i in SIZE * SIZE:
		for channel in 4:
			data[i * 4 + channel] = channels[channel][i]
	return ImageTexture.create_from_image(Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, data))
