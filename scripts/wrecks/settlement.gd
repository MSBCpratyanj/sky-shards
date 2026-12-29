extends "res://scripts/wrecks/wreck.gd"
## A piece of a village that broke off: round stone houses with fallen roofs, a tree, a long table.
## Puzzle: four things lie around and belong on the table. Set for four, the hearth lights up again.

const THINGS := ["bowls", "jug", "candle", "bread"]
const NAMES := { "bowls": "bowls", "jug": "jug", "candle": "candle", "bread": "basket" }
const TABLE := Vector3(0.4, 0, 2.2)


func _plan(k: Kit) -> void:
	var side := 1.0 if number % 2 == 0 else -1.0
	var roof: Color = [Color(1.0, 0.42, 0.68), Color(1.0, 0.56, 0.24), Color(0.66, 0.52, 1.0)][number % 3]
	k.rough = 0.045
	k.noise.frequency = 0.5
	var height := func(x: float, z: float) -> float:
		var back := smoothstep(-2.4, -4.0, z + x * 0.1) * 0.75 # a terrace at the back
		return back + (k.noise.get_noise_2d(x * 0.7, z * 0.7)) * 0.10 * smoothstep(1.0, 4.0, Vector2(x - TABLE.x, z - TABLE.z).length())
	var rim := func(a: float) -> float:
		return 8.0 + 0.75 * sin(a * 2.0 + number) * 0.6 + 0.55 * sin(a * 3.0 + number * 1.7) + 0.35 * sin(a * 7.0)
	k.islet(Vector3.ZERO, 8.0, 6.5, height, rim, 17, 6, [Vector3(TABLE.x, TABLE.z, 2.4), Vector3(0, 6.5, 1.3), Vector3(-4.2 * side, -2.9, 1.6), Vector3(1.6 * side, -1.4, 1.2)])
	var up := func(at: Vector3) -> Vector3: return Vector3(at.x, height.call(at.x, at.z), at.z)
	# The path from the bridge to the table and on to the houses.
	for i in 13:
		var t := i / 12.0
		var at := Vector3(sin(t * 5.0) * 0.5 - 4.0 * side * smoothstep(0.55, 1.0, t), 0, lerpf(7.6, -2.2, t))
		if absf(at.z - TABLE.z) < 1.2:
			at.x -= 2.0 * side
		at = up.call(at)
		k.lathe("carved", Transform3D(Basis(Vector3.UP, i * 1.7), at), [[0.0, -0.1], [k.any(0.42, 0.6), -0.1], [k.any(0.42, 0.58), 0.05], [0.0, 0.06]], { "corners": 6 + i % 3, "bevel": 0.03 })
	_house(k, up.call(Vector3(-4.6 * side, 0, -4.4)), 2.25, 2.3, 0.35 * side, roof, true)
	_house(k, up.call(Vector3(4.3 * side, 0, -4.2)), 1.8, 1.5, -0.5 * side, roof, false)
	_low_walls(k, side, up)
	_tree_place(k, up.call(Vector3(-5.4 * side, 0, 1.0)), roof)
	_table(k)
	_well(k, up.call(Vector3(5.0 * side, 0, 1.2)))
	# The arch where people came in, with a bell of crystal.
	var gate := up.call(Vector3(0, 0, 6.4)) as Vector3
	for s: float in [-1.0, 1.0]:
		k.lathe("carved", Transform3D(Basis(Vector3.UP, 0.2), gate + Vector3(s * 1.55, 0, 0)), [[0.0, -0.3], [0.46, -0.3], [0.46, 0.3], [0.34, 0.42], [0.33, 1.2], [0.33, 1.55], [0.32, 1.9], [0.44, 2.02], [0.44, 2.25], [0.0, 2.25]], { "corners": 6, "bevel": 0.03, "runes": [4] })
		k.solid_drum(gate + Vector3(s * 1.55, 0, 0), 0.38, 2.4)
	k.arc("carved", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), gate + Vector3(0, 2.2, 0)), 1.55, 0.46, 0.55, PI * 1.02, PI * 1.98, 14)
	k.arc("gold", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), gate + Vector3(0, 2.2, 0)), 1.3, 0.1, 0.18, PI * 1.02, PI * 1.98, 14)
	k.gem(gate + Vector3(0, 3.1, 0), 0.6, 0.18, Color(1.0, 0.78, 0.4))
	k.pennants(gate + Vector3(1.5 * side, 2.7, 0), up.call(Vector3(4.4 * side, 0, -3.2)) + Vector3.UP * 2.0, 0.9, [Color(0.90, 0.40, 0.42), Color(0.95, 0.80, 0.45), Color(0.35, 0.65, 0.72)])
	k.pennants(gate + Vector3(-1.5 * side, 2.7, 0), up.call(Vector3(-5.2 * side, 0, 1.0)) + Vector3.UP * 2.9, 0.7, [Color(0.95, 0.80, 0.45), Color(0.35, 0.65, 0.72), Color(0.90, 0.40, 0.42)])
	# The hearth with the cache in front of it.
	var hearth := up.call(Vector3(0.0, 0, -5.4)) as Vector3
	_hearth(k, hearth)
	casket(k, up.call(Vector3(0, 0, -3.75)), 0.0, Color(1.0, 0.74, 0.36))
	if has_pick("record"):
		lectern(k, up.call(Vector3(-2.9 * side, 0, 4.4)), 0.7 * side, Color(1.0, 0.78, 0.45))
	if has_pick("machine"):
		engine(k, up.call(Vector3(5.9 * side, 0, -1.6)), 0.4, Color(0.4, 1.0, 0.9))
	if has_pick("resources"):
		crate(k, up.call(Vector3(-4.4 * side, 0, -4.9)), 0.3, "box_0")
		crate(k, up.call(Vector3(6.3 * side, 0, 3.0)), -1.0, "box_1")
	k.spots["creature"] = Transform3D(Basis.IDENTITY, up.call(Vector3(3.0 * side, 0, 5.0)))
	k.spots["dock"] = Transform3D(Basis.IDENTITY, Vector3(0, 0, rim.call(PI * 0.5) - 0.35))
	k.spots["light"] = Transform3D(Basis.IDENTITY, TABLE + Vector3(0, 2.6, 0))
	# Where the four things lie before somebody brings them back.
	var lie := [Vector3(-3.7 * side, 0, -3.6), Vector3(4.0 * side, 0, 1.5), Vector3(-4.4 * side, 0, 2.6), Vector3(3.5 * side, 0, -2.4)]
	for i in 4:
		k.spots[THINGS[i]] = Transform3D(Basis(Vector3.UP, i * 1.4), up.call(lie[i]))
		_thing(k.piece(THINGS[i], k.spots[THINGS[i]]), THINGS[i])
	k.hanging(Vector3(0, -0.5, 0), 7.7, 16, 3.6)
	for i in 80:
		var a := k.any(0, TAU)
		var at := Vector3(cos(a), 0, sin(a)) * sqrt(k.rng.randf()) * 7.2
		if Vector2(at.x - TABLE.x, at.z - TABLE.z).length() < 2.6 or absf(at.x) < 1.2 and at.z > 3.0 or Vector2(at.x + 4.6 * side, at.z + 4.4).length() < 2.6 or Vector2(at.x - 4.3 * side, at.z + 4.2).length() < 2.2:
			continue
		if i % 3 == 0:
			k.tuft(up.call(at), 0.4)
		else:
			k.plants.append(up.call(at))


