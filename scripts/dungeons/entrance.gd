extends Node3D
## The way down into a dungeon: a stepped platform of the ancients with a gatehouse, from which steps lead into the dark.
## It stands on level ground at the place `dungeon` of an isle and looks towards the road that leads there, -Z of its own.

const Mason = preload("res://scripts/dungeons/mason.gd")
const Dressing = preload("res://scripts/dungeons/dressing.gd")
const Room = preload("res://scripts/dungeons/room.gd")
const Looks = preload("res://scripts/ancient/looks.gd")

const REACH := 17.0 ## nothing is built closer than this
const TOP := 2.4 ## height of the platform
const C := Vector3(0, 0, 3.3) ## the middle of the platform
const HALF := 2.1 ## half the width of the way down

var main: Node
var system: Node
var id := ""
var biome := "dunes"
var theme := {}
var look: ShaderMaterial
var body: StaticBody3D
var made := false

var _m: Mason
var _meshes: Array[ArrayMesh] = []
var _task := -1
var _helper: Room
var _covered := false
var _wait := 0.0


func setup(game: Node, of: Node, isle: String, of_biome: String) -> void:
	main = game
	system = of
	id = isle
	biome = of_biome if Looks.PLACES.has(of_biome) else "dunes"
	theme = of.rules["biomes"].get(biome, of.rules["biomes"]["dunes"])
	name = "DungeonEntrance"
	look = Looks.of(biome).duplicate()
	Mason.warm()


func _ready() -> void:
	_task = WorkerThreadPool.add_task(_work, false, "dungeon entrance")
	refresh()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## On the steps, where one comes to again.
func threshold() -> Vector3:
	return global_transform * Vector3(0, TOP + 0.1, -2.6)


## Brighter while it can be entered.
func refresh() -> void:
	look.set_shader_parameter("power", 1.0 if system.rests(id) <= 0.0 else 0.12)


# --- Making it --------------------------------------------------------------

func _work() -> void:
	var m := Mason.new(hash(id) & 0xffff, biome)
	m.split = true
	m.biome = biome
	m.fire = Color(theme["fire"])
	m.energy = Looks.PLACES[biome][1]
	_build(m)
	_dress(m)
	_m = m
	_meshes = [m.mesh(), m.detail()]


