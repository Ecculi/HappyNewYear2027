class_name SnowCover
extends ColorRect
## Snow that gathers on top of the letters and in their holes while it snows, and
## melts away afterwards.
##
## A map drawn once per text tells in which order the points are covered; after that
## only one number changes. The map exists only while there is snow on the letters.

## Seconds of full snowfall for the deepest snow, and for it to melt.
const GATHER_SECONDS := 65.0
const MELT_SECONDS := 80.0
## Deepest snow in world units.
const DEPTH := 25.0

## 0 = bare letters, 1 = the deepest snow.
var cover := 0.0

var _material := ShaderMaterial.new()
var _map := SubViewport.new()
var _map_canvas := ColorRect.new()
var _map_material := ShaderMaterial.new()
var _mask := PackedByteArray()
var _mask_size := Vector2i.ZERO
var _depth := 1.0
var _map_ready := false
# Draws one frame although there is no snow; see warm_up().
var _warm := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_material.shader = preload("res://shaders/snow_cover.gdshader")
	material = _material
	_map_material.shader = preload("res://shaders/snow_map.gdshader")
	_map_canvas.material = _map_material
	_map.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_map.add_child(_map_canvas)
	add_child(_map)


func _ready() -> void:
	_free_map()
	_material.set_shader_parameter("map", _map.get_texture())


func clear() -> void:
	cover = 0.0
	visible = false
	_free_map()


func layout(view: Vector2) -> void:
	size = view
	_material.set_shader_parameter("view", view)


## `unit` is the number of mask pixels in a world unit.
func set_mask(mask: PackedByteArray, mask_size: Vector2i, unit: float) -> void:
	_mask = mask
	_mask_size = mask_size
	_depth = DEPTH * unit
	_map_ready = false


## A letter is gone from the mask, and so is the snow on it.
func remove_letter(mask: PackedByteArray) -> void:
	_mask = mask
	_map_ready = false


func set_lights(positions: PackedVector4Array, colors: PackedVector4Array, count: int) -> void:
	if not visible:
		return
	_material.set_shader_parameter("light_pos", positions)
	_material.set_shader_parameter("light_color", colors)
	_material.set_shader_parameter("light_count", count)


## Draws the cover once with no snow and the map once at its smallest, which compiles
## both shaders ahead of time.
func warm_up() -> void:
	_warm = 1
	visible = true
	_map_canvas.size = Vector2(_map.size)
	_map.render_target_update_mode = SubViewport.UPDATE_ONCE


## `snowfall` is the strength of the snowfall right now, 0 to 1.
func advance(delta: float, snowfall: float) -> void:
	if _warm > 0:
		_warm -= 1
		_material.set_shader_parameter("cover", cover)
		return
	if cover <= 0.0:
		visible = false
	if snowfall > 0.0:
		cover = minf(cover + delta * snowfall / GATHER_SECONDS, 1.0)
	elif cover > 0.0:
		cover = maxf(cover - delta / MELT_SECONDS, 0.0)
		if cover == 0.0:
			clear()
	if cover <= 0.0 or _mask.is_empty():
		return
	if not _map_ready:
		_draw_map()
	visible = true
	_material.set_shader_parameter("cover", cover)


func _draw_map() -> void:
	_map_ready = true
	_map.size = _mask_size
	_map_canvas.size = _mask_size
	var letters := Image.create_from_data(_mask_size.x, _mask_size.y, false, Image.FORMAT_L8, _mask)
	_map_material.set_shader_parameter("letters", ImageTexture.create_from_image(letters))
	_map_material.set_shader_parameter("size", Vector2(_mask_size))
	_map_material.set_shader_parameter("depth", _depth)
	_map.render_target_update_mode = SubViewport.UPDATE_ONCE


func _free_map() -> void:
	_map_ready = false
	_map.size = Vector2i(2, 2)
	_map_material.set_shader_parameter("letters", null)
