class_name Fireworks
extends Node2D
## The show: rockets, bursts and their collisions with the text.
##
## World units: origin in the middle of the screen, the view is 1000 units tall
## (or 700 wide on narrow screens). See Ballistics for the axes.

signal rocket_launched(flight: Flight, duration: float, distance: float)
signal shell_burst(strength: float, distance: float)
signal stars_crackled
signal text_hit
signal comet_launched
signal minute_struck
signal waterfall_lit
signal text_lit
signal wheel_lit(distance: float)
signal rocket_fizzled
signal giant_burst
signal candle_popped
signal screen_struck
signal dragon_roared

enum Kind { PEONY, CHRYSANTHEMUM, WILLOW, CRACKLE, ROCKET, FRAGMENT, EMBER, FLASH, POP, DUST, DRIFT, COMET, SWIRL, SWIRL_DUST, PALM, KAMURO, STEADY, STROBE, FISH, CORKSCREW, DRIP, SMOKE, GLYPH, CASCADE, FLARE, BALL, FIGURE, FLAME }
enum Shape { NORMAL, HEART, SWIRL, SMILE }
## How a rocket flies, which decides how it sounds.
enum Flight { RISE, DRAWN, SPIRAL }

const DRAG: PackedFloat32Array = [1.6, 1.35, 1.1, 1.6, 0.5, 2.0, 2.4, 1.0, 5.0, 1.8, 1.5, 0.3, 1.1, 1.1, 1.2, 1.3, 1.6, 1.7, 0.9, 0.35, 1.0, 2.0, 3.5, 0.9, 1.2, 0.35, 1.6, 1.7]
const GRAVITY: PackedFloat32Array = [120.0, 110.0, 105.0, 120.0, 300.0, 480.0, 150.0, 0.0, 120.0, 40.0, 78.0, 52.0, 55.0, 55.0, 130.0, 72.0, 120.0, 45.0, 30.0, 40.0, 190.0, -10.0, 0.0, 300.0, 54.0, 520.0, 120.0, -90.0]
const TRAIL: PackedFloat32Array = [0.34, 0.5, 1.15, 0.34, 0.22, 0.09, 0.06, 0.01, 0.04, 0.05, 1.3, 0.8, 0.32, 0.05, 1.7, 2.4, 0.45, 0.02, 0.32, 0.5, 0.35, 0.01, 0.12, 0.8, 0.5, 0.2, 0.45, 0.01]

const CAMERA_DISTANCE := 1400.0
# A star that has come this much closer to the viewer than its burst looks e times brighter.
const DEPTH_LIGHT := 340.0
# Room left between the text and the stars that must not reach it.
const TEXT_GAP := 15.0
const MAX_LIGHTS := 12
# Parts of the grid at whose corners the light of the sky is computed.
const SKY_GRID := Vector2i(64, 40)
const MASK_SCALE := 0.5
const MAX_ROCKETS := 12
# Shells beyond this depth count as distant ones.
const FAR_Z := -1000.0
# How many of the ordinary rockets get an extra one far behind them.
const FAR_EXTRA_SHARE := 0.25
# How many of the ordinary rockets fly near the upper edge of the screen.
const HIGH_SHARE := 0.25
# The sky falls silent at this second of the last minute of an hour, until the hour strikes.
# In the other minutes only the pieces that need a pause of their own end by then.
const QUIET_FROM_SECOND := 48.0
# The big shell of the minute has faded after this many seconds.
const FINALE_SECONDS := 6.0
const PAUSE_AFTER_HOUR := 12.0
# The big rocket takes off this many seconds before the minute strikes.
const COMET_SECONDS := 3.5
# The dark and silent moment before the first rocket of a show.
const OPENING_PAUSE := 3.0
# How many of the stars that fly between the letters start to fall there.
const CATCH_SHARE := 0.5
# The stars of the big shell change colour one by one between these ages.
const TURN_FROM := 0.9
const TURN_TO := 1.6
const FINALE_POSITION := Vector3(0.0, -60.0, -150.0)

# Stars that a slow computer can draw fewer of. The rest form figures, such as hearts,
# faces and clocks, or there is only one of them.
const THINNED: Array[Kind] = [Kind.CHRYSANTHEMUM, Kind.WILLOW, Kind.FRAGMENT, Kind.EMBER,
	Kind.POP, Kind.DUST, Kind.DRIFT, Kind.SWIRL_DUST, Kind.PALM, Kind.KAMURO, Kind.STROBE, Kind.FISH, Kind.DRIP,
	Kind.SMOKE, Kind.CASCADE]

const PALETTE: Array[Color] = [
	Color(1.0, 0.16, 0.14), Color(1.0, 0.45, 0.08), Color(1.0, 0.78, 0.22),
	Color(0.25, 1.0, 0.32), Color(0.12, 0.85, 1.0), Color(0.25, 0.4, 1.0),
	Color(0.72, 0.28, 1.0), Color(1.0, 0.25, 0.65), Color(0.95, 0.95, 1.0),
]
const EMOJI: Font = preload("res://fonts/noto_emoji_bold.woff2")
# The stars of a drawn rocket keep a part of its speed. It grows more slowly towards
# this limit, so that the burst of the fastest rocket still stays on the screen.
const MAX_CARRY := 1100.0
# How many of the rockets leave a trail of smoke, and how many puffs it has.
const SMOKE_SHARE := 0.4
const SMOKE_PER_SECOND := 48.0
# The stars of a figure weigh different amounts, so they sink at different speeds and the
# figure frays. Parts of the gravity; must match shaders/stars.gdshader.
const LIGHT_STAR := 0.65
const HEAVY_STAR := 1.35
# How much the stars of a figure stray, in units per second.
const STRAY := 11.0
const GOLD := Color(1.0, 0.62, 0.22)
# Sparks that a rocket gathers per second while it is being charged.
const CHARGE_SPARKS := 70.0
# Santa cannot be hit again sooner than this.
const GIFT_PAUSE := 0.5
# A rocket of the viewer hits Santa or a parachute that is this close to its burst, in world units:
# an ordinary one and a fully charged one.
const SANTA_REACH := 200.0
const CHARGED_SANTA_REACH := 350.0
# How many of the ordinary rockets carry a special shell.
const SPECIAL_SHARE := 0.55
# How many tickets the ordinary rocket has in the draw for the opening of the show;
# the other numbers have one each.
const ORDINARY_OPENINGS := 4
# The smoke of the sky drifts 0.0036 of its texture a second (sky.gdshader). After this
# many seconds every layer of it has moved by whole textures, so the clock of the sky can
# start over without a jump.
const SKY_PERIOD := 10.0 / 0.0036

var running := false
var santa := Santa.new()
## See use_wave_page.
var wave_page := false
## Wall clock in seconds; replaceable for tests.
var clock: Callable = Time.get_unix_time_from_system
## Offset of the local time from UTC in seconds; full hours follow local time.
var time_zone := _system_time_zone()
var now := 0.0

# The clock that the simulated new year replaced; see toggle_new_year.
var _real_clock := Callable()
var _pools := StarPools.new()
var _back_material := ShaderMaterial.new()
var _front_material := ShaderMaterial.new()
var _sky_material := ShaderMaterial.new()
var _text_material := ShaderMaterial.new()
var _sky := MeshInstance2D.new()
var _aurora := Aurora.new()
var _aurora_sharpness := 1.0
var _snow := Snow.new()
var _snow_cover := SnowCover.new()
var _text_fire := TextFire.new(self)
var _embers := Embers.new()
var _text := TextLayer.new()
var _mask_viewport := SubViewport.new()
var _mask_text := TextLayer.new()
var _shells := Shells.new(self)
var _gifts := Gifts.new(self)
var _fortunes := Fortunes.new(self)
var _year_rockets := YearRockets.new(self)
var _screen_rocket := ScreenRocket.new(self)
var _dragon := Dragon.new(self)

var _message := ""
# The message whose letters were dropped off the screen; meanwhile there is no _message.
var _hidden_message := ""
# The new year dropped the text, not the viewer, so it comes back after the program.
var _dropped_by_midnight := false
var _view := Vector2(1280, 720)
var _scale := 1.0
var _mask := PackedByteArray()
var _mask_size := Vector2i.ZERO
var _mask_request := 0

# CPU copy of the flight parameters, needed when a star hits something.
var _p0 := PackedVector3Array()
var _v0 := PackedVector3Array()
var _birth := PackedFloat64Array()
var _end := PackedFloat32Array()
var _kind := PackedInt32Array()
# A random number of each star, the same as in the shader.
var _seed := PackedFloat32Array()
var _color := PackedColorArray()

var _rockets: Array[Dictionary] = []
var _impacts: Array[Dictionary] = []
var _crackles: Array[Dictionary] = []
var _lights: Array[Dictionary] = []
# Stars that wait for their next colour: {time, index, birth, color}.
var _color_changes: Array[Dictionary] = []
var _last_turn := Color.BLACK
var _next_launch := 0.0
# When the extra rocket in the distance takes off, if one is waiting.
var _next_far := INF
var _opening := 0.0
var _launch_count := 0
var _next_heart := 0
var _next_swirl := 0
var _next_corkscrew := 0
var _next_smile := 0
var _next_color_changer := 0
var _last_click := -1.0
var _last_gifts := -1.0
var _charge_sparks := 0.0
var _minute := 0
var _comet_minute := 0
# Later parts of the hour's display: {time, action}.
var _volleys: Array[Dictionary] = []
var _salvo := Salvo.new(self)
var _corkscrew := Corkscrew.new(self)
var _midnight := Midnight.new(self)
var _showpieces := Showpieces.new(self)
var _world := WorldYear.new(self)
# Speed of the rocket that is bursting right now; its stars keep it.
var _carry := Vector3.ZERO


func _init() -> void:
	for flights in [_p0, _v0, _birth, _end, _kind, _seed, _color]:
		flights.resize(_pools.size)
	_birth.fill(-1000.0)


