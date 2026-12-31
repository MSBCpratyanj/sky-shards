extends Node3D
## Small things that happen on the islands: a herd to watch, crystal flowers to pick, a chest, a tower
## that wants to be steadied, a curious animal, shadows at night, a light that leads. At most one at a
## time, never the same twice in a row, and none of them touches a building. All numbers and texts are
## in data/sky.json. A column of light shows where. Everything the player uses is one of a few points
## that are made once and dressed for the event.

const Save = preload("res://scripts/saves/save_game.gd")
const Modes = preload("res://scripts/saves/modes.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Ruin = preload("res://scripts/ruins/ruin_props.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Currents = preload("res://scripts/sky/currents.gd")
const Weather = preload("res://scripts/sky/weather.gd")

const POINTS := 5
const BEAM := 34.0
const HOSTILE := ["ashstalker", "gloomskitter"]

var id := "" ## the event that is going on, "" = none
var place := "" ## island where it happens
var got := 0.0 ## seconds watched or points done
var done: Array[int] = [] ## points that are used up
var ends := 0.0
var spots: Array[Vector3] = [] ## on the island, not in the world
var cast: Array[Node3D] = [] ## the creatures that belong to it

var _sky: Node3D
var _main: Node
var _rule: Dictionary
var _next := -1.0 # day of the next one
var _last := ""
var _points: Array[StaticBody3D] = []
var _stage: Node3D # marker light, moves to the island of the event
var _beam_look: ShaderMaterial
var _lamp: OmniLight3D
var _meshes := {}
var _wait := 0.0
var _walk := 0.0
var _rng := RandomNumberGenerator.new()


func setup(sky: Node3D) -> void:
	_sky = sky
	_main = sky.main
	_rule = sky.rules["events"]


func _ready() -> void:
	_rng.randomize()
	_stage = Node3D.new()
	_stage.name = "EventMark"
	add_child(_stage)
	_beam_look = ShaderMaterial.new()
	_beam_look.shader = load("res://shaders/sky/sky_updraft.gdshader")
	_beam_look.set_shader_parameter("speed", 0.0)
	_beam_look.set_shader_parameter("strength", 0.42)
	var beam := MeshInstance3D.new()
	beam.mesh = Currents.column(0.34, BEAM, 2.0)
	beam.material_override = _beam_look
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(beam)
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		_lamp = OmniLight3D.new()
		_lamp.position.y = 1.6
		_lamp.omni_range = 8.0
		_lamp.light_energy = 0.0
		_lamp.shadow_enabled = false
		_stage.add_child(_lamp)
	_stage.visible = false
	for i in POINTS:
		_points.append(_make_point(i))


func running() -> bool:
	return id != ""


func rule() -> Dictionary:
	return _rule["kinds"][id] if id != "" else {}


func title() -> String:
	return rule().get("name", "")


## Hours until it is over.
func hours_left() -> float:
	return maxf((ends - _sky.day) * 24.0, 0.0) if id != "" else 0.0


# --- Begin and end ------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	var passed := 0.25 - _wait
	_wait = 0.25
	if id != "":
		_tick(passed)
	elif not _sky.calm and _main.progress.has("journal"):
		_choose()


func _choose() -> void:
	if _next < 0.0 or _next > _sky.day + 3.0:
		_next = _sky.day + _rng.randf_range(_rule["pause"][0], _rule["pause"][1]) * 0.6
	if _sky.day < maxf(_next, float(_rule["first_day"])) or _sky.out_of_sight() or not _main.player.is_on_floor() or _main.guardians and _main.guardians.get("fight") != null:
		return
	var kinds := (_rule["kinds"] as Dictionary).keys().filter(func(kind: String) -> bool: return kind != _last and problem(kind) == "")
	if kinds.is_empty():
		return
	var weights := PackedFloat32Array()
	for kind: String in kinds:
		weights.append(float(_rule["kinds"][kind]["weight"]))
	if not start(kinds[_rng.rand_weighted(weights)]):
		_next = _sky.day + 0.02


## Why it cannot happen now, or "".
func problem(kind: String) -> String:
	var one: Dictionary = _rule["kinds"][kind]
	var hour := fposmod(_sky.day, 1.0) * 24.0
	if kind == "threat" and Modes.number("guests") <= 0.0:
		return "nobody comes at night in this mode"
	if one.has("from") and (hour < float(one["from"]) or hour > float(one["to"])):
		return "not at this hour"
	match one.get("needs", ""):
		"tower":
			var tower: Node3D = _sky.tower()
			if tower == null:
				return "needs a tower"
			if tower.global_position.distance_to(_main.player.global_position) > float(_rule["tower"]):
				return "the tower is too far away"
		"home":
			if _main.discovery.here != "home":
				return "only at home"
	return ""


## Starts an event near the player, whatever the hour. Returns false when there is no room for it.
func start(kind: String) -> bool:
	if id != "" or not _rule["kinds"].has(kind):
		return false
	var one: Dictionary = _rule["kinds"][kind]
	place = _main.discovery.here if _main.discovery.here != "" else "home"
	spots.clear()
	if kind == "anchor":
		if not _around_tower(int(one["count"])):
			return false
	else:
		if one.get("needs", "") == "home":
			place = "home"
		var many := int(one["count"]) if kind in ["bloom", "wisp"] else 1
		if not _find_spots(kind, many):
			return false
	id = kind
	got = 0.0
	done.clear()
	ends = _sky.day + float(one["hours"]) / 24.0
	_dress()
	_call_cast(int(one.get("count", 1)))
	_main.progress.notice.emit("event", one["name"], one["text"])
	_sky.event_started.emit(id)
	return true


func _end(won: bool) -> void:
	var one := rule()
	var was := id
	for creature in cast:
		if is_instance_valid(creature) and creature.alive() and not creature.tamed():
			creature.leave()
	cast.clear()
	id = ""
	_last = was
	_next = _sky.day + _rng.randf_range(_rule["pause"][0], _rule["pause"][1])
	_stage.visible = false
	for point in _points:
		_hide(point)
	_sky.bar("event", "")
	if won:
		_main.progress.note("events")
		_main.progress.note("event " + was)
		for thing: String in one["reward"]["items"]:
			_main.progress.give(thing, int(one["reward"]["items"][thing]))
		_main.progress.learn(int(one["reward"]["knowledge"]), one["name"])
		if _main.effects:
			_main.effects.gather(_main.player.global_position + Vector3.UP * 1.2, "crystal")
	else:
		_sky.tell("%s: it is over for now" % one["name"])
	_sky.event_ended.emit(was, won)


# --- Room for it ------------------------------------------------------------------

func _island() -> Node3D:
	return _main.discovery.island(place if place != "" else "home")


func _at(i: int) -> Vector3:
	return _island().to_global(spots[mini(i, spots.size() - 1)])


## Free ground, not far from the player and some metres from each other. A light that leads goes on
## from one place to the next.
func _find_spots(kind: String, many: int) -> bool:
	var island := _island()
	var apart := 5.5 if kind == "wisp" else 3.0
	var near: Array = _rule["kinds"][kind].get("distance", _rule["distance"])
	for attempt in 60:
		var from: Vector3 = _main.player.global_position
		if kind == "wisp" and not spots.is_empty():
			from = island.to_global(spots[-1])
		var at: Vector3 = _sky.spot_near(island, from, float(near[0]), float(near[1]), _rng)
		if not at.is_finite() or _main.world.is_covered(at, 1.2) or at.distance_to(_main.player.global_position) < 4.0:
			continue
		var local := island.to_local(at)
		if spots.any(func(other: Vector3) -> bool: return other.distance_to(local) < apart):
			continue
		var hit := _ground(at)
		if hit.is_empty() or hit["position"].distance_to(at) > 0.5:
			continue # under a roof, a tree or a stone
		spots.append(local)
		if spots.size() >= many:
			return true
	return false


func _around_tower(many: int) -> bool:
	var tower: Node3D = _sky.tower()
	if tower == null:
		return false
	var here: String = _main.discovery.place_at(tower.global_position + Vector3.UP)
	place = here if here != "" else "home"
	for i in 24:
		var at := tower.global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0) * (3.4 + 0.5 * (i % 3))
		var hit := _ground(at)
		if hit.is_empty() or hit["normal"].y < 0.6 or absf(hit["position"].y - tower.global_position.y) > 4.0:
			continue
		var local := _island().to_local(hit["position"])
		if spots.any(func(other: Vector3) -> bool: return other.distance_to(local) < 3.6):
			continue
		spots.append(local)
		if spots.size() >= many:
			return true
	return false


