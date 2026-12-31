extends Node3D
## The health of the islands. Each has sites that need care (data/restoration.json): bare ground,
## blighted crystals, foul springs, broken pylons. The player cares for them, or friends that stay
## or work there do it bit by bit. Friends whose home the island is count as wildlife.
##
## Health is a weighted share of what is done and only recomputed when something changes or, for the
## wildlife, every few seconds. Withered islands have dull ground; healthy ones get flowers, clear
## crystals, fireflies and faster regrowth.

signal mended(at: Vector3, kind: String)
signal restored(id: String)

const Props = preload("res://scripts/world/world_props.gd")
const Ruin = preload("res://scripts/ruins/ruin_props.gd")
const Save = preload("res://scripts/saves/save_game.gd")

const PATH := "res://data/restoration.json"
const STEP := 5.0 ## seconds between looks at the creatures
const KINDS := ["plants", "crystal", "water", "damage"]
const SIZE := { "plants": 0.7, "crystal": 0.9, "water": 1.5, "damage": 0.6 }
const WITHERED := 0.62

var rules := {}
var sites := {} ## island -> Array of { kind, node, done, body }
var wildlife := {} ## island -> 0..1, the most it ever had

var _world: Node3D
var _building: Node3D
var _creatures: Node3D
var _progress: Node
var _discovery: Node3D
var _wait := 2.0
var _work := {} # "island job" -> seconds of work saved up
var _lights := {} # island -> fireflies


func setup(world: Node3D, building: Node3D, creatures: Node3D, progress: Node, discovery: Node3D) -> void:
	_world = world
	_building = building
	_creatures = creatures
	_progress = progress
	_discovery = discovery
	rules = JSON.parse_string(FileAccess.get_file_as_string(PATH))


func _ready() -> void:
	for id: String in rules["islands"]:
		wildlife[id] = 0.0
		sites[id] = []
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("sites " + id)
		for kind: String in KINDS:
			for i in int(rules["islands"][id]["sites"].get(kind, 0)):
				_add_site(id, kind, i, rng)
		_show_health(id)


# --- Sites ------------------------------------------------------------------

func _add_site(id: String, kind: String, number: int, rng: RandomNumberGenerator) -> void:
	var node := Node3D.new()
	node.position = _spot(id, float(SIZE[kind]), rng)
	node.rotation.y = rng.randf() * TAU
	_discovery.island(id).add_child(node)
	var site := { "kind": kind, "node": node, "done": false, "body": null, "number": number }
	sites[id].append(site)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var round_ := CylinderShape3D.new()
	round_.radius = SIZE[kind]
	round_.height = { "plants": 0.9, "crystal": 1.6, "water": 0.4, "damage": 2.0 }[kind]
	shape.shape = round_
	shape.position.y = round_.height * 0.5 - 0.1
	body.add_child(shape)
	node.add_child(body)
	site["body"] = body
	_building.make_usable(body, _text.bind(id, site), func() -> void: care(id, site))
	_dress(id, site)


func _spot(id: String, size: float, rng: RandomNumberGenerator) -> Vector3:
	var island: Node3D = _discovery.island(id)
	var best := Vector3.ZERO
	var most := -INF
	for attempt in 70:
		var at: Vector3 = island.open_spot(rng, 0.78)
		var room := INF
		if Vector2(at.x, at.z).length() + size > island.rim(atan2(at.z, at.x)) * 0.88:
			room = -10.0 # it would hang over the shore
		for site: Dictionary in sites[id]:
			room = minf(room, site["node"].position.distance_to(at) - float(SIZE[site["kind"]]) - size)
		for stone: Variant in _discovery.stones[id]:
			if stone != null:
				room = minf(room, stone.position.distance_to(at) - size - 0.6)
		if island.docked and _world.is_covered(island.to_global(at), size + 0.3):
			room -= 100.0
		if room > most:
			most = room
			best = at
	return best


func _dress(id: String, site: Dictionary) -> void:
	var node: Node3D = site["node"]
	for child in node.get_children():
		if child is MeshInstance3D or child is MultiMeshInstance3D:
			child.queue_free()
	var done: bool = site["done"]
	match site["kind"]:
		"plants":
			if done:
				_garden(node, site["number"] + hash(id))
			else:
				_mesh(node, Ruin.withered())
		"crystal":
			_mesh(node, Ruin.crystals(done, site["number"] % 3))
		"water":
			_mesh(node, Ruin.basin(1.35, done))
		"damage":
			var pylon := _mesh(node, Ruin.pylon(done))
			pylon.rotation.x = 0.0 if done else 0.14
	if done and site["kind"] in ["plants"] and site["body"]: # nothing to walk into
		site["body"].queue_free()
		site["body"] = null