func _build(m: Mason) -> void:
	# The platform: three tiers and the great steps.
	for i in 3:
		var r := 11.0 - i * 1.4
		m.tier(C, r, -2.4 if i == 0 else TOP / 3.0 * i - 0.1, TOP / 3.0 * (i + 1), 8, { "inner": r - 2.2 if i < 2 else 3.7, "carve": m.PANEL if i % 2 == 0 else m.SIGN, "per": 2 })
	m.stairs(Vector3(0, 0, -7.95), 0.0, 5.0, 8, 0.45, TOP / 8.0)
	for i in 4: # and further down, where the ground lies lower
		m.box(m.STONE if i % 2 == 0 else m.PALE, Vector3(0, -0.15 - i * 0.3, -8.17 - i * 0.45), Vector3(5.0, 0.36, 0.5), 0.03, 0.0, m.DOWN | m.BACK)
	m.solid_wedge(PackedVector3Array([Vector3(-2.6, -2.6, -10.7), Vector3(2.6, -2.6, -10.7), Vector3(2.6, -2.6, -8.3), Vector3(-2.6, -2.6, -8.3), Vector3(-2.6, -1.5, -10.7), Vector3(2.6, -1.5, -10.7), Vector3(2.6, 0.09, -8.3), Vector3(-2.6, 0.09, -8.3)]))
	for turn in 4: # what one stands on around the way down
		for i in 3:
			var half := (11.0 - i * 1.4) * cos(PI / 8.0)
			var y := TOP / 3.0 * (i + 1)
			var inner := 0.0 if i == 2 else (11.0 - (i + 1) * 1.4) * cos(PI / 8.0) - 0.4
			for part in 2:
				var way := Basis(Vector3.UP, turn * PI * 0.5 + part * PI * 0.25)
				var tip := (11.0 - i * 1.4) * sin(PI / 8.0) + 0.35
				m.solid(C + way * Vector3(0, y - 1.6, -(maxf(inner, 3.9) + half) * 0.5), Vector3(tip * 2.0, 3.2, half - maxf(inner, 3.9)), way.get_euler().y)
	for s: float in [-1.0, 1.0]:
		m.box(m.PALE, Vector3(s * 3.05, TOP - 0.18, 3.3), Vector3(1.9, 0.4, 7.9), 0.03, 0.0, m.DOWN)
		m.solid(Vector3(s * 3.1, TOP - 1.6, 3.3), Vector3(2.0, 3.24, 8.2))
	m.box(m.PALE, Vector3(0, TOP - 0.18, -0.15), Vector3(HALF * 2.0, 0.4, 1.0), 0.03, 0.0, m.DOWN, m.SIGN)
	m.solid(Vector3(0, TOP - 1.6, -0.2), Vector3(HALF * 2.0 + 0.2, 3.24, 1.1))
	# Down into the dark.
	m.stairs(Vector3(0, 0.02, 4.75), PI, HALF * 2.0, 8, 0.55, TOP / 8.0, false)
	m.box(m.DARK, Vector3(0, 0.06, 6.0), Vector3(HALF * 2.0, 0.12, 2.6), 0.02)
	m.solid(Vector3(0, -0.4, 6.0), Vector3(HALF * 2.0, 0.9, 2.8))
	# The house over it: walls in courses that lean in, a roof in steps.
	for s: float in [-1.0, 1.0]:
		for row in 7:
			var y := row * 1.0
			var thick := 1.5 - maxf(y - TOP, 0.0) * 0.07
			for k in 3:
				var z := 1.2 + k * 2.2
				m.box([m.STONE, m.DARK, m.STONE, m.PALE][(row + k * 2) % 4], Vector3(s * (HALF + thick * 0.5), y + 0.5, z + 1.1), Vector3(thick, 0.985, 2.18), 0.05, 0.0, m.DOWN, m.PANEL if row == 4 else m.PLAIN, 0.05)
		m.solid(Vector3(s * (HALF + 0.75), 3.6, 4.4), Vector3(1.5, 7.6, 6.8))
		m.box(m.BRONZE, Vector3(s * (HALF + 0.62), 7.06, 4.5), Vector3(1.5, 0.14, 6.9), 0.03)
	for row in 7:
		m.box(m.STONE if row % 2 == 0 else m.DARK, Vector3(0, row + 0.5, 7.6), Vector3(HALF * 2.0 + 2.6, 0.985, 0.7), 0.05, 0.0, m.DOWN, m.PANEL if row in [2, 4] else m.PLAIN, 0.08)
	m.solid(Vector3(0, 3.6, 7.5), Vector3(7.0, 7.6, 0.8))
	for i in 3:
		m.box([m.STONE, m.DARK, m.PALE][i], Vector3(0, 7.45 + i * 0.72, 4.4 + i * 0.2), Vector3(7.4 - i * 1.7, 0.74, 7.0 - i * 1.5), 0.07, 0.0, 0 if i == 0 else m.DOWN, [m.ANGLES, m.PANEL, m.PLAIN][i], 0.12)
	m.solid(Vector3(0, 7.9, 4.4), Vector3(7.2, 1.6, 7.0))
	# The front: pylons, the gate between them, a sign over it.
	for s: float in [-1.0, 1.0]:
		var x := s * 4.35
		for i in 5:
			var a := TOP + i * 1.62
			var wide := 2.5 - i * 0.2
			m.taper([m.STONE, m.PALE, m.STONE, m.DARK, m.STONE][i], Vector3(x - s * i * 0.06, a, 0.3), Vector2(wide, wide * 0.92), Vector2(wide - 0.2, (wide - 0.2) * 0.92), 1.64, 0.07, m.DOWN, [m.SIGN, m.PLAIN, m.PANEL, m.PLAIN, m.PANEL][i], Vector3(-s * 0.06, 0, 0), 0.06)
		m.box(m.BRONZE, Vector3(x, TOP + 1.62, 0.3), Vector3(2.5, 0.16, 2.3), 0.03)
		m.box(m.BRONZE, Vector3(x - s * 0.24, TOP + 6.48, 0.3), Vector3(1.86, 0.18, 1.74), 0.03)
		m.box(m.STONE, Vector3(x - s * 0.3, TOP + 8.3, 0.3), Vector3(2.0, 0.42, 1.9), 0.06, 0.0, m.DOWN, m.ANGLES, 0.15)
		m.gem(m.CYAN, Vector3(x - s * 0.3, TOP + 9.35, 0.3), 0.34, 1.7)
		var before := m.enter(Vector3(x - s * 0.1, 0, 0.3))
		m._slot(0.0, TOP + 1.8, 4.4, 1.10, 0.85, 1.35)
		m.leave(before)
		m.solid_taper(Vector3(x, TOP - 0.3, 0.3), Vector2(2.6, 2.4), Vector2(1.7, 1.6), 9.0)
	m.arch(Vector3(0, TOP, -0.35), HALF * 2.0, 5.4, 0.0, { "deep": 1.3, "pier": 1.1 })
	m.diamond(Vector3(0, TOP + 6.35, -0.72), 0.7)
	# A broken ring that stands behind, as if a sun rose there.
	var was := m.place
	m.place = m.place * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, TOP + 5.2, 2.4))
	for part: Array in [[0.10, 0.92, 5], [1.05, 2.02, 6], [2.22, 3.02, 5]]:
		m.halo(Vector3.ZERO, 7.4, 1.0, 0.8, part[0], part[1], part[2], { "sign": part[2] == 6 })
	m.place = was
	# Along the steps and on the corners.
	for s: float in [-1.0, 1.0]:
		m.brazier(Vector3(s * 4.0, TOP, -2.7), 1.5, 0.72)
		m.obelisk(Vector3(s * 5.4, 0, -8.6), 6.6, 1.25, 0.0, { "broken": 0.62 } if s > 0.0 and hash(id) % 2 == 0 else {})
		m.pillar(C + Vector3(s * 8.6, 1.6 - 0.8, 3.6), 5.2, 1.1, s * PI * 0.5, { "broken": 0.55 if s < 0.0 else 1.0 })
		m.pillar(C + Vector3(s * 8.6, 1.6 - 0.8, -3.6), 5.6, 1.1, 0.0, { "broken": 1.0 if s < 0.0 else 0.7 })
	m.rubble(Vector3(7.5, 0, -8.4), 6, 1.6, 0.9)
	m.rubble(Vector3(-9.8, 0, -5.0), 5, 1.4, 0.8)


