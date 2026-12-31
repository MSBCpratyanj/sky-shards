extends Node3D
## Everything that grows or lies on a large island: trees, boulders, crystals, bushes. Only what is near the player is a
## real body that can be gathered; the rest is drawn in groups (MultiMesh) that cost almost nothing.
##
## An item is: { kind, variant, at (Transform3D on the island), size, amount, state }.
##
## For what is much larger than a tree (isles of the outer sky) a variant may also have
##   reach     metres it extends from its foot: it is not left out too early and becomes real from further away
##   full      metres up to which the better model is used, instead of FULL
##   outline   from here on only "mass" is drawn, instead of from MID
##   landmark  true = its "mass" is seen from everywhere
##   shadow    also for things that only stand there: what casts the shadow close by

const Gfx = preload("res://scripts/core/gfx.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Crop = preload("res://scripts/gathering/fruit_crop.gd")

const CELL := 64.0 ## metres along one side of a group
const NEAR := 44.0 ## closer than this an item becomes a body
const LEAVE := 52.0
const PER_STEP := 6 ## bodies made in one step, so that running does not stutter
const FULL := 62.0 ## up to here groups use the better model
const MID := 170.0 ## from here only an outline is left, for what has one ("mass")
const FAR := 420.0
const HORIZON := 900.0
const AWAKE := 12.0 ## seconds that something stays real after somebody asked for it

enum { STANDING, REAL, GONE }

var items: Array[Dictionary] = []

var _world: Node3D
var _land: Node3D
var _groups := {} ## key -> { near, far (MultiMesh), list }
var _cells := {} ## Vector2i -> Array of item numbers
var _bodies := {} ## item number -> body
var _near_sets: Array[MultiMeshInstance3D] = []
var _sets: Array[MultiMeshInstance3D] = [] ## every group in every version
var _afar: Array[MultiMeshInstance3D] = [] ## the whole island at once, for when it is far away
var _is_afar := false
var _wait := 0.0
var _awake := {} ## Vector3 -> seconds left
var _resting: Array[Dictionary] = [] ## picked bushes and fruit trees that are not real now
var _keys := {} ## prop_key -> item number
var _large: Array[int] = [] ## items with "reach"


func setup(world: Node3D, land: Node3D) -> void:
	_world = world
	_land = land
	name = "Field"


## `rows` are x, y, z, turn, size; `kind` is [resource, title, variants, least, most] as in world.gd.
func add(kind: Array, rows: PackedFloat32Array, more := 1.0) -> void:
	for i in range(0, rows.size(), 5):
		var at := Vector3(rows[i], rows[i + 1], rows[i + 2])
		var size := rows[i + 4]
		var luck := absi(hash([roundi(at.x * 10.0), roundi(at.z * 10.0)]))
		var variant: Dictionary = kind[2][luck % kind[2].size()]
		var number := items.size()
		items.append({ "kind": kind, "variant": variant, "at": Transform3D(Basis(Vector3.UP, rows[i + 3]).scaled(Vector3.ONE * size), at), "size": size, "turn": rows[i + 3],
				"amount": maxi(roundi(lerpf(kind[3], kind[4], (luck / 7 % 100) / 99.0) * size * more), 1), "state": STANDING })
		var cell := _cell(at)
		if not _cells.has(cell):
			_cells[cell] = []
		_cells[cell].append(number)
		if variant.has("reach"):
			_large.append(number)


static func _cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))


