extends Node3D
## What a beaten creature leaves: small things that jump out, lie there glowing and fly to the player who comes near.
##
## Nothing is ever lost. What a friend has earned, or what falls while the player rides, comes by itself after a moment;
## everything else after a while. A thing counts as carried when it arrives; what is still on the way is saved as well,
## and is in the inventory after loading.

signal collected(id: String, amount: int, at: Vector3)

const Save = preload("res://scripts/saves/save_game.gd")
const Models = preload("res://scripts/weapons/weapon_models.gd")

const POOL := 48
const PIECES := 4 ## of one kind that lie there; more is shared among them
const NEAR := 3.0 ## metres at which a thing flies to the player
const PATIENCE := 26.0 ## seconds until it comes by itself
const SOON := 1.5 ## the same when a friend has earned it, or the player rides
const HOP := 0.55 ## seconds that it flies through the air at first
const COLORS := { "wood": "ffb070", "stone": "c9bfff", "crystal": "6ff0ff", "fiber": "b8f07a", "hide": "ffc08a", "chitin": "b79bff", "meat": "ff9a8a", "honey": "ffd04a", "seedling": "8df0a0",
	"sandmaw_fang": "ffc870", "rimehorn_tine": "9fe0ff", "cinderjaw_core": "ff8a3a", "matron_gill": "ffc890", "reef_pearl": "b8fff0", "prism_heart": "c9c4ff",
		"marrowstone": "ffb75a", "prism_salt": "ffc4ee", "resin": "ffae35", "sunglass": "ffc24a", "rime": "b4e4ff", "emberstone": "ff6a3a",
		"glowcap": "5ff0dc", "pearl": "ffe6f2", "silkpetal": "ff9ccb" }

enum Do { WAIT, HOP, LIE, FLY }

var _player: CharacterBody3D
var _building: Node3D
var _things: Array[Dictionary] = [] # { id, amount, state, time, ... , node }
var _free: Array[MeshInstance3D] = []
var _looks := {} # id -> material of the light behind it
var _rng := RandomNumberGenerator.new()
var _time := 0.0


func setup(player: CharacterBody3D, building: Node3D) -> void:
	_player = player
	_building = building


func _ready() -> void:
	_rng.randomize()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.95
	for i in POOL:
		var node := MeshInstance3D.new()
		node.top_level = true
		node.visible = false
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var halo := MeshInstance3D.new()
		halo.mesh = quad
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(halo)
		add_child(node)
		_free.append(node)


# --- What a creature leaves --------------------------------------------------

