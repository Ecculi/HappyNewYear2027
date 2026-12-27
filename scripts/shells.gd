class_name Shells
extends RefCounted
## Special shells modelled on real ones. Everything that happens after the burst
## is known in advance, so later stars are spawned right away with birth times in
## the future.

enum Type { PALM, KAMURO, CROSSETTE, STROBE, COLOR_CHANGE, FISH, HORSETAIL, SATURN, SHELL_OF_SHELLS, THOUSAND_FLOWERS, CHAMELEON, RAINBOW, RIPPLE, GHOST, FIRE_AND_ICE }

# These can open in front of the text, because all their stars can break on it.
const FRONT_TYPES: Array[Type] = [Type.PALM, Type.HORSETAIL, Type.SATURN,
		Type.CHAMELEON, Type.RAINBOW, Type.FIRE_AND_ICE]
## The shells whose stars change colour in flight.
const COLOR_CHANGERS: Array[Type] = [Type.CHAMELEON, Type.RAINBOW, Type.RIPPLE, Type.GHOST, Type.FIRE_AND_ICE, Type.COLOR_CHANGE]
const SILVER := Color(0.92, 0.95, 1.0)

var _show: Fireworks
# Types are dealt like cards, so that all of them turn up before any repeats.
var _back_deck: Array[Type] = []
var _front_deck: Array[Type] = []


func _init(show: Fireworks) -> void:
	_show = show


func burst_next(at: Vector3) -> void:
	var in_front := at.z > 0.0
	var deck := _front_deck if in_front else _back_deck
	if deck.is_empty():
		deck.assign(FRONT_TYPES if in_front else Type.values())
		deck.shuffle()
	burst(deck.pop_back(), at)


func burst(type: Type, at: Vector3) -> void:
	# The air dims distant shells.
	var dim := 0.75 if at.z < Fireworks.FAR_Z else 1.0
	var radius := randf_range(320.0, 430.0) * (0.85 if at.z > 0.0 else 1.0)
	match type:
		Type.PALM:
			_palm(at, radius, dim)
		Type.KAMURO:
			_kamuro(at, radius, dim)
		Type.CROSSETTE:
			_crossette(at, radius, dim)
		Type.STROBE:
			_strobe(at, radius, dim)
		Type.COLOR_CHANGE:
			_color_change(at, radius, dim)
		Type.FISH:
			_fish(at, dim)
		Type.HORSETAIL:
			_horsetail(at, radius, dim)
		Type.SATURN:
			_saturn(at, radius, dim)
		Type.SHELL_OF_SHELLS:
			_shell_of_shells(at, radius, dim)
		Type.THOUSAND_FLOWERS:
			_thousand_flowers(at, radius, dim)
		Type.CHAMELEON:
			_chameleon(at, radius, dim)
		Type.RAINBOW:
			_rainbow(at, radius, dim)
		Type.RIPPLE:
			_ripple(at, radius, dim)
		Type.GHOST:
			_ghost(at, radius, dim)
		Type.FIRE_AND_ICE:
			_fire_and_ice(at, radius, dim)
	_show._burst_smoke(at, radius)
	_show.shell_burst.emit(clampf(radius / 440.0, 0.5, 1.0), 1.0 - at.z / 600.0)


## A few heavy comets that rise, bend over and leave thick golden branches.
func _palm(at: Vector3, radius: float, dim: float) -> void:
	var speed := radius * 1.1 * Fireworks.DRAG[Fireworks.Kind.PALM]
	var arms := randi_range(13, 17)
	for i in arms:
		var v := _show._sphere_direction(i, arms) * speed * randf_range(0.88, 1.08)
		v.y -= speed * 0.12
		_show._star(Fireworks.Kind.PALM, at, v, 3.2, Fireworks.GOLD * dim, 3.4)
		# Sparks that fall off the comets make the branches bushy.
		for j in 9:
			var t := randf_range(0.15, 1.6)
			var spot := _position(Fireworks.Kind.PALM, at, v + _show._carry, t)
			var near := Fireworks.depth_light(spot.z - at.z)
			_show._spawn(Fireworks.Kind.EMBER, spot,
					_velocity(Fireworks.Kind.PALM, v + _show._carry, t) * 0.35 + _show._random_direction() * 45.0,
					_show.now + t, randf_range(0.5, 1.1), Fireworks.GOLD * dim * near, randf_range(1.5, 2.4) * sqrt(near))
	# A small coloured heart in the crown.
	var color: Color = Fireworks.PALETTE.pick_random() * dim
	for i in 36:
		_show._star(Fireworks.Kind.PEONY, at, _show._sphere_direction(i, 36) * radius * 0.4, 1.3, color)
	_show._flash(at, Fireworks.GOLD, Fireworks.GOLD * dim, 1.2)


