extends Node2D
## Switches between the text prompt and the show.

const MAX_LENGTH := 200
const BAR_VISIBLE_SECONDS := 3.5
# Six fit side by side, with room for a finger around each.
const FLAG_SIZE := Vector2(46, 38)
# On screens lower than this, such as a phone on its side, the prompt is packed tighter.
const LOW_SCREEN := 430.0
# The button that starts the show of the new year fades to this when nobody touches the screen.
const SHOW_START_DIM := 0.12
# On narrower screens it goes below the buttons of the corner.
const SHOW_START_WIDTH := 680.0
const PROMPT_WIDTH := 320.0
const WIDE_PROMPT_WIDTH := 590.0
# A press that moves less than this part of the shorter screen side is a click.
const MIN_DRAG := 0.06
# A press held in place longer than this starts to charge the rocket, up to the full
# charge in the time after that.
const CHARGE_DELAY := 0.3
const CHARGE_SECONDS := 2.5

var _message := ""
# Whether the viewer has seen the end of the program of the new year.
var _show_seen := false
var _greeting := ""
# Index in Languages.ALL.
var _language := 0
var _bar_timer := 0.0
var _debug := false
var _pressing := false
var _press_position := Vector2.ZERO
var _press_time := 0
var _pointer := Vector2.ZERO
# Seconds that the pointer has stayed where it was pressed.
var _held := 0.0
var _drawing := false
# Only browsers need it, and only there can the picture have fewer pixels than the page.
var _quality := Quality.new()
var _last_frame := 0

@onready var _fireworks: Fireworks = $Fireworks
@onready var _sounds: Sounds = $Sounds
@onready var _prompt: Control = %Prompt
@onready var _flags: Control = %Flags
@onready var _title: Label = %Title
@onready var _edit: TextEdit = %Edit
@onready var _start: Button = %Start
@onready var _bar: Control = %Bar
@onready var _copy: Button = %Copy
@onready var _speaker: SpeakerButton = %Speaker
@onready var _replay: ReplayButton = %Replay
@onready var _letters: LettersButton = %Letters
@onready var _progress: ShowProgress = %Progress
@onready var _show_start: Button = %ShowStart
@onready var _aurora: Button = %Aurora
@onready var _hour: Button = %Hour
@onready var _midnight: Button = %Midnight
@onready var _salvo: Button = %Salvo
@onready var _corkscrew: Button = %Corkscrew
@onready var _smile: Button = %Smile
@onready var _santa: Button = %Santa
@onready var _snow: Button = %Snow