func _mesh(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.visibility_range_end = 90.0
	parent.add_child(node)
	return node


## A young tree among flowers.
func _garden(node: Node3D, number: int) -> void:
	var trees: Array = _world.trees
	var tree := _mesh(node, trees[absi(number) % trees.size()]["far"])
	tree.scale = Vector3.ONE * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	for kind in 3:
		var places := []
		for i in 6:
			var at := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.4, 1.6)
			var island: Node3D = node.get_parent()
			var local: Vector3 = node.transform * Vector3(at.x, 0, at.y)
			local.y = island.height_at(local.x, local.z) - 0.01
			places.append(node.transform.affine_inverse() * Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.5)), local))
		_world.scatter(_world.plant_meshes()[kind], places, node)


# --- Caring -----------------------------------------------------------------

func price_of(kind: String) -> Dictionary:
	for price: Dictionary in rules["aspects"][kind]["prices"]:
		if _progress.have(price) == "":
			return price
	return {}


func _text(id: String, site: Dictionary) -> String:
	if site["done"]:
		return ""
	var aspect: Dictionary = rules["aspects"][site["kind"]]
	var price := price_of(site["kind"])
	if price.is_empty():
		return "!%s: needs %s" % [aspect["verb"], " or ".join(PackedStringArray(aspect["prices"].map(_progress.price_text)))]
	return "%s (%s)" % [aspect["verb"], _progress.price_text(price)]


func care(id: String, site: Dictionary) -> bool:
	if site["done"]:
		return false
	var price := price_of(site["kind"])
	if price.is_empty() or not _progress.pay(price):
		return false
	_finish(id, site)
	return true


