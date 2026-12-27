class_name YearRockets
extends RefCounted
## Four rockets that rise one after another. Each one bursts into one figure of the new
## year, whose sparks start to sink at once, like those of any other shell.

# Short, so that the first figure still burns when the last one opens.
const GAP := 0.8
const FLIGHT_SECONDS := 2.0
const BURN_SECONDS := 5.0
# From the first launch until the last spark has gone.
const SECONDS := GAP * 3.0 + FLIGHT_SECONDS + BURN_SECONDS + 1.0

# In front of the text; the sparks do not hit it.
const DEPTH := 50.0
# It opens in about a second and sinks with a short tail, every spark at a speed of its own.
const KIND := Fireworks.Kind.FIGURE
const WHITE := Color(1.0, 0.95, 0.85)
const COLORS: Array[Color] = [
	Color(1.0, 0.25, 0.2), Color(0.3, 0.55, 1.0), Color(0.3, 1.0, 0.42), Color(0.78, 0.38, 1.0),
]

var _show: Fireworks


func _init(show: Fireworks) -> void:
	_show = show


func launch(year: int) -> void:
	var figures := str(year)
	for i in figures.length():
		_show._later(GAP * i, _launch_one.bind(figures[i], i, figures.length()))


static func figure_height(half: Vector2) -> float:
	return minf(half.y * 0.62, half.x * 0.52)


## Where a figure opens. High up, because it sinks a good way while it burns.
static func target(column: int, count: int, half: Vector2) -> Vector2:
	return Vector2((column - (count - 1) * 0.5) * Midnight.ADVANCE * figure_height(half) * 1.08, -half.y * 0.45)


func _half() -> Vector2:
	return _show._view / _show._scale * 0.5 / _show._perspective(DEPTH)


func _launch_one(figure: String, column: int, count: int) -> void:
	var half := _half()
	var to := target(column, count, half)
	var from := Vector3(to.x + randf_range(-60.0, 60.0), half.y + 30.0, DEPTH)
	_show._fly(Fireworks.Kind.ROCKET, from, Vector3(to.x, to.y, DEPTH), FLIGHT_SECONDS, 3.0, Fireworks.Shape.NORMAL,
			_burst.bind(figure, COLORS[column % COLORS.size()]))


func _burst(at: Vector3, figure: String, color: Color) -> void:
	var height := figure_height(_half())
	for point in Midnight.write(figure, height, 9.0):
		# No two sparks fly quite alike, so the figure frays as it falls.
		var v := Vector3(point.x, point.y, 0.0) * Fireworks.DRAG[KIND] * randf_range(0.97, 1.03)
		v += Vector3(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0), 0.0)
		_show._spawn(KIND, at, v, _show.now, Midnight.burn_time(0.45, 1.0) * BURN_SECONDS,
				color.lerp(WHITE, randf() * 0.25), randf_range(3.2, 4.6))
	# Loose sparks of the bursting charge.
	for i in 50:
		var v := _show._random_direction() * randf_range(100.0, 480.0)
		v.z = 0.0
		_show._spawn(Fireworks.Kind.EMBER, at, v, _show.now, randf_range(0.5, 1.3), Fireworks.GOLD, randf_range(1.3, 2.3))
	_show._flash(Vector3(at.x, at.y, -150.0), color, color, 1.4, 0.9, 1.0, 0.8)
	_show.shell_burst.emit(0.85, 0.9)