func _ready() -> void:
	if OS.has_feature("web"):
		_prepare_quality()
		_apply_pixel_ratio()
		get_window().size_changed.connect(_apply_pixel_ratio)
	_fireworks.rocket_launched.connect(_sounds.launch)
	_fireworks.shell_burst.connect(_sounds.boom)
	_fireworks.stars_crackled.connect(_sounds.crackle)
	_fireworks.text_hit.connect(_sounds.hit)
	_fireworks.comet_launched.connect(_sounds.comet)
	_fireworks.minute_struck.connect(_sounds.finale)
	_fireworks.giant_burst.connect(_sounds.finale)
	_fireworks.waterfall_lit.connect(_sounds.waterfall)
	_fireworks.text_lit.connect(_sounds.fire)
	_fireworks.wheel_lit.connect(_sounds.wheel)
	_fireworks.rocket_fizzled.connect(_sounds.fizzle)
	_fireworks.candle_popped.connect(_sounds.candle)
	_fireworks.screen_struck.connect(_sounds.knock)
	_fireworks.dragon_roared.connect(_sounds.roar)
	if ShareLink.is_wave_page():
		_fireworks.use_wave_page()
	# The exported page cannot know the year.
	get_window().title = ("Wave Company – " if _fireworks.wave_page else "") + "Hyvää uutta vuotta %d" % _fireworks.celebrated_year()
	_add_flags()
	_prompt.resized.connect(_fit_prompt)
	_fit_prompt()
	_edit.text_changed.connect(_on_text_changed)
	_edit.focus_entered.connect(_on_edit_focused, CONNECT_DEFERRED)
	# The keyboard of a phone sets the whole text at once, which is a signal of its own.
	_edit.text_set.connect(_on_text_changed)
	_start.pressed.connect(_on_start)
	_copy.pressed.connect(_on_copy)
	_speaker.pressed.connect(_on_speaker)
	_letters.pressed.connect(_fireworks.toggle_text)
	_replay.pressed.connect(_fireworks.preview_midnight)
	# The same as the small button, which turns grey too.
	_show_start.pressed.connect(_replay.pressed.emit)
	_debug = _is_debug()
	_aurora.visible = _debug
	_aurora.pressed.connect(_fireworks.toggle_aurora)
	_hour.visible = _debug
	_hour.pressed.connect(_fireworks.preview_hour)
	%World.visible = _debug
	%World.pressed.connect(_fireworks.preview_world)
	_midnight.visible = _debug
	_midnight.pressed.connect(_fireworks.preview_midnight)
	%NewYear.visible = _debug
	%NewYear.pressed.connect(_fireworks.toggle_new_year)
	%Hearts.visible = _debug
	%Hearts.pressed.connect(_fireworks.preview_hearts)
	%PiercedHeart.visible = _debug
	%PiercedHeart.pressed.connect(_fireworks.preview_pierced_heart)
	%RainbowWaves.visible = _debug
	%RainbowWaves.pressed.connect(_fireworks.preview_rainbow_waves)
	%Barrage.visible = _debug
	%Barrage.pressed.connect(_fireworks.preview_barrage)
	%Rainbows.visible = _debug
	%Rainbows.pressed.connect(_fireworks.preview_rainbows)
	%Fortunes.visible = _debug and not _fireworks.wave_page
	%Fortunes.pressed.connect(_fireworks.preview_fortunes)
	%YearRockets.visible = _debug
	%YearRockets.pressed.connect(_fireworks.preview_year_rockets)
	_salvo.visible = _debug
	_salvo.pressed.connect(_fireworks.preview_salvo)
	_corkscrew.visible = _debug
	_corkscrew.pressed.connect(_fireworks.preview_corkscrew)
	_smile.visible = _debug
	_smile.pressed.connect(_fireworks.preview_smile)
	# In the order of Showpieces.Piece.
	var pieces: Array[Button] = [%Waterfall, %Battery, %Figure, %Wheel, %Dud, %Fire, %Flares, %Candles, %Screen, %Dragon]
	for i in pieces.size():
		pieces[i].visible = _debug
		pieces[i].pressed.connect(_fireworks.preview_showpiece.bind(i))
	var shells := {%Flowers: Shells.Type.THOUSAND_FLOWERS}
	for button: Button in shells:
		button.visible = _debug
		button.pressed.connect(_fireworks.preview_shell.bind(shells[button]))
	%ColorChangers.visible = _debug
	%ColorChangers.pressed.connect(_fireworks.preview_color_changer)
	_santa.visible = _debug and not _fireworks.wave_page
	_snow.visible = _debug
	_snow.pressed.connect(_fireworks.toggle_snow)
	_santa.pressed.connect(_fireworks.preview_santa)
	%New.pressed.connect(_show_prompt)
	# The file is written when the page is published; see tools/write_licenses.gd.
	%Licenses.visible = OS.has_feature("web")
	%Licenses.pressed.connect(OS.shell_open.bind("licenses.txt"))

	var shared := _clean(ShareLink.read_from_page())
	var reloaded := ShareLink.is_reloaded()
	if shared.is_empty() or reloaded:
		_message = _greeting if shared.is_empty() else shared
		_show_prompt()
	else:
		_begin(shared)


