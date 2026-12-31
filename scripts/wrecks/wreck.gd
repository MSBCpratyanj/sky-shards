extends Node3D
## One drifting wreck: its models, what can be used on it, its puzzle and what was taken. The kinds
## (station.gd, transport.gd, ...) say how it looks in _plan(), which runs in a worker thread, and how
## the puzzle works in _start(). wrecks.gd moves it, connects it with home and keeps `state` in the save.
##
## The origin is the middle of the deck. +z looks at home; the bridge ends at the spot "dock".

const Kit = preload("res://scripts/wrecks/kit.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Gfx = preload("res://scripts/core/gfx.gd")
const Save = preload("res://scripts/saves/save_game.gd")
const Building = preload("res://scripts/building/building.gd")

const SIGN := 15.0 ## height of the crystal that shows from far away where it lies
const PREPARE := 3 ## parts that are made per frame while it is still far away

var main: Node
var kind := ""
var rules := {} ## of this kind, from data/wrecks.json
var state := {} ## what is saved: { picks, taken, solved, puzzle }
var number := 1 ## the seed
var radius := 9.0 ## how far it reaches from its middle
var berthed := false
var solid: StaticBody3D ## everything one can walk into; only there while it lies still
var nodes := {} ## name -> node of a part that moves or is used
var spots := {} ## name -> Transform3D
var usables := {} ## name -> body, for tests as well
var creature: Node3D
var triangles := 0

var _kit: Kit
var _task := -1
var _surfaces := {}
var _shapes: Array = []
var _steps: Array[Callable] = []
var _built := false
var _hovering: Array = [] # [node, place, phase, turns per second]
var _light: OmniLight3D
var _clock := 0.0
var _plants: Array[Vector3] = []
static var _beams := {}


func setup(game: Node, what: String, seed_: int, its_rules: Dictionary, saved: Dictionary) -> void:
	main = game
	kind = what
	number = seed_
	rules = its_rules
	state = saved
	radius = float(rules["radius"])
	name = "Wreck"


# --- Building it ------------------------------------------------------------

## Starts in the background; built() tells when it is done.
func begin() -> void:
	_kit = Kit.new(number)
	_task = WorkerThreadPool.add_task(_work, false, "drifting wreck")


func _work() -> void:
	_plan(_kit)
	_surfaces[""] = _kit.surfaces()
	for part: String in _kit.pieces:
		_surfaces[part] = _kit.pieces[part].surfaces()


## Shapes of this kind: fills the kit. Must not touch any node.
func _plan(_k: Kit) -> void:
	pass


## The parts are there: makes the puzzle usable.
func _start() -> void:
	pass


## Shows how far the puzzle is, after loading as well.
func _show() -> void:
	pass


## Puts the puzzle back to its beginning.
func reset() -> void:
	pass


func built() -> bool:
	return _built


## Waits until it is done, for a home that is just being loaded.
func finish_now() -> void:
	while not _built:
		_step()


func _process(delta: float) -> void:
	if not _built:
		if WorkerThreadPool.is_task_completed(_task) if _task >= 0 else true:
			for i in PREPARE:
				if not _built:
					_step()
		return
	_clock += delta
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_to(global_position) < 90.0:
		for entry: Array in _hovering:
			entry[0].position.y = entry[1] + sin(_clock * 0.9 + entry[2]) * 0.09
			entry[0].rotate_y(delta * entry[3])
		_animate(delta)


func _animate(_delta: float) -> void:
	pass


func _step() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_list_steps()
		return
	if _steps.is_empty():
		_built = true
		_kit = null
		_surfaces = {}
		return
	(_steps.pop_front() as Callable).call()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if solid and not solid.is_inside_tree():
		solid.free()


func _list_steps() -> void:
	triangles = _kit.triangles()
	spots = _kit.spots
	_plants = _kit.plants
	for material: String in _surfaces[""]:
		_steps.append(func() -> void: _add_mesh(self, { material: _surfaces[""][material] }))
	for part: String in _kit.pieces:
		_steps.append(func() -> void:
			var node := Node3D.new()
			node.name = part.to_pascal_case()
			node.transform = spots[part]
			add_child(node)
			_add_mesh(node, _surfaces[part], true)
			nodes[part] = node)
	_steps.append(func() -> void:
		solid = StaticBody3D.new()
		solid.name = "Deck"
		solid.collision_layer = 1
		solid.set_meta("wreck", true)
		if not _kit.faces.is_empty():
			var ground := ConcavePolygonShape3D.new()
			ground.set_faces(_kit.faces)
			_shape(solid, ground, Transform3D.IDENTITY))
	_steps.append(func() -> void:
		for entry: Array in _kit.solids:
			_shape(solid, _form(entry[0], entry[2]), entry[1]))
	_steps.append(func() -> void:
		_add_light()
		_add_sign()
		_fill()
		_start()
		_show())


func _add_mesh(parent: Node3D, surfaces: Dictionary, small := false) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	var shadow := false
	for material: String in surfaces:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surfaces[material])
		mesh.surface_set_material(mesh.get_surface_count() - 1, Kit.look(material))
		shadow = shadow or not small and not material in Kit.NO_SHADOW
	var node := MeshInstance3D.new()
	node.mesh = mesh
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	if surfaces.has("carved") or surfaces.has("rock") or surfaces.has("gem"):
		node.set_instance_shader_parameter("own_seed", float(rules.get("moss", 0.37))) # keeps its look while it moves
	return node


