class_name HeartsAndSmiles
extends RefCounted
## Hearts, smiling faces and butterflies of every colour, mixed together. They open many at a time,
## above and below the text, in a few volleys.

const VOLLEYS := 3
const VOLLEY_GAP := 2.4
## From the first launch until the ordinary rockets go on.
const SECONDS := 8.0
const DEPTH := -280.0
# Parts of the half view.
const HEIGHTS: Array[float] = [-0.6, 0.42]
const REACH := 0.76
const NARROW_REACH := 0.5
# Wide enough for four side by side, in world units.
const WIDE := 600.0

var _show: Fireworks
var _barrage: Barrage


## The rockets are the light ones of the barrage, which all rise in the same time.
func _init(show: Fireworks, barrage: Barrage) -> void:
	_show = show
	_barrage = barrage


func launch() -> void:
	for i in VOLLEYS:
		_show._later(VOLLEY_GAP * i, _launch_volley.bind(i))


func _launch_volley(number: int) -> void:
	var half := _show._view.x / _show._scale * 0.5
	var row := 4 if half > WIDE else 2
	var colors := Fireworks.PALETTE.duplicate()
	colors.shuffle()
	var bursts: Array[Callable] = [_show._burst_heart, _show._burst_smile, _show._showpieces._burst_butterfly]
	var reach := REACH if row > 2 else NARROW_REACH
	for line in HEIGHTS.size():
		# The shorter row is in the gaps of the longer one.
		var count := row - 1 if row > 2 and (line + number) % 2 == 1 else row
		var gap := reach * 2.0 / (row - 1)
		for i in count:
			var place := (i - (count - 1) * 0.5) * gap
			var to := Vector2(place + randf_range(-0.03, 0.03), HEIGHTS[line] + randf_range(-0.1, 0.1))
			var color: Color = colors.pop_back()
			# In turns, starting from another one in the next line and volley.
			var burst := bursts[(i + line + number) % bursts.size()]
			# As large as fits beside its neighbours.
			var size := minf(gap * half * 0.44 / 330.0, 0.6) * randf_range(0.85, 1.05)
			_barrage._launch({from = place * 0.8, to = to, z = DEPTH, color = color, burst = burst.bind(color, size, 0.35)})