## Brocade crown: a dense golden dome that hangs down almost to the ground and
## glitters as it goes out.
func _kamuro(at: Vector3, radius: float, dim: float) -> void:
	const KIND := Fireworks.Kind.KAMURO
	var speed := radius * 1.1 * Fireworks.DRAG[KIND]
	var color := Fireworks.GOLD.lerp(SILVER, randf_range(0.0, 0.35)) * dim
	for i in 130:
		var v := _away(KIND, at, _show._sphere_direction(i, 130) * speed * randf_range(0.92, 1.05))
		_show._spawn(KIND, at, v, _show.now, randf_range(3.6, 4.6), color, randf_range(2.8, 3.6))
		for j in 4:
			var t := randf_range(1.3, 4.2)
			var spot := _position(KIND, at, v, t)
			var near := Fireworks.depth_light(spot.z - at.z)
			_show._spawn(Fireworks.Kind.DUST, spot,
					_velocity(KIND, v, t) * 0.4 + _show._random_direction() * 14.0,
					_show.now + t, randf_range(0.5, 1.3), color.lerp(SILVER * dim, 0.5) * near, randf_range(1.2, 2.0) * sqrt(near))
	_show._flash(at, color, color, 2.4)


## Each star flies out and then breaks into four that part at right angles.
func _crossette(at: Vector3, radius: float, dim: float) -> void:
	const KIND := Fireworks.Kind.STEADY
	const STARS := 20
	var speed := radius * 0.95 * Fireworks.DRAG[KIND]
	var color: Color = Fireworks.PALETTE.pick_random() * dim
	var split := randf_range(0.75, 0.95)
	for i in STARS:
		var v := _away(KIND, at, _show._sphere_direction(i, STARS) * speed)
		var t := split * randf_range(0.96, 1.04)
		_spawn_until(KIND, at, v, _show.now, t, 2.0, color, 4.4)
		var spot := _position(KIND, at, v, t)
		var carried := _velocity(KIND, v, t) * 0.6
		var near := Fireworks.depth_light(spot.z - at.z)
		var turn := randf() * TAU
		for j in 4:
			var out := Vector2.from_angle(turn + TAU * j / 4.0) * 340.0
			_show._spawn(KIND, spot, carried + Vector3(out.x, out.y, 0.0), _show.now + t,
					randf_range(1.2, 1.5), color * near, 3.8 * sqrt(near))
		_show._spawn(Fireworks.Kind.FLASH, spot, Vector3.ZERO, _show.now + t, 0.16, color.lerp(Color.WHITE, 0.6), 9.0)
	_show._later(split, _show.stars_crackled.emit)
	_show._flash(at, color, color, 1.2)


## A dim burst that turns into a slowly sinking cloud of blinking white stars.
func _strobe(at: Vector3, radius: float, dim: float) -> void:
	const KIND := Fireworks.Kind.STROBE
	var color: Color = Fireworks.PALETTE.pick_random() * dim
	for i in 240:
		var direction := _show._sphere_direction(i, 240)
		var v := _away(KIND, at, direction * radius * Fireworks.DRAG[KIND] * sqrt(randf_range(0.2, 1.1)))
		_show._spawn(KIND, at, v, _show.now + randf_range(0.5, 1.1), randf_range(2.8, 4.6), SILVER * dim, randf_range(3.2, 4.4))
	for i in 80:
		var v := _away(Fireworks.Kind.PEONY, at, _show._sphere_direction(i, 80) * radius * 0.8 * Fireworks.DRAG[Fireworks.Kind.PEONY])
		_show._spawn(Fireworks.Kind.PEONY, at, v, _show.now, randf_range(1.0, 1.3), color, 2.8)
	_show._flash(at, color, color.lerp(SILVER * dim, 0.4), 1.6)


