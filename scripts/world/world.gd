extends Node3D
## The islands and everything on them: home, whose ground comes from a file (land.gd, made by tools/world), the broken
## beacon, the islands that can be pulled home (world_sky_island.gd) and the distant ones.
## The middle of home, up to 20 metres, is as it was when home was small: people have built there, and what grows there
## keeps its place and its name in the saves. Its shape is computed here (_core_...), only to place those things.
## Meshes come from world_props.gd and world_island.gd; sky and light from atmosphere.gd.

const Gfx = preload("res://scripts/core/gfx.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Island = preload("res://scripts/world/world_island.gd")
const Land = preload("res://scripts/world/land.gd")
const Field = preload("res://scripts/world/land_field.gd")
const Flora = preload("res://scripts/world/land_flora.gd")
const Grass = preload("res://scripts/world/land_grass.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const SkyIsland = preload("res://scripts/world/world_sky_island.gd")
const BerryBush = preload("res://scripts/world/berry_bush.gd")
const Crop = preload("res://scripts/gathering/fruit_crop.gd")

const Save = preload("res://scripts/saves/save_game.gd")
const Biomes = preload("res://scripts/biomes/biomes.gd")

const ISLANDS_PATH := "res://data/islands.json"

const SEED := 20261229
const CORE := 24.0 ## radius of home when it was small
const REGROW := 1200.0 ## seconds until something gathered has grown back
const BEACON_XZ := Vector2(4.0, -11.0)
const RIM_DROP := 1.15

## Rocky rises: centre, radius, height, direction of the gentle side.
const RISES := [
	[Vector2(13.5, 6.0), 3.6, 1.75, Vector2(-0.8, -0.6)],
	[Vector2(-10.5, -12.5), 4.2, 1.95, Vector2(0.5, 0.85)],
	[Vector2(13.0, -13.0), 3.0, 1.5, Vector2(-0.9, 0.3)],
	[Vector2(3.0, 17.0), 3.2, 1.4, Vector2(0.1, -1.0)],
]
## The valley follows an arc of this circle.
const VALLEY_CENTER := Vector2(-20.5, 14.5)
const VALLEY_RADIUS := 13.0
var regrow_factor := 1.0 ## see progress.gd
var sky: Node ## rain makes things grow faster
var below: Node3D ## dungeons.gd: while the player is in one, it knows about water and darkness there
const MAP_SIZE := 56.0 ## metres covered by _contact
const MAP_CELLS := 128
const SWITCH := 13.0 ## up to here a tree near the player is drawn with all its leaves, on medium
const FAR_AWAY := 780.0 ## how much further the distant islands are than when home was small

const PINK := Color(0.96, 0.50, 0.66)
const ORANGE := Color(1.0, 0.52, 0.20)
const VIOLET := Color(0.64, 0.50, 0.96)

var land: Land ## the ground of home
var isles: Array[Dictionary] = [] ## the isles of the outer sky, see outer.gd; set before this is in the tree
var sky_islands: Array[SkyIsland] = [] ## those that can be pulled home, then those of the outer sky
var scenery: Array[Array] = [] ## [node, radius] of the islands far away that nobody can reach
var trees: Array[Dictionary] = [] ## the five tree models, see _tree_variants()

var _rng := RandomNumberGenerator.new()
var _hills := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _taken: Array[Vector2] = []
var _beacon_height := 0.0
var _contact := PackedFloat32Array() ## darkening around props, same grid as the ground map
var _floating: Array[Node3D] = []
var _gathered := {} ## keys of the props that are gone, see prop_key() -> seconds until they are back
var _stumps := {} ## the same keys -> what stood there
var _until_regrow := 2.0
var _covers := {} ## building part -> [its place, half its size]
var hides_nobody := false ## photo mode: a tree in front of the player stays as it is
var _opened := {} # leaves that are see-through now
var _until_leaves := 0.0
var _lantern: OmniLight3D
var _lights: Array = []
var _rocks: Array[Dictionary] = []
var _crystals: Array[Dictionary] = []
var _bushes: Array[Dictionary] = []
var _small_plants: Dictionary = {} ## name -> mesh
var _kinds: Dictionary = {} ## what can be gathered: name -> [resource, title, variants, least, most]


func get_spawn_point() -> Vector3:
	return Vector3(0.0, 0.05, 0.0)


func _ready() -> void:
	var begin := Time.get_ticks_msec()
	_rng.seed = SEED
	_hills.seed = SEED
	_hills.frequency = 0.045
	_hills.fractal_octaves = 3
	_detail.seed = SEED + 1
	_detail.frequency = 0.16
	_detail.fractal_octaves = 2
	_contact.resize(MAP_CELLS * MAP_CELLS)
	_contact.fill(1.0)
	_beacon_height = _raw_height(BEACON_XZ.x, BEACON_XZ.y)

	land = Land.new()
	land.open("home")
	trees = _tree_variants()
	_build_props(trees)
	_build_beacon()
	_make_kinds()
	_make_small_plants()
	_build_home_island()
	_build_sky_islands()
	_build_distant_islands()
	for body: Node3D in get_tree().get_nodes_in_group("harvestable"): # those in the fields get theirs when they become real
		Crop.hang(body, prop_key(body))
	Gfx.instance.changed.connect(_apply_quality)
	_apply_quality()
	if not _lights.is_empty():
		var timer := Timer.new()
		timer.wait_time = 0.5
		timer.timeout.connect(_update_glow_lights)
		add_child(timer)
		timer.start()
		_update_glow_lights()
	print_verbose("World built in %d ms" % (Time.get_ticks_msec() - begin))


func _physics_process(delta: float) -> void:
	_until_regrow -= delta
	if _until_regrow <= 0.0:
		_until_regrow = 2.0
		_regrow(2.0)


func _process(delta: float) -> void:
	_until_leaves -= delta
	if _until_leaves <= 0.0:
		_until_leaves = 0.1
		_open_leaves()
		var atmosphere: Node = get_node_or_null("../Atmosphere")
		if atmosphere and get_viewport().get_camera_3d():
			atmosphere.cave = dark_at(get_viewport().get_camera_3d().global_position)
			_light_cave(atmosphere.cave)
	for i in _floating.size():
		_floating[i].rotate_y(delta * (0.35 if i == 0 else -0.12))
		_floating[i].position.y = 6.0 + sin(Time.get_ticks_msec() * 0.0009 + i) * 0.12


## A soft light around the player in the depths, so that one sees where one walks.
func _light_cave(dark: float) -> void:
	if _lantern == null:
		if dark < 0.1:
			return
		_lantern = OmniLight3D.new()
		_lantern.light_color = Color(1.0, 0.86, 0.68)
		_lantern.omni_range = 17.0
		_lantern.omni_attenuation = 0.9
		_lantern.light_specular = 0.1
		add_child(_lantern)
	var player: Node3D = get_node_or_null("../Player")
	if player:
		_lantern.global_position = player.global_position + Vector3.UP * 2.6
	_lantern.light_energy = lerpf(_lantern.light_energy, 1.1 * dark, 0.2)
	_lantern.visible = _lantern.light_energy > 0.02


## Trees whose crown is around the camera or hides the player get leaves one can look through.
func _open_leaves() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var player: Node3D = get_node_or_null("../Player")
	var head := player.global_position + Vector3.UP * 1.6 if player else camera.global_position
	var now := {}
	for tree: Node3D in get_tree().get_nodes_in_group("harvestable") + get_tree().get_nodes_in_group("sinking"):
		if tree.global_position.distance_squared_to(camera.global_position) > 144.0:
			continue
		for visual: Node in tree.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = visual.mesh
			if visual.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and mesh.get_surface_count() == 2 and Props.is_leaves(mesh.surface_get_material(1)):
				var crown: AABB = (visual.global_transform * Props.leaf_box(mesh)).grow(0.5) # leaves beside the lens fill the picture too
				if not crown.has_point(camera.global_position) and (hides_nobody or crown.intersects_segment(camera.global_position, head) == null):
					continue
				now[visual] = true
				if not _opened.has(visual):
					visual.set_surface_override_material(1, Props.open_leaves())
	for visual: Variant in _opened: # untyped, as the tree may be gone
		if is_instance_valid(visual) and not now.has(visual):
			visual.set_surface_override_material(1, null)
	_opened = now


func _apply_quality() -> void:
	for visual: MeshInstance3D in get_tree().get_nodes_in_group("two_versions"):
		_set_versions(visual)
	var rich: bool = Gfx.instance.value("grass_density") >= 1.0 # high and ultra
	for island: String in [""] + sky_islands.map(func(i: SkyIsland) -> String: return i.info["id"]):
		Props.material("terrain", island).shader = load("res://shaders/world/terrain_high.gdshader" if rich else "res://shaders/world/terrain.gdshader")
	for island: String in ["home"] + sky_islands.map(func(i: SkyIsland) -> String: return i.info["id"]):
		if Land.exists(island):
			Props.material("land", island).shader = load("res://shaders/world/land_high.gdshader" if rich else "res://shaders/world/land.gdshader")


## How dark it is around a place because a cave is around it, 0 to 1.
func dark_at(at: Vector3) -> float:
	if below and below.inside():
		return 1.0
	var most := 0.0
	for island in sky_islands:
		if island.land and island.land.meta.has("dark"):
			most = maxf(most, island.land.dark_at(island.land.to_local(at)))
	return most


## Crystals and the beacon light their surroundings at night only: by day the light is
## invisible but would still cost almost a millisecond.
func _update_glow_lights() -> void:
	var atmosphere: Node = get_node_or_null("../Atmosphere")
	var night: float = atmosphere.night_shown() if atmosphere else 0.0
	for light in _lights.duplicate(): # untyped, as it may hold freed lights
		if not is_instance_valid(light): # its crystal was gathered
			_lights.erase(light)
			continue
		if not light.has_meta("dark"): # crystals in a cave shine by day too, and further
			light.set_meta("dark", dark_at(light.global_position))
			light.omni_range *= 1.0 + 1.6 * light.get_meta("dark")
		var shine: float = maxf(night, light.get_meta("dark"))
		light.visible = shine > 0.05
		light.light_energy = light.get_meta("energy") * shine * (1.0 + light.get_meta("dark"))


# --- Terrain shape ----------------------------------------------------------

## Height of the ground at a point.
func ground_height(x: float, z: float) -> float:
	return land.height_at(x, z)


## The same when home was small.
func _core_height(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	if r < 4.2:
		return 0.0
	var edge := r / _core_rim(atan2(z, x))
	if edge >= 1.0:
		return -RIM_DROP
	var h := _raw_height(x, z)
	h = lerpf(_beacon_height, h, smoothstep(2.4, 5.2, Vector2(x, z).distance_to(BEACON_XZ)))
	h *= smoothstep(4.2, 10.0, r)
	var lip := clampf((edge - 0.87) / 0.13, 0.0, 1.0)
	return h * (1.0 - 0.85 * smoothstep(0.76, 0.98, edge)) - RIM_DROP * lip * lip * lip


## Hills, valley and rises before they are flattened at the centre and the rim.
func _raw_height(x: float, z: float) -> float:
	var at := Vector2(x, z)
	var wobble := _detail.get_noise_2d(x, z)
	var h := maxf(0.75 + _hills.get_noise_2d(x, z) * 2.6, 0.0) + wobble * 0.12
	var valley := (absf(at.distance_to(VALLEY_CENTER) - VALLEY_RADIUS) + wobble) / 2.9
	h -= 1.7 * exp(-valley * valley)
	for rise in RISES:
		var from: Vector2 = at - rise[0]
		var d := from.length() + wobble * 1.5
		if d > rise[1] + 3.5:
			continue
		var gentle: float = from.normalized().dot(rise[3]) * 0.5 + 0.5
		var width := lerpf(1.1, 6.0, gentle * gentle)
		h += rise[2] * (1.0 - smoothstep(rise[1] - width * 0.5, rise[1] + width * 0.5, d))
	return h if h < 2.0 else 2.0 + (h - 2.0) * 0.55


## The outline of the small home: big bays and headlands plus small wobbles.
func _core_rim(angle: float) -> float:
	var c := cos(angle)
	var s := sin(angle)
	return CORE + _hills.get_noise_2d(c * 26.0 + 90.0, s * 26.0) * 6.0 + _detail.get_noise_2d(c * 16.0, s * 16.0) * 0.9


## Steepness as rise over run.
func _slope(x: float, z: float) -> float:
	const STEP := 0.35
	return Vector2(_core_height(x + STEP, z) - _core_height(x - STEP, z),
			_core_height(x, z + STEP) - _core_height(x, z - STEP)).length() / (STEP * 2.0)


func _map_index(x: float, z: float) -> int:
	var cx := clampi(int((x / MAP_SIZE + 0.5) * MAP_CELLS), 0, MAP_CELLS - 1)
	var cz := clampi(int((z / MAP_SIZE + 0.5) * MAP_CELLS), 0, MAP_CELLS - 1)
	return cz * MAP_CELLS + cx


## Darkens the ground (and clears grass) around something standing on it.
func _stamp_contact(at: Vector2, radius: float) -> void:
	const CELL := MAP_SIZE / MAP_CELLS
	var reach := radius * 1.8
	var cells := ceili(reach / CELL)
	for ix in range(-cells, cells + 1):
		for iz in range(-cells, cells + 1):
			var p := at + Vector2(ix, iz) * CELL
			var index := _map_index(p.x, p.y)
			_contact[index] = minf(_contact[index], smoothstep(radius * 0.7, reach, p.distance_to(at)))


# --- Home island ------------------------------------------------------------

func _build_home_island() -> void:
	var body := StaticBody3D.new()
	body.name = "HomeIsland"
	body.collision_layer = 1
	add_child(body)
	body.add_child(land)
	land.settle(body, self, _kinds, _small_plants, is_covered)


## Hides grass and small plants under a floor. `key` is needed to show them again.
func cover_ground(key: Variant, place: Transform3D, half: Vector2) -> void:
	_covers[key] = [place.affine_inverse(), half]
	_refresh_covers(place.origin, half.length())


func uncover_ground(key: Variant, at: Vector3, half: Vector2) -> void:
	if _covers.erase(key):
		_refresh_covers(at, half.length())


func _refresh_covers(at: Vector3, reach: float) -> void:
	land.refresh_covers(at, reach)
	for island in sky_islands:
		if island.rests() and Vector2(at.x - island.position.x, at.z - island.position.z).length() < island.radius * 1.3 + 3.0:
			island.refresh_covers(is_covered, at, reach)


## Whether something was built over this place.
func is_covered(at: Vector3, margin: float) -> bool:
	for key: Variant in _covers:
		var local: Vector3 = _covers[key][0] * at
		var half: Vector2 = _covers[key][1]
		if absf(local.x) < half.x + margin and absf(local.z) < half.y + margin and local.y > -4.0 and local.y < 1.0:
			return true
	return false


# --- Saving -----------------------------------------------------------------

## Names a prop by its island and place, so a changed island simply grows its new props.
func prop_key(body: Node3D) -> String:
	return key_for(body.get_parent(), body.get_meta("resource"), body.position)


func key_for(parent: Node, resource: String, at: Vector3) -> String:
	while parent != self and parent != null and not parent is SkyIsland:
		parent = parent.get_parent()
	return "%s %s %.1f %.1f" % [parent.info["id"] if parent is SkyIsland else "home", resource, at.x, at.z]


## Height of the lake at this place, or far below where there is none. Caves under a lake are dry.
func water_level(at: Vector3) -> float:
	if below and below.inside():
		return below.water_level(at)
	var level := _water_of(land, at)
	for island in sky_islands:
		if island.land and level < -900.0:
			level = _water_of(island.land, at)
	return level


## The island whose lake is here, or null.
func lake_at(at: Vector3) -> Node3D:
	if below and below.inside():
		return null
	for ground: Land in [land] + sky_islands.map(func(island: Node3D) -> Land: return island.land):
		if ground and _water_of(ground, at) > -900.0:
			return ground
	return null


func _water_of(ground: Land, at: Vector3) -> float:
	var here := ground.global_transform.affine_inverse() * at if ground.is_inside_tree() else at
	var level := ground.surface_at(here.x, here.z)
	return level + at.y - here.y if level > -900.0 and here.y > ground.height_at(here.x, here.z) - 1.5 else -1000.0


## Height of the lava at this place, or far below where there is none.
func lava_level(at: Vector3) -> float:
	for island in sky_islands:
		if island.land and not island.land._hot.is_empty():
			var here := island.to_local(at)
			var level: float = island.land.lava_at(here.x, here.z)
			if level > -900.0:
				return level + at.y - here.y
	return -1000.0


## The grounds that come from files: home and the large ones among the others.
func lands() -> Array[Land]:
	var list: Array[Land] = [land]
	for island in sky_islands:
		if island.land:
			list.append(island.land)
	return list


## Things that can be gathered are only real near the player. Whoever else wants to gather calls this first.
func wake(at: Vector3, reach: float) -> void:
	for one in lands():
		one.field.wake(one.to_local(at), reach)


func remember_gathered(body: Node3D) -> void:
	_plant_again(body, REGROW)


## Notes what stood where, so it can grow back.
func _plant_again(body: Node3D, seconds: float) -> void:
	_gathered[prop_key(body)] = seconds
	if body.has_meta("field"):
		body.get_meta("field")[0].take_out(body.get_meta("field")[1])
		_stumps[prop_key(body)] = { "parent": body.get_parent(), "at": body.position, "field": body.get_meta("field")[1] }
	elif body.has_meta("made"):
		_stumps[prop_key(body)] = { "parent": body.get_parent(), "at": body.position, "turn": body.rotation.y, "made": body.get_meta("made") }


## Gathered things come back in time, unless something was built there.
func _regrow(delta: float) -> void:
	var weather: float = sky.regrow_factor() if sky and sky.has_method("regrow_factor") else 1.0
	for key: String in _gathered.keys():
		_gathered[key] -= delta * regrow_factor * weather
		if _gathered[key] <= 0.0 and not grow_back(key):
			_gathered[key] = 60.0


func grow_back(key: String) -> bool:
	var stump: Dictionary = _stumps.get(key, {})
	if stump.is_empty() or not is_instance_valid(stump["parent"]):
		return false
	var at: Vector3 = stump["parent"].to_global(stump["at"])
	if is_covered(at, 0.8):
		return false
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	ball.shape.radius = 0.8
	ball.transform.origin = at + Vector3.UP * 1.3
	ball.collision_mask = 1
	if not get_world_3d().direct_space_state.intersect_shape(ball, 1).is_empty():
		return false
	if stump.has("field"):
		stump["parent"].put_back(stump["field"])
		_gathered.erase(key)
		_stumps.erase(key)
		return true
	var made: Array = stump["made"]
	var rng := RandomNumberGenerator.new()
	rng.seed = made[4]
	var prop := make_prop(made[0], made[1], made[2], made[3], rng)
	prop.position = stump["at"]
	prop.rotation.y = stump["turn"]
	stump["parent"].add_child(prop)
	Crop.hang(prop, key)
	for visual: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		var size := visual.scale
		visual.scale = size * 0.05
		visual.create_tween().tween_property(visual, "scale", size, 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_gathered.erase(key)
	_stumps.erase(key)
	return true


## Lets the nearest gathered things grow back at once. Returns how many.
func regrow_near(at: Vector3, reach: float, most: int) -> int:
	var count := 0
	for key: String in _stumps.keys():
		var stump: Dictionary = _stumps[key]
		if count < most and is_instance_valid(stump["parent"]) and stump["parent"].to_global(stump["at"]).distance_to(at) < reach and grow_back(key):
			count += 1
	return count


## An island that is on its way counts as arrived, as it has been paid for.
func save_data(anchor: Node) -> Dictionary:
	var docked := {}
	for island in sky_islands:
		if island.docked:
			docked[island.info["id"]] = Save.from_place(island.global_transform)
		elif anchor and anchor.is_pulling(island):
			docked[island.info["id"]] = Save.from_place(anchor.goal)
	var growing := {} # seconds until picked bushes and trees have berries or fruit again
	for body: Node3D in get_tree().get_nodes_in_group("harvestable"):
		if Crop.of(body) and not Crop.of(body).ripe():
			growing[prop_key(body)] = Crop.of(body).left
	for one in lands():
		growing.merge(one.field.growing())
	return { "gathered": _gathered, "docked": docked, "growing": growing }


func load_data(data: Dictionary) -> void:
	var gathered: Variant = data.get("gathered")
	if gathered is Array: # saves of version 1 only have the names
		for key: Variant in gathered:
			_gathered[str(key)] = REGROW
	elif gathered is Dictionary:
		for key: Variant in gathered:
			_gathered[str(key)] = clampf(Save.number(gathered[key], REGROW), 1.0, REGROW)
	for body: Node3D in get_tree().get_nodes_in_group("harvestable"):
		if _gathered.has(prop_key(body)):
			_plant_again(body, _gathered[prop_key(body)])
			body.remove_from_group("harvestable")
			body.queue_free()
		elif Crop.of(body) and data.get("growing") is Dictionary and data["growing"].has(prop_key(body)):
			Crop.of(body).pick(Save.number(data["growing"][prop_key(body)], 0.0))
	var bushes: Dictionary = data["growing"] if data.get("growing") is Dictionary else {}
	for one in lands():
		one.field.load_data(_gathered, bushes, _stumps)
	var docked: Variant = data.get("docked")
	for island in sky_islands:
		var at: Variant = Save.to_place(docked.get(island.info["id"])) if docked is Dictionary else null
		if at != null:
			island.global_transform = at
			island.dock(true)


# --- Creatures --------------------------------------------------------------

## Even ground without props for a creature to start on; the first one within view of the start.
func open_spot(rng: RandomNumberGenerator, near := false) -> Vector3:
	if not near:
		return land.open_spot(rng, 9.0, 80.0)
	for attempt in 200:
		var at := Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-8.5, -5.5))
		if _contact[_map_index(at.x, at.y)] > 0.95 and _slope(at.x, at.y) < 0.4 and at.distance_to(BEACON_XZ) > 3.5:
			return Vector3(at.x, ground_height(at.x, at.y), at.y)
	return Vector3(0.0, 0.0, -3.0)


## Bends the grass away from creatures: places with the reach in w.
func press_grass(spots: PackedVector4Array) -> void:
	var islands := ["home"]
	for island in sky_islands:
		if island.rests():
			islands.append(island.info["id"])
	for island: String in islands:
		var look := Props.material("grass", "near" + island)
		look.set_shader_parameter("pressed_count", spots.size())
		if not spots.is_empty():
			look.set_shader_parameter("pressed", spots)


# --- Node helpers -----------------------------------------------------------

func add_mesh(mesh: Mesh, parent: Node, shadows := true) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	if not shadows:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func add_shape(body: CollisionObject3D, shape: Shape3D, offset := Vector3.ZERO) -> void:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = offset
	body.add_child(node)


func _glow_light(parent: Node3D, color: Color, height: float, reach: float, energy: float) -> void:
	if not Gfx.is_forward():
		return # the fallback renderer has a small per-mesh light limit
	var light := OmniLight3D.new()
	light.light_color = color
	light.set_meta("energy", energy)
	light.visible = false
	light.omni_range = reach
	light.omni_attenuation = 1.4
	light.light_specular = 0.2
	light.position.y = height
	light.distance_fade_enabled = true
	light.distance_fade_begin = 30.0
	light.distance_fade_length = 10.0
	parent.add_child(light)
	_lights.append(light)


## The light of something large that shines: `glow` its colour, `glow_at` its height, `glow_reach` how far, `glow_power`.
func glow_light(parent: Node3D, variant: Dictionary, size: float) -> void:
	_glow_light(parent, variant["glow"], float(variant.get("glow_at", 0.8)) * size, float(variant.get("glow_reach", 3.6)) * size, float(variant.get("glow_power", 1.4)))


# --- Broken beacon ----------------------------------------------------------

func _build_beacon() -> void:
	var body := StaticBody3D.new()
	body.name = "Beacon"
	body.position = Vector3(BEACON_XZ.x, _beacon_height, BEACON_XZ.y) # the old ground is the same there
	add_child(body)
	add_mesh(Props.beacon(SEED), body)
	_stamp_contact(BEACON_XZ, 2.1)
	land.stamp(BEACON_XZ, 2.1)

	# The crystal that used to crown it, and broken pieces circling around it.
	for mesh: ArrayMesh in [Props.beacon_shard(), Props.beacon_fragments(SEED + 3)]:
		var piece := add_mesh(mesh, body)
		piece.position = Vector3(0.0, 6.0, 0.0)
		_floating.append(piece)
	_glow_light(body, Color(0.35, 1.0, 0.92), 2.4, 6.0, 1.6)

	var tower := CylinderShape3D.new()
	tower.radius = 1.05
	tower.height = 4.0
	add_shape(body, tower, Vector3(0, 2.0, 0))
	var base := CylinderShape3D.new()
	base.radius = 1.9
	base.height = 0.7
	add_shape(body, base)


# --- Harvestable props ------------------------------------------------------

## Each variant: { near, far (meshes), shapes ([shape, offset] pairs), contact (radius), crown (where fruit can hang) }
func _tree_variants() -> Array[Dictionary]:
	var looks: Array[Dictionary] = [
		{ "height": 2.7, "lean": 0.42, "spread": 1.0, "canopy": PINK, "light": Color(1.0, 0.76, 0.80), "fruit": Color(1.0, 0.86, 0.35) },
		{ "height": 3.5, "lean": -0.5, "spread": 1.1, "canopy": ORANGE, "light": Color(1.0, 0.80, 0.40), "fruit": Color(0.40, 1.0, 0.88) },
		{ "height": 2.2, "lean": 0.3, "spread": 0.9, "canopy": VIOLET, "light": Color(0.80, 0.66, 1.0), "fruit": Color(1.0, 0.52, 0.82) },
		{ "height": 3.1, "lean": 0.6, "spread": 1.05, "canopy": Color(0.80, 0.40, 0.70), "light": Color(0.94, 0.56, 0.80), "fruit": Color(0.55, 1.0, 0.75) },
		{ "height": 2.5, "lean": -0.35, "spread": 0.95, "canopy": Color(1.0, 0.48, 0.38), "light": Color(1.0, 0.72, 0.52), "fruit": Color(1.0, 0.92, 0.45) },
	]
	return _models(looks, SEED + 10)


func _models(looks: Array[Dictionary], first_seed: int) -> Array[Dictionary]:
	var variants: Array[Dictionary] = []
	for i in looks.size():
		var look := looks[i]
		look["seed"] = first_seed + i
		var height: float = look["height"]
		var trunk := CylinderShape3D.new()
		trunk.radius = 0.35
		trunk.height = height
		var canopy := SphereShape3D.new()
		canopy.radius = 1.0
		var crown := []
		variants.append({
			"near": Props.tree(look, 1.0, 1.0, crown), "far": Props.tree(look, 0.3), "shadow": Props.tree(look, 0.22, 0.86), "distant": Props.tree(look, 0.12), "contact": 0.62,
			"mass": Props.mass(crown[0][0] - Vector3.UP * 0.3, crown, look["canopy"], look["light"]), "crown": crown,
			"shapes": [[trunk, Vector3(look["lean"] * 0.6, height * 0.5, 0.0)], [canopy, Vector3(look["lean"] * 0.4, height + 0.45, 0.0)]],
		})
	return variants


## Random free spot on the island, away from spawn, the beacon, cliffs and other props.
func _free_spot(min_r: float, max_r: float, gap: float, max_slope: float) -> Vector2:
	for attempt in 300:
		var at := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf_range(min_r * min_r, max_r * max_r))
		if at.distance_to(BEACON_XZ) < 4.0 or at.distance_to(Vector2(0.0, 6.5)) < 3.2:
			continue # the second one keeps the first camera view open
		var clear := true
		for other in _taken:
			if at.distance_to(other) < gap:
				clear = false
				break
		if clear and at.length() < _core_rim(at.angle()) - 2.0 and _slope(at.x, at.y) < max_slope:
			return at
	return Vector2.INF


func _build_props(trees: Array[Dictionary]) -> void:
	for i in 4:
		var size: float = [0.8, 1.25, 0.95, 1.1][i]
		var mesh := Props.boulder(size, SEED + 30 + i)
		_rocks.append({ "near": mesh, "distant": Props.boulder(size, SEED + 30 + i, 4, 1), "seen": 190.0, "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": size * 0.95 })
	var tints: Array[Color] = [Color(0.30, 0.92, 1.0), Color(1.0, 0.42, 0.88), Color(0.36, 0.72, 1.0), Color(0.78, 0.45, 1.0)]
	for i in tints.size():
		var mesh := Props.crystals([0.9, 1.15, 1.05, 0.95][i], tints[i], SEED + 50 + i)
		_crystals.append({ "near": mesh, "seen": 220.0, "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 0.6, "glow": tints[i] })

	# [resource, name, variants, count, min amount, max amount, steepest ground]
	var kinds := [
		["wood", "Bloomwood Tree", trees, 16, 3, 5, 0.45],
		["stone", "Skystone Boulder", _rocks, 13, 2, 4, 0.7],
		["crystal", "Lumen Crystal", _crystals, 10, 1, 3, 0.7],
	]
	for kind in kinds:
		for i in kind[3]:
			var at := _free_spot(6.0, 20.5, 2.8, kind[6])
			if at == Vector2.INF:
				continue
			_spawn_prop(kind[0], kind[1], _rng.randi_range(kind[4], kind[5]), kind[2][i % kind[2].size()], at)

	# With its own sequence of random numbers, so everything else stays where it was.
	var state := _rng.state
	for i in 2:
		var bush := Props.berry_bush(SEED + 90 + i)
		var ball := SphereShape3D.new()
		ball.radius = 0.5
		bush["shapes"] = [[ball, Vector3(0, 0.34, 0)]]
		bush["contact"] = 0.5
		bush["seen"] = 110.0
		_bushes.append(bush)
	for i in 6:
		var at := Vector2(-3.4, -3.0) if i == 0 else _free_spot(5.0, 19.0, 2.4, 0.5)
		if at != Vector2.INF:
			_spawn_prop("berry", "Glowberry Bush", _rng.randi_range(3, 4), _bushes[i % 2], at)
	_rng.state = state


func _spawn_prop(resource: String, title: String, amount: int, variant: Dictionary, at: Vector2) -> void:
	var body := make_prop(resource, title, amount, variant, _rng)
	body.position = Vector3(at.x, ground_height(at.x, at.y) - 0.05, at.y)
	add_child(body)
	_taken.append(at)
	_stamp_contact(at, variant["contact"])
	land.stamp(at, variant["contact"])


## A tree, boulder or crystal that can be gathered. The caller gives it a place. With `exact` it is just as large as
## `scaled` says, for what was drawn in a group before.
func make_prop(resource: String, title: String, amount: int, variant: Dictionary, rng: RandomNumberGenerator, scaled := 1.0, exact := false) -> StaticBody3D:
	var made := [resource, title, amount, variant, hash(rng.state)] # does not change what comes next
	var body: StaticBody3D = BerryBush.new() if variant.has("berries") else StaticBody3D.new()
	body.collision_layer = 1
	body.rotation.y = rng.randf() * TAU
	body.add_to_group("harvestable")
	body.set_meta("made", made)
	body.set_meta("resource", resource)
	body.set_meta("amount", amount)
	body.set_meta("display_name", title)
	var stretch := rng.randf_range(0.92, 1.12) * scaled
	var size := Vector3(stretch, stretch * rng.randf_range(0.94, 1.08), stretch)
	if exact:
		size = Vector3.ONE * scaled
	var near := add_mesh(variant["near"], body)
	near.scale = size
	if variant.has("far"):
		near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var far := add_mesh(variant["far"], body, false)
		far.scale = size
		for visual: MeshInstance3D in [near, far]:
			visual.set_meta("plain", visual.mesh)
			visual.add_to_group("two_versions")
		_set_versions(near)
		_set_versions(far)
		var shadow := add_mesh(variant["shadow"], body)
		shadow.scale = size
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if variant.has("berries"):
		body.setup(variant["berries"], size)
	if variant.has("glow"):
		_glow_light(body, variant["glow"], 0.8, 3.6, 1.2)
	for entry in variant["shapes"]:
		add_shape(body, entry[0], entry[1] * scaled)
		body.get_child(-1).scale = Vector3.ONE * scaled
	for visual: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var own := rng.randf() # keeps its look while its island moves
		if Gfx.is_forward(): # OpenGL does not use it, and has room for about 256 of them
			visual.set_instance_shader_parameter("own_seed", own)
	return body


## Which distance shows the near and which the far version of something that can be gathered.
func _set_versions(visual: MeshInstance3D) -> void:
	var change: float = SWITCH * Gfx.instance.reach()
	var is_near := visual.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and visual.get_index() == 0
	var soft: bool = Gfx.instance.melts()
	var overlap := change * 0.1 + 0.5 if soft else 0.0
	visual.mesh = visual.get_meta("plain") if not soft else Props.melting(visual.get_meta("plain"), 0.0 if is_near else change, change if is_near else 1000000.0)
	if is_near:
		visual.visibility_range_end = change + overlap
		visual.visibility_range_end_margin = 1.0
	else:
		visual.visibility_range_begin = maxf(change - overlap, 0.1)
		visual.visibility_range_begin_margin = 1.0


# --- Small plants and pebbles -----------------------------------------------

func _make_small_plants() -> void:
	_small_plants = {
		"sprout": Props.sprout(),
		"flower_pink": Props.flower(Color(1.0, 0.62, 0.80, 0.18), Color(1.0, 0.92, 0.55, 0.8), 5, 0.10),
		"flower_blue": Props.flower(Color(0.62, 0.72, 1.0, 0.30), Color(0.75, 1.0, 1.0, 0.9), 6, 0.075),
		"fern_green": Props.fern(Color(0.10, 0.42, 0.38, 0.0), Color(0.26, 0.66, 0.46, 0.0)),
		"fern_red": Props.fern(Color(0.40, 0.16, 0.46, 0.0), Color(0.80, 0.34, 0.60, 0.0)),
		"mushroom": Props.mushrooms(Color(0.86, 0.34, 0.46), Color(1.0, 0.72, 0.42)),
		"pebbles": Props.pebbles(SEED),
		"reed": Props.reed(),
		"lily": Props.lily(),
	}


func small_plants(biome := "") -> Dictionary:
	if biome == "":
		return _small_plants
	var plants := _small_plants.duplicate()
	plants.merge(Biomes.plants(biome))
	return plants


## A few plants that also grow on the smaller islands.
func plant_meshes() -> Array:
	return ["sprout", "flower_pink", "fern_green", "mushroom", "pebbles"].map(func(kind: String) -> Mesh: return _small_plants[kind])


func scatter(mesh: ArrayMesh, places: Array, parent: Node3D) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = places.size()
	for i in places.size():
		multimesh.set_instance_transform(i, places[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.visibility_range_end = 37.0 # the shader has shrunk everything by then
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return multimesh


# --- Other islands ----------------------------------------------------------

## Shell of a smaller island with the same materials as home.
func small_island(radius: float, rings: int, depth: float, rng_seed: int, height: Callable, spots: Array[Vector3] = []) -> ArrayMesh:
	var rim := small_rim.bind(radius, rng_seed)
	var data := Island.shell(rings, height, rim, depth, 6, rng_seed, 6)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	for i in points.size():
		var y := points[i].y
		var color := small_paint(points[i], normals[i].y, radius, rng_seed)
		color.a = 1.0 if y > 0.0 else lerpf(0.95, 0.4, clampf(-y / depth, 0.0, 1.0))
		if normals[i].y > 0.3:
			for spot in spots: # darker and bare around whatever stands there
				var free := smoothstep(spot.z * 0.7, spot.z * 1.8, Vector2(points[i].x - spot.x, points[i].z - spot.y).length())
				color.a = minf(color.a, lerpf(0.45, 1.0, free))
				color.r = maxf(color.r, 0.7 * (1.0 - free))
		colors[i] = color
	data[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh.surface_set_material(0, Props.material("terrain"))
	return mesh


## Splat weights of a smaller island, as in _paint().
func small_paint(at: Vector3, up: float, radius: float, rng_seed: int) -> Color:
	var wobble := _detail.get_noise_2d(at.x * 1.5 + rng_seed, at.z * 1.5)
	var dirt := smoothstep(0.90, 0.72, up + wobble * 0.15) * smoothstep(-radius * 0.22, -radius * 0.08, at.y)
	var rock := maxf(smoothstep(0.78, 0.55, up + wobble * 0.15) * (1.0 - dirt * 0.6), smoothstep(-radius * 0.10, -radius * 0.22, at.y))
	return Color(dirt, smoothstep(0.05, 0.25, wobble), rock, 1.0)


func small_rim(angle: float, radius: float, rng_seed: int) -> float:
	return radius * (1.0 + _hills.get_noise_2d(cos(angle) * 22.0 + rng_seed * 13.0, sin(angle) * 22.0) * 0.75)


## Waterfall that spills over the rim of a smaller island.
func spill(radius: float, rng_seed: int, height: Callable, angle: float, width: float, length: float) -> ArrayMesh:
	var out := Vector3(cos(angle), 0.0, sin(angle))
	var lip := out * small_rim(angle, radius, rng_seed) * 0.93
	lip.y = height.call(lip.x, lip.z) + 0.03
	return Props.waterfall(lip, out, width, length)


## Height function of a smaller island: bumpy in the middle, rounded at the edge.
func mound(radius: float, rise: float, rng_seed: int) -> Callable:
	return func(x: float, z: float) -> float:
		var edge := sqrt(x * x + z * z) / radius
		var bump := maxf(0.35 + _hills.get_noise_2d(x * 14.0 / radius + rng_seed * 31.0, z * 14.0 / radius) * 1.5, 0.0)
		var lip := clampf((edge - 0.72) / 0.28, 0.0, 1.3)
		return rise * bump * (1.0 - smoothstep(0.45, 0.95, edge)) - radius * 0.07 * lip * lip


## Everything that can stand on an island: name -> [resource, title, variants, least, most]. Without a resource it is
## only there to be looked at and walked on.
func _make_kinds() -> void:
	var big_rocks: Array[Dictionary] = []
	for i in 2:
		var mesh := Props.boulder([1.6, 1.9][i], SEED + 72 + i, 8)
		big_rocks.append({ "near": mesh, "distant": Props.boulder([1.6, 1.9][i], SEED + 72 + i, 5, 1), "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 1.7 })
	var big_crystals: Array[Dictionary] = []
	for i in 2:
		var tint: Color = [Color(0.30, 0.92, 1.0), Color(1.0, 0.42, 0.88)][i]
		var mesh := Props.crystals(1.7, tint, SEED + 70 + i)
		big_crystals.append({ "near": mesh, "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 1.0, "glow": tint })
	var greens: Array[Dictionary] = [
		{ "height": 3.6, "lean": 0.35, "spread": 1.45, "canopy": Color(0.36, 0.62, 0.24), "light": Color(0.72, 0.86, 0.36), "fruit": Color(1.0, 0.78, 0.35) },
		{ "height": 4.3, "lean": -0.4, "spread": 1.6, "canopy": Color(0.24, 0.54, 0.34), "light": Color(0.52, 0.80, 0.44), "fruit": Color(0.55, 1.0, 0.85) },
		{ "height": 3.2, "lean": 0.5, "spread": 1.35, "canopy": Color(0.50, 0.66, 0.20), "light": Color(0.90, 0.90, 0.38), "fruit": Color(1.0, 0.60, 0.40) },
	]
	var pines: Array[Dictionary] = []
	for i in 3:
		var tall: float = [6.4, 8.0, 5.2][i]
		var trunk := CylinderShape3D.new()
		trunk.radius = 0.32
		trunk.height = tall * 0.8
		pines.append({ "near": Props.pine(tall, SEED + 100 + i, 1.0), "far": Props.pine(tall, SEED + 100 + i, 0.4), "shadow": Props.pine(tall, SEED + 100 + i, 0.4, 0.86),
				"distant": Props.pine(tall, SEED + 100 + i, 0.12), "contact": 0.6,
				"mass": Props.mass(Vector3(0, tall * 0.3, 0), [[Vector3(0, tall * 0.17, 0), Vector3(tall * 0.20, tall * 0.45, tall * 0.20)], [Vector3(0, tall * 0.42, 0), Vector3(tall * 0.12, tall * 0.56, tall * 0.12)]], Color(0.05, 0.22, 0.20), Color(0.20, 0.52, 0.38), 0.3, true), "shapes": [[trunk, Vector3(0, tall * 0.4, 0)]] })
	var cliffs: Array[Dictionary] = []
	for i in 4:
		var mesh := Props.cliff(SEED + 110 + i, 8)
		cliffs.append({ "near": mesh, "far": Props.cliff(SEED + 110 + i, 6), "distant": Props.cliff(SEED + 110 + i, 3), "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 1.8 })
	var giants: Array[Dictionary] = []
	for i in 3:
		var trunk := CylinderShape3D.new()
		trunk.radius = 1.5
		trunk.height = 12.0
		var seed_number := SEED + 120 - SEED % 3 + i
		var crown := []
		giants.append({ "near": Props.giant(seed_number, 1.0, 1.0, crown), "far": Props.giant(seed_number, 0.3), "shadow": Props.giant(seed_number, 0.2, 0.88), "distant": Props.giant(seed_number, 0.12),
				"mass": Props.mass(crown[0][0] - Vector3.UP * 2.0, crown, Props.giant_colors(seed_number)[0], Props.giant_colors(seed_number)[1], 1.5),
				"contact": 2.6, "shapes": [[trunk, Vector3(0, 6.0, 0)]] })
	var willows: Array[Dictionary] = []
	for i in 3:
		var trunk := CylinderShape3D.new()
		trunk.radius = 0.4
		trunk.height = 4.0
		var crown := []
		willows.append({ "near": Props.willow(SEED + 130 + i, 1.0, 1.0, crown), "far": Props.willow(SEED + 130 + i, 0.3), "shadow": Props.willow(SEED + 130 + i, 0.25, 0.9), "distant": Props.willow(SEED + 130 + i, 0.1),
				"mass": Props.mass(crown[0][0], crown, Props.willow_colors(SEED + 130 + i)[0].lerp(Props.willow_colors(SEED + 130 + i)[1], 0.38), Props.willow_colors(SEED + 130 + i)[1], 0.45), "contact": 0.8, "shapes": [[trunk, Vector3(0, 2.0, 0)]] })
	var roots: Array[Dictionary] = []
	var needles: Array[Dictionary] = []
	for i in 3:
		var arch := Props.root(SEED + 140 + i, 14)
		roots.append({ "near": arch, "far": Props.root(SEED + 140 + i, 6), "shapes": [[Props.root(SEED + 140 + i, 6).create_trimesh_shape(), Vector3.ZERO]], "contact": 1.0 })
		var spike := Props.needle(SEED + 150 + i, 7)
		needles.append({ "near": spike, "far": Props.needle(SEED + 150 + i, 5), "distant": Props.needle(SEED + 150 + i, 3), "mass": Props.needle(SEED + 150 + i, 3), "shapes": [[Props.needle(SEED + 150 + i, 4).create_trimesh_shape(), Vector3.ZERO]], "contact": 2.2 })
	var storm_crystals: Array[Dictionary] = []
	for i in 2:
		var mesh := Props.crystals(2.7, [Color(0.52, 0.72, 1.0), Color(0.95, 0.92, 0.55)][i], SEED + 160 + i)
		storm_crystals.append({ "near": mesh, "seen": 420.0, "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 1.5, "glow": Color(0.62, 0.78, 1.0) })
	_kinds = {
		"giant": ["wood", "Elder Tree", giants, 9, 13],
		"willow": ["wood", "Mist Willow", willows, 4, 6],
		"root": ["", "", roots, 1, 1],
		"needle": ["", "", needles, 1, 1],
		"storm_crystal": ["crystal", "Storm Crystal", storm_crystals, 6, 9],
		"tree": ["wood", "Bloomwood Tree", trees, 3, 5],
		"green": ["wood", "Broadleaf Tree", _models(greens, SEED + 90), 4, 6],
		"pine": ["wood", "Skypine", pines, 3, 5],
		"bush": ["berry", "Glowberry Bush", _bushes, 3, 4],
		"boulder": ["stone", "Skystone Boulder", _rocks, 2, 4],
		"crystal": ["crystal", "Lumen Crystal", _crystals, 1, 3],
		"big_boulder": ["stone", "Great Skystone", big_rocks, 7, 10],
		"big_crystal": ["crystal", "Great Lumen Crystal", big_crystals, 5, 7],
		"cliff": ["", "", cliffs, 1, 1],
		"footbridge": ["", "", [{ "near": Props.footbridge(SEED), "seen": 260.0, "shapes": [[_deck(), Vector3.ZERO]], "contact": 0.4 }], 1, 1],
	}


## What one walks on: flat, with a slope at both ends.
func _deck() -> ConvexPolygonShape3D:
	var deck := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for x: float in [-1.15, 1.15]:
		points.append_array([Vector3(x, 0.05, -4.3), Vector3(x, 0.05, 4.3), Vector3(x, -0.35, -5.4), Vector3(x, -0.35, 5.4)])
	deck.points = points
	return deck


## The islands of data/islands.json, which the anchor tower can pull home.
func _build_sky_islands() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ISLANDS_PATH))
	if not data is Array:
		push_error("World: cannot read " + ISLANDS_PATH)
		return
	for info: Dictionary in data:
		var island := SkyIsland.new()
		island.setup(info, self, _kinds)
		add_child(island)
		sky_islands.append(island)
	for info in isles:
		var island := SkyIsland.new()
		var kinds := _kinds.duplicate()
		kinds.merge(Biomes.kinds(info["biome"], self))
		island.setup(info, self, kinds)
		add_child(island)
		sky_islands.append(island)


## The island still drifting at this place, or null. Nothing can stand on it yet, as it will move. Those of the outer sky never do.
func drifting_at(at: Vector3) -> SkyIsland:
	for island in sky_islands:
		var local := island.to_local(at)
		if not island.docked and not island.outer and Vector2(local.x, local.z).length() < island.radius * 1.1 + 3.0 and local.y > -40.0 and local.y < 90.0:
			return island
	return null


## Directions from the middle of home to the headlands where islands dock.
func berths() -> Array:
	return land.meta["berths"]


## The berth nearest to a direction.
func berth(angle: float) -> float:
	var best := 0.0
	var least := INF
	for one: float in berths():
		if absf(angle_difference(one, angle)) < least:
			least = absf(angle_difference(one, angle))
			best = one
	return best


## Distance from the middle of home to its shore.
func home_rim(angle: float) -> float:
	return land.rim(angle)


func _build_distant_islands() -> void:
	# [position, radius, depth, hill height, trees, canopy, waterfall]
	var places := [
		[Vector3(-88, 12, -62), 11.0, 16.0, 5.0, 5, PINK, true],
		[Vector3(52, -12, -92), 18.0, 22.0, 9.0, 9, ORANGE, true],
		[Vector3(112, 20, 8), 13.0, 24.0, 4.0, 5, VIOLET, false],
		[Vector3(34, 28, 118), 10.0, 9.0, 3.0, 4, PINK, false],
		[Vector3(-106, -20, 54), 21.0, 26.0, 11.0, 9, ORANGE, true],
		[Vector3(-22, -30, -150), 17.0, 30.0, 6.0, 7, VIOLET, false],
		[Vector3(18, 34, -175), 9.0, 12.0, 6.0, 3, PINK, false],
		[Vector3(84, 6, -48), 5.0, 9.0, 1.6, 2, PINK, false],
	]
	for i in places.size():
		var place: Array = places[i]
		var radius: float = place[1]
		var height := mound(radius, place[3], 11 + i)
		var mesh := small_island(radius, 10, place[2], 11 + i, height)
		var b := MeshBuilder.new()
		for n in place[4]:
			var at := Vector2.from_angle(_rng.randf() * TAU) * radius * sqrt(_rng.randf_range(0.0, 0.55))
			Props.far_tree(b, Vector3(at.x, height.call(at.x, at.y), at.y), _rng.randf_range(3.2, 5.6), place[5], _rng)
		b.add_raw(mesh, Props.material("foliage", "far"))
		if place[6]:
			var angle := atan2(-place[0].z, -place[0].x) + 0.35
			var fall := spill(radius, 11 + i, height, angle, radius * 0.09, place[2] * 1.2)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fall.surface_get_arrays(0))
			mesh.surface_set_material(2, Props.material("prop_waterfall"))
		var node := add_mesh(mesh, self, false)
		var away: Vector3 = place[0] * Vector3(1, 0, 1)
		node.position = place[0] * Vector3(1, 3.0, 1) + away.normalized() * FAR_AWAY
		node.scale = Vector3.ONE * 3.2
		scenery.append([node, radius * 3.2])
