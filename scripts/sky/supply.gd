extends Node3D
## Supply pods: now and then one falls from the sky on home or on an island that has docked, far from what the player has
## built, never into water. A tall light in the colour of what it holds is seen from everywhere; the map and the compass know
## it too. It opens when the use key is held. At night something may be waiting beside it. Whoever does not come in time
## finds nothing. One at a time. Numbers, kinds and loot: data/supply.json, models: sky/supply_models.gd.
##
## Tests: nothing falls by itself while sky.calm is true; drop("builder") starts one, land() skips the fall.

signal fell(kind: String) ## it is on its way
signal opened(kind: String, things: Dictionary)

const Save = preload("res://scripts/saves/save_game.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const Modes = preload("res://scripts/saves/modes.gd")
const Loot = preload("res://scripts/weapons/loot.gd")
const Models = preload("res://scripts/sky/supply_models.gd")
const Currents = preload("res://scripts/sky/currents.gd")
const Weather = preload("res://scripts/sky/weather.gd")

const MARK := "supply"
const FADE := 9.0 ## seconds that an open pod stays
const LOWEST_SLOPE := 0.86 ## how level the ground has to be, as a normal

enum State { NONE, FALLING, LYING, OPEN }

var main: Node
var rules := {}
var state := State.NONE
var kind := {} ## of the pod that is here, from supply.json
var place := "" ## the island it is on
var until := 0.0 ## the day on which it is gone
var guarded := false ## something will wait beside it when the player comes at night
var next_day := -1.0 ## when the next one may fall; -1 = not decided

var _spot := Vector3.ZERO # on the island, not in the world
var _pod: StaticBody3D
var _hull: MeshInstance3D
var _lid: MeshInstance3D
var _sail: MeshInstance3D
var _beam: MeshInstance3D
var _look: ShaderMaterial
var _flare: MeshInstance3D # around it while it falls
var _lamp: OmniLight3D
var _time := 0.0 # seconds in this state
var _held := -1.0 # seconds that the key has been held, -1 = not
var _wait := 0.0
var _last := ""
var _rng := RandomNumberGenerator.new()


func setup(game: Node) -> void:
	main = game
	rules = JSON.parse_string(FileAccess.get_file_as_string("res://data/supply.json"))
	Style.more_art.merge(Models.icons())
	_rng.randomize()


func _ready() -> void:
	_pod = StaticBody3D.new()
	_pod.name = "SupplyPod"
	var shape := CollisionShape3D.new()
	shape.shape = CylinderShape3D.new()
	shape.shape.radius = 0.62
	shape.shape.height = 1.7
	shape.position.y = 0.85
	_pod.add_child(shape)
	_hull = MeshInstance3D.new()
	_lid = MeshInstance3D.new()
	_lid.position = Vector3(0, Models.TOP, -Models.HULL * 0.92)
	_sail = MeshInstance3D.new()
	for node: MeshInstance3D in [_hull, _lid, _sail]:
		node.visibility_range_end = 260.0
		_pod.add_child(node)
	add_child(_pod)
	var beam: Dictionary = rules["beam"]
	_look = ShaderMaterial.new()
	_look.shader = preload("res://shaders/effects/supply_beam.gdshader")
	_look.set_shader_parameter("height", float(beam["height"]))
	_beam = MeshInstance3D.new()
	_beam.mesh = Currents.column(float(beam["radius"]), float(beam["height"]), 1.7)
	_beam.material_override = _look
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_beam)
	_flare = Weather.glow(9.0, Color.WHITE)
	_flare.material_override.set_shader_parameter("core", 0.4)
	add_child(_flare)
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		_lamp = OmniLight3D.new()
		_lamp.position.y = 1.9
		_lamp.omni_range = 9.0
		_lamp.shadow_enabled = false
		_pod.add_child(_lamp)
	main.building.make_usable(_pod, _use_text, func() -> void: _held = 0.0)
	_clear()


func join(_hud: Node) -> void:
	pass


# --- When and where -----------------------------------------------------------

func _physics_process(delta: float) -> void:
	if state != State.NONE:
		_time += delta
	if _held >= 0.0:
		_open_slowly(delta)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	match state:
		State.NONE:
			_choose()
		State.LYING:
			_watch()
		State.OPEN:
			if _time > FADE:
				_clear()