## Stars made of two layers. The second colour sweeps over the ball from one side.
func _color_change(at: Vector3, radius: float, dim: float) -> void:
	const KIND := Fireworks.Kind.STEADY
	var pair := _contrasting_pair()
	var first := pair[0]
	var second := pair[1]
	var axis := Vector2.from_angle(randf() * TAU)
	var speed := radius * Fireworks.DRAG[KIND]
	for i in 160:
		var direction := _show._sphere_direction(i, 160)
		var v := _away(KIND, at, direction * speed * randf_range(0.95, 1.04))
		var t := 1.0 + 0.45 * axis.dot(Vector2(direction.x, direction.y)) + randf_range(-0.04, 0.04)
		_spawn_until(KIND, at, v, _show.now, t, 3.2, first * dim, 3.4)
		var spot := _position(KIND, at, v, t)
		var near := Fireworks.depth_light(spot.z - at.z)
		_show._spawn(KIND, spot, _velocity(KIND, v, t), _show.now + t,
				randf_range(1.2, 1.6), second * dim * near, 3.8 * sqrt(near))
	_show._flash(at, first, first.lerp(second, 0.4) * dim, 1.4)


## Self-propelled inserts that swim about in all directions with a sizzle.
func _fish(at: Vector3, dim: float) -> void:
	const KIND := Fireworks.Kind.FISH
	var color := SILVER.lerp(Fireworks.PALETTE.pick_random(), 0.45) * dim
	for i in 60:
		var spot := at
		var v := _away(KIND, at, _show._sphere_direction(i, 60) * randf_range(230.0, 400.0))
		var birth := _show.now
		var turns := randi_range(6, 9)
		for j in turns:
			var t := randf_range(0.2, 0.42)
			# Its last stretch may burn out in peace.
			_spawn_until(KIND, spot, v, birth, t if j < turns - 1 else 0.7, 0.7 if j == turns - 1 else 2.5, color, 3.6)
			spot = _position(KIND, spot, v, t)
			birth += t
			# Turns by up to a good right angle and keeps its speed up.
			var heading := Vector2(v.x, v.y).rotated(randf_range(-1.7, 1.7)).normalized() * randf_range(190.0, 360.0)
			v = Vector3(heading.x, heading.y, 0.0)
	_show._later(0.5, _show.stars_crackled.emit)
	_show._flash(at, color, color, 1.5, 0.7)


## Hardly a burst at all: the stars tip out and pour down as a golden tail.
func _horsetail(at: Vector3, radius: float, dim: float) -> void:
	var color := Fireworks.GOLD.lerp(SILVER, randf_range(0.0, 0.5)) * dim
	for i in 110:
		var direction := _show._random_direction()
		var v := Vector3(direction.x, direction.y * 0.4 - 0.65, direction.z) * radius * randf_range(0.35, 1.0)
		_show._star(Fireworks.Kind.KAMURO, at, v, 4.4, color, 1.1)
	_show._flash(at, color, color, 1.6, 0.8)


## A ball inside a wide, tilted ring.
func _saturn(at: Vector3, radius: float, dim: float) -> void:
	const KIND := Fireworks.Kind.PEONY
	var pair := _contrasting_pair()
	var ball := pair[0] * dim
	var rim := pair[1] * dim
	var speed := radius * Fireworks.DRAG[KIND]
	for i in 100:
		_show._star(KIND, at, _show._sphere_direction(i, 100) * speed * 0.55, 2.4, ball, 1.2)
	# Seen from slightly above or below, never edge on.
	var tilt := Basis(Vector3.BACK, randf_range(-0.6, 0.6)) * Basis(Vector3.RIGHT, randf_range(1.0, 1.3) * (1.0 if randf() < 0.5 else -1.0))
	for i in 80:
		var angle := TAU * i / 80.0
		_show._star(KIND, at, tilt * Vector3(cos(angle), sin(angle), 0.0) * speed * 1.15 * randf_range(0.99, 1.01), 2.6, rim, 1.35)
	_show._flash(at, ball, ball.lerp(rim, 0.35), 1.1)