## A round house. The roof has fallen in on one side; the door looks at the table.
func _house(k: Kit, at: Vector3, r: float, tall: float, turn: float, warm: Color, roof: bool) -> void:
	const DOOR := 0.42
	var front := PI * 0.5 - turn
	var from := front + DOOR
	var to := front + TAU - DOOR
	k.lathe("carved", Transform3D(Basis.IDENTITY, at), [[r - 0.2, -0.4], [r + 0.3, -0.4], [r + 0.3, 0.22], [r + 0.16, 0.3], [r + 0.12, tall], [r - 0.2, tall]],
			{ "closed": true, "from": from, "to": to, "sides": 22, "bevel": 0.05, "snap": tall * (0.62 if roof else 0.3), "jag": 0.2 })
	k.lathe("wood", Transform3D(Basis.IDENTITY, at), [[0.0, 0.05], [r - 0.18, 0.05]], { "sides": 18 })
	k.solid_drum(at + Vector3.DOWN * 0.3, r - 0.1, 0.35)
	k.solid_ring(at, r, 0.4, tall, from, to)
	for s: float in [-1.0, 1.0]: # door posts
		var a := front + s * DOOR
		var foot := at + Vector3(cos(a), 0, sin(a)) * r
		k.block("beam", foot + Vector3.UP * 1.0, Vector3(0.3, 2.1, 0.4), Basis(Vector3.UP, -a), 0.03)
		if s > 0.0:
			k.lantern(foot + Vector3.UP * 1.6 + Vector3(cos(front), 0, sin(front)) * 0.45, 0.17)
	var over := at + Vector3(cos(front), 0, sin(front)) * r + Vector3.UP * 2.1
	k.block("beam", over, Vector3(0.36, 0.3, 2.3), Basis(Vector3.UP, -front), 0.04)
	if not roof: # the beams lie across each other inside
		k.block("beam", at + Vector3(0.2, 0.75, 0), Vector3(0.18, 0.2, r * 2.1), Basis.from_euler(Vector3(0.5, 0.6, 0)), 0.03)
		k.block("beam", at + Vector3(-0.3, 0.4, 0.3), Vector3(0.18, 0.2, r * 1.6), Basis.from_euler(Vector3(-0.25, -0.7, 0)), 0.03)
		k.bloom(at + Vector3(-0.5, 0.05, -0.6), 0.8, Color(0.16, 0.5, 0.42), warm)
		return
	# Rafters, and shingles on those that still stand, in rings that get narrower.
	const SPARS := 12
	var top := at + Vector3.UP * (tall + 1.9)
	var hole := front + PI + 0.9
	for i in SPARS:
		var a := front + DOOR + i * TAU / SPARS
		var out := Vector3(cos(a), 0, sin(a))
		var gone := absf(angle_difference(a, hole)) < 0.8
		var eave := at + out * (r + 0.55) + Vector3.UP * (tall - 0.35)
		k.pipe("beam", [eave, eave.lerp(top, 0.5 if gone else 0.98)], [0.09, 0.06], 5)
	for row in 5:
		var t0 := row / 5.4
		var t1 := (row + 1.25) / 5.4
		var count := 16 - row * 2
		for i in count:
			var a := front + (i + 0.5 * (row % 2)) * TAU / count
			if absf(angle_difference(a, hole)) < 0.85 + k.any(-0.2, 0.2) or k.chance(0.05):
				continue
			var half := TAU / count * 0.49
			var c := []
			for y: float in [0.0, 0.1]:
				for p: Vector2 in [Vector2(a - half, t0), Vector2(a + half, t0), Vector2(a + half, t1), Vector2(a - half, t1)]:
					var out := Vector3(cos(p.x), 0, sin(p.x))
					c.append(at + out * (r + 0.62) * (1.0 - p.y) + Vector3.UP * (tall - 0.4 + 2.25 * p.y + y + (0.08 if p.y == t0 else 0.0)))
			k.hexa("shingle", c, 0.02)
	k.gem(top + Vector3.UP * 0.35, 0.6, 0.17, Color(1.0, 0.76, 0.4))