func _choose() -> void:
	if main.sky.calm or main.sky.out_of_sight() or not main.progress.has("journal"):
		return
	var day: float = main.sky.day
	var pause: Array = rules["pause"]
	if next_day < 0.0 or next_day > day + float(pause[1]) + 1.0:
		next_day = maxf(day + _rng.randf_range(pause[0], pause[1]) * 0.6, float(rules["first_day"]))
	if day < next_day or main.guardians.get("fight") != null or main.player.asleep or main.anchor and main.anchor.step != main.anchor.Step.IDLE:
		return
	drop("", 3) # if there is no room, it looks again in half a second


## Lets a pod fall, of this kind or of a random one. Returns false when there is no room for it now.
func drop(id := "", tries := 60) -> bool:
	if state != State.NONE:
		return false
	var chosen := _kind(id) if id != "" else _any_kind()
	if chosen.is_empty():
		return false
	var where: String = main.discovery.here
	var near: Vector3 = main.player.global_position
	var others: Array = islands().filter(func(one: String) -> bool: return one != where)
	if not where in islands() or not others.is_empty() and id == "" and _rng.randf() < float(rules["elsewhere"]):
		where = others[_rng.randi() % others.size()] if not others.is_empty() else "home"
	if where == "home" and main.discovery.here != "home":
		near = Vector3.ZERO
	var at := find_spot(where, near, tries)
	if not at.is_finite():
		return false
	kind = chosen
	place = where
	_spot = main.discovery.island(place).to_local(at)
	until = main.sky.day + float(rules["stays"])
	guarded = _rng.randf() < float(rules["guard"]["chance"])
	_last = kind["id"]
	_dress()
	_go(State.FALLING)
	main.progress.notice.emit("event", "Something falls from the sky", "%s: it comes down on %s. Look for the %s light." % [kind["name"], main.discovery.title(place), kind["short"]])
	if main.get("sound"):
		main.sound.play("thunder", Vector3.INF, -6.0, 1.35)
	_mark()
	fell.emit(kind["id"])
	return true


## Home and everything that is fast to it.
func islands() -> Array[String]:
	var list: Array[String] = ["home"]
	for island: Node3D in main.world.sky_islands:
		if island.docked:
			list.append(island.info["id"])
	return list


func _kind(id: String) -> Dictionary:
	for one: Dictionary in rules["kinds"]:
		if one["id"] == id:
			return one
	return {}


func _any_kind() -> Dictionary:
	var weights := PackedFloat32Array()
	for one: Dictionary in rules["kinds"]:
		weights.append(float(one["weight"]) if one["id"] != _last else float(one["weight"]) * 0.3)
	return rules["kinds"][_rng.rand_weighted(weights)]


## Open, dry and fairly level ground far from every building; INF if there is none now.
func find_spot(id: String, near: Vector3, tries: int) -> Vector3:
	var island: Node3D = main.discovery.island(id)
	var parts: Array[Node3D] = main.building.placed_parts()
	var range_: Array = rules["distance"]
	var room := float(rules["from_buildings"])
	for attempt in tries:
		var at := _open_ground(island, near, float(range_[0]), float(range_[1]))
		if not at.is_finite() or at.distance_to(main.player.global_position) < float(rules["from_player"]):
			continue
		if parts.any(func(part: Node3D) -> bool: return Vector2(part.global_position.x - at.x, part.global_position.z - at.z).length() < room):
			continue
		main.world.wake(at, 4.0) # last, as it makes trees and stones real there
		if _is_free(at):
			return at
	return Vector3.INF


func _open_ground(island: Node3D, near: Vector3, from: float, to: float) -> Vector3:
	if island != main.world:
		return island.to_global(island.open_spot(_rng, 0.6))
	var middle := Vector2(near.x, near.z)
	var at: Vector3 = main.world.land.open_spot(_rng, from, to, middle)
	return at if main.world.land.inside(at.x, at.z, 3.0) and Vector2(at.x, at.z).distance_to(middle) > from * 0.9 else Vector3.INF


