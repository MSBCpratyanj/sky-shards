extends Node3D
## The ruin of a story island. On a large island it stands on level ground that was made for it (`inland`, the place
## "ruin" in its file). Behind a small one it is a second piece of land joined to it by a bridge, always on the side
## away from home. It is a child of the island. -Z leads to its entrance, the core stands at the back (+Z), and the
## middle is a flat round court where the guardian wakes.
##
## Each island has its own puzzle in a script that extends this one. All of them share the core with
## its fragment of the Skyheart, a reset stone, and a hidden relic with a small riddle of its own.

signal lit(at: Vector3, kind: String) ## something worked: crystal, stone or wood

const Builder = preload("res://scripts/ruins/ruin_builder.gd")
const Island = preload("res://scripts/world/world_island.gd")
const Props = preload("res://scripts/world/world_props.gd")
const RuinProps = preload("res://scripts/ruins/ruin_props.gd")
const Save = preload("res://scripts/saves/save_game.gd")
const Looks = preload("res://scripts/ancient/looks.gd")

const RADIUS := 15.5
const GAP := 4.0 ## between the shore of the island and this one
const COURT := 8.6
const LIFT := 1.1
const DEPTH := 12.0
const CORE := Vector3(0, 0, 11.6)
const CLAWS := 4 ## around the fragment
const HELP := 9.0 ## metres at which a friend can help

var id := ""
var main: Node
var island: Node3D
var info: Dictionary ## from data/ruins.json
var inland := false
var angle := 0.0 ## where it lies, as seen from the middle of the island
var state: Array = [] ## numbers of the puzzle, kept in the save
var relic_state: Array = []
var relic_open := false

var _wait := 0.0
var _noise := FastNoiseLite.new()
var _bridge: StaticBody3D
var _petals: MultiMesh
var _open := 0.0
var _cleared := Vector3.INF ## where its floor was when the grass was taken off it
var _seen := Vector3.INF
var _power := 0.35 ## how brightly the channels shine now
var _fragment: MeshInstance3D
var _relic: Node3D
var _lid: Node3D
var _sleeper: Node3D
var _beams: Array[MeshInstance3D] = []


func setup(game: Node, on: Node3D, data: Dictionary) -> void:
	main = game
	island = on
	id = on.info["id"]
	info = data
	name = "Ruin"
	inland = island.has_method("place") and island.place("ruin").is_finite()
	_noise.seed = hash(id) & 0xffff
	_noise.frequency = 1.0
	state = _start_state()
	relic_state = _relic_start()


func _ready() -> void:
	if not inland:
		_build_land()
	var b := stones(hash(id) & 0xffff)
	b.split = true
	_build_court(b)
	b.core(CORE)
	_build(b)
	var body := StaticBody3D.new()
	body.name = "Stones"
	add_child(body)
	b.add_models(body)
	b.add_solids(body)
	_make_core()
	_make_reset()
	_make_guardian()
	place(outward())
	refresh()


## Something new to build with, in the stone of this island.
func stones(rng_seed: int) -> Builder:
	return Builder.new(rng_seed, id)


func progress() -> Node:
	return main.progress


func solved() -> bool:
	return main.progress.has("puzzle " + id)


# --- Where it lies ----------------------------------------------------------

## The direction away from home, as seen on the island.
func outward() -> float:
	var out := island.global_basis.inverse() * Vector3(island.global_position.x, 0, island.global_position.z)
	return atan2(out.z, out.x)


func place(to: float) -> void:
	if inland:
		var at: Vector3 = island.place("ruin")
		angle = atan2(at.z, at.x)
		position = at + Vector3.UP * 0.05
		rotation.y = PI # the entrance looks towards home
		return
	angle = to
	var out := Vector3(cos(to), 0, sin(to))
	var shore: float = island.rim(to)
	position = out * (shore + GAP + RADIUS) + Vector3.UP * LIFT
	rotation = Vector3(0, atan2(out.x, out.z), 0)
	if _bridge:
		_bridge.queue_free()
	_build_bridge(shore)


## Whether a point of the world is on this land or its bridge.
func covers(at: Vector3, margin := 0.0) -> bool:
	var local := to_local(at)
	if local.y < -DEPTH or local.y > 16.0:
		return false
	return Vector2(local.x, local.z).length() < RADIUS + margin or (absf(local.x) < 2.0 + margin and local.z < 0.0 and local.z > -RADIUS - GAP - 1.0)