func _ground(at: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 12.0, at + Vector3.DOWN * 6.0, 1, [_main.player.get_rid()]))


func _call_cast(many: int) -> void:
	var one := rule()
	if not id in ["migration", "curious", "threat"]:
		return
	if id == "curious":
		many = 1
	var level := maxi(int(_main.creatures.rider["level"]), 1)
	var kinds: Array = one.get("species", HOSTILE)
	var kind: String = kinds[_rng.randi() % kinds.size()]
	for i in many:
		var turn := TAU * i / maxf(many, 1.0) + 0.4
		var at := _at(0) + Vector3(cos(turn), 0, sin(turn)) * (0.0 if many == 1 else 2.6)
		var hit := _ground(at)
		at = hit["position"] if not hit.is_empty() else _at(0)
		if id == "threat":
			cast.append(_main.creatures.guest(kinds[i % kinds.size()], at))
		else:
			cast.append(_main.creatures.add_wild(kind, "passing", at, clampi(level + _rng.randi_range(-1, 1), 1, 30)))


# --- While it goes on ----------------------------------------------------------------

func _tick(delta: float) -> void:
	var one := rule()
	var player: CharacterBody3D = _main.player
	var at := player.global_position
	var left := cast.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.alive() and not c.tamed())
	match id:
		"migration":
			_wander(delta)
			var close := left.any(func(c: Node3D) -> bool: return c.global_position.distance_to(at) < float(one["near"]))
			if close and Vector2(player.velocity.x, player.velocity.z).length() < 4.5: # quietly
				got += delta
			if left.is_empty() and not cast.is_empty():
				_end(cast.any(func(c: Variant) -> bool: return is_instance_valid(c) and c.tamed()))
				return
		"curious":
			if left.is_empty():
				_end(cast.any(func(c: Variant) -> bool: return is_instance_valid(c) and c.tamed()))
				return
			_meet(left[0], delta)
		"threat":
			got = cast.size() - left.size()
			if got >= cast.size():
				_end(true)
				return
		"wisp":
			if done.size() < spots.size() and at.distance_to(_at(done.size())) < float(one["near"]):
				_use_up(done.size())
	if id == "":
		return
	if one.has("watch") and got >= float(one["watch"]):
		_end(true)
		return
	if _sky.day >= ends or _sky.day < ends - 1.5:
		# Whoever stayed in the light all night has won against the shadows too.
		_end(id == "threat" and _main.discovery.here == place and _main.creatures.lit(at))
		return
	_show_state(at)