func _process(delta: float) -> void:
	_watch_frame_rate()
	_update_charge(delta)
	_letters.dropped = _fireworks.is_text_hidden()
	_replay.visible = _fireworks.can_replay_midnight()
	_update_show_start(delta)
	_update_progress(delta)
	_bar_timer -= delta
	if _bar.visible:
		_aurora.text = "Piilota revontulet" if _fireworks.is_aurora_showing() else "Näytä revontulet"
		_snow.text = "Piilota lumisade" if _fireworks.is_snowing() else "Näytä lumisade"
		%NewYear.text = "Palaa nykyhetkeen" if _fireworks.is_new_year_simulated() else "Simuloi vuotta %d" % _fireworks.year_to_simulate()
		var target := 1.0 if _bar_timer > 0.0 else 0.0
		_bar.modulate.a = move_toward(_bar.modulate.a, target, delta * 2.5)


## It waits in the new year until the show runs, and stays out of the way when the
## screen is left alone.
func _update_show_start(delta: float) -> void:
	var due := _replay.visible and not _fireworks.is_replaying_midnight()
	if due and not _show_start.visible:
		_show_start.modulate.a = 1.0
		_bar_timer = BAR_VISIBLE_SECONDS
	_show_start.visible = due
	var width := get_viewport_rect().size.x
	var narrow := width < SHOW_START_WIDTH
	_show_start.text = "Katso uudestaan (kesto 4 min)" if _show_seen else "Aloita %d ilotulitus show (kesto 4 min)" % _fireworks.celebrated_year()
	_show_start.add_theme_font_size_override("font_size", 15 if narrow else 18)
	_show_start.reset_size()
	_show_start.position = Vector2((width - _show_start.size.x) * 0.5, 60.0 if narrow else 8.0)
	var target := 1.0 if _bar_timer > 0.0 else SHOW_START_DIM
	_show_start.modulate.a = move_toward(_show_start.modulate.a, target, delta * 2.5)


## The line at the bottom tells how much of the program is left.
func _update_progress(delta: float) -> void:
	var left := _fireworks.midnight_seconds_left()
	if left > 0.0 and not _progress.visible:
		_progress.brightness = 1.0
		_bar_timer = BAR_VISIBLE_SECONDS
	_progress.visible = left > 0.0
	if left > 0.0:
		_progress.seconds_left = left
		_progress.brightness = move_toward(_progress.brightness, 1.0 if _bar_timer > 0.0 else 0.0, delta * 2.5)
		_show_seen = _show_seen or left < 5.0


func _input(event: InputEvent) -> void:
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
		_bar_timer = BAR_VISIBLE_SECONDS
	if _prompt.visible and event is InputEventKey and event.pressed and event.ctrl_pressed \
			and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_on_start()


func _unhandled_input(event: InputEvent) -> void:
	if not _fireworks.running:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _fireworks.hit_santa(event.position):
				return
			_pressing = true
			_drawing = false
			_held = 0.0
			_press_position = event.position
			_pointer = event.position
			_press_time = Time.get_ticks_msec()
		elif _pressing:
			_pressing = false
			_launch_drawn(_press_position, event.position)
	elif event is InputEventMouseMotion and _pressing:
		_pointer = event.position
		# Once a line is being drawn the charge no longer grows.
		_drawing = _drawing or _is_drag(_press_position, _pointer)
	elif event.is_action_pressed("ui_cancel"):
		_show_prompt()


func _notification(what: int) -> void:
	# The release would go to another window and the rocket would charge forever.
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_pressing = false


func _launch_drawn(from: Vector2, to: Vector2) -> void:
	var charge := _charge_after(_held)
	if not _is_drag(from, to):
		_fireworks.launch_at(to, charge)
		return
	var seconds := (Time.get_ticks_msec() - _press_time) / 1000.0
	# The time spent charging does not slow down the rocket.
	_fireworks.launch_along(from, to, seconds - _held if charge > 0.0 else seconds, charge)


func _is_drag(from: Vector2, to: Vector2) -> bool:
	var view := get_viewport_rect().size
	return from.distance_to(to) >= minf(view.x, view.y) * MIN_DRAG


