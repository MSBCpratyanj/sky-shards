extends "res://scripts/wrecks/wreck.gd"
## A round research station with a glass dome. Puzzle: a ray of light has to be led by two mirrors to the
## seal over the door. Each mirror turns in eight steps.

const STEPS := 8
const HEIGHT := 1.35 ## of the ray above the deck

var _rays: Array[MeshInstance3D] = []


func _plan(k: Kit) -> void:
	var hue: Color = [Color(0.2, 0.95, 0.88), Color(0.2, 0.68, 1.0), Color(0.35, 0.95, 0.5)][number % 3]
	var side := 1.0 if k.chance(0.5) else -1.0
	k.rough = 0.03
	# The deck, and below it a cone in steps with glowing bands.
	k.lathe("carved", Transform3D.IDENTITY, [[0.0, -6.9], [0.7, -6.7], [1.5, -5.7], [1.7, -5.2], [1.7, -4.7], [2.9, -4.3], [3.2, -3.5], [3.2, -3.0], [4.9, -2.6], [5.6, -1.9],
			[5.6, -1.45], [7.5, -1.2], [8.1, -0.75], [8.1, -0.42], [8.55, -0.34], [8.55, 0.0], [0.0, 0.0]], { "corners": 16, "cuts": 2, "bevel": 0.07, "runes": [3, 6, 9, 12] })
	k.solid_drum(Vector3(0, -1.2, 0), 8.45, 1.2)
	k.solid_drum(Vector3(0, -5.0, 0), 4.5, 3.8)
	k.gem(Vector3(0, -8.6, 0), 3.0, 0.62, hue)
	k.arc("gold", Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, -8.1, 0)), 1.25, 0.14, 0.22, 0.0, TAU, 28)
	for i in 4: # claws that hold it
		var out := Vector3(cos(i * PI * 0.5 + 0.4), 0, sin(i * PI * 0.5 + 0.4))
		k.pipe("gold", [out * 1.5 + Vector3.DOWN * 5.3, out * 1.75 + Vector3.DOWN * 6.8, out * 1.25 + Vector3.DOWN * 8.1], [0.12, 0.10, 0.05], 6)
	k.arc("gold", Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), 7.3, 0.12, 0.05, 0.0, TAU, 48)
	k.arc("gold", Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), 5.2, 0.10, 0.05, 0.0, TAU, 40)
	for i in 16: # inlaid rays
		if i % 4 != 0:
			var turn := Basis(Vector3.UP, i * TAU / 16.0)
			k.block("gold", turn * Vector3(0, 0.0, 6.25), Vector3(0.07, 0.04, 1.9), turn, 0.01)
	_parapet(k)
	_dome(k, side, hue)
	_mirrors(k)
	# Samples under glass, a telescope, a mast.
	var tints: Array[Color] = [hue, Color(1.0, 0.45, 0.85), Color(0.75, 0.5, 1.0), Color(1.0, 0.78, 0.35), Color(0.45, 0.75, 1.0)]
	for i in 5:
		var angle := -PI * 0.5 - side * 0.5 + side * i * 0.36
		_sample(k, Vector3(cos(angle), 0, sin(angle)) * 6.75, tints[(i + number) % 5], i != number % 5)
	_telescope(k, Vector3(6.2 * side, 0, -1.6), -side)
	_mast(k, Vector3(-6.3 * side, 0, -2.6), hue)
	casket(k, Vector3(0, 0.12, -2.4), 0.0, hue)
	if has_pick("record"):
		lectern(k, Vector3(-5.6 * side, 0, 0.6), side * 0.9, hue)
	if has_pick("machine"):
		engine(k, Vector3(5.8 * side, 0, 1.2), 0.5, tints[2])
	if has_pick("resources"):
		crate(k, Vector3(5.1 * side, 0, -4.6), 0.7, "box_0")
		crate(k, Vector3(-4.4 * side, 0, -5.4), -0.5, "box_1")
	k.spots["creature"] = Transform3D(Basis.IDENTITY, Vector3(-3.4 * side, 0, 5.6))
	k.spots["dock"] = Transform3D(Basis.IDENTITY, Vector3(0, 0, 8.4))
	k.spots["light"] = Transform3D(Basis.IDENTITY, Vector3(0, 3.0, 0.6))
	k.hanging(Vector3(0, -0.4, 0), 8.35, 16, 3.4)
	k.hanging(Vector3(0, -2.9, 0), 4.6, 8, 2.4)
	for i in 46:
		var angle := k.any(0, TAU)
		var at := Vector3(cos(angle), 0, sin(angle)) * k.any(7.35, 8.2)
		if absf(at.x) > 1.8 or at.z < 0.0:
			if i % 2 == 0:
				k.tuft(at, 0.34)
			else:
				k.plants.append(at)


