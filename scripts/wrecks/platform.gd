extends "res://scripts/wrecks/wreck.gd"
## A broken energy platform: a six sided deck in pieces around a cracked core, under half of a great
## ring. Puzzle: three lamps blink in an order; the breakers below them have to be switched on in it.

const PLACES := [Vector3(-4.7, 0, 3.0), Vector3(0.0, 0, -5.6), Vector3(4.7, 0, 3.0)]
const BLINK := 0.75 ## seconds per lamp
const AMBER := Color(1.0, 0.62, 0.22)

var _order: Array[int] = []
var _rays: Array[MeshInstance3D] = []


func _plan(k: Kit) -> void:
	var hue: Color = [Color(0.15, 0.85, 1.0), Color(0.25, 0.5, 1.0), Color(0.25, 1.0, 0.65)][number % 3]
	k.rough = 0.035
	# The middle, with the shaft of the core below it.
	k.lathe("carved", Transform3D.IDENTITY, [[0.0, -5.2], [0.9, -5.0], [1.3, -4.2], [1.3, -3.4], [2.2, -2.9], [2.5, -2.0], [2.5, -1.4], [4.6, -1.0], [5.0, -0.6], [5.0, 0.0], [0.0, 0.0]],
			{ "corners": 6, "cuts": 4, "bevel": 0.08, "runes": [2, 5], "soft": 0.03 })
	k.solid_drum(Vector3(0, -1.0, 0), 4.75, 1.0)
	k.solid_drum(Vector3(0, -4.0, 0), 2.4, 3.0)
	k.gem(Vector3(0, -6.8, 0), 2.4, 0.5, hue)
	# Six pieces around it. One hangs lower, one has broken in two.
	var low := 1 + number % 2 * 3 # never the piece where the bridge arrives
	for i in 6:
		var angle := (i + 0.5) * TAU / 6.0
		var out := Vector3(cos(angle), 0, sin(angle))
		var drop := 0.0
		var tip := 0.0
		if i == low:
			drop = -0.32
			tip = 0.05
		_chunk(k, out, angle, drop, tip, i == (low + 3) % 6 and i != 1, hue)
	k.arc("gold", Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), 4.3, 0.12, 0.05, 0.0, TAU, 36)
	k.arc("metal", Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0)), 2.1, 0.5, 0.08, 0.0, TAU, 30)
	_core(k, hue)
	_ring_above(k, hue)
	for i in 3:
		_breaker(k, i)
	casket(k, Vector3(2.7, 0.0, -2.7), -0.75, hue)
	if has_pick("record"):
		lectern(k, Vector3(-3.4, 0, -1.9), 1.1, hue)
	if has_pick("machine"):
		engine(k, Vector3(-1.9, 0, 4.0), 0.3, AMBER)
	if has_pick("resources"):
		crate(k, Vector3(3.9, 0, 0.6), PI * 0.5, "box_0")
		crate(k, Vector3(-3.7, 0, 0.3), -0.8, "box_1")
	k.spots["creature"] = Transform3D(Basis.IDENTITY, Vector3(2.4, 0, 3.4))
	k.spots["dock"] = Transform3D(Basis.IDENTITY, Vector3(0, 0, 8.0))
	k.spots["light"] = Transform3D(Basis.IDENTITY, Vector3(0, 3.2, 0))
	for i in 9: # moss and ferns have come back into the joints
		var angle := (i % 6) * TAU / 6.0 + k.any(-0.05, 0.05)
		var at := Vector3(cos(angle), 0, sin(angle)) * k.any(5.2, 6.8)
		k.bloom(at, 0.42, Color(0.18, 0.44, 0.46), Color(0.55, 0.75, 1.0) if i % 3 == 0 else Color(0, 0, 0, 0))
		k.tuft(at + Vector3(0.3, 0, 0.2), 0.32, Color(0.28, 0.55, 0.52))
	k.hanging(Vector3(0, -0.3, 0), 4.9, 9, 2.6)