func _dress(m: Mason) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		var out := Vector3(sin(a), 0, cos(a))
		if out.z < -0.9:
			continue
		m.feet.append([C + out * 10.3, a + PI])
	for s: float in [-1.0, 1.0]:
		if biome not in ["bones", "mushroom", "jungle"]: # what the wind left behind the pylons
			m.heap(Vector3(s * 4.4, TOP - 0.02, 2.1), Vector2(1.5, 1.5), 0.8)
			m.heap(Vector3(s * 4.2, TOP - 0.02, 7.0), Vector2(1.7, 1.2), 0.6)
		m.corners.append(Vector3(s * 3.8, 0, -7.2))
		m.bays.append([Vector3(s * 3.75, 7.2, 4.4), -s * PI * 0.5, 5.0])
	var free: Array[Rect2] = [Rect2(-2.9, -14, 5.8, 21)]
	Dressing.dress(m, 22.0, 22.0, 3.0, free, 0.8)
	Dressing.outside(m, TOP)
	m.lamps.clear()


func _process(delta: float) -> void:
	if _task >= 0:
		if WorkerThreadPool.is_task_completed(_task):
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			_finish()
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	if not _covered and main.world.has_method("cover_ground"):
		var island: Node3D = get_parent()
		if island.land.done:
			_covered = true
			for i in 2:
				main.world.cover_ground("dungeon %s %d" % [id, i], global_transform * Transform3D(Basis(Vector3.UP, i * PI * 0.25), C), Vector2(8.0, 8.0))
			main.world.cover_ground("dungeon %s steps" % id, global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, -6.6)), Vector2(3.4, 2.2))
			island.land.refresh_covers(global_position, 15.0)
	var near: bool = main.player.global_position.distance_to(global_position) < 90.0
	_helper.visible = near
	refresh()


func _finish() -> void:
	for i in 2:
		if _meshes[i] == null:
			continue
		var node := MeshInstance3D.new()
		node.mesh = _meshes[i]
		node.material_override = look
		if i == 1:
			node.visibility_range_end = Mason.DETAIL_END
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	body = StaticBody3D.new()
	body.collision_layer = 1
	body.set_meta(Room.DEVICE, true)
	_m.add_solids(body)
	add_child(body)
	_helper = Room.new() # flames, falls and devices are made as in the rooms
	_helper.name = "Fires"
	_helper.main = main
	_helper.theme = theme
	_helper.w = 24.0
	_helper.d = 24.0
	add_child(_helper)
	var fires: Array[Vector4] = []
	for one in _m.flames: # by day they look smaller than in the dark
		fires.append(Vector4(one.x, one.y, one.z, one.w * 0.72))
	_helper.flame_mesh(fires)
	for one: Dictionary in _m.falls:
		_helper.fall(one["from"], one["to"], one["wide"], one["kind"])
	_dark()
	_helper.device(Vector3(0, 0.3, 3.4), 1.9, 4.6, func() -> String:
		var days: float = system.rests(id)
		if days > 0.0:
			return "!The gate sleeps. It wakes in %d day%s" % [ceili(days), "" if ceili(days) == 1 else "s"]
		return "Go down into the dark" if system.tier(id) == 0 else "Go down into the dark again", system.enter.bind(id))
	_m = null
	made = true


## The deeper, the darker: sheets of darkness in front of each other, each at the edge of a step.
func _dark() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var z := 0.9 + i * 0.55
		tool.set_color(Color(0.01, 0.01, 0.02, 1.0 if i == 6 else 0.22 + i * 0.07))
		for p: Vector2 in [Vector2(-1, 0), Vector2(1, 1), Vector2(1, 0), Vector2(-1, 0), Vector2(-1, 1), Vector2(1, 1)]:
			tool.add_vertex(Vector3(p.x * (HALF + 0.05), p.y * 7.2, z))
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.vertex_color_use_as_albedo = true
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	skin.disable_fog = true
	node.material_override = skin
	node.visibility_range_end = 120.0 # further away it would be a black hole in the haze
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