func _ready() -> void:
	_sky_material.shader = preload("res://shaders/sky.gdshader")
	_sky.material = _sky_material
	_sky.mesh = _build_sky_mesh()

	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 0.9
	# Line drawings instead of colour emoji: the bursts shine through their faces.
	# The variation keeps these glyphs apart from those of the text field.
	var emoji := FontVariation.new()
	emoji.base_font = EMOJI
	emoji.variation_embolden = 0.2
	var fallbacks: Array[Font] = [emoji]
	fallbacks.append_array(ThemeDB.fallback_font.fallbacks)
	font.fallbacks = fallbacks
	# Browsers have no system fonts to offer, so do not use them elsewhere either.
	for file: FontFile in [ThemeDB.fallback_font] + ThemeDB.fallback_font.fallbacks:
		file.allow_system_fallback = false
	if EMOJI not in ThemeDB.fallback_font.fallbacks:
		ThemeDB.fallback_font.fallbacks = ThemeDB.fallback_font.fallbacks + [EMOJI] as Array[Font]
	_text.font = font
	_text.material = _text_material
	_text.letter_dropped.connect(_on_letter_dropped)
	_text.all_dropped.connect(_on_all_dropped)
	_text_material.shader = preload("res://shaders/text.gdshader")
	_mask_text.font = font
	_mask_text.color = Color.WHITE
	_mask_text.scale = Vector2.ONE * MASK_SCALE
	_mask_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# Not the default 512 x 512 before the first text needs it.
	_mask_viewport.size = Vector2i(2, 2)
	_mask_viewport.add_child(_mask_text)
	add_child(_mask_viewport)
	add_child(_aurora)
	_sky_material.set_shader_parameter("aurora", _aurora.get_texture())
	_sky_material.set_shader_parameter("noise_map", _aurora.noise_map)

	# Order matters: the text covers what is behind it, not what is in front.
	add_child(_sky)
	_add_star_layer(_back_material, StarPools.Place.BEHIND)
	add_child(_dragon.back)
	add_child(santa)
	add_child(_gifts)
	add_child(_snow)
	add_child(_snow.back)
	santa.dust_dropped.connect(_drop_dust)
	_gifts.material = santa.light_material()
	add_child(_screen_rocket.back)
	add_child(_text)
	add_child(_snow_cover)
	add_child(_text_fire)
	add_child(_embers)
	add_child(_fortunes)
	_fortunes.material = santa.light_material()
	_add_star_layer(_front_material, StarPools.Place.FRONT)
	add_child(_dragon)
	add_child(_screen_rocket)
	add_child(_snow.front)
	add_child(_screen_rocket.glass)

	set_quality(1.0, 1.0, 1.0)
	# Deferred, because the size and the scale of the window change one after the other.
	get_viewport().size_changed.connect(_on_size_changed, CONNECT_DEFERRED)
	_layout()


## The show of the page with the logo: the logo is below the text, and neither Santa nor
## the fortunes come. Call before the start.
func use_wave_page() -> void:
	wave_page = true
	_text.with_logo = true
	_mask_text.with_logo = true


## An empty message gives a show without text.
func start(message: String) -> void:
	_message = message
	_hidden_message = ""
	_dropped_by_midnight = false
	_text.settle()
	_aurora.begin(clock.call())
	_snow.begin(clock.call())
	_text_fire.clear()
	_embers.clear()
	_snow_cover.clear()
	_clear_stars()
	_rockets.clear()
	_volleys.clear()
	_gifts.clear()
	_fortunes.clear()
	_screen_rocket.clear()
	_dragon.clear()
	_impacts.clear()
	_crackles.clear()
	_lights.clear()
	_color_changes.clear()
	_launch_count = 0
	_next_heart = randi_range(4, 6)
	_next_swirl = randi_range(8, 10)
	_next_corkscrew = randi_range(6, 9)
	_next_smile = randi_range(12, 16)
	_showpieces.reset()
	_pick_opening()
	_world.reset()
	_opening = now + OPENING_PAUSE
	_next_launch = _opening
	_next_far = INF
	_minute = _current_minute()
	_midnight.begin(clock.call())
	running = true
	_text.visible = true
	_layout()
	if not wave_page:
		santa.reset()
	# After the screen has gone dark, so that the prompt does not seem to hang.
	_later(0.2, _warm_up)


## The first draw of a layer compiles its shader, which in a browser can stop the show
## for a third of a second. The dark opening pause hides that, so every layer is drawn
## once then, without anything showing.
func _warm_up() -> void:
	# A black star of no size, on screen for a few frames.
	_spawn(Kind.DUST, Vector3.ZERO, Vector3.ZERO, now - 1.0, 1.05, Color.BLACK, 0.0)
	_text_fire.warm_up()
	_embers.warm_up()
	_snow.warm_up()
	_snow_cover.warm_up()
	_aurora.warm_up()
	_dragon.warm_up()
	santa.warm_up()


## Any number may open the show: the one that is drawn becomes due at once.
func _pick_opening() -> void:
	var openings: Array[Callable] = [
		func() -> void: _next_heart = 0,
		func() -> void: _next_swirl = 0,
		func() -> void: _next_smile = 0,
		func() -> void: _next_corkscrew = 0,
	]
	for piece in _showpieces.openings():
		openings.append(_showpieces.make_due.bind(piece))
	var drawn := randi() % (openings.size() + ORDINARY_OPENINGS)
	if drawn < openings.size():
		openings[drawn].call()


func stop() -> void:
	running = false
	_text.visible = false
	_aurora.stop()
	_snow.stop()
	_text_fire.clear()
	_embers.clear()
	_snow_cover.clear()
	_gifts.clear()
	_fortunes.clear()
	_screen_rocket.clear()
	_dragon.clear()
	santa.stop()
	# The letters of the show are not needed at the prompt.
	_clear_text_caches()


## The letters fall off the screen in a random order, or the text comes back.
func toggle_text() -> void:
	if not running:
		return
	_dropped_by_midnight = false
	_text_fire.clear()
	if is_text_hidden():
		_message = _hidden_message
		_hidden_message = ""
		_text.appear()
		_layout()
	elif not _message.is_empty():
		_drop_text()


func _drop_text(wait := Callable()) -> void:
	_hidden_message = _message
	_message = ""
	# A mask that is still on its way would bring the letters back.
	_mask_request += 1
	_mask_viewport.size = Vector2i(2, 2)
	_showpieces.forget_edge()
	_text.drop_letters(wait)


## The text was lit for the countdown, and from midnight on every letter that has gone out
## falls off the screen. If it does not burn, the great burst shakes the letters off.
func drop_text_at_midnight() -> void:
	if is_text_hidden() or _message.is_empty():
		return
	_drop_text(_text_fire.seconds_until_out.bind(now) if _text_fire.is_burning() else Callable())
	_dropped_by_midnight = true


func _return_text() -> void:
	var time: float = clock.call()
	if _dropped_by_midnight and not _midnight.is_active(time) and not _midnight.is_resting(time):
		toggle_text()


func is_text_hidden() -> bool:
	return not _hidden_message.is_empty()


func toggle_aurora() -> void:
	_aurora.toggle(clock.call())


func toggle_snow() -> void:
	_snow.toggle(clock.call())


func is_snowing() -> bool:
	return _snow.is_showing()


func is_aurora_showing() -> bool:
	return _aurora.is_showing()


## Characters that no font can draw would show up as empty boxes.
func supports(character: String) -> bool:
	return character == "\n" or ThemeDB.fallback_font.has_char(character.unicode_at(0))


## `charge` (0 to 1) makes the burst larger.
func launch_at(screen_position: Vector2, charge := 0.0) -> void:
	if not _accepts_click():
		return
	if charge > 0.0:
		_launch(_under_pointer(screen_position, _pick_charged_depth()), Shape.NORMAL,
				_burst_charged.bind(charge), lerpf(3.2, 5.5, charge))
	else:
		_launch(_under_pointer(screen_position, _pick_click_depth()))
	_rockets[-1].reach = lerpf(SANTA_REACH, CHARGED_SANTA_REACH, charge)
	_rockets[-1].prey = _fortunes.under(screen_position)


## A rocket that flies along the line drawn on the screen, as fast as it was drawn,
## and bursts at its end.
func launch_along(screen_from: Vector2, screen_to: Vector2, seconds: float, charge := 0.0) -> void:
	if not _accepts_click():
		return
	var z := _pick_charged_depth() if charge > 0.0 else _pick_click_depth()
	var from := _under_pointer(screen_from, z)
	var target := _under_pointer(screen_to, z)
	# Fast and heavy like a comet, so gravity hardly bends the line.
	var duration := clampf(seconds, 0.35, 1.8)
	_fly(Kind.COMET, from, target, duration, lerpf(3.4, 6.0, charge), Shape.NORMAL,
			_burst_charged.bind(charge) if charge > 0.0 else Callable())
	_rockets[-1].reach = lerpf(SANTA_REACH, CHARGED_SANTA_REACH, charge)
	_rockets[-1].prey = _fortunes.under(screen_to)


## Whether the sky is open for clicks: not before the first rocket nor during the
## countdown to the new year or the dark moment after its program. The big rockets of
## the minute and the hour do not close it.
func is_open() -> bool:
	var time: float = clock.call()
	return running and now >= _opening and not _midnight.is_counting(time) and not _midnight.is_resting(time)


## Called on every frame while a rocket is being charged: sparks rush to the pointer
## from around it, from farther away and hotter as the charge grows.
func show_charge(screen_position: Vector2, charge: float, delta: float) -> void:
	var at := _under_pointer(screen_position, 60.0)
	var color := GOLD.lerp(Color(1.0, 0.95, 0.85), charge)
	_charge_sparks += minf(delta, 0.05) * CHARGE_SPARKS
	while _charge_sparks >= 1.0:
		_charge_sparks -= 1.0
		var angle := randf() * TAU
		var out := Vector3(cos(angle), sin(angle), 0.0) * lerpf(50.0, 130.0, charge) * randf_range(0.8, 1.2)
		var life := randf_range(0.3, 0.45)
		var v := Ballistics.velocity_to_reach(at + out, at, DRAG[Kind.EMBER], GRAVITY[Kind.EMBER], life)
		# Bright until they arrive.
		var index := _spawn(Kind.EMBER, at + out, v, now, life * 2.0, color, lerpf(1.4, 2.6, charge))
		_end[index] = life
		_write_motion(index)
		if randf() < 0.3:
			_spawn(Kind.FLASH, at, Vector3.ZERO, now, 0.28, color * 0.45, lerpf(8.0, 30.0, charge))