## A low wall around the edge, with gaps where it has fallen.
func _parapet(k: Kit) -> void:
	var gap := k.any(3.6, 5.6)
	for i in 14:
		var from := PI * 0.5 + 0.24 + i * (TAU - 0.48) / 14.0
		var to := from + (TAU - 0.48) / 14.0
		if absf(angle_difference(from + 0.2, gap)) < 0.42: # broken off, only stones are left
			k.block("carved", Vector3(cos(from), 0.02, sin(from)) * 8.0 + Vector3.UP * 0.12, Vector3(0.5, 0.3, 0.7), Basis.from_euler(Vector3(k.any(-0.2, 0.2), k.any(0, 6), 0.15)), 0.06)
			continue
		var tall := 0.62 if i % 5 != 2 else 0.34
		k.arc("carved", Transform3D(Basis.IDENTITY, Vector3(0, tall * 0.5, 0)), 8.2, 0.36, tall, from + 0.02, to - 0.02, 5, { "jag": 0.12 })
		k.solid_ring(Vector3.ZERO, 8.2, 0.36, tall, from, to)
		if tall > 0.5 and i % 2 == 0:
			var at := Vector3(cos(from), 0, sin(from)) * 8.2
			k.lathe("carved", Transform3D(Basis.IDENTITY, at), [[0.0, 0.0], [0.3, 0.0], [0.3, 0.7], [0.36, 0.78], [0.36, 0.9], [0.2, 1.0], [0.0, 1.0]], { "corners": 6, "bevel": 0.03 })
			k.glow(at + Vector3.UP * 1.1, 0.1, Color(0.4, 1.0, 0.9, 0.9))


