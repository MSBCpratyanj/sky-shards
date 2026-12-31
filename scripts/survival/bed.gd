extends Node3D
## The bed: a place to sleep through the night, and where the player comes to after a fall or a knock-out. It is known by
## its part and not by a fixed place, so it still fits when something was built around it.

const Save = preload("res://scripts/saves/save_game.gd")
const Cooking = preload("res://scripts/survival/cooking.gd")

const PAGE := "Sleep"
const MARK := "bed"
const SPOTS := [Vector3(1.05, 0, 0.3), Vector3(-1.05, 0, 0.3), Vector3(1.05, 0, -0.5), Vector3(-1.05, 0, -0.5), Vector3(0, 0, 1.65), Vector3(0, 0, -1.65)]
const CHUNK := 10.0 ## seconds of the night at a time

var chosen: Node3D ## the bed to wake up at

var _survival: Node3D
var _main: Node


func setup(survival: Node3D) -> void:
	name = "Bed"
	_survival = survival
	_main = survival.main
	_main.building.built.connect(func(_id: String, body: Node3D) -> void: _enter(body))
	_main.building.unbuilt.connect(func(id: String) -> void:
		if _main.building.definition(id).has("sleeps"):
			_look.call_deferred())


func _enter(body: Node3D) -> void:
	if _main.building.definition(body.get_meta("part")).has("sleeps") and not body.has_meta("use"):
		_main.building.make_usable(body, _text.bind(body), use.bind(body))


func night() -> bool:
	var hour: float = _main.atmosphere.time_of_day
	return hour >= float(_survival.rules["sleep"]["dusk"]) or hour < float(_survival.rules["sleep"]["dawn"])


func _text(body: Node3D) -> String:
	if night():
		return "Sleep until morning"
	return "Rest here" if chosen != body else "!You will wake up here"


func use(body: Node3D) -> void:
	if not night():
		choose(body)
		_main.building.message.emit("You will wake up here from now on")
		return
	var reason := problem()
	if reason != "":
		_main.building.message.emit(reason)
		return
	choose(body)
	_main.hud.open_page(PAGE)


func choose(body: Node3D) -> void:
	chosen = body
	_main.atlas.mark(MARK, body.global_position, "bed", "Your bed")


## Why one cannot sleep now, "" if one can.
func problem() -> String:
	var player: Node3D = _main.player
	if player.mount != null:
		return "Get off first"
	if not night():
		return "You are not tired yet"
	if _main.guardians and _main.guardians.busy():
		return "Not while a guardian is awake"
	for creature: Node3D in _main.creatures.all:
		if creature.dangerous() and creature.global_position.distance_to(player.global_position) < float(_survival.rules["sleep"]["danger"]):
			return "Not with a %s so near" % creature.info["name"]
	return ""


## Whether the bed is still there.
func _look() -> void:
	if chosen == null:
		return
	if not is_instance_valid(chosen) or chosen.is_queued_for_deletion():
		chosen = null
		_main.atlas.unmark(MARK)
		_main.building.message.emit("Your bed is gone. You will wake up in the middle of home again")


## Beside the bed where there is room, on top of it if there is none anywhere.
func wake_place() -> Vector3:
	if chosen != null and is_instance_valid(chosen) and not chosen.is_queued_for_deletion():
		for spot: Vector3 in SPOTS:
			var at := _stand(chosen.global_transform * spot, 1.3)
			if at.is_finite() and absf(at.y - chosen.global_position.y) < 0.6:
				return at
		var above := _stand(chosen.global_position, 1.3)
		if above.is_finite():
			return above
	return _main.player.spawn_point


## Ground under a place on which the player fits, or INF.
func _stand(at: Vector3, high: float) -> Vector3:
	var space: PhysicsDirectSpaceState3D = _main.world.get_world_3d().direct_space_state
	var player: CharacterBody3D = _main.player
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * high, at + Vector3.DOWN * 0.9, 1, [player.get_rid()]))
	if hit.is_empty() or hit["normal"].y < 0.7 or hit["collider"] is CharacterBody3D:
		return Vector3.INF
	var foot: Vector3 = hit["position"] + Vector3.UP * 0.03
	if _main.world.water_level(foot) > foot.y + 0.5:
		return Vector3.INF
	var shape := CapsuleShape3D.new()
	shape.radius = 0.33
	shape.height = 1.7
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = shape
	room.exclude = [player.get_rid()]
	room.collision_mask = 1
	room.transform.origin = foot + Vector3.UP * 0.92
	return foot if space.intersect_shape(room, 1).is_empty() else Vector3.INF


# --- The night --------------------------------------------------------------

## The hours until morning go by at once: machines, plants, friends, fires and the calendar all get them.
func pass_night() -> void:
	var rule: Dictionary = _survival.rules["sleep"]
	var hour: float = _main.atmosphere.time_of_day
	var from: float = _main.sky.day
	var to := floorf(from) + (1.0 if hour > 12.0 else 0.0) + float(rule["wake"]) / 24.0
	var minutes: float = _main.atmosphere.day_minutes
	var seconds := (to - from) * (minutes if minutes > 0.0 else 20.0) * 60.0
	var steps := maxi(ceili(seconds / CHUNK), 1)
	for i in steps: # the sun of each hour counts, for example for the sun leaves
		_main.sky.day = lerpf(from, to, (i + 1.0) / steps)
		_main.energy.tick(seconds / steps)
		_main.restoration.look_at_creatures(seconds / steps)
		_main.creatures.nests.tick(seconds / steps)
	_main.sky.day = to
	_grow(seconds)
	for creature: Node3D in _main.creatures.all.duplicate():
		if creature.night_guest and not creature.tamed():
			creature.leave()
		elif creature.alive() and not creature.apart:
			var food: float = creature.r.hunger
			if creature.r.live(seconds):
				creature._grown()
			creature.r.hunger = maxf(creature.r.hunger, minf(food, 20.0)) # nobody starves while others sleep
	_survival.cooking.tick(seconds)
	for kind: String in _survival.effects.keys():
		_survival.effects[kind] = float(_survival.effects[kind]) - seconds
		if _survival.effects[kind] <= 0.0:
			_survival.effects.erase(kind)
	_survival.hunger = maxf(_survival.hunger - float(rule["hunger"]), minf(_survival.hunger, float(rule["hunger_to"])))
	var player: Node3D = _main.player
	player.heal(player.most_health() * float(rule["health"]))
	player.refresh(player.MAX_STAMINA)
	_survival.tick(0.0)
	if _main.save_game:
		_main.save_game.save()


## Trees, stones and berries.
func _grow(seconds: float) -> void:
	_main.world._regrow(seconds)
	for ground: Node3D in _main.world.lands():
		if ground.field == null:
			continue
		for item: Dictionary in ground.field._resting:
			item["left"] = float(item.get("left", 0.0)) - seconds
	for node in _main.world.find_children("*", "Node3D", true, false):
		if node.has_method("pick") and "left" in node and node.left > 0.0:
			node.pick(maxf(node.left - seconds, 0.0))


# --- Saving -----------------------------------------------------------------

func save_data() -> Variant:
	if chosen == null or not is_instance_valid(chosen) or chosen.is_queued_for_deletion():
		return null
	var at := chosen.global_position
	return [at.x, at.y, at.z]


func load_data(saved: Variant) -> void:
	var beds := []
	for body: Node3D in _main.building.placed_parts():
		_enter(body)
		if body.has_meta("use") and _main.building.definition(body.get_meta("part")).has("sleeps"):
			beds.append(body)
	var body := Cooking.nearest(beds, Cooking.place_of(saved))
	if body:
		choose(body)