func _is_free(at: Vector3) -> bool:
	if main.world.water_level(at) > at.y - 0.4 or main.ruins.over(at) != null:
		return false
	for way: Vector2 in [Vector2.ZERO, Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5), Vector2(0, -3.2)]:
		var from := at + Vector3(way.x, 0, way.y)
		var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 60.0, from + Vector3.DOWN * 3.0, 1, [main.player.get_rid(), _pod.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or absf(hit["position"].y - at.y) > 0.9 or hit["normal"].y < LOWEST_SLOPE or hit["collider"].is_in_group("harvestable") or hit["collider"].has_meta("part") or hit["collider"].has_meta("belongs_to"):
			return false # a roof, a tree, a rock or a slope
	return true


# --- What is seen ---------------------------------------------------------------

func at() -> Vector3:
	return main.discovery.island(place).to_global(_spot)


func color() -> Color:
	return Color.html(kind.get("color", "ffffff"))


func _dress() -> void:
	_hull.mesh = Models.hull(kind["gem"])
	_lid.mesh = Models.lid(kind["gem"])
	_lid.rotation = Vector3.ZERO
	_sail.mesh = Models.sail(Color.html(kind["cloth"]))
	_look.set_shader_parameter("color", color())
	var made := Weather.glow(9.0, color())
	_flare.mesh = made.mesh
	made.free()
	if _lamp:
		_lamp.light_color = color()


func _go(to: State) -> void:
	state = to
	_time = 0.0
	_held = -1.0
	var lies := to in [State.LYING, State.OPEN]
	_pod.visible = to != State.NONE
	_pod.collision_layer = 1 if lies else 0
	_sail.visible = lies
	_flare.visible = to == State.FALLING
	_beam.visible = to != State.NONE
	_look.set_shader_parameter("strength", 0.0 if to == State.FALLING else 1.0)
	set_process(to != State.NONE)
	if to != State.NONE:
		_place_it()


func _place_it() -> void:
	var ground := at()
	_beam.global_position = ground
	_pod.global_transform = Transform3D(Basis(Vector3.UP, _spot.x * 2.3) * Basis(Vector3.RIGHT, 0.10), ground - Vector3.UP * 0.06)


## Only while there is one: the fall, and a light that is wide enough from everywhere.
func _process(_delta: float) -> void:
	var ground := at()
	var share := 1.0
	match state:
		State.FALLING:
			var length := float(rules["fall_seconds"])
			var t := clampf(_time / length, 0.0, 1.0)
			var high := float(rules["fall_from"]) * (1.0 - t) * (1.0 - 0.35 * t)
			var drift := Vector3(1, 0, 0.4).rotated(Vector3.UP, _spot.z) * (1.0 - t) * 46.0
			_pod.global_transform = Transform3D(Basis(Vector3.RIGHT, 0.25 * sin(_time * 2.1) * (1.0 - t)) * Basis(Vector3.UP, _time * 1.4), ground + Vector3.UP * high + drift)
			_flare.global_position = _pod.global_position + Vector3.UP * 0.8
			_flare.scale = Vector3.ONE * (0.8 + 0.08 * sin(_time * 21.0)) * lerpf(2.4, 1.0, t)
			share = smoothstep(0.25, 1.0, t) * 0.75
			if t >= 1.0:
				land()
		State.OPEN:
			share = clampf(1.0 - _time / 2.5, 0.0, 1.0)
			_lid.rotation.x = -1.9 * smoothstep(0.0, 0.45, _time)
			_pod.scale = Vector3.ONE * clampf((FADE - _time) / 0.8, 0.01, 1.0)
	_look.set_shader_parameter("strength", share)
	var camera := get_viewport().get_camera_3d()
	if camera:
		var far := Vector2(camera.global_position.x - ground.x, camera.global_position.z - ground.z).length()
		var wide := clampf(far * 0.021, 0.85, 15.0)
		_beam.scale = Vector3(wide, 1.0, wide)


## It is down now.
func land() -> void:
	if state != State.FALLING:
		return
	_go(State.LYING)
	var ground := at()
	if main.effects:
		main.effects.landed(ground, 12.0)
		main.effects.crumble(ground + Vector3.UP * 0.3)
	var far: float = main.player.global_position.distance_to(ground)
	if far < 70.0:
		main.player.shake(0.8 * (1.0 - far / 70.0))
	if main.get("sound"):
		main.sound.play("rock_break", ground, 6.0, 0.7)
	_mark()


func _mark() -> void:
	main.atlas.mark(MARK, at() + Vector3.UP, "supply", kind["name"])


func _clear() -> void:
	if state != State.NONE:
		main.atlas.unmark(MARK)
	_go(State.NONE)
	_pod.scale = Vector3.ONE
	kind = {}
	place = ""


func _over() -> void:
	next_day = main.sky.day + _rng.randf_range(rules["pause"][0], rules["pause"][1])


# --- While it lies there ------------------------------------------------------------

func _watch() -> void:
	var day: float = main.sky.day
	if day > until or day < until - float(rules["stays"]) - 2.0:
		main.sky.tell("The %s light has gone out. Something else found the pod" % kind["short"])
		_over()
		_clear()
		return
	if _lamp:
		_lamp.light_energy = 1.6 * (main.atmosphere.night_shown() if main.atmosphere else 0.0)
	var guard: Dictionary = rules["guard"]
	if guarded and main.player.global_position.distance_to(at()) < float(guard["comes_within"]):
		_post_guard(guard)


func is_night() -> bool:
	var hour := fposmod(main.sky.day, 1.0) * 24.0
	return hour > float(rules["guard"]["from_hour"]) or hour < float(rules["guard"]["to_hour"])


func _post_guard(guard: Dictionary) -> void:
	if not is_night() or Modes.number("guests") <= 0.0:
		return
	guarded = false
	for i in int(kind.get("guards", 1)):
		var spot := at() + Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU) * float(guard["distance"])
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 8.0, spot + Vector3.DOWN * 8.0, 1, [_pod.get_rid()]))
		if not hit.is_empty():
			main.creatures.guest(guard["species"][_rng.randi() % guard["species"].size()], hit["position"])
	main.sky.tell("Something guards the pod")


