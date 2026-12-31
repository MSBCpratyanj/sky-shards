extends Node3D
## What was lost in a fall or a knock-out lies in a small bag under a beam of light until it is picked up. A bag is only
## ever put where one can walk to it: not on islands that still drift or on a wreck, but at the shore of home instead.

const Save = preload("res://scripts/saves/save_game.gd")
const Cooking = preload("res://scripts/survival/cooking.gd")
const Builder = preload("res://scripts/building/part_builder.gd")

const NEAR := 50.0 ## the ground under a bag is only looked at from here; further away it may not be solid now
const LOOK := 1.5 ## seconds between two looks at the ground
const LOWEST := -24.0 ## the player falls off the world a little below

static var _satchel: ArrayMesh
static var _light: CylinderMesh

var bags: Array[Dictionary] = [] ## { at, things, node }, the oldest first

var _survival: Node3D
var _main: Node
var _wait := 0.0


func setup(survival: Node3D) -> void:
	name = "Bags"
	_survival = survival
	_main = survival.main


# --- Leaving one ------------------------------------------------------------

## Leaves a bag where the player is, or for a fall at the last safe place. Returns where it is, for a message.
func leave(things: Dictionary, fell: bool) -> String:
	var player: Node3D = _main.player
	if _survival.shelter.is_finite():
		put(_survival.shelter, things)
		return "at the entrance"
	var at := Vector3.INF if fell else _reachable(player.global_position)
	var where := "where you were"
	if not at.is_finite():
		at = _reachable(player.safe_place())
		where = "at the edge" if fell else "close to where you were"
	if not at.is_finite():
		at = _shore(player.safe_place())
		where = "at the shore of home"
	put(at, things)
	return where


func put(at: Vector3, things: Dictionary) -> void:
	var rule: Dictionary = _survival.rules["bags"]
	for bag in bags:
		if bag["at"].distance_to(at) < float(rule["join"]):
			_add(bag["things"], things)
			return
	var bag := { "at": at, "things": things.duplicate(), "node": null }
	bags.append(bag)
	while bags.size() > int(rule["most"]):
		var oldest: Dictionary = bags.pop_front()
		_add(bag["things"], oldest["things"])
		oldest["node"].queue_free()
	bag["node"] = _make(bag)
	_mark()


static func _add(to: Dictionary, more: Dictionary) -> void:
	for id: String in more:
		to[id] = int(to.get(id, 0)) + int(more[id])


## The place on the ground below, if one can walk there; else INF.
func _reachable(at: Vector3) -> Vector3:
	for away: float in [0.0, 0.7, 1.4]:
		for i in (8 if away > 0.0 else 1):
			var spot := _ground(at + Vector3(cos(i * PI * 0.25), 0, sin(i * PI * 0.25)) * away)
			if spot.is_finite():
				return spot
	return Vector3.INF


func _ground(at: Vector3) -> Vector3:
	var hit := _below(at + Vector3.UP * 1.0, 45.0)
	if hit.is_empty() or hit["position"].y < LOWEST or hit["normal"].y < 0.55:
		return Vector3.INF
	var spot: Vector3 = hit["position"]
	if _main.world.drifting_at(spot) != null or _main.world.lava_level(spot) > spot.y or _main.wrecks and _main.wrecks.holds(spot):
		return Vector3.INF
	return _on_water(spot)


## In a lake it floats.
func _on_water(spot: Vector3) -> Vector3:
	return Vector3(spot.x, maxf(spot.y, _main.world.water_level(spot)), spot.z)


## What is solid below and does not walk away.
func _below(from: Vector3, reach: float) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * reach, 1)
	var skip: Array[RID] = [_main.player.get_rid()]
	for bag in bags:
		if bag["node"]:
			skip.append(bag["node"].get_rid())
	for i in 8:
		ray.exclude = skip
		var hit := _main.world.get_world_3d().direct_space_state.intersect_ray(ray) as Dictionary
		if hit.is_empty() or not (hit["collider"] is CharacterBody3D or hit["collider"] is AnimatableBody3D and not hit["collider"] in _main.world.sky_islands):
			return hit
		skip.append(hit["rid"])
	return {}


## A place at the shore of home, on the side of `from`: at a headland, as one can walk to all of them.
func _shore(from: Vector3) -> Vector3:
	var turn: float = _main.world.berth(atan2(from.z, from.x))
	var out := Vector3(cos(turn), 0, sin(turn))
	var rim: float = _main.world.home_rim(turn)
	for i in 12:
		var at := out * (rim - 5.0 - i * 1.5)
		at.y = _main.world.ground_height(at.x, at.z) + 0.5
		var hit := _below(at + Vector3.UP * 1.5, 4.0)
		if not hit.is_empty() and hit["normal"].y > 0.8 and _main.world.water_level(hit["position"]) < hit["position"].y:
			return hit["position"]
	return _main.world.get_spawn_point() + Vector3(2, 0, 2)


# --- Finding it again -------------------------------------------------------

func tick(seconds: float) -> void:
	if bags.is_empty():
		return
	var rule: Dictionary = _survival.rules["bags"]
	var player: Node3D = _main.player
	var reach := float(rule["reach"] if player.mount == null else rule["reach_riding"])
	_wait -= seconds
	var look := _wait <= 0.0
	if look:
		_wait = LOOK
	for bag in bags.duplicate():
		var away: Vector3 = player.global_position - bag["at"]
		if Vector2(away.x, away.z).length() < reach and absf(away.y) < 2.2:
			take(bag)
		elif look and away.length() < NEAR:
			_stay_on_ground(bag)