# --- Land -------------------------------------------------------------------

func rim(at: float) -> float:
	return RADIUS * (1.0 + _noise.get_noise_2d(cos(at) * 0.9, sin(at) * 0.9) * 0.22)


func height(x: float, z: float) -> float:
	if inland:
		return -0.05
	var far := Vector2(x, z).length()
	var bumps := maxf(_noise.get_noise_2d(x * 0.16 + 9.0, z * 0.16) + 0.25, 0.0) * 1.5
	bumps *= smoothstep(COURT + 0.6, COURT + 3.4, far) * smoothstep(1.4, 4.0, absf(x))
	var lip := clampf((far / RADIUS - 0.80) / 0.20, 0.0, 1.3)
	return -0.07 + bumps * (1.0 - lip * 0.6) - 0.75 * lip * lip


func _build_land() -> void:
	var data := Island.shell(16, height, rim, DEPTH, 5, _noise.seed, 5)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	for i in points.size():
		var color: Color = main.world.small_paint(points[i], normals[i].y, RADIUS, _noise.seed & 0xff)
		color.a = 1.0 if points[i].y > -1.2 else lerpf(0.95, 0.4, clampf(-points[i].y / DEPTH, 0.0, 1.0))
		colors[i] = color
	data[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh.surface_set_material(0, Props.material("terrain", id))
	var body := StaticBody3D.new()
	body.name = "Land"
	add_child(body)
	main.world.add_mesh(mesh, body, false)
	main.world.add_shape(body, mesh.create_trimesh_shape())
	_grow()


## Small plants and a few trees around the court. They are not for gathering.
func _grow() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _noise.seed
	var meshes: Array = main.world.plant_meshes()
	for kind in meshes.size():
		var places := []
		for i in int(info.get("plants", 40)) / meshes.size():
			var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(COURT + 1.0, RADIUS * 0.93)
			if absf(way.x) > 2.2:
				places.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.7)), Vector3(way.x, height(way.x, way.y) - 0.02, way.y)))
		if not places.is_empty():
			main.world.scatter(meshes[kind], places, self)
	for entry: Array in info.get("trees", []): # [model, x, z, size]
		var look: Dictionary = main.world.trees[int(entry[0])]
		var tree := StaticBody3D.new()
		tree.position = Vector3(entry[1], height(entry[1], entry[2]) - 0.1, entry[2])
		tree.rotation.y = rng.randf() * TAU
		add_child(tree)
		var model: MeshInstance3D = main.world.add_mesh(look["near"], tree)
		model.scale = Vector3.ONE * float(entry[3])
		var trunk := CylinderShape3D.new()
		trunk.radius = 0.35 * float(entry[3])
		trunk.height = 5.0
		main.world.add_shape(tree, trunk, Vector3(0, 2.5, 0))


func _build_bridge(shore: float) -> void:
	var b := stones(7)
	var far := -(RADIUS + GAP + shore * 0.13)
	var out := Vector3(cos(angle), 0, sin(angle)) * shore * 0.87
	var low: float = island.height_at(out.x, out.z) - LIFT + 0.05
	var near := -RADIUS + 2.6
	var high := maxf(height(0.0, near), -0.3) + 0.05
	var count := 9
	for i in count:
		var from := lerpf(near, far, float(i) / count)
		var to := lerpf(near, far, (i + 1.0) / count)
		var y0 := lerpf(high, low, float(i) / count)
		var y1 := lerpf(high, low, (i + 1.0) / count)
		var thick := 0.35 + 0.5 * absf(i - 4.0) / 4.0
		b.block(b.STONE, PackedVector3Array([Vector3(-1.45, y0 - thick, from), Vector3(1.45, y0 - thick, from), Vector3(1.45, y1 - thick, to), Vector3(-1.45, y1 - thick, to),
				Vector3(-1.45, y0, from), Vector3(1.45, y0, from), Vector3(1.45, y1, to), Vector3(-1.45, y1, to)]), 0.04)
		for side: float in [-1.0, 1.0]:
			b.block(b.BRONZE if i % 3 == 1 else b.DARK, PackedVector3Array([Vector3(side * 1.4, y0 - thick * 0.6, from), Vector3(side * 1.7, y0 - thick * 0.6, from), Vector3(side * 1.7, y1 - thick * 0.6, to), Vector3(side * 1.4, y1 - thick * 0.6, to),
					Vector3(side * 1.4, y0 + 0.3, from), Vector3(side * 1.7, y0 + 0.3, from), Vector3(side * 1.7, y1 + 0.3, to), Vector3(side * 1.4, y1 + 0.3, to)]), 0.04)
	b.solid_wedge(PackedVector3Array([Vector3(-1.6, high - 0.5, near), Vector3(1.6, high - 0.5, near), Vector3(1.6, low - 0.5, far), Vector3(-1.6, low - 0.5, far),
			Vector3(-1.6, high, near), Vector3(1.6, high, near), Vector3(1.6, low, far), Vector3(-1.6, low, far)]))
	_bridge = StaticBody3D.new()
	_bridge.name = "Bridge"
	add_child(_bridge)
	b.add_models(_bridge)
	b.add_solids(_bridge)