## One of the outer pieces, from 5.1 to 7.9 m.
func _chunk(k: Kit, out: Vector3, angle: float, drop: float, tip: float, split: bool, hue: Color) -> void:
	var turn := Basis(Vector3.UP, PI * 0.5 - angle) # its z looks outwards
	var lean := turn * Basis(Vector3.RIGHT, tip)
	var place := Transform3D(lean, Vector3.UP * drop)
	var near := 5.02 * cos(PI / 6.0)
	var far := 7.95 * cos(PI / 6.0) + 0.3
	var halves := [[-1.0, 1.0]] if not split else [[-1.0, -0.12], [0.2, 0.72]]
	for part: Array in halves:
		var c := []
		for y: float in [-0.62, 0.0]:
			for p: Vector2 in [Vector2(part[0], near), Vector2(part[1], near), Vector2(part[1], far), Vector2(part[0], far)]:
				var half: float = p.y * tan(PI / 6.0) - 0.16
				var shrink := 0.86 if y < -0.1 else 1.0
				c.append(place * Vector3(p.x * half * shrink, y, p.y - (0.35 if y < -0.1 and p.y > 6.0 else 0.0)))
		k.hexa("carved", c, 0.08)
		var mid: float = (part[0] + part[1]) * 0.5
		var wide: float = (part[1] - part[0]) * 3.2
		k.solid_box(place * Vector3(mid * 3.4, -0.3, (near + far) * 0.5 + 0.02), Vector3(wide, 0.6, far - near + 0.12), lean)
		k.block("metal", place * Vector3(mid * 3.5, 0.015, 5.7), Vector3(wide * 0.62, 0.05, 1.5), lean, 0.015)
		for s: float in [-0.5, 0.5]:
			k.block("gold", place * Vector3(mid * 3.5 + s * wide * 0.72, 0.02, 5.7), Vector3(0.08, 0.07, 1.6), lean, 0.012)
	if split: # what broke off floats beside it
		var at := place * Vector3(3.3, -0.9, 7.4)
		k.block("carved", at, Vector3(1.3, 0.55, 1.1), lean * Basis.from_euler(Vector3(0.4, 0.5, 0.3)), 0.09)
		k.block("carved", at + Vector3(0.6, -1.3, 0.5), Vector3(0.6, 0.4, 0.5), Basis.from_euler(Vector3(0.9, 0.1, 0.6)), 0.06)
	# Under each piece a crystal, dark where the piece has sunk.
	k.lathe("metal", place * Transform3D(Basis.IDENTITY, Vector3(0, -1.05, 5.8)), [[0.0, 0.0], [0.3, 0.0], [0.62, 0.45], [0.0, 0.45]], { "sides": 10, "bevel": 0.03 })
	k.gem(place * Vector3(0, -1.75, 5.8), 1.3, 0.3, hue if drop == 0.0 else hue.darkened(0.55))
	# Posts and a chain along the edge, but not at the bridge.
	if absf(out.x) > 0.1 or out.z < 0.0:
		for s: float in [-0.92, 0.92]:
			if split and s > 0.0:
				continue
			var foot := place * Vector3(s * (far * tan(PI / 6.0) - 0.4), 0.0, far - 0.3)
			k.lathe("carved", Transform3D(lean, foot), [[0.0, -0.05], [0.22, -0.05], [0.2, 0.7], [0.27, 0.78], [0.27, 0.92], [0.0, 1.0]], { "corners": 6, "bevel": 0.03 })
			k.glow(foot + Vector3.UP * 1.08, 0.08, Color(AMBER, 0.9))
		if not split:
			var reach := far * tan(PI / 6.0) - 0.4
			k.rope("metal", place * Vector3(-reach * 0.92, 0.75, far - 0.3), place * Vector3(reach * 0.92, 0.75, far - 0.3), 0.28, 0.035, 8, 5)
			k.solid_box(place * Vector3(0, 0.5, far - 0.25), Vector3(reach * 1.9, 1.0, 0.16), lean)


func _core(k: Kit, hue: Color) -> void:
	k.lathe("carved", Transform3D.IDENTITY, [[1.75, -0.05], [1.75, 0.3], [1.5, 0.42], [1.3, 0.42], [1.25, 0.1], [0.0, 0.1]], { "corners": 6, "cuts": 3, "bevel": 0.04, "runes": [1] })
	k.solid_drum(Vector3.ZERO, 1.6, 0.5)
	k.solid_drum(Vector3.ZERO, 1.0, 4.0)
	for i in 3: # claws of metal that held the crystal
		var a := i * TAU / 3.0 + 0.3
		var out := Vector3(cos(a), 0, sin(a))
		var points := PackedVector3Array([out * 1.45 + Vector3.UP * 0.3, out * 1.75 + Vector3.UP * 1.3, out * 1.6 + Vector3.UP * 2.4, out * 1.05 + Vector3.UP * 3.3])
		if i == number % 3:
			points.resize(3)
		k.pipe("metal", points, [0.2, 0.17, 0.13, 0.07], 7)
		k.arc("gold", Transform3D(Basis.IDENTITY, out * 1.74 + Vector3.UP * 1.3), 0.19, 0.06, 0.16, 0.0, TAU, 12)
	# The crystal itself: one half is still up, the other has slid off it.
	k.gem(Vector3(0, 2.1, 0), 3.0, 0.78, hue)
	k.gem(Vector3(0.75, 3.75, 0.25), 1.1, 0.42, hue.lightened(0.1), Basis(Vector3.BACK, -0.55))
	for i in 5:
		var a := i * 1.31 + number
		k.gem(Vector3(cos(a) * 1.35, 2.7 + sin(i * 2.0) * 0.9, sin(a) * 1.35), k.any(0.25, 0.5), 0.1, hue, Basis.from_euler(Vector3(i, i * 0.7, 0)))