## The burst throws out small shells, which open a moment later one after another.
func _shell_of_shells(at: Vector3, radius: float, dim: float) -> void:
	const KIND := Fireworks.Kind.EMBER
	const SMALL := 8
	var start := randf() * TAU
	for i in SMALL:
		var out := Vector2.from_angle(start + TAU * i / SMALL) * randf_range(0.75, 1.0)
		var v := Vector3(out.x, out.y, randf_range(-0.3, 0.0)) * radius * Fireworks.DRAG[KIND] + _show._carry
		var t := randf_range(0.8, 1.35)
		_spawn_until(KIND, at, v, _show.now, t, t * 2.0, Fireworks.GOLD * dim, 3.4)
		_show._later(t, _small_burst.bind(_position(KIND, at, v, t), radius * 0.38, Fireworks.PALETTE.pick_random() * dim))
	_show._flash(at, Fireworks.GOLD, Fireworks.GOLD * dim, 0.7, 0.7)


func _small_burst(at: Vector3, radius: float, color: Color) -> void:
	const KIND := Fireworks.Kind.PEONY
	for i in 50:
		var v := _away(KIND, at, _show._sphere_direction(i, 50) * radius * Fireworks.DRAG[KIND])
		_show._spawn(KIND, at, v, _show.now, randf_range(1.4, 1.8), color, randf_range(2.8, 3.6))
	_show._flash(at, color, color, 0.6, 0.4, 0.6, 0.4)
	_show.shell_burst.emit(0.5, 1.0 - at.z / 600.0)


## Dozens of small flowers of every colour that open side by side almost at once.
func _thousand_flowers(at: Vector3, radius: float, dim: float) -> void:
	const SEED := Fireworks.Kind.EMBER
	const PETAL := Fireworks.Kind.PEONY
	const FLOWERS := 38
	const PETALS := 24
	var start := randf() * TAU
	for i in FLOWERS:
		# Evenly over a disc, so that the flowers hardly overlap.
		var out := Vector2.from_angle(start + i * 2.399963) * sqrt((i + 0.5) / FLOWERS) * randf_range(0.94, 1.06)
		var t := randf_range(0.7, 1.0)
		var way := Vector3(out.x, out.y, randf_range(-0.25, 0.0)) * radius * 1.2
		# Thrown so that each seed is in its place when it opens.
		var v := way * Fireworks.DRAG[SEED] / (1.0 - exp(-Fireworks.DRAG[SEED] * t)) + _show._carry
		_spawn_until(SEED, at, v, _show.now, t, t * 2.0, Fireworks.GOLD * 0.6 * dim, 1.6)
		var spot := _position(SEED, at, v, t)
		var color: Color = Fireworks.PALETTE[i % Fireworks.PALETTE.size()] * dim
		var size := radius * randf_range(0.17, 0.22) * Fireworks.DRAG[PETAL]
		for j in PETALS:
			_show._spawn(PETAL, spot, _away(PETAL, spot, _show._sphere_direction(j, PETALS) * size) - _show._carry,
					_show.now + t, randf_range(1.5, 2.1), color * 1.25, randf_range(3.0, 4.0))
		_show._spawn(Fireworks.Kind.FLASH, spot, Vector3.ZERO, _show.now + t, 0.2, color.lerp(Color.WHITE, 0.6), 13.0)
	_show._flash(at, Fireworks.GOLD, Fireworks.GOLD * dim, 0.5, 0.5, 0.8, 0.6)
	_show._later(0.75, func() -> void:
		_show._flash(at, Color.BLACK, Color(1.0, 0.8, 0.85) * dim, 1.2, 0.9, 1.0, 0.0))
	# A quick patter of small bangs.
	for i in 6:
		_show._later(0.7 + 0.055 * i, func() -> void: _show.shell_burst.emit(0.35, 1.0 - at.z / 600.0))
	_show._later(0.85, _show.stars_crackled.emit)