func _show_state(at: Vector3) -> void:
	var one := rule()
	var night: float = _main.atmosphere.night_amount() if _main.atmosphere else 0.0
	if _lamp:
		_lamp.light_energy = 1.1 * night
	var target := _target()
	if _stage.get_parent() != _island():
		_stage.reparent(_island(), false)
	_stage.global_transform = Transform3D(Basis.IDENTITY, target)
	_stage.visible = true
	var share := got / float(one["watch"]) if one.has("watch") else float(_steps_done()) / maxf(_steps(), 1.0)
	if at.distance_to(target) < float(_rule["reach"]):
		_sky.bar("event", one["name"], clampf(share, 0.02, 1.0), Color.html(one["color"]))
	else:
		_sky.bar("event", "")


## Where the light stands: at the creatures, at the next point, or at the place.
func _target() -> Vector3:
	for creature in cast:
		if is_instance_valid(creature) and creature.alive():
			return creature.global_position
	for i in spots.size():
		if not i in done:
			return _at(i)
	return _at(0)


func _steps() -> int:
	return cast.size() if id == "threat" else int(rule().get("count", 1))


func _steps_done() -> int:
	return int(got) if id in ["threat", "find"] else done.size()


## The herd moves slowly over the island.
func _wander(delta: float) -> void:
	_walk -= delta
	if _walk > 0.0:
		return
	_walk = 9.0
	var island := _island()
	var goal: Vector3 = _sky.spot_near(island, _target(), 6.0, 20.0, _rng)
	if not goal.is_finite():
		return
	for creature in cast:
		if is_instance_valid(creature) and creature.alive() and not creature.tamed():
			creature.set_nest(goal)
			if not creature.busy() and not creature.eating():
				creature.go(goal + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3)), creature.walk_speed(), 1.5)


