class_name Sounds
extends Node
## Plays the firework sounds, delayed a little like real distant ones.

const LAUNCH := preload("res://audio/launch.wav")
## Ways an ordinary rocket can rise: the stream, the volume and how likely it is.
const RISES: Array[Dictionary] = [
	{stream = preload("res://audio/launch.wav"), volume = -25.0, weight = 3.0},
	{stream = preload("res://audio/launch2.wav"), volume = -26.0, weight = 2.0},
	{stream = preload("res://audio/sputter.wav"), volume = -26.0, weight = 2.0},
	{stream = preload("res://audio/whistle1.wav"), volume = -33.0, weight = 1.2},
	{stream = preload("res://audio/whistle2.wav"), volume = -33.0, weight = 1.0},
]
const STREAK := preload("res://audio/streak.wav")
const SPIRAL := preload("res://audio/spiral.wav")
const BOOMS: Array[AudioStream] = [preload("res://audio/boom1.wav"), preload("res://audio/boom2.wav")]
const CRACKLE := preload("res://audio/crackle.wav")
const HIT := preload("res://audio/hit.wav")
const WATERFALL := preload("res://audio/waterfall.wav")
const WHEEL := preload("res://audio/wheel.wav")
const FIRE := preload("res://audio/fire.wav")
const FIZZLE := preload("res://audio/fizzle.wav")
const POP := preload("res://audio/pop.wav")
const KNOCK := preload("res://audio/knock.wav")
const ROAR := preload("res://audio/roar.wav")

enum Level { NORMAL, BOOST, MUTED }

## What the boost plays instead of the ordinary sounds. They are files of their own,
## because in a browser the engine plays the sounds without any effects.
const BOOSTED: Dictionary[AudioStream, Array] = {
	preload("res://audio/launch.wav"): [preload("res://audio/boost/launch.wav")],
	preload("res://audio/launch2.wav"): [preload("res://audio/boost/launch2.wav")],
	preload("res://audio/sputter.wav"): [preload("res://audio/boost/sputter.wav")],
	preload("res://audio/whistle1.wav"): [preload("res://audio/boost/whistle1.wav")],
	preload("res://audio/whistle2.wav"): [preload("res://audio/boost/whistle2.wav")],
	preload("res://audio/streak.wav"): [preload("res://audio/boost/streak.wav")],
	preload("res://audio/spiral.wav"): [preload("res://audio/boost/spiral.wav")],
	preload("res://audio/crackle.wav"): [preload("res://audio/boost/crackle.wav")],
	preload("res://audio/boom1.wav"): [preload("res://audio/boost/boom1.wav"), preload("res://audio/boost/boom3.wav")],
	preload("res://audio/boom2.wav"): [preload("res://audio/boost/boom2.wav")],
}
# How much louder the boost is, in decibels.
const BOOST_RISE := 7.0
const BOOST_BOOM := 4.0
const BOOST_OTHER := 5.0
# The boosted files are fuller to begin with. Several of the greatest booms at once would
# break up if they were played any louder.
const BOOST_LIMIT := -4.0

var level := Level.NORMAL:
	set(value):
		level = value
		AudioServer.set_bus_mute(0, value == Level.MUTED)

# Browsers keep audio suspended until the first click, tap or key press.
var _unlocked := not OS.has_feature("web")
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last_crackle := -10.0
var _last_hit := -10.0
var _last_rise := -1


func _ready() -> void:
	for i in 14:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


func _input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo():
		_unlocked = true


## The sound is stretched to end about when the rocket bursts, and fades with distance.
func launch(flight: Fireworks.Flight, duration: float, distance: float) -> void:
	var far := clampf(-6.0 * (distance - 1.45), -20.0, 4.0)
	match flight:
		Fireworks.Flight.DRAWN:
			# The faster it was drawn, the sharper the swish.
			_play(STREAK, -21.0 + far, clampf(_length(STREAK) / duration, 0.6, 1.8) * randf_range(0.92, 1.08))
		Fireworks.Flight.SPIRAL:
			_play(SPIRAL, -23.0 + far, clampf(_length(SPIRAL) / duration, 0.9, 1.25) * randf_range(0.94, 1.06))
		_:
			var rise := _pick_rise()
			var stretch := clampf(_length(rise.stream) / duration, 0.7, 1.35)
			_play(rise.stream, rise.volume + far, stretch * randf_range(0.88, 1.12))


## Never the same rise twice in a row.
func _pick_rise() -> Dictionary:
	var total := 0.0
	for i in RISES.size():
		if i != _last_rise:
			total += RISES[i].weight
	var roll := randf() * total
	for i in RISES.size():
		if i == _last_rise:
			continue
		roll -= RISES[i].weight
		if roll <= 0.0:
			_last_rise = i
			break
	return RISES[_last_rise]


func _length(stream: AudioStream) -> float:
	return stream.get_length()


## The big rocket rises for longer and sounds heavier.
func comet() -> void:
	_play(LAUNCH, -16.0, 0.5)


func boom(strength: float, distance: float) -> void:
	await get_tree().create_timer(0.18 * distance).timeout
	# The largest shells, from charged rockets, also sound deeper.
	_play(BOOMS.pick_random(), -8.0 + linear_to_db(strength) - 4.0 * distance,
			randf_range(0.8, 1.15) / maxf(strength, 1.0))


## The biggest ones, such as that of the minute: deep, close and without delay.
func finale() -> void:
	_play(BOOMS[1], 0.0, 0.6)
	_play(BOOMS[0], -4.0, 0.85)


func waterfall() -> void:
	_play(WATERFALL, -19.0, 1.0)


func wheel(distance: float) -> void:
	_play(WHEEL, -17.0 - 4.0 * (distance - 1.0), 1.0)


func fire() -> void:
	_play(FIRE, -16.0, 1.0)


func fizzle() -> void:
	_play(FIZZLE, -15.0, randf_range(0.95, 1.05))


## A ball leaves the tube of a Roman candle.
func candle() -> void:
	_play(POP, -17.0, randf_range(0.88, 1.14))


## A rocket knocks against the glass of the screen.
func knock() -> void:
	_play(KNOCK, -7.0, randf_range(0.94, 1.06))


## The dragon breathes fire.
func roar() -> void:
	_play(ROAR, -11.0, 1.0)


func crackle() -> void:
	var time := Time.get_ticks_msec() / 1000.0
	if time - _last_crackle > 0.9:
		_last_crackle = time
		_play(CRACKLE, -14.0, randf_range(0.9, 1.15))


func hit() -> void:
	var time := Time.get_ticks_msec() / 1000.0
	if time - _last_hit > 0.35:
		_last_hit = time
		_play(HIT, -20.0, randf_range(0.85, 1.25))


static func boosted_volume(stream: AudioStream, volume: float) -> float:
	var more := BOOST_OTHER
	if stream in BOOMS:
		more = BOOST_BOOM
	elif stream in BOOSTED:
		more = BOOST_RISE
	return minf(volume + more, BOOST_LIMIT)


func _play(stream: AudioStream, volume: float, pitch: float) -> void:
	if not _unlocked or level == Level.MUTED:
		return
	if level == Level.BOOST:
		volume = boosted_volume(stream, volume)
		if stream in BOOSTED:
			stream = BOOSTED[stream].pick_random()
	# Skips players still in use, so that short sounds do not cut off a long one.
	for i in _players.size():
		if not _players[_next].playing:
			break
		_next = (_next + 1) % _players.size()
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.volume_db = volume
	player.pitch_scale = pitch
	player.play()