## The whole ball snaps from one colour to the next, several times, all stars at once.
func _chameleon(at: Vector3, radius: float, dim: float) -> void:
	const KIND := Fireworks.Kind.STEADY
	const STEP := 0.55
	var colors := _color_chain(5)
	var speed := radius * Fireworks.DRAG[KIND]
	for i in 170:
		var index := _show._star(KIND, at, _show._sphere_direction(i, 170) * speed * randf_range(0.94, 1.05), 3.3, colors[0] * dim, 1.2)
		for j in range(1, colors.size()):
			_recolor(index, STEP * j + randf_range(0.0, 0.05), colors[j] * dim)
	_show._flash(at, colors[0], colors[0] * dim, 1.4)
	# The sky changes colour along with the stars.
	for j in range(1, colors.size()):
		_show._later(STEP * j, _show._add_light.bind({
			time = _show.now + STEP * j, position = at, color = colors[j] * dim,
			power = 0.4, decay = 0.4, reach = minf(1.0, _show._perspective(at.z) * 1.25),
		}))


## A ball in all the colours of the rainbow, which go around it like a wheel.
func _rainbow(at: Vector3, radius: float, dim: float) -> void:
	const KIND := Fireworks.Kind.STEADY
	const STEPS := 14
	var speed := radius * Fireworks.DRAG[KIND]
	var turn := 0.075 * (1.0 if randf() < 0.5 else -1.0)
	for i in 170:
		var direction := _show._sphere_direction(i, 170)
		var hue := Vector2(direction.x, direction.y).angle() / TAU
		var index := _show._star(KIND, at, direction * speed * randf_range(0.95, 1.04), 3.2, _hue(hue) * dim, 1.2)
		for j in range(1, STEPS):
			_recolor(index, 0.3 + 0.19 * j, _hue(hue + turn * j) * dim)
	_show._flash(at, Color.WHITE, Color(1.0, 0.85, 0.95) * dim, 1.4)


## Balls inside each other. New colours start from the middle and run out to the rim.
func _ripple(at: Vector3, radius: float, dim: float) -> void:
	const KIND := Fireworks.Kind.STEADY
	const LAYERS: Array[int] = [20, 40, 60, 80]
	var colors := _color_chain(4)
	for layer in LAYERS.size():
		var speed := radius * Fireworks.DRAG[KIND] * (layer + 1.0) / LAYERS.size()
		for i in LAYERS[layer]:
			var v := _away(KIND, at, _show._sphere_direction(i, LAYERS[layer]) * speed * randf_range(0.97, 1.03))
			var index := _show._spawn(KIND, at, v, _show.now, randf_range(3.0, 3.5), colors[0] * dim, randf_range(3.0, 3.8))
			for j in range(1, colors.size()):
				_recolor(index, 0.65 * j + 0.17 * layer + randf_range(0.0, 0.04), colors[j] * dim)
	_show._flash(at, colors[0], colors[0].lerp(colors[1], 0.4) * dim, 1.5)


## A ghost shell: darkness sweeps over the ball, and the stars that went out light up
## again in another colour, twice.
func _ghost(at: Vector3, radius: float, dim: float) -> void:
	const KIND := Fireworks.Kind.STEADY
	const DARK := 0.32
	var colors := _color_chain(3)
	var axis := Vector2.from_angle(randf() * TAU)
	var speed := radius * Fireworks.DRAG[KIND]
	for i in 180:
		var direction := _show._sphere_direction(i, 180)
		var v := _away(KIND, at, direction * speed * randf_range(0.95, 1.04))
		var index := _show._spawn(KIND, at, v, _show.now, randf_range(3.5, 3.9), colors[0] * dim, randf_range(3.2, 4.0))
		# The second sweep comes back from the other side.
		var place := axis.dot(Vector2(direction.x, direction.y))
		for j in range(1, colors.size()):
			var t := 1.15 * j - 0.1 + 0.35 * place * (1.0 if j == 1 else -1.0) + randf_range(-0.03, 0.03)
			_recolor(index, t, Color.BLACK)
			_recolor(index, t + DARK, colors[j] * dim)
	_show._flash(at, colors[0], colors[0] * dim, 1.2)


