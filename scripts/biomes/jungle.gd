extends RefCounted
## The dense jungle: giants on fins of root with lianas in their crowns, trees that stand on stilts, tree ferns, leaves as
## large as a door, and what is left of a temple. See scripts/biomes/biomes.gd. Resin runs out of the golden resin trees.

const Props = preload("res://scripts/world/world_props.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Carving = preload("res://scripts/biomes/carving.gd")

const LOOKS := {
	"Mother Tree": ["crown", [Color(0.24, 0.56, 0.30), Color(0.30, 0.60, 0.28), Color(0.20, 0.50, 0.32)], 9.0],
	"Strangler Tree": ["crown", [Color(0.28, 0.62, 0.32), Color(0.38, 0.66, 0.30)], 4.4],
	"Resin Tree": ["crown", [Color(0.80, 0.68, 0.28)], 3.4],
	"Tree Fern": ["pine", [Color(0.40, 0.74, 0.34)], 2.6],
	"Mossy Boulder": ["stone", [Color(0.52, 0.62, 0.48)], 1.5],
	"Old Temple": ["stone", [Color(0.72, 0.74, 0.60)], 15.0],
	"Temple Stone": ["stone", [Color(0.72, 0.74, 0.60)], 1.6],
	"Stone Face": ["stone", [Color(0.72, 0.74, 0.60)], 3.6],
}
const STONE := Color(0.96, 0.98, 0.90, 0.0)
const WORN := Color(0.70, 0.74, 0.64, 0.0)
const DEEP := Color(0.42, 0.48, 0.42, 0.0)
const FIRST := 7100


static func kinds(_world: Node3D) -> Dictionary:
	var giants: Array[Dictionary] = []
	for i in 3:
		var n := FIRST + i
		var crown := []
		var near := giant(n, 1.0, 1.0, crown)
		giants.append({ "near": near, "full": 50.0, "outline": 140.0, "far": giant(n, 0.34), "shadow": giant(n, 0.12, 0.94), "distant": giant(n, 0.16), "contact": 5.0, "crown": crown, "reach": 9.0,
				"mass": Props.mass(Vector3(0, 19.0, 0), crown, _greens(n)[0], _greens(n)[1], 1.5, false, Color(0.40, 0.34, 0.24, 0.0)), "shapes": Carving.solid(trunk_shape(n)) })
	var stranglers: Array[Dictionary] = []
	for i in 3:
		var n := FIRST + 10 + i
		var crown := []
		var near := strangler(n, 1.0, 1.0, crown)
		stranglers.append({ "near": near, "full": 46.0, "outline": 105.0, "far": strangler(n, 0.32), "shadow": strangler(n, 0.16, 0.9), "distant": strangler(n, 0.11), "contact": 1.8, "crown": crown,
				"mass": Props.mass(Vector3(0, 7.0, 0), crown, _greens(n)[0], _greens(n)[1], 0.5, false, Color(0.40, 0.34, 0.24, 0.0)), "shapes": Carving.column(0.9, 5.0) })
	var resins: Array[Dictionary] = []
	for i in 2:
		var n := FIRST + 20 + i
		var crown := []
		var near := resin_tree(n, 1.0, 1.0, crown)
		resins.append({ "near": near, "far": resin_tree(n, 0.36), "shadow": resin_tree(n, 0.2, 0.9), "distant": resin_tree(n, 0.14), "contact": 1.2, "glow": Color(1.0, 0.66, 0.22),
				"mass": Props.mass(Vector3(0, 6.6, 0), crown, Color(0.44, 0.46, 0.12), Color(0.94, 0.80, 0.30), 0.5, false, Color(0.40, 0.34, 0.24, 0.0)), "shapes": Carving.column(0.6, 5.0) })
	var ferns: Array[Dictionary] = []
	for i in 3:
		ferns.append({ "near": tree_fern(FIRST + 30 + i, 14), "distant": tree_fern(FIRST + 30 + i, 5), "full": 46.0, "seen": 220.0, "contact": 0.8, "shapes": Carving.column(0.3, 3.0) })
	var leaves: Array[Dictionary] = []
	for i in 3:
		leaves.append({ "near": great_leaves(FIRST + 40 + i, true), "distant": great_leaves(FIRST + 40 + i, false), "full": 44.0, "seen": 150.0, "contact": 0.9, "shapes": [] })
	var rock := _rock()
	var rocks: Array[Dictionary] = []
	for i in 3:
		var size: float = [1.2, 1.8, 0.9][i]
		var mesh := Carving.dressed(Props.boulder(size, FIRST + 50 + i, 7), rock)
		rocks.append({ "near": mesh, "distant": Carving.dressed(Props.boulder(size, FIRST + 50 + i, 4, 1), rock), "seen": 240.0, "contact": size * 0.9, "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]] })
	var cliffs: Array[Dictionary] = []
	for i in 3:
		var mesh := Carving.dressed(Props.cliff(FIRST + 60 + i, 7), rock)
		cliffs.append({ "near": mesh, "distant": Carving.dressed(Props.cliff(FIRST + 60 + i, 3), rock), "full": 46.0, "contact": 1.8, "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]] })
	var hangers: Array[Dictionary] = []
	for i in 3:
		hangers.append({ "near": lianas(FIRST + 70 + i, 9, true), "distant": lianas(FIRST + 70 + i, 5, false), "full": 46.0, "seen": 150.0, "contact": 0.0, "shapes": [] })
	var roots: Array[Dictionary] = []
	for i in 2:
		roots.append({ "near": root_gate(FIRST + 80 + i, 24, 9), "distant": root_gate(FIRST + 80 + i, 12, 5), "mass": root_gate(FIRST + 80 + i, 8, 4), "shadow": root_gate(FIRST + 80 + i, 9, 4),
				"contact": 0.1, "reach": 6.0, "shapes": Carving.solid(root_gate(FIRST + 80 + i, 12, 5)) })
	var temples := { "near": temple(3), "distant": temple(2), "mass": temple(1), "shadow": temple(1), "contact": 0.1, "reach": 24.0, "full": 100.0, "landmark": true, "shapes": Carving.solid(temple(0)) }
	var pillars: Array[Dictionary] = []
	for i in 4:
		pillars.append({ "near": pillar(FIRST + 90 + i, 14), "distant": pillar(FIRST + 90 + i, 7), "seen": 300.0, "contact": 1.1, "shapes": Carving.solid(pillar(FIRST + 90 + i, 6)) })
	var face := { "near": stone_face(9), "distant": stone_face(4), "mass": stone_face(3), "shadow": stone_face(3), "contact": 0.1, "reach": 3.0, "full": 80.0, "landmark": true, "shapes": Carving.solid(stone_face(4)) }
	var deck := BoxShape3D.new()
	deck.size = Vector3(1.9, 1.2, 11.0)
	return {
		"jungle_giant": ["", "Mother Tree", giants, 1, 1],
		"jungle_tree": ["wood", "Strangler Tree", stranglers, 6, 9],
		"jungle_resin": ["resin", "Resin Tree", resins, 2, 3],
		"jungle_fern": ["fiber", "Tree Fern", ferns, 2, 4],
		"jungle_leaves": ["", "Great Leaves", leaves, 1, 1],
		"jungle_rock": ["stone", "Mossy Boulder", rocks, 3, 5],
		"jungle_cliff": ["", "", cliffs, 1, 1],
		"jungle_liana": ["", "Lianas", hangers, 1, 1],
		"jungle_root": ["", "Root Gate", roots, 1, 1],
		"jungle_temple": ["", "Old Temple", [temples], 1, 1],
		"jungle_pillar": ["", "Temple Stone", pillars, 1, 1],
		"jungle_face": ["", "Stone Face", [face], 1, 1],
		"jungle_log": ["", "Log Bridge", [{ "near": log_bridge(12, 24), "distant": log_bridge(7, 8), "seen": 260.0, "contact": 0.4, "shapes": [[deck, Vector3(0, -0.6, 0)]] }], 1, 1],
	}


static func plants() -> Dictionary:
	return {
		"jungle_grass": _rosette(1, 13, 0.62, 0.07, Color(0.10, 0.34, 0.12, 0.0), Color(0.44, 0.78, 0.26, 0.0)),
		"jungle_broad": _rosette(2, 7, 0.62, 0.26, Color(0.08, 0.32, 0.18, 0.0), Color(0.30, 0.70, 0.34, 0.0)),
		"jungle_painted": _rosette(3, 8, 0.46, 0.20, Color(0.50, 0.10, 0.30, 0.0), Color(0.92, 0.34, 0.50, 0.0)),
		"jungle_fernlet": Props.fern(Color(0.10, 0.36, 0.16, 0.0), Color(0.46, 0.80, 0.34, 0.0)),
		"jungle_torch": _torch(),
		"jungle_orchid": Props.flower(Color(0.98, 0.62, 1.0, 0.25), Color(1.0, 0.84, 0.30, 0.7), 5, 0.10),
		"jungle_cap": Props.mushrooms(Color(1.0, 0.56, 0.22, 0.2), Color(1.0, 0.80, 0.40, 1.0)),
	}


static func _greens(n: int) -> Array:
	return [[Color(0.09, 0.34, 0.16), Color(0.36, 0.72, 0.28)], [Color(0.12, 0.38, 0.12), Color(0.52, 0.78, 0.24)], [Color(0.06, 0.32, 0.20), Color(0.28, 0.68, 0.40)]][n % 3]


static func _bark(variant := "jungle", tint := Color(0.86, 0.84, 0.62)) -> ShaderMaterial:
	return Carving.bark(variant, tint, 0.80, 0.55)


static func _rock() -> ShaderMaterial:
	return Carving.stone("jungle_rock", Color(0.84, 0.88, 0.76), 0.85, 0.42, 1.75, 0.25)


static func _carved() -> ShaderMaterial:
	return Carving.stone("jungle_temple", Color(0.98, 0.96, 0.80), 0.42, 0.20, 1.85, 0.10)


# --- Trees ------------------------------------------------------------------

## The fins that hold a giant up: out, height, length, and the trunk itself.
static func _giant_wood(b: MeshBuilder, n: int, near: bool, limbs: Array[Array]) -> PackedVector3Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var steps := 11 if near else 5
	var spine := PackedVector3Array()
	var radii := PackedFloat32Array()
	var bend := Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
	for i in steps + 1:
		var t := float(i) / steps
		spine.append(bend * sin(t * 2.4) + Vector3.UP * (t * 19.5 - 0.8))
		radii.append(lerpf(1.25, 0.62, pow(t, 0.8)) + 0.5 * exp(-t * 8.0))
	b.tube(spine, radii, 13 if near else 6, Color.WHITE, Color.WHITE, 3.0, 0.10)
	var twist := rng.randf() * TAU
	for i in 6: # fins: high and thin, running out into roots
		var angle := twist + TAU * i / 6.0 + rng.randf_range(-0.22, 0.22)
		var out := Vector3(cos(angle), 0, sin(angle))
		var side := out.cross(Vector3.UP)
		var long := rng.randf_range(3.6, 5.6)
		var tall := rng.randf_range(4.2, 6.6)
		var sway := side * rng.randf_range(-1.1, 1.1)
		_fin(b, out, side, long, tall, sway, 9 if near else 4)
	for i in 8:
		var angle := twist + TAU * i / 8.0 * 1.0 + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(angle), 0, sin(angle))
		var from := spine[-1].lerp(spine[-2], rng.randf()) if not near else spine[-1].lerp(spine[-4], rng.randf())
		var to := from + out * rng.randf_range(4.0, 7.4) + Vector3.UP * rng.randf_range(1.2, 4.4)
		b.tube(PackedVector3Array([from + Vector3.DOWN * 0.4, from.lerp(to, 0.5) + Vector3.UP * 0.35, to]), PackedFloat32Array([0.52, 0.34, 0.14]), 7 if near else 3, Color.WHITE, Color.WHITE, 2.0, 0.05)
		limbs.append([from, to])
	return spine


## A wall of root: as high as `tall` at the trunk, sinking in a hollow curve until it runs into the ground at `long`.
static func _fin(b: MeshBuilder, out: Vector3, side: Vector3, long: float, tall: float, sway: Vector3, steps: int) -> void:
	const ACROSS := 6
	var previous := -1
	for i in steps + 1:
		var t := float(i) / steps
		var at := out * lerpf(0.5, long, t) + sway * t * t + side * 0.22 * sin(t * 7.0 + tall)
		var high := tall * pow(1.0 - t, 2.1) + 0.55 * (1.0 - t * t) - 0.35 * t
		var thick := lerpf(0.30, 0.16, t)
		var first := b.verts.size()
		for k in ACROSS + 1: # from the foot on one side over the top to the other foot
			var u := float(k) / ACROSS * 2.0 - 1.0
			var wide := thick * (1.0 + 1.4 * pow(absf(u), 6.0)) * signf(u) if absf(u) > 0.01 else 0.0
			var up := lerpf(high, -0.7, pow(absf(u), 1.6))
			b.add(at + side * wide * minf(absf(u) * 2.2, 1.0) + Vector3.UP * up, (side * u + Vector3.UP * (1.0 - absf(u))).normalized(), Color.WHITE, Vector2(up * 0.35, t * long * 0.30))
		if previous >= 0:
			b.join_rows(previous, first, ACROSS)
		previous = first


## The lowest part of a giant, to bump into.
static func trunk_shape(n: int) -> ArrayMesh:
	var b := MeshBuilder.new()
	var limbs: Array[Array] = []
	_giant_wood(b, n, false, limbs)
	return Carving.finish(b, null)


## A giant, about 26 m high and 20 m wide.
static func giant(n: int, detail: float, inset := 1.0, outline: Array = []) -> ArrayMesh:
	var near := detail > 0.3
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	var limbs: Array[Array] = []
	var spine := _giant_wood(wood, n, near, limbs)
	var rng := RandomNumberGenerator.new()
	rng.seed = n + 500
	var pads: Array[Array] = [[spine[-1] + Vector3.UP * 4.6, Vector3(4.6, 2.0, 4.6)]]
	for limb in limbs:
		var size := rng.randf_range(2.9, 4.1)
		pads.append([(limb[1] as Vector3) + Vector3.UP * 0.5, Vector3(size, size * 0.42, size)])
	outline.append_array(pads.duplicate(true))
	var tints := _greens(n)
	for pad in pads:
		pad[1] *= inset
		Props._leaf_pad(leaves, pad, pads, (tints[0] as Color).darkened(0.45), tints[0], tints[1], 0.13 * detail, rng)
	if near: # lianas from the limbs, some down to the ground
		var line := RandomNumberGenerator.new()
		line.seed = n + 900
		for i in 11 if detail > 0.6 else 6:
			var limb: Array = limbs[line.randi() % limbs.size()]
			var from := (limb[0] as Vector3).lerp(limb[1], line.randf_range(0.35, 0.95))
			_liana(wood, leaves, from, line.randf_range(7.0, 17.0), detail > 0.6, line)
	var mesh := ArrayMesh.new()
	wood.add_smooth(mesh, _bark(), true)
	leaves.add_raw(mesh, Props.material("foliage"))
	return mesh


static func _liana(wood: MeshBuilder, leaves: MeshBuilder, from: Vector3, long: float, fine: bool, rng: RandomNumberGenerator) -> void:
	var swing := Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.0, 1.0))
	var steps := 6 if fine else 3
	var line := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in steps + 1:
		var t := float(i) / steps
		line.append(from + Vector3.DOWN * long * t + swing * sin(t * PI) * 0.8)
		radii.append(lerpf(0.075, 0.035, t))
	wood.tube(line, radii, 4 if fine else 3, Color.WHITE, Color.WHITE)
	for i in int(long * (1.6 if fine else 0.6)):
		var t := rng.randf()
		var k := mini(int(t * steps), steps - 1)
		var at := line[k].lerp(line[k + 1], t * steps - k)
		var angle := rng.randf() * TAU
		var out := Vector3(cos(angle), -0.5, sin(angle)).normalized()
		leaves.leaf(at, out, Vector3.UP, rng.randf_range(0.30, 0.55) * (1.0 if fine else 1.6), 0.24 * (1.0 if fine else 1.6), Color(0.14, 0.40, 0.14, 0.0).lerp(Color(0.46, 0.76, 0.28, 0.0), rng.randf()), (out + Vector3.UP).normalized(), 0.03, 0.9)


## A tree on stilts of root that once grew around another one. About 10 m high.
static func strangler(n: int, detail: float, inset := 1.0, outline: Array = []) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var near := detail > 0.6
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	var tall := rng.randf_range(5.6, 7.2)
	var lean := Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8))
	var knot := Vector3.UP * 2.6 + lean * 0.3
	wood.tube(PackedVector3Array([knot + Vector3.DOWN * 0.9, knot + Vector3.UP * 0.6, knot.lerp(lean + Vector3.UP * tall, 0.6), lean + Vector3.UP * tall]), PackedFloat32Array([0.42, 0.56, 0.36, 0.26]), 9 if near else 5, Color.WHITE, Color.WHITE, 2.0, 0.12)
	var twist := rng.randf() * TAU
	for i in 9 if near else 6: # stilts
		var angle := twist + TAU * i / (9.0 if near else 6.0) + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(angle), 0, sin(angle))
		var wide := rng.randf_range(1.0, 1.9)
		wood.tube(PackedVector3Array([knot + Vector3.UP * rng.randf_range(-0.3, 0.9) + out * 0.25, knot + out * wide * 0.55 + Vector3.DOWN * 0.9, out * wide + Vector3.DOWN * 0.4]), PackedFloat32Array([0.20, 0.15, 0.11]), 5 if near else 3, Color.WHITE, Color.WHITE, 2.0, 0.04)
	var pads: Array[Array] = [[lean + Vector3.UP * (tall + 1.7), Vector3(2.1, 1.25, 2.1)]]
	for i in 6:
		var angle := twist + TAU * i / 6.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle))
		var from := lean + Vector3.UP * tall * rng.randf_range(0.72, 0.98)
		var to := from + out * rng.randf_range(1.8, 3.0) + Vector3.UP * rng.randf_range(0.4, 1.7)
		wood.tube(PackedVector3Array([from, from.lerp(to, 0.5) + Vector3.UP * 0.2, to]), PackedFloat32Array([0.18, 0.12, 0.05]), 5 if near else 3, Color.WHITE, Color.WHITE)
		var size := rng.randf_range(1.35, 1.9)
		pads.append([to + Vector3.UP * 0.2, Vector3(size, size * 0.52, size)])
	outline.append_array(pads.duplicate(true))
	var tints := _greens(n)
	for pad in pads:
		pad[1] *= inset
		Props._leaf_pad(leaves, pad, pads, (tints[0] as Color).darkened(0.4), tints[0], tints[1], detail * 0.30, rng)
	var mesh := ArrayMesh.new()
	wood.add_smooth(mesh, _bark(), true)
	leaves.add_raw(mesh, Props.material("foliage"))
	return mesh


