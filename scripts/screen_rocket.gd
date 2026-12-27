class_name ScreenRocket
extends Node2D
## A rocket that flies at the viewer, knocks against the glass of the screen, tumbles
## back into the sky and bursts there. The other rockets are only sparks, but this one
## comes so close that it needs a body: a small solid figure, drawn with the same
## perspective as the stars.

const APPROACH_SECONDS := 2.4
# For a blink of an eye it stays pressed against the glass.
const STICK_SECONDS := 0.05
const BOUNCE_SECONDS := 1.6
const START_Z := -3000.0
# The glass is as close as the stars can be drawn; see perspective() in stars.gdshader.
const GLASS_Z := 1200.0
# Much closer than any other shell, so its balls of fire look large.
const BURST_Z := 640.0
const BURST_RADIUS := 640.0
const BALL_SIZE := 4.2

# The body in world units, measured from its middle along the axis.
const RADIUS := 19.0
const HALF_LENGTH := 60.0
const NOSE := 38.0
const STICK_FROM := 10.0
const STICK_TO := -240.0
const STICK_WIDTH := 5.0
const SIDES := 32
# How the rocket slows down and falls after the bounce.
const DRAG := 1.5
const GRAVITY := 420.0
const TUMBLE := 14.0

const MARK_SECONDS := 3.5
const SHAKE := 13.0
const LIGHT := Vector3(-0.35, -0.6, 0.72)
const PAPER := Color(0.95, 0.92, 0.85)
const COLORS: Array[Color] = [
	Color(0.9, 0.12, 0.1), Color(0.12, 0.3, 0.9), Color(0.1, 0.6, 0.25), Color(0.55, 0.15, 0.75),
]

## Draws the rocket while it is still behind the text.
var back := Node2D.new()
## Draws the mark that the knock leaves on the glass.
var glass := Node2D.new()

var _show: Fireworks
var _flying := false
var _bounced := false
var _launched := 0.0
var _struck := -INF
var _from := Vector3.ZERO
var _bend := Vector3.ZERO
var _hit := Vector3.ZERO
var _rebound := Vector3.ZERO
var _at := Vector3.ZERO
# Where the nose points, and the side that the stick is tied to.
var _axis := Vector3.UP
var _side := Vector3.RIGHT
var _hit_axis := Vector3.UP
var _hit_side := Vector3.RIGHT
var _tumble_axis := Vector3.RIGHT
var _color := Color.RED
var _sparks := 0.0
var _glows := 0.0
var _shaking := false
# Around the point of impact, in world units on the screen.
var _mark_at := Vector2.ZERO
var _cracks: Array[PackedVector2Array] = []


func _init(show: Fireworks) -> void:
	_show = show
	back.draw.connect(_paint.bind(back, true))
	draw.connect(_paint.bind(self, false))
	glass.draw.connect(_paint_mark)


func clear() -> void:
	_flying = false
	_struck = -INF
	_cracks.clear()
	_stop_shaking()
	_redraw()


func launch() -> void:
	if _flying:
		return
	_flying = true
	_bounced = false
	_launched = _show.now
	_color = COLORS.pick_random()
	_pick_path()
	_place(0.0)
	_show.rocket_launched.emit(Fireworks.Flight.RISE, APPROACH_SECONDS, 1.5)


## Rises far away and turns towards the viewer. It should pass the text beside the
## letters, because it does not break on them.
func _pick_path() -> void:
	var half := _show._view / _show._scale * 0.5
	for attempt in 24:
		var start := randf_range(-0.6, 0.6) * half.x
		_from = Vector3(start, half.y, 0.0) / _show._perspective(START_Z)
		_from.z = START_Z
		_bend = Vector3(start * randf_range(0.5, 1.8), randf_range(-1300.0, -300.0), -1800.0)
		_hit = Vector3(randf_range(-0.45, 0.45) * half.x, randf_range(-0.35, 0.2) * half.y, 0.0)
		_hit.z = GLASS_Z - HALF_LENGTH - NOSE
		_hit /= Vector3(_show._perspective(_hit.z), _show._perspective(_hit.z), 1.0)
		if not _passes_letter():
			return