## One half burns in the colours of fire, the other in those of ice, and they trade places.
func _fire_and_ice(at: Vector3, radius: float, dim: float) -> void:
	const KIND := Fireworks.Kind.STEADY
	const FIRE: Array[Color] = [Color(1.0, 0.16, 0.08), Color(1.0, 0.5, 0.08)]
	const ICE: Array[Color] = [Color(0.15, 0.4, 1.0), Color(0.3, 0.9, 1.0)]
	var axis := Vector2.from_angle(randf() * TAU)
	var speed := radius * Fireworks.DRAG[KIND]
	for i in 170:
		var direction := _show._sphere_direction(i, 170)
		var burning := axis.dot(Vector2(direction.x, direction.y)) > 0.0
		var shade := randi() % 2
		var index := _show._star(KIND, at, direction * speed * randf_range(0.94, 1.05), 3.2,
				(FIRE if burning else ICE)[shade] * dim, 1.2)
		for j in range(1, 4):
			burning = not burning
			_recolor(index, 0.7 * j + randf_range(0.0, 0.2), (FIRE if burning else ICE)[shade] * dim)
	_show._flash(at, Color.WHITE, Color(0.8, 0.5, 0.9) * dim, 1.4)


## Gives a star that was just born another colour at the age of `delay`.
func _recolor(index: int, delay: float, color: Color) -> void:
	_show._color_changes.append({time = _show.now + delay, index = index, birth = _show.now, color = color})


func _hue(hue: float) -> Color:
	return Color.from_hsv(fposmod(hue, 1.0), 0.85, 1.0)


## Different palette colours, each easy to tell apart from the one before it.
func _color_chain(count: int) -> Array[Color]:
	var left: Array[Color] = Fireworks.PALETTE.duplicate()
	left.shuffle()
	var chain: Array[Color] = [left.pop_back()]
	while chain.size() < count:
		var next := 0
		for i in left.size():
			if _show._differs(left[i], chain[-1]):
				next = i
				break
		chain.append(left.pop_at(next))
	return chain


## Two palette colours that are easy to tell apart.
func _contrasting_pair() -> Array[Color]:
	var colors: Array[Color] = Fireworks.PALETTE.duplicate()
	colors.shuffle()
	for i in range(1, colors.size()):
		var a: Color = colors[0]
		var b: Color = colors[i]
		if Vector3(a.r, a.g, a.b).distance_to(Vector3(b.r, b.g, b.b)) > 0.8:
			return [a, b]
	return [colors[0], colors[1]]


## Keeps a star from reaching the letters and adds the speed of the rocket.
func _away(kind: Fireworks.Kind, at: Vector3, v: Vector3) -> Vector3:
	return Fireworks.keep_behind(kind, at, v) + _show._carry


## A star that is replaced by others at the age of `end`, well before it burns out.
func _spawn_until(kind: Fireworks.Kind, at: Vector3, v: Vector3, birth: float, end: float, life: float, color: Color, size: float) -> void:
	var index := _show._spawn(kind, at, v, birth, life, color, size)
	_show._end[index] = end
	_show._write_motion(index)


func _position(kind: Fireworks.Kind, at: Vector3, v: Vector3, t: float) -> Vector3:
	return Ballistics.position(at, v, Fireworks.DRAG[kind], Fireworks.GRAVITY[kind], t)


func _velocity(kind: Fireworks.Kind, v: Vector3, t: float) -> Vector3:
	return Ballistics.velocity(v, Fireworks.DRAG[kind], Fireworks.GRAVITY[kind], t)