static func _form(what: String, size: Vector3) -> Shape3D:
	if what == "drum":
		var drum := CylinderShape3D.new()
		drum.radius = size.x
		drum.height = size.y
		return drum
	var box := BoxShape3D.new()
	box.size = size
	return box


static func _shape(body: CollisionObject3D, shape: Shape3D, at: Transform3D) -> void:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.transform = at
	body.add_child(node)


## One light, only where it is cheap, and at night. See world.gd.
func _add_light() -> void:
	if not Gfx.is_forward() or not spots.has("light"):
		return
	_light = OmniLight3D.new()
	_light.light_color = Color(rules.get("light", "7ff2e6"))
	_light.omni_range = 11.0
	_light.omni_attenuation = 1.2
	_light.light_specular = 0.2
	_light.position = spots["light"].origin
	_light.visible = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 45.0
	_light.distance_fade_length = 15.0
	add_child(_light)


## A large crystal and a ray of light above it, so that it is seen from the middle of home.
func _add_sign() -> void:
	var color := Color(rules.get("light", "7ff2e6"))
	var k := Kit.new(3)
	k.gem(Vector3.ZERO, 5.2, 1.15, color)
	k.arc("gold", Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3.UP * 0.1), 1.9, 0.18, 0.24, 0.0, TAU, 30)
	var crystal := Node3D.new()
	crystal.name = "Sign"
	crystal.position = Vector3.UP * SIGN
	add_child(crystal)
	_add_mesh(crystal, k.surfaces(), true)
	_hovering.append([crystal, SIGN, 0.0, 0.4])
	for wide: float in [0.7, 2.6]: # a bright middle and a soft halo
		var light := ray(color, wide)
		add_child(light)
		aim_ray(light, Vector3.UP * (SIGN + 2.0), Vector3.UP * (SIGN + 95.0))


func shine(night: float) -> void:
	if _light:
		_light.visible = night > 0.05
		_light.light_energy = 2.2 * night


# --- At its berth -----------------------------------------------------------

func arrive() -> void:
	if berthed:
		return
	berthed = true
	add_child(solid)
	if solid.get_node_or_null("Plants") == null and not _plants.is_empty():
		var holder := Node3D.new() # only now, as their colors depend on the place
		holder.name = "Plants"
		solid.add_child(holder)
		var rng := RandomNumberGenerator.new()
		rng.seed = number
		var meshes: Array = main.world.plant_meshes()
		var places := [[], [], [], []]
		for at in _plants:
			places[rng.randi() % 4].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.7)), at))
		for i in 4:
			if not places[i].is_empty():
				main.world.scatter(meshes[i], places[i], holder)


## Some steps after arrive(), when rays find the deck.
func welcome() -> void:
	_invite()


func depart() -> void:
	if not berthed:
		return
	berthed = false
	remove_child(solid)