## Call after the last add().
func build() -> void:
	for cell: Vector2i in _cells:
		for number: int in _cells[cell]:
			var variant: Dictionary = items[number]["variant"]
			var key := [cell, variant["near"]]
			if not _groups.has(key):
				_groups[key] = { "list": [], "variant": variant }
			items[number]["group"] = _groups[key]
			items[number]["place"] = _groups[key]["list"].size()
			_groups[key]["list"].append(number)
	for key: Array in _groups:
		var group: Dictionary = _groups[key]
		var variant: Dictionary = group["variant"]
		var meshes := [variant.get("far", variant["near"]), variant.get("distant", variant.get("far", variant["near"]))]
		var full: float = variant.get("full", FULL)
		var ends := [full, minf(FAR, float(variant.get("seen", FAR)))]
		if variant.has("mass"):
			meshes.append(variant["mass"])
			ends = [full, maxf(variant.get("outline", MID), full + 40.0), HORIZON]
		group["sets"] = []
		var low := Vector3.INF
		var high := -Vector3.INF
		for number: int in group["list"]:
			low = low.min(items[number]["at"].origin)
			high = high.max(items[number]["at"].origin)
		for i in meshes.size():
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.mesh = meshes[i]
			many.instance_count = group["list"].size()
			for n: int in group["list"].size():
				many.set_instance_transform(n, items[group["list"][n]]["at"])
			var node := MultiMeshInstance3D.new()
			node.multimesh = many
			var more: float = variant.get("reach", 0.0)
			node.custom_aabb = AABB(low - Vector3(5 + more, 3, 5 + more), high - low + Vector3(10 + more * 2.0, 20 + more, 10 + more * 2.0)) # the same for both, as they change places by it
			if variant.has("shadow") and variant["near"].get_aabb().size.length() > 17.0: # the giants of the outer sky
				node.custom_aabb = node.custom_aabb.merge(AABB(low, high - low).grow(variant["near"].get_aabb().size.length() * 1.2))
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.set_meta("plain", meshes[i])
			node.set_meta("between", Vector2(0.0 if i == 0 else ends[i - 1], ends[i]))
			node.set_meta("last", i == meshes.size() - 1)
			node.set_meta("half", Vector2(node.custom_aabb.size.x, node.custom_aabb.size.z).length() * 0.5)
			_sets.append(node)
			add_child(node)
			if variant.has("mass"):
				_near_sets.append(node)
			group["sets"].append(many)
	_build_afar()
	Gfx.instance.changed.connect(_apply_quality)
	_apply_quality()


## On high and ultra every tree changes by itself, at its own distance, and melts into its next version. For that the
## groups on both sides of the change have to be there. Otherwise a whole group changes at once.
func _apply_quality() -> void:
	var soft: bool = Gfx.instance.melts()
	var reach: float = Gfx.instance.reach()
	var shadows: bool = Gfx.instance.value("shadows") and float(Gfx.instance.value("shadow_distance")) > NEAR
	for node in _sets:
		var between: Vector2 = node.get_meta("between")
		var last: bool = node.get_meta("last")
		between = Vector2(between.x * reach, between.y * (reach if between.y < 400.0 or reach > 1.0 else 1.0))
		var plain: Mesh = node.get_meta("plain")
		node.multimesh.mesh = plain if not soft else Props.melting(plain, between.x, 1000000.0 if last else between.y)
		var more: float = node.get_meta("half") + 8.0 if soft else 0.0
		node.visibility_range_begin = maxf(between.x - more, 0.0)
		node.visibility_range_end = between.y + (0.0 if last else more)
		# Only what is near has a body, which casts its shadow. Where shadows reach further, the groups do.
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows and between.x == 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## From afar each kind of tree on the island is one group instead of one in every square.
func _build_afar() -> void:
	var lists := {} ## mesh -> item numbers
	var landmarks := {}
	for number in items.size():
		var variant: Dictionary = items[number]["variant"]
		if variant.has("mass"): # nothing else is seen from so far away
			var mesh: Mesh = variant["mass"]
			if not lists.has(mesh):
				lists[mesh] = []
			lists[mesh].append(number)
			if variant.get("landmark", false):
				landmarks[mesh] = true
	for mesh: Mesh in lists:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = lists[mesh].size()
		for n: int in lists[mesh].size():
			var item := items[lists[mesh][n]]
			item["afar"] = [many, n]
			many.set_instance_transform(n, item["at"])
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		node.visibility_range_end = HORIZON + _land.radius if not landmarks.has(mesh) else 0.0
		add_child(node)
		_afar.append(node)


func _look_from(distance: float) -> void:
	var middle: float = MID * Gfx.instance.reach()
	var afar: bool = distance > _land.radius + (middle - 20.0 if _is_afar else middle)
	if afar == _is_afar:
		return
	_is_afar = afar
	for node in _afar:
		node.visible = afar
	for node in _near_sets:
		node.visible = not afar


# --- Questions --------------------------------------------------------------