func _dome(k: Kit, side: float, hue: Color) -> void:
	var mid := Vector3(0, 0, -1.9)
	const R := 3.9
	const DOOR := 0.36
	var from := PI * 0.5 + DOOR
	var to := PI * 2.5 - DOOR
	k.arc("carved", Transform3D(Basis.IDENTITY, mid + Vector3.UP * 0.45), R, 0.5, 0.9, from, to, 26)
	k.arc("gold", Transform3D(Basis.IDENTITY, mid + Vector3.UP * 0.94), R, 0.42, 0.1, from, to, 30)
	k.solid_ring(mid, R, 0.5, 1.0, from, to)
	# Two pillars and an arch with the seal that waits for the light.
	for s: float in [-1.0, 1.0]:
		var at := mid + Vector3(s * R * sin(DOOR), 0, R * cos(DOOR))
		k.lathe("carved", Transform3D(Basis.IDENTITY, at), [[0.0, 0.0], [0.46, 0.0], [0.46, 0.2], [0.34, 0.3], [0.3, 1.0], [0.3, 1.5], [0.28, 2.1], [0.4, 2.25], [0.4, 2.45], [0.0, 2.45]], { "corners": 8, "runes": [4], "bevel": 0.035 })
		k.solid_drum(at, 0.36, 2.4)
	var front := mid + Vector3(0, 2.3, R * cos(DOOR))
	k.arc("carved", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), front), 1.4, 0.42, 0.5, PI + 0.05, TAU - 0.05, 12)
	k.arc("gold", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), front), 1.15, 0.10, 0.16, PI + 0.05, TAU - 0.05, 12)
	k.spots["seal"] = Transform3D(Basis.IDENTITY, front + Vector3(0, 1.1, 0.42))
	k.arc("gold", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), front + Vector3(0, 1.1, 0.3)), 0.36, 0.08, 0.1, 0.0, TAU, 18)
	var seal: Kit = k.piece("seal", k.spots["seal"])
	seal.gem(Vector3.ZERO, 0.62, 0.2, hue)
	# Ribs and what is left of the glass between them.
	const RIBS := 11
	var hole := k.rng.randi_range(4, 7)
	for i in RIBS:
		var angle := lerpf(from, to, float(i) / (RIBS - 1))
		var out := Vector3(cos(angle), 0, sin(angle))
		var broken := i == hole or i == hole + 1
		var points := PackedVector3Array()
		var radii := PackedFloat32Array()
		for n in 9 if not broken else 4 + i - hole:
			var up := n / 8.0 * 1.38
			points.append(mid + Vector3.UP * (0.95 + sin(up) * R * 0.92) + out * cos(up) * R)
			radii.append(lerpf(0.10, 0.07, n / 8.0))
		k.pipe("gold", points, radii, 6)
		if i == RIBS - 1:
			break
		var next := lerpf(from, to, (i + 1.0) / (RIBS - 1))
		for n in 6:
			if i in [hole - 1, hole, hole + 1] and n > k.rng.randi_range(0, 2) or k.chance(0.08):
				continue
			var corner := []
			for c: Vector2 in [Vector2(angle, n), Vector2(next, n), Vector2(next, n + 1), Vector2(angle, n + 1)]:
				var up := c.y / 6.0 * 1.38
				corner.append(mid + Vector3.UP * (0.95 + sin(up) * R * 0.92) + Vector3(cos(c.x), 0, sin(c.x)) * cos(up) * R * 0.985)
			var normal: Vector3 = (corner[0] + corner[2] - mid * 2.0).normalized()
			var ids := []
			for c: Vector3 in corner:
				ids.append(k._vert("glass", c, normal, Vector3.UP, Color.WHITE, Vector2(c.x + c.z, c.y)))
			k._quad("glass", ids, corner, normal)
	k.arc("gold", Transform3D(Basis.IDENTITY, mid + Vector3.UP * (0.95 + sin(1.38) * R * 0.92)), 0.78, 0.16, 0.18, 0.0, TAU, 20)
	k.gem(mid + Vector3.UP * 5.5, 1.1, 0.3, hue)
	# Rings that still turn above the cache.
	for i in 3:
		var ring: Kit = k.piece("ring_%d" % i, Transform3D(Basis.from_euler(Vector3(0.5 + i * 0.5, 0, i * 0.7)), mid + Vector3.UP * 2.75))
		ring.arc("gold", Transform3D.IDENTITY, 1.35 - i * 0.3, 0.09, 0.07, 0.0, TAU, 32)
		ring.gem(Vector3(1.35 - i * 0.3, 0, 0), 0.34, 0.1, [hue, Color(1.0, 0.72, 0.35), Color(0.8, 0.55, 1.0)][i])
	# Something grew through the hole.
	var angle := lerpf(from, to, (hole + 0.5) / (RIBS - 1))
	var foot := mid + Vector3(cos(angle), 0, sin(angle)) * (R + 0.75)
	k.tree(foot, { "height": 2.9, "lean": 0.5, "spread": 0.82, "canopy": Color(0.42, 0.72, 0.86), "light": Color(0.70, 0.95, 0.92), "fruit": Color(1.0, 0.75, 0.4) }, 0.3, -angle + PI)
	k.solid_drum(foot, 0.3, 2.4)
	for i in 5:
		var a := angle + k.any(-0.7, 0.7)
		var p := mid + Vector3(cos(a), 0, sin(a)) * (R + 0.28)
		k.vine([p, p + Vector3.UP * 0.8 - Vector3(cos(a), 0, sin(a)) * 0.2, p + Vector3.UP * k.any(1.3, 2.2) - Vector3(cos(a), 0, sin(a)) * k.any(0.4, 0.8)], Color(0.16, 0.5, 0.44), 0.2, Color(0, 0, 0, 0))