## Whether a point of the world is on it or just above it.
func holds(at: Vector3, more := 0.6) -> bool:
	var p := to_local(at)
	return Vector2(p.x, p.z).length() < radius + more and p.y > -2.5 and p.y < 11.0


## The floor at a place of the wreck, in the world; INF if there is none.
func floor_at(at: Vector3, up := 2.5, down := 4.0) -> Vector3:
	var from := to_global(at) + Vector3.UP * up
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (up + down), 1, [main.player.get_rid()]))
	return hit["position"] if not hit.is_empty() else Vector3.INF


func ground(at: Vector3, up := 2.5, down := 4.0) -> Vector3:
	var found := floor_at(at, up, down)
	return found if found.is_finite() else to_global(at)


# --- Things to use ----------------------------------------------------------

## Something with a use key text. It stands where the part of this name is, or at `at`.
func usable(name_: String, size: Vector3, text: Callable, action: Callable, at := Vector3.INF) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name_.to_pascal_case()
	body.collision_layer = 1
	body.transform = spots[name_] if not at.is_finite() else Transform3D(Basis.IDENTITY, at)
	_shape(body, _form("box", size), Transform3D(Basis.IDENTITY, Vector3.UP * size.y * 0.5))
	solid.add_child(body)
	Building.make_usable(body, text, action)
	usables[name_] = body
	return body


func taken(what: String) -> bool:
	return what in state["taken"]


## Marks something as taken; false if it already was. What is marked never pays again.
func take(what: String) -> bool:
	if taken(what):
		return false
	state["taken"].append(what)
	return true


func has_pick(what: String) -> bool:
	return what in state["picks"]


func tell(text: String) -> void:
	main.progress.message.emit(text)


func sparkle(name_: String, what := "crystal") -> void:
	if main.effects and spots.has(name_):
		main.effects.gather(to_global(spots[name_].origin) + Vector3.UP * 0.5, what)