## A ring of sparks tells that the rocket will not get any stronger.
func show_full_charge(screen_position: Vector2) -> void:
	var at := _under_pointer(screen_position, 60.0)
	for i in 48:
		var angle := TAU * i / 48.0
		_spawn(Kind.EMBER, at, Vector3(cos(angle), sin(angle), 0.0) * 380.0, now, 0.6, Color(1.0, 0.9, 0.7), 2.4)
	_spawn(Kind.FLASH, at, Vector3.ZERO, now, 0.35, Color(1.0, 0.95, 0.85), 45.0)


## Drops presents if Santa is at this place. Returns whether he was hit.
func hit_santa(screen_position: Vector2) -> bool:
	if not is_open() or not santa.is_hit(screen_position):
		return false
	_drop_gifts()
	return true


func _drop_gifts() -> void:
	if now - _last_gifts < GIFT_PAUSE:
		return
	_last_gifts = now
	var zoom := _scale * _perspective(Gifts.DEPTH)
	_gifts.drop(_under_pointer(santa.sack_position(), Gifts.DEPTH),
			Vector3(santa.velocity.x, santa.velocity.y, 0.0) / zoom)


func _accepts_click() -> bool:
	if not is_open() or now - _last_click < 0.12 or _rockets.size() >= MAX_ROCKETS:
		return false
	_last_click = now
	return true


func _pick_click_depth() -> float:
	return randf_range(70.0, 130.0) if randf() < 0.5 else randf_range(-420.0, -200.0)


## Large shells open behind the text, which stands out against them.
func _pick_charged_depth() -> float:
	return randf_range(-280.0, -200.0)


func _to_screen(at: Vector3) -> Vector2:
	return _view * 0.5 + Vector2(at.x, at.y) * _scale * _perspective(at.z)


## Undoes the perspective, so that things appear exactly under the pointer.
func _under_pointer(screen_position: Vector2, z: float) -> Vector3:
	var world := (screen_position - _view * 0.5) / (_scale * _perspective(z))
	return Vector3(world.x, world.y, z)


func _process(delta: float) -> void:
	# A background tab must not come back as one giant step.
	now += minf(delta, 0.05)
	if running:
		_midnight.advance(clock.call())
		_return_text()
		_check_minute()
		_update_volleys()
	if running and now >= _next_launch and _rockets.size() < MAX_ROCKETS and not _is_quiet():
		var pace := _midnight.pace(clock.call())
		if _is_finale_near():
			# Only ordinary rockets around the big one, which would hide the figures.
			_next_launch = now + _launch_ordinary()
		elif _launch_count >= _next_heart:
			_next_heart = _launch_count + randi_range(9, 14)
			_launch(_pick_heart_target(), Shape.HEART)
			# Leave the sky to the heart for a moment.
			_next_launch = now + 2.8
		elif _launch_count >= _next_swirl:
			_next_swirl = _launch_count + randi_range(10, 15)
			_launch(_pick_heart_target(), Shape.SWIRL)
			_next_launch = now + 3.8
		elif _launch_count >= _next_smile:
			_next_smile = _launch_count + randi_range(14, 20)
			_launch(_pick_heart_target(), Shape.SMILE)
			_next_launch = now + 2.8
		elif _launch_count >= _next_corkscrew:
			_next_corkscrew = _launch_count + randi_range(12, 17)
			_corkscrew.launch_next()
			_next_launch = now + 2.4
		else:
			# The turn of the year has a program of its own.
			var seconds_left := -1.0 if _midnight.is_active(clock.call()) else QUIET_FROM_SECOND - fposmod(clock.call(), 60.0)
			# The year rockets need a calm sky too.
			seconds_left = minf(seconds_left, _midnight.until_repeat(clock.call()))
			var pause := _world.launch_due(_launch_count, seconds_left)
			if pause == 0.0:
				pause = _showpieces.launch_due(_launch_count, seconds_left)
			if pause == 0.0:
				pause = _launch_ordinary()
			_next_launch = now + pause
		# Whatever opened the show, it has begun.
		_launch_count = maxi(_launch_count, 1)
		# Busier around the turn of the year.
		_next_launch = now + (_next_launch - now) * pace
	if running and now >= _next_far:
		_next_far = INF
		_launch_far()
	_update_rockets()
	_gifts.advance()
	_fortunes.advance()
	_screen_rocket.advance(minf(delta, 0.05))
	_dragon.advance(minf(delta, 0.05))
	_update_impacts()
	_update_crackles()
	_update_color_changes()
	_pools.trim(now)
	_aurora.gives_way = _midnight.is_active(clock.call())
	_sky_material.set_shader_parameter("aurora_on", running and _aurora.advance(clock.call()))
	if running:
		_snow.advance(clock.call())
		_text.advance(minf(delta, 0.05))
		_snow_cover.advance(minf(delta, 0.05), _snow.strength)
		_text_fire.advance(minf(delta, 0.05), now)
		_embers.advance(minf(delta, 0.05), now)
	_update_lights()
	santa.advance(minf(delta, 0.05))
	_back_material.set_shader_parameter("now", now)
	_front_material.set_shader_parameter("now", now)


# --- The minute ----------------------------------------------------------------

func _current_minute() -> int:
	return floori(clock.call() / 60.0)


func _is_quiet() -> bool:
	if _midnight.is_resting(clock.call()):
		return true
	if _midnight.is_active(clock.call()):
		return _midnight.is_counting(clock.call())
	# A show that starts in the quiet part still gets its opening rocket.
	return _launch_count > 0 and fposmod(clock.call(), 60.0) >= QUIET_FROM_SECOND and _is_last_minute_of_hour()


func _is_last_minute_of_hour() -> bool:
	return _is_full_hour((_current_minute() + 1) * 60.0)


## Whether the big rocket of the minute is in the sky, or its stars are.
func _is_finale_near() -> bool:
	if _launch_count == 0 or _midnight.is_active(clock.call()):
		return false
	var second := fposmod(clock.call(), 60.0)
	return second >= 60.0 - COMET_SECONDS or second < FINALE_SECONDS


func _check_minute() -> void:
	var minute := _current_minute()
	# The turn of the year has a program of its own.
	if now < _opening or _midnight.is_active(clock.call()) or _midnight.is_resting(clock.call()):
		_minute = minute
		return
	var remaining := 60.0 - fposmod(clock.call(), 60.0)
	# With less than two seconds left it would have to rush; then only the burst.
	if remaining <= COMET_SECONDS and remaining > 2.0 and _comet_minute != minute:
		_comet_minute = minute
		_launch_comet(remaining)
		if _is_full_hour(clock.call() + remaining):
			_launch_comet(remaining, -1.0)
			_launch_comet(remaining, 1.0)
	if minute == _minute:
		return
	_minute = minute
	_follow_time_zone()
	# A tab that was asleep over the strike must not fire late.
	if fposmod(clock.call(), 60.0) < 1.0:
		if _is_full_hour(clock.call()):
			_burst_hour()
		else:
			# The ordinary rockets go on around it.
			_burst_finale()
			# In some countries the year changes at half past or a quarter to.
			var place := WorldYear.place_at(clock.call(), time_zone)
			if place:
				_world.celebrate(place)
				_next_launch = now + PAUSE_AFTER_HOUR
		if Salvo.is_due(clock.call() + time_zone):
			# After the show of the minute has faded.
			_later(maxf(_next_launch - now, FINALE_SECONDS), func() -> void:
				_salvo.launch()
				_next_launch = now + Salvo.SECONDS)


static func _system_time_zone() -> float:
	return Time.get_time_zone_from_system().bias * 60.0


## Summer time may begin or end while the show is open.
func _follow_time_zone() -> void:
	if clock != Callable(Time, "get_unix_time_from_system") or _midnight.is_previewing():
		return
	var current := _system_time_zone()
	if current != time_zone:
		time_zone = current
		_midnight.begin(clock.call())


func _is_full_hour(time: float) -> bool:
	return posmod(floori((time + time_zone) / 60.0 + 0.01), 60) == 0


## For testing: the display of the full hour, right now.
func preview_hour() -> void:
	if not running or not _volleys.is_empty():
		return
	for side: float in [0.0, -1.0, 1.0]:
		_launch_comet(COMET_SECONDS, side)
	_next_launch = now + COMET_SECONDS + PAUSE_AFTER_HOUR
	_later(COMET_SECONDS, _burst_hour)


## The year that is celebrated now: the one that begins next, or from the new year to the
## summer the one that began last.
func celebrated_year() -> int:
	return Midnight.nearest_year(clock.call() + time_zone)


## The year whose beginning toggle_new_year shows: the next one once the program is over.
func year_to_simulate() -> int:
	return celebrated_year() + (1 if _midnight.can_replay(clock.call()) else 0)


## Whether the new year has come and its program is over.
func can_replay_midnight() -> bool:
	return running and _midnight.can_replay(clock.call())


## Seconds left of the program of the new year, 0 when it is not running.
func midnight_seconds_left() -> float:
	return _midnight.seconds_left(clock.call()) if running else 0.0


## Whether the turn of the year is being played once more.
func is_replaying_midnight() -> bool:
	return running and _midnight.is_previewing()


## For testing: starts the show again as if the next new year had already come, or back in the
## present. The clock moves by whole days, so the time of day stays the same.
func toggle_new_year() -> void:
	if not running:
		return
	if is_new_year_simulated():
		clock = _real_clock
		_real_clock = Callable()
	else:
		var real := clock
		var shift := Midnight.days_until_over(real.call(), time_zone, year_to_simulate()) * 86400.0
		_real_clock = real
		clock = func() -> float: return real.call() + shift
	stop()
	start(_hidden_message if is_text_hidden() else _message)


func is_new_year_simulated() -> bool:
	return _real_clock.is_valid()


## The last seconds of the year and the finale, right now.
func preview_midnight() -> void:
	if running:
		_volleys.clear()
		_midnight.preview(clock.call())