static func _charge_after(held: float) -> float:
	return clampf((held - CHARGE_DELAY) / CHARGE_SECONDS, 0.0, 1.0)


func _update_charge(delta: float) -> void:
	if not _pressing or not _fireworks.is_open():
		return
	var before := _charge_after(_held)
	if not _drawing:
		_held += delta
	var charge := _charge_after(_held)
	if charge > 0.0:
		_fireworks.show_charge(_pointer, charge, delta)
	if charge >= 1.0 and before < 1.0:
		_fireworks.show_full_charge(_pointer)


func _add_flags() -> void:
	for i in Languages.ALL.size():
		var flag := TextureButton.new()
		flag.texture_normal = Languages.ALL[i].flag
		flag.ignore_texture_size = true
		flag.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		flag.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		flag.custom_minimum_size = FLAG_SIZE
		flag.tooltip_text = Languages.ALL[i].name
		flag.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		# The text field keeps the keyboard.
		flag.focus_mode = Control.FOCUS_NONE
		flag.pressed.connect(_choose_language.bind(i))
		_flags.add_child(flag)
	_choose_language(0)


func _choose_language(index: int) -> void:
	_language = index
	var language := Languages.ALL[index]
	var greeting: String = language.greeting % _fireworks.celebrated_year()
	_title.text = language.title
	# The greeting is a finished text; it changes with the language until it is edited.
	if _edit.text == _greeting:
		_edit.text = greeting
	_greeting = greeting
	if _edit.has_focus():
		_select_greeting()
	_start.text = language.start
	%Licenses.text = language.licenses
	for i in _flags.get_child_count():
		_flags.get_child(i).modulate.a = 1.0 if i == index else 0.45


func _fit_prompt() -> void:
	var low := _prompt.size.y < LOW_SCREEN
	# Wide enough for all flags in one row.
	var wide := low and _prompt.size.x > WIDE_PROMPT_WIDTH + 20.0
	%Column.custom_minimum_size.x = WIDE_PROMPT_WIDTH if wide else PROMPT_WIDTH
	%Column.add_theme_constant_override("separation", 6 if low else 16)
	_edit.custom_minimum_size.y = 86.0 if low else 130.0


func _show_prompt() -> void:
	_pressing = false
	_fireworks.stop()
	ShareLink.clear_page()
	_bar.hide()
	_speaker.hide()
	_letters.hide()
	_replay.hide()
	_show_start.hide()
	_progress.hide()
	_apply_quality()
	_prompt.show()
	_edit.text = _message
	# The year may have changed during the show.
	_choose_language(_language)
	_on_text_changed()
	# On phones focusing here would pop up the keyboard uninvited.
	if not DisplayServer.is_touchscreen_available():
		_edit.grab_focus()


func _on_edit_focused() -> void:
	_select_greeting()
	if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
		# The keyboard of a phone writes into a hidden field of the page, which has a caret
		# of its own. It starts before the text, where nothing can be erased.
		JavaScriptBridge.eval("""setTimeout(function () {
			var field = document.activeElement;
			if (field && field.tagName === 'TEXTAREA') {
				field.setSelectionRange(%s, field.value.length);
			}
		}, 150)""" % ("0" if _edit.text == _greeting else "field.value.length"), true)


## Typing replaces the ready-made greeting; it need not be erased first.
func _select_greeting() -> void:
	if _edit.text == _greeting:
		_edit.select_all()


func _on_start() -> void:
	_begin(_clean(_edit.text))


func _begin(message: String) -> void:
	_message = message
	# Without a text there is nothing to share.
	_copy.visible = not message.is_empty()
	if message.is_empty():
		ShareLink.clear_page()
	else:
		ShareLink.write_to_page(message)
	_edit.release_focus()
	_prompt.hide()
	# A visitor sees nothing but the show: the address is the link, and reloading
	# the page asks for a new text.
	_bar.visible = _debug
	_speaker.show()
	_letters.visible = not message.is_empty()
	_bar.modulate.a = 1.0
	_bar_timer = BAR_VISIBLE_SECONDS
	_fireworks.start(message)
	_quality.pause(1.5)
	_apply_quality()