## Gives what the table of data/wrecks.json says; the amounts depend on the visit only.
func pay(table: Dictionary, title: String, salt: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d %s" % [number, salt])
	var got := {}
	for thing: String in table:
		var amount := rng.randi_range(int(table[thing][0]), int(table[thing][1]))
		if amount > 0 and thing != "knowledge":
			got[thing] = amount
			main.progress.give(thing, amount)
	tell("%s: %s" % [title, main.progress.price_text(got)])
	if table.has("knowledge"):
		main.progress.learn(int(table["knowledge"][0]))


## The caches, the record, the machine: the same on every kind, at the spots of its plan.
func _fill() -> void:
	usable("cache", Vector3(1.3, 1.0, 0.9), _cache_text, _open_cache)
	_open_lid("cache_lid", taken("cache"), true)
	if has_pick("resources"):
		for i in 2:
			var box := "box_%d" % i
			usable(box, Vector3(0.7, 0.6, 0.6), func() -> String: return "" if taken(box) else "Open the box", func() -> void: _open_box(box))
			_open_lid(box + "_lid", taken(box), true)
	if has_pick("record"):
		usable("record", Vector3(0.8, 1.7, 0.8), func() -> String: return "" if taken("record") else rules["record_use"], _read_record)
		if nodes.has("record_gem"):
			_hovering.append([nodes["record_gem"], nodes["record_gem"].position.y, 0.0, 0.8])
			nodes["record_gem"].visible = not taken("record")
	if has_pick("machine"):
		usable("machine", Vector3(1.2, 1.3, 1.2), func() -> String: return "" if taken("machine") else "Take the old machine apart", _salvage)
		if nodes.has("machine_top"):
			nodes["machine_top"].visible = not taken("machine")


func _cache_text() -> String:
	if taken("cache"):
		return ""
	return "Open the cache" if state["solved"] else "!" + String(rules["locked"])


func _open_cache() -> void:
	if not state["solved"] or not take("cache"):
		return
	_open_lid("cache_lid", true)
	sparkle("cache")
	pay(rules["cache_rich"] if has_pick("resources") else rules["cache"], "Cache", "cache")
	main.progress.note("wrecks")


func _open_box(box: String) -> void:
	if take(box):
		_open_lid(box + "_lid", true)
		sparkle(box, "wood")
		pay(rules["box"], "Box", box)


func _read_record() -> void:
	if take("record"):
		sparkle("record")
		main.progress.find_record("wreck_" + kind)
		if nodes.has("record_gem"):
			nodes["record_gem"].visible = false


func _salvage() -> void:
	if take("machine"):
		sparkle("machine")
		pay(rules["machine"], "Old machine", "machine")
		nodes["machine_top"].visible = false


func _open_lid(name_: String, open: bool, at_once := false) -> void:
	if not nodes.has(name_):
		return
	var lid: Node3D = nodes[name_]
	var turn: Basis = spots[name_].basis * Basis(Vector3.RIGHT, -1.95 if open else 0.0)
	if at_once:
		lid.basis = turn
	else:
		lid.create_tween().tween_property(lid, "basis", turn, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The puzzle is done: the cache can be opened. Quiet when it is only put back from a save.
func solve() -> void:
	if state["solved"]:
		return
	state["solved"] = true
	sparkle("cache")
	tell(rules["solved"])
	_show()


# --- An unusual creature ----------------------------------------------------

func _invite() -> void:
	if not has_pick("creature") or taken("creature") or is_instance_valid(creature):
		return
	var guest: Dictionary = rules["creature"]
	creature = main.creatures.add_wild(guest["species"], "wreck", ground(spots["creature"].origin), int(guest["level"]))
	creature.r.mutation = guest["looks"][absi(number) % guest["looks"].size()]
	creature.r.health = creature.r.most("health")
	creature.r.stamina = creature.r.most("stamina")
	_befriendly()


## Alone for so long, it is glad about company and only wants to eat: here are no bushes and lamps.
func _befriendly() -> void:
	creature.taming.charm = 1.0
	creature.taming.gift_given = true
	creature.taming.set("_smell", 5.0)


## It belongs to the player now, or was beaten: it does not come back after loading.
func watch_creature() -> void:
	if creature == null:
		return
	if not is_instance_valid(creature) or creature.is_queued_for_deletion() or creature.tamed() or not creature.alive():
		take("creature")
		creature = null
	else:
		_befriendly()


# --- Shapes that several kinds use (worker thread) --------------------------

## A stone casket; the lid is a part of its own.
static func casket(k: Kit, at: Vector3, yaw: float, crystal: Color, size := 1.0, name_ := "cache") -> void:
	var place := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at)
	k.spots[name_] = Transform3D(Basis(Vector3.UP, yaw), at)
	var turn := place.basis
	k.block("carved", place * Vector3(0, 0.08, 0), Vector3(1.36, 0.16, 0.92), turn, 0.03)
	for side: float in [-1.0, 1.0]: # four walls, so that one looks into it
		k.block("carved", place * Vector3(0, 0.38, side * 0.33), Vector3(1.2, 0.5, 0.12), turn, 0.03)
		k.block("carved", place * Vector3(side * 0.55, 0.38, 0), Vector3(0.12, 0.5, 0.56), turn, 0.03)
		k.block("gold", place * Vector3(side * 0.42, 0.36, 0), Vector3(0.09, 0.44, 0.84), turn, 0.015)
	k.cluster(place * Vector3(0, 0.2, 0), 0.24 * size, crystal, Vector3.UP, 6)
	var lid: Kit = k.piece(name_ + "_lid", place * Transform3D(Basis.IDENTITY, Vector3(0, 0.64, -0.38)))
	k.spots[name_ + "_lid"].basis = Basis(Vector3.UP, yaw)
	lid.block("carved", Vector3(0, 0.09, 0.38) * size, Vector3(1.32, 0.18, 0.88) * size, Basis.IDENTITY, 0.03, 0.12)
	for side: float in [-1.0, 1.0]:
		lid.block("gold", Vector3(side * 0.42, 0.1, 0.38) * size, Vector3(0.1, 0.21, 0.92) * size, Basis.IDENTITY, 0.015, 0.1)
	lid.gem(Vector3(0, 0.24, 0.38) * size, 0.26 * size, 0.1 * size, crystal)


## A wooden box with gold corners.
static func crate(k: Kit, at: Vector3, yaw: float, name_: String) -> void:
	k.spots[name_] = Transform3D(Basis(Vector3.UP, yaw), at)
	var turn := Basis(Vector3.UP, yaw)
	k.block("beam", at + Vector3.UP * 0.2, Vector3(0.72, 0.4, 0.5), turn, 0.02)
	for side: float in [-1.0, 1.0]:
		k.block("gold", at + turn * Vector3(side * 0.31, 0.2, 0), Vector3(0.1, 0.42, 0.53), turn, 0.012)
	var lid: Kit = k.piece(name_ + "_lid", Transform3D(turn, at + turn * Vector3(0, 0.4, -0.25)))
	lid.block("wood", Vector3(0, 0.06, 0.25), Vector3(0.76, 0.12, 0.54), Basis.IDENTITY, 0.03)
	lid.block("gold", Vector3(0, 0.07, 0.25), Vector3(0.12, 0.14, 0.56), Basis.IDENTITY, 0.012)


## A lectern with a floating crystal that remembers.
static func lectern(k: Kit, at: Vector3, yaw: float, crystal: Color) -> void:
	k.spots["record"] = Transform3D(Basis(Vector3.UP, yaw), at)
	k.lathe("carved", Transform3D(Basis(Vector3.UP, yaw), at), [[0.0, -0.1], [0.42, -0.1], [0.42, 0.12], [0.26, 0.2], [0.2, 0.55], [0.2, 0.78], [0.34, 0.92], [0.36, 1.02], [0.0, 1.02]], { "corners": 8, "bevel": 0.03, "runes": [4] })
	k.arc("gold", Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.04), 0.3, 0.05, 0.05, 0.0, TAU, 16)
	var gem: Kit = k.piece("record_gem", Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.45))
	gem.gem(Vector3.ZERO, 0.5, 0.15, crystal)


