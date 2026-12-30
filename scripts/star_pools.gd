class_name StarPools
extends RefCounted
## Keeps the stars on the graphics card, in groups, so that it does no needless work.
##
## Drawing order does not matter for lights, so the stars can be grouped freely: by the
## length of the tail, because a short one needs only a few corners, and by the side of
## the text, because one that stays behind it need not be looked at in front as well.
## A star has one index over all groups.

enum Tail { SPARK, SHORT, LONG }
enum Place { BEHIND, FRONT, BOTH }

## Tails up to these many seconds are sparks and short ones.
const SPARK_TAIL := 0.12
const SHORT_TAIL := 0.55
## How many parts a tail is bent from.
const SEGMENTS: Array[int] = [1, 4, 10]
## Slots are handed out in blocks, so that only the used start of a group is drawn.
const BLOCK_SIZE := 64
# Numbers of one star: a transform, a colour and the custom data.
const SLOT_FLOATS := 16
## Blocks of the groups, by tail and side. Room for the busiest moments of the turn of
## the year and for a viewer who clicks all the time.
const BLOCKS: Array[int] = [
	112, 32, 8,
	128, 16, 24,
	48, 16, 16,
]

## Number of slots in all groups together.
var size := 0

var _meshes: Array[MultiMesh] = []
# First slot of each group, and the group of each block.
var _first := PackedInt32Array()
var _group_of := PackedByteArray()
var _next := PackedInt32Array()
var _used_blocks := PackedInt32Array()
var _block_end := PackedFloat64Array()


func _init() -> void:
	for group in BLOCKS.size():
		var stars := MultiMesh.new()
		stars.transform_format = MultiMesh.TRANSFORM_2D
		stars.use_colors = true
		stars.use_custom_data = true
		stars.mesh = _build_mesh(SEGMENTS[group / Place.size()])
		stars.custom_aabb = AABB(Vector3(-1e6, -1e6, -1), Vector3(2e6, 2e6, 2))
		stars.instance_count = BLOCKS[group] * BLOCK_SIZE
		_meshes.append(stars)
		_first.append(size)
		size += stars.instance_count
		for i in BLOCKS[group]:
			_group_of.append(group)
	_next.resize(BLOCKS.size())
	_used_blocks.resize(BLOCKS.size())
	_block_end.resize(_group_of.size())
	clear()


## Which side of the text a star stays on, however long it flies.
static func side_of(z: float, velocity: float, drag: float) -> Place:
	var limit := z + velocity / drag
	if maxf(z, limit) < 0.0:
		return Place.BEHIND
	return Place.FRONT if minf(z, limit) > 0.0 else Place.BOTH


static func tail_of(seconds: float) -> Tail:
	if seconds <= SPARK_TAIL:
		return Tail.SPARK
	return Tail.SHORT if seconds <= SHORT_TAIL else Tail.LONG


## A free slot, or that of the star which burns out first. `end` is when the new star is gone.
func take(tail: Tail, side: Place, end: float, now: float) -> int:
	var group := tail * Place.size() + side
	if _next[group] % BLOCK_SIZE == 0:
		_next[group] = _find_block(group, now) * BLOCK_SIZE
	var index := _first[group] + _next[group]
	_next[group] += 1
	var block := index / BLOCK_SIZE
	_block_end[block] = maxf(_block_end[block], end)
	return index


## The first block whose stars have all burned out, or the one closest to it.
func _find_block(group: int, now: float) -> int:
	var first := _first[group] / BLOCK_SIZE
	var best := 0
	for i in BLOCKS[group]:
		if _block_end[first + i] < now:
			best = i
			break
		if _block_end[first + i] < _block_end[first + best]:
			best = i
	_block_end[first + best] = 0.0
	if best >= _used_blocks[group]:
		_show_blocks(group, best + 1)
	return best


## Stops drawing the blocks at the end of the groups once they have burned out.
func trim(now: float) -> void:
	for group in BLOCKS.size():
		var first := _first[group] / BLOCK_SIZE
		var used := _used_blocks[group]
		while used > 0 and _block_end[first + used - 1] < now:
			used -= 1
		if used != _used_blocks[group]:
			_show_blocks(group, used)
			# The next star must not go into the hidden rest of a half-filled block.
			if _next[group] > used * BLOCK_SIZE:
				_next[group] = 0


func _show_blocks(group: int, count: int) -> void:
	_used_blocks[group] = count
	_meshes[group].visible_instance_count = count * BLOCK_SIZE


func clear() -> void:
	_block_end.fill(-1000.0)
	_next.fill(0)
	for group in BLOCKS.size():
		_show_blocks(group, 0)
		# A lifetime of zero marks a slot as empty for the shader.
		var empty := PackedFloat32Array()
		empty.resize(BLOCKS[group] * BLOCK_SIZE * SLOT_FLOATS)
		_meshes[group].buffer = empty


## How many slots are being drawn.
func drawn() -> int:
	var count := 0
	for used in _used_blocks:
		count += used * BLOCK_SIZE
	return count


func set_motion(index: int, motion: Transform2D) -> void:
	var group := _group_of[index / BLOCK_SIZE]
	_meshes[group].set_instance_transform_2d(index - _first[group], motion)


func set_custom(index: int, custom: Color) -> void:
	var group := _group_of[index / BLOCK_SIZE]
	_meshes[group].set_instance_custom_data(index - _first[group], custom)


## The alpha channel holds the size of the star.
func set_color(index: int, color: Color) -> void:
	var group := _group_of[index / BLOCK_SIZE]
	_meshes[group].set_instance_color(index - _first[group], color)


func get_color(index: int) -> Color:
	var group := _group_of[index / BLOCK_SIZE]
	return _meshes[group].get_instance_color(index - _first[group])


## One layer that draws what can be on this side of the text.
func build_layer(side: Place, material: ShaderMaterial) -> Node2D:
	var layer := Node2D.new()
	for group in BLOCKS.size():
		if group % Place.size() != side and group % Place.size() != Place.BOTH:
			continue
		var stars := MultiMeshInstance2D.new()
		stars.multimesh = _meshes[group]
		stars.material = material
		layer.add_child(stars)
		# Instance transforms hold flight data, so automatic culling would be wrong.
		RenderingServer.canvas_item_set_custom_rect(stars.get_canvas_item(), true, Rect2(-1e6, -1e6, 2e6, 2e6))
	return layer


## One instance is a tapered trail strip plus a quad for the glowing ball.
## VERTEX.x tells which part it is; UV carries the shape. See stars.gdshader.
static func _build_mesh(segments: int) -> ArrayMesh:
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in segments + 1:
		var u := float(i) / segments
		for edge: float in [-1.0, 1.0]:
			vertices.append(Vector2.ZERO)
			uvs.append(Vector2(u, edge))
		if i < segments:
			var a := i * 2
			indices.append_array([a, a + 1, a + 2, a + 2, a + 1, a + 3])
	var b := vertices.size()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		vertices.append(Vector2(1.0, 0.0))
		uvs.append(corner)
	indices.append_array([b, b + 1, b + 2, b + 2, b + 1, b + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