## The ring that stood upright around the core. Its top half is mostly gone.
func _ring_above(k: Kit, hue: Color) -> void:
	var tilt := Basis(Vector3.UP, 0.5 if number % 2 == 0 else -0.5) * Basis(Vector3.RIGHT, PI * 0.5)
	var at := Transform3D(tilt, Vector3(0, 2.6, 0))
	const R := 5.7
	for part: Array in [[PI * 1.02, PI * 1.62, 16], [PI * 1.70, PI * 1.98, 8]]:
		var shift := Transform3D(Basis.IDENTITY, Vector3.ZERO)
		if part[2] == 8: # this piece floats a little out of line
			shift = Transform3D(Basis(Vector3.UP, 0.05), Vector3(0.2, 0.1, 0.25))
		k.lathe("carved", at * shift, [[R - 0.45, -0.42], [R + 0.35, -0.42], [R + 0.5, 0.0], [R + 0.35, 0.42], [R - 0.45, 0.42]],
				{ "closed": true, "from": part[0], "to": part[1], "sides": part[2], "bevel": 0.07, "runes": [4], "jag": 0.4 })
		k.arc("gold", at * shift, R + 0.1, 0.12, 0.98, part[0] + 0.03, part[1] - 0.03, part[2])
	for i in 7: # and these pieces have left it
		var a := PI * 1.66 + (i - 3) * 0.05
		var p := at * (Vector3(cos(a), 0, sin(a)) * (R + 0.3 * sin(i * 2.0)) + Vector3(0, sin(i * 5.0) * 0.6, 0))
		k.block("carved", p, Vector3(k.any(0.2, 0.5), k.any(0.2, 0.4), k.any(0.2, 0.5)), Basis.from_euler(Vector3(i, i * 2.0, 0)), 0.05)
	for s: float in [-1.0, 1.0]: # its two feet
		var foot := at * (Vector3(s * R, 0, 0))
		foot.y = 0.0
		k.lathe("carved", Transform3D(Basis(Vector3.UP, 0.4), foot), [[0.0, -0.05], [0.95, -0.05], [0.95, 0.5], [0.7, 0.75], [0.62, 1.7], [0.75, 1.85], [0.75, 2.3], [0.0, 2.3]], { "corners": 6, "cuts": 2, "bevel": 0.06, "runes": [3] })
		k.solid_drum(foot, 0.75, 2.4)
		k.gem(foot + Vector3.UP * 3.0, 0.5, 0.16, hue)