## An old machine: base, and what can be taken off it.
static func engine(k: Kit, at: Vector3, yaw: float, crystal: Color) -> void:
	k.spots["machine"] = Transform3D(Basis(Vector3.UP, yaw), at)
	k.lathe("carved", Transform3D(Basis(Vector3.UP, yaw), at), [[0.0, -0.1], [0.62, -0.1], [0.62, 0.16], [0.46, 0.24], [0.4, 0.4], [0.0, 0.4]], { "corners": 6, "bevel": 0.03 })
	var top: Kit = k.piece("machine_top", Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, 0.16), at + Vector3.UP * 0.4))
	top.lathe("metal", Transform3D.IDENTITY, [[0.0, 0.0], [0.34, 0.0], [0.38, 0.12], [0.24, 0.22], [0.0, 0.22]], { "sides": 12, "bevel": 0.02 })
	for i in 3:
		top.arc("gold", Transform3D(Basis(Vector3.UP, i * TAU / 3.0) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.62, 0)), 0.44, 0.05, 0.07, 0.0, TAU, 18)
	top.gem(Vector3(0, 0.62, 0), 0.62, 0.17, crystal)


static func beam(color: Color) -> ShaderMaterial:
	if not _beams.has(color):
		var look := ShaderMaterial.new()
		look.shader = load("res://shaders/effects/fx_beam.gdshader")
		look.set_shader_parameter("color", color)
		look.set_shader_parameter("strength", 0.7)
		_beams[color] = look
	return _beams[color]


## A ray of light along -z, one metre long; scale.z makes it longer.
static func ray(color: Color, width := 0.16) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	for side: Vector3 in [Vector3.RIGHT, Vector3.UP]:
		for corner: Vector2 in [Vector2(0, -1), Vector2(1, -1), Vector2(1, 1), Vector2(0, -1), Vector2(1, 1), Vector2(0, 1)]:
			points.append(side * corner.y * width + Vector3.FORWARD * corner.x)
			uvs.append(Vector2(corner.x, corner.y * 0.5 + 0.5))
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_TEX_UV] = uvs
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh.surface_set_material(0, beam(color))
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func aim_ray(node: Node3D, from: Vector3, to: Vector3) -> void:
	node.position = from
	var way := to - from
	node.basis = Basis.looking_at(way.normalized(), Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.RIGHT) * Basis.from_scale(Vector3(1, 1, way.length()))
