class_name RainbowWaves
extends RefCounted
## Rainbow shells that sweep across the sky four times, back and forth and closer each
## time: the first wave is tiny in the distance, and the last one goes in front of the text
## from left to right. Every shell opens at a height of its own.

## From the first launch until the ordinary rockets go on.
const SECONDS := 13.5
# The next wave sets off when the last shells of the one before have just opened.
const WAVE_GAP := 3.0
const WAVE_SECONDS := 2.4
## Depth, direction, size of the shells and number of stars.
const WAVES: Array[Dictionary] = [
	{z = -5200.0, side = -1.0, size = 1.5, stars = 80},
	{z = -2400.0, side = 1.0, size = 1.35, stars = 90},
	{z = -800.0, side = -1.0, size = 1.1, stars = 110},
	{z = 100.0, side = 1.0, size = 0.85, stars = 100},
]
# Parts of the half view. Neighbours are far from each other.
const HEIGHTS: Array[float] = [-0.35, -0.75, -0.1, -0.55, 0.1, -0.65, -0.25]
const KIND := Fireworks.Kind.CHRYSANTHEMUM

var _show: Fireworks
var _barrage: Barrage


## The rockets are the light ones of the barrage.
func _init(show: Fireworks, barrage: Barrage) -> void:
	_show = show
	_barrage = barrage


func launch() -> void:
	for i in WAVES.size():
		var wave := WAVES[i]
		var shift := randi() % HEIGHTS.size()
		for j in HEIGHTS.size():
			var part := float(j) / (HEIGHTS.size() - 1)
			var place: float = wave.side * lerpf(-0.85, 0.85, part)
			var height := HEIGHTS[(j + shift) % HEIGHTS.size()] + randf_range(-0.05, 0.05)
			# It leans the way the wave goes.
			_show._later(WAVE_GAP * i + WAVE_SECONDS * part, _barrage._launch.bind({
					from = place - wave.side * 0.12, to = Vector2(place, height), z = wave.z, color = Barrage.WHITE,
					burst = _burst.bind(wave.size, wave.stars, part)}))


## The colours run around the shell, and from one shell to the next.
func _burst(at: Vector3, size: float, stars: int, turn: float) -> void:
	var half := _show._view / _show._scale * 0.5
	var speed := clampf(minf(half.x, half.y) * 0.7, 240.0, 330.0) * size * Fireworks.DRAG[KIND]
	for i in stars:
		var v := _show._sphere_direction(i, stars) * speed * randf_range(0.93, 1.05)
		var hue := fposmod(Vector2(v.x, v.y).angle() / TAU + turn, 1.0)
		_show._star(KIND, at, Fireworks.keep_behind(KIND, at, v) if at.z < 0.0 else v, 2.4, Color.from_hsv(hue, 0.85, 1.0), 1.3)
	var light := Color.from_hsv(turn, 0.6, 1.0)
	_show._flash(at, light, light, 0.6, 0.6)
	# The farthest ones would not be heard at all.
	_show.shell_burst.emit(0.7, minf(1.0 - at.z / 600.0, 5.0))