## Lever on a post, a lamp on a mast above it and a cable to the core.
func _breaker(k: Kit, i: int) -> void:
	var at: Vector3 = PLACES[i]
	var yaw := atan2(at.x, at.z)
	var turn := Basis(Vector3.UP, yaw)
	k.spots["breaker_%d" % i] = Transform3D(turn, at)
	k.lathe("metal", Transform3D(turn, at), [[0.0, -0.05], [0.5, -0.05], [0.5, 0.15], [0.36, 0.25], [0.32, 0.85], [0.42, 0.95], [0.42, 1.1], [0.0, 1.1]], { "corners": 6, "bevel": 0.03 })
	k.block("gold", at + turn * Vector3(0, 0.6, 0.33), Vector3(0.12, 0.62, 0.06), turn, 0.015)
	k.block("gold", at + turn * Vector3(0, 0.6, -0.33), Vector3(0.12, 0.62, 0.06), turn, 0.015)
	var mast := at + turn * Vector3(0, 0, 0.55)
	k.pipe("metal", [mast, mast + Vector3.UP * 1.6, mast + Vector3.UP * 2.6 + turn * Vector3(0, 0, -0.35)], [0.1, 0.08, 0.06], 7)
	k.spots["bulb_%d" % i] = Transform3D(Basis.IDENTITY, mast + Vector3.UP * 2.75 + turn * Vector3(0, 0, -0.4))
	k.arc("gold", k.spots["bulb_%d" % i], 0.3, 0.06, 0.1, 0.0, TAU, 14)
	k.lathe("metal", k.spots["bulb_%d" % i], [[0.34, 0.2], [0.3, 0.28], [0.0, 0.44]], { "sides": 12, "bevel": 0.01 })
	k.solid_drum(mast, 0.12, 2.6)
	for on: String in ["off", "on"]: # two bulbs, only one of them is shown
		var bulb: Kit = k.piece("bulb_%d_%s" % [i, on], k.spots["bulb_%d" % i])
		bulb.glow(Vector3.ZERO, 0.24, Color(0.32, 0.22, 0.16, 0.05) if on == "off" else Color(AMBER, 1.0))
	var done: Kit = k.piece("bulb_%d_done" % i, k.spots["bulb_%d" % i])
	done.glow(Vector3.ZERO, 0.26, Color(0.3, 1.0, 0.92, 1.0))
	var lever: Kit = k.piece("lever_%d" % i, Transform3D(turn, at + Vector3.UP * 1.1))
	lever.pipe("gold", [Vector3.ZERO, Vector3.UP * 0.55], [0.06, 0.045], 7)
	lever.gem(Vector3.UP * 0.7, 0.34, 0.12, AMBER)
	var inside := at.normalized() * 1.7
	var points := PackedVector3Array()
	for n in 9:
		var t := n / 8.0
		points.append((at * 0.94).lerp(inside, t) + at.normalized().cross(Vector3.UP) * sin(t * TAU) * 0.35 + Vector3.UP * (0.06 + 0.3 * smoothstep(0.85, 1.0, t)))
	k.pipe("metal", points, PackedFloat32Array([0.07, 0.07, 0.07, 0.07, 0.07, 0.07, 0.07, 0.07, 0.07]), 6)


# --- The breakers -----------------------------------------------------------

func _start() -> void:
	var all := [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
	_order.assign(all[absi(number) % 6])
	state["puzzle"] = { "on": clampi(int(Save.number(state["puzzle"].get("on"), 0)), 0, 2) }
	for i in 3:
		usable("breaker_%d" % i, Vector3(1.0, 1.9, 1.0), func() -> String: return "" if state["solved"] or _is_on(i) else "Switch the breaker on", func() -> void: switch(i))
		_rays.append(ray(Color(0.4, 0.95, 1.0), 0.1))
		add_child(_rays[i])
		aim_ray(_rays[i], spots["bulb_%d" % i].origin, Vector3(0, 2.9, 0))


## The order in which the lamps blink, for tests.
func order() -> Array[int]:
	return _order


func _is_on(i: int) -> bool:
	return _order.find(i) < int(state["puzzle"]["on"])


func switch(i: int) -> void:
	if state["solved"] or _is_on(i):
		return
	sparkle("breaker_%d" % i, "crystal")
	if _order[int(state["puzzle"]["on"])] == i:
		state["puzzle"]["on"] = int(state["puzzle"]["on"]) + 1
	else:
		state["puzzle"]["on"] = 0
		tell(rules["wrong"])
	_clock = 0.0
	_show()
	if int(state["puzzle"]["on"]) == 3:
		solve()


func reset() -> void:
	if not state["solved"]:
		state["puzzle"]["on"] = 0
		_show()


func _show() -> void:
	for i in 3:
		var on := bool(state["solved"]) or _is_on(i)
		nodes["bulb_%d_done" % i].visible = on
		nodes["bulb_%d_on" % i].visible = false
		nodes["bulb_%d_off" % i].visible = not on
		nodes["lever_%d" % i].basis = spots["breaker_%d" % i].basis * Basis(Vector3.RIGHT, 0.75 if on else -0.75)
		_rays[i].visible = on


## One lamp after the other, then a longer pause so that one sees where it begins.
func _animate(_delta: float) -> void:
	if state["solved"]:
		return
	var beat := int(_clock / BLINK) % 6
	var lit := fmod(_clock, BLINK) < BLINK * 0.7
	for i in 3:
		if not _is_on(i):
			var shine_ := lit and beat < 3 and _order[beat] == i
			if nodes["bulb_%d_on" % i].visible != shine_:
				nodes["bulb_%d_on" % i].visible = shine_
				nodes["bulb_%d_off" % i].visible = not shine_
