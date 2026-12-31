extends RefCounted
## The white flats: leaning prisms that split the light, seams of salt in the shape of hexagons, wind-carved chimneys,
## terraces of pink brine and an open geode. See scripts/biomes/biomes.gd. Prism salt grows as small clusters in the open.

const Props = preload("res://scripts/world/world_props.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Carving = preload("res://scripts/biomes/carving.gd")

const LOOKS := {
	"Great Prism": ["crystal", [Color(0.94, 0.78, 0.98), Color(0.74, 0.94, 0.98), Color(1.0, 0.86, 0.88)], 9.0],
	"Salt Prism": ["crystal", [Color(1.0, 0.80, 0.94), Color(0.80, 0.90, 1.0)], 1.8],
	"Salt Chimney": ["stone", [Color(0.95, 0.88, 0.90), Color(0.90, 0.80, 0.86)], 2.4],
	"Shell of the Geode": ["stone", [Color(0.72, 0.64, 0.82)], 6.0],
	"Geode Crystals": ["crystal", [Color(0.86, 0.66, 1.0), Color(1.0, 0.70, 0.90)], 2.2],
	"Salt Block": ["stone", [Color(0.97, 0.95, 0.98)], 1.4],
	"Bleached Tree": ["pine", [Color(0.80, 0.74, 0.72)], 2.4],
	"Brine Bush": ["crown", [Color(0.90, 0.36, 0.42), Color(0.86, 0.44, 0.50)], 1.2],
}
const PASTELS: Array[Color] = [Color(1.0, 0.50, 0.76), Color(0.70, 0.56, 1.0), Color(0.46, 0.72, 1.0), Color(0.44, 0.94, 0.88), Color(0.70, 0.98, 0.62), Color(1.0, 0.86, 0.46), Color(1.0, 0.64, 0.54)]
const WHITE := Color(1.0, 0.98, 1.0, 0.0)
const ROSE := Color(1.0, 0.68, 0.72, 0.0)
const DUSK := Color(0.70, 0.56, 0.76, 0.0)
const HEX := 4.6 ## from the middle of a plate to its corner; tools/world/salt.py lays them out
const FIRST := 6100


static func kinds(_world: Node3D) -> Dictionary:
	var great: Array[Dictionary] = []
	for i in 4:
		var n := FIRST + i
		great.append({ "near": prisms(n, i, 2), "distant": prisms(n, i, 1), "mass": prisms(n, i, 0), "shadow": prisms(n, i, 0), "contact": 5.0, "reach": 16.0, "full": 100.0,
				"landmark": true, "glow": PASTELS[i], "shapes": Carving.solid(prisms(n, i, 0)) })
	var small: Array[Dictionary] = []
	for i in 3:
		var mesh := cluster(FIRST + 10 + i, 7)
		small.append({ "near": mesh, "distant": cluster(FIRST + 10 + i, 3), "seen": 260.0, "contact": 1.1, "glow": PASTELS[i * 2], "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]] })
	var towers: Array[Dictionary] = []
	for i in 4:
		var n := FIRST + 20 + i
		towers.append({ "near": chimney(n, 30, 14), "distant": chimney(n, 14, 7), "mass": chimney(n, 9, 5), "shadow": chimney(n, 10, 6), "contact": 1.9, "full": 75.0, "shapes": Carving.solid(chimney(n, 12, 6)) })
	var arches: Array[Dictionary] = []
	for i in 2:
		var n := FIRST + 30 + i
		arches.append({ "near": arch(n, 34, 12), "distant": arch(n, 16, 7), "mass": arch(n, 10, 5), "shadow": arch(n, 12, 5), "contact": 0.1, "reach": 8.0, "full": 85.0, "landmark": true, "shapes": Carving.solid(arch(n, 14, 6)) })
	var shells: Array[Dictionary] = []
	for i in 3:
		var n := FIRST + 40 + i
		shells.append({ "near": shell(n, 18, 110), "distant": shell(n, 10, 50), "mass": shell(n, 6, 22), "shadow": shell(n, 7, 0), "contact": 0.1, "reach": 14.0, "full": 100.0,
				"landmark": true, "glow": Color(0.86, 0.60, 1.0), "shapes": Carving.solid(shell(n, 8, 0)) })
	var linings: Array[Dictionary] = []
	for i in 3:
		var n := FIRST + 50 + i
		linings.append({ "near": lining(n, 26), "distant": lining(n, 10), "seen": 330.0, "contact": 0.1, "glow": Color(0.92, 0.62, 1.0), "shapes": Carving.solid(lining(n, 8)) })
	var blocks: Array[Dictionary] = []
	for i in 3:
		var mesh := block(FIRST + 60 + i, 6)
		blocks.append({ "near": mesh, "distant": block(FIRST + 60 + i, 3), "seen": 240.0, "contact": 1.2, "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]] })
	var cliffs: Array[Dictionary] = []
	for i in 3:
		var mesh := Carving.dressed(Props.cliff(FIRST + 70 + i, 7), _rock())
		cliffs.append({ "near": mesh, "distant": Carving.dressed(Props.cliff(FIRST + 70 + i, 3), _rock()), "contact": 1.8, "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]] })
	var plates: Array[Dictionary] = []
	for i in 4:
		plates.append({ "near": plate(FIRST + 80 + i, 9, 5), "distant": plate(FIRST + 80 + i, 3, 3), "seen": 210.0, "contact": 0.0, "shapes": [] })
	var lips: Array[Dictionary] = []
	for i in 3:
		lips.append({ "near": lip(FIRST + 90 + i, 9, 6), "distant": lip(FIRST + 90 + i, 4, 4), "seen": 260.0, "contact": 0.0, "shapes": Carving.solid(lip(FIRST + 90 + i, 3, 4)) })
	var trees: Array[Dictionary] = []
	for i in 3:
		trees.append({ "near": bleached(FIRST + 100 + i, 8), "distant": bleached(FIRST + 100 + i, 4), "seen": 300.0, "contact": 0.7, "shapes": Carving.column(0.35, 3.5) })
	var bushes: Array[Dictionary] = []
	for i in 2:
		bushes.append({ "near": brine_bush(FIRST + 110 + i, 40), "distant": brine_bush(FIRST + 110 + i, 14), "seen": 180.0, "contact": 0.8, "shapes": Carving.column(0.7, 1.0) })
	return {
		"salt_great": ["", "Great Prism", great, 1, 1],
		"salt_cathedral": ["", "Great Prism", [great[0]], 1, 1],
		"salt_prism": ["prism_salt", "Salt Prism", small, 2, 3],
		"salt_chimney": ["", "Salt Chimney", towers, 1, 1],
		"salt_arch": ["", "Salt Chimney", arches, 1, 1],
		"salt_shell": ["", "Shell of the Geode", shells, 1, 1],
		"salt_lining": ["", "Geode Crystals", linings, 1, 1],
		"salt_block": ["stone", "Salt Block", blocks, 3, 5],
		"salt_cliff": ["", "", cliffs, 1, 1],
		"salt_plate": ["", "Salt Seam", plates, 1, 1],
		"salt_lip": ["", "Salt Lip", lips, 1, 1],
		"salt_tree": ["wood", "Bleached Tree", trees, 3, 5],
		"salt_bush": ["fiber", "Brine Bush", bushes, 2, 3],
	}


static func plants() -> Dictionary:
	return {
		"salt_wort": _wort(1, 16, Color(0.52, 0.10, 0.20, 0.0), Color(1.0, 0.44, 0.42, 0.0)),
		"salt_wort_pale": _wort(2, 12, Color(0.40, 0.42, 0.24, 0.0), Color(0.98, 0.74, 0.62, 0.0)),
		"salt_bloom": Props.flower(Color(1.0, 0.62, 0.86, 0.35), Color(1.0, 0.95, 0.70, 0.8), 6, 0.07),
		"salt_grain": _grains(),
		"salt_glint": _glints(),
	}


static func _salt() -> ShaderMaterial:
	return Carving.stone_of("bone", "salt_crust", Color(1.0, 0.98, 1.06), 0.0, 0.40, 1.12, 0.25)


static func _rock() -> ShaderMaterial:
	return Carving.stone_of("bone", "salt_rock", Color(1.0, 0.92, 0.97), 0.0, 0.16, 1.05, 0.2)


static func _gem() -> ShaderMaterial:
	var result := Props.material("prop_crystal", "salt")
	result.set_shader_parameter("glow", 0.62)
	return result


static func _great_gem() -> ShaderMaterial:
	var result := Props.material("prop_crystal", "salt_great")
	result.set_shader_parameter("glow", 0.55)
	result.set_shader_parameter("grain", 0.06)
	return result


# --- Prisms -----------------------------------------------------------------

## A six-sided prism with a chisel tip. Every side has its own colour, as when light goes through glass.
static func _prism(b: MeshBuilder, foot: Vector3, way: Vector3, long: float, wide: float, hue: float, rng: RandomNumberGenerator, bands := 2) -> void:
	var axis := way.normalized()
	var side := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
	var other := axis.cross(side)
	var turn := rng.randf() * TAU
	var slope := Vector2.from_angle(rng.randf() * TAU) * wide * rng.randf_range(0.5, 0.9)
	var outs := PackedVector3Array()
	var tops := PackedFloat32Array()
	var broad := PackedFloat32Array()
	for i in 6:
		var angle := turn + TAU * (i + rng.randf_range(-0.12, 0.12)) / 6.0
		outs.append(side * cos(angle) + other * sin(angle))
		tops.append(long - wide * 1.1 + slope.x * cos(angle) + slope.y * sin(angle))
		broad.append(wide * rng.randf_range(0.90, 1.12))
	var tip := foot + axis * long + (side * slope.x + other * slope.y) * 0.45
	for i in 6:
		var j := (i + 1) % 6
		var out := outs[i] + outs[j]
		var color := _pastel(hue + i * 0.55)
		var above := _pastel(hue + i * 0.55 + 0.9).lightened(0.25)
		color.a = 1.0
		above.a = 1.0
		for k in bands: # from the foot up; a little wider in the middle
			var t0 := float(k) / bands
			var t1 := float(k + 1) / bands
			var w0 := 0.86 + 0.14 * sin(t0 * PI)
			var w1 := 0.86 + 0.14 * sin(t1 * PI)
			var p := foot + axis * tops[i] * t0 + outs[i] * broad[i] * w0
			var q := foot + axis * tops[j] * t0 + outs[j] * broad[j] * w0
			var r := foot + axis * tops[j] * t1 + outs[j] * broad[j] * w1
			var s := foot + axis * tops[i] * t1 + outs[i] * broad[i] * w1
			var tone := color.lerp(above, (t0 + t1) * 0.5)
			b.facet(p, q, r, out, tone, Vector2(0, t0 * 0.9), Vector2(1, t0 * 0.9), Vector2(1, t1 * 0.9))
			b.facet(p, r, s, out, tone, Vector2(0, t0 * 0.9), Vector2(1, t1 * 0.9), Vector2(0, t1 * 0.9))
		b.facet(foot + axis * tops[i] + outs[i] * broad[i] * 0.86, foot + axis * tops[j] + outs[j] * broad[j] * 0.86, tip, out + axis, above.lightened(0.2), Vector2(0, 0.9), Vector2(1, 0.9), Vector2(0.5, 1.0))


static func _pastel(at: float) -> Color:
	var t := fposmod(at, float(PASTELS.size()))
	return PASTELS[int(t)].lerp(PASTELS[(int(t) + 1) % PASTELS.size()], fposmod(t, 1.0))


## The great clusters. `form`: 0 a cathedral, 1 two that lean on each other, 2 a fan, 3 fallen and broken. Up to 30 m high.
static func prisms(n: int, form: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var gems := MeshBuilder.new()
	var crust := MeshBuilder.new()
	var lumps := Carving.noise(n, 0.35, 3)
	var list: Array[Array] = [] # foot, way, length, width
	match form:
		0:
			list = [[Vector3(0, -2, 0), Vector3(0.10, 1, -0.05), 32.0, 3.0], [Vector3(3.6, -2, 1.4), Vector3(0.42, 1, 0.10), 23.0, 2.3], [Vector3(-3.4, -2, 1.0), Vector3(-0.36, 1, 0.16), 25.0, 2.1],
					[Vector3(0.6, -2, -3.6), Vector3(0.05, 1, -0.50), 20.0, 2.2], [Vector3(-1.4, -2, 3.8), Vector3(-0.16, 1, 0.62), 15.0, 1.7]]
		1:
			list = [[Vector3(-8.5, -2, 0), Vector3(0.62, 1, 0.05), 24.0, 2.4], [Vector3(8.0, -2, 1.0), Vector3(-0.50, 1, -0.06), 21.0, 2.1], [Vector3(-10.4, -2, 2.0), Vector3(-0.4, 1, 0.3), 13.0, 1.5], [Vector3(10.6, -2, -1.0), Vector3(0.5, 1, -0.2), 11.0, 1.4]]
		2:
			for i in 7:
				var lean := (i - 3) * 0.34
				list.append([Vector3(lean * 3.6, -1.6, rng.randf_range(-1.0, 1.0)), Vector3(lean, 1, rng.randf_range(-0.25, 0.25)), 17.0 - absf(i - 3) * 2.3 + rng.randf_range(-1.5, 1.5), rng.randf_range(1.1, 1.7)])
		3:
			list = [[Vector3(-7, 0.9, 0), Vector3(1, 0.10, 0.22), 19.0, 2.0], [Vector3(-3, -2, -3.2), Vector3(-0.5, 1, -0.35), 13.0, 1.7], [Vector3(2.4, -2, 3.0), Vector3(0.35, 1, 0.5), 9.0, 1.3], [Vector3(5, -1, -3.0), Vector3(0.9, 0.5, -0.5), 9.0, 1.2]]
	for i in list.size():
		_prism(gems, list[i][0], list[i][1], list[i][2], list[i][3], n * 1.7 + i * 1.3, rng, 3 if detail == 2 else 1)
	if detail > 0:
		for i in 14 if detail == 2 else 6: # small ones around the feet
			var from: Array = list[rng.randi() % list.size()]
			var angle := rng.randf() * TAU
			var out := Vector3(cos(angle), 0, sin(angle))
			_prism(gems, Vector3(from[0].x, -0.6, from[0].z) + out * from[3] * rng.randf_range(1.0, 1.7), out * rng.randf_range(0.3, 0.9) + Vector3.UP, rng.randf_range(2.0, 5.5), rng.randf_range(0.30, 0.75), rng.randf() * 7.0, rng, 1)
	for from: Array in list: # a skirt of salt
		for i in 3 if detail == 2 else 1:
			var angle := rng.randf() * TAU
			var size: float = from[3] * rng.randf_range(0.9, 1.4)
			Carving.lump(crust, Vector3(from[0].x, -0.35, from[0].z) + Vector3(cos(angle), 0, sin(angle)) * from[3] * 0.6, Vector3(size, size * 0.5, size), Basis(Vector3.UP, angle), 6 if detail == 2 else 3, WHITE, lumps, 0.5, 2.6)
	var mesh := ArrayMesh.new()
	gems.add_raw(mesh, _great_gem())
	crust.add_smooth(mesh, _salt())
	return mesh


## Prism salt to gather, up to 2.5 m.
static func cluster(n: int, count: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var gems := MeshBuilder.new()
	var crust := MeshBuilder.new()
	_prism(gems, Vector3.DOWN * 0.2, Vector3(rng.randf_range(-0.25, 0.25), 1, rng.randf_range(-0.25, 0.25)), rng.randf_range(2.1, 2.7), 0.34, rng.randf() * 7.0, rng, 1)
	for i in count:
		var angle := TAU * i / count + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle))
		_prism(gems, out * 0.34 + Vector3.DOWN * 0.15, out * rng.randf_range(0.35, 1.0) + Vector3.UP, rng.randf_range(0.8, 1.7), rng.randf_range(0.14, 0.24), rng.randf() * 7.0, rng, 1)
	Carving.lump(crust, Vector3.DOWN * 0.1, Vector3(0.95, 0.32, 0.85), Basis(Vector3.UP, rng.randf() * TAU), 6 if count > 4 else 3, WHITE, Carving.noise(n, 1.2, 3), 0.6, 2.4)
	var mesh := ArrayMesh.new()
	gems.add_raw(mesh, _gem())
	crust.add_smooth(mesh, _salt())
	return mesh


# --- Salt -------------------------------------------------------------------

static func _band(y: float, n: int) -> Color:
	var t := 0.5 + 0.5 * sin(y * 1.35 + n) * cos(y * 0.52 + n * 2.0)
	return WHITE.lerp(ROSE, smoothstep(0.45, 0.75, t)).lerp(DUSK, smoothstep(0.80, 0.98, t) * 0.8)


## A pillar the wind has left: hard layers stand out, soft ones are narrow, and a wide cap keeps the rain off. 7 to 14 m.
static func chimney(n: int, steps: int, sides: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	var lumps := Carving.noise(n, 0.42, 3)
	for part in rng.randi_range(1, 2) + 1:
		var tall := rng.randf_range(8.5, 13.5) * (1.0 if part == 0 else rng.randf_range(0.42, 0.72))
		var wide := rng.randf_range(1.0, 1.35) * (1.0 if part == 0 else 0.8)
		var angle := rng.randf() * TAU
		var foot := Vector3.ZERO if part == 0 else Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(2.0, 2.8)
		var lean := Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7))
		var line := PackedVector3Array()
		var half := PackedVector2Array()
		var colors := []
		var phase := rng.randf() * 9.0
		for i in steps + 1:
			var t := float(i) / steps
			var y := t * tall - 0.8
			var w := wide * (lerpf(1.75, 0.68, smoothstep(0.0, 0.42, t)) + 0.20 * sin(y * 1.7 + phase) + 0.12 * sin(y * 3.9 + phase * 2.0))
			w = lerpf(w, wide * 1.65, smoothstep(0.80, 0.86, t)) * sqrt(maxf(1.0 - pow(smoothstep(0.86, 1.0, t), 2.0), 0.0025))
			line.append(foot + lean * t * t + Vector3.UP * y)
			half.append(Vector2(w, w * 0.88))
			colors.append(_band(y + foot.x * 0.3, n))
		Carving.loft(b, line, half, Vector3.RIGHT.rotated(Vector3.UP, angle), sides, colors, 0.55, lumps)
	return Carving.finish(b, _rock())


## The wind has blown a gate into the salt. The way through leads along z, 9 m wide and 8 m high.
static func arch(n: int, steps: int, sides: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	var lumps := Carving.noise(n, 0.30, 3)
	var line := Carving.curve([Vector3(-7.0, -1.5, 0.5), Vector3(-6.6, 4.0, 0.2), Vector3(-4.0, 9.4, -0.3), Vector3(1.0, 11.2, 0.0), Vector3(5.6, 8.6, 0.4), Vector3(7.4, 3.4, 0.0), Vector3(7.8, -1.5, -0.6)], steps)
	var half := Carving.sizes([Vector2(2.6, 2.4), Vector2(1.7, 1.6), Vector2(1.9, 2.0), Vector2(1.2, 1.9), Vector2(1.9, 2.0), Vector2(1.8, 1.7), Vector2(2.9, 2.6)], steps)
	var colors := []
	for i in line.size():
		half[i] *= 1.0 + 0.13 * sin(line[i].y * 1.9 + n)
		colors.append(_band(line[i].y, n))
	Carving.loft(b, line, half, Vector3.BACK, sides, colors, 0.5, lumps)
	return Carving.finish(b, _rock())


## Blocks of salt that have grown into each other.
static func block(n: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	var lumps := Carving.noise(n, 0.9, 3)
	for i in 6:
		var angle := rng.randf() * TAU
		var size := rng.randf_range(0.35, 0.62) if i else 0.95
		var at := Vector3(cos(angle), 0, sin(angle)) * (0.0 if i == 0 else rng.randf_range(0.65, 1.15)) + Vector3.UP * size * rng.randf_range(0.1, 0.6)
		var basis := Basis(Vector3(rng.randf_range(-1, 1), 0.4, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.2, 0.9)) * Basis(Vector3.UP, angle)
		Carving.lump(b, at, Vector3(size, size * rng.randf_range(0.7, 1.0), size * rng.randf_range(0.8, 1.0)), basis, detail if i == 0 else maxi(detail - 2, 2), WHITE.lerp(ROSE, rng.randf() * 0.5), lumps, 0.25, 6.0)
	return Carving.finish(b, _salt())


## Three of the six seams around a plate of salt; the plates beside it have the others.
static func plate(n: int, steps: int, sides: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	var lumps := Carving.noise(n, 1.6, 2)
	for k in 3:
		var from := Vector3(cos(TAU * (k + 0.5) / 6.0), 0, sin(TAU * (k + 0.5) / 6.0)) * HEX
		var to := Vector3(cos(TAU * (k + 1.5) / 6.0), 0, sin(TAU * (k + 1.5) / 6.0)) * HEX
		var out := (from + to).normalized()
		var line := PackedVector3Array()
		var half := PackedVector2Array()
		for i in steps + 1:
			var t := float(i) / steps
			var free := sin(t * PI)
			line.append(from.lerp(to, t) + out * (rng.randf_range(-0.16, 0.16) * free) + Vector3.UP * rng.randf_range(-0.05, 0.02))
			half.append(Vector2(rng.randf_range(0.20, 0.46), rng.randf_range(0.05, 0.10)))
		Carving.loft(b, line, half, out, sides, [WHITE, WHITE], 0.8, lumps)
		if steps > 4 and rng.randf() < 0.6: # a slab that was pushed up
			var at := from.lerp(to, rng.randf_range(0.25, 0.75)) + out * rng.randf_range(-0.3, 0.3)
			Carving.lump(b, at, Vector3(rng.randf_range(0.4, 0.8), 0.07, rng.randf_range(0.3, 0.5)), Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.2, 0.6)), 3, WHITE, lumps, 0.4, 5.0)
	return Carving.finish(b, _salt())


## The rim of a basin of brine, built by the water itself: a swelling edge with drips on its outside (+z). 4 m long.
static func lip(n: int, steps: int, sides: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	var lumps := Carving.noise(n, 0.9, 3)
	var line := Carving.curve([Vector3(-2.2, -0.12, -0.35), Vector3(-1.0, 0.0, 0.05), Vector3(0.2, 0.02, 0.16), Vector3(1.1, 0.0, 0.02), Vector3(2.2, -0.12, -0.35)], steps)
	Carving.loft(b, line, Carving.sizes([Vector2(0.40, 0.26), Vector2(0.55, 0.34), Vector2(0.62, 0.38), Vector2(0.52, 0.32), Vector2(0.40, 0.26)], steps), Vector3.BACK, sides, [WHITE, WHITE], 0.5, lumps)
	if steps > 3:
		for i in 7:
			var x := -1.9 + i * 0.62 + rng.randf_range(-0.15, 0.15)
			var long := rng.randf_range(0.7, 2.0)
			var from := Vector3(x, 0.05, 0.38 - x * x * 0.10)
			Carving.loft(b, Carving.curve([from, from + Vector3(0, -long * 0.45, 0.30), from + Vector3(0, -long, 0.52)], 4), Carving.sizes([Vector2(0.30, 0.24), Vector2(0.24, 0.18), Vector2(0.05, 0.05)], 4), Vector3.RIGHT, maxi(sides - 1, 4), [WHITE, ROSE], 0.4, lumps)
	return Carving.finish(b, _salt())


# --- The geode --------------------------------------------------------------

static func _ragged(lumps: FastNoiseLite, across: float) -> float:
	return 0.80 + 0.20 * lumps.get_noise_1d(across * 9.0) + 0.16 * lumps.get_noise_1d(across * 31.0 + 50.0) - 0.45 * pow(absf(across), 2.6)


## A piece of the broken shell: it stands with its hollow, glittering side towards +z. About 20 m wide and 17 m high.
static func shell(n: int, detail: int, gems_count: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	var gems := MeshBuilder.new()
	var lumps := Carving.noise(n, 0.22, 3)
	var wide := detail * 2
	# Both sides of the plate: a part of a ball around (0, 1, 15).
	var spot := func(across: float, up: float, radius: float) -> Vector3:
		var high := lerpf(-0.35, 1.18, up * _ragged(lumps, across))
		var angle := across * 0.72 * (1.0 - 0.25 * up)
		return Vector3(sin(angle) * cos(high), sin(high), -cos(angle) * cos(high)) * radius + Vector3(0, 1.0, 13.0)
	var rows: Array[int] = []
	for layer in 2:
		rows.append(b.verts.size())
		for k in detail + 1:
			for i in wide + 1:
				var across := float(i) / wide * 2.0 - 1.0
				var up := float(k) / detail
				var radius := (16.0 if layer == 0 else 14.4 + 1.3 * smoothstep(0.75, 1.0, maxf(up, absf(across))))
				var at: Vector3 = spot.call(across, up, radius)
				at += (at - Vector3(0, 1, 13)).normalized() * lumps.get_noise_3dv(at * 1.7) * (1.8 if layer == 0 else 0.7)
				b.add(at, Vector3.UP, DUSK.lerp(WHITE, 0.5 + 0.5 * lumps.get_noise_3dv(at)) if layer == 0 else Color(0.92, 0.60, 0.86, 0.0).lerp(Color(1.05, 0.88, 0.98, 0.0), up))
	var row := wide + 1
	for k in detail:
		for i in wide:
			var a := rows[0] + k * row + i
			b.indices.append_array([a, a + 1, a + row, a + 1, a + row + 1, a + row])
			a = rows[1] + k * row + i
			b.indices.append_array([a, a + row, a + 1, a + 1, a + row, a + row + 1])
	for i in wide: # the broken edge on top
		var a := detail * row + i
		b.indices.append_array([rows[0] + a, rows[0] + a + 1, rows[1] + a, rows[0] + a + 1, rows[1] + a + 1, rows[1] + a])
	for k in detail:
		for edge in 2:
			var a := k * row + edge * wide
			var p := [rows[0] + a, rows[0] + a + row, rows[1] + a, rows[0] + a + row, rows[1] + a + row, rows[1] + a]
			if edge == 1:
				p = [rows[0] + a, rows[1] + a, rows[0] + a + row, rows[0] + a + row, rows[1] + a, rows[1] + a + row]
			b.indices.append_array(p)
	for i in gems_count:
		var across := rng.randf_range(-0.82, 0.82)
		var up := rng.randf_range(0.16, 0.90)
		var at: Vector3 = spot.call(across, up, 15.0)
		var inward := (Vector3(0, 1, 13) - at).normalized()
		var size := rng.randf_range(0.7, 1.0) * (1.0 if gems_count > 80 else 1.45)
		_geode_gem(gems, at, inward + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.3, 0.4), rng.randf_range(-0.3, 0.3)), rng.randf_range(1.4, 3.6) * size, rng.randf_range(0.28, 0.62) * size, up, rng)
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, _rock())
	if gems_count > 0:
		gems.add_raw(mesh, _gem())
	return mesh


static func _geode_gem(b: MeshBuilder, at: Vector3, way: Vector3, long: float, wide: float, light: float, rng: RandomNumberGenerator) -> void:
	var color := Color(0.66, 0.44, 1.0).lerp(Color(1.0, 0.62, 0.90), clampf(light + rng.randf_range(-0.35, 0.35), 0.0, 1.0)).lightened(rng.randf() * 0.25)
	Props._crystal(b, at, way, long, wide, color, rng)


## Crystals that cover a slope: they grow out of ground that rises towards -z.
static func lining(n: int, count: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var gems := MeshBuilder.new()
	for i in count:
		var x := rng.randf_range(-2.6, 2.6)
		var s := rng.randf_range(-2.0, 2.0)
		var at := Vector3(x, -s * 0.75 - 0.4, s)
		var way := Vector3(rng.randf_range(-0.45, 0.45) + x * 0.12, 1.0, 0.75 + rng.randf_range(-0.35, 0.45))
		var share := 1.0 - (x * x / 9.0 + s * s / 6.0) * 0.6
		_geode_gem(gems, at, way, rng.randf_range(1.4, 3.8) * share * (1.0 if count > 12 else 1.25), rng.randf_range(0.26, 0.60) * (1.0 if count > 12 else 1.5), rng.randf(), rng)
	return Carving.finish(gems, _gem(), false)


# --- What still lives here --------------------------------------------------

## A tree that died long ago, white with salt.
static func bleached(n: int, sides: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	var tall := rng.randf_range(4.0, 5.6)
	var bend := Vector3(rng.randf_range(-1.1, 1.1), 0, rng.randf_range(-1.1, 1.1))
	var trunk := Carving.curve([Vector3.DOWN * 0.4, bend * 0.10 + Vector3.UP * tall * 0.3, bend * 0.5 + Vector3.UP * tall * 0.65, bend + Vector3.UP * tall], 8)
	b.tube(trunk, PackedFloat32Array([0.52, 0.34, 0.29, 0.25, 0.22, 0.17, 0.13, 0.08, 0.03]), sides, WHITE, WHITE, 2.0, 0.12)
	for i in 7:
		var k := 2 + i * 5 / 7
		var angle := i * 2.4 + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(angle), 0, sin(angle))
		var long := rng.randf_range(1.2, 2.3) * (1.1 - i * 0.07)
		var tip := trunk[k] + out * long + Vector3.UP * long * rng.randf_range(0.35, 0.9)
		var middle := trunk[k].lerp(tip, 0.5) + Vector3.DOWN * 0.22 + out * 0.15
		b.tube(PackedVector3Array([trunk[k], middle, tip]), PackedFloat32Array([0.15, 0.09, 0.02]), maxi(sides - 3, 3), WHITE, WHITE, 2.0)
		if sides > 5:
			for sign: float in [-1.0, 1.0]:
				var twig := out.rotated(Vector3.UP, sign * 0.8)
				b.tube(PackedVector3Array([middle, middle + twig * long * 0.35 + Vector3.UP * long * 0.18, middle + twig * long * 0.52 + Vector3.UP * long * 0.42]), PackedFloat32Array([0.06, 0.035, 0.01]), 3, WHITE, WHITE)
	return Carving.finish(b, Carving.bark("salt", Color(1.75, 1.62, 1.62), 0.95))


static func _stalks(b: MeshBuilder, rng: RandomNumberGenerator, count: int, wide: float, tall: float, thick: float, low: Color, high: Color) -> void:
	for i in count:
		var angle := i * 2.39996
		var out := Vector3(cos(angle), 0, sin(angle)) * sqrt(float(i + 1) / count)
		var from := out * wide * 0.35
		var tip := out * wide + Vector3.UP * tall * rng.randf_range(0.65, 1.1) * (1.15 - out.length() * 0.45)
		var middle := from.lerp(tip, 0.5) + out * wide * 0.16
		b.tube(PackedVector3Array([from, middle, tip]), PackedFloat32Array([thick * 0.7, thick, thick * 0.35]), 4, low, high)


## Red stalks full of water, thick as fingers.
static func brine_bush(n: int, count: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	_stalks(b, rng, count, 0.95, 1.05, 0.055 if count > 20 else 0.11, Color(0.44, 0.10, 0.20, 0.0), Color(1.0, 0.42, 0.40, 0.0))
	return Carving.finish(b, Props.material("foliage"), false)


static func _wort(n: int, count: int, low: Color, high: Color) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	_stalks(b, rng, count, 0.30, 0.30, 0.020, low, high)
	return Props._plant(b)


static func _grains() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var b := MeshBuilder.new()
	for i in 5:
		var size := rng.randf_range(0.03, 0.09)
		Carving.lump(b, Vector3(rng.randf_range(-0.3, 0.3), size * 0.3, rng.randf_range(-0.3, 0.3)), Vector3.ONE * size, Basis(Vector3(rng.randf(), 1, rng.randf()).normalized(), rng.randf() * 3.0), 2, WHITE, Carving.noise(3), 0.2, 6.0)
	return Carving.finish(b, _salt())


static func _glints() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var b := MeshBuilder.new()
	for i in 4:
		var angle := rng.randf() * TAU
		var out := Vector3(cos(angle), 0, sin(angle))
		_prism(b, out * rng.randf_range(0.0, 0.1) + Vector3.DOWN * 0.03, out * rng.randf_range(0.2, 1.0) + Vector3.UP, rng.randf_range(0.14, 0.34), rng.randf_range(0.03, 0.05), rng.randf() * 7.0, rng, 1)
	return Carving.finish(b, _gem(), false)
