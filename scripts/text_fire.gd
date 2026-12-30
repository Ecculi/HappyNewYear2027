class_name TextFire
extends MeshInstance2D
## The message catches fire: sparks run around every letter like along a fuse, and the
## outlines burn golden for a while before they go out. The fuse is slow: in a long text
## the first letters have gone out before it reaches the end of the last ones.
##
## The outlines are traced from the collision mask once per text, a few letters per
## frame. The mesh built from them knows when the fire reaches each of its points, so
## while it burns only the time changes.

## How long the fire takes at most to spread to the farthest letter, and around the longest
## and the shortest outline.
const SPREAD_SECONDS := 10.0
const FUSE_SECONDS := 4.0
const SHORT_FUSE_SECONDS := 1.0
## In a short text the fire spreads over the width of a font size in this time.
const LETTER_SECONDS := 2.0
## How long a point burns, and how long it glows after that.
const BURN_SECONDS := 6.5
const GLOW_SECONDS := 2.5
## At the turn of the year the fire is faster, so that the first letters have gone out at
## midnight, and dim during the countdown, so that its figures can be read.
const COUNTDOWN_RATE := 1.3
const COUNTDOWN_STRENGTH := 0.4

# Outlines are traced from a mask of at most about this many pixels a side.
const MAX_MASK := 1400
# Pixels of the mask between two points of an outline.
const STEP := 2.0
# Outlines are looked for in every third column; anything narrower is only a speck.
const COLUMN_STEP := 3
# Time spent on tracing in one frame.
const BUDGET_USEC := 2000
const HEAD_SPARKS := 70.0
const MAX_SPARKS := 320.0
const LOOSE_SPARKS := 45.0

## Outlines in world units: {points, box, delay, half, speed}. The fire enters each of them at
## its first point and runs both ways to the opposite side.
var _outlines: Array[Dictionary] = []
var _show: Fireworks
var _material := ShaderMaterial.new()
var _request := 0
var _ready_to_burn := false
var _started := INF
var _spread := 0.0
var _rate := 1.0
var _strength := 1.0
# A speck with the same shader, drawn once; see warm_up().
var _warmer: MeshInstance2D
var _warm := 0


func _init(show: Fireworks) -> void:
	_show = show
	_material.shader = preload("res://shaders/text_fire.gdshader")
	_material.set_shader_parameter("burn", BURN_SECONDS)
	_material.set_shader_parameter("glow", GLOW_SECONDS)
	material = _material
	visible = false


## Draws a dark speck once, which compiles the shader ahead of time.
func warm_up() -> void:
	if _warmer == null:
		_warmer = MeshInstance2D.new()
		_warmer.material = _material
		_warmer.mesh = _build_speck()
		# Not a child, because this layer itself is hidden while nothing burns.
		add_sibling(_warmer)
	_warmer.visible = true
	_warm = 2


static func _build_speck() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(1, 1), Vector2(3, 1), Vector2(1, 3)])
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray([Color.BLACK, Color.BLACK, Color.BLACK])
	# The fire never reaches it.
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1e6), Vector2(0, 1e6), Vector2(0, 1e6)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var speck := ArrayMesh.new()
	speck.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return speck


func clear() -> void:
	_started = INF
	visible = false


func ignite(now: float, rate := 1.0) -> void:
	_started = now
	_rate = rate


func is_burning() -> bool:
	return _started != INF and _ready_to_burn


## Seconds until the outlines inside this part of the screen have gone out. What has no
## outline of its own waits for the last ones.
func seconds_until_out(rect: Rect2, now: float) -> float:
	var arrival := -1.0
	for outline in _outlines:
		var box := Rect2(outline.box.position * _show._scale + _show._view * 0.5, outline.box.size * _show._scale)
		# Letters that touch each other share an outline.
		var middle := rect.get_center()
		var shared := box.intersects(rect) and box.position.x < middle.x and box.end.x > middle.x
		if shared or rect.has_point(box.get_center()):
			arrival = maxf(arrival, outline.delay + outline.half / outline.speed)
	if arrival < 0.0:
		arrival = _spread
	return (arrival + BURN_SECONDS + GLOW_SECONDS * 0.8) / _rate - (now - _started)


