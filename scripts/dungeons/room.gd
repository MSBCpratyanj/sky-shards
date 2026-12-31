extends Node3D
## What all rooms of a dungeon share: the hall itself, its lamps, flames, air and water, the gate of its way out, tablets
## with hints, things that can be used. The rooms in scripts/dungeons/rooms/ add what is to be solved.
##
## In three steps, so that nothing stutters: build() works out the stones on another thread and touches no node; the list of
## jobs() makes nodes of it on the main thread, a few in each frame; then furnish() adds what moves.
## A room is measured from its way in: (0, 0, 0) is the middle of the threshold, one walks in to +Z.

const Mason = preload("res://scripts/dungeons/mason.gd")
const Dressing = preload("res://scripts/dungeons/dressing.gd")
const Gate = preload("res://scripts/dungeons/gate.gd")
const Looks = preload("res://scripts/ancient/looks.gd")
const Gfx = preload("res://scripts/core/gfx.gd")

const NOWHERE := -1000.0
const DEVICE := "until" ## the hook does not hold on bodies with this, see hook.gd

static var _shaders := {}

var main: Node
var run: Node ## scripts/dungeons/run.gd
var spec: Dictionary = {} ## from plan.gd: kind, w, d, h, exit, seed, hard, data, number
var theme: Dictionary = {}
var biome := "dunes"
var w := 20.0
var d := 20.0
var h := 8.0
var data: Dictionary = {}
var solved := false
var made := false ## everything is there
var shaft_nodes: Array[MeshInstance3D] = []
var gate: Gate
var look: ShaderMaterial
var lamps: Array[Dictionary] = []
var base: StaticBody3D
var clock := 0.0
var tried := 0.0 ## seconds in here, for the clue

var _m: Mason
var _meshes: Array[ArrayMesh] = []
var _pieces := {}
var _flames: MultiMesh
var _keep: Array[Rect2] = []


# --- For the rooms ----------------------------------------------------------

## What this room is like for a dungeon: { w, d, h, exit: [wall, offset, height], data }. Pure, for plan.gd and the tests.
static func design(_rng: RandomNumberGenerator, _hard: float) -> Dictionary:
	return {}


func build(_m2: Mason) -> void: ## stones; on another thread
	pass


func furnish() -> void: ## what moves or is used; main thread
	pass


func step(_delta: float) -> void: ## each physics step while the player is in this room
	pass


func enter() -> void: ## the player has come in
	pass


func leave() -> void:
	pass


func settle() -> void: ## it was solved before: show it that way
	pass


func clue() -> String: ## when the hint was not enough
	return ""


## The height of water over a place of this room, or NOWHERE.
func water_at(_at: Vector3) -> float:
	return NOWHERE


## Where one comes to after a fall in this room.
func start() -> Vector3:
	return Vector3(0, 0.1, 1.6)


## The lowest place where one can still stand.
func bottom() -> float:
	return -1.0


# --- Making it --------------------------------------------------------------

func setup(game: Node, of: Node, what: Dictionary) -> void:
	main = game
	run = of
	spec = what
	biome = of.biome
	theme = of.theme
	w = what["w"]
	d = what["d"]
	h = what["h"]
	data = what.get("data", {})
	name = "%s_%d" % [String(what["kind"]).capitalize(), what.get("index", 0)]
	look = Looks.of(biome + "_deep").duplicate()
	look.set_shader_parameter("power", 0.42)


func mason(rng_seed: int) -> Mason:
	var m := Mason.new(rng_seed, biome + "_deep")
	m.biome = biome
	m.fire = Color(theme["fire"])
	m.energy = Looks.PLACES[biome][1] if Looks.PLACES.has(biome) else Color(0.2, 0.9, 0.9)
	return m


