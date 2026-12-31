extends AnimatableBody3D
## One island from data/islands.json that can be pulled home. It drifts until the anchor docks it (see anchor.gd).
## Its origin is the middle of the island at the height of its shore; everything on it is a child, so moving this node
## moves all of it.
##
## The ground of the large islands comes from a file (land.gd). In their middle lies the island as it was when they were
## small: what grew there keeps its place and its name in the saves. An island without a file is made here completely.
## A large island is only completed when the player comes near or it is docked: `solid` says whether one can stand on it.

signal settled ## one can stand on it now

const Props = preload("res://scripts/world/world_props.gd")
const Grass = preload("res://scripts/world/world_grass.gd")
const Land = preload("res://scripts/world/land.gd")

const CAVE := 4.3 ## room inside a cave, in metres from its middle
const CELLS := 64 ## of the ground map along one side
const WAKE := 210.0 ## metres from the shore at which a large island is completed

const HORIZON := 420.0 ## from here on, the trees of the old middle are not drawn
var info: Dictionary
var title := ""
var radius := 10.0
var depth := 10.0
var docked := false
var outer := false ## lies in the outer sky and can never be pulled home, see outer.gd
var land: Land ## the ground of a large island
var solid := true
var front := NAN ## the side that docks at home, if it is always the same
var shell: ArrayMesh: ## the ground, also shown as the hologram
	get:
		return land.shell() if land else shell

var _world: Node3D
var _height: Callable
var _spots: Array[Vector3] = [] ## x, z and radius of what stands on the island
var _map_size := 0.0
var _map: Image ## the ground map without buildings
var _shown: Image ## the same with the ground under buildings cleared
var _map_texture: ImageTexture
var _grass: Grass
var _plants: Array[Array] = [] ## [MultiMesh, places]


## `kinds` maps a name in "grows" to [resource, title, variants, least, most].
func setup(data: Dictionary, world: Node3D, kinds: Dictionary) -> void:
	info = data
	_world = world
	outer = data.get("outer", false)
	name = String(data["id"]).capitalize()
	title = data["name"]
	radius = data["radius"]
	depth = data["depth"]
	position = Vector3(data["position"][0], data["position"][1], data["position"][2])
	collision_layer = 1
	sync_to_physics = false
	var number := int(data["seed"])
	var rng := RandomNumberGenerator.new()
	rng.seed = number * 7919
	_height = world.mound(radius, float(data["hills"]), number)

	if data.get("cave", false):
		_spots.append(Vector3(0, 0, CAVE + 2.6))
	var grown: Array[Array] = []
	for kind: String in data["grows"]:
		if not kinds.has(kind):
			push_error("Islands: nothing called '%s' can grow on %s" % [kind, title])
			continue
		for i in int(data["grows"][kind]):
			grown.append([kinds[kind], kinds[kind][2][rng.randi() % kinds[kind][2].size()], _free_spot(rng)])
			var at: Vector2 = grown[-1][2]
			_spots.append(Vector3(at.x, at.y, grown[-1][1]["contact"]))
	if Land.exists(data["id"]):
		land = Land.new()
		land.open(data["id"])
		radius = land.radius
		depth = land.depth
		front = PI * 0.5
		solid = false
		for spot in _spots:
			land.stamp(Vector2(spot.x, spot.y), spot.z)
	else:
		shell = world.small_island(radius, 22, depth, number, _height, _spots)
		shell.surface_set_material(0, Props.material("terrain", data["id"])) # its colors show its health
		world.add_mesh(shell, self, false)
		world.add_shape(self, shell.create_trimesh_shape())
	for entry in grown:
		var kind: Array = entry[0]
		var at: Vector2 = entry[2]
		var prop: Node3D = world.make_prop(kind[0], kind[1], rng.randi_range(kind[3], kind[4]), entry[1], rng)
		prop.position = Vector3(at.x, height_at(at.x, at.y) - 0.07, at.y)
		add_child(prop)
		for part: GeometryInstance3D in prop.find_children("*", "GeometryInstance3D", true, false): # small ones are not seen from home
			if part.visibility_range_end == 0.0 and land:
				part.visibility_range_end = HORIZON if entry[1].has("far") else 220.0
	if data.get("cave", false):
		_add_cave(kinds, rng)
	if land:
		add_child(land)
		land.completed.connect(func() -> void:
			solid = true
			settled.emit())
		rotation.y = float(data["turn"]) if outer else front - atan2(position.z, position.x) - PI # the shore that docks looks towards home
		land.begin(self, world, kinds, world.small_plants(data.get("biome", "")), world.is_covered)
		return
	if data.has("waterfall"):
		world.add_mesh(world.spill(radius, number, _height, data["waterfall"], 1.0, depth * 1.25), self, false)
	_scatter_plants(int(data.get("plants", 0)), rng)
	_make_map()