## For testing: the hearts and smiles in the program, right now.
func preview_hearts() -> void:
	if running:
		_volleys.clear()
		_midnight.preview(clock.call(), Midnight.HEARTS_AT - 0.5)


## For testing: the heart and the arrow in the program, right now.
func preview_pierced_heart() -> void:
	if running:
		_volleys.clear()
		_midnight.preview(clock.call(), Midnight.PIERCED_HEART_AT - 0.5)


## For testing: the waves of rainbow shells in the program, right now.
func preview_rainbow_waves() -> void:
	if running:
		_volleys.clear()
		_midnight.preview(clock.call(), Midnight.RAINBOWS_AT - 0.5)


## For testing: the barrage that ends the program of the new year, right now.
func preview_barrage() -> void:
	if running:
		_volleys.clear()
		_midnight.preview(clock.call(), Midnight.BARRAGE_FROM)


## For testing: the last seconds of the barrage and the rainbows after it, right now.
func preview_rainbows() -> void:
	if running:
		_volleys.clear()
		_midnight.preview(clock.call(), Midnight.BARRAGE_END - 5.0)


## For testing: the fortunes that float down after the barrage, right now.
func preview_fortunes() -> void:
	if running:
		_volleys.clear()
		_midnight.preview(clock.call(), Midnight.FORTUNES_FROM - 0.5)


## For testing: the four rockets that write the new year, right now.
func preview_year_rockets() -> void:
	if running:
		_volleys.clear()
		_midnight.preview(clock.call(), Midnight.YEAR_ROCKETS_FROM - 0.5)


## For testing: the next place where the year changes, right now.
func preview_world() -> void:
	if running and _rockets.size() < MAX_ROCKETS:
		_world.launch_next()
		_next_launch = now + WorldYear.PAUSE


## For testing: the salvo of every twelfth minute, right now.
func preview_salvo() -> void:
	if not running or not _volleys.is_empty():
		return
	_salvo.launch()
	_next_launch = now + Salvo.SECONDS


## For testing: the next formation of corkscrew rockets, right now.
func preview_corkscrew() -> void:
	if running and _rockets.size() < MAX_ROCKETS:
		_corkscrew.launch_next()


## For testing: a smiling face, right now.
func preview_smile() -> void:
	if running and _rockets.size() < MAX_ROCKETS:
		_launch(_pick_heart_target(), Shape.SMILE)


## For testing: a rocket with this special shell, right now.
func preview_shell(type: Shells.Type) -> void:
	if running and _rockets.size() < MAX_ROCKETS:
		_launch(_pick_heart_target(), Shape.NORMAL, func(at: Vector3) -> void: _shells.burst(type, at))


## For testing: the next of the shells that change colour, right now.
func preview_color_changer() -> void:
	if running and _rockets.size() < MAX_ROCKETS:
		preview_shell(Shells.COLOR_CHANGERS[_next_color_changer])
		_next_color_changer = (_next_color_changer + 1) % Shells.COLOR_CHANGERS.size()


## For testing: any of the rare pieces, right now.
func preview_showpiece(piece: Showpieces.Piece) -> void:
	if running and _rockets.size() < MAX_ROCKETS:
		_showpieces.launch(piece)


## For testing: Santa takes off right now.
func preview_santa() -> void:
	if running:
		santa.fly_now()


func _later(delay: float, action: Callable) -> void:
	_volleys.append({time = now + delay, action = action})


func _update_volleys() -> void:
	for i in range(_volleys.size() - 1, -1, -1):
		if now >= _volleys[i].time:
			var action: Callable = _volleys[i].action
			_volleys.remove_at(i)
			action.call()


## The rocket of the minute: larger, slower and brighter than the others, with two
## strands of glitter winding around its path. At the full hour two more come from
## the lower corners (`side` -1 and 1) and meet it.
func _launch_comet(duration: float, side := 0.0) -> void:
	var target := FINALE_POSITION
	var from := Vector3(
			target.x + side * _view.x / _scale * 0.5,
			_view.y / _scale * 0.5 / _perspective(target.z) + 30.0, target.z)
	var k := DRAG[Kind.COMET]
	var g := GRAVITY[Kind.COMET]
	var v := Ballistics.velocity_to_reach(from, target, k, g, duration)
	# A longer lifetime than the flight keeps it bright until it bursts.
	var index := _spawn(Kind.COMET, from, v, now, duration * 3.0, Color(1.0, 0.86, 0.6), 6.5)
	_end[index] = duration
	_write_motion(index)

	var steps := int(duration * 75.0)
	var smoking := randf() < SMOKE_SHARE
	for i in steps:
		var t := duration * i / steps
		var at := Ballistics.position(from, v, k, g, t)
		var drag_along := Ballistics.velocity(v, k, g, t) * 0.08
		if smoking and i % 3 == 1:
			_smoke(at, Ballistics.velocity(v, k, g, t), now + t, 1.6)
		for strand in 2:
			var angle := t * 9.0 + PI * strand
			var out := Vector3(cos(angle), 0.0, sin(angle))
			_spawn(Kind.DUST, at + out * 13.0, drag_along + out * 16.0, now + t, randf_range(1.3, 2.4),
					GOLD if strand == 0 else Color(1.0, 0.95, 0.85), randf_range(1.3, 2.1))
		if i % 3 == 0:
			_spawn(Kind.EMBER, at, drag_along + _random_direction() * randf_range(20.0, 70.0),
					now + t, randf_range(0.5, 1.2), GOLD, randf_range(1.2, 2.0))
	if side == 0.0:
		comet_launched.emit()


## One enormous shell in several layers. It opens just behind the text, and its
## front layer breaks on the letters. All its stars turn into one new colour.
func _burst_finale() -> void:
	var half := _view / _scale * 0.5
	var radius := clampf(minf(half.x, half.y) * 1.35, 480.0, 680.0)
	var at := FINALE_POSITION
	var turn := _pick_turn_color()
	var colors := PALETTE.filter(func(color: Color) -> bool: return _differs(color, turn))
	colors.shuffle()
	var stars := PackedInt32Array()
	for i in 260:
		stars.append(_star(Kind.DRIFT, at, _sphere_direction(i, 260) * radius * DRAG[Kind.DRIFT] * randf_range(0.93, 1.05),
				7.0, GOLD, 1.4))
	for i in 200:
		stars.append(_star(Kind.CHRYSANTHEMUM, at, _sphere_direction(i, 200) * radius * 0.78 * DRAG[Kind.CHRYSANTHEMUM],
				3.2, colors[0], 1.5))
	for i in 110:
		stars.append(_star(Kind.CRACKLE, at, _sphere_direction(i, 110) * radius * 0.5 * DRAG[Kind.CRACKLE],
				2.4, Color(1.0, 0.95, 0.85), 1.5))
	for i in 140:
		stars.append(_star(Kind.PEONY, Vector3(at.x, at.y, 110.0), _sphere_direction(i, 140) * radius * 0.7 * DRAG[Kind.PEONY],
				2.6, colors[1], 1.3))
	_burst_smoke(at, radius, 0.3)
	_flash(at, GOLD, GOLD.lerp(colors[0], 0.3), 2.4, 1.9, 1.7)
	_spawn(Kind.FLASH, at, Vector3.ZERO, now, 0.7, Color(1.0, 0.95, 0.85), 130.0)
	_change_color(stars, turn)
	minute_struck.emit()


## The full hour: a shell that fills the sky, a ring of shells in the colours of the
## rainbow around it, and at the end a clock face that shows the hour. If the year
## changes somewhere in the world, that place is celebrated instead.
func _burst_hour() -> void:
	var stars := _burst_giant()
	_next_launch = now + PAUSE_AFTER_HOUR
	var place := WorldYear.place_at(clock.call(), time_zone)
	if place:
		_world.celebrate(place, stars)
		return
	_change_color(stars, _pick_turn_color())
	var half := _view / _scale * 0.5
	const SHELLS := 8
	for i in SHELLS:
		var angle := TAU * i / SHELLS - PI * 0.5
		var spot := Vector3(cos(angle) * half.x * 0.72, sin(angle) * half.y * 0.62 - 40.0, -260.0 if i % 2 == 0 else 90.0)
		_later(1.1 + 0.24 * i, _burst_hour_shell.bind(spot, Color.from_hsv(float(i) / SHELLS, 0.85, 1.0)))
	_later(4.0, _burst_clock)


## The shell that fills the sky.
func _burst_giant() -> PackedInt32Array:
	var half := _view / _scale * 0.5
	var at := FINALE_POSITION
	var radius := clampf(half.length() * 0.95, 620.0, 1000.0)
	var stars := PackedInt32Array()
	for i in 380:
		stars.append(_star(Kind.DRIFT, at, _sphere_direction(i, 380) * radius * DRAG[Kind.DRIFT] * randf_range(0.93, 1.05),
				7.5, GOLD, 1.6))
	for i in 300:
		var direction := _sphere_direction(i, 300)
		var hue := fposmod(Vector2(direction.x, direction.y).angle() / TAU, 1.0)
		stars.append(_star(Kind.CHRYSANTHEMUM, at, direction * radius * 0.72 * DRAG[Kind.CHRYSANTHEMUM],
				3.6, Color.from_hsv(hue, 0.8, 1.0), 1.7))
	for i in 150:
		stars.append(_star(Kind.CRACKLE, at, _sphere_direction(i, 150) * radius * 0.42 * DRAG[Kind.CRACKLE],
				2.6, Color(1.0, 0.95, 0.85), 1.6))
	for i in 170:
		stars.append(_star(Kind.PEONY, Vector3(at.x, at.y, 110.0), _sphere_direction(i, 170) * radius * 0.55 * DRAG[Kind.PEONY],
				2.8, Color.from_hsv(randf(), 0.7, 1.0), 1.4))
	_burst_smoke(at, radius, 0.3)
	_flash(at, GOLD, GOLD, 3.2, 2.1, 2.2)
	_spawn(Kind.FLASH, at, Vector3.ZERO, now, 0.9, Color(1.0, 0.95, 0.85), 190.0)
	minute_struck.emit()
	return stars