## `origin` is where the fire will start, `pixel` the size of a mask pixel on the screen
## and `letter` the font size there.
func set_mask(mask: PackedByteArray, mask_size: Vector2i, pixel: float, origin: Vector2, letter: float) -> void:
	_request += 1
	var request := _request
	_ready_to_burn = false
	visible = false
	mesh = null
	_outlines.clear()
	var size := mask_size
	if maxi(size.x, size.y) > MAX_MASK:
		var image := Image.create_from_data(size.x, size.y, false, Image.FORMAT_L8, mask)
		image.resize(size.x >> 1, size.y >> 1, Image.INTERPOLATE_BILINEAR)
		pixel *= float(size.x) / image.get_width()
		size = image.get_size()
		mask = image.get_data()

	var loops: Array[PackedVector2Array] = []
	var visited := PackedByteArray()
	visited.resize(size.x * size.y)
	var frame_start := Time.get_ticks_usec()
	for x in range(1, size.x - 1, COLUMN_STEP):
		if Time.get_ticks_usec() - frame_start > BUDGET_USEC:
			await get_tree().process_frame
			if request != _request:
				return
			frame_start = Time.get_ticks_usec()
		var above := false
		for y in range(1, size.y - 1):
			var inside := mask[y * size.x + x] > 127
			if inside and not above and y > 1 and visited[(y - 1) * size.x + x] == 0:
				var loop := resample(trace(mask, size, Vector2i(x, y - 1), visited), STEP)
				if loop.size() >= 6:
					loops.append(loop)
			above = inside
	if loops.is_empty():
		return
	await get_tree().process_frame
	if request != _request:
		return
	_build(loops, size, pixel, origin, letter)


## Follows the edge between empty and solid pixels once around, starting between the
## empty pixel `start` and the solid one below it. The grey of the edge pixels places the
## line between them. Marks where it has been in `visited`.
static func trace(mask: PackedByteArray, size: Vector2i, start: Vector2i, visited: PackedByteArray) -> PackedVector2Array:
	const CORNERS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]
	const NEXT_CELL: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	var line := PackedVector2Array()
	# A cell has a pixel in each corner; side i lies between corners i and i + 1. The
	# line enters where the first of them is solid and leaves where the second one is.
	var cell := start
	var side := 3
	while true:
		if side == 3:
			var mark := cell.y * size.x + cell.x
			if visited[mark]:
				break
			visited[mark] = 1
		var solid := cell + CORNERS[side]
		var empty := cell + CORNERS[(side + 1) & 3]
		var a := float(mask[solid.y * size.x + solid.x])
		var b := float(mask[empty.y * size.x + empty.x])
		line.append(Vector2(solid).lerp(Vector2(empty), (a - 127.5) / (a - b)) + Vector2(0.5, 0.5))
		for turn in 3:
			side = (side + 1) & 3
			var corner := cell + CORNERS[(side + 1) & 3]
			if mask[corner.y * size.x + corner.x] > 127:
				break
		cell += NEXT_CELL[side]
		side = (side + 2) & 3
		if cell.x < 0 or cell.y < 0 or cell.x > size.x - 2 or cell.y > size.y - 2:
			# The text runs out of the screen.
			break
	return line