func _build_court(b: Builder) -> void:
	b.court(COURT, _ports() + [Vector3(0, 0, 7.9), Vector3(0, 0, -8.6)])
	b.way_in(height(2.4, -12.0), _gate())


## Places beside the court to which its channels lead.
func _ports() -> Array:
	return []


## How the gate of the entrance looks, see arch() in ancient/kit.gd.
func _gate() -> Dictionary:
	return {}


## To be filled by each island: its walls, and the start of its puzzle.
func _build(_b: Builder) -> void:
	pass


func _start_state() -> Array:
	return []


func _relic_start() -> Array:
	return []


# --- Things that can be used ------------------------------------------------

## A thing to look at and use. `model` is added as a child called "Model".
func device(mesh: Mesh, at: Vector3, turn: float, size: Vector3, text: Callable, action: Callable) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.y = turn
	add_child(body)
	var model := MeshInstance3D.new()
	model.name = "Model"
	model.mesh = mesh
	model.visibility_range_end = 95.0
	body.add_child(model)
	var shape := ConvexPolygonShape3D.new() # a box that is a little wider at the ground: see stonework.gd, solid_disc
	var corners := PackedVector3Array()
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			corners.append(Vector3(x * size.x, size.y * 0.5, z * size.z))
			corners.append(Vector3(x * (size.x + 0.16), -size.y * 0.5, z * (size.z + 0.16)))
	shape.points = corners
	main.world.add_shape(body, shape, Vector3.UP * size.y * 0.5)
	main.building.make_usable(body, text, action)
	return body


func part(mesh: Mesh, parent: Node3D, at := Vector3.ZERO) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.position = at
	model.visibility_range_end = 95.0
	parent.add_child(model)
	return model


## A friend of the right kind beside `at` can do what the player would have to work out.
func helper(at: Vector3, kinds: Array = []) -> Node3D:
	for friend: Node3D in main.creatures.friends():
		if friend.r.species in (kinds if not kinds.is_empty() else info["helpers"]) and friend.global_position.distance_to(at) < HELP:
			return friend
	return null


## The beam number `i` from one place to another, in this land's own space. Vector3.INF hides it.
func beam(i: int, from: Vector3, to: Vector3, wide := 1.0) -> void:
	while _beams.size() <= i:
		var node := MeshInstance3D.new()
		node.mesh = _beam_mesh()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 120.0
		add_child(node)
		_beams.append(node)
	var node := _beams[i]
	node.visible = from.is_finite() and to.is_finite() and from.distance_to(to) > 0.05
	if not node.visible:
		return
	var way := to - from
	var up := way.normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	node.transform = Transform3D(Basis(side * wide, up * way.length(), side.cross(up) * wide), (from + to) * 0.5)


static func _beam_mesh() -> Mesh:
	return RuinProps._once("beam", func() -> Mesh:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.05
		mesh.bottom_radius = 0.05
		mesh.height = 1.0
		mesh.radial_segments = 6
		mesh.rings = 1
		mesh.cap_top = false
		mesh.cap_bottom = false
		var look := StandardMaterial3D.new()
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		look.albedo_color = Color(0.45, 1.0, 0.95, 0.8)
		mesh.material = look
		return mesh)


func say(text: String) -> void:
	main.progress.message.emit(text)


func glow(at: Vector3, kind := "crystal") -> void:
	lit.emit(to_global(at), kind)


# --- Puzzle -----------------------------------------------------------------

## Called by the islands when their puzzle is done.
func solve() -> void:
	if not main.progress.mark("puzzle " + id):
		return
	main.progress.learn_once("puzzle " + id, 15, info["done"])
	glow(CORE + Vector3.UP * 1.8)
	refresh()


