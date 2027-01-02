extends SceneTree
## Run: godot --headless --path . --script tests/test_logic.gd

var _failures := 0


func _init() -> void:
	# The same numbers every time: the page is published only if the tests pass.
	seed(2027)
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
	# The lights fade out for the program of the new year and come back after it.
	aurora.begin(299000.0)
	var glows := []
	for tick in 600:
		aurora.gives_way = tick >= 200 and tick < 400
		var visible := aurora.advance(300020.0 + tick * 0.1)
		if tick in [199, 230, 270, 399, 450]:
			glows.append(visible)
	_check("aurora gives way: %s" % [glows], glows == [true, true, false, false, true])
	aurora.gives_way = true
	for tick in 100:
		aurora.advance(300080.0 + tick * 0.1)
	aurora.toggle(300090.0)
	_check("aurora by hand during the program", aurora.advance(300092.0))
	aurora.free()

	for path: String in ["/HappyNewYear2027/wave/", "/wave/index.html"]:
		_check("logo page " + path, ShareLink.is_wave_path(path))
	for path: String in ["/HappyNewYear2027/", "/HappyNewYear2027/index.html", "/"]:
		_check("ordinary page " + path, not ShareLink.is_wave_path(path))

	# The logo stays on the screen below the text, and is left out without one.
	var layer := TextLayer.new()
	layer.font = ThemeDB.fallback_font
	layer.fit("Hei", Vector2(1280, 720))
	_check("no logo on the ordinary page", not layer.logo_rect.has_area())
	layer.with_logo = true
	for area: Vector2 in [Vector2(1280, 720), Vector2(390, 844), Vector2(844, 390)]:
		for message: String in ["Hei", "Hyvää uutta vuotta kaikille! ".repeat(6)]:
			layer.fit(message, area)
			var text_end := layer.bounds.position.y + layer._block_size(layer.lines, layer.font_size).y
			_check("logo below %d letters on %s" % [message.length(), area], layer.logo_rect.has_area()
					and layer.logo_rect.position.y >= text_end and Rect2(Vector2.ZERO, area).encloses(layer.bounds))
	layer.fit("", Vector2(1280, 720))
	_check("no logo without a text", not layer.logo_rect.has_area())
	layer.free()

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
	# The other rockets pause for the hour but not for an ordinary minute.
	show._launch_count = 10
	show.clock = func() -> float: return 7260.0 - 5.0
	_check("no silence before a minute", not show._is_quiet())
	show.clock = func() -> float: return 7200.0 - 5.0
	_check("silence before the hour", show._is_quiet())
	show.running = true
	_check("the viewer can launch before the hour", show.is_open())
	show.running = false
	show.clock = Time.get_unix_time_from_system
	show._launch_count = 0
	var highest := 0.0
	for i in 200:
		var high := show._pick_high_target()
		var up := -high.y * show._perspective(high.z) / (show._view.y / show._scale * 0.5)
		highest = maxf(highest, up)
		if up < 0.6 or up > 0.9:
			highest = INF
	_check("high rockets near the upper edge", highest > 0.8 and highest < 0.9)
	# The turn of the year follows the local clock and is counted down once.
	var midnight := show._midnight
	var strike := Midnight.start_of(2027) - show.time_zone
	_check("start of 2027", Midnight.start_of(2027) == 1798761600.0)
	for offset: float in [-86400.0 * 20, -5.0, 0.0, 100.0, 86400.0 * 20]:
		midnight.begin(strike + offset)
		_check("year at %d" % offset, midnight._year == 2027 and absf(midnight.age(strike + offset) - offset) < 0.01)
	_check("active", midnight.is_counting(strike - 3.0) and midnight.is_active(strike + 60.0)
			and not midnight.is_active(strike - 60.0) and midnight.is_active(strike + 200.0)
			and not midnight.is_active(strike + Midnight.END + 1.0))
	for offset: float in [-86400.0 * 1.5, -60.0, 60.0]:
		var later := strike + offset + Midnight.days_until_over(strike + offset, show.time_zone) * 86400.0
		midnight.begin(later)
		_check("simulated new year from %d" % offset, midnight.can_replay(later) and midnight._year == 2027
				and later - strike < Midnight.END + Midnight.REST_SECONDS + 86400.0)
	_check("nothing to simulate in the new year", Midnight.days_until_over(strike + 7200.0, show.time_zone) == 0)
	# Every year works the same way, also in a show that stays open from one to the next.
	midnight.begin(strike + 7200.0)
	for year in [2028, 2029, 2030, 2037, 2039, 2100]:
		var next := Midnight.start_of(year) - show.time_zone
		show.clock = func() -> float: return next - 86400.0 * 30
		midnight.advance(next - 86400.0 * 30)
		_check("on to %d" % year, midnight._year == year and midnight.is_counting(next - 3.0)
				and show.celebrated_year() == year and show.year_to_simulate() == year)
		show.clock = func() -> float: return next + 7200.0
		midnight.advance(next + 7200.0)
		_check("after the start of %d" % year, midnight._year == year and midnight.can_replay(next + 7200.0)
				and show.celebrated_year() == year and show.year_to_simulate() == year + 1)
		var days := Midnight.days_until_over(next + 7200.0, show.time_zone, year + 1)
		_check("days to %d: %d" % [year + 1, days], days == (366 if year == 2028 else 365))
	show.clock = Time.get_unix_time_from_system
	for language in Languages.ALL:
		_check("the year in " + language.name, "2031" in language.greeting % 2031 and "202" not in language.greeting)
	midnight.begin(strike - 60.0)
	_check("replay only after the program", not midnight.can_replay(strike - 60.0)
			and not midnight.can_replay(strike + 60.0) and midnight.can_replay(strike + Midnight.END + Midnight.REST_SECONDS + 1.0))
	_check("time left", absf(midnight.seconds_left(strike + Midnight.BEGIN) - 240.0) < 0.5
			and midnight.seconds_left(strike - 60.0) == 0.0 and midnight.seconds_left(strike + Midnight.END) == 0.0)
	_check("a dark moment after the program", midnight.is_resting(strike + Midnight.END + 1.0)
			and not midnight.can_replay(strike + Midnight.END + 1.0) and not midnight.is_resting(strike + 60.0))
	_check("clock of the program", ShowProgress.clock_text(154.2) == "2:35" and ShowProgress.clock_text(9.0) == "0:09")
	midnight.preview(strike + 7200.0)
	_check("replay from the start during a replay", midnight.can_replay(strike + 7201.0) and midnight.is_counting(strike + 7201.0))
	midnight.advance(strike + 7200.0 + Midnight.END - Midnight.BEGIN + Midnight.REST_SECONDS + 1.0)
	_check("replay again", midnight.can_replay(strike + 7600.0))
	_check("the program takes four minutes: %.1f" % (Midnight.END - Midnight.BEGIN), absf(Midnight.END - Midnight.BEGIN - 240.0) < 0.5)
	_check("ordinary pace", midnight.pace(strike - 7200.0) == 1.0 and midnight.pace(strike + 7200.0) == 1.0)
	_check("busier towards midnight", midnight.pace(strike - 60.0) < midnight.pace(strike - 1800.0))
	var fired: Array[float] = []
	for event in midnight._program:
		event.action = func() -> void: fired.append(event.time)
	midnight.begin(strike + Midnight.BEGIN)
	for i in int((Midnight.END + 12.0) * 10.0):
		show.now += 0.1
		midnight.advance(strike + Midnight.BEGIN + i * 0.1)
	_check("every event once: %d" % fired.size(), fired.size() == midnight._program.size())
	_check("rockets of the barrage: %d" % midnight._barrage._count, midnight._barrage._count > 500)
	_check("the barrage speeds up", Barrage.rate(0.0) < Barrage.rate(40.0) and Barrage.rate(40.0) < Barrage.rate(55.0))
	_check("ordinary rockets wait for the barrage", show._next_launch > 0.0 and show._rockets.is_empty())
	_check("fortunes after the rainbows", Midnight.FORTUNES_FROM in fired
			and fired.max() == Midnight.YEAR_ROCKETS_FROM and Midnight.YEAR_ROCKETS_FROM >= Midnight.FORTUNES_FROM + Fortunes.SECONDS)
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
	# The arrowhead points to the right, and the whole flight stays behind the text.
	var arrow := PiercedHeart.head_points(100.0)
	var arrow_tip := Vector2.ZERO
	for spark in arrow:
		if spark.x > arrow_tip.x:
			arrow_tip = spark
	_check("arrowhead of %d stars" % arrow.size(), is_equal_approx(arrow_tip.x, 60.0) and arrow_tip.y == 0.0
			and PiercedHeart.DEPTH + PiercedHeart.NEARER < 0.0)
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

	# The dragon comes from below the screen, goes around the text and never jumps.
	for half: Vector2 in [Vector2(889.0, 500.0), Vector2(350.0, 760.0)]:
		var way := Dragon.build_way(half, 1.0)
		var even := true
		for i in way.size() - 1:
			even = even and way[i].distance_to(way[i + 1]) < Dragon.STEP * 1.01
		_check("the way of the dragon has no gaps", even)
		_check("the dragon comes from below", way[0].y > half.y)
		var crossings: Array[float] = []
		for i in way.size() - 1:
			if way[i].z * way[i + 1].z < 0.0:
				crossings.append(way[i].x / half.x)
		_check("the dragon goes around the ends of the text: %s" % [crossings],
				crossings.size() == 2 and crossings[0] > 0.86 and crossings[1] < -0.86)
	_check("the dragon brakes but arrives", is_equal_approx(Dragon.progress(1.0), 1.0)
			and Dragon.progress(1.0) - Dragon.progress(0.99) < Dragon.progress(0.5) - Dragon.progress(0.49))
	_check("the shader knows the joints", FileAccess.get_file_as_string("res://shaders/dragon.gdshader").contains("JOINTS = %d;" % Dragon.JOINTS))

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
		_check("openings: %s" % [opened.keys()], opened.size() == (13 if message else 12)
				and opened.has(-1) and not opened.has(4 + Showpieces.Piece.DUD)
				and not opened.has(4 + Showpieces.Piece.SCREEN)
				and opened.has(4 + Showpieces.Piece.FIRE) == not message.is_empty())
	opener.free()

	# The stars of the big shell all turn into one colour, a new one every time.
	var big := Fireworks.new()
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

	# The colour changers: every star goes through several colours and ends up lit.
	for type: Shells.Type in Shells.COLOR_CHANGERS:
		if type == Shells.Type.COLOR_CHANGE:
			continue
		for z: float in [-250.0, 100.0]:
			var changer := Fireworks.new()
			changer._shells.burst(type, Vector3(0.0, 0.0, z))
			var changing := {}
			for event in changer._color_changes:
				changing[event.index] = {}
			for step in 40:
				for index: int in changing:
					changing[index][changer._color[index]] = true
				changer.now += 0.1
				changer._update_color_changes()
			var label: String = Shells.Type.find_key(type)
			_check("%s changes colour" % label, changing.size() >= 150 and changer._color_changes.is_empty()
					and changing.values().all(func(seen: Dictionary) -> bool: return seen.size() >= 2))
			_check("%s ends up lit" % label, changing.keys().all(func(i: int) -> bool: return changer._color[i].v > 0.5))
			_check("%s spares the pool" % label, _stars_of(changer).size() < 700)
			changer.free()

	# The shells behind the text are whole balls, but their stars never reach the letters.
	for type: Shells.Type in [Shells.Type.KAMURO, Shells.Type.CROSSETTE, Shells.Type.STROBE, Shells.Type.FISH,
			Shells.Type.COLOR_CHANGE, Shells.Type.RIPPLE, Shells.Type.GHOST, Shells.Type.THOUSAND_FLOWERS]:
		var ball := Fireworks.new()
		ball._shells.burst(type, Vector3(0.0, 0.0, -210.0))
		var nearest := -INF
		var farthest := INF
		for i: int in _stars_of(ball):
			var z := Ballistics.position(ball._p0[i], ball._v0[i], Fireworks.DRAG[ball._kind[i]], 0.0, ball._end[i]).z
			nearest = maxf(nearest, z)
			farthest = minf(farthest, z)
		_check("%s is a ball behind the text: %d to %d" % [Shells.Type.find_key(type), farthest, nearest],
				nearest < 0.0 and nearest > -160.0 and farthest < -260.0)
		ball.free()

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
	# Whatever the tests before this one have drawn.
	seed(2027)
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

	# The font of the show can draw every one of the fortunes.
	var unique := {}
	var server := TextServerManager.get_primary_interface()
	var emoji_rid: RID = Fireworks.EMOJI.get_rids()[0]
	var size := Vector2i(Fortunes.FONT_SIZE, 0)
	var fortunes := Fortunes.GOOD + Fortunes.NEUTRAL + Fortunes.BAD
	for emoji: String in fortunes:
		unique[emoji] = true
		var glyph := server.font_get_glyph_index(emoji_rid, size.x, emoji.unicode_at(0), 0)
		server.font_render_glyph(emoji_rid, size, glyph)
		var drawn := server.font_get_glyph_size(emoji_rid, size, glyph)
		_check("emoji %s U+%X" % [emoji, emoji.unicode_at(0)], emoji.length() == 1
				and Fireworks.EMOJI.has_char(emoji.unicode_at(0)) and glyph != 0 and drawn.x > 20.0 and drawn.y > 20.0)
	_check("a missing emoji would be noticed", not Fireworks.EMOJI.has_char(0x10FFFF))
	_check("every fortune once: %d" % unique.size(), unique.size() == 101 and fortunes.size() == 101 and "💩" in unique)
	var bad_draws := 0
	for i in 2000:
		var lots := Fortunes.draw_lots()
		var bad := lots.filter(func(one: String) -> bool: return one in Fortunes.BAD).size()
		var good := lots.filter(func(one: String) -> bool: return one in Fortunes.GOOD).size()
		bad_draws += bad
		_check("at most one bad fortune, mostly good ones", bad <= 1 and good >= 2)
		_check("four different fortunes", lots.size() == 4 and lots.all(func(one: String) -> bool: return lots.count(one) == 1))
	_check("bad fortunes come at times: %d" % bad_draws, bad_draws > 500 and bad_draws < 900)
	# They start above the screen, end below it and stay inside its sides.
	for half: Vector2 in [Vector2(350.0, 760.0), Vector2(889.0, 500.0)]:
		var tall := Fortunes.size_for(half.x)
		_check("starts out of sight", Fortunes.place(0, 0.0, half).y + Fortunes.LINES * tall < -half.y)
		_check("ends out of sight", Fortunes.place(0, Fortunes.FALL_SECONDS, half).y - Fortunes.TOP * tall >= half.y - 0.1)
		_check("fits the screen", Fortunes.place(3, 5.0, half).x + tall * 0.9 < half.x)
	var lottery := Fireworks.new()
	lottery._fortunes.launch()
	_check("four fall", lottery._fortunes._falling.size() == 4)
	for wave: bool in [true, false]:
		lottery.wave_page = wave
		lottery._fortunes.clear()
		for event in lottery._midnight._program:
			if event.time == Midnight.FORTUNES_FROM:
				event.action.call()
		_check("fortunes only on the ordinary page", lottery._fortunes._falling.is_empty() == wave)
	# A rocket of the viewer shoots one down, and a new one comes from the top.
	lottery._view = Vector2(1280, 720)
	lottery._scale = 0.72
	_check("not hit before they come", not lottery._fortunes.hit(Vector2(640, 0), 100.0))
	lottery.now += 7.0
	for i in 300:
		var falling := lottery._fortunes._falling
		var column := i % 4
		falling[column].birth = lottery.now - 7.0
		var old: String = falling[column].emoji
		var others := falling.map(func(one: Dictionary) -> String: return one.emoji)
		var at := lottery._fortunes._middle(falling[column])
		_check("hit", lottery._fortunes.hit(at + Vector2(40.0, 40.0), Fireworks.SANTA_REACH * lottery._scale))
		var after := lottery._fortunes._falling.map(func(one: Dictionary) -> String: return one.emoji)
		others.remove_at(column)
		var new: String = after.pop_at(column)
		_check("only the closest is replaced", after == others and new != old and new not in others)
		_check("the new one starts later", falling[column].birth > lottery.now)
		_check("still at most one bad", (after + [new]).filter(func(one: String) -> bool: return one in Fortunes.BAD).size() <= 1)
	var aimed := lottery._fortunes._falling[2]
	aimed.birth = lottery.now - 5.0
	_check("aimed at one", is_same(lottery._fortunes.under(lottery._fortunes._middle(aimed)), aimed))
	lottery.now += 1.5
	lottery._fortunes.hit(lottery._fortunes._middle(lottery._fortunes._falling[1]), 200.0, aimed)
	_check("the one aimed at is hit", not is_same(lottery._fortunes._falling[2], aimed))
	_check("a miss", not lottery._fortunes.hit(Vector2(-500, -500), 100.0))
	lottery.now += Fortunes.SECONDS
	lottery._fortunes.advance()
	_check("all have landed", lottery._fortunes._falling.is_empty())
	# Four rockets one after another, one for each figure of the year.
	var bursts: Array[float] = []
	lottery.shell_burst.connect(func(_strength: float, _distance: float) -> void: bursts.append(lottery.now))
	var lit := lottery.now
	lottery._year_rockets.launch(2027)
	while lottery.now < lit + YearRockets.SECONDS:
		lottery.now += 1.0 / 60.0
		lottery._update_volleys()
		lottery._update_rockets()
	_check("four bursts in turn: %s" % [bursts], bursts.size() == 4 and lottery._rockets.is_empty()
			and range(3).all(func(i: int) -> bool: return absf(bursts[i + 1] - bursts[i] - YearRockets.GAP) < 0.05))
	for half: Vector2 in [Vector2(350.0, 660.0), Vector2(889.0, 500.0)]:
		_check("the year fits the screen", YearRockets.target(3, 4, half).x + YearRockets.figure_height(half) * 0.32 < half.x)
	for table in [Fireworks.DRAG, Fireworks.GRAVITY, Fireworks.TRAIL]:
		_check("every kind has its numbers", table.size() == Fireworks.Kind.size())
	var times := range(500).map(func(_i: int) -> float: return Midnight.burn_time(1.0, 2.0))
	_check("sparks go out at different times", times.min() >= 1.0 and times.min() < 1.3 and times.max() > 1.9 and times.max() <= 2.0)
	# The sparks sink from the very beginning.
	var spark := Ballistics.position(Vector3.ZERO, Vector3.ZERO, Fireworks.DRAG[YearRockets.KIND], Fireworks.GRAVITY[YearRockets.KIND], 1.0)
	_check("the figures sink: %.0f" % spark.y, spark.y > 25.0)
	lottery.free()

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

	# The rocket that knocks on the screen: from far behind the text up to the glass.
	var knocker := Fireworks.new()
	knocker._view = Vector2(1280, 720)
	knocker._scale = 0.72
	var rocket := knocker._screen_rocket
	for i in 50:
		rocket._pick_path()
		var tip := rocket._hit + rocket._bend.direction_to(rocket._hit) * (ScreenRocket.HALF_LENGTH + ScreenRocket.NOSE)
		_check("the nose meets the glass: %.0f" % tip.z, absf(tip.z - ScreenRocket.GLASS_Z) < 15.0)
		_check("the knock is on the screen", Rect2(Vector2.ZERO, knocker._view).has_point(knocker._to_screen(tip)))
		_check("passes the text once", absf(ScreenRocket.path(rocket._from, rocket._bend, rocket._hit, rocket.crossing_part()).z) < 1.0)
	knocker.free()

	# The boost has a version of its own of every rise, none of them longer than the flight.
	for rise in Sounds.RISES:
		_check("boosted rise %s" % rise.stream.resource_path, rise.stream in Sounds.BOOSTED
				and Sounds.BOOSTED[rise.stream][0].get_length() <= rise.stream.get_length())
	var sounds := Sounds.new()
	_check("the boost is louder", Sounds.boosted_volume(Sounds.LAUNCH, -25.0) > -20.0
			and Sounds.boosted_volume(Sounds.BOOMS[0], 0.0) == Sounds.BOOST_LIMIT)
	sounds.level = Sounds.Level.MUTED
	_check("muted", AudioServer.is_bus_mute(0))
	sounds.level = Sounds.Level.NORMAL
	_check("not muted any more", not AudioServer.is_bus_mute(0))
	sounds.free()

	# Every star is drawn on the side of the text where it flies, and slots never mix.
	_check("star groups", StarPools.side_of(-200.0, 300.0, 1.6) == StarPools.Place.BEHIND
			and StarPools.side_of(-200.0, 900.0, 1.6) == StarPools.Place.BOTH
			and StarPools.side_of(3.0, 0.0, 2.4) == StarPools.Place.FRONT
			and StarPools.side_of(0.0, 0.0, 2.4) == StarPools.Place.BOTH)
	var pools := StarPools.new()
	var slots := {}
	for i in 1000:
		slots[pools.take(i % 3, i / 3 % 3, 5.0, 0.0)] = true
	_check("every star has its own slot: %d" % slots.size(), slots.size() == 1000 and slots.keys().max() < pools.size)
	pools.trim(6.0)
	_check("burned out stars are not drawn", pools.drawn() == 0)

	# A slow computer gets a lighter picture, a fast one keeps the sharp one.
	var fast := Quality.new()
	_run_quality(fast, func(_level: int) -> float: return 1.0 / 60.0, 60.0)
	_check("full quality on a fast computer", fast.level == 0)
	var weak := Quality.new()
	_run_quality(weak, func(level: int) -> float: return [0.04, 0.03, 0.016, 0.016][level], 200.0)
	_check("lighter until it runs: %d" % weak.level, weak.level == 2)
	var software := Quality.new()
	_run_quality(software, func(level: int) -> float: return [0.2, 0.15, 0.1, 0.06][level], 60.0)
	_check("the lightest on a very slow computer", software.level == 3)
	var capped := Quality.new()
	_run_quality(capped, func(_level: int) -> float: return 1.0 / 30.0, 120.0)
	_check("a browser that saves power stays sharp", capped.level == 0)
	var passing := Quality.new()
	_run_quality(passing, func(_level: int) -> float: return 0.045, 4.0)
	_run_quality(passing, func(_level: int) -> float: return 0.016, 120.0)
	_check("sharp again after a passing slowness", passing.level == 0)
	_check("software rendering is recognized", Quality.is_software("ANGLE (Google, Vulkan 1.3.0 (SwiftShader Device (Subzero)))")
			and not Quality.is_software("ANGLE (Intel, Intel(R) HD Graphics 4000 Direct3D11)"))

	print("FAILED: %d" % _failures if _failures else "All tests passed")
	quit(1 if _failures else 0)


## The stars that have been lit in a show.
func _stars_of(show: Fireworks) -> Array:
	return range(show._birth.size()).filter(func(i: int) -> bool: return show._birth[i] > -1000.0)


## `frame` gives the length of a frame on each level.
func _run_quality(quality: Quality, frame: Callable, seconds: float) -> void:
	var time := 0.0
	while time < seconds:
		var length: float = frame.call(quality.level)
		quality.advance(length)
		time += length


func _check(label: String, ok: bool) -> void:
	if not ok:
		_failures += 1
		printerr("FAIL: ", label)