## A smooth pale tree with golden leaves. Resin has run down its bark and hangs there in drops.
static func resin_tree(n: int, detail: float, inset := 1.0, outline: Array = []) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var near := detail > 0.6
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	var drops := MeshBuilder.new()
	var tall := rng.randf_range(5.4, 6.6)
	var lean := Vector3(rng.randf_range(-0.9, 0.9), 0, rng.randf_range(-0.9, 0.9))
	var spine := Carving.curve([Vector3.DOWN * 0.5, Vector3.UP * tall * 0.3 - lean * 0.25, Vector3.UP * tall * 0.65 + lean * 0.3, Vector3.UP * tall + lean], 9 if near else 4)
	var radii := PackedFloat32Array()
	for i in spine.size():
		var t := float(i) / (spine.size() - 1)
		radii.append(lerpf(0.58, 0.24, t) + 0.30 * exp(-t * 9.0) + 0.10 * exp(-pow((t - 0.36) / 0.10, 2.0)))
	wood.tube(spine, radii, 11 if near else 5, Color.WHITE, Color.WHITE, 2.0, 0.05)
	var twist := rng.randf() * TAU
	var pads: Array[Array] = [[lean + Vector3.UP * (tall + 1.2), Vector3(1.7, 0.95, 1.7)]]
	for i in 5:
		var angle := twist + TAU * i / 5.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle))
		var from := spine[-1].lerp(spine[-2], rng.randf())
		var to := from + out * rng.randf_range(1.5, 2.5) + Vector3.UP * rng.randf_range(0.5, 1.4)
		wood.tube(PackedVector3Array([from, from.lerp(to, 0.5) + Vector3.UP * 0.2, to]), PackedFloat32Array([0.17, 0.11, 0.04]), 5 if near else 3, Color.WHITE, Color.WHITE)
		var size := rng.randf_range(1.1, 1.6)
		pads.append([to, Vector3(size, size * 0.5, size)])
	outline.append_array(pads.duplicate(true))
	for pad in pads:
		pad[1] *= inset
		Props._leaf_pad(leaves, pad, pads, Color(0.26, 0.28, 0.08, 0.0), Color(0.52, 0.52, 0.14, 0.0), Color(1.0, 0.84, 0.32, 0.0), detail * 0.36, rng)
	if detail > 0.13:
		for i in 9 if near else 5:
			var t := rng.randf_range(0.10, 0.55)
			var k := mini(int(t * (spine.size() - 1)), spine.size() - 2)
			var angle := twist + i * 1.9
			var out := Vector3(cos(angle), 0, sin(angle))
			var at := spine[k].lerp(spine[k + 1], t * (spine.size() - 1) - k) + out * radii[k] * 0.86
			var long := rng.randf_range(0.35, 1.0)
			var line := PackedVector3Array()
			var fat := PackedFloat32Array()
			for j in 6 if near else 4:
				var u := j / (5.0 if near else 3.0)
				line.append(at + Vector3.DOWN * long * u + out * 0.05 * u)
				fat.append(0.04 + 0.15 * pow(u, 1.6) * (1.0 if u < 0.95 else 0.25))
			drops.tube(line, fat, 7 if near else 4, Color(1.0, 0.56, 0.12, 1.0), Color(1.0, 0.70, 0.22, 1.0))
	var mesh := ArrayMesh.new()
	wood.add_smooth(mesh, Carving.bark("jungle_resin", Color(1.70, 1.46, 1.14), 0.8, 0.25, 0.002), true)
	leaves.add_raw(mesh, Props.material("foliage"))
	if not drops.verts.is_empty():
		drops.add_smooth(mesh, _amber())
	return mesh