## The lamp and the two mirrors. The ray goes lamp, mirror_0, mirror_1, seal.
func _mirrors(k: Kit) -> void:
	k.spots["lamp"] = Transform3D(Basis.IDENTITY, Vector3(-6.3, 0, 2.6))
	k.spots["mirror_0"] = Transform3D(Basis.IDENTITY, Vector3(-3.2, 0, 6.2))
	k.spots["mirror_1"] = Transform3D(Basis.IDENTITY, Vector3(4.6, 0, 4.7))
	var stand := [[0.0, -0.05], [0.44, -0.05], [0.44, 0.14], [0.28, 0.24], [0.2, 0.5], [0.17, 0.74], [0.28, 0.84], [0.0, 0.84]]
	for name_: String in ["lamp", "mirror_0", "mirror_1"]:
		k.lathe("carved", k.spots[name_], stand, { "corners": 8, "bevel": 0.03 })
	var lamp := k.spots["lamp"].origin as Vector3 + Vector3.UP * HEIGHT
	k.gem(lamp, 0.62, 0.2, Color(0.75, 1.0, 0.95))
	k.arc("gold", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.FORWARD, 0.6), lamp), 0.38, 0.07, 0.1, 0.0, TAU, 18)
	for i in 2:
		var mirror: Kit = k.piece("mirror_%d" % i, k.spots["mirror_%d" % i] * Transform3D(Basis.IDENTITY, Vector3.UP * HEIGHT))
		k.spots["mirror_%d_stand" % i] = k.spots["mirror_%d" % i]
		var upright := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO) # its face looks along -z
		mirror.lathe("glass", upright, [[0.0, 0.03], [0.43, 0.03]], { "sides": 20 })
		mirror.lathe("metal", upright, [[0.0, -0.06], [0.42, -0.06], [0.42, 0.0], [0.0, 0.0]], { "sides": 20, "bevel": 0.01 })
		mirror.arc("gold", upright, 0.46, 0.09, 0.14, 0.0, TAU, 24)
		mirror.block("gold", Vector3(0, -0.5, 0.0), Vector3(0.1, 0.12, 0.1), Basis.IDENTITY, 0.01)
		mirror.gem(Vector3(0, 0.6, 0), 0.2, 0.07, Color(1.0, 0.75, 0.35))


func _sample(k: Kit, at: Vector3, color: Color, glass: bool) -> void:
	k.lathe("carved", Transform3D(Basis.IDENTITY, at), [[0.0, 0.0], [0.4, 0.0], [0.4, 0.12], [0.26, 0.2], [0.24, 0.62], [0.36, 0.72], [0.36, 0.82], [0.0, 0.82]], { "corners": 6, "bevel": 0.03 })
	k.solid_drum(at, 0.36, 1.3)
	k.cluster(at + Vector3.UP * 0.86, 0.3, color, Vector3.UP, 5)
	if glass:
		k.lathe("glass", Transform3D(Basis.IDENTITY, at), [[0.33, 0.83], [0.33, 1.25], [0.22, 1.46], [0.0, 1.54]], { "sides": 12, "bevel": 0.05 })
		k.arc("gold", Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.85), 0.33, 0.05, 0.05, 0.0, TAU, 14)


func _telescope(k: Kit, at: Vector3, side: float) -> void:
	k.lathe("carved", Transform3D(Basis.IDENTITY, at), [[0.0, 0.0], [0.95, 0.0], [0.95, 0.2], [0.72, 0.32], [0.5, 0.9], [0.42, 1.2], [0.0, 1.2]], { "corners": 8, "bevel": 0.04 })
	k.solid_drum(at, 0.75, 1.6)
	var way := Vector3(side * -0.45, 0.72, -0.55).normalized()
	var turn := Basis(Quaternion(Vector3.UP, way))
	var tube := Transform3D(turn, at + Vector3.UP * 1.75)
	for s: float in [-1.0, 1.0]:
		k.block("gold", at + Vector3(0, 1.5, 0) + turn.x * s * 0.42, Vector3(0.12, 0.8, 0.26), Basis.IDENTITY, 0.02)
	k.lathe("metal", tube, [[0.0, -1.2], [0.2, -1.2], [0.24, -0.9], [0.3, -0.85], [0.3, 0.5], [0.38, 0.6], [0.38, 1.9], [0.32, 1.9], [0.3, 1.5], [0.0, 1.5]], { "sides": 14, "bevel": 0.02 })
	for y: float in [-0.8, 0.5, 1.85]:
		k.arc("gold", tube * Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), 0.34 if y < 1.0 and y > 0.0 else (0.41 if y > 1.0 else 0.27), 0.09, 0.12, 0.0, TAU, 16)
	k.lathe("glass", tube, [[0.36, 1.7], [0.2, 1.8], [0.0, 1.83]], { "sides": 14 })