func take(bag: Dictionary) -> void:
	if not bag in bags:
		return
	bags.erase(bag)
	var texts := PackedStringArray()
	for id: String in bag["things"]:
		_main.building.inventory[id] = _main.building.count(id) + int(bag["things"][id])
		if texts.size() < 3:
			texts.append("%d %s" % [bag["things"][id], _main.building.item(id)["name"].to_lower()])
	_main.building.inventory_changed.emit()
	var more: int = bag["things"].size() - texts.size()
	_main.building.message.emit("Your bag: " + ", ".join(texts) + (" and more" if more > 0 else ""))
	if _main.effects:
		_main.effects.gather(bag["at"] + Vector3.UP * 0.3, "crystal")
	bag["node"].queue_free()
	_mark()


## Something was built or taken away here, or the ground has gone.
func _stay_on_ground(bag: Dictionary) -> void:
	var at: Vector3 = bag["at"]
	var hit := _below(at + Vector3.UP * 0.6, 1.2)
	if not hit.is_empty() or absf(_main.world.water_level(at + Vector3.DOWN * 0.2) - at.y) < 0.3:
		return
	var better := _reachable(at)
	bag["at"] = better if better.is_finite() else _shore(at)
	bag["node"].global_position = bag["at"]
	_mark()


func _mark() -> void:
	for i in int(_survival.rules["bags"]["most"]):
		if i < bags.size():
			_main.atlas.mark("bag_%d" % (i + 1), bags[i]["at"], "bag", "Your bag")
		else:
			_main.atlas.unmark("bag_%d" % (i + 1))


# --- Its look ---------------------------------------------------------------

func _make(bag: Dictionary) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Bag"
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.62, 0.5, 0.42)
	shape.position.y = 0.25
	body.add_child(shape)
	var model := MeshInstance3D.new()
	model.mesh = _bag_mesh()
	body.add_child(model)
	var beam := MeshInstance3D.new()
	beam.mesh = _beam_mesh(float(_survival.rules["bags"]["beam"]))
	beam.position.y = beam.mesh.height * 0.5 + 0.5
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	body.add_child(beam)
	_main.building.make_usable(body, func() -> String: return "Pick up your bag", take.bind(bag))
	add_child(body)
	body.global_position = bag["at"]
	body.rotation.y = 0.6
	return body


static func _beam_mesh(high: float) -> CylinderMesh:
	if _light == null:
		_light = CylinderMesh.new()
		_light.top_radius = 1.9
		_light.bottom_radius = 0.34
		_light.height = high
		_light.radial_segments = 16
		_light.rings = 1
		_light.cap_top = false
		_light.cap_bottom = false
		var look := ShaderMaterial.new()
		look.shader = preload("res://shaders/effects/bag_light.gdshader")
		_light.material = look
	return _light


## A satchel of orange cloth with a flap, straps, and a rolled blanket on top.
static func _bag_mesh() -> ArrayMesh:
	if _satchel:
		return _satchel
	var b := Builder.new(5)
	b.box("blanket", Vector3(0, 0.19, 0), Vector3(0.54, 0.37, 0.28), 0.075)
	b.box("blanket_blue", Vector3(0, 0.31, 0.022), Vector3(0.565, 0.17, 0.295), 0.06)
	for side: float in [-1.0, 1.0]:
		b.box("blanket", Vector3(0.29 * side, 0.13, 0), Vector3(0.12, 0.20, 0.19), 0.045)
		b.box("wood_beam", Vector3(0.14 * side, 0.24, 0.168), Vector3(0.055, 0.26, 0.022), 0.008)
		b.box("wood_beam", Vector3(0.14 * side, 0.40, 0.03), Vector3(0.055, 0.022, 0.27), 0.008)
		b.box("gold", Vector3(0.14 * side, 0.215, 0.182), Vector3(0.078, 0.066, 0.020), 0.008)
		b.tube("wood_beam", Vector3(0.19 * side - 0.025, 0.475, -0.015), Vector3(0.19 * side + 0.025, 0.475, -0.015), 0.088, 0.088, 14)
	b.tube("linen", Vector3(-0.30, 0.475, -0.015), Vector3(0.30, 0.475, -0.015), 0.078, 0.078, 14)
	_satchel = b.mesh()
	return _satchel


# --- Saving -----------------------------------------------------------------

func save_data() -> Array:
	return bags.map(func(bag: Dictionary) -> Dictionary:
		return { "at": [bag["at"].x, bag["at"].y, bag["at"].z], "things": bag["things"] })


func load_data(rows: Array) -> void:
	for row: Variant in rows:
		var at := Cooking.place_of(row.get("at") if row is Dictionary else null)
		if not at.is_finite() or not row.get("things") is Dictionary:
			continue
		var things := {}
		for id: String in row["things"]:
			var amount := clampi(int(Save.number(row["things"][id], 0.0)), 0, 999999)
			if amount > 0:
				things[id] = amount
		if not things.is_empty():
			put(at if at.length() < 5000.0 else _shore(at), things)