## It comes closer by itself when nobody moves, and hops away from whoever runs at it.
func _meet(creature: Node3D, delta: float) -> void:
	var player: CharacterBody3D = _main.player
	var gap := creature.global_position.distance_to(player.global_position)
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var near := float(rule()["near"])
	if gap < near + 3.0 and speed > 5.0:
		got = maxf(got - delta * 4.0, 0.0)
		var away := (creature.global_position - player.global_position) * Vector3(1, 0, 1)
		var goal := creature.global_position + away.normalized() * 5.0
		if _main.discovery.place_at(goal + Vector3.UP) == place:
			creature.go(goal, creature.run_speed())
	elif gap < near and speed < 0.5:
		got += delta
		creature.face(player.global_position)
		if gap > 2.4 and not creature.busy():
			creature.go(player.global_position, creature.walk_speed() * 0.7, 2.0)
		else:
			creature.halt()
		if got >= float(rule()["watch"]):
			creature.cheer(2.0)


# --- Points that the player uses ----------------------------------------------------------

func _make_point(i: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "EventPoint%d" % i
	body.collision_layer = 0
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = 0.45
	shape.position.y = 0.4
	body.add_child(shape)
	var model := MeshInstance3D.new()
	model.name = "Model"
	model.visibility_range_end = 90.0
	body.add_child(model)
	_main.building.make_usable(body, _text.bind(i), use.bind(i))
	add_child(body)
	body.visible = false
	return body


## Gives the points the look of the event and puts them in their places.
func _dress() -> void:
	var one := rule()
	var color := Color.html(one["color"])
	_beam_look.set_shader_parameter("color", color)
	if _lamp:
		_lamp.light_color = color
	for i in _points.size():
		var point := _points[i]
		_hide(point)
		var used := id in ["bloom", "anchor", "wisp"] and i < spots.size() or id in ["find", "migration"] and i == 0
		if not used or i in done:
			continue
		point.reparent(_island(), false)
		point.position = spots[i]
		point.rotation.y = i * 1.9
		point.visible = true
		point.collision_layer = 0 if id == "wisp" else 1
		var model: MeshInstance3D = point.get_node("Model")
		model.mesh = _mesh(id)
		model.position = Vector3.UP * (1.3 if id in ["wisp", "anchor"] else 0.0)
		if id == "find":
			_dig(point)
		if point.has_node("Glow"):
			point.get_node("Glow").free()
		if id != "migration" and id != "find":
			var glow := Weather.glow(1.7, Color(color, 0.8))
			glow.name = "Glow"
			glow.position.y = 1.3 if id in ["wisp", "anchor"] else 0.4
			point.add_child(glow)
	if id == "wisp":
		for i in _points.size():
			_points[i].visible = i == done.size()


func _hide(point: StaticBody3D) -> void:
	point.visible = false
	point.collision_layer = 0


func _text(i: int) -> String:
	if i in done or id == "":
		return ""
	match id:
		"bloom":
			return "Pick the crystal flower"
		"find":
			return "Dig out the chest" if got < float(rule()["count"]) - 1.0 else "Open the chest"
		"anchor":
			return "Steady the anchor"
		"migration":
			var short: String = _main.progress.have(rule()["price"])
			return "Put down %s for the herd" % _main.progress.price_text(rule()["price"]) if short == "" else "!Needs " + short
	return ""


func use(i: int) -> void:
	if i in done or id == "" or id == "wisp":
		return
	match id:
		"migration":
			if _main.progress.pay(rule()["price"]):
				for creature in cast:
					if is_instance_valid(creature) and creature.alive():
						creature.go(_at(0), creature.walk_speed(), 1.6)
						creature.cheer(2.0)
				_end(true)
		"find":
			got += 1.0
			_dig(_points[0])
			if _main.effects:
				_main.effects.gather(_points[0].global_position + Vector3.UP * 0.3, "stone")
			if got >= float(rule()["count"]):
				_end(true)
		_:
			_use_up(i)


func _use_up(i: int) -> void:
	done.append(i)
	if _main.effects:
		_main.effects.gather(_points[i].global_position + Vector3.UP * 0.8, "crystal")
	_hide(_points[i])
	if done.size() >= spots.size():
		_end(true)
	elif id == "wisp":
		_points[done.size()].visible = true


## The chest comes up a little with every dig.
func _dig(point: Node3D) -> void:
	var model: Node3D = point.get_node("Model")
	var share := clampf(got / (float(rule()["count"]) - 1.0), 0.0, 1.0)
	model.position.y = lerpf(-0.26, 0.0, share)
	model.rotation = Vector3(lerpf(0.35, 0.0, share), 0, lerpf(-0.28, 0.0, share))


func _process(_delta: float) -> void:
	if id != "wisp" and id != "anchor":
		return
	var time := Time.get_ticks_msec() * 0.001
	for i in _points.size():
		if _points[i].visible:
			_points[i].get_node("Model").rotation.y = time * 1.2
			_points[i].get_node("Model").position.y = 1.3 + sin(time * 2.0 + i) * 0.12


func _mesh(kind: String) -> ArrayMesh:
	if not _meshes.has(kind):
		match kind:
			"bloom":
				_meshes[kind] = _flower()
			"find":
				_meshes[kind] = _chest()
			"migration":
				_meshes[kind] = _bowl()
			_:
				_meshes[kind] = Ruin.gem(0.5 if kind == "anchor" else 0.32, 0.17 if kind == "anchor" else 0.11, Color.html(_rule["kinds"][kind]["color"]))
	return _meshes[kind]


## Six crystal petals around a tall heart.
static func _flower() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var b := MeshBuilder.new()
	for ring in 2:
		for i in 6:
			var turn := TAU * (i + ring * 0.5) / 6.0
			var out := Vector3(cos(turn), 0, sin(turn))
			Props._crystal(b, out * 0.06 + Vector3.UP * 0.05, out * (1.0 - ring * 0.45) + Vector3.UP * (0.55 + ring * 0.7), 0.42 - ring * 0.06, 0.075, Color(0.35, 0.95, 0.92) if ring == 0 else Color(0.95, 0.62, 0.95), rng)
	Props._crystal(b, Vector3.ZERO, Vector3.UP, 0.62, 0.07, Color(1.0, 0.92, 0.65), rng)
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, Props.material("prop_crystal"))
	return mesh