static func _amber() -> ShaderMaterial:
	var result := Props.material("prop_crystal", "jungle_amber")
	result.set_shader_parameter("grain", 0.3)
	return result


## A shaggy stem with a wheel of fronds. 4 to 6 m high.
static func tree_fern(n: int, pairs: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	var near := pairs > 8
	var tall := rng.randf_range(2.8, 4.4)
	var top := Vector3(rng.randf_range(-0.7, 0.7), tall, rng.randf_range(-0.7, 0.7))
	wood.tube(PackedVector3Array([Vector3.DOWN * 0.3, top * 0.4 + Vector3(0.1, 0, -0.1), top]), PackedFloat32Array([0.32, 0.20, 0.23]), 8 if near else 4, Color.WHITE, Color.WHITE, 2.0, 0.08)
	var fronds := 11 if near else 9
	for f in fronds:
		var angle := TAU * f / fronds + rng.randf_range(-0.15, 0.15)
		var out := Vector3(cos(angle), 0, sin(angle))
		var side := Vector3(-out.z, 0, out.x)
		var reach := rng.randf_range(2.4, 3.2)
		var rise := rng.randf_range(0.7, 1.3)
		for i in pairs:
			var t := (i + 0.5) / pairs
			var at := top + out * reach * t + Vector3.UP * (rise * sin(t * 2.3) - 1.5 * t * t * t)
			var forward := (out + Vector3.UP * (cos(t * 2.3) * 0.8 - t * t * 1.2)).normalized()
			var up := forward.cross(side).normalized()
			up = up if up.y > 0.0 else -up
			var length := 0.85 * sin(PI * clampf(t * 0.82 + 0.16, 0.0, 1.0)) + 0.08
			var color := Color(0.12, 0.38, 0.14, 0.0).lerp(Color(0.52, 0.82, 0.32, 0.0), t)
			var normal := (Vector3.UP + out * 0.4).normalized()
			var wide := reach / pairs * 1.15
			for sign: float in [-1.0, 1.0]:
				leaves.blade(at, (side * sign + forward * 0.5 + Vector3.DOWN * 0.22).normalized(), up, length, wide, color, normal, 0.02 * t, lerpf(0.55, 1.0, t))
	var mesh := ArrayMesh.new()
	wood.add_smooth(mesh, _bark("jungle_fern", Color(0.62, 0.48, 0.38)), true)
	leaves.add_raw(mesh, Props.material("foliage"))
	return mesh


## Leaves as large as a door, folded along the middle, on arching stalks. Up to 3 m high.
static func great_leaves(n: int, near: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	var count := 9 if near else 6
	for i in count:
		var angle := i * 2.39996 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(angle), 0, sin(angle))
		var tall := lerpf(2.5, 0.9, float(i) / count) * rng.randf_range(0.85, 1.15)
		var from := out * 0.12
		var top := out * lerpf(0.35, 1.0, float(i) / count) + Vector3.UP * tall
		if near:
			b.tube(PackedVector3Array([from, from.lerp(top, 0.55) + Vector3.UP * 0.15, top]), PackedFloat32Array([0.055, 0.045, 0.03]), 4, Color(0.18, 0.42, 0.16, 0.0), Color(0.36, 0.62, 0.24, 0.0))
		_sheet(b, top, out, lerpf(1.7, 1.1, float(i) / count) * rng.randf_range(0.85, 1.15), 6 if near else 2, [Color(0.10, 0.36, 0.16, 0.0), Color(0.08, 0.34, 0.22, 0.0), Color(0.20, 0.42, 0.12, 0.0)][n % 3], [Color(0.36, 0.74, 0.32, 0.0), Color(0.24, 0.66, 0.44, 0.0), Color(0.60, 0.80, 0.26, 0.0)][n % 3])
	return Carving.finish(b, Props.material("foliage"), false)


## One heart-shaped leaf that hangs outwards from `at`.
static func _sheet(b: MeshBuilder, at: Vector3, out: Vector3, long: float, steps: int, low: Color, high: Color) -> void:
	var side := Vector3(-out.z, 0, out.x)
	var first := b.verts.size()
	for i in steps + 1:
		var t := float(i) / steps
		var middle := at - out * long * 0.22 + out * long * t * 1.02 + Vector3.UP * long * (0.10 * sin(t * PI) - 0.62 * t * t)
		var wide := long * 0.46 * pow(sin(PI * pow(clampf(t * 0.97 + 0.03, 0.0, 1.0), 0.62)), 0.8)
		var normal := (Vector3.UP * 0.9 + out * (0.2 + t * 0.7)).normalized()
		var wave := Vector3.UP * (0.10 * wide + (0.05 * long * sin(i * 2.6) if steps > 3 else 0.0))
		var info := Vector2(0.03 * t, 1.0)
		b.add(middle - side * wide + wave, (normal - side * 0.35).normalized(), low.lerp(high, 0.35 + 0.65 * t), Vector2(0.1, t), info)
		b.add(middle, normal, low.lerp(high, 0.1 + 0.5 * t), Vector2(0.5, t), info)
		b.add(middle + side * wide + wave, (normal + side * 0.35).normalized(), low.lerp(high, 0.35 + 0.65 * t), Vector2(0.9, t), info)
	for i in steps:
		var a := first + i * 3
		b.indices.append_array([a, a + 1, a + 3, a + 1, a + 4, a + 3, a + 1, a + 2, a + 4, a + 2, a + 5, a + 4])


static func _rosette(n: int, count: int, long: float, wide: float, low: Color, high: Color) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	for i in count:
		var angle := i * 2.39996 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(angle), 0, sin(angle))
		var way := (out + Vector3.UP * rng.randf_range(0.6, 2.0)).normalized()
		var up := (Vector3.UP - way * way.y + out * 0.01).normalized()
		b.leaf(out * 0.03, way, up, long * rng.randf_range(0.65, 1.1), wide, low.lerp(high, rng.randf_range(0.4, 1.0)), (Vector3.UP + out * 0.4).normalized(), 0.02, 0.9)
	return Props._plant(b)


