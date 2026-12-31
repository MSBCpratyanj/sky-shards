extends Node3D
## Finding and surveying islands. An island is sighted by looking at it and visited by standing on it.
## Each has a few marker stones of the builders; coming close reads one, and all of them together are
## the survey. The stones ride on their island. Which were read is kept by number.

signal read(at: Vector3) ## a marker stone was read
signal sighted(id: String)

const Props = preload("res://scripts/world/world_props.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Save = preload("res://scripts/saves/save_game.gd")

const STONES := 6
const NEAR := 2.4 ## metres at which a stone is read
const SIGHT := 480.0 ## to its shore
const FAR_SIGHT := 950.0 ## the same for the isles of the outer sky
const LOOK := 0.965 ## how straight one has to look at an island to sight it
const RECORDS := { "home": ["home_1", "home_2"], "grove": ["grove_4"], "quarry": ["quarry_4"], "marsh": ["marsh_4"], "hollow": ["hollow_4"], "storm": ["storm_4"] }
const STAGES := ["Undiscovered", "Discovered", "Surveyed", "Explored", "Restored", "Connected", "Resonant"]

var ruins: Node ## their land belongs to their island
var here := "home" ## the island under the player, "" in the air
var stones := {} ## island id -> Array of nodes, null where one was read

var _player: CharacterBody3D
var _world: Node3D
var _progress: Node
var _wait := 0.0
var _mesh: ArrayMesh


func setup(player: CharacterBody3D, world: Node3D, progress: Node) -> void:
	_player = player
	_world = world
	_progress = progress


func _ready() -> void:
	_mesh = _stone_mesh()
	for id in places():
		_place_stones(id)


func places() -> Array[String]:
	var list: Array[String] = ["home"]
	for island in _world.sky_islands:
		list.append(island.info["id"])
	return list


## The node that carries an island; the world itself for home.
func island(id: String) -> Node3D:
	for one: Node3D in _world.sky_islands:
		if one.info["id"] == id:
			return one
	return _world


func title(id: String) -> String:
	return "Home" if id == "home" else String(island(id).title)


# --- Stones -----------------------------------------------------------------

func _place_stones(id: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("survey " + id)
	var list := []
	var taken: Array[Vector3] = []
	for i in STONES:
		var at := _spot(id, rng, taken)
		taken.append(at)
		list.append(_add_stone(id, at, rng.randf() * TAU))
	stones[id] = list


func _spot(id: String, rng: RandomNumberGenerator, taken: Array[Vector3]) -> Vector3:
	var best := Vector3.ZERO
	var most := -1.0
	for attempt in 12: # the one that is furthest from the others
		var at: Vector3 = _world.open_spot(rng) if id == "home" else island(id).open_spot(rng, 0.7)
		var gap := 100.0
		for other in taken:
			gap = minf(gap, other.distance_to(at))
		if gap > most:
			most = gap
			best = at
	return best


func _add_stone(id: String, at: Vector3, turn: float) -> Node3D:
	var node := MeshInstance3D.new()
	node.mesh = _mesh
	node.position = at
	node.rotation.y = turn
	node.visibility_range_end = 70.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	island(id).add_child(node)
	return node


## A knee-high post with a glowing band and a small crystal. It has no collision, so it is never in
## the way of a building.
static func _stone_mesh() -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = 31
	noise.frequency = 1.0
	var b := MeshBuilder.new()
	Props._carve(b, [[-0.3, 0.30, 0, 0], [0.04, 0.28, 0, 0], [0.10, 0.22, 0, 0], [0.42, 0.17, 0, 0], [0.44, 0.16, 1, 0], [0.62, 0.155, 1, 1], [0.64, 0.18, 0, 0], [0.72, 0.17, 0, 0], [0.74, 0.0, 0, 0]], noise, 6, 0.0, 0.05)
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, Props.material("prop_stone", "carved"))
	var gem := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var color := Color(0.35, 1.0, 0.95)
	Props._crystal(gem, Vector3(0, 0.98, 0), Vector3.UP, 0.22, 0.075, color, rng)
	Props._crystal(gem, Vector3(0, 1.0, 0), Vector3.DOWN, 0.16, 0.07, color, rng)
	gem.add_raw(mesh, Props.material("prop_crystal"))
	return mesh


func found(id: String) -> int:
	return stones[id].count(null)


func _read(id: String, index: int) -> void:
	var node: Node3D = stones[id][index]
	stones[id][index] = null
	var at := node.global_position + Vector3.UP * 0.9
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector3.ONE * 0.01, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(node.queue_free)
	var count := found(id)
	_progress.reach("survey " + id, _percent(count))
	_progress.learn_once("stone %s %d" % [id, index], 3)
	var list: Array = RECORDS.get(id, [])
	for i in list.size(): # spread over the stones, the last one with the last
		if count == ceili(STONES * (i + 1.0) / list.size()):
			_progress.find_record(list[i])
	_progress.message.emit("Survey of %s: %d of %d" % [title(id), count, STONES])
	read.emit(at)


static func _percent(count: int) -> float:
	return ceilf(100.0 * count / STONES)


# --- Looking and walking ----------------------------------------------------

func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	var at := _player.global_position
	here = place_at(at)
	if here != "" and here != "home":
		_sight(here)
		if _progress.mark("visited " + here):
			_progress.learn_once("visit " + here, 5, "first steps on %s" % title(here))
	var camera: Camera3D = _player.get_camera()
	if camera:
		for one: Node3D in _world.sky_islands:
			var way := one.global_position - camera.global_position
			if way.length() - one.radius < (FAR_SIGHT if one.outer else SIGHT) and way.normalized().dot(-camera.global_basis.z) > LOOK:
				_sight(one.info["id"])
	if here != "":
		var reach: float = NEAR * (1.0 + _progress.bonus("survey"))
		for i in stones[here].size():
			var stone: Node3D = stones[here][i]
			if stone != null and stone.global_position.distance_to(at) < reach:
				_read(here, i)


func place_at(at: Vector3) -> String:
	if ruins and ruins.over(at):
		return ruins.over(at).id
	for one: Node3D in _world.sky_islands:
		var local := one.to_local(at)
		if Vector2(local.x, local.z).length() < one.rim(atan2(local.z, local.x)) + 0.5 and local.y > -float(one.depth) and local.y < 120.0:
			return one.info["id"]
	if Vector2(at.x, at.z).length() < _world.home_rim(atan2(at.z, at.x)) + 0.5 and at.y > -14.0 and at.y < 70.0:
		return "home"
	return ""


func _sight(id: String) -> void:
	if _progress.mark("discovered " + id):
		_progress.note("isles discovered" if id != "home" and island(id).outer else "islands discovered")
		_progress.learn_once("sight " + id, 3)
		_progress.message.emit("Discovered: %s" % title(id))
		sighted.emit(id)


## How far an island has come: an index into STAGES. Later stages may be reached in any order.
func stage(id: String) -> int:
	var result := 0
	for entry: Array in [[1, "discovered ", 1.0], [2, "survey ", 34.0], [3, "puzzle ", 1.0], [4, "restored ", 1.0], [5, "connected ", 1.0], [6, "resonant ", 1.0]]:
		if _progress.fact(entry[1] + id) >= entry[2]:
			result = entry[0]
	return result


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	var data := {}
	for id: String in stones:
		var list := []
		for i in stones[id].size():
			if stones[id][i] == null:
				list.append(i)
		data[id] = list
	return data


func load_data(data: Dictionary) -> void:
	for id: String in stones:
		for value: Variant in Save.list(data.get(id)):
			var i := int(Save.number(value, -1))
			if i >= 0 and i < stones[id].size() and stones[id][i] != null:
				stones[id][i].queue_free()
				stones[id][i] = null