static func _solid(roughness: float, metal: float) -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.roughness = roughness
	look.metallic = metal
	return look


## A round-lidded chest of dark wood with bronze bands.
static func _chest() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var wood := MeshBuilder.new()
	var bronze := MeshBuilder.new()
	const HALF := 0.42
	for entry: Array in [[wood, -HALF, HALF, 0.0, Color(0.40, 0.25, 0.20)], [bronze, -HALF - 0.012, -HALF + 0.07, 0.018, Color(0.76, 0.54, 0.27)],
			[bronze, HALF - 0.07, HALF + 0.012, 0.018, Color(0.76, 0.54, 0.27)], [bronze, -0.05, 0.05, 0.018, Color(0.76, 0.54, 0.27)]]:
		_loaf(entry[0], entry[1], entry[2], entry[3], entry[4])
	bronze.ball(Vector3(0, 0.33, -0.30), Vector3(0.075, 0.085, 0.045), 6, 10, Color(0.86, 0.64, 0.32), Color(0.76, 0.54, 0.27))
	wood.add_smooth(mesh, _solid(0.85, 0.0))
	bronze.add_smooth(mesh, _solid(0.45, 0.6))
	var gem := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	Props._crystal(gem, Vector3(0, 0.29, -0.345), Vector3(0, 1, -0.1), 0.09, 0.025, Color(0.35, 1.0, 0.95), rng)
	gem.add_raw(mesh, Props.material("prop_crystal"))
	return mesh