## A red cone on a stalk between broad leaves.
static func _torch() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var b := MeshBuilder.new()
	for i in 5:
		var angle := i * TAU / 5.0
		var out := Vector3(cos(angle), 0, sin(angle))
		b.leaf(Vector3.UP * 0.05, (out + Vector3.UP * 1.1).normalized(), (Vector3.UP - out * 0.6).normalized(), 0.55, 0.16, Color(0.20, 0.54, 0.22, 0.0), (Vector3.UP + out * 0.4).normalized(), 0.02, 0.9)
	b.tube(PackedVector3Array([Vector3.ZERO, Vector3.UP * 0.55]), PackedFloat32Array([0.022, 0.018]), 4, Color(0.24, 0.5, 0.2, 0.0), Color(0.4, 0.6, 0.24, 0.0))
	for i in 18:
		var t := i / 18.0
		var angle := i * 2.39996
		var out := Vector3(cos(angle), 0, sin(angle))
		b.blade(Vector3.UP * (0.50 + t * 0.32), (out + Vector3.UP * (0.8 + t)).normalized(), Vector3.UP, 0.17 * (1.0 - t * 0.6), 0.09, Color(1.0, 0.20, 0.18, 0.1).lerp(Color(1.0, 0.66, 0.26, 0.3), t), (out + Vector3.UP * 0.4).normalized(), 0.01, 1.0)
	return Props._plant(b)