func _low_walls(k: Kit, side: float, up: Callable) -> void:
	for i in 9: # the edge of the terrace, with steps in the middle
		var x := lerpf(-6.4, 6.4, i / 8.0)
		var at := up.call(Vector3(x, 0, -4.6)) as Vector3
		at.z = -2.75 - x * 0.1
		if absf(x) > 1.0:
			k.wall("carved", Vector3(at.x, 0.34, at.z), Vector3(1.5, k.any(0.72, 1.02), 0.5), Basis.from_euler(Vector3(0, 0.1 + k.any(-0.08, 0.08), k.any(-0.05, 0.05))), 0.09)
	for i in 3:
		k.wall("carved", Vector3(0, 0.05 + i * 0.25, -2.1 - i * 0.45), Vector3(2.3, 0.3, 0.6), Basis.IDENTITY, 0.05)
	k.solid_box(Vector3(0, 0.28, -2.45), Vector3(2.3, 0.2, 1.75), Basis(Vector3.RIGHT, 0.5)) # so that one walks up smoothly
	for i in 5: # a corner that was a garden wall
		var a := 0.35 + i * 0.2
		var p := up.call(Vector3(cos(a) * side, 0, sin(a)) * 7.0) as Vector3
		k.wall("carved", p + Vector3.UP * 0.25, Vector3(0.5, k.any(0.55, 0.95), 1.45), Basis(Vector3.UP, -a * side), 0.08)


