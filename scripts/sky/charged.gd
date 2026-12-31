extends Node3D
## Charged crystals: a few of them stay where the bolts of a thunderstorm came down. They stand on the island that was struck,
## glow, are picked up by hand and fade within a day. Those near the player come from the bolts of sky/weather.gd; others
## come down further away on the same island, so that one can look for them after the storm from under a roof.
## Numbers: data/sky_gear.json. A new storm starts counting again.

const Save = preload("res://scripts/saves/save_game.gd")
const Weather = preload("res://scripts/sky/weather.gd")
const Models = preload("res://scripts/sky/gear_models.gd")

var rules := {}
var storm := [-1, 0] ## block of the calendar, crystals that came in it

var _main: Node
var _things: Array[StaticBody3D] = []
var _wait := 0.0
var _next := 12.0
var _rng := RandomNumberGenerator.new()


func setup(game: Node, data: Dictionary) -> void:
	_main = game
	rules = data
	_rng.randomize()


func _ready() -> void:
	for i in int(rules["most"]):
		_things.append(_make(i))
	if _main.sky:
		_main.sky.weather.struck.connect(leave)


func _make(number: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "ChargedCrystal%d" % number
	body.collision_layer = 0
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = 0.35
	shape.position.y = 0.35
	body.add_child(shape)
	var gem := MeshInstance3D.new()
	gem.mesh = Models.charged()
	gem.visibility_range_end = 90.0
	body.add_child(gem)
	var light: MeshInstance3D = Weather.glow(3.4, Color(0.62, 0.36, 1.0, 0.8))
	light.position.y = 0.45
	light.visibility_range_end = 140.0
	body.add_child(light)
	body.visible = false
	body.set_meta("until", -1.0)
	_main.building.make_usable(body, func() -> String: return "Pick up the charged crystal" if body.visible else "", take.bind(body))
	add_child(body)
	return body


func lying() -> Array[StaticBody3D]:
	return _things.filter(func(body: Node3D) -> bool: return body.visible)


func take(body: Node3D) -> void:
	if not body.visible:
		return
	_put_away(body)
	_main.progress.give(rules["item"], int(rules["gives"]))
	_main.progress.note("gathered " + rules["item"], int(rules["gives"]))
	if _main.effects:
		_main.effects.gather(body.global_position + Vector3.UP * 0.4, "crystal")


func _put_away(body: Node3D) -> void:
	body.visible = false
	body.collision_layer = 0
	body.set_meta("until", -1.0)


## A bolt came down here, so a crystal may stay. Returns it, or null when there are enough.
func leave(at: Vector3) -> StaticBody3D:
	var block: int = _main.sky.calendar.block_of(_main.sky.day)
	if storm[0] != block:
		storm = [block, 0]
	if storm[1] >= int(rules["most"]):
		return null
	var free := _things.filter(func(body: Node3D) -> bool: return not body.visible)
	if free.is_empty():
		return null
	storm[1] += 1
	var id: String = _main.discovery.place_at(at)
	_stand(free[0], id if id != "" else "home", at, _main.sky.day + float(rules["days"]))
	return free[0]


func _stand(body: StaticBody3D, id: String, at: Vector3, until: float) -> void:
	var island: Node3D = _main.discovery.island(id)
	body.reparent(island if island != _main.world else self, false)
	body.global_transform = Transform3D(Basis(Vector3.UP, at.x * 3.7 + at.z), at)
	body.set_meta("island", id)
	body.set_meta("until", until)
	body.visible = true
	body.collision_layer = 1


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	var day: float = _main.sky.day
	for body in _things:
		if body.visible and (day > float(body.get_meta("until")) or day < float(body.get_meta("until")) - 2.0):
			_put_away(body)
	if not _main.sky.thunder() or _main.sky.storminess() < 0.8:
		_next = maxf(_next, 10.0)
		return
	_next -= 0.5
	if _next <= 0.0:
		var pause: Array = rules["far_every"]
		_next = _rng.randf_range(pause[0], pause[1])
		strike_far()


## A bolt somewhere on the island where the player is, seen from afar and never at the player.
func strike_far() -> bool:
	var id: String = _main.discovery.here
	var island: Node3D = _main.discovery.island(id if id != "" else "home")
	var far: Array = rules["far"]
	for attempt in 6:
		var at: Vector3 = _main.sky.spot_near(island, _main.player.global_position, float(far[0]), float(far[1]), _rng)
		if not at.is_finite() or at.distance_to(_main.player.global_position) < float(far[0]):
			continue
		var hit: Dictionary = _main.sky.weather._ground(at)
		if hit.is_empty() or hit["position"].distance_to(at) > 0.8 or hit["collider"].has_meta("part"):
			continue # a roof, a tree or a rock is above
		if _main.energy and _main.energy.rod_near(hit["position"], float(_main.sky.rules["storm"]["rod_reach"])):
			continue
		_main.sky.weather.light_up(hit["position"], 60.0, 0.6)
		leave(hit["position"])
		return true
	return false


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	var rows := []
	for body in lying():
		var at := body.position
		rows.append([body.get_meta("island"), snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01), snappedf(float(body.get_meta("until")), 0.001)])
	return { "lying": rows, "storm": storm.duplicate() }


func load_data(data: Dictionary) -> void:
	for body in _things:
		_put_away(body)
	storm = [-1, 0]
	var saved := Save.list(data.get("storm"))
	if saved.size() == 2:
		storm = [int(clampf(Save.number(saved[0], -1.0), -1.0, 1e9)), clampi(int(Save.number(saved[1], 0)), 0, 99)]
	var day: float = _main.sky.day if _main.sky else 0.0
	var i := 0
	for row: Variant in Save.list(data.get("lying")):
		if i >= _things.size() or not row is Array or row.size() != 5 or not row[0] is String or not row[0] in _main.discovery.places():
			continue
		var at := Vector3(Save.number(row[1], INF), Save.number(row[2], INF), Save.number(row[3], INF))
		var until := Save.number(row[4], -1.0)
		if not at.is_finite() or at.length() > 2000.0 or until <= day or until > day + float(rules["days"]) + 0.01:
			continue
		var island: Node3D = _main.discovery.island(row[0])
		_stand(_things[i], row[0], island.to_global(at) if island != _main.world else at, until)
		i += 1