# --- Wood and lianas --------------------------------------------------------

## A curtain of lianas for the edge of a cliff: it hangs from y = 0 down to 12 m, over the side +z. 6 m wide.
static func lianas(n: int, count: int, fine: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	for i in count:
		var x := lerpf(-3.0, 3.0, (i + rng.randf()) / count)
		var from := Vector3(x, -0.05, 0.3 + rng.randf_range(0.0, 0.7))
		wood.tube(PackedVector3Array([Vector3(x + rng.randf_range(-0.3, 0.3), -0.45, -0.7), Vector3(x, 0.02, -0.1), from]), PackedFloat32Array([0.05, 0.08, 0.075]), 4 if fine else 3, Color.WHITE, Color.WHITE)
		_liana(wood, leaves, from, rng.randf_range(4.0, 12.0), fine, rng)
	for i in 26 if fine else 10: # a cushion of leaves on the edge
		var angle := rng.randf_range(-0.6, PI + 0.6)
		var out := Vector3(cos(angle), rng.randf_range(-0.3, 0.8), sin(angle)).normalized()
		var size := rng.randf_range(0.5, 0.9) * (1.0 if fine else 1.5)
		leaves.leaf(Vector3(rng.randf_range(-3.0, 3.0), rng.randf_range(-0.1, 0.35), rng.randf_range(-0.6, 0.7)), out, Vector3.UP, size, size * 0.5, Color(0.12, 0.38, 0.16, 0.0).lerp(Color(0.44, 0.76, 0.30, 0.0), rng.randf()), (out + Vector3.UP).normalized(), 0.02, 0.9)
	var mesh := ArrayMesh.new()
	wood.add_smooth(mesh, _bark(), true)
	leaves.add_raw(mesh, Props.material("foliage"))
	return mesh


## Roots that have grown together to a gate. The way leads through along z, 7 m wide and 6 m high.
static func root_gate(n: int, steps: int, sides: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	for i in 4 if sides > 4 else 3:
		var z := (i - 1.3) * 0.9
		var high := rng.randf_range(7.0, 9.4)
		var line := Carving.curve([Vector3(-7.5 - rng.randf() * 2.0, -1.0, z * 2.4), Vector3(-5.2, 2.6, z + rng.randf_range(-0.8, 0.8)), Vector3(-3.0, high * 0.88, -z * 0.6), Vector3(1.4, high, z), Vector3(4.6, high * 0.62, -z * 0.7), Vector3(5.6, 2.2, z), Vector3(7.8 + rng.randf() * 2.0, -1.0, -z * 2.4)], steps)
		var radii := PackedFloat32Array()
		for k in line.size():
			radii.append(rng.randf_range(0.48, 0.60) * (1.0 if i % 2 == 0 else 0.66) * (1.15 - 0.3 * sin(PI * k / (line.size() - 1.0))))
		wood.tube(line, radii, sides, Color.WHITE, Color.WHITE, 2.0, 0.08)
		if sides > 5:
			for k in 5:
				_liana(wood, leaves, line[int(steps * rng.randf_range(0.28, 0.72))], rng.randf_range(1.4, 3.4), true, rng)
	var mesh := ArrayMesh.new()
	wood.add_smooth(mesh, _bark(), true)
	if not leaves.verts.is_empty():
		leaves.add_raw(mesh, Props.material("foliage"))
	return mesh


## A fallen trunk as a bridge along z, 11 m long. One walks on its flattened top at y = 0; fits the places of the footbridge.
static func log_bridge(sides: int, tufts: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = FIRST + 99
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	var steps := sides
	var line := PackedVector3Array()
	var half := PackedVector2Array()
	for i in steps + 1:
		var t := float(i) / steps
		line.append(Vector3(sin(t * 3.0) * 0.12, -0.86 + 0.05 * sin(t * 7.0), lerpf(-5.7, 5.7, t)))
		half.append(Vector2(1.16 - 0.14 * t + 0.20 * exp(-t * 9.0), 0.88 - 0.05 * t) * (0.94 if i == 0 or i == steps else 1.0))
	Carving.loft(wood, line, half, Vector3.RIGHT, sides, [Color.WHITE, Color.WHITE], 0.12, Carving.noise(4, 0.6, 2), 3.6)
	for end: float in [-1.0, 1.0]: # the broken ends
		var first := wood.verts.size()
		wood.add(Vector3(0, -0.86, end * 5.55), Vector3.BACK * end, Color(0.8, 0.66, 0.5, 0.0))
		for s in sides + 1:
			var angle := TAU * s / sides
			wood.add(Vector3(cos(angle) * 1.0, -0.86 + sin(angle) * 0.78, end * 5.72), Vector3.BACK * end, Color(0.8, 0.66, 0.5, 0.0))
		for s in sides:
			wood.indices.append_array([first, first + s + 1, first + s + 2] if end < 0.0 else [first, first + s + 2, first + s + 1])
	for i in 5 if sides > 8 else 3: # stumps of branches at the sides
		var side := -1.0 if i % 2 == 0 else 1.0
		var at := Vector3(side * 0.95, -0.7, -4.0 + i * 2.0)
		wood.tube(PackedVector3Array([at, at + Vector3(side * 0.5, 0.35, 0.2), at + Vector3(side * 0.8, 0.95, 0.3)]), PackedFloat32Array([0.24, 0.17, 0.10]), maxi(sides / 2, 3), Color.WHITE, Color.WHITE)
	for i in tufts:
		var side := -1.0 if i % 2 == 0 else 1.0
		var at := Vector3(side * rng.randf_range(0.85, 1.12), rng.randf_range(-0.35, -0.02), rng.randf_range(-5.3, 5.3))
		var out := Vector3(side, rng.randf_range(-0.2, 0.9), rng.randf_range(-0.8, 0.8)).normalized()
		leaves.leaf(at, out, Vector3.UP, rng.randf_range(0.3, 0.6), 0.2, Color(0.14, 0.42, 0.16, 0.0).lerp(Color(0.50, 0.80, 0.30, 0.0), rng.randf()), (out + Vector3.UP).normalized(), 0.02, 0.9)
	var mesh := ArrayMesh.new()
	wood.add_smooth(mesh, _bark(), true)
	leaves.add_raw(mesh, Props.material("foliage"))
	return mesh


# --- The temple -------------------------------------------------------------

## Four steps of worn blocks with a stair on the side +z and a gate without a roof on top. 36 m wide, 21 m high.
## Detail 0 is the solid shape: whole steps, and a ramp where the stair is.
static func temple(detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = FIRST + 200
	var b := MeshBuilder.new()
	var lumps := Carving.noise(FIRST, 0.8, 3)
	const TIERS := 4
	const HIGH := 3.2
	const DOOR := 3.6 # half of the width of the stair
	var fine: int = [1, 2, 2, 4][detail]
	for tier in TIERS:
		var half := 18.0 - tier * 3.7
		var y := tier * HIGH
		if detail < 2:
			Carving.lump(b, Vector3(0, y + HIGH * 0.5 - 0.4, 0), Vector3(half, HIGH * 0.5 + 0.4, half), Basis.IDENTITY, 2 if detail == 0 else 3, STONE.lerp(WORN, tier % 2 * 0.4), lumps, 0.0, 40.0)
			continue
		# The core, and blocks around it: a high course and a flat one that stands out a little.
		Carving.lump(b, Vector3(0, y + HIGH * 0.5 - 0.45, 0), Vector3(half - 0.45, HIGH * 0.5 + 0.36, half - 0.45), Basis.IDENTITY, 3, WORN, lumps, 0.0, 40.0)
		for side in 4:
			var turn := Basis(Vector3.UP, side * PI * 0.5)
			for course in 2:
				var count := maxi(int(half * 2.0 / (3.1 if detail == 3 else 5.0)), 2)
				for i in count:
					var x := lerpf(-half, half, (i + 0.5) / count)
					if side == 0 and absf(x) < DOOR - 0.6:
						continue
					if detail == 3 and course == 1 and rng.randf() < 0.13:
						continue # fallen out
					var wide := half / count * 0.99
					var tall := 1.12 if course == 0 else 0.42
					var out := half - 0.55 + (0.0 if course == 0 else 0.22) + rng.randf_range(-0.10, 0.08)
					var at := Vector3(x, y + (1.05 if course == 0 else 2.68) + rng.randf_range(-0.05, 0.03), out)
					var lean := Basis(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.035))
					Carving.lump(b, turn * at, Vector3(wide, tall, 0.72), turn * lean, fine if detail == 3 else 2, STONE.lerp(WORN, rng.randf() * 0.9), lumps, 0.10, 9.0)
	var top := TIERS * HIGH
	var foot := 18.0 + 2.6
	var deep := 18.0 - 3 * 3.7 # where the stair reaches the top
	var rise := top - 0.1
	if detail == 0:
		var a := Vector3(-DOOR, 0.0, foot + 1.2)
		var c := Vector3(-DOOR, top + 0.06, deep) # just above the edges of the steps
		var first := b.verts.size()
		for p: Vector3 in [a, a + Vector3.RIGHT * DOOR * 2.0, c, c + Vector3.RIGHT * DOOR * 2.0]:
			b.add(p, Vector3.UP, STONE)
		b.indices.append_array([first, first + 2, first + 1, first + 1, first + 2, first + 3])
	else:
		var count: int = [0, 6, 12, 26][detail]
		for i in count:
			var t := (i + 0.5) / count
			var step_high := rise / count
			var z := lerpf(foot, deep, t)
			Carving.lump(b, Vector3(rng.randf_range(-0.05, 0.05), t * rise + step_high * 0.5 - 0.9, z - 0.6), Vector3(DOOR, 0.9, (foot - deep) / count * 0.5 + 0.62), Basis(Vector3.UP, rng.randf_range(-0.01, 0.01)), 3 if detail == 3 else 2, STONE.lerp(WORN, rng.randf()), lumps, 0.05, 12.0)
	for side: float in [-1.0, 1.0]: # walls beside the stair, with a head at their foot
		var line := PackedVector3Array([Vector3(side * (DOOR + 0.65), -0.5, foot + 0.9), Vector3(side * (DOOR + 0.65), 0.6, foot + 0.4), Vector3(side * (DOOR + 0.65), rise * 0.5 + 0.5, lerpf(foot, deep, 0.5)), Vector3(side * (DOOR + 0.65), rise + 0.5, deep - 0.2), Vector3(side * (DOOR + 0.65), rise - 0.6, deep - 1.0)])
		Carving.loft(b, line, PackedVector2Array([Vector2(0.7, 0.9), Vector2(0.7, 0.9), Vector2(0.66, 0.9), Vector2(0.66, 0.8), Vector2(0.6, 0.6)]), Vector3.RIGHT, 8 if detail > 1 else 4, [STONE, WORN, STONE, WORN, STONE], 0.10, lumps, 5.0)
		Carving.lump(b, Vector3(side * (DOOR + 0.65), 1.0, foot + 1.3), Vector3(1.05, 1.15, 1.05), Basis.IDENTITY, maxi(fine, 2), STONE, lumps, 0.25, 3.6)
	# The gate on top: pillars, beams across them, one has fallen.
	var spots := [Vector3(-4.6, 0, 3.6), Vector3(4.6, 0, 3.6), Vector3(-4.6, 0, -3.8), Vector3(4.6, 0, -3.8), Vector3(-1.9, 0, 4.0), Vector3(1.9, 0, 4.0)]
	for i in spots.size():
		var tall: float = [6.4, 6.4, 6.0, 2.6, 6.2, 6.2][i]
		var at: Vector3 = spots[i] + Vector3.UP * (top - 0.4)
		var steps := 7 if detail > 1 else 3
		var line := Carving.curve([at, at + Vector3.UP * tall * 0.5, at + Vector3.UP * tall], steps)
		var half := PackedVector2Array()
		for k in steps + 1:
			half.append(Vector2.ONE * (0.92 if k == 0 or k == steps else 0.70 + 0.05 * (k % 2)))
		Carving.loft(b, line, half, Vector3.RIGHT, 10 if detail > 1 else 5, [STONE, WORN], 0.12, lumps, 4.0)
		Carving.lump(b, at + Vector3.UP * (tall + (0.15 if i != 3 else -0.1)), Vector3(1.15, 0.36, 1.15) if i != 3 else Vector3(0.7, 0.3, 0.7), Basis.IDENTITY, maxi(fine - 1, 2), STONE, lumps, 0.15, 7.0)
	for beam: Array in [[Vector3(0, 7.0, 3.8), Vector3(6.4, 0.62, 1.05), 0.0, 0.0], [Vector3(0, 8.1, 3.8), Vector3(3.6, 0.58, 0.95), 0.0, 0.0], [Vector3(-4.6, 6.8, 0), Vector3(0.9, 0.55, 5.0), 0.0, 0.0], [Vector3(3.6, 1.5, -1.6), Vector3(0.75, 0.55, 3.6), 0.5, 0.42]]:
		Carving.lump(b, (beam[0] as Vector3) + Vector3.UP * (top - 0.4), beam[1], Basis(Vector3.UP, beam[2]) * Basis(Vector3.RIGHT, beam[3]), maxi(fine, 2), STONE.lerp(WORN, 0.3), lumps, 0.12, 9.0)
	Carving.lump(b, Vector3(0, top + 9.0, 3.8), Vector3(1.5, 1.5, 0.5), Basis(Vector3.BACK, PI * 0.25), maxi(fine, 2), STONE, lumps, 0.08, 5.0) # the sign of the sun
	var mesh := Carving.finish(b, _carved())
	if detail == 3: # what grows over it
		var wood := MeshBuilder.new()
		var leaves := MeshBuilder.new()
		for i in 34:
			var tier := rng.randi() % TIERS
			var half := 18.0 - tier * 3.7
			var x := rng.randf_range(-half, half)
			var side := i % 4
			if side == 0 and absf(x) < DOOR + 1.6:
				continue
			_liana(wood, leaves, Basis(Vector3.UP, side * PI * 0.5) * Vector3(x, (tier + 1) * HIGH + 0.05, half + 0.42), rng.randf_range(2.0, 5.0), true, rng)
		wood.add_smooth(mesh, _bark(), true)
		leaves.add_raw(mesh, Props.material("foliage"))
	return mesh


## Pillars and blocks that lie in the green. Odd ones have fallen.
static func pillar(n: int, sides: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	var lumps := Carving.noise(n, 0.8, 3)
	var fallen := n % 2 == 1
	var tall := rng.randf_range(3.4, 6.2)
	var basis := Basis(Vector3.RIGHT, 1.42) if fallen else Basis(Vector3(rng.randf(), 0, rng.randf() + 0.1).normalized(), rng.randf_range(0.0, 0.10))
	var from := Vector3(0, 0.45, -tall * 0.5) if fallen else Vector3.DOWN * 0.5
	var steps := 9 if sides > 8 else 4
	var line := PackedVector3Array()
	var half := PackedVector2Array()
	for i in steps + 1:
		var t := float(i) / steps
		line.append(from + basis * (Vector3.UP * tall * t))
		half.append(Vector2.ONE * (0.66 - 0.08 * t + (0.14 if i % 3 == 0 else 0.0)) * (0.35 if i == steps else 1.0))
	Carving.loft(b, line, half, Vector3.RIGHT, sides, [STONE, WORN], 0.22, lumps, 3.4)
	for i in 3:
		var angle := rng.randf() * TAU
		var size := rng.randf_range(0.45, 0.8)
		Carving.lump(b, Vector3(cos(angle) * 1.5, size * 0.35, sin(angle) * 1.5), Vector3(size, size * 0.6, size * 0.8), Basis(Vector3(0.3, 1, 0.1).normalized(), rng.randf() * TAU), 4 if sides > 8 else 2, STONE.lerp(WORN, rng.randf()), lumps, 0.2, 7.0)
	return Carving.finish(b, _carved())


## The face of someone who watched over the temple, sunk into the ground up to its lip. It looks towards +z. 7 m high.
static func stone_face(detail: int) -> ArrayMesh:
	var b := MeshBuilder.new()
	var lumps := Carving.noise(FIRST + 1, 0.45, 3)
	var small := maxi(detail / 2 + 1, 2)
	var lean := Basis(Vector3.BACK, 0.10) * Basis(Vector3.RIGHT, -0.10)
	Carving.lump(b, lean * Vector3(0, 3.0, -0.6), Vector3(3.1, 4.1, 2.9), lean, detail, STONE, lumps, 0.14, 3.6)
	Carving.lump(b, lean * Vector3(0, 7.0, -0.6), Vector3(3.5, 0.75, 3.2), lean, detail, WORN, lumps, 0.16, 5.0) # a crown
	Carving.lump(b, lean * Vector3(0, 8.0, -0.6), Vector3(2.4, 0.7, 2.3), lean, small + 1, STONE, lumps, 0.2, 5.0)
	Carving.lump(b, lean * Vector3(0, 5.35, 2.15), Vector3(2.7, 0.50, 0.60), lean, small + 1, STONE, lumps, 0.2, 3.0) # brow
	Carving.lump(b, lean * Vector3(0, 3.65, 2.55), Vector3(0.75, 1.35, 0.85), lean * Basis(Vector3.RIGHT, -0.18), small + 1, STONE, lumps, 0.2, 2.6) # nose
	Carving.lump(b, lean * Vector3(0, 1.75, 2.35), Vector3(1.75, 0.38, 0.50), lean, small + 1, STONE, lumps, 0.2, 2.8) # lips
	Carving.lump(b, lean * Vector3(0, 1.05, 2.30), Vector3(1.45, 0.36, 0.48), lean, small + 1, WORN, lumps, 0.2, 2.8)
	for side: float in [-1.0, 1.0]:
		Carving.lump(b, lean * Vector3(side * 1.42, 4.35, 2.05), Vector3(0.86, 0.46, 0.42), lean, small + 1, DEEP, lumps, 0.1, 2.2) # closed eyes
		Carving.lump(b, lean * Vector3(side * 1.42, 4.62, 2.18), Vector3(0.98, 0.26, 0.42), lean * Basis(Vector3.BACK, side * -0.12), small, STONE, lumps, 0.1, 2.4)
		Carving.lump(b, lean * Vector3(side * 3.35, 3.7, -0.4), Vector3(0.55, 1.5, 0.95), lean, small + 1, WORN, lumps, 0.2, 3.0) # ears with rings
		Carving.lump(b, lean * Vector3(side * 3.55, 1.7, -0.2), Vector3(0.50, 0.62, 0.62), lean, small, STONE, lumps, 0.2, 2.2)
	return Carving.finish(b, _carved())