func _finish(id: String, site: Dictionary, by := "") -> void:
	site["done"] = true
	_dress(id, site)
	var node: Node3D = site["node"]
	for child in node.get_children():
		if child is MeshInstance3D and not child.is_queued_for_deletion():
			child.create_tween().tween_property(child, "scale", child.scale, 1.2).from(child.scale * 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var aspect: Dictionary = rules["aspects"][site["kind"]]
	var fact: String = aspect["fact"]
	_progress.note("%s %s" % [fact, id])
	_progress.note(fact + " any")
	_progress.learn_once("site %s %s %d" % [id, site["kind"], site["number"]], int(aspect["knowledge"]))
	var text: String = aspect["done"] % _discovery.title(id)
	_progress.message.emit(text if by == "" else "%s: %s" % [by, text.to_lower().replace(_discovery.title(id).to_lower(), _discovery.title(id))])
	mended.emit(node.global_position + Vector3.UP * 0.8, site["kind"])
	_check(id)


## One thing of these kinds that still needs care, done by a creature or a machine. "" if there is none.
func help(id: String, kinds: Array, by: String) -> String:
	for site: Dictionary in sites.get(id, []):
		if not site["done"] and site["kind"] in kinds:
			_finish(id, site, by)
			return site["kind"]
	return ""


# --- Health -----------------------------------------------------------------

func share(id: String, aspect: String) -> float:
	if aspect == "wildlife":
		return wildlife[id]
	var all := 0
	var done := 0
	for site: Dictionary in sites[id]:
		if site["kind"] == aspect:
			all += 1
			done += int(site["done"])
	return float(done) / all if all > 0 else 1.0


func health(id: String) -> float:
	var sum := 0.0
	for aspect: String in rules["islands"][id]["weights"]:
		sum += float(rules["islands"][id]["weights"][aspect]) * share(id, aspect) * (1.0 + _progress.bonus("restore") if aspect != "wildlife" else 1.0)
	return minf(sum, 1.0)


func aspects(id: String) -> Array:
	return rules["islands"][id]["weights"].keys()


func _check(id: String) -> void:
	_show_health(id)
	if health(id) >= float(rules["restored_at"]) - 0.001 and _progress.mark("restored " + id):
		_progress.note("islands restored")
		_progress.learn(30)
		_progress.notice.emit("island", "%s lives again" % _discovery.title(id), "Things grow back faster here, and its colors have returned.")
		restored.emit(id)
	_progress.forget_bonuses()


func _show_health(id: String) -> void:
	var well := 1.0 if _progress.has("restored " + id) else clampf(health(id) / float(rules["restored_at"]), 0.0, 1.0)
	var dull := (1.0 - well) * WITHERED
	for kind: String in ["terrain", "land", "land_deep"]:
		if kind == "terrain" or _discovery.island(id).get("land"):
			Props.material(kind, id).set_shader_parameter("withered", dull)
	if _discovery.island(id).get("land"):
		Props.material("terrain", "cliff" + id).set_shader_parameter("withered", dull)
	if id == "marsh": # its western waters clear up
		Props.material("land_water", "spoiled").set_shader_parameter("spoiled", 0.85 * (1.0 - well))
	for layer: String in ["near", "far"]:
		Props.material("grass", layer + id).set_shader_parameter("withered", dull)
	if well >= 1.0 and not _lights.has(id):
		_lights[id] = _fireflies(_discovery.island(id))


func _fireflies(island: Node3D) -> GPUParticles3D:
	var flies := GPUParticles3D.new()
	flies.amount = 36
	flies.lifetime = 7.0
	flies.preprocess = 5.0
	flies.local_coords = true
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	var wide := minf(island.radius * 0.7, 16.0)
	way.emission_box_extents = Vector3(wide, 1.4, wide)
	way.gravity = Vector3.ZERO
	way.initial_velocity_min = 0.15
	way.initial_velocity_max = 0.5
	way.spread = 180.0
	way.turbulence_enabled = false
	way.scale_min = 0.6
	way.scale_max = 1.4
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(0.7, 1, 0.7, 0), Color(0.7, 1, 0.7, 0.9), Color(1, 0.95, 0.6, 0.9), Color(1, 0.95, 0.6, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	way.color_ramp = ramp
	flies.process_material = way
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	flies.draw_pass_1 = quad
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/effects/fx_glow.gdshader")
	flies.material_override = look
	flies.position.y = island.height_at(0.0, 0.0) + 1.6
	flies.visibility_range_end = 60.0
	flies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	island.add_child(flies)
	return flies


# --- Creatures that help ----------------------------------------------------

func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = STEP
	look_at_creatures(STEP)


## Friends that were told to stay, gather, patrol or work on an island.
func look_at_creatures(seconds: float) -> void:
	var natives := {}
	for friend: Node3D in _creatures.friends():
		if not friend.alive() or friend.ridden or friend.r.task not in ["stay", "work", "gather", "patrol", "power", "guard"]:
			continue
		var id: String = _discovery.place_at(friend.global_position)
		if not sites.has(id):
			continue
		if friend.info["lives"].has(id):
			natives[id] = int(natives.get(id, 0)) + 1
		if friend.r.task != "work" or friend.r.hunger <= 0.0 or not friend.r.adult():
			continue
		for kind: String in KINDS:
			var jobs: Array = rules["aspects"][kind]["jobs"]
			if not friend.info["work"].any(func(job: String) -> bool: return job in jobs):
				continue
			if not sites[id].any(func(site: Dictionary) -> bool: return site["kind"] == kind and not site["done"]):
				continue
			var key: String = id + " " + kind
			_work[key] = float(_work.get(key, 0.0)) + seconds * (1.0 + 0.04 * friend.r.level) * (1.0 + _progress.bonus("work"))
			if _work[key] >= float(rules["job_seconds"]):
				_work[key] = 0.0
				help(id, [kind], friend.title())
				friend.r.learn(8.0 * (1.0 + _progress.bonus("creature_xp")))
				friend.cheer(1.5)
			break # one thing at a time
	for id: String in natives:
		var now := clampf(float(natives[id]) / float(rules["islands"][id]["friends"]), 0.0, 1.0)
		if now > float(wildlife[id]):
			wildlife[id] = now
			_check(id)


## Restored islands let everything grow back faster, see progress.gd.
func bonus(key: String) -> float:
	return 0.1 * _progress.fact("islands restored") if key == "regrow" else 0.0


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	var data := {}
	for id: String in sites:
		var done := []
		for i in sites[id].size():
			if sites[id][i]["done"]:
				done.append(i)
		data[id] = { "done": done, "wildlife": wildlife[id] }
	return data


func load_data(data: Dictionary) -> void:
	for id: String in sites:
		var entry: Variant = data.get(id)
		if entry is Dictionary:
			wildlife[id] = clampf(Save.number(entry.get("wildlife"), 0.0), 0.0, 1.0)
			for value: Variant in Save.list(entry.get("done")):
				var i := int(Save.number(value, -1))
				if i >= 0 and i < sites[id].size() and not sites[id][i]["done"]:
					sites[id][i]["done"] = true
					_dress(id, sites[id][i])
		# Nothing may stand in the middle of a house.
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("again " + id)
		for site: Dictionary in sites[id]:
			if _discovery.island(id).docked and _world.is_covered(site["node"].global_position, float(SIZE[site["kind"]])):
				site["node"].position = _spot(id, float(SIZE[site["kind"]]), rng)
		_show_health(id)