## Distance to the edge of the nearest thing.
func room(at: Vector2) -> float:
	var best := 99.0
	var middle := _cell(Vector3(at.x, 0, at.y))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for number: int in _cells.get(middle + Vector2i(dx, dz), []):
				var item := items[number]
				if item["state"] != GONE:
					var p: Vector3 = item["at"].origin
					best = minf(best, at.distance_to(Vector2(p.x, p.z)) - float(item["variant"]["contact"]) * item["size"])
	return best


func key_of(number: int) -> String:
	var item := items[number]
	var p: Vector3 = item["at"].origin
	return _world.key_for(get_parent(), item["kind"][0], p)


func find(key: String) -> int:
	if _keys.is_empty():
		for i in items.size():
			_keys[key_of(i)] = i
	return _keys.get(key, -1)


# --- Near and far -----------------------------------------------------------

## Makes the things around a place on this island real for a while, for friends and machines that gather there.
func wake(at: Vector3, reach: float) -> void:
	if at.y > -900.0:
		_awake[at.snappedf(4.0)] = [AWAKE, reach]
		_refresh(at, reach, 40)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.2
	for spot: Vector3 in _awake.keys():
		_awake[spot][0] -= 0.2
		if _awake[spot][0] <= 0.0:
			_awake.erase(spot)
	for item in _resting: # the berries go on ripening while nobody is near
		item["left"] -= 0.2
	_resting = _resting.filter(func(item: Dictionary) -> bool: return float(item.get("left", 0.0)) > 0.0)
	var player: Node3D = _world.get_node_or_null("../Player")
	var at := to_local(player.global_position if player else Vector3.ZERO)
	var camera := get_viewport().get_camera_3d()
	_look_from(to_local(camera.global_position).length() if camera else at.length())
	if _bodies.is_empty() and _awake.is_empty() and Vector2(at.x, at.z).length() > _land.radius + LEAVE:
		return
	for number: int in _bodies.keys():
		var body: Variant = _bodies[number]
		if not is_instance_valid(body) or body.is_queued_for_deletion():
			_bodies.erase(number)
			continue
		var p: Vector3 = items[number]["at"].origin
		if _flat(p, at) > LEAVE + _reach(number) and not _awake.keys().any(func(spot: Vector3) -> bool: return _flat(p, spot) < _awake[spot][1] + 4.0):
			_sleep(number)
	_refresh(at, NEAR, PER_STEP)
	for number in _large:
		if items[number]["state"] == STANDING and _flat(items[number]["at"].origin, at) < NEAR + _reach(number):
			_make_real(number)


func _reach(number: int) -> float:
	return float(items[number]["variant"].get("reach", 0.0)) * items[number]["size"]


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _refresh(at: Vector3, reach: float, most: int) -> void:
	var from := _cell(at - Vector3(reach, 0, reach))
	var to := _cell(at + Vector3(reach, 0, reach))
	for cx in range(from.x, to.x + 1):
		for cz in range(from.y, to.y + 1):
			for number: int in _cells.get(Vector2i(cx, cz), []):
				if items[number]["state"] == STANDING and _flat(items[number]["at"].origin, at) < reach:
					_make_real(number)
					most -= 1
					if most <= 0:
						return


func _make_real(number: int) -> void:
	var item := items[number]
	var kind: Array = item["kind"]
	var rng := RandomNumberGenerator.new()
	rng.seed = number * 7919 + 13
	if kind[0] == "": # only to stand on: it is still drawn with its group
		var block := StaticBody3D.new()
		block.collision_layer = 1
		block.position = item["at"].origin
		block.rotation.y = item["turn"]
		for entry: Array in item["variant"]["shapes"]:
			_world.add_shape(block, entry[0], entry[1] * item["size"])
			block.get_child(-1).scale = Vector3.ONE * item["size"]
		_furnish(block, item)
		add_child(block)
		_bodies[number] = block
		item["state"] = REAL
		return
	var body: Node3D = _world.make_prop(kind[0], kind[1], item["amount"], item["variant"], rng, item["size"], true)
	body.position = item["at"].origin
	body.rotation.y = item["turn"]
	body.set_meta("field", [self, number])
	if Gfx.is_forward() and not item["variant"].has("glow"): # the same shade as before; for an island at its place, see prop_stone.gdshader
		for visual: Node in body.find_children("*", "MeshInstance3D", true, false):
			visual.set_instance_shader_parameter("own_seed", -1.0)
	add_child(body)
	Crop.hang(body, key_of(number))
	_bodies[number] = body
	_show(number, false)
	item["state"] = REAL
	if item.has("left"): # a picked bush or fruit tree
		_resting.erase(item)
		if item["left"] > 0.0 and Crop.of(body):
			Crop.of(body).pick(item["left"])
		item.erase("left")