func _tree_place(k: Kit, at: Vector3, petals: Color) -> void:
	k.tree(at, { "height": 3.7, "lean": 0.6, "spread": 1.25, "canopy": petals, "light": petals.lightened(0.4), "fruit": Color(1.0, 0.8, 0.4), "thick": 1.25 }, 0.36, 0.6)
	k.solid_drum(at, 0.4, 3.0)
	k.arc("carved", Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.15), 1.25, 0.36, 0.42, 0.4, 5.6, 16, { "jag": 0.1 })
	for i in 14: # petals on the ground
		var a := i * 2.4
		k.builder("leaf").leaf(at + Vector3(cos(a) * k.any(0.6, 2.2), 0.05, sin(a) * k.any(0.6, 2.2)), Vector3(cos(a * 3.0), 0.1, sin(a * 3.0)).normalized(), Vector3.UP, 0.2, 0.12, Color(petals.lightened(0.2), 0.0), Vector3.UP, 0.0, 1.0)


func _table(k: Kit) -> void:
	k.spots["table"] = Transform3D(Basis.IDENTITY, TABLE)
	for i in 3:
		k.block("wood", TABLE + Vector3(0, 0.82, (i - 1) * 0.4), Vector3(3.1, 0.12, 0.39), Basis.IDENTITY, 0.02)
	for x: float in [-1.1, 1.1]:
		k.block("carved", TABLE + Vector3(x, 0.38, 0), Vector3(0.34, 0.8, 0.95), Basis.IDENTITY, 0.05, 0.15)
	for s: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.RIGHT, 0.0 if s < 0.0 else 0.02)
		k.block("wood", TABLE + Vector3(0, 0.46, s * 1.15), Vector3(2.7, 0.11, 0.42), turn, 0.02)
		for x: float in [-1.0, 1.0]:
			k.block("carved", TABLE + Vector3(x, 0.2, s * 1.15), Vector3(0.26, 0.44, 0.36), Basis.IDENTITY, 0.04)
	k.solid_box(TABLE + Vector3(0, 0.25, 0), Vector3(2.7, 0.5, 2.6))
	for x: float in [-2.3, 2.3]: # two posts with lanterns above it
		var foot := TABLE + Vector3(x, 0, -0.2)
		k.pipe("beam", [foot + Vector3.DOWN * 0.2, foot + Vector3(0.05, 1.5, 0), foot + Vector3(-signf(x) * 0.2, 2.9, 0)], [0.11, 0.09, 0.07], 6)
		k.solid_drum(foot, 0.12, 2.8)
	var line := k.rope("beam", TABLE + Vector3(-2.1, 2.85, -0.2), TABLE + Vector3(2.1, 2.85, -0.2), 0.3, 0.02, 8, 4)
	for i: int in [2, 4, 6]:
		k.lantern(line[i] + Vector3.DOWN * 0.3, 0.17)