func _on_text_changed() -> void:
	if _edit.text.length() > MAX_LENGTH:
		var line := _edit.get_caret_line()
		var column := _edit.get_caret_column()
		_edit.text = _edit.text.left(MAX_LENGTH)
		_edit.set_caret_line(line)
		_edit.set_caret_column(column)


func _on_copy() -> void:
	ShareLink.copy(_message)
	_copy.text = "Kopioitu!"
	await get_tree().create_timer(1.6).timeout
	_copy.text = "Kopioi linkki"


## Ordinary, boosted, off, and round again.
func _on_speaker() -> void:
	_sounds.level = (_sounds.level + 1) % Sounds.Level.size() as Sounds.Level
	_speaker.level = _sounds.level


func _clean(raw: String) -> String:
	var result := ""
	for character in raw.replace("\r", "").replace("\t", " ").left(MAX_LENGTH):
		if _fireworks.supports(character):
			result += character
	return result.strip_edges()


## The buttons show in the editor, and on the web with ?debug in the address.
func _is_debug() -> bool:
	if OS.has_feature("web"):
		# Read as text: a JavaScript boolean does not arrive as a GDScript bool.
		return _has_debug_flag(str(JavaScriptBridge.eval("window.location.search", true)))
	return OS.is_debug_build()


static func _has_debug_flag(query: String) -> bool:
	for part in query.trim_prefix("?").split("&"):
		if part.get_slice("=", 0) == "debug":
			return true
	return false


## The engine asks the page for the number of pixels per unit, so a coarser picture is a
## matter of answering with a smaller number. The browser stretches the picture.
func _prepare_quality() -> void:
	var renderer := str(JavaScriptBridge.eval("""(function () {
		var original = Object.getOwnPropertyDescriptor(window, 'devicePixelRatio');
		var full = function () { return original && original.get ? original.get.call(window) : 1; };
		window.fullPixelRatio = full;
		window.pictureRatio = 0;
		try {
			Object.defineProperty(window, 'devicePixelRatio', {
				configurable: true, get: function () { return window.pictureRatio || full(); } });
		} catch (e) {}
		try {
			var gl = document.querySelector('canvas').getContext('webgl2');
			var info = gl.getExtension('WEBGL_debug_renderer_info');
			return String(gl.getParameter(info ? info.UNMASKED_RENDERER_WEBGL : gl.RENDERER));
		} catch (e) { return ''; }
	})()""", true))
	if Quality.is_software(renderer):
		_quality.start_from(Quality.PIXELS.size() - 1)


func _watch_frame_rate() -> void:
	if not OS.has_feature("web") or not _fireworks.running:
		return
	# The delta of the engine is smoothed and limited.
	var time := Time.get_ticks_usec()
	var changed := _last_frame > 0 and _quality.advance((time - _last_frame) / 1e6)
	_last_frame = time
	if changed:
		_apply_quality()


## The prompt is always sharp.
func _apply_quality() -> void:
	if not OS.has_feature("web"):
		return
	var full := _full_pixel_ratio()
	var ratio := _quality.pixel_ratio(full) if _fireworks.running and _quality.level > 0 else full
	# The engine resizes the picture on the next frame; _apply_pixel_ratio follows from that.
	JavaScriptBridge.eval("window.pictureRatio = %f" % (ratio if ratio < full else 0.0), true)
	_fireworks.set_quality(_quality.stars(), ratio, _quality.aurora())


func _full_pixel_ratio() -> float:
	return maxf(float(str(JavaScriptBridge.eval("String(window.fullPixelRatio())", true))), 0.1)


func _apply_pixel_ratio() -> void:
	# On a page that is zoomed out the buttons do not shrink any further.
	var ratio := DisplayServer.screen_get_scale() * maxf(1.0 / _full_pixel_ratio(), 1.0)
	if not is_equal_approx(get_window().content_scale_factor, ratio):
		get_window().content_scale_factor = ratio