func _use_text() -> String:
	return "Hold to open: %s" % String(kind["name"]).to_lower() if state == State.LYING else ""


## The key stays down and the pod in view, or it starts again.
func _open_slowly(delta: float) -> void:
	var there: bool = state == State.LYING and main.building._aim_target == _pod and main.player.global_position.distance_to(at()) < float(rules["reach"])
	if not there or not Input.is_action_pressed("use"):
		_held = -1.0
		main.building.taking_down.emit(0.0)
		return
	_held += delta
	var share := clampf(_held / float(rules["hold_seconds"]), 0.0, 1.0)
	main.building.taking_down.emit(share)
	if share >= 1.0:
		main.building.taking_down.emit(0.0)
		open()


## What is in it jumps out and flies to the player.
func open() -> Dictionary:
	if state != State.LYING:
		return {}
	var things := Loot.roll(kind["loot"], _rng)
	main.creatures.loot.drop(things, _pod, 0.35, true)
	main.progress.note("supplies")
	main.progress.note("supply " + String(kind["id"]))
	if int(kind.get("knowledge", 0)) > 0:
		main.progress.learn(int(kind["knowledge"]), kind["name"])
	if main.effects:
		main.effects.gather(at() + Vector3.UP * 1.5, "crystal")
	if main.get("sound"):
		main.sound.play("crate_open", at())
		main.sound.play("magic", at())
	opened.emit(kind["id"], things)
	_over()
	main.atlas.unmark(MARK)
	_go(State.OPEN)
	return things


# --- Saving -------------------------------------------------------------------------

func save_data() -> Dictionary:
	var data := { "next": snappedf(next_day, 0.001), "last": _last }
	if state in [State.FALLING, State.LYING]:
		data["pod"] = { "kind": kind["id"], "place": place, "at": [snappedf(_spot.x, 0.01), snappedf(_spot.y, 0.01), snappedf(_spot.z, 0.01)], "until": snappedf(until, 0.001), "guarded": guarded }
	return data


func load_data(data: Dictionary) -> void:
	_clear()
	var day: float = main.sky.day
	next_day = Save.number(data.get("next"), -1.0)
	_last = data["last"] if data.get("last") is String else ""
	var saved := Save._dictionary(data.get("pod"))
	var known := _kind(saved["kind"] if saved.get("kind") is String else "")
	var row := Save.list(saved.get("at"))
	var end := Save.number(saved.get("until"), -1.0)
	if known.is_empty() or row.size() != 3 or not saved.get("place") in islands() or end <= day or end > day + float(rules["stays"]) + 0.01:
		return
	var spot := Vector3(Save.number(row[0], INF), Save.number(row[1], INF), Save.number(row[2], INF))
	if not spot.is_finite() or spot.length() > 2000.0:
		return
	kind = known
	place = saved["place"]
	_spot = spot
	until = end
	guarded = saved.get("guarded") == true
	_dress()
	_go(State.LYING)
	_mark()