func _well(k: Kit, at: Vector3) -> void:
	k.lathe("carved", Transform3D(Basis.IDENTITY, at), [[0.62, 0.1], [0.62, -0.2], [0.95, -0.2], [0.95, 0.5], [1.05, 0.56], [1.05, 0.72], [0.62, 0.72]], { "closed": true, "corners": 8, "cuts": 2, "bevel": 0.04, "runes": [2] })
	k.water(at + Vector3.UP * 0.5, 0.75, 16)
	k.solid_drum(at, 1.0, 0.75)
	for s: float in [-1.0, 1.0]:
		k.pipe("beam", [at + Vector3(s * 0.85, 0.6, 0), at + Vector3(s * 0.8, 2.1, 0)], [0.08, 0.07], 6)
	k.block("shingle", at + Vector3(0, 2.2, 0.28), Vector3(2.2, 0.1, 0.8), Basis(Vector3.RIGHT, 0.6), 0.02)
	k.block("shingle", at + Vector3(0, 2.2, -0.28), Vector3(2.2, 0.1, 0.8), Basis(Vector3.RIGHT, -0.6), 0.02)
	k.rope("beam", at + Vector3(0, 2.1, 0), at + Vector3(0, 1.1, 0), 0.0, 0.02, 2, 4)
	k.lathe("wood", Transform3D(Basis.IDENTITY, at + Vector3(0, 0.8, 0)), [[0.0, 0.0], [0.17, 0.0], [0.21, 0.3], [0.0, 0.26]], { "sides": 10, "bevel": 0.01 })


func _hearth(k: Kit, at: Vector3) -> void:
	k.spots["hearth"] = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.5)
	for s: float in [-1.0, 1.0]:
		k.wall("carved", at + Vector3(s * 0.85, 0.65, 0), Vector3(0.5, 1.4, 0.9), Basis.IDENTITY, 0.07)
	k.wall("carved", at + Vector3(0, 0.75, -0.4), Vector3(1.5, 1.6, 0.35), Basis.IDENTITY, 0.06)
	k.block("carved", at + Vector3(0, 1.5, 0), Vector3(2.5, 0.35, 1.1), Basis.IDENTITY, 0.07)
	k.lathe("carved", Transform3D(Basis.IDENTITY, at + Vector3(0, 1.6, -0.1)), [[0.0, 0.0], [0.62, 0.0], [0.42, 1.2], [0.52, 1.3], [0.52, 1.5], [0.0, 1.5]], { "corners": 6, "cuts": 2, "snap": 1.1, "bevel": 0.05 })
	for i in 4:
		k.block("beam", at + Vector3((i - 1.5) * 0.2, 0.14 + (i % 2) * 0.12, 0.05), Vector3(0.13, 0.13, 0.75), Basis(Vector3.UP, (i % 2) * 0.7 - 0.35), 0.03)
	var fire: Kit = k.piece("fire", k.spots["hearth"])
	for i in 7:
		var a := i * 2.4
		fire.builder("leaf").leaf(Vector3(cos(a) * 0.16, -0.3, sin(a) * 0.12), (Vector3.UP + Vector3(cos(a), 0, sin(a)) * 0.22).normalized(), Vector3(cos(a), 0.1, sin(a)).normalized(), k.any(0.45, 0.8), 0.26, Color(1.0, k.any(0.45, 0.8), 0.22, 1.0), Vector3.UP, 0.03, 1.0)