## A random colour for the stars of the big shell to turn into: never the same twice
## in a row, and easy to tell apart from the gold and white of its layers.
func _pick_turn_color() -> Color:
	var choices := PALETTE.filter(func(color: Color) -> bool:
		return color != _last_turn and _differs(color, GOLD) and _differs(color, Color.WHITE))
	_last_turn = choices.pick_random()
	return _last_turn


func _differs(a: Color, b: Color) -> bool:
	return Vector3(a.r, a.g, a.b).distance_to(Vector3(b.r, b.g, b.b)) > 0.4


func _change_color(stars: PackedInt32Array, color: Color) -> void:
	for index in stars:
		_color_changes.append({time = now + randf_range(TURN_FROM, TURN_TO), index = index, birth = now, color = color})


func _update_color_changes() -> void:
	for i in range(_color_changes.size() - 1, -1, -1):
		var event := _color_changes[i]
		if now < event.time:
			continue
		_color_changes[i] = _color_changes[-1]
		_color_changes.pop_back()
		var index: int = event.index
		# The slot may already belong to another star.
		if _birth[index] != event.birth:
			continue
		var color: Color = event.color
		_color[index] = color
		_pools.set_color(index, Color(color, _pools.get_color(index).a))


func _burst_hour_shell(at: Vector3, color: Color) -> void:
	for i in 100:
		var core := i % 4 == 0
		_star(Kind.PEONY, at, _sphere_direction(i, 100) * 260.0 * DRAG[Kind.PEONY] * (0.45 if core else 1.0),
				2.2, Color.WHITE if core else color, 1.2)
	_flash(at, color, color, 1.2)
	shell_burst.emit(0.9, 1.0 - at.z / 600.0)


## The dial hangs just in front of the text, so the letters do not hide its hands.
func _burst_clock() -> void:
	var half := _view / _scale * 0.5
	var radius := minf(half.x, half.y) * 0.8
	var at := Vector3(0.0, -150.0, 50.0)
	var hour := posmod(roundi((clock.call() + time_zone) / 3600.0), 12)
	var put := func(angle: float, distance: float, color: Color, size: float) -> void:
		var v := Vector3(sin(angle), -cos(angle), 0.0) * radius * distance * DRAG[Kind.CRACKLE]
		_star(Kind.CRACKLE, at, v, 4.4, color, size)
	for i in 96:
		put.call(TAU * i / 96.0, 1.0, GOLD, 1.3)
	for i in 12:
		for j in (4 if i % 3 == 0 else 2):
			put.call(TAU * i / 12.0, 0.92 - 0.05 * j, Color(1.0, 0.95, 0.85), 1.5)
	for i in range(1, 15):
		put.call(0.0, 0.72 * i / 14.0, Color(0.45, 0.8, 1.0), 1.6)
	for i in range(1, 11):
		put.call(TAU * hour / 12.0, 0.46 * i / 10.0, Color(1.0, 0.3, 0.25), 2.0)
	put.call(0.0, 0.0, Color.WHITE, 2.2)
	_flash(at, GOLD, GOLD, 2.0, 1.2, 1.4)
	shell_burst.emit(1.0, 1.0)


# --- Launching -----------------------------------------------------------------

## Returns the pause after it.
func _launch_ordinary() -> float:
	_launch(_pick_target())
	if _launch_count > 1 and randf() < FAR_EXTRA_SHARE:
		_next_far = now + randf_range(0.2, 0.9)
	return 0.35 if randf() < 0.18 else randf_range(1.1, 2.3)


func _pick_target() -> Vector3:
	var half := _view / _scale * 0.5
	# Without a text the shells spread over the area it could have filled.
	var text_half := half * Vector2(0.86, 0.56) if _message.is_empty() else _text.bounds.size / _scale * 0.5
	_launch_count += 1
	# The first shell opens in the middle.
	if _launch_count == 1:
		return Vector3(0.0, -40.0, -300.0)
	if randf() < HIGH_SHARE:
		return _pick_high_target()
	if randf() < 0.3:
		return _pick_far_target()
	if _launch_count % 2 == 0:
		return Vector3(
				randf_range(-text_half.x, text_half.x) * 0.9,
				randf_range(-text_half.y, text_half.y) * 0.9 - 30.0,
				randf_range(70.0, 130.0))
	return Vector3(
			randf_range(-half.x, half.x) * 0.85,
			randf_range(-half.y * 0.75, half.y * 0.2),
			randf_range(-480.0, -200.0))


## High up: picked in screen space, so that the depth does not bring it down.
func _pick_high_target() -> Vector3:
	var half := _view / _scale * 0.5
	var z := randf_range(-700.0, -200.0)
	return Vector3(
			randf_range(-half.x, half.x) * 0.85 / _perspective(z),
			randf_range(-half.y * 0.88, -half.y * 0.66) / _perspective(z),
			z)


## Far away: picked in screen space, because the view is wider out there.
func _pick_far_target() -> Vector3:
	var half := _view / _scale * 0.5
	var z := randf_range(-3200.0, -1400.0)
	return Vector3(
			randf_range(-half.x, half.x) * 0.92 / _perspective(z),
			randf_range(-half.y * 0.7, half.y * 0.35) / _perspective(z),
			z)


## An extra rocket in the distance. It does not count as a step of the program.
func _launch_far() -> void:
	if _rockets.size() < MAX_ROCKETS and not _is_quiet():
		_launch(_pick_far_target())


## Hearts and spirals open behind the text, near enough to the middle to stay on screen.
func _pick_heart_target() -> Vector3:
	var half := _view / _scale * 0.5
	return Vector3(
			randf_range(-1.0, 1.0) * maxf(half.x - 330.0, 0.0) * 0.7,
			randf_range(-half.y * 0.35, 0.0),
			randf_range(-320.0, -220.0))


## `burst` replaces the usual burst when given; it gets the position.
func _launch(target: Vector3, shape := Shape.NORMAL, burst := Callable(), size := 2.6) -> void:
	var duration := randf_range(1.7, 2.3)
	var bottom := _view.y / _scale * 0.5 / _perspective(target.z) + 30.0
	var from := Vector3(target.x + randf_range(-130.0, 130.0), bottom, target.z)
	_fly(Kind.ROCKET, from, target, duration, size, shape, burst)


func _fly(kind: Kind, from: Vector3, target: Vector3, duration: float, size: float, shape: Shape,
		burst := Callable()) -> void:
	var k := DRAG[kind]
	var g := GRAVITY[kind]
	var v := Ballistics.velocity_to_reach(from, target, k, g, duration)
	# A comet has a longer lifetime than its flight, which keeps it bright to the end.
	var life := duration * 3.0 if kind == Kind.COMET else duration
	var index := _spawn(kind, from, v, now, life, Color(1.0, 0.75, 0.45) * 0.8, size)
	_end[index] = duration
	_write_motion(index)

	var puffs := int(duration * SMOKE_PER_SECOND) if randf() < SMOKE_SHARE else 0
	for i in puffs:
		# Closer together at first, when the rocket is at its fastest.
		var t := duration * pow((i + randf()) / puffs, 1.4)
		_smoke(Ballistics.position(from, v, k, g, t), Ballistics.velocity(v, k, g, t), now + t)

	# The exhaust is known in advance, so its sparks get birth times in the future.
	var sparks := int(duration * 32.0)
	for i in sparks:
		var t := duration * (i + randf()) / sparks
		var spark_velocity := Ballistics.velocity(v, k, g, t) * 0.12 + _random_direction() * randf_range(10.0, 45.0)
		_spawn(Kind.EMBER, Ballistics.position(from, v, k, g, t), spark_velocity,
				now + t, randf_range(0.25, 0.7), GOLD * randf_range(0.4, 0.8), randf_range(0.9, 1.5))
	# Only a drawn rocket is still fast when it bursts; the others open at the top.
	var carry := Vector3.ZERO
	if kind == Kind.COMET:
		var speed := Ballistics.velocity(v, k, g, duration)
		carry = speed.normalized() * MAX_CARRY * (1.0 - exp(-speed.length() / 1800.0))
	_rockets.append({time = now + duration, position = target, shape = shape, burst = burst, carry = carry})
	rocket_launched.emit(Flight.DRAWN if kind == Kind.COMET else Flight.RISE, duration, 1.0 - target.z / 600.0)


## One puff of the smoke trail. It shows only in the light of the bursts and of the
## rocket itself, and spreads and drifts away with the wind.
func _smoke(at: Vector3, rocket_velocity: Vector3, birth: float, size := 1.0) -> void:
	var v := rocket_velocity * 0.05 + _random_direction() * randf_range(4.0, 16.0)
	v.z = 0.0
	_spawn(Kind.SMOKE, at, v, birth, randf_range(4.5, 8.0), Color.WHITE * randf_range(0.7, 1.0), randf_range(2.6, 3.8) * size)


## Stardust left behind by the sleigh, just behind the text plane.
func _drop_dust(at: Vector2, flight_velocity: Vector2) -> void:
	var z := -20.0
	var zoom := _scale * _perspective(z)
	var world := (at - _view * 0.5) / zoom
	var drift := flight_velocity / zoom * 0.25 + Vector2(randf_range(-12.0, 12.0), randf_range(-14.0, 8.0))
	_spawn(Kind.DUST, Vector3(world.x, world.y, z), Vector3(drift.x, drift.y, 0.0), now,
			randf_range(0.8, 2.4), GOLD.lerp(Color.WHITE, randf_range(0.0, 0.7)) * 0.9, randf_range(0.5, 1.0))


func _update_rockets() -> void:
	for i in range(_rockets.size() - 1, -1, -1):
		if now >= _rockets[i].time:
			var target: Vector3 = _rockets[i].position
			var shape: Shape = _rockets[i].shape
			var burst: Callable = _rockets[i].burst
			_carry = _rockets[i].carry
			# Only the rockets of the viewer have a reach.
			var reach: float = _rockets[i].get("reach", 0.0) * _scale
			if santa.flying and _to_screen(target).distance_to(santa.position) < reach:
				_drop_gifts()
			if reach > 0.0:
				_fortunes.hit(_to_screen(target), reach, _rockets[i].prey)
			_rockets.remove_at(i)
			if burst.is_valid():
				burst.call(target)
				_carry = Vector3.ZERO
				continue
			match shape:
				Shape.HEART:
					_burst_heart(target)
				Shape.SWIRL:
					_burst_swirl(target)
				Shape.SMILE:
					_burst_smile(target)
				_:
					_burst(target)
			_carry = Vector3.ZERO