## Points at even distances along a closed line.
static func resample(line: PackedVector2Array, step: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	var left := 0.0
	for i in line.size():
		var from := line[i]
		var to := line[(i + 1) % line.size()]
		var length := from.distance_to(to)
		while left < length:
			result.append(from.lerp(to, left / length))
			left += step
		left -= length
	return result


func _build(loops: Array[PackedVector2Array], size: Vector2i, pixel: float, origin: Vector2, letter: float) -> void:
	var unit := pixel / _show._scale
	var longest := 0.0
	var closest := INF
	var farthest := 0.0
	for loop in loops:
		var nearest := 0
		for i in loop.size():
			loop[i] = (loop[i] - Vector2(size) * 0.5) * unit
			if loop[i].distance_squared_to(origin) < loop[nearest].distance_squared_to(origin):
				nearest = i
		var turned := loop.slice(nearest)
		turned.append_array(loop.slice(0, nearest))
		var distance := turned[0].distance_to(origin)
		var box := Rect2(turned[0], Vector2.ZERO)
		for point in turned:
			box = box.expand(point)
		_outlines.append({points = turned, box = box, delay = distance, half = turned.size() * 0.5, speed = 0.0})
		longest = maxf(longest, turned.size() * 0.5)
		closest = minf(closest, distance)
		farthest = maxf(farthest, distance)
	# Points per second. Short outlines close sooner, but not in a blink.
	_spread = 0.0
	var reach := maxf(farthest - closest, 0.001)
	var spread_seconds := minf(SPREAD_SECONDS, reach * _show._scale / letter * LETTER_SECONDS)
	for outline in _outlines:
		outline.delay = (outline.delay - closest) / reach * spread_seconds
		outline.speed = outline.half / lerpf(SHORT_FUSE_SECONDS, FUSE_SECONDS, outline.half / longest)
		_spread = maxf(_spread, outline.delay + outline.half / outline.speed)

	var scale_px := _show._scale
	var width := clampf(letter * 0.075, 3.5, maxf(15.0 * scale_px, 3.5))
	var height := clampf(letter * 0.2, 5.0, maxf(52.0 * scale_px, 5.0))
	var center := _show._view * 0.5
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for outline in _outlines:
		var points: PackedVector2Array = outline.points
		var count := points.size()
		var first := vertices.size()
		# The first point once more closes the ring.
		for i in count + 1:
			var at := points[i % count] * scale_px + center
			var along := points[(i + 1) % count] - points[(i - 1 + count) % count]
			var out := along.orthogonal().normalized() * width
			var arrival: float = outline.delay + minf(i, count - i) / outline.speed
			var uv := Vector2(i * STEP * pixel, arrival)
			# The burning line, then the flames that rise from it.
			vertices.append(at - out)
			colors.append(Color(0.0, 0.0, 0.0))
			vertices.append(at + out)
			colors.append(Color(1.0, 0.0, 0.0))
			vertices.append(at)
			colors.append(Color(0.0, 1.0, 0.0))
			vertices.append(at - Vector2(0.0, height))
			colors.append(Color(1.0, 1.0, 0.0))
			for j in 4:
				uvs.append(uv)
			if i < count:
				var v := first + i * 4
				indices.append_array([v, v + 1, v + 4, v + 1, v + 5, v + 4,
						v + 2, v + 3, v + 6, v + 3, v + 7, v + 6])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var built := ArrayMesh.new()
	built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = built
	_material.set_shader_parameter("width", width)
	_material.set_shader_parameter("height", height)
	_ready_to_burn = true


func advance(delta: float, now: float) -> void:
	if _warm > 0:
		_warm -= 1
		_warmer.visible = _warm > 0
	if _started == INF or not _ready_to_burn:
		return
	var elapsed := (now - _started) * _rate
	if elapsed > _spread + BURN_SECONDS + GLOW_SECONDS:
		clear()
		return
	visible = true
	_material.set_shader_parameter("elapsed", elapsed)
	var counting := _show._midnight.is_counting(_show.clock.call())
	_strength = move_toward(_strength, COUNTDOWN_STRENGTH if counting else 1.0, delta * 1.5)
	_material.set_shader_parameter("strength", _strength)
	_throw_sparks(delta, elapsed)


func _throw_sparks(delta: float, elapsed: float) -> void:
	var heads := PackedVector2Array()
	for outline in _outlines:
		var run: float = (elapsed - outline.delay) * outline.speed
		if run < 0.0 or run > outline.half:
			continue
		var points: PackedVector2Array = outline.points
		heads.append(points[int(run) % points.size()])
		heads.append(points[-1 - int(run) % points.size()])
	var chance := minf(HEAD_SPARKS, MAX_SPARKS / maxi(heads.size(), 1)) * delta
	for head in heads:
		# More than one spark per frame when the frames are long.
		for i in int(chance + randf()):
			var angle := randf() * TAU
			var v := Vector2(cos(angle), sin(angle)) * randf_range(40.0, 210.0) + Vector2(0.0, -40.0)
			if randf() < 0.06:
				# Some of them stay lying on the letters.
				_show._embers.add(head, v, Fireworks.GOLD, randf_range(1.2, 1.9), _show.now)
			else:
				_spark(head, v, randf_range(0.25, 0.6))
	# Loose sparks rise from what is already burning.
	if elapsed < _spread + BURN_SECONDS - 1.5:
		for i in int(LOOSE_SPARKS * delta + randf()):
			var outline: Dictionary = _outlines.pick_random()
			var points: PackedVector2Array = outline.points
			var index := randi() % points.size()
			var age: float = elapsed - outline.delay - minf(index, points.size() - index) / outline.speed
			if age > 0.0 and age < BURN_SECONDS - 1.5:
				_spark(points[index], Vector2(randf_range(-35.0, 35.0), randf_range(-190.0, -70.0)), randf_range(0.5, 1.1))


func _spark(at: Vector2, v: Vector2, life: float) -> void:
	_show._spawn(Fireworks.Kind.EMBER, Vector3(at.x, at.y, 3.0), Vector3(v.x, v.y, 0.0), _show.now, life,
			Fireworks.GOLD.lerp(Color.WHITE, randf() * 0.5), randf_range(1.0, 2.0))