## A dark room of stones with crystals along its wall. Lanternmoths light it up.
func _add_cave(kinds: Dictionary, rng: RandomNumberGenerator) -> void:
	var mesh := Props.cave(CAVE, int(info["seed"]), _height)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.name = "Cave"
	add_child(body)
	_world.add_mesh(mesh, body)
	_world.add_shape(body, mesh.create_trimesh_shape())
	for i in 5:
		var kind: Array = kinds["big_crystal" if i % 2 == 0 else "crystal"]
		var at := Vector2.from_angle(-PI * 0.5 + (i - 2) * 0.72) * (CAVE - 0.9)
		var prop: Node3D = _world.make_prop(kind[0], kind[1], kind[4], kind[2][i % kind[2].size()], rng)
		prop.position = Vector3(at.x, height_at(at.x, at.y) - 0.07, at.y)
		add_child(prop)


func height_at(x: float, z: float) -> float:
	if land:
		return land.height_at(x, z)
	return _height.call(x, z)


## Distance from the middle to the shore, `angle` as on the island itself.
func rim(angle: float) -> float:
	if land:
		return land.rim(angle)
	return _world.small_rim(angle, radius, int(info["seed"]))


## Whether it stays where it is and has ground, so that one can build on it.
func rests() -> bool:
	return docked or outer and solid


## Call once it has arrived: grass grows, and from now on it can be built on.
func dock(at_once := false) -> void:
	docked = true
	if land:
		if at_once:
			land.finish()
		else:
			land.complete()
		return
	_grass = Grass.new()
	_grass.name = "Grass"
	_grass.setup(_map_texture, _map_size, radius + 1.0, info["id"], global_transform)
	add_child(_grass)
	_grass.global_rotation = Vector3.ZERO
	if not at_once:
		_grass.grow()


## Even ground without props for a creature, measured from this island.
func open_spot(rng: RandomNumberGenerator, share := 0.5) -> Vector3:
	if land:
		var ruin: Vector3 = place("ruin")
		var spot := Vector3.ZERO
		for attempt in 12:
			spot = land.open_spot(rng, 12.0, radius * 0.8 * sqrt(share))
			if Vector2(spot.x - ruin.x, spot.z - ruin.z).length() > 26.0:
				break
		return spot
	for attempt in 200:
		var at := Vector2.from_angle(rng.randf() * TAU) * radius * sqrt(rng.randf_range(0.0, share))
		if _free(at.x, at.y) > 0.95 and _normal(at.x, at.y).y > 0.88:
			return Vector3(at.x, height_at(at.x, at.y), at.y)
	return Vector3(0.0, height_at(0.0, 0.0), 0.0)


## Hides plants and grass near a place where `covered(world position, margin)` is true.
func refresh_covers(covered: Callable, around: Vector3, reach := 3.0) -> void:
	const REACH := 3.0
	if land:
		land.refresh_covers(around, reach)
		return
	var local := to_local(around)
	var middle := Vector2i(int((local.x / _map_size + 0.5) * CELLS), int((local.z / _map_size + 0.5) * CELLS))
	var cells := ceili(REACH / _map_size * CELLS) + 1
	for iz in range(maxi(middle.y - cells, 0), mini(middle.y + cells, CELLS - 1) + 1):
		for ix in range(maxi(middle.x - cells, 0), mini(middle.x + cells, CELLS - 1) + 1):
			var color := _map.get_pixel(ix, iz)
			if color.g > 0.0 and covered.call(global_transform * _cell(ix, iz, color.r), 0.3):
				color.g = 0.0
			_shown.set_pixel(ix, iz, color)
	_map_texture.update(_shown)
	for group in _plants:
		var places: Array = group[1]
		for i in places.size():
			var place: Transform3D = places[i]
			if place.origin.distance_to(local) > REACH + 1.5:
				continue
			group[0].set_instance_transform(i, place.scaled_local(Vector3.ONE * 0.001) if covered.call(global_transform * place.origin, 0.15) else place)