static func _thing(p: Kit, what: String) -> void:
	match what:
		"bowls":
			for i in 4:
				p.lathe("gold", Transform3D(Basis.IDENTITY, Vector3([-0.55, -0.18, 0.18, 0.55][i], 0, [-0.12, 0.12, -0.12, 0.12][i])), [[0.0, 0.0], [0.09, 0.0], [0.17, 0.11], [0.14, 0.11], [0.0, 0.05]], { "sides": 12, "bevel": 0.01 })
		"jug":
			p.lathe("carved", Transform3D.IDENTITY, [[0.0, 0.0], [0.13, 0.0], [0.2, 0.18], [0.1, 0.38], [0.14, 0.48], [0.0, 0.44]], { "sides": 12, "bevel": 0.02 })
			p.arc("gold", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.18, 0.28, 0)), 0.11, 0.03, 0.04, -PI * 0.5, PI * 0.5, 8)
		"candle":
			p.lathe("gold", Transform3D.IDENTITY, [[0.0, 0.0], [0.2, 0.0], [0.2, 0.04], [0.05, 0.07], [0.05, 0.2], [0.09, 0.24], [0.0, 0.24]], { "sides": 12, "bevel": 0.01 })
			p.pipe("carved", [Vector3(0, 0.22, 0), Vector3(0, 0.5, 0)], [0.05, 0.045], 8)
			p.glow(Vector3(0, 0.58, 0), 0.055, Color(1.0, 0.72, 0.3, 1.0))
		"bread":
			p.lathe("wood", Transform3D.IDENTITY, [[0.0, 0.0], [0.24, 0.0], [0.32, 0.16], [0.28, 0.16], [0.0, 0.06]], { "sides": 14, "bevel": 0.01 })
			for i in 5:
				var a := i * TAU / 5.0
				p.builder("leaf").ball(Vector3(cos(a) * 0.14, 0.15, sin(a) * 0.14), Vector3(0.1, 0.09, 0.1), 5, 8, Color(0.98, 0.62, 0.34, 0.0), Color(0.80, 0.34, 0.24, 0.0))


# --- Setting the table ------------------------------------------------------

func _start() -> void:
	var set_: Array = []
	for thing: Variant in Save.list(state["puzzle"].get("set")):
		if thing in THINGS and not thing in set_:
			set_.append(thing)
	if set_.size() == THINGS.size() and not state["solved"]:
		set_.clear()
	var hand: Variant = state["puzzle"].get("hand", "")
	state["puzzle"] = { "set": set_, "hand": hand if hand is String and hand in THINGS and not hand in set_ else "" }
	for thing: String in THINGS:
		usable(thing, Vector3(0.9, 0.8, 0.9), func() -> String: return _thing_text(thing), func() -> void: pick_up(thing))
	usable("table", Vector3(3.2, 1.1, 1.3), _table_text, lay)


func _thing_text(thing: String) -> String:
	if state["solved"] or thing in state["puzzle"]["set"] or state["puzzle"]["hand"] == thing:
		return ""
	return "Pick up the " + String(NAMES[thing]) if state["puzzle"]["hand"] == "" else "!Your hands are full"


func pick_up(thing: String) -> void:
	if _thing_text(thing).begins_with("Pick"):
		state["puzzle"]["hand"] = thing
		sparkle(thing, "fiber")
		_show()


func _table_text() -> String:
	if state["solved"]:
		return ""
	var hand: String = state["puzzle"]["hand"]
	if hand != "":
		return "Put the %s on the table" % NAMES[hand]
	return "!Something is missing: " + ", ".join(THINGS.filter(func(t: String) -> bool: return not t in state["puzzle"]["set"]).map(func(t: String) -> String: return NAMES[t]))


func lay() -> void:
	var hand: String = state["puzzle"]["hand"]
	if state["solved"] or hand == "":
		return
	state["puzzle"]["hand"] = ""
	state["puzzle"]["set"].append(hand)
	sparkle("table", "fiber")
	_show()
	if state["puzzle"]["set"].size() == THINGS.size():
		solve()


func reset() -> void:
	if not state["solved"]:
		state["puzzle"] = { "set": [], "hand": "" }
		_show()


func _show() -> void:
	nodes["fire"].visible = state["solved"]
	for i in 4:
		var thing: String = THINGS[i]
		var node: Node3D = nodes[thing]
		var on: bool = state["solved"] or thing in state["puzzle"]["set"]
		node.visible = on or state["puzzle"]["hand"] != thing
		node.transform = Transform3D(Basis.IDENTITY, TABLE + Vector3([0.0, -1.1, 0.0, 1.1][i], 0.88, [0.28, 0.0, -0.25, 0.0][i])) if on else spots[thing]


func _animate(_delta: float) -> void:
	if state["solved"]:
		nodes["fire"].scale = Vector3(1.0, 1.0 + 0.12 * sin(_clock * 9.0) + 0.07 * sin(_clock * 23.0), 1.0)