## The body of the chest: a rounded profile from `left` to `right`, closed at both ends.
static func _loaf(b: MeshBuilder, left: float, right: float, more: float, color: Color) -> void:
	var profile: Array[Vector2] = [] # depth, height
	for point: Array in [[-0.27, 0.0], [-0.29, 0.06], [-0.29, 0.33]]:
		profile.append(Vector2(point[0], point[1]))
	for i in range(1, 9):
		var turn := PI * i / 9.0
		profile.append(Vector2(-cos(turn) * 0.29, 0.34 + sin(turn) * 0.20))
	for point: Array in [[0.29, 0.33], [0.29, 0.06], [0.27, 0.0]]:
		profile.append(Vector2(point[0], point[1]))
	var middle := Vector2(0, 0.25)
	var rows := []
	for x: float in [left, right]:
		rows.append(b.verts.size())
		for point in profile:
			var grown := point + (point - middle).normalized() * more
			b.add(Vector3(x, grown.y, grown.x), Vector3.UP, color)
	for i in profile.size() - 1:
		var a: int = rows[0] + i
		var c: int = rows[1] + i
		b.indices.append_array([a, c, a + 1, c, c + 1, a + 1])
	for side in 2:
		var x := left if side == 0 else right
		var hub := b.verts.size()
		b.add(Vector3(x, middle.y, 0), Vector3.LEFT if side == 0 else Vector3.RIGHT, color)
		for point in profile:
			var grown := point + (point - middle).normalized() * more
			b.add(Vector3(x, grown.y, grown.x), Vector3.LEFT if side == 0 else Vector3.RIGHT, color * 0.92)
		for i in profile.size() - 1:
			b.indices.append_array([hub, hub + 1 + i, hub + 2 + i] if side == 0 else [hub, hub + 2 + i, hub + 1 + i])


## A flat stone bowl where food can be put down.
static func _bowl() -> ArrayMesh:
	return Ruin.basin(0.42, true)


# --- Saving ---------------------------------------------------------------------------------

func save_data() -> Dictionary:
	var data := { "next": _next, "last": _last }
	if id != "":
		data.merge({ "id": id, "place": place, "got": got, "done": done, "ends": ends, "spots": spots.map(func(at: Vector3) -> Array: return [at.x, at.y, at.z]) })
	return data


func load_data(data: Dictionary) -> void:
	_drop()
	_next = Save.number(data.get("next"), -1.0)
	_last = data["last"] if data.get("last") is String else ""
	var kind: String = data["id"] if data.get("id") is String else ""
	var end := Save.number(data.get("ends"), 0.0)
	if not _rule["kinds"].has(kind) or end <= _sky.day or end > _sky.day + 1.0:
		return
	place = data["place"] if data.get("place") is String and data["place"] in _main.discovery.places() else "home"
	for value: Variant in Save.list(data.get("spots")):
		var row := Save.list(value)
		if row.size() == 3 and spots.size() < POINTS:
			spots.append(Vector3(clampf(Save.number(row[0], 0.0), -400.0, 400.0), clampf(Save.number(row[1], 0.0), -20.0, 80.0), clampf(Save.number(row[2], 0.0), -400.0, 400.0)))
	var one: Dictionary = _rule["kinds"][kind]
	if spots.size() < (int(one["count"]) if kind in ["bloom", "wisp", "anchor"] else 1):
		spots.clear()
		return
	id = kind
	ends = end
	got = clampf(Save.number(data.get("got"), 0.0), 0.0, float(one.get("watch", one.get("count", 1.0))) - 0.5)
	for value: Variant in Save.list(data.get("done")):
		var i := int(Save.number(value, -1.0))
		if i >= 0 and i < spots.size() - 1 and not i in done:
			done.append(i)
	if id == "find":
		got = floorf(got)
	_dress()
	_call_cast(int(one.get("count", 1)) - (int(got) if id == "threat" else 0))


## Forgets the running event without an ending, before a save is read.
func _drop() -> void:
	cast.clear()
	id = ""
	place = ""
	got = 0.0
	done.clear()
	spots.clear()
	_stage.visible = false
	for point in _points:
		_hide(point)