## One roll of a table { thing: [least, most] } or { thing: [least, most, chance] }. Things with a chance are the rare ones.
static func roll(table: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var found := {}
	for thing: String in table:
		var row: Array = table[thing]
		if row.size() > 2 and rng.randf() >= float(row[2]):
			continue
		var amount := rng.randi_range(int(row[0]), int(row[1]))
		if amount > 0:
			found[thing] = amount
	return found


static func rare(table: Dictionary, thing: String) -> bool:
	return table.has(thing) and table[thing].size() > 2


## Drops things where `from` is after `wait` seconds. `soon`: they come to the player by themselves right away.
func drop(things: Dictionary, from: Node3D, wait: float, soon := false) -> void:
	for id: String in things:
		var left := int(things[id])
		var pieces := mini(left, PIECES)
		for i in pieces:
			var share := ceili(float(left) / (pieces - i))
			left -= share
			_things.append({ "id": id, "amount": share, "state": Do.WAIT, "time": wait + 0.05 * i, "from": from, "at": from.global_position, "soon": soon, "node": null })


## How much of a thing has not arrived yet; without a name everything together.
func waiting(id := "") -> int:
	var sum := 0
	for thing in _things:
		if id == "" or thing["id"] == id:
			sum += int(thing["amount"])
	return sum


## Everything into the inventory at once.
func collect_all() -> void:
	for thing in _things.duplicate():
		_arrive(thing)


# --- Friends who carry things ------------------------------------------------

## What lies on the ground around a place, see creatures/jobs.gd. Whoever wants a thing keeps its "time" up until he is there.
func lying(at: Vector3, reach: float) -> Array[Dictionary]:
	return _things.filter(func(thing: Dictionary) -> bool: return thing["state"] == Do.LIE and (thing["to"] as Vector3).distance_to(at) < reach)


## Somebody picked it up. `left` of it did not fit and stays.
func taken(thing: Dictionary, left := 0) -> void:
	if left > 0 or not thing in _things:
		thing["amount"] = left
		return
	_things.erase(thing)
	thing["node"].visible = false
	_free.append(thing["node"])
	collected.emit(thing["id"], int(thing["amount"]), thing["to"])


# --- Every frame -------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if _things.is_empty():
		return
	var chest := _player.global_position + Vector3.UP * 1.0
	for thing in _things.duplicate():
		thing["time"] -= delta
		var node: MeshInstance3D = thing["node"]
		match thing["state"]:
			Do.WAIT:
				if is_instance_valid(thing["from"]) and thing["from"].is_inside_tree():
					thing["at"] = thing["from"].global_position + Vector3.UP * 0.4
				if thing["time"] <= 0.0:
					_jump_out(thing)
			Do.HOP:
				var t := clampf(1.0 - thing["time"] / HOP, 0.0, 1.0)
				node.global_position = (thing["at"] as Vector3).lerp(thing["to"], t) + Vector3.UP * sin(t * PI) * 0.9
				node.scale = Vector3.ONE * lerpf(0.3, 1.0, minf(t * 2.0, 1.0))
				if t >= 1.0:
					thing["state"] = Do.LIE
					thing["time"] = SOON * _rng.randf_range(0.8, 1.2) if thing["soon"] or _player.mount != null else PATIENCE + _rng.randf_range(0.0, 1.5)
			Do.LIE:
				node.global_position = thing["to"] + Vector3.UP * sin(_time * 2.2 + thing["turn"]) * 0.06
				node.rotation.y = thing["turn"] + _time * 1.1
				if thing["time"] <= 0.0 or _player.health > 0.0 and node.global_position.distance_to(chest) < NEAR + (2.5 if _player.mount != null else 0.0):
					thing["state"] = Do.FLY
					thing["time"] = 1.6 # so long at most, then it is there
					thing["speed"] = 2.0
			Do.FLY:
				thing["speed"] = minf(thing["speed"] + delta * 34.0, 60.0)
				var way := chest - node.global_position
				node.scale = Vector3.ONE * clampf(way.length() * 0.7, 0.25, 1.0)
				node.rotation.y += delta * 9.0
				if way.length() < maxf(0.45, thing["speed"] * delta) or thing["time"] <= 0.0:
					_arrive(thing)
				else:
					node.global_position += way.normalized() * thing["speed"] * delta


func _jump_out(thing: Dictionary) -> void:
	if _free.is_empty() or not thing["at"].is_finite():
		_arrive(thing)
		return
	var node: MeshInstance3D = _free.pop_back()
	var id: String = thing["id"]
	node.mesh = Models.piece(id)
	(node.get_child(0) as MeshInstance3D).material_override = _look(id)
	var turn := _rng.randf() * TAU
	var to: Vector3 = thing["at"] + Vector3(cos(turn), 0, sin(turn)) * _rng.randf_range(0.5, 1.35)
	var space := get_world_3d().direct_space_state
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(thing["at"], to, 1, [_player.get_rid()]))
	if not wall.is_empty():
		to = thing["at"]
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3.UP * 0.8, to + Vector3.DOWN * 6.0, 1, [_player.get_rid()]))
	if not ground.is_empty(): # else it floats in the air
		to = ground["position"] + Vector3.UP * 0.38
	thing.merge({ "state": Do.HOP, "time": HOP, "to": to, "node": node, "turn": turn }, true)
	node.global_position = thing["at"]
	node.rotation = Vector3(0, turn, 0)
	node.scale = Vector3.ONE * 0.3
	node.visible = true


func _look(id: String) -> ShaderMaterial:
	if not _looks.has(id):
		var look := ShaderMaterial.new()
		look.shader = load("res://shaders/effects/fx_halo.gdshader")
		look.set_shader_parameter("color", Color.html(COLORS.get(id, "ffd9a0")))
		_looks[id] = look
	return _looks[id]


func _arrive(thing: Dictionary) -> void:
	_things.erase(thing)
	var node: MeshInstance3D = thing["node"]
	var at: Vector3 = thing["at"]
	if node:
		at = node.global_position
		node.visible = false
		_free.append(node)
	_building.inventory[thing["id"]] = int(_building.inventory.get(thing["id"], 0)) + int(thing["amount"])
	_building.inventory_changed.emit()
	collected.emit(thing["id"], int(thing["amount"]), at)


# --- Saving ------------------------------------------------------------------

## What has not arrived yet: { id: amount }.
func save_data() -> Dictionary:
	var rest := {}
	for thing in _things:
		rest[thing["id"]] = int(rest.get(thing["id"], 0)) + int(thing["amount"])
	return rest


## It is simply there after loading. What lies around now belongs to the home that is left.
func load_data(data: Variant) -> void:
	for thing in _things:
		if thing["node"]:
			thing["node"].visible = false
			_free.append(thing["node"])
	_things.clear()
	if not data is Dictionary:
		return
	var any := false
	for id: Variant in data:
		var amount := clampi(int(Save.number(data[id], 0)), 0, 9999)
		if id is String and amount > 0 and _building.items.has(id):
			_building.inventory[id] = int(_building.inventory.get(id, 0)) + amount
			any = true
	if any:
		_building.inventory_changed.emit()
