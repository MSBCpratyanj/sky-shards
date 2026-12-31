extends RefCounted
## Models of the fruits in data/fruits.json: how they hang in a crown, and one for the hand.

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Props = preload("res://scripts/world/world_props.gd")

const STEM := Color(0.42, 0.28, 0.20, 0.0)
const LEAF := Color(0.36, 0.70, 0.36, 0.0)
const STEPS := 6 ## looks of growing fruit

## Outlines from the bottom to the top as [height, radius]; `size` is the radius on a tree, `count` how many hang there.
const FORMS := {
	"plum": { "size": 0.125, "count": 13, "rows": [[-1.0, 0.0], [-0.92, 0.40], [-0.70, 0.72], [-0.30, 0.96], [0.10, 1.0], [0.50, 0.86], [0.80, 0.56], [0.88, 0.28], [0.80, 0.0]] },
	"fig": { "size": 0.125, "count": 11, "ribs": 7, "rows": [[-0.95, 0.0], [-0.90, 0.36], [-0.66, 0.74], [-0.25, 0.94], [0.15, 0.80], [0.50, 0.50], [0.85, 0.27], [1.15, 0.17], [1.22, 0.0]] },
	"pear": { "size": 0.125, "count": 10, "rows": [[-1.0, 0.0], [-0.93, 0.42], [-0.70, 0.78], [-0.30, 0.94], [0.10, 0.82], [0.45, 0.56], [0.80, 0.42], [1.10, 0.33], [1.25, 0.18], [1.26, 0.0]] },
	"melon": { "size": 0.185, "count": 6, "ribs": 8, "rows": [[-0.84, 0.0], [-0.78, 0.42], [-0.54, 0.80], [-0.12, 1.0], [0.30, 0.94], [0.60, 0.66], [0.75, 0.32], [0.70, 0.0]] },
}

static var _in_hand := {}


## All fruit of one tree below the outer pads of its crown, which are [middle, half size].
static func crown(fruit: Dictionary, pads: Array, rng_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var form: Dictionary = FORMS[fruit["shape"]]
	var b := MeshBuilder.new()
	var middle: Vector3 = pads[0][0]
	for i in int(form["count"]):
		var pad: Array = pads[2 + i % (pads.size() - 2)]
		var out: Vector3 = (pad[0] - middle) * Vector3(1, 0, 1)
		var angle := atan2(out.z, out.x) + rng.randf_range(-1.25, 1.25) # on the outer side, where it is seen
		var half: Vector3 = pad[1]
		var share := rng.randf_range(0.66, 0.94)
		var from: Vector3 = pad[0] + Vector3(cos(angle) * half.x * share, -half.y * sqrt(1.0 - share * share) * 0.95, sin(angle) * half.z * share)
		var size: float = form["size"] * rng.randf_range(0.88, 1.12)
		_add(b, fruit, from + Vector3.DOWN * (size * 1.5 + rng.randf_range(0.0, 0.10)), size, 10, 0.10, rng.randf() * TAU)
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, Props.material("fruit"))
	return mesh


## The look of fruit that is still growing, in a few steps that all trees share; null when ripe.
static func growing(grown: float) -> Material:
	var step := floori(grown * STEPS)
	if step >= STEPS:
		return null
	var look := Props.material("fruit", str(step))
	look.set_shader_parameter("ripe", (step + 0.6) / STEPS)
	return look


## In the palm, like the food in world_props.gd.
static func in_hand(fruit: Dictionary) -> ArrayMesh:
	if not _in_hand.has(fruit["id"]):
		var b := MeshBuilder.new()
		_add(b, fruit, Vector3(0, -0.075, -0.085), 0.058 if fruit["shape"] != "melon" else 0.078, 16, 0.0, 0.6)
		var mesh := ArrayMesh.new()
		b.add_raw(mesh, Props.material("feather"))
		_in_hand[fruit["id"]] = mesh
	return _in_hand[fruit["id"]]


static func _add(b: MeshBuilder, fruit: Dictionary, at: Vector3, size: float, sides: int, glow: float, turn: float) -> void:
	var form: Dictionary = FORMS[fruit["shape"]]
	var rows: Array = form["rows"]
	var ribs := int(form.get("ribs", 0))
	var high := Color.html(fruit["color"])
	var low := Color.html(fruit["low"])
	var first := b.verts.size()
	for i in rows.size():
		var before: Array = rows[maxi(i - 1, 0)]
		var after: Array = rows[mini(i + 1, rows.size() - 1)]
		var slope := Vector2(after[0] - before[0], before[1] - after[1]).normalized() # how far the side looks outwards and up
		if i == 0 or i == rows.size() - 1:
			slope = Vector2(0.0, -1.0 if i == 0 else 1.0)
		for s in sides + 1:
			var angle := turn + TAU * (s % sides) / sides
			var out := Vector3(cos(angle), 0, sin(angle))
			var color := low.lerp(high, smoothstep(-0.9, 0.7, float(rows[i][0])))
			if ribs > 0:
				color = color.lerp(high.lightened(0.35), 0.45 * (0.5 + 0.5 * cos((angle - turn) * ribs)) * float(rows[i][1]))
			color.a = glow
			b.add(at + (out * float(rows[i][1]) + Vector3.UP * float(rows[i][0])) * size, (out * slope.x + Vector3.UP * slope.y).normalized(), color)
		if i > 0:
			b.join_rows(first + (i - 1) * (sides + 1), first + i * (sides + 1), sides)
	var top := at + Vector3.UP * size * float(rows[-1][0])
	b.tube(PackedVector3Array([top, top + Vector3(0.08, 0.36, 0) * size, top + Vector3(0.05, 0.75, 0.05) * size]), PackedFloat32Array([0.09 * size, 0.07 * size, 0.09 * size]), 4, STEM, STEM)
	var way := Vector3(cos(turn), 0.25, sin(turn)).normalized()
	b.leaf(top + Vector3.UP * size * 0.25, way, Vector3.UP, size * 1.35, size * 0.75, LEAF, Vector3.UP, 0.0, 1.0)
	for i in range(first, b.verts.size()): # berries.gdshader lets each swell around its middle
		b.uvs[i] = Vector2(at.y, 0.0)
		b.uv2s[i] = Vector2(at.x, at.z)