## On another thread.
func work() -> void:
	_m = mason(int(spec.get("seed", 1)))
	_m.split = true
	build(_m)
	Dressing.dress(_m, w, d, h, _keep, spec.get("much", 1.0))
	_m.bake(Color(theme["ambient"]).lerp(Color(0.36, 0.46, 0.72), 0.4) * 0.26)
	_meshes = [_m.mesh(), _m.detail()]


## Small steps for the main thread.
func jobs() -> Array[Callable]:
	var list: Array[Callable] = []
	lamps = _m.lamps
	base = StaticBody3D.new()
	base.collision_layer = 1
	base.set_meta(DEVICE, true)
	list.append(func() -> void:
		for i in 2:
			if _meshes[i] == null:
				continue
			var node := MeshInstance3D.new()
			node.mesh = _meshes[i]
			node.material_override = look
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if i == 1:
				node.visibility_range_end = Mason.DETAIL_END
			add_child(node)
		add_child(base))
	var solids := _m.solids
	for from in range(0, solids.size(), 14):
		list.append(func() -> void:
			var some := Mason.new(1, biome)
			some.solids = solids.slice(from, from + 14)
			some.add_solids(base))
	list.append(_add_flames)
	list.append(_add_air)
	for one: Dictionary in _m.shafts:
		list.append(shaft.bind(one["at"], one["wide"], one["tall"], one["color"], one["strength"]))
	for one: Dictionary in _m.falls:
		list.append(fall.bind(one["from"], one["to"], one["wide"], one["kind"]))
	list.append(func() -> void:
		if spec.has("gated"):
			gate = add_gate(spec["exit"])
		furnish()
		made = true)
	return list


static func shader(id: String) -> Shader:
	if not _shaders.has(id):
		_shaders[id] = load("res://shaders/dungeons/%s.gdshader" % id)
	return _shaders[id]


static func noise() -> Texture2D:
	return load("res://assets/textures/moss_albedo.png")


func material(id: String, values := {}) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = shader(id)
	result.set_shader_parameter("noise", noise())
	for key: String in values:
		result.set_shader_parameter(key, values[key])
	return result


## A thing that moves by itself, made with the kit; `key`: the same mesh is used again. It is lit like the place `at`.
func piece(make: Callable, key := "", at := Vector3.INF) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if key == "" or not _pieces.has(key):
		var m := mason(hash(key) & 0xffff)
		make.call(m)
		m.lamps.clear()
		m.flames.clear()
		m.bake(light_at(at if at.is_finite() else Vector3(0, 1.5, d * 0.5)))
		_pieces[key] = m.mesh()
	node.mesh = _pieces[key]
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## About how much light of the lamps there is at a place.
func light_at(at: Vector3) -> Color:
	var sum := Vector3(0.02, 0.02, 0.02)
	for one in lamps:
		var far := at.distance_squared_to(one["at"])
		var r: float = one["reach"]
		if far < r * r:
			var c: Color = one["color"]
			var fade := 1.0 - far / (r * r)
			sum += Vector3(c.r * c.r, c.g * c.g, c.b * c.b) * float(one["power"]) * (fade * fade * 1.4 / (0.55 + far * 0.05))
	return Color(sum.x, sum.y, sum.z)


# --- Fire, air, water -------------------------------------------------------

func _add_flames() -> void:
	if _m.flames.is_empty():
		return
	_flames = flame_mesh(_m.flames)


## Flames at places; `w` of each is its size. Their seed and strength can be changed with burn().
func flame_mesh(places: Array[Vector4], colors: Array = []) -> MultiMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.25)
	quad.center_offset = Vector3(0, 0.52, 0)
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_custom_data = true
	all.mesh = quad
	all.instance_count = places.size()
	for i in places.size():
		var p := places[i]
		all.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * p.w), Vector3(p.x, p.y, p.z)))
		all.set_instance_custom_data(i, Color(fposmod(i * 0.37 + 0.13, 1.0), 1.0, 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = all
	var pair: Array = colors if not colors.is_empty() else theme["flame"]
	node.material_override = material("deep_flame", { "inner": Color(pair[0]), "outer": Color(pair[1]) })
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-w, -12, -2), Vector3(w * 2.0, h + 24.0, d + 4.0))
	add_child(node)
	return all