## Back to the start. The solution stays reachable from every state, this is for clarity.
func reset() -> void:
	state = _start_state()
	refresh()


## Shows `state` in the world.
func refresh() -> void:
	_fragment.visible = not main.progress.has("fragment " + id)


## About four times a second while the player is near.
func tick(_seconds: float) -> void:
	pass


func _process(delta: float) -> void:
	var near: bool = global_position.distance_to(main.player.global_position) < 60.0
	if near and _fragment.visible:
		_fragment.rotation.y += delta * 0.7
	var goal := 1.0 if solved() else 0.0
	if _open != goal:
		_open = move_toward(_open, goal, delta * (0.5 if near else 100.0))
		_set_petals(ease(_open, -1.8))
	if near:
		var flow := clampf(strength(), 0.0, 1.0)
		if _power != flow:
			_power = move_toward(_power, flow, delta * 0.4)
			Looks.of(id).set_shader_parameter("power", _power)
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.25
		if near:
			tick(0.25)
			_clear_grass()


## No grass on the floor of the court. An island that is on its way waits until it stands still.
func _clear_grass() -> void:
	if not inland or not main.world.has_method("cover_ground") or _cleared.is_equal_approx(global_position):
		return
	var still := _seen.is_equal_approx(global_position)
	_seen = global_position
	if not still or not island.land.done:
		return
	_cleared = global_position
	var spots := [[Transform3D.IDENTITY, Vector2(6.9, 6.9)], [Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO), Vector2(6.9, 6.9)], [Transform3D(Basis.IDENTITY, Vector3(0, 0, -11.6)), Vector2(1.3, 3.0)], [Transform3D(Basis.IDENTITY, CORE), Vector2(2.4, 2.4)]]
	for i in spots.size():
		main.world.cover_ground("ruin %s %d" % [id, i], global_transform * (spots[i][0] as Transform3D), spots[i][1])
	if not island.docked:
		island.land.refresh_covers(global_position, 13.0)


## How much energy flows through the channels, 0..1. It grows while the puzzle comes nearer to its end.
func strength() -> float:
	return 1.0 if solved() else 0.35


# --- Core and fragment ------------------------------------------------------

func _make_core() -> void:
	var b := stones(3)
	b.claw()
	_petals = MultiMesh.new()
	_petals.transform_format = MultiMesh.TRANSFORM_3D
	_petals.mesh = b.mesh()
	_petals.instance_count = CLAWS
	var petals := MultiMeshInstance3D.new()
	petals.multimesh = _petals
	petals.position = CORE + Vector3.UP * 1.12
	add_child(petals)
	_open = 1.0 if solved() else 0.0
	_set_petals(_open)
	var color := Color.html(info["color"])
	_fragment = part(RuinProps.gem(0.85, 0.24, color), self, CORE + Vector3.UP * 1.95)
	var body := StaticBody3D.new()
	body.name = "Core"
	body.position = CORE
	add_child(body)
	var shape := CylinderShape3D.new()
	shape.radius = 0.85
	shape.height = 1.7
	main.world.add_shape(body, shape, Vector3.UP * 1.9)
	main.building.make_usable(body, _core_text, take_fragment)
	main.world._glow_light(body, color.lerp(RuinProps.CYAN, 0.5), 2.2, 9.0, 1.6)


func _set_petals(open: float) -> void:
	for i in CLAWS:
		_petals.set_instance_transform(i, Transform3D(Basis(Vector3.UP, TAU * (i + 0.5) / CLAWS) * Basis(Vector3.RIGHT, lerpf(-0.17, 0.40, open)), Vector3.ZERO))


func _core_text() -> String:
	if main.progress.has("fragment " + id):
		return ""
	if not solved():
		return "!" + info["closed"]
	var left: int = 2 - int(main.progress.fact("cleansed " + id))
	if left > 0:
		return "!The core still sleeps. Cleanse %s on %s" % ["two blighted crystals" if left == 2 else "one more blighted crystal", main.discovery.title(id)]
	return "Take the fragment"


func take_fragment() -> void:
	if not _core_text().begins_with("Take") or not main.progress.mark("fragment " + id):
		return
	main.progress.note("fragments")
	main.progress.learn_once("fragment " + id, 10)
	main.progress.notice.emit("fragment", info["fragment"], "%d of 5 pieces of the Skyheart" % int(main.progress.fact("fragments")))
	glow(CORE + Vector3.UP * 2.0)
	_fragment.visible = false


