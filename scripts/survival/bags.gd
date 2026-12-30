extends Node3D
## What was lost in a fall or a knock-out lies in a small bag under a beam of light until it is picked up. A bag is only
## ever put where one can walk to it: not on islands that still drift or on a wreck, but at the shore of home instead.

const Save = preload("res://scripts/save_game.gd")
const Cooking = preload("res://scripts/survival/cooking.gd")
const MeshBuilder = preload("res://scripts/world_mesh.gd")
const Props = preload("res://scripts/world_props.gd")

const NEAR := 50.0 ## the ground under a bag is only looked at from here; further away it may not be solid now
const LOOK := 1.5 ## seconds between two looks at the ground
const LOWEST := -24.0 ## the player falls off the world a little below
const CLOTH := Color(0.86, 0.45, 0.20, 0.0)
const STRAP := Color(0.42, 0.24, 0.13, 0.0)
const CLASP := Color(1.0, 0.80, 0.36, 0.0)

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
	if _main.world.drifting_at(spot) != null or _main.wrecks and _main.wrecks.holds(spot):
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
		if hit.is_empty() or not (hit["collider"] is CharacterBody3D or hit["collider"] is AnimatableBody3D):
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
	beam.position.y = beam.mesh.height * 0.5 + 0.2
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
		_light.top_radius = 0.9
		_light.bottom_radius = 0.38
		_light.height = high
		_light.radial_segments = 16
		_light.rings = 1
		_light.cap_top = false
		_light.cap_bottom = false
		var look := ShaderMaterial.new()
		look.shader = preload("res://shaders/light_pillar.gdshader")
		look.set_shader_parameter("color", Color(1.0, 0.66, 0.26))
		look.set_shader_parameter("strength", 0.8)
		_light.material = look
	return _light


## A round satchel with a flap, a strap and a clasp.
static func _bag_mesh() -> ArrayMesh:
	if _satchel:
		return _satchel
	var b := MeshBuilder.new()
	b.ball(Vector3(0, 0.23, 0), Vector3(0.31, 0.25, 0.20), 10, 16, CLOTH, CLOTH.darkened(0.35))
	b.ball(Vector3(0, 0.315, 0.015), Vector3(0.325, 0.18, 0.215), 8, 16, CLOTH.lightened(0.22), CLOTH.darkened(0.05))
	for side: float in [-1.0, 1.0]:
		b.ball(Vector3(0.29 * side, 0.18, 0), Vector3(0.09, 0.13, 0.12), 7, 10, CLOTH, CLOTH.darkened(0.4))
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 13:
		var turn := PI * i / 12.0
		points.append(Vector3(cos(turn) * 0.27, 0.36 + sin(turn) * 0.24, -0.03))
		radii.append(0.022)
	b.tube(points, radii, 7, STRAP, STRAP)
	for x: float in [-0.13, 0.13]:
		b.tube(PackedVector3Array([Vector3(x, 0.47, 0.06), Vector3(x, 0.40, 0.205), Vector3(x, 0.28, 0.235), Vector3(x, 0.16, 0.20)]), PackedFloat32Array([0.022, 0.024, 0.024, 0.018]), 6, STRAP, STRAP)
		b.ball(Vector3(x, 0.255, 0.245), Vector3(0.036, 0.036, 0.018), 5, 8, CLASP, CLASP.darkened(0.2))
	_satchel = ArrayMesh.new()
	b.add_raw(_satchel, Props.material("feather"))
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