func _passes_letter() -> bool:
	var crossing := path(_from, _bend, _hit, crossing_part())
	for offset: Vector2 in [Vector2.ZERO, Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		if _show._is_letter(Vector2(crossing.x, crossing.y) + offset * RADIUS * 1.5):
			return true
	return false


## The part of the approach (0 to 1) after which the rocket is in the plane of the text.
func crossing_part() -> float:
	var low := 0.0
	var high := 1.0
	for i in 20:
		var middle := (low + high) * 0.5
		if path(_from, _bend, _hit, middle).z < 0.0:
			low = middle
		else:
			high = middle
	return high


static func path(from: Vector3, bend: Vector3, to: Vector3, part: float) -> Vector3:
	return from.lerp(bend, part).lerp(bend.lerp(to, part), part)


func advance(delta: float) -> void:
	_update_shake()
	if not _flying:
		if not _cracks.is_empty():
			_fade_mark()
		return
	var age := _show.now - _launched
	if not _bounced and age >= APPROACH_SECONDS:
		_place(1.0)
		_strike()
	if _bounced:
		var t := maxf(_show.now - _struck - STICK_SECONDS, 0.0)
		if t >= BOUNCE_SECONDS:
			_flying = false
			_burst(Ballistics.position(_hit, _rebound, DRAG, GRAVITY, BOUNCE_SECONDS))
			_redraw()
			return
		_at = Ballistics.position(_hit, _rebound, DRAG, GRAVITY, t)
		var angle := TUMBLE * (1.0 - exp(-1.1 * t))
		_axis = _hit_axis.rotated(_tumble_axis, angle)
		_side = _hit_side.rotated(_tumble_axis, angle)
		# The knock almost puts out the motor.
		_burn(delta, 0.45 * exp(-t * 1.2))
		_fade_mark()
	else:
		_place(age / APPROACH_SECONDS)
		_burn(delta, 1.0)
	_redraw()


func _redraw() -> void:
	back.queue_redraw()
	queue_redraw()
	glass.queue_redraw()


## Puts the rocket on its way to the glass.
func _place(part: float) -> void:
	_at = path(_from, _bend, _hit, part)
	_axis = (_from.lerp(_bend, part).direction_to(_bend.lerp(_hit, part)))
	var across := _axis.cross(Vector3.RIGHT if absf(_axis.x) < 0.8 else Vector3.UP).normalized()
	_side = across.rotated(_axis, part * 9.0)


## Sparks and a glow behind the rocket.
func _burn(delta: float, strength: float) -> void:
	var tail := _at - _axis * (HALF_LENGTH + 6.0)
	_sparks += delta * 110.0 * strength
	while _sparks >= 1.0:
		_sparks -= 1.0
		var v := -_axis * randf_range(120.0, 420.0) + _show._random_direction() * randf_range(20.0, 110.0)
		_show._spawn(Fireworks.Kind.EMBER, tail, v, _show.now, randf_range(0.25, 0.8),
				Fireworks.GOLD * randf_range(0.7, 1.2), randf_range(1.4, 2.6))
	_glows += delta * 40.0
	while _glows >= 1.0:
		_glows -= 1.0
		_show._spawn(Fireworks.Kind.FLASH, tail, Vector3.ZERO, _show.now, 0.16,
				Fireworks.GOLD * 0.5 * strength, 15.0)


# --- The knock -------------------------------------------------------------------

func _strike() -> void:
	_bounced = true
	_struck = _show.now
	_hit_axis = _axis
	_hit_side = _side
	var half := _show._view / _show._scale * 0.5
	var target := Vector3(randf_range(-0.55, 0.55) * half.x, randf_range(-0.5, -0.1) * half.y, 0.0) / _show._perspective(BURST_Z)
	target.z = BURST_Z
	_rebound = Ballistics.velocity_to_reach(_hit, target, DRAG, GRAVITY, BOUNCE_SECONDS)
	var push := Vector3.UP.rotated(Vector3.BACK, randf() * TAU)
	_tumble_axis = _axis.cross(push).normalized()

	var tip := _at + _axis * (HALF_LENGTH + NOSE)
	# The sparks spread along the glass and fall away from it.
	for i in 70:
		var angle := randf() * TAU
		var v := Vector3(cos(angle), sin(angle), 0.0) * randf_range(40.0, 330.0)
		v.z = -randf_range(20.0, 700.0)
		_show._spawn(Fireworks.Kind.FRAGMENT, tip, v, _show.now, randf_range(0.4, 1.1),
				Fireworks.GOLD.lerp(Color.WHITE, randf() * 0.7), randf_range(0.7, 1.4))
	_show._spawn(Fireworks.Kind.FLASH, tip, Vector3.ZERO, _show.now, 0.25, Fireworks.GOLD * 0.8, 9.0)
	_show._add_light({time = _show.now, position = Vector3(tip.x, tip.y, 0.0), color = Fireworks.GOLD,
			power = 0.4, decay = 0.5, reach = 1.2})

	_mark_at = Vector2(tip.x, tip.y) * _show._perspective(tip.z)
	_cracks.clear()
	var count := randi_range(7, 9)
	for i in count:
		_cracks.append(_crack(TAU * (i + randf_range(-0.3, 0.3)) / count, randf_range(45.0, 150.0)))
	_show.screen_struck.emit()


## A jagged line outwards from the point of impact.
static func _crack(angle: float, length: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 6:
		points.append(Vector2.from_angle(angle + randf_range(-0.1, 0.1)) * length * (0.08 + 0.92 * i / 5.0))
		angle += randf_range(-0.09, 0.09)
	return points


func _fade_mark() -> void:
	if _show.now - _struck > MARK_SECONDS:
		_cracks.clear()
	glass.queue_redraw()


## The knock is felt in the whole picture, but not in the buttons. It is enlarged a
## little at the same time, so that its edges stay out of sight.
func _update_shake() -> void:
	var t := _show.now - _struck
	if t > 0.7:
		_stop_shaking()
		return
	_shaking = true
	var strength := SHAKE * _show._scale * exp(-t * 7.0)
	var offset := Vector2(sin(t * 71.0), cos(t * 58.0)) * strength * 0.7
	var zoom := 1.0 + 2.0 * strength / minf(_show._view.x, _show._view.y)
	var middle := _show._view * 0.5
	get_viewport().canvas_transform = Transform2D(0.0, Vector2.ONE * zoom, 0.0, middle * (1.0 - zoom) + offset)


func _stop_shaking() -> void:
	if _shaking:
		_shaking = false
		get_viewport().canvas_transform = Transform2D.IDENTITY


func _paint_mark() -> void:
	if _cracks.is_empty():
		return
	var age := _show.now - _struck
	var fade := 1.0 - smoothstep(MARK_SECONDS * 0.4, MARK_SECONDS, age)
	var at := _show._view * 0.5 + _mark_at * _show._scale
	# A smudge of soot, densest in the middle.
	var points := PackedVector2Array([at])
	var colors := PackedColorArray([Color(0.02, 0.015, 0.01, 0.75 * fade)])
	var indices := PackedInt32Array()
	for i in 24:
		var angle := TAU * i / 24.0
		var reach := 62.0 + 9.0 * sin(angle * 3.0 + _struck) + 6.0 * sin(angle * 7.0)
		points.append(at + Vector2.from_angle(angle) * reach * _show._scale)
		colors.append(Color(0.02, 0.015, 0.01, 0.0))
		indices.append_array([0, i + 1, (i + 1) % 24 + 1])
	RenderingServer.canvas_item_add_triangle_array(glass.get_canvas_item(), indices, points, colors)
	for crack in _cracks:
		var line := PackedVector2Array()
		var shades := PackedColorArray()
		for i in crack.size():
			line.append(at + crack[i] * _show._scale)
			shades.append(Color(0.8, 0.88, 1.0, 0.6 * fade * (1.0 - float(i) / crack.size())))
		glass.draw_polyline_colors(line, shades, maxf(1.8 * _show._scale, 1.0), true)


## A shell that opens right in front of the viewer: large balls of fire, some of which
## fly past the screen.
func _burst(at: Vector3) -> void:
	var color: Color = Fireworks.PALETTE.pick_random()
	for i in 130:
		var inner := i % 3 == 0
		var kind := Fireworks.Kind.PEONY if inner else Fireworks.Kind.CHRYSANTHEMUM
		var speed := BURST_RADIUS * Fireworks.DRAG[kind] * randf_range(0.92, 1.06) * (0.55 if inner else 1.0)
		_show._star(kind, at, _show._sphere_direction(i, 130) * speed, 2.6,
				Fireworks.GOLD if inner else color, BALL_SIZE * randf_range(0.8, 1.25))
	_show._flash(at, color, color, 2.4, 2.4, 1.9, 3.2)
	_show.shell_burst.emit(1.7, 0.2)


# --- The body --------------------------------------------------------------------

func _paint(canvas: Node2D, behind: bool) -> void:
	if not _flying or (_at.z < 0.0) != behind:
		return
	# Dark in the distance; close to the glass the light of the screen falls on it.
	var light := lerpf(0.3, 1.0, smoothstep(-800.0, 900.0, _at.z))
	var eye := Vector3(0.0, 0.0, Fireworks.CAMERA_DISTANCE)
	# The stick is outside the body, on one side of it. It is in front exactly when the
	# viewer is on that side too.
	var stick_in_front := _side.dot(eye - _at - _side * RADIUS) > 0.0
	if not stick_in_front:
		_paint_stick(canvas, light)
	_paint_body(canvas, light, eye)
	if stick_in_front:
		_paint_stick(canvas, light)


func _paint_body(canvas: Node2D, light: float, eye: Vector3) -> void:
	var other := _axis.cross(_side)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var outline := PackedVector2Array()
	# Rings from the tail to the tip: {place on the axis, radius}, and the paper between them.
	var rings: Array[Vector2] = [
		Vector2(-HALF_LENGTH, RADIUS), Vector2(-HALF_LENGTH * 0.55, RADIUS), Vector2(-HALF_LENGTH * 0.25, RADIUS),
		Vector2(HALF_LENGTH * 0.3, RADIUS), Vector2(HALF_LENGTH * 0.6, RADIUS), Vector2(HALF_LENGTH, RADIUS),
		Vector2(HALF_LENGTH + NOSE * 0.5, RADIUS * 0.55), Vector2(HALF_LENGTH + NOSE, 0.0),
	]
	var papers: Array[Color] = [_color, PAPER, _color, PAPER, _color, PAPER, _color]
	var directions := PackedVector3Array()
	for i in SIDES:
		var angle := TAU * i / SIDES
		directions.append(_side * cos(angle) + other * sin(angle))
	for ring: Vector2 in [rings[0], rings[5], rings[7]]:
		for direction in directions:
			outline.append(_project(_at + _axis * ring.x + direction * ring.y))
	# A solid without hollows: what faces away is hidden, the rest never overlaps.
	for band in papers.size():
		var low := rings[band]
		var high := rings[band + 1]
		var slope := (low.y - high.y) / (high.x - low.x)
		for i in SIDES:
			var a := directions[i]
			var b := directions[(i + 1) % SIDES]
			var corner := _at + _axis * low.x + a * low.y
			if ((a + b) * 0.5 + _axis * slope).dot(eye - corner) <= 0.0:
				continue
			var shade_a := _shade(papers[band], a + _axis * slope, light)
			var shade_b := _shade(papers[band], b + _axis * slope, light)
			_add_quad(points, colors, indices,
					[corner, _at + _axis * low.x + b * low.y, _at + _axis * high.x + b * high.y, _at + _axis * high.x + a * high.y],
					[shade_a, shade_b, shade_b, shade_a])
	# The bottom with the glowing nozzle.
	var bottom := _at - _axis * HALF_LENGTH
	if (-_axis).dot(eye - bottom) > 0.0:
		var clay := _shade(Color(0.3, 0.24, 0.2), -_axis, light)
		for part: Array in [[1.0, clay, clay], [0.5, Color(1.0, 0.35, 0.05), Color(1.0, 0.85, 0.5)]]:
			for i in SIDES:
				_add_quad(points, colors, indices,
						[bottom, bottom, bottom + directions[i] * RADIUS * part[0], bottom + directions[(i + 1) % SIDES] * RADIUS * part[0]],
						[part[2], part[2], part[1], part[1]])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, points, colors)
	# A smooth dark line hides the jagged edge.
	var hull := Geometry2D.convex_hull(outline)
	if hull.size() > 2:
		canvas.draw_polyline(hull, _color.darkened(0.8), maxf(1.5 * _show._scale, 1.0), true)


func _paint_stick(canvas: Node2D, light: float) -> void:
	var line := _side * (RADIUS + STICK_WIDTH * 0.5)
	var from := _at + line + _axis * STICK_FROM
	var to := _at + line + _axis * STICK_TO
	var start := _project(from)
	var end := _project(to)
	if start.distance_to(end) < 0.5:
		return
	var across := (end - start).orthogonal().normalized() * STICK_WIDTH * 0.5 * _show._scale
	var a := across * _show._perspective(minf(from.z, GLASS_Z))
	var b := across * _show._perspective(minf(to.z, GLASS_Z))
	var wood := Color(0.72, 0.52, 0.32) * light
	wood.a = 1.0
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), [0, 1, 2, 0, 2, 3],
			[start - a, start + a, end + b, end - b], [wood.darkened(0.35), wood, wood, wood.darkened(0.35)])


func _add_quad(points: PackedVector2Array, colors: PackedColorArray, indices: PackedInt32Array,
		corners: Array[Vector3], shades: Array[Color]) -> void:
	var first := points.size()
	for i in 4:
		points.append(_project(corners[i]))
		colors.append(shades[i])
	indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


func _shade(paper: Color, normal: Vector3, light: float) -> Color:
	var level := light * (0.22 + 0.78 * maxf(normal.normalized().dot(LIGHT), 0.0))
	return Color(paper.r * level, paper.g * level, paper.b * level)


func _project(at: Vector3) -> Vector2:
	return _show._to_screen(Vector3(at.x, at.y, minf(at.z, GLASS_Z)))
