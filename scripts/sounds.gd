class_name Sounds
extends Node
## Plays the firework sounds, delayed a little like real distant ones.

const LAUNCH := preload("res://audio/launch.wav")
const BOOMS: Array[AudioStream] = [preload("res://audio/boom1.wav"), preload("res://audio/boom2.wav")]
const CRACKLE := preload("res://audio/crackle.wav")
const BELLS := preload("res://audio/bells.wav")
const HIT := preload("res://audio/hit.wav")

var muted := false:
	set(value):
		muted = value
		AudioServer.set_bus_mute(0, value)

# Browsers keep audio suspended until the first click, tap or key press.
var _unlocked := not OS.has_feature("web")
var _players: Array[AudioStreamPlayer] = []
var _bells := AudioStreamPlayer.new()
var _next := 0
var _last_crackle := -10.0
var _last_hit := -10.0


func _ready() -> void:
	_bells.stream = BELLS
	add_child(_bells)
	for i in 14:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


func _input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo():
		_unlocked = true


func launch() -> void:
	_play(LAUNCH, -19.0, randf_range(0.85, 1.2))


func boom(strength: float, distance: float) -> void:
	await get_tree().create_timer(0.18 * distance).timeout
	_play(BOOMS.pick_random(), -8.0 + linear_to_db(strength) - 4.0 * distance, randf_range(0.8, 1.15))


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


## Call every frame; the bells loop for as long as the loudness is above zero.
func set_bells(loudness: float) -> void:
	if loudness <= 0.0 or not _unlocked:
		if _bells.playing:
			_bells.stop()
		return
	_bells.volume_db = -17.0 + linear_to_db(maxf(loudness, 0.01))
	if not _bells.playing:
		_bells.play()


func _play(stream: AudioStream, volume: float, pitch: float) -> void:
	if not _unlocked or muted:
		return
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.volume_db = volume
	player.pitch_scale = pitch
	player.play()