func _make_reset() -> void:
	var b := stones(5)
	b.reset_stone()
	device(b.mesh(), Vector3(3.9, height(3.9, -9.6), -9.6), 0.4, Vector3(0.6, 0.95, 0.6),
			func() -> String: return "" if solved() else "Start the puzzle over",
			func() -> void:
				reset()
				glow(Vector3(3.9, 1.0, -9.6)))


# --- Guardian ---------------------------------------------------------------

func _make_guardian() -> void:
	if not main.guardians.has_method("sleeper"):
		return
	_sleeper = main.guardians.sleeper(id)
	if _sleeper == null:
		return
	var body := StaticBody3D.new()
	body.name = "Sleeper"
	body.position = Vector3(info["sleeper"][0], 0.0, info["sleeper"][1])
	body.rotation.y = atan2(body.position.x, body.position.z)
	add_child(body)
	body.add_child(_sleeper)
	var shape := CylinderShape3D.new()
	shape.radius = 1.5
	shape.height = 2.8
	main.world.add_shape(body, shape, Vector3.UP * 1.4)
	main.building.make_usable(body, _guardian_text, wake_guardian)
	main.guardians.calmed.connect(func(which: String) -> void:
		if which == id:
			_show_sleeper(true))
	main.guardians.withdrew.connect(func(which: String) -> void:
		if which == id:
			_show_sleeper(true))


func _show_sleeper(on: bool) -> void:
	var body: StaticBody3D = _sleeper.get_parent()
	body.visible = on
	body.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
	body.collision_layer = 1 if on else 0


func _guardian_text() -> String:
	if main.guardians.busy():
		return ""
	if not solved():
		return "!It sleeps. Open the ruin first"
	return "Wake the guardian" if not main.progress.has("guardian " + id) else "Wake it again"


func wake_guardian() -> void:
	if not solved() or main.guardians.busy():
		return
	_show_sleeper(false)
	main.guardians.awaken(id, global_transform, COURT - 0.6)


# --- Relic ------------------------------------------------------------------

## A niche with a stone lid. The island's script calls open_relic() when its riddle is solved.
func make_relic(at: Vector3, turn: float) -> void:
	var b := stones(11)
	b.niche()
	var niche := device(b.mesh(), at, turn, Vector3(1.5, 1.95, 1.2), _relic_text, take_relic)
	var lid := stones(12)
	lid.niche_lid()
	_lid = part(lid.mesh(), niche, Vector3(0, 1.05, -0.5))
	_relic = part(RuinProps.gem(0.5, 0.16, Color(1.0, 0.80, 0.35)), niche, Vector3(0, 1.05, 0.0))
	_show_relic()


func open_relic() -> void:
	if relic_open:
		return
	relic_open = true
	glow(to_local(_lid.global_position), "stone")
	var tween := create_tween()
	tween.tween_property(_lid, "position:y", 0.0, 1.4).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_show_relic)


func _show_relic() -> void:
	_lid.visible = not relic_open
	_relic.visible = not main.progress.has("record relic_" + id)


func _relic_text() -> String:
	if main.progress.has("record relic_" + id):
		return ""
	return "Take the relic" if relic_open else "!" + info["relic_hint"]


func take_relic() -> void:
	if relic_open and not main.progress.has("record relic_" + id):
		main.progress.find_record("relic_" + id)
		main.progress.note("relics")
		_relic.visible = false


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	return { "state": state, "relic": relic_state, "open": relic_open }


func load_data(data: Dictionary) -> void:
	if island.docked:
		place(outward())
	state = _checked(data.get("state"), _start_state())
	relic_state = _checked(data.get("relic"), _relic_start())
	relic_open = data.get("open") == true or main.progress.has("record relic_" + id)
	_open = 1.0 if solved() else 0.0
	_set_petals(_open)
	_show_relic()
	refresh()


## Numbers of the save, or the start when they do not fit.
func _checked(value: Variant, start: Array) -> Array:
	var list := Save.list(value)
	if list.size() != start.size():
		return start
	var result := []
	for i in start.size():
		var number := Save.number(list[i], start[i])
		result.append(int(clampf(number, 0, _most())))
	return result


## The largest number that `state` may hold.
func _most() -> int:
	return 99