static func burn(all: MultiMesh, i: int, amount: float) -> void:
	all.set_instance_custom_data(i, Color(fposmod(i * 0.37 + 0.13, 1.0), amount, 0, 0))


## Dust, embers, snow or petals in the whole room, in one mesh.
func _add_air() -> void:
	var room := Vector3(w, h + 1.0 - bottom(), d)
	var count := clampi(int(w * d * 0.28), 20, 170)
	if Gfx.instance:
		count = int(count * clampf(Gfx.instance.value("particles"), 0.3, 1.0))
	var points := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var petal: float = theme["petal"]
	for i in count:
		var at := Vector3(rng.randf(), rng.randf(), rng.randf()) * room
		var size := rng.randf_range(0.012, 0.035) if petal < 0.5 else rng.randf_range(0.05, 0.09)
		var seed_ := rng.randf()
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			points.append(at)
			uv.append(c)
			uv2.append(Vector2(size, seed_))
		index.append_array([i * 4, i * 4 + 1, i * 4 + 2, i * 4, i * 4 + 2, i * 4 + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = Vector3(-w * 0.5, bottom(), 0)
	node.custom_aabb = AABB(Vector3.ZERO, room)
	var way: Array = theme["drift"]
	node.material_override = material("deep_air", { "color": Color(theme["air"]), "room": room, "drift": Vector3(way[0], way[1], way[2]), "petal": petal })
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func shaft(at: Vector3, wide: float, tall: float, color: Color, strength := 0.4) -> MeshInstance3D:
	var cone := CylinderMesh.new()
	cone.top_radius = wide * 0.9
	cone.bottom_radius = wide * 1.9
	cone.height = tall
	cone.cap_top = false
	cone.cap_bottom = false
	cone.radial_segments = 20
	cone.rings = 1
	var node := MeshInstance3D.new()
	node.mesh = cone
	node.position = at + Vector3.DOWN * tall * 0.5
	node.material_override = material("deep_shaft", { "color": color, "strength": strength })
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("strength", strength)
	shaft_nodes.append(node)
	add_child(node)
	return node


const FALLS := { "sand": [Color(0.93, 0.70, 0.40), 0.38, 2.6, 0.95], "lava": [Color(1.0, 0.36, 0.07), 1.5, 0.35, 1.0], "water": [Color(0.55, 0.92, 0.95), 0.22, 3.2, 0.7] }


## A curtain of something that runs down.
func fall(from: Vector3, to: Vector3, wide: float, kind: String) -> MeshInstance3D:
	var how: Array = FALLS[kind]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flat := (to - from) * Vector3(1, 0, 1)
	var out := flat.normalized() if flat.length() > 0.02 else Vector3.BACK
	var side := out.cross(Vector3.UP)
	var tall := from.y - to.y
	var rows := 5
	for i in rows + 1:
		var t := float(i) / rows
		for k in 5:
			var u := k / 4.0
			var bulge := out * 0.16 * sin(PI * u)
			tool.set_color(Color(clampf(minf(u, 1.0 - u) * 4.0, 0, 1), smoothstep(0.0, 0.05, t) * (1.0 if kind == "lava" else smoothstep(1.0, 0.86, t)), 0))
			tool.set_uv(Vector2(u * wide, t * tall))
			tool.set_normal(out)
			tool.add_vertex(from.lerp(to, t) * Vector3(0, 1, 0) + (from + flat * t * t) * Vector3(1, 0, 1) + side * (u - 0.5) * wide * (1.0 + t * 0.25) + bulge)
	for i in rows:
		for k in 4:
			var a := i * 5 + k
			for n: int in [a, a + 1, a + 6, a, a + 6, a + 5]:
				tool.add_index(n)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = material("deep_fall", { "color": how[0], "glow": how[1], "speed": how[2], "thick": how[3] })
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## A surface of water over part of the floor. Move it by its y.
func pool(x0: float, x1: float, z0: float, z1: float, y: float) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2(x1 - x0, z1 - z0)
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.position = Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)
	node.material_override = material("deep_water", { "deep": Color(theme["water"][0]), "shine": Color(theme["water"][1]), "glow": 0.42 })
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


# --- Doors, devices, hints --------------------------------------------------

## The place of a doorway [wall, offset, height] and the turn of something in it.
func door_place(door: Array) -> Transform3D:
	var at: Vector3 = { "front": Vector3(door[1], 0, -0.5), "back": Vector3(door[1], 0, d + 0.5), "left": Vector3(-w * 0.5 - 0.5, 0, door[1]), "right": Vector3(w * 0.5 + 0.5, 0, door[1]) }[door[0]]
	return Transform3D(Basis(Vector3.UP, Mason.looking(door[0])), at + Vector3.UP * float(door[2]))


func add_gate(door: Array) -> Gate:
	var one := Gate.new()
	one.transform = door_place(door)
	add_child(one)
	one.setup(run, self, door[3] if door.size() > 3 else Mason.DOOR)
	return one


## A body that can be used. Slightly narrower at its top, so that nobody gets caught at it.
func device(at: Vector3, wide: float, tall: float, text: Callable, action: Callable, parent: Node3D = null) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = at
	body.set_meta(DEVICE, true)
	var shape := CollisionShape3D.new()
	var form := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for level: Vector2 in [Vector2(wide, 0.0), Vector2(wide * 0.86, tall)]:
		for i in 8:
			var a := TAU * i / 8.0
			points.append(Vector3(cos(a) * level.x, level.y, sin(a) * level.x))
	form.points = points
	shape.shape = form
	body.add_child(shape)
	(parent if parent else self).add_child(body)
	main.building.make_usable(body, text, action)
	return body


## The slab with writing, part of the walls. furnish() calls tablet() for the same place.
static func tablet_stone(m: Mason, at: Vector3, turn: float) -> void:
	var before := m.enter(at, turn)
	m.box(m.DARK, Vector3(0, 0.25, 0), Vector3(1.7, 0.5, 0.8), 0.05, 0.0, m.DOWN)
	m.block(m.PALE, PackedVector3Array([Vector3(-0.72, 0.5, -0.28), Vector3(0.72, 0.5, -0.28), Vector3(0.72, 0.5, 0.26), Vector3(-0.72, 0.5, 0.26),
			Vector3(-0.66, 1.72, -0.02), Vector3(0.66, 1.72, -0.02), Vector3(0.66, 1.72, 0.26), Vector3(-0.66, 1.72, 0.26)]), 0.04, m.DOWN)
	for i in 4:
		var t := 0.18 + i * 0.21
		m.block(m.STONE, PackedVector3Array([Vector3(-0.56, 0.5 + t * 1.22 - 0.09, -0.30 + t * 0.26), Vector3(0.56, 0.5 + t * 1.22 - 0.09, -0.30 + t * 0.26), Vector3(0.56, 0.5 + t * 1.22 - 0.09, -0.2 + t * 0.26), Vector3(-0.56, 0.5 + t * 1.22 - 0.09, -0.2 + t * 0.26),
				Vector3(-0.56, 0.5 + t * 1.22 + 0.10, -0.26 + t * 0.26), Vector3(0.56, 0.5 + t * 1.22 + 0.10, -0.26 + t * 0.26), Vector3(0.56, 0.5 + t * 1.22 + 0.10, -0.16 + t * 0.26), Vector3(-0.56, 0.5 + t * 1.22 + 0.10, -0.16 + t * 0.26)]), 0.0, m.BACK, m.RUNES)
	m.box(m.BRONZE, Vector3(0, 1.78, 0.12), Vector3(1.5, 0.12, 0.42), 0.025)
	m.lamp(Vector3(0, 1.4, -0.9), m.energy, 3.4, 0.55)
	m.solid_taper(Vector3.ZERO, Vector2(1.75, 0.85), Vector2(1.4, 0.5), 1.8)
	m.leave(before)


func tablet(at: Vector3, turn: float, words: Array) -> StaticBody3D:
	var text: String = words[absi(int(spec.get("seed", 0))) % words.size()] if not words.is_empty() else ""
	var read := [0]
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.set_meta(DEVICE, true)
	body.transform = Transform3D(Basis(Vector3.UP, turn), at)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 1.5, 0.7)
	shape.shape = box
	shape.position.y = 1.0
	body.add_child(shape)
	add_child(body)
	main.building.make_usable(body, func() -> String: return "Read the tablet", func() -> void:
		read[0] += 1
		var more := clue()
		if not solved and more != "" and read[0] > 1 and (tried > float(run.rules.get("hint_after", 90)) or read[0] > 3):
			say(more)
		else:
			say("\"%s\"" % text)
		run.sound("chip_crystal", body.global_position + Vector3.UP, 0.0, 0.7))
	return body