# --- Bursts --------------------------------------------------------------------

func _burst(at: Vector3) -> void:
	if randf() < SPECIAL_SHARE:
		_shells.burst_next(at)
		return
	var in_front := at.z > 0.0
	var color: Color = PALETTE.pick_random()
	var second := color
	if randf() < 0.45:
		second = PALETTE.pick_random()
	if at.z < FAR_Z:
		# The air dims distant shells.
		color *= 0.75
		second *= 0.75
	var kind: Kind = [Kind.PEONY, Kind.PEONY, Kind.CHRYSANTHEMUM, Kind.CHRYSANTHEMUM, Kind.WILLOW, Kind.CRACKLE].pick_random()
	var count := 170
	var radius := randf_range(320.0, 440.0)
	var life := 1.9
	match kind:
		Kind.CHRYSANTHEMUM:
			life = 2.3
		Kind.WILLOW:
			count = 130
			life = 3.3
			color = GOLD
			second = GOLD
		Kind.CRACKLE:
			life = 1.7
	if in_front:
		radius *= 0.85
	var speed := radius * DRAG[kind]
	# In some shells a part of the stars, or all of them, burn long and sink slowly.
	var drifting: float = [0.0, 0.0, 0.0, 0.35, 0.35, 1.0].pick_random()

	if kind == Kind.PEONY and randf() < 0.35:
		# A ring with a small core.
		var ring := Basis(_random_direction(), randf() * TAU)
		for i in 70:
			var angle := TAU * i / 70.0
			_star(kind, at, ring * Vector3(cos(angle), sin(angle), 0.0) * speed * randf_range(0.98, 1.02), life, color)
		for i in 70:
			_star(kind, at, _sphere_direction(i, 70) * speed * 0.45 * randf_range(0.9, 1.1), life * 0.9, second)
	else:
		for i in count:
			var inner := i % 3 == 0
			var spread := randf_range(0.93, 1.05) * (0.6 if inner else 1.0)
			var direction := _sphere_direction(i, count)
			var star_color := second if inner else color
			if randf() < drifting:
				_star(Kind.DRIFT, at, direction * radius * DRAG[Kind.DRIFT] * spread, 7.0, star_color, 1.1)
			else:
				_star(kind, at, direction * speed * spread, life, star_color)

	_burst_smoke(at, radius)
	_flash(at, color, color.lerp(second, 0.35), life * 0.5)
	shell_burst.emit(clampf(radius / 440.0, 0.5, 1.0), 1.0 - at.z / 600.0)


## The shell of a charged rocket. It grows with the charge from the size of a large
## ordinary shell almost to that of the minute, and gets more layers on the way.
func _burst_charged(at: Vector3, charge: float) -> void:
	var half := _view / _scale * 0.5
	var radius := lerpf(440.0, clampf(minf(half.x, half.y) * 1.4, 560.0, 700.0), charge)
	var colors := PALETTE.duplicate()
	colors.shuffle()
	var kind: Kind = [Kind.PEONY, Kind.CHRYSANTHEMUM, Kind.WILLOW].pick_random()
	var outer: Color = GOLD if kind == Kind.WILLOW else colors[0]
	var life := lerpf(2.2, 3.2, charge)
	var size := lerpf(1.05, 1.5, charge)
	var count := int(lerpf(150.0, 240.0, charge))
	for i in count:
		_star(kind, at, _sphere_direction(i, count) * radius * DRAG[kind] * randf_range(0.93, 1.05), life, outer, size)
	var middle := int(lerpf(60.0, 130.0, charge))
	for i in middle:
		_star(Kind.PEONY, at, _sphere_direction(i, middle) * radius * 0.62 * DRAG[Kind.PEONY], life * 0.85, colors[1], size)
	if charge > 0.5:
		var core := int(charge * 80.0)
		for i in core:
			_star(Kind.CRACKLE, at, _sphere_direction(i, core) * radius * 0.35 * DRAG[Kind.CRACKLE],
					life * 0.75, Color(1.0, 0.95, 0.85), size)
	_burst_smoke(at, radius, lerpf(1.0, 0.4, charge))
	_flash(at, outer, outer.lerp(colors[1], 0.3), life * 0.55, lerpf(1.0, 1.7, charge), lerpf(1.0, 1.5, charge),
			lerpf(1.1, 2.3, charge))
	shell_burst.emit(lerpf(1.0, 1.6, charge), 1.0 - at.z / 600.0)


## Every star has the same drag, so a flat heart of start velocities keeps its
## shape as it grows and falls.
## The colour and the size are drawn when they are not given; `power` is how strongly it
## lights the sky and sounds.
func _burst_heart(at: Vector3, color := Color.TRANSPARENT, size := 0.0, power := 1.0) -> void:
	var outline := heart_outline()
	if color == Color.TRANSPARENT:
		color = [Color(1.0, 0.12, 0.2), Color(1.0, 0.22, 0.5)].pick_random()
	if size == 0.0:
		size = randf_range(0.5, 1.25)
	var speed := 330.0 * size * DRAG[Kind.FIGURE]
	# Mostly upright; now and then clearly tilted and turned sideways.
	var pose := Basis(Vector3.BACK, randf_range(-0.2, 0.2))
	if randf() < 0.6:
		pose = Basis(Vector3.UP, randf_range(-0.85, 0.85)) * Basis(Vector3.BACK, randf_range(-0.7, 0.7))
	for ring: Vector2 in [Vector2(1.0, 100.0), Vector2(0.62, 60.0)]:
		var count := int(ring.y * lerpf(0.55, 1.0, minf(size, 1.0)))
		for i in count:
			# Sampling by length spaces the stars evenly along the outline.
			var point := outline.sample_baked(outline.get_baked_length() * i / count)
			var v := pose * Vector3(point.x, point.y, 0.0) * speed * ring.x * randf_range(0.985, 1.015)
			_figure_star(at, v, 3.3, color, lerpf(1.0, 1.5, minf(size, 1.0)))
	_flash(at, color, color, 1.2, power)
	shell_burst.emit(power, 1.0 - at.z / 600.0)


## About one unit from the middle to each side.
static func heart_outline() -> Curve2D:
	var outline := Curve2D.new()
	for i in 121:
		var a := TAU * i / 120.0
		outline.add_point(Vector2(
				16.0 * pow(sin(a), 3.0),
				-(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) - 2.5) / 16.0)
	return outline


## A smiling face: a round outline, two eyes and a smile. Like the heart, all stars
## share one drag, so the face keeps its shape as it grows. See _burst_heart.
func _burst_smile(at: Vector3, face := Color.TRANSPARENT, size := 0.0, power := 1.0) -> void:
	if face == Color.TRANSPARENT:
		face = [Color(1.0, 0.85, 0.2), Color(1.0, 0.7, 0.15), Color(0.4, 0.9, 1.0)].pick_random()
	if size == 0.0:
		size = randf_range(0.6, 1.2)
	var features := face.lerp(Color.WHITE, 0.45)
	var speed := 330.0 * size * DRAG[Kind.FIGURE]
	var fill := lerpf(0.55, 1.0, minf(size, 1.0))
	# Upright, at most a little tilted or turned: a face on its side is hard to read.
	var pose := Basis(Vector3.UP, randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, randf_range(-0.25, 0.25))
	var points: Array[Vector2] = []
	var colors: Array[Color] = []
	var outline := int(90 * fill)
	for i in outline:
		var a := TAU * i / outline
		points.append(Vector2(cos(a), sin(a)))
		colors.append(face)
	# Screen y points down, so the smile is the lower part of a circle.
	var smile := int(34 * fill)
	for i in smile:
		var a := lerpf(0.18, 0.82, float(i) / (smile - 1)) * PI
		points.append(Vector2(cos(a), sin(a)) * 0.6 + Vector2(0.0, 0.02))
		colors.append(features)
	for eye: float in [-0.33, 0.33]:
		points.append(Vector2(eye, -0.3))
		colors.append(features)
		for i in 6:
			var a := TAU * i / 6.0
			points.append(Vector2(eye, -0.3) + Vector2(cos(a), sin(a) * 1.4) * 0.07)
			colors.append(features)
	for i in points.size():
		var v := pose * Vector3(points[i].x, points[i].y, 0.0) * speed * randf_range(0.985, 1.015)
		_figure_star(at, v, 3.3, colors[i], lerpf(1.0, 1.5, minf(size, 1.0)))
	_flash(at, face, face, 1.2, power)
	shell_burst.emit(power, 1.0 - at.z / 600.0)


## A spinning shell. The canister turns fast and throws sparks out of its nozzles for
## a moment. Every spark flies straight on, but each one leaves in a slightly different
## direction than the one before, and that draws the arms of the spiral.
func _burst_swirl(at: Vector3) -> void:
	const ARMS := 6
	const SECONDS := 1.1
	var colors: Array[PackedColorArray] = [
		[Color(0.8, 0.3, 1.0), Color(1.0, 0.62, 0.25)],
		[Color(0.1, 0.95, 0.75), Color(0.85, 0.95, 0.35)],
		[Color(0.35, 0.4, 1.0), Color(0.2, 0.8, 1.0)],
	]
	var k := DRAG[Kind.SWIRL]
	var g := GRAVITY[Kind.SWIRL]
	var turn := randf_range(3.0, 4.0) * (1.0 if randf() < 0.5 else -1.0)
	var speed := minf(_view.x / _scale * 0.55, 440.0) * randf_range(0.85, 1.1) * k
	var start := randf() * TAU
	# The axis points roughly at the viewer; the tilt keeps the disc behind the text.
	var tilt := Basis(Vector3.RIGHT.rotated(Vector3.BACK, randf() * TAU), randf_range(0.1, 0.45))
	# `moment` runs from the first spark (0) to the last (1).
	var throw := func(kind: Kind, arm: int, moment: float, scatter: float, life: float, color: Color, size: float) -> void:
		var t := moment * SECONDS
		var angle := start + TAU * arm / ARMS + turn * moment
		var out := Vector3(cos(angle), sin(angle), 0.0)
		# The pressure drops, so later sparks are slower. The rim adds some sideways speed.
		var v := out * lerpf(1.0, 0.22, moment) + Vector3(-out.y, out.x, 0.0) * 0.08 * signf(turn)
		v = tilt * v * speed + _random_direction() * speed * scatter
		_spawn(kind, Ballistics.position(at, Vector3.ZERO, k, g, t), v, now + t, life, color, size)
	for arm in ARMS:
		var pair := colors[arm % colors.size()]
		for i in 52:
			var moment := i / 51.0
			throw.call(Kind.SWIRL, arm, moment, 0.004, randf_range(2.9, 3.5) - moment * 0.7,
					pair[0].lerp(pair[1], moment), 7.0 if i == 0 else 3.6)
		for i in 110:
			var moment := randf()
			throw.call(Kind.SWIRL_DUST, arm, moment, randf_range(0.02, 0.09), randf_range(2.0, 4.2) - moment * 0.7,
					pair[0].lerp(pair[1], moment).lerp(Color.WHITE, randf() * 0.25), randf_range(1.2, 2.4))
	# The glowing canister itself.
	_spawn(Kind.SWIRL, at, Vector3.ZERO, now, SECONDS * 1.15, Color(1.0, 0.9, 0.75), 7.0)
	var glow := Color(0.4, 0.3, 1.0)
	_flash(at, glow, glow, 2.2)
	shell_burst.emit(1.0, 1.0 - at.z / 600.0)


