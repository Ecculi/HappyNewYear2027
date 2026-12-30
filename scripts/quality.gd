class_name Quality
extends RefCounted
## Watches the frame rate of the show and lightens the picture on slow computers.
##
## Each level draws fewer pixels, and the lowest ones fewer stars too. Where the frame rate
## stays high nothing changes. The picture is sharpened again if the slowness passes, but a
## level that proves too heavy twice is not tried a third time.

## On each level, the part of the pixels in both directions and of the decorative stars.
const PIXELS: Array[float] = [1.0, 0.75, 0.55, 0.4]
const STARS: Array[float] = [1.0, 1.0, 0.7, 0.45]
## Sharpness of the northern lights, which are drawn small to begin with.
const AURORA: Array[float] = [1.0, 0.75, 0.5, 0.33]
## The picture is never coarser than this many pixels per unit of the page.
const MIN_RATIO := 0.4

# Frames longer than these, in seconds, call for one level less, or two.
const SLOW := 1.0 / 40.0
const VERY_SLOW := 1.0 / 20.0
const FAST := 1.0 / 50.0
const WINDOW_SECONDS := 1.5
# Rebuilding the picture causes a few slow frames of its own.
const SETTLE_SECONDS := 0.7
const FAST_SECONDS := 25.0
# Some browsers draw only 30 frames per second to save power, whatever the picture is.
const CAPPED := 1.0 / 27.0

var level := 0

var _frames := PackedFloat64Array()
var _sum := 0.0
var _settle := 0.0
var _fast_for := 0.0
# How many times each level has been too heavy, and the best one still allowed.
var _failures := PackedInt32Array([0, 0, 0, 0])
var _best := 0
# The level and frame time before the latest steps down.
var _tried_from := -1
var _tried_time := 0.0
var _capped := false


## Call when a show starts: the first frames build it.
func pause(seconds := SETTLE_SECONDS) -> void:
	_settle = seconds
	_frames.clear()
	_sum = 0.0


func start_from(first: int) -> void:
	level = first
	_best = first


## `delta` is the real length of a frame. Returns whether the level changed.
func advance(delta: float) -> bool:
	# The page was in the background.
	if delta > 2.0:
		pause()
		return false
	if _settle > 0.0:
		_settle -= delta
		return false
	_frames.append(delta)
	_sum += delta
	if _sum < WINDOW_SECONDS or _frames.size() < 5:
		return false
	# The median does not mind single long frames.
	_frames.sort()
	var typical := _frames[_frames.size() / 2]
	var seconds := _sum
	_frames.clear()
	_sum = 0.0
	return _judge(typical, seconds)


func _judge(typical: float, seconds: float) -> bool:
	_fast_for = _fast_for + seconds if typical < FAST else 0.0
	if typical > (CAPPED if _capped else SLOW):
		if level < PIXELS.size() - 1:
			if _tried_from < 0:
				_tried_from = level
				_tried_time = typical
			_failures[level] += 1
			if _failures[level] >= 2:
				_best = level + 1
			_change(level + (2 if typical > VERY_SLOW else 1))
			return true
		if _tried_from >= 0 and _tried_time < CAPPED and typical > _tried_time * 0.93:
			# Nothing helped, so the pixels were not what limited the frame rate.
			_capped = true
			_best = _tried_from
			_change(_tried_from)
			_tried_from = -1
			return true
	else:
		_tried_from = -1
	if _fast_for >= FAST_SECONDS and level > _best:
		_change(level - 1)
		return true
	return false


func _change(to: int) -> void:
	level = mini(to, PIXELS.size() - 1)
	_fast_for = 0.0
	pause()


func stars() -> float:
	return STARS[level]


func aurora() -> float:
	return AURORA[level]


## Pixels per unit of the page on a screen that has `full` of them.
func pixel_ratio(full: float) -> float:
	return maxf(full * PIXELS[level], minf(full, MIN_RATIO))


## Whether the browser draws without a graphics card.
static func is_software(renderer: String) -> bool:
	var name := renderer.to_lower()
	for software: String in ["swiftshader", "llvmpipe", "softpipe", "software", "basic render"]:
		if software in name:
			return true
	return false