## A lever: a bronze arm on a stone that turns over when used. Returns the arm; its x turn is the state.
func lever(at: Vector3, turn: float, text: Callable, action: Callable, parent: Node3D = null) -> Node3D:
	var foot := piece(func(m: Mason) -> void:
		m.box(m.DARK, Vector3(0, 0.12, 0), Vector3(0.8, 0.24, 0.9), 0.04, 0.0, m.DOWN)
		m.taper(m.STONE, Vector3(0, 0.24, 0), Vector2(0.5, 0.62), Vector2(0.36, 0.44), 0.62, 0.035)
		for s: float in [-1.0, 1.0]:
			m.box(m.BRONZE, Vector3(s * 0.2, 0.84, 0), Vector3(0.07, 0.34, 0.34), 0.02)
		, "lever foot", at)
	foot.transform = Transform3D(Basis(Vector3.UP, turn), at)
	(parent if parent else self).add_child(foot)
	var arm := piece(func(m: Mason) -> void:
		m.pipe(m.BRONZE, PackedVector3Array([Vector3(0, -0.1, 0), Vector3(0, 0.85, 0)]), PackedFloat32Array([0.06, 0.04]), 7)
		m.gem(m.CYAN, Vector3(0, 0.98, 0), 0.12, 0.34)
		m.pipe(m.BRONZE, PackedVector3Array([Vector3(-0.24, 0, 0), Vector3(0.24, 0, 0)]), PackedFloat32Array([0.07, 0.07]), 7)
		, "lever arm", at)
	arm.position = Vector3(0, 0.88, 0)
	arm.rotation.x = -0.7
	foot.add_child(arm)
	device(Vector3.ZERO, 0.5, 1.6, text, action, foot)
	return arm


func throw(arm: Node3D, to: float) -> void:
	var tween := create_tween()
	tween.tween_property(arm, "rotation:x", to, 0.35).set_trans(Tween.TRANS_BACK)
	run.sound("chip_crystal", arm.global_position, 3.0, 0.5)


# --- Playing ----------------------------------------------------------------

func say(text: String) -> void:
	main.building.message.emit(text)


## The player in the room.
func player_at() -> Vector3:
	return to_local(main.player.global_position)


func holds(at: Vector3, more := 0.6) -> bool:
	return absf(at.x) < w * 0.5 + more and at.z > -more and at.z < d + more


func solve() -> void:
	if solved:
		return
	solved = true
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void: look.set_shader_parameter("power", value), 0.42, 1.0, 1.6)
	run.sound("discovery", to_global(Vector3(0, 2, d * 0.5)), 2.0, 1.0)
	if gate:
		gate.open()
	run.room_solved(self)


## It was solved on an earlier visit.
func already() -> void:
	solved = true
	look.set_shader_parameter("power", 1.0)
	if gate:
		gate.open(true)
	settle()
