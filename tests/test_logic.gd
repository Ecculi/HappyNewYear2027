extends SceneTree
## Run: godot --headless --path . --script tests/test_logic.gd

var _failures := 0


func _init() -> void:
	var p0 := Vector3(10, 20, 90)
	var v0 := Vector3(300, -250, -400)
	var k := 1.6
	var g := 120.0
	# The closed form agrees with stepping the equation of motion.
	var p := p0
	var v := v0
	for i in 20000:
		v += (Vector3(0, g, 0) - v * k) * 0.0001
		p += v * 0.0001
	_check("position", p.distance_to(Ballistics.position(p0, v0, k, g, 2.0)) < 0.2)
	_check("velocity", v.distance_to(Ballistics.velocity(v0, k, g, 2.0)) < 0.2)

	var t := Ballistics.plane_crossing_time(p0.z, v0.z, k)
	_check("crossing", absf(Ballistics.position(p0, v0, k, g, t).z) < 0.01)
	_check("moving away", Ballistics.plane_crossing_time(90, 400, k) == INF)
	_check("stopped by drag", Ballistics.plane_crossing_time(90, -100, k) == INF)

	var target := Vector3(-50, -200, 90)
	var aim := Ballistics.velocity_to_reach(p0, target, 0.5, 300, 2.0)
	_check("rocket aim", Ballistics.position(p0, aim, 0.5, 300, 2.0).distance_to(target) < 0.05)

	for message: String in ["Hyvää uutta vuotta!\nÄiti & Isä", "a", "ab", "abc", "😀 👨‍👩‍👧 🇫🇮 ❤️", "?>~ÿ"]:
		var code := ShareLink.encode(message)
		_check("share link " + code, ShareLink.decode(code) == message)
	_check("rejects junk", ShareLink.decode("');alert(1)//") == "")

	# A show must not open with the northern lights, whenever it starts.
	var aurora := Aurora.new()
	root.add_child(aurora)
	for second: int in [0, 5, 40, 100, 200, 265, 275, 299]:
		var opened := 300000.0 + second
		aurora.begin(opened)
		var first := -1
		for age in 700:
			if aurora.advance(opened + age):
				first = age
				break
		_check("aurora after a start at :%d came at %d s" % [second, first], first >= 30 and (second + first) % 300 <= 2)
	aurora.begin(300040.0)
	aurora.toggle(300041.0)
	_check("aurora by hand after a start", aurora.advance(300043.0))
	aurora.free()

	var show := Fireworks.new()
	# Without a text the shells must not line up in the middle.
	show._view = Vector2(1280, 720)
	show._scale = 0.72
	var widest := 0.0
	for i in 200:
		var shell := show._pick_target()
		if shell.z > 0.0:
			widest = maxf(widest, absf(shell.x))
	_check("spread without a text", widest > 400.0)
	show.time_zone = 5.5 * 3600.0
	_check("full hour in local time", show._is_full_hour(1800.0) and not show._is_full_hour(3600.0))
	show.time_zone = 7200.0
	_check("full hour", show._is_full_hour(7199.99) and show._is_full_hour(7200.02))
	_check("not a full hour", not show._is_full_hour(7260.0) and not show._is_full_hour(7140.0))
	# The turn of the year follows the local clock and is counted down once.
	var midnight := show._midnight
	var strike := Midnight.start_of(2027) - show.time_zone
	_check("start of 2027", Midnight.start_of(2027) == 1798761600.0)
	for offset: float in [-86400.0 * 20, -5.0, 0.0, 100.0, 86400.0 * 20]:
		midnight.begin(strike + offset)
		_check("year at %d" % offset, midnight._year == 2027 and absf(midnight.age(strike + offset) - offset) < 0.01)
	_check("active", midnight.is_counting(strike - 3.0) and midnight.is_active(strike + 60.0)
			and not midnight.is_active(strike - 60.0) and midnight.is_active(strike + 200.0)
			and not midnight.is_active(strike + 230.0))
	_check("ordinary pace", midnight.pace(strike - 7200.0) == 1.0 and midnight.pace(strike + 7200.0) == 1.0)
	_check("busier towards midnight", midnight.pace(strike - 60.0) < midnight.pace(strike - 1800.0))
	var fired: Array[float] = []
	for event in midnight._program:
		event.action = func() -> void: fired.append(event.time)
	midnight.begin(strike - 11.6)
	midnight._old_year.append(0)
	_give_pool(show)
	for i in 2300:
		show.now += 0.1
		midnight.advance(strike - 11.6 + i * 0.1)
	_check("every event once: %d" % fired.size(), fired.size() == midnight._program.size())
	_check("rockets of the barrage: %d" % midnight._barrage._count, midnight._barrage._count > 500)
	_check("the barrage speeds up", Barrage.rate(0.0) < Barrage.rate(40.0) and Barrage.rate(40.0) < Barrage.rate(55.0))
	_check("ordinary rockets wait for the barrage", show._next_launch > 0.0 and show._rockets.is_empty())
	fired.clear()
	midnight.begin(strike - 60.0)
	midnight.advance(strike + 63.0)
	_check("a tab that slept skips what it missed", fired.is_empty())
	for digit in 10:
		var points := Midnight.write(str(digit), 100.0, 5.0)
		var outside := Array(points).filter(func(p: Vector2) -> bool: return absf(p.x) > 33.0 or absf(p.y) > 51.0)
		_check("figure %d" % digit, points.size() > 20 and outside.is_empty())
	show.free()
	_check("twelfth minutes", range(60).filter(func(m: int) -> bool: return Salvo.is_due(m * 60.0 + 0.01)) == [0, 12, 24, 36, 48])

	# A click on Santa, or close to him, is a hit; one farther away is not.
	var santa := Santa.new()
	santa._ready()
	santa.layout(Vector2(1280, 720), 200.0)
	_check("no Santa to hit yet", not santa.is_hit(santa.position))
	santa.fly_now()
	for i in 120:
		santa.advance(0.05)
	_check("Santa is hit", santa.is_hit(santa.position) and santa.is_hit(santa.position + Vector2(30.0, 20.0)))
	_check("Santa is missed", not santa.is_hit(santa.position + Vector2(0.0, 80.0)))
	_check("the sack is in the sleigh", santa.is_hit(santa.sack_position()))
	santa.free()

	var main := preload("res://scripts/main.gd")
	_check("a click does not charge", main._charge_after(0.2) == 0.0)
	_check("holding charges", main._charge_after(1.0) > 0.0 and main._charge_after(2.0) > main._charge_after(1.0))
	_check("the charge has a limit", main._charge_after(60.0) == 1.0)

	# Every kind of star needs its flight parameters, on both sides.
	var kinds := Fireworks.Kind.size()
	_check("star kinds", Fireworks.DRAG.size() == kinds and Fireworks.GRAVITY.size() == kinds and Fireworks.TRAIL.size() == kinds)
	_check("star kinds in the shader", FileAccess.get_file_as_string("res://shaders/stars.gdshader").contains("KINDS = %d;" % kinds))

	# The waterfall pours from the topmost letter of every column, or from a wire.
	var poured := Fireworks.new()
	poured._view = Vector2(1000, 1000)
	poured._mask_size = Vector2i(500, 500)
	poured._mask.resize(500 * 500)
	var pieces := poured._showpieces
	_check("wire without a text", pieces._upper_edge().size() == Showpieces.EDGE_COLUMNS)
	poured._message = "x"
	for y in range(200, 300):
		for x in range(100, 400):
			poured._mask[y * 500 + x] = 255 if x < 200 or y >= 250 else 0
	var edge := pieces._upper_edge()
	_check("edge of the letters", edge.size() == 96 and edge[0].y == -100.0 and edge[-1].y == 0.0)
	_check("edge stays on the letters", edge[0].x >= -300.0 and edge[-1].x <= 300.0)
	for figure: Array in [Showpieces.butterfly(Color.RED, Color.BLUE), Showpieces.snowflake(Color.BLUE)]:
		_check("figure fits", figure.all(func(star: Dictionary) -> bool: return star.at.length() < 1.1))
	# Balls bounce off the letters: up from the top, down from below, not in the open.
	_check("nothing to bounce off", pieces._way_out(Vector2(0.0, -200.0)) == Vector2.ZERO)
	_check("on top of a letter", pieces._way_out(Vector2(100.0, -4.0)).dot(Vector2.UP) > 0.9)
	_check("under a letter", pieces._way_out(Vector2(100.0, 104.0)).dot(Vector2.DOWN) > 0.9)
	var bounced := Showpieces.bounce(Vector3(100.0, 200.0, 0.0), Vector2.UP)
	_check("bounce", bounced.x > 80.0 and bounced.x < 100.0 and bounced.y < -100.0 and bounced.y > -200.0)
	# A burning flare keeps its light when the sky gets crowded.
	poured._add_light({time = 0.0, burn = 9.0, power = 1.0})
	for i in 30:
		poured._add_light({time = 0.0, decay = 1.0, power = 1.0})
	_check("the flare stays lit", poured._lights.size() == Fireworks.MAX_LIGHTS and poured._lights[0].has("burn"))
	poured.free()

	# Any number may open the show, but never a dud, nor a burning text without a text.
	var opener := Fireworks.new()
	for message: String in ["", "x"]:
		opener._message = message
		var opened := {}
		for i in 2000:
			opener._next_heart = 5
			opener._next_swirl = 5
			opener._next_smile = 5
			opener._next_corkscrew = 5
			opener._showpieces.reset()
			opener._pick_opening()
			var due := [opener._next_heart, opener._next_swirl, opener._next_smile, opener._next_corkscrew]
			due.append_array(Array(opener._showpieces._due))
			_check("at most one opening", due.count(0) <= 1)
			opened[due.find(0)] = true
		# -1 is an ordinary rocket; the pieces come after the four shapes.
		_check("openings: %s" % [opened.keys()], opened.size() == (12 if message else 11)
				and opened.has(-1) and not opened.has(4 + Showpieces.Piece.DUD)
				and opened.has(4 + Showpieces.Piece.FIRE) == not message.is_empty())
	opener.free()

	# The stars of the big shell all turn into one colour, a new one every time.
	var big := Fireworks.new()
	_give_pool(big)
	var previous := Color.BLACK
	for burst: Callable in [big._burst_finale, big._burst_hour, big._burst_finale]:
		big._color_changes.clear()
		burst.call()
		var stars := big._color_changes.map(func(event: Dictionary) -> int: return event.index)
		var turn := big._last_turn
		_check("a new colour", turn != previous)
		_check("another colour at first", stars.size() > 700 and stars.all(func(i: int) -> bool: return big._color[i] != turn or burst == big._burst_hour))
		big.now += Fireworks.TURN_TO + 0.1
		big._update_color_changes()
		_check("the colour turns", big._color_changes.is_empty() and stars.all(func(i: int) -> bool: return big._color[i] == turn))
		previous = turn
	big.free()

	# Every greeting must be possible to write in the show.
	var drawer := Fireworks.new()
	root.add_child(drawer)
	for language in Languages.ALL:
		for character: String in language.greeting:
			_check("%s in %s" % [character, language.name], character == " " or drawer.supports(character))
	drawer.free()

	# Snow and northern lights take turns, now and then both come, and neither opens a show.
	var snow := Snow.new()
	aurora = Aurora.new()
	root.add_child(aurora)
	var turns := ""
	var expected := "-"
	snow.begin(300000)
	aurora.begin(300000)
	for period in range(1000, 1040):
		if period > 1000:
			expected += "!" if Snow.is_shared(period) else ("s" if period % 2 == 1 else "a")
		snow.advance(period * 300.0 + 45.0)
		var lights := aurora.advance(period * 300.0 + 45.0)
		turns += "!" if snow.is_showing() and lights else ("s" if snow.is_showing() else ("a" if lights else "-"))
	_check("snow and lights take turns: " + turns, turns == expected)
	var shared := range(4000).filter(Snow.is_shared).size()
	_check("both come %d times in 4000" % shared, shared > 800 and shared < 1200)
	snow.back.free()
	snow.front.free()
	snow.free()
	aurora.free()

	# A cup: sparks dropped into it stay on its floor until they have burned out.
	var cup := PackedByteArray()
	cup.resize(100 * 100)
	for y in range(40, 90):
		for x in range(20, 80):
			if x < 26 or x >= 74 or y >= 84:
				cup[y * 100 + x] = 255
	var embers := Embers.new()
	embers.set_mask(cup, Vector2i(100, 100), 0.5, 2.0)
	for i in 500:
		embers.add(Vector2(randf_range(-30.0, 30.0), -90.0), Vector2(randf_range(-150.0, 150.0), 0.0), Color.WHITE, 2.0, 0.0)
	var time := 0.0
	var lost := 0
	while time < 4.0:
		time += 1.0 / 60.0
		embers.advance(1.0 / 60.0, time)
	for i in Embers.COUNT:
		if embers._state[i] == Embers.RESTING:
			var at := embers._position[i]
			if embers._is_letter(at.x, at.y) or not embers._is_letter(at.x, at.y + 3.0):
				lost += 1
	_check("sparks rest on the letters: %d, wrong: %d" % [embers.resting, lost], embers.resting > 250 and lost < 10)
	while time < 25.0:
		time += 1.0 / 60.0
		embers.advance(1.0 / 60.0, time)
	_check("sparks burn out", embers.resting == 0 and embers._free.size() == Embers.COUNT)
	embers.free()

	# The outlines of a frame: one around it and one around its hole.
	var frame := PackedByteArray()
	frame.resize(40 * 30)
	for y in range(5, 25):
		for x in range(5, 35):
			if x < 10 or x >= 30 or y < 10 or y >= 20:
				frame[y * 40 + x] = 255
	var visited := PackedByteArray()
	visited.resize(frame.size())
	var outer := TextFire.trace(frame, Vector2i(40, 30), Vector2i(12, 4), visited)
	var hole := TextFire.trace(frame, Vector2i(40, 30), Vector2i(12, 19), visited)
	_check("outer outline: %d" % outer.size(), outer.size() == 100)
	_check("outline of the hole: %d" % hole.size(), hole.size() == 60)
	_check("an outline is found once", TextFire.trace(frame, Vector2i(40, 30), Vector2i(20, 4), visited).is_empty())
	var even := TextFire.resample(outer, 2.0)
	var widest_gap := 0.0
	for i in even.size():
		widest_gap = maxf(widest_gap, even[i].distance_to(even[(i + 1) % even.size()]))
	_check("even points: %d, gap %.2f" % [even.size(), widest_gap], even.size() > 40 and widest_gap < 2.01)

	# Around the world: every place once, at its own midnight, and only then.
	var new_year := Midnight.start_of(2027)
	var helsinki := 7200.0
	var seen := PackedStringArray()
	for quarter in range(-15 * 4, 13 * 4):
		var place := WorldYear.place_at(new_year + quarter * 900.0 + 0.02, helsinki)
		if place:
			seen.append(place.name)
			_check("time of " + place.name, is_equal_approx(place.offset * 4.0, -quarter))
	_check("places: %d" % seen.size(), seen.size() == WorldYear.PLACES.size() - 1 and "HELSINKI" not in seen)
	_check("not on other days", WorldYear.place_at(new_year - 9 * 3600.0 - 86400.0 + 0.02, helsinki).is_empty()
			and WorldYear.place_at(new_year - 9 * 3600.0 + 60.0, helsinki).is_empty())
	_check("a late viewer sees Tokyo", WorldYear._latest(new_year - 9 * 3600.0 + 1800.0, helsinki, 3600.0).get("name") == "TOKYO")
	_check("nothing old after midnight", WorldYear._latest(new_year - helsinki + 1800.0, helsinki, 3600.0).is_empty())
	for place in WorldYear.PLACES:
		for letter: String in place.name:
			var points := Midnight.sample(WorldYear.strokes(letter), Vector2.ZERO, 100.0, 7.0)
			var reach := WorldYear.advance_of(letter) * 50.0
			_check("letter " + letter, letter == " " or points.size() > 10
					and Array(points).all(func(p: Vector2) -> bool: return absf(p.x) < reach and absf(p.y) < 51.0))

	print("FAILED: %d" % _failures if _failures else "All tests passed")
	quit(1 if _failures else 0)


## A show outside the tree has no room for stars yet.
func _give_pool(show: Fireworks) -> void:
	for pool in [show._p0, show._v0, show._birth, show._end, show._kind, show._color]:
		pool.resize(Fireworks.POOL_SIZE)
	show._block_end.resize(Fireworks.BLOCK_COUNT)
	show._multimesh.use_colors = true
	show._multimesh.use_custom_data = true
	show._multimesh.instance_count = Fireworks.POOL_SIZE


func _check(label: String, ok: bool) -> void:
	if not ok:
		_failures += 1
		printerr("FAIL: ", label)