## `power` and `reach` scale the brightness and the radius of the light on the sky.
func _flash(at: Vector3, color: Color, light: Color, decay: float, power := 1.0, reach := 1.0, ball := 1.0) -> void:
	var in_front := at.z > 0.0
	_spawn(Kind.FLASH, at, Vector3.ZERO, now, 0.28, color.lerp(Color.WHITE, 0.6) * 0.9, (26.0 if in_front else 46.0) * ball)
	_add_light({
		time = now, position = at, color = light,
		power = power * (0.55 if in_front else 1.0) * (0.6 if at.z < FAR_Z else 1.0), decay = decay,
		# Distant light covers a smaller part of the sky.
		reach = reach * minf(1.0, _perspective(at.z) * 1.25),
	})


## Smoke that the burst leaves behind. Its light fades with that of the burst, which gives
## the ball a body; the brightest bursts need less of it. Only behind the text: in front of it, it would grey the letters.
func _burst_smoke(at: Vector3, radius: float, density := 1.0) -> void:
	if at.z > 0.0:
		return
	for i in 16:
		var out := _random_direction() * radius * randf_range(0.1, 0.55)
		out = keep_behind(Kind.SMOKE, at, out * DRAG[Kind.SMOKE] + _carry * 0.3)
		_spawn(Kind.SMOKE, at, out, now, randf_range(2.5, 4.5), Color.WHITE * randf_range(0.12, 0.24) * density,
				radius * randf_range(0.045, 0.075))


## Slows down a star that would fly through the text, so that it stops just before it.
## The ball stays whole, only its side towards the text is flatter.
static func keep_behind(kind: Kind, at: Vector3, v: Vector3) -> Vector3:
	if at.z * v.z >= 0.0:
		return v
	var room := maxf(absf(at.z) - TEXT_GAP, 1.0)
	return Vector3(v.x, v.y, signf(v.z) * room * tanh(absf(v.z) / DRAG[kind] / room) * DRAG[kind])


## How much brighter a star is that was born `depth` closer to the viewer than its burst.
## The shader does the same for what the star flies by itself. The size grows with the root.
static func depth_light(depth: float) -> float:
	return exp(clampf(depth, -500.0, 260.0) / DEPTH_LIGHT)


func _star(kind: Kind, at: Vector3, v: Vector3, life: float, color: Color, size := 1.0) -> int:
	# Turn three stars out of four of a front shell towards the text. Mirroring z keeps
	# the burst round on screen but gives plenty of collisions; the rest fly at the viewer.
	if at.z > 0.0 and v.z > 0.0 and randf() < 0.5:
		v.z = -v.z
	v += _carry
	life *= randf_range(0.82, 1.12)
	var index := _spawn(kind, at, v, now, life, color, randf_range(2.6, 3.5) * size)
	var crossing := Ballistics.plane_crossing_time(at.z, v.z, DRAG[kind])
	if crossing < life * 0.95:
		_impacts.append({time = now + crossing, index = index, birth = now, age = crossing})
	if kind == Kind.CRACKLE:
		_crackles.append({time = now + life, index = index, birth = now, age = life})
	return index


## A star of a heart, a face or another figure. It opens in its place, but then it falls in
## its own way.
func _figure_star(at: Vector3, v: Vector3, life: float, color: Color, size := 1.0) -> int:
	var index := _star(Kind.FIGURE, at, v + _random_direction() * STRAY * randf(), life, color, size)
	even_out(index)
	return index


## Brings the weight of a figure star closer to the others, so that the figure can be read
## for longer before it frays.
func even_out(index: int) -> void:
	_seed[index] = randf_range(0.24, 0.76)
	_pools.set_custom(index, Color(_p0[index].z, _v0[index].z, _end[index], Kind.FIGURE + _seed[index]))


# --- Collisions ----------------------------------------------------------------

func _update_impacts() -> void:
	var hits := 0
	for i in range(_impacts.size() - 1, -1, -1):
		var event := _impacts[i]
		if now < event.time:
			continue
		_impacts[i] = _impacts[-1]
		_impacts.pop_back()
		if running and _birth[event.index] == event.birth and _shatter(event.index, event.age):
			hits += 1
	if hits > 0:
		text_hit.emit()


## The star reached the text plane. If there is a letter there it breaks up; between
## the letters it may lose its speed towards the viewer and fall among them.
func _shatter(index: int, age: float) -> bool:
	var k := DRAG[_kind[index]]
	var g := GRAVITY[_kind[index]]
	if _kind[index] == Kind.FIGURE:
		g *= lerpf(LIGHT_STAR, HEAVY_STAR, _seed[index])
	var at := Ballistics.position(_p0[index], _v0[index], k, g, age)
	if not _is_letter(Vector2(at.x, at.y)):
		if _is_above_text(at) and randf() < CATCH_SHARE:
			var v := Ballistics.velocity(_v0[index], k, g, age)
			_embers.add(Vector2(at.x, at.y), Vector2(v.x, v.y), _color[index], randf_range(1.6, 2.4), now)
			_end[index] = age
			_write_motion(index)
		return false
	_end[index] = age
	_write_motion(index)

	var from_side := signf(_p0[index].z)
	var incoming := Ballistics.velocity(_v0[index], k, g, age)
	var speed := incoming.length()
	# The letter takes most of the normal speed, friction part of the tangential.
	var rebound := Vector3(incoming.x * 0.5, incoming.y * 0.5, -incoming.z * 0.35)
	at.z = from_side
	var color := _color[index]
	var pieces := clampi(int(speed / 60.0) + randi_range(3, 4), 5, 10)
	for i in pieces:
		var spray := _random_direction()
		spray.z = absf(spray.z) * from_side
		var v := rebound + spray * (70.0 + speed * randf_range(0.2, 0.65))
		_spawn(Kind.FRAGMENT, at, v, now, randf_range(0.6, 1.5),
				color.lerp(Color.WHITE, randf_range(0.1, 0.6)), randf_range(1.5, 2.5))
	for i in 2:
		var spray := _random_direction() * (60.0 + speed * randf_range(0.1, 0.4))
		_embers.add(Vector2(at.x, at.y), Vector2(rebound.x + spray.x, rebound.y + spray.y),
				color.lerp(Color.WHITE, randf_range(0.0, 0.3)), randf_range(1.3, 2.0), now)
	_spawn(Kind.FLASH, at, Vector3.ZERO, now, 0.22, color.lerp(Color.WHITE, 0.5), 9.0)
	return true


func _is_above_text(at: Vector3) -> bool:
	if _message.is_empty():
		return false
	var screen := Vector2(at.x, at.y) * _scale + _view * 0.5
	return screen.x > _text.bounds.position.x and screen.x < _text.bounds.end.x and screen.y < _text.bounds.end.y


func _update_crackles() -> void:
	var crackled := false
	for i in range(_crackles.size() - 1, -1, -1):
		var event := _crackles[i]
		if now < event.time:
			continue
		_crackles[i] = _crackles[-1]
		_crackles.pop_back()
		var index: int = event.index
		# Skip stars that already broke on the text.
		if _birth[index] != event.birth or _end[index] < event.age - 0.001:
			continue
		var at := Ballistics.position(_p0[index], _v0[index], DRAG[Kind.CRACKLE], GRAVITY[Kind.CRACKLE], event.age)
		for j in 4:
			_spawn(Kind.POP, at, _random_direction() * randf_range(120.0, 260.0),
					now + randf() * 0.12, randf_range(0.12, 0.3), Color(1.0, 0.92, 0.7), 1.6)
		crackled = true
	if crackled:
		stars_crackled.emit()


func _is_letter(world: Vector2) -> bool:
	var p := Vector2i(((world * _scale + _view * 0.5) * MASK_SCALE).floor())
	if p.x < 0 or p.y < 0 or p.x >= _mask_size.x or p.y >= _mask_size.y:
		return false
	return _mask[p.y * _mask_size.x + p.x] > 127


# --- Lights --------------------------------------------------------------------

## A light flares up at once and fades with `decay`. One with a `velocity` burns evenly
## for `burn` seconds instead, and sinks along the path of a flare.
func _add_light(light: Dictionary) -> void:
	_lights.append(light)
	if _lights.size() <= MAX_LIGHTS:
		return
	# The oldest one gives way, but a flare that still burns must not go out at once.
	for i in _lights.size():
		if not _lights[i].has("burn"):
			_lights.remove_at(i)
			return
	_lights.pop_front()


func _light_level(light: Dictionary) -> float:
	var age: float = now - light.time
	if light.has("burn"):
		return light.power * smoothstep(0.0, 0.5, age) * (1.0 - smoothstep(light.burn * 0.85, light.burn, age))
	return light.power * minf(age / 0.05, 1.0) * exp(-age / light.decay)