func _mast(k: Kit, at: Vector3, hue: Color) -> void:
	var broken := number % 2 == 0
	var profile := [[0.0, 0.0], [0.62, 0.0], [0.62, 0.22], [0.42, 0.34], [0.34, 1.5], [0.34, 2.0], [0.28, 3.4], [0.36, 3.5], [0.36, 3.7], [0.2, 4.4], [0.0, 4.4]]
	k.lathe("carved", Transform3D(Basis(Vector3.FORWARD, 0.07), at), profile, { "corners": 6, "cuts": 2, "runes": [4], "bevel": 0.04, "snap": 2.2 if broken else INF })
	k.solid_drum(at, 0.42, 3.0)
	if broken:
		k.block("carved", at + Vector3(0.9, 0.2, 0.7), Vector3(0.5, 0.45, 1.0), Basis.from_euler(Vector3(0.2, 0.8, 0.3)), 0.06)
		k.gem(at + Vector3(0.1, 3.5, 0), 0.7, 0.2, hue)
	else:
		k.gem(at + Vector3(0.35, 5.3, 0), 1.1, 0.26, hue)
		k.arc("gold", Transform3D(Basis(Vector3.RIGHT, 0.3), at + Vector3(0.35, 5.25, 0)), 0.55, 0.08, 0.1, 0.0, TAU, 20)


# --- Light and mirrors ------------------------------------------------------

func _start() -> void:
	for i in 3:
		_hovering.append([nodes["ring_%d" % i], nodes["ring_%d" % i].position.y, i * 2.0, 0.22 + i * 0.13])
	_hovering.append([nodes["seal"], nodes["seal"].position.y, 0.0, 0.5])
	var saved: Array = Save.list(state["puzzle"].get("mirrors"))
	var turns := []
	for i in 2: # they never start in the right place
		var step := int(Save.number(saved[i], -1)) if i < saved.size() else -1
		turns.append(step if step >= 0 and step < STEPS else _first(i))
	state["puzzle"] = { "mirrors": turns if turns != [0, 0] or state["solved"] else [_first(0), _first(1)] }
	for i in 2:
		usable("mirror_%d_stand" % i, Vector3(0.95, 1.9, 0.95), func() -> String: return "" if state["solved"] else "Turn the mirror", func() -> void: turn_mirror(i))
	for i in 3:
		_rays.append(ray(Color(0.45, 1.0, 0.9)))
		add_child(_rays[i])


func _first(i: int) -> int:
	return 2 + posmod(number / (i + 1), STEPS - 3)


func reset() -> void:
	if not state["solved"]:
		state["puzzle"]["mirrors"] = [_first(0), _first(1)]
		_show()


## Step 0 is the right one, but nothing tells that except the ray.
func turn_mirror(i: int) -> void:
	if state["solved"]:
		return
	state["puzzle"]["mirrors"][i] = posmod(int(state["puzzle"]["mirrors"][i]) + 1, STEPS)
	sparkle("mirror_%d" % i, "stone")
	_show()
	if state["puzzle"]["mirrors"] == [0, 0]:
		solve()


func _point(name_: String) -> Vector3:
	return spots[name_].origin * Vector3(1, 0, 1) + Vector3.UP * (HEIGHT if name_ != "seal" else spots["seal"].origin.y)


func _show() -> void:
	var stops := ["lamp", "mirror_0", "mirror_1", "seal"]
	aim_ray(_rays[0], _point("lamp"), _point("mirror_0"))
	var lit := true
	for i in 2:
		var here := _point(stops[i + 1])
		var next := _point(stops[i + 2])
		var step := 0 if state["solved"] else int(state["puzzle"]["mirrors"][i])
		var way := (next - here).rotated(Vector3.UP, step * TAU / STEPS)
		var in_ := (_point(stops[i]) - here).normalized()
		var face := in_ + way.normalized()
		var mirror: Node3D = nodes["mirror_%d" % i]
		if face.length() > 0.05:
			mirror.basis = Basis.looking_at(face.normalized())
		else: # straight through: it stands edge on
			mirror.basis = Basis.looking_at(in_.cross(Vector3.UP).normalized())
		_rays[i + 1].visible = lit
		aim_ray(_rays[i + 1], here, here + way.normalized() * (way.length() if step == 0 else 5.0))
		lit = lit and step == 0
	nodes["seal"].scale = Vector3.ONE * (1.5 if state["solved"] else 1.0)