## What only stands there is drawn with its group, which casts no shadow on medium. The great things of the outer sky do
## (`shadow`), some have a light of their own (`glow`) and some throw up whoever lands on them (`bounce` metres).
func _furnish(block: StaticBody3D, item: Dictionary) -> void:
	var variant: Dictionary = item["variant"]
	if variant.has("shadow") and not float(Gfx.instance.value("shadow_distance")) > NEAR:
		var shade: MeshInstance3D = _world.add_mesh(variant["shadow"], block)
		shade.scale = Vector3.ONE * item["size"]
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if variant.has("glow"):
		_world.glow_light(block, variant, item["size"])
	if variant.has("bounce"):
		block.set_meta("bounce", variant["bounce"])
		block.set_meta("bounced", _squash.bind(item))


## A springy thing gives way and swings back.
func _squash(item: Dictionary) -> void:
	var at: Transform3D = item["at"]
	var move := create_tween()
	for step: Array in [[0.72, 0.06], [1.16, 0.12], [0.94, 0.12], [1.0, 0.12]]:
		move.tween_method(func(high: float) -> void:
				for many: MultiMesh in item["group"]["sets"]:
					many.set_instance_transform(item["place"], at.scaled_local(Vector3(2.0 - sqrt(high) if high < 1.0 else 1.0, high, 2.0 - sqrt(high) if high < 1.0 else 1.0))), item.get("high", 1.0), step[0], step[1])
		item["high"] = step[0]


func _sleep(number: int) -> void:
	var body: Node3D = _bodies[number]
	_bodies.erase(number)
	if Crop.of(body):
		items[number].erase("left")
		if not Crop.of(body).ripe():
			items[number]["left"] = Crop.of(body).left
			_resting.append(items[number])
	body.queue_free()
	items[number]["state"] = STANDING
	_show(number, true)


func _show(number: int, on: bool) -> void:
	var item := items[number]
	for many: MultiMesh in item["group"]["sets"]:
		many.set_instance_transform(item["place"], item["at"] if on else item["at"].scaled_local(Vector3.ONE * 0.0001))
	if item.has("afar"):
		item["afar"][0].set_instance_transform(item["afar"][1], item["at"] if on else item["at"].scaled_local(Vector3.ONE * 0.0001))


## It was gathered, or something was built where it stands.
func take_out(number: int) -> void:
	if items[number]["state"] == REAL and is_instance_valid(_bodies.get(number)) and _bodies[number].is_in_group("harvestable"):
		_bodies[number].queue_free()
	_bodies.erase(number)
	items[number]["state"] = GONE
	_show(number, false)


func put_back(number: int) -> void:
	items[number]["state"] = STANDING
	items[number].erase("left")
	_show(number, true)


## `gathered` holds the keys of what is gone; `stumps` gets what is needed to let it grow again.
func load_data(gathered: Dictionary, bushes: Dictionary, stumps: Dictionary) -> void:
	for key: String in gathered:
		var number := find(key)
		if number >= 0 and items[number]["state"] != GONE:
			take_out(number)
			stumps[key] = { "parent": self, "at": items[number]["at"].origin, "field": number }
	for key: Variant in bushes:
		var number := find(str(key))
		if number >= 0 and items[number]["state"] == STANDING:
			items[number]["left"] = float(bushes[key]) if bushes[key] is float or bushes[key] is int else 0.0
			_resting.append(items[number])


## Bushes and fruit trees that were picked: key -> seconds left.
func growing() -> Dictionary:
	var list := {}
	for i in items.size():
		if items[i]["state"] == REAL and is_instance_valid(_bodies.get(i)) and Crop.of(_bodies[i]) and not Crop.of(_bodies[i]).ripe():
			list[key_of(i)] = Crop.of(_bodies[i]).left
		elif items[i]["state"] == STANDING and items[i].has("left"):
			list[key_of(i)] = items[i]["left"]
	return list
