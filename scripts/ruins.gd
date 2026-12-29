extends Node3D
## The ruins of the five story islands, see ruins/sanctum.gd. Also keeps the room around home
## free: islands that still drift move outwards when a ruin would come too close to them.

signal lit(at: Vector3, kind: String)

const PATH := "res://data/ruins.json"
const Sanctum = preload("res://scripts/ruins/sanctum.gd")

var info: Dictionary = {}
var sanctums: Array[Sanctum] = []

var _main: Node
var _homes := {} ## where each island drifts when there is room


func setup(game: Node) -> void:
	_main = game
	info = JSON.parse_string(FileAccess.get_file_as_string(PATH))


func _ready() -> void:
	for island: Node3D in _main.world.sky_islands:
		var id: String = island.info["id"]
		_homes[island] = island.position
		if not info.has(id):
			continue
		var one: Sanctum = load("res://scripts/ruins/%s.gd" % id).new()
		one.setup(_main, island, info[id])
		island.add_child(one)
		one.lit.connect(lit.emit)
		sanctums.append(one)
	make_room(null, Transform3D.IDENTITY, true)
	if _main.anchor:
		_main.anchor.ruins = self
	_main.building.forbidden = func(at: Vector3) -> String:
		return "The ruins of the builders stay as they are" if over(at, 0.6) != null else ""


func of(id: String) -> Sanctum:
	for one in sanctums:
		if one.id == id:
			return one
	return null


func over(at: Vector3, margin := 0.0) -> Sanctum:
	for one in sanctums:
		if one.covers(at, margin):
			return one
	return null


# --- Room for them ----------------------------------------------------------

## The two circles that an island needs at `place`: [middle, radius] of the island and of its ruin.
func circles(island: Node3D, place: Transform3D) -> Array:
	var list := [[Vector2(place.origin.x, place.origin.z), float(island.radius)]]
	var one := of(island.info["id"])
	if one and not one.inland:
		var middle := place * one.position
		list.append([Vector2(middle.x, middle.z), Sanctum.RADIUS + 0.5])
	return list


static func gap(a: Array, b: Array) -> float:
	var least := INF
	for one: Array in a:
		for other: Array in b:
			least = minf(least, one[0].distance_to(other[0]) - one[1] - other[1])
	return least


## Moves drifting islands out of the way of docked ones and of `coming` at its goal.
func make_room(coming: Node3D = null, goal := Transform3D.IDENTITY, at_once := false) -> void:
	var taken := []
	for island: Node3D in _main.world.sky_islands:
		if island.docked:
			taken.append_array(circles(island, island.global_transform))
	if coming:
		taken.append_array(circles(coming, goal))
	var movable := []
	for island: Node3D in _main.world.sky_islands:
		if not island.docked and island != coming:
			movable.append([island, float(island.radius)])
			taken.append_array(circles(island, island.global_transform).slice(1)) # its ruin
	movable.append_array(_main.world.scenery)
	for entry: Array in movable:
		var island: Node3D = entry[0]
		if not _homes.has(island):
			_homes[island] = island.position
		var home: Vector3 = _homes[island]
		var others := taken
		if island is AnimatableBody3D: # not away from its own ruin
			var own: Vector3 = of(island.info["id"]).global_position if of(island.info["id"]) and not of(island.info["id"]).inland else Vector3.INF
			others = taken.filter(func(c: Array) -> bool: return c[0].distance_to(Vector2(own.x, own.z)) > 1.0)
		var out := Vector3(home.x, 0, home.z).normalized()
		var to := home
		for i in 60:
			if gap([[Vector2(to.x, to.z), entry[1] + 2.0]], others) > 0.0:
				break
			to += out * 8.0
		if to.is_equal_approx(island.position):
			continue
		if at_once:
			island.position = to
		else:
			create_tween().tween_property(island, "position", to, 9.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	var data := {}
	for one in sanctums:
		data[one.id] = one.save_data()
	return data


func load_data(data: Dictionary) -> void:
	for one in sanctums:
		one.load_data(data[one.id] if data.get(one.id) is Dictionary else {})
	make_room(null, Transform3D.IDENTITY, true)
	_main.resonance.check()