## A named place on a large island, from the middle of the island.
func place(title_: String) -> Vector3:
	var at: Variant = land.meta["places"].get(title_) if land else null
	return Vector3(at[0], at[1], at[2]) if at is Array else Vector3.INF


func _physics_process(_delta: float) -> void:
	if solid:
		set_physics_process(false)
		return
	var player: Node3D = _world.get_node_or_null("../Player")
	if player and Vector2(player.global_position.x - position.x, player.global_position.z - position.z).length() < radius + WAKE:
		land.complete()


func _cell(ix: int, iz: int, y := 0.0) -> Vector3:
	return Vector3(((ix + 0.5) / CELLS - 0.5) * _map_size, y, ((iz + 0.5) / CELLS - 0.5) * _map_size)


func _free_spot(rng: RandomNumberGenerator) -> Vector2:
	var best := Vector2.ZERO
	var most := -INF
	for attempt in 40:
		var at := Vector2.from_angle(rng.randf() * TAU) * radius * sqrt(rng.randf_range(0.02, 0.56))
		var room := INF
		for spot in _spots:
			room = minf(room, at.distance_to(Vector2(spot.x, spot.y)) - spot.z)
		if room > most:
			most = room
			best = at
		if room > 2.0:
			break
	return best


## How much of a prop's foot is at this point: 1 = free ground.
func _free(x: float, z: float) -> float:
	var free := 1.0
	for spot in _spots:
		free = minf(free, smoothstep(spot.z * 0.7, spot.z * 1.8, Vector2(x - spot.x, z - spot.y).length()))
	return free


func _normal(x: float, z: float) -> Vector3:
	const STEP := 0.3
	return Vector3(height_at(x - STEP, z) - height_at(x + STEP, z), STEP * 2.0, height_at(x, z - STEP) - height_at(x, z + STEP)).normalized()


## r height, g grass density, b moss: read by grass.gdshader.
func _make_map() -> void:
	_map_size = radius * 2.7
	_map = Image.create_empty(CELLS, CELLS, false, Image.FORMAT_RGBAF)
	for iz in CELLS:
		for ix in CELLS:
			var at := _cell(ix, iz)
			at.y = height_at(at.x, at.z)
			var inside := smoothstep(0.99, 0.93, Vector2(at.x, at.z).length() / rim(atan2(at.z, at.x)))
			var paint: Color = _world.small_paint(at, _normal(at.x, at.z).y, radius, int(info["seed"]))
			_map.set_pixel(ix, iz, Color(at.y, clampf((1.0 - paint.r) * (1.0 - paint.b) * _free(at.x, at.z) * inside, 0.0, 1.0), paint.g))
	_map.convert(Image.FORMAT_RGBAH)
	_shown = _map.duplicate()
	_map_texture = ImageTexture.create_from_image(_map)


func _scatter_plants(count: int, rng: RandomNumberGenerator) -> void:
	var meshes: Array = _world.plant_meshes()
	for kind in meshes.size():
		var places := []
		for attempt in count * 3:
			if places.size() >= count / meshes.size():
				break
			var at := Vector2.from_angle(rng.randf() * TAU) * radius * sqrt(rng.randf_range(0.0, 0.7))
			if _free(at.x, at.y) < 0.6 or _normal(at.x, at.y).y < 0.8:
				continue
			places.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.5)), Vector3(at.x, height_at(at.x, at.y) - 0.01, at.y)))
		if not places.is_empty():
			_plants.append([_world.scatter(meshes[kind], places, self), places])