func _update_lights() -> void:
	var positions := PackedVector4Array()
	var colors := PackedVector4Array()
	positions.resize(MAX_LIGHTS)
	colors.resize(MAX_LIGHTS)
	for i in range(_lights.size() - 1, -1, -1):
		if now - _lights[i].time > 0.2 and _light_level(_lights[i]) < 0.002:
			_lights.remove_at(i)
	# Few lights fall on the letters, and most of the time none.
	var text_positions := PackedVector4Array()
	var text_colors := PackedVector4Array()
	for i in _lights.size():
		var light := _lights[i]
		var age: float = now - light.time
		var level := _light_level(light)
		var at: Vector3 = light.position
		var radius := 680.0
		var on_text := 0.0
		if light.has("burn"):
			at = Ballistics.position(at, light.velocity, DRAG[Kind.FLARE], GRAVITY[Kind.FLARE], age)
			# In front of the letters it also lights their faces.
			on_text = smoothstep(0.0, 60.0, at.z)
		else:
			at.y += 25.0 * age
			radius += 110.0 * age
		var screen := _to_screen(at)
		var color: Color = light.color
		positions[i] = Vector4(screen.x, screen.y, radius * _scale * light.reach, on_text)
		colors[i] = Vector4(color.r, color.g, color.b, 0.0) * level
		if on_text > 0.0:
			text_positions.append(positions[i])
			text_colors.append(colors[i])
	_sky_material.set_shader_parameter("light_pos", positions)
	_sky_material.set_shader_parameter("light_color", colors)
	_sky_material.set_shader_parameter("light_count", _lights.size())
	_text_material.set_shader_parameter("light_count", text_positions.size())
	if not text_positions.is_empty():
		text_positions.resize(MAX_LIGHTS)
		text_colors.resize(MAX_LIGHTS)
		_text_material.set_shader_parameter("light_pos", text_positions)
		_text_material.set_shader_parameter("light_color", text_colors)
	for lit_material: ShaderMaterial in [_back_material, _front_material]:
		lit_material.set_shader_parameter("light_pos", positions)
		lit_material.set_shader_parameter("light_color", colors)
		lit_material.set_shader_parameter("light_count", _lights.size())
	santa.set_lights(positions, colors, _lights.size())
	_snow.set_lights(positions, colors, _lights.size())
	_snow_cover.set_lights(positions, colors, _lights.size())
	_sky_material.set_shader_parameter("now", fmod(now, SKY_PERIOD))


# --- Star pool -----------------------------------------------------------------

func _spawn(kind: Kind, p: Vector3, v: Vector3, birth: float, life: float, color: Color, size: float) -> int:
	# The corkscrew swings across the plane of the text, and its tail is a spiral.
	var spiral := kind == Kind.CORKSCREW
	var index := _pools.take(
			StarPools.Tail.LONG if spiral else StarPools.tail_of(TRAIL[kind]),
			StarPools.Place.BOTH if spiral else StarPools.side_of(p.z, v.z, DRAG[kind]),
			birth + life + TRAIL[kind], now)
	_p0[index] = p
	_v0[index] = v
	_birth[index] = birth
	_end[index] = life
	_kind[index] = kind
	_color[index] = color
	_write_motion(index)
	_seed[index] = randf() * 0.9 + 0.05
	_pools.set_custom(index, Color(p.z, v.z, life, kind + _seed[index]))
	_pools.set_color(index, Color(color.r, color.g, color.b, size))
	return index


func _write_motion(index: int) -> void:
	var p := _p0[index]
	var v := _v0[index]
	_pools.set_motion(index, Transform2D(
			Vector2(v.x, v.y), Vector2(_birth[index], _end[index]), Vector2(p.x, p.y)))


func _clear_stars() -> void:
	_birth.fill(-1000.0)
	_pools.clear()


func _add_star_layer(layer_material: ShaderMaterial, side: StarPools.Place) -> void:
	layer_material.shader = preload("res://shaders/stars.gdshader")
	layer_material.set_shader_parameter("side", 1.0 if side == StarPools.Place.FRONT else -1.0)
	layer_material.set_shader_parameter("camera_distance", CAMERA_DISTANCE)
	layer_material.set_shader_parameter("depth_light", DEPTH_LIGHT)
	layer_material.set_shader_parameter("kind_drag", DRAG)
	layer_material.set_shader_parameter("kind_gravity", GRAVITY)
	layer_material.set_shader_parameter("kind_trail", TRAIL)
	add_child(_pools.build_layer(side, layer_material))


## Lightens the show for a slow computer: draws only a part of the decorative stars, 0 to 1,
## and smaller northern lights. `ratio` is the number of pixels in a unit of the view.
func set_quality(share: float, ratio: float, aurora_sharpness: float) -> void:
	_aurora_sharpness = aurora_sharpness
	_aurora.layout(_view, _aurora_sharpness)
	var shares := PackedFloat32Array()
	for kind: Kind in Kind.values():
		# The random numbers of the stars run from 0.05 to 0.95.
		shares.append(0.05 + 0.9 * share if kind in THINNED and share < 1.0 else 1.0)
	for star_material: ShaderMaterial in [_back_material, _front_material]:
		star_material.set_shader_parameter("kind_share", shares)
		star_material.set_shader_parameter("min_width", 0.8 / minf(ratio, 1.0))


## A grid over the unit square.
static func _build_sky_mesh() -> ArrayMesh:
	var places := PackedVector2Array()
	var indices := PackedInt32Array()
	for y in SKY_GRID.y + 1:
		for x in SKY_GRID.x + 1:
			places.append(Vector2(x, y) / Vector2(SKY_GRID))
			if x < SKY_GRID.x and y < SKY_GRID.y:
				var i := y * (SKY_GRID.x + 1) + x
				var below := i + SKY_GRID.x + 1
				indices.append_array([i, i + 1, below, below, i + 1, below + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_TEX_UV] = places
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# --- Layout --------------------------------------------------------------------

func _perspective(z: float) -> float:
	return CAMERA_DISTANCE / (CAMERA_DISTANCE - z)


func _on_size_changed() -> void:
	# When only the number of pixels changes, the view changes by a rounding error. Fitting
	# the text again would put out its sparks.
	var view := get_viewport_rect().size
	if maxf(absf(view.x - _view.x), absf(view.y - _view.y)) > 3.0:
		_layout()


func _layout() -> void:
	_view = get_viewport_rect().size
	_scale = minf(_view.y / 1000.0, _view.x / 700.0)
	_sky.scale = _view
	_aurora.layout(_view, _aurora_sharpness)
	_snow.layout(_view, _scale)
	_snow_cover.layout(_view)
	_sky_material.set_shader_parameter("size", _view)
	_sky_material.set_shader_parameter("view_scale", _scale)
	for star_material: ShaderMaterial in [_back_material, _front_material]:
		star_material.set_shader_parameter("center", _view * 0.5)
		star_material.set_shader_parameter("view_scale", _scale)
	if running:
		# Otherwise the letters of every size the window has had stay in memory.
		_clear_text_caches()
		_text.fit(_message, _view)
		_mask_text.copy_layout(_text)
		# The letters drawn only to measure the text: a texture of 2 MB.
		_clear_text_caches(Vector2i(TextLayer.MEASURE_SIZE, 0))
		santa.layout(_view, _text.bounds.position.y)
		_update_mask()


## Frees the letters of the text font, of one size or of all. Fonts shared with the
## buttons and the text field are left alone.
func _clear_text_caches(size := Vector2i.ZERO) -> void:
	var server := TextServerManager.get_primary_interface()
	var shared := ThemeDB.fallback_font.get_rids()
	for rid in _text.font.get_rids():
		if rid in shared:
			continue
		if size == Vector2i.ZERO:
			server.font_clear_size_cache(rid)
		else:
			server.font_remove_size_cache(rid, size)


## Renders the text once off-screen and keeps its pixels for collision tests.
func _update_mask() -> void:
	_mask_request += 1
	var request := _mask_request
	_mask_viewport.size = Vector2i((_view * MASK_SCALE).ceil()).max(Vector2i(2, 2))
	_mask_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if request != _mask_request:
		return
	var image := _mask_viewport.get_texture().get_image()
	image.convert(Image.FORMAT_L8)
	_mask = image.get_data()
	_mask_size = image.get_size()
	_showpieces.forget_edge()
	_embers.set_mask(_mask, _mask_size, _scale * MASK_SCALE, 1.0 / MASK_SCALE)
	_snow_cover.set_mask(_mask, _mask_size, _scale * MASK_SCALE)
	if not _message.is_empty():
		_text_fire.set_mask(_mask, _mask_size, 1.0 / MASK_SCALE, _showpieces.edge_middle(), _text.font_size)
	# The picture is not needed any more; free its memory.
	_mask_viewport.size = Vector2i(2, 2)


## The sparks fly through the place of a letter as soon as it has come loose.
func _on_letter_dropped(rect: Rect2) -> void:
	_clear_mask(Rect2(rect.position * MASK_SCALE, rect.size * MASK_SCALE))


func _on_all_dropped() -> void:
	_clear_mask(Rect2(Vector2.ZERO, _mask_size))


func _clear_mask(rect: Rect2) -> void:
	if _mask.is_empty():
		return
	var image := Image.create_from_data(_mask_size.x, _mask_size.y, false, Image.FORMAT_L8, _mask)
	image.fill_rect(Rect2i(rect.grow(1.0)), Color.BLACK)
	_mask = image.get_data()
	_embers.remove_letter(_mask, rect.grow(3.0))
	_snow_cover.remove_letter(_mask)


func _random_direction() -> Vector3:
	var z := randf_range(-1.0, 1.0)
	var angle := randf() * TAU
	var r := sqrt(1.0 - z * z)
	return Vector3(cos(angle) * r, sin(angle) * r, z)


## Evenly spread directions (Fibonacci sphere) with a little irregularity.
func _sphere_direction(i: int, count: int) -> Vector3:
	var y := 1.0 - 2.0 * (i + 0.5) / count
	var angle := i * 2.399963
	var r := sqrt(1.0 - y * y)
	return (Vector3(cos(angle) * r, y, sin(angle) * r) + _random_direction() * 0.07).normalized()
