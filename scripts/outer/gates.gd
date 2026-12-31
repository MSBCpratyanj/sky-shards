extends Node3D
## The gates of the ancients: one on each isle of the outer sky, and those that the player builds at home (part
## `skygate`). An old gate sleeps until somebody touches it. From then on one can go from every open gate to every
## other, home, and for some crystals to an isle whose gate still sleeps. Which are open is in the facts `gate <isle>`.
##
## travel() does it: the picture fills with light, the land at the other side is completed meanwhile, and only when there
## is solid ground does the player stand on it, with the mount and the friends that follow.

signal opened(id: String)
signal arrived(id: String)

const Model = preload("res://scripts/outer/gate_model.gd")
const Passage = preload("res://scripts/outer/passage.gd")
const Page = preload("res://scripts/outer/travel_page.gd")

const PAGE := "Gate"
const PART := "skygate"
const FREE := 7.0 ## metres around an old gate in which nothing is built
const STAND := 700.0 ## metres from the shore at which the gate of an isle is put up
const SLEEPS := 0.10 ## how much light an old gate has before it is opened
const HOME := "home"

var outer: Node3D
var main: Node
var travelling := false
var from_gate: Node3D ## the one that is used now
var _old := {} ## isle id -> body
var _fresh: Array[Node3D] = [] ## built by the player
var _passage: Passage
var _look_wait := 0.0
var _left := true ## the rider has ridden away from the gate since the last journey
var _hinted := false


func setup(system: Node3D) -> void:
	name = "Gates"
	outer = system
	main = system.main
	main.building.built.connect(func(id: String, body: Node3D) -> void:
		if id == PART:
			_enter(body))
	var before: Callable = main.building.forbidden
	main.building.forbidden = func(at: Vector3) -> String:
		for id: String in _old:
			if is_instance_valid(_old[id]) and _old[id].global_position.distance_to(at) < FREE:
				return "The gates of the ancients stay as they are"
		if outer.finds and outer.finds.near(at):
			return "What is here should stay free"
		return before.call(at) if before.is_valid() else ""


func join(hud: Node) -> void:
	var page := Page.new()
	page.setup(self)
	hud.add_page(PAGE, page)
	_passage = Passage.new()
	hud.add_child(_passage)


# --- Questions --------------------------------------------------------------

func is_open(id: String) -> bool:
	return id == HOME or main.progress.has("gate " + id)


## The body of the gate of an isle, or for "home" of the one that was built there; null if there is none now.
func gate_of(id: String) -> Node3D:
	if id != HOME:
		return _old.get(id)
	var best: Node3D = null
	_fresh = _fresh.filter(func(gate: Variant) -> bool: return is_instance_valid(gate) and not gate.is_queued_for_deletion())
	for gate in _fresh:
		if outer.isle_at(gate.global_position) == null and (best == null or gate.global_position.length() < best.global_position.length()):
			best = gate
	return best


## The awake gate at which somebody stands, or null.
func near(at: Vector3) -> Node3D:
	for body: Variant in _old.values() + _fresh:
		if is_instance_valid(body) and body.global_position.distance_to(at) < 11.0 and (not body.has_meta("gate") or is_open(body.get_meta("gate"))):
			return body
	return null


## Where a gate leads: home and all isles whose gate is open, the near ones first. `here` is left out.
func goals(here := "") -> Array[String]:
	var list: Array[String] = []
	for isle: Node3D in outer.isles():
		if is_open(isle.info["id"]) and isle.info["id"] != here:
			list.append(isle.info["id"])
	list.sort_custom(func(a: String, b: String) -> bool: return _far(a) < _far(b))
	if here != HOME:
		list.push_front(HOME)
	return list


func _far(id: String) -> float:
	var at: Vector3 = main.discovery.island(id).position
	return Vector2(at.x, at.z).length()


## The isle to which the gate feels its way: the nearest that nobody has seen, else the nearest whose gate sleeps. "" = none.
func unknown() -> String:
	var best := ""
	var least := INF
	for isle: Node3D in outer.isles():
		var id: String = isle.info["id"]
		if is_open(id):
			continue
		var worth := _far(id) + (100000.0 if main.progress.has("visited " + id) else (50000.0 if main.progress.has("discovered " + id) else 0.0))
		if worth < least:
			least = worth
			best = id
	return best


func price() -> Dictionary:
	return outer.rules["gate"]["price"]


## Why one cannot go now, "" if one can.
func problem() -> String:
	if travelling:
		return "Wait"
	if main.guardians and main.guardians.busy():
		return "Not while a guardian is awake"
	var bosses: Node = main.get("bosses")
	if bosses != null and bosses.has_method("busy") and bosses.busy():
		return "Not in the middle of this fight"
	return ""


# --- Putting them up --------------------------------------------------------

func _process(delta: float) -> void:
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = 0.5
		var at: Vector3 = main.player.global_position
		for isle: Node3D in outer.isles():
			if not _old.has(isle.info["id"]) and Vector2(at.x - isle.position.x, at.z - isle.position.z).length() < isle.radius + STAND:
				raise(isle)
				break # one at a time
		_find_fresh()
	for gate: Variant in _old.values() + _fresh:
		if is_instance_valid(gate) and gate.has_meta("shards"):
			var shards: Node3D = gate.get_meta("shards")
			if shards.visible and shards.global_position.distance_squared_to(main.player.global_position) < 8100.0:
				shards.rotate_z(delta * 0.12)
	_ride_in()


## The gate of an isle, where its design has a place for it.
func raise(isle: Node3D) -> Node3D:
	var id: String = isle.info["id"]
	if _old.has(id):
		return _old[id]
	var spot: Vector3 = outer.spot(isle, "gate")
	var body := StaticBody3D.new()
	body.name = "Gate"
	body.position = spot
	var landing: Vector3 = outer.spot(isle, "landing")
	body.rotation.y = atan2(spot.x - landing.x, spot.z - landing.z) # one sees it from the front on the way up
	var data := Model.get_model(1.0)
	var look: ShaderMaterial = Model.Looks.of("gate " + id, outer.colours(isle.info))
	var stones := MeshInstance3D.new()
	stones.name = "Stones"
	stones.mesh = data["mesh"]
	stones.material_override = look
	body.add_child(stones)
	var leaves := MeshInstance3D.new()
	leaves.mesh = data["detail"]
	leaves.material_override = look
	leaves.visibility_range_end = 60.0
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(leaves)
	_add_solids(body, data["solids"])
	_add_light(body, 1.0, outer.energy_of(isle.info))
	body.set_meta("gate", id)
	body.set_meta("stones", look)
	main.building.make_usable(body, _text.bind(body), use.bind(body))
	isle.add_child(body)
	_old[id] = body
	_light(body, 1.0 if is_open(id) else 0.0)
	if isle.solid:
		_clear_ground(body)
	else:
		isle.settled.connect(_clear_ground.bind(body))
	return body


## No grass grows through the steps.
func _clear_ground(body: Node3D) -> void:
	main.world.cover_ground("gate %s" % body.get_meta("gate"), body.global_transform, Vector2.ONE * 3.7)
	main.world.cover_ground("gate %s 2" % body.get_meta("gate"), body.global_transform.rotated_local(Vector3.UP, PI * 0.25), Vector2.ONE * 3.7)


static func _add_solids(body: CollisionObject3D, solids: Array) -> void:
	for entry: Dictionary in solids:
		var node := CollisionShape3D.new()
		if entry.has("corners"):
			var hull := ConvexPolygonShape3D.new()
			hull.points = PackedVector3Array(entry["corners"])
			node.shape = hull
		else:
			node.shape = BoxShape3D.new()
			node.shape.size = entry["size"]
			node.transform = Transform3D(entry["basis"], entry["centre"])
		body.add_child(node)


## The field, the splinters around it, a light and a soft beam that is seen from afar.
func _add_light(body: Node3D, size: float, color: Color) -> void:
	var middle := Vector3(0, Model.HIGH * size, 0)
	var field := MeshInstance3D.new()
	field.name = "Field"
	field.mesh = Model.field_mesh()
	field.scale = Vector3.ONE * size
	field.position = middle
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	field.visibility_range_end = 420.0
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://shaders/outer/gate_field.gdshader")
	glow.set_shader_parameter("color", color)
	glow.set_shader_parameter("deep", Color(0.03, 0.05, 0.15).lerp(Color(color.r * 0.10, color.g * 0.10, color.b * 0.16), 0.5))
	field.material_override = glow
	body.add_child(field)
	var shards := MeshInstance3D.new()
	shards.name = "Shards"
	shards.mesh = Model.shards_mesh()
	shards.scale = Vector3.ONE * size
	shards.position = middle
	shards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shards.visibility_range_end = 130.0
	body.add_child(shards)
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.omni_range = 13.0 * size
	lamp.omni_attenuation = 1.2
	lamp.light_specular = 0.3
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 45.0
	lamp.distance_fade_length = 15.0
	lamp.position = middle + Vector3(0, 0.2, -1.5) * size
	body.add_child(lamp)
	var beam := MeshInstance3D.new()
	beam.mesh = _beam()
	beam.position.y = 34.0 + middle.y
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	beam.visibility_range_begin = 26.0
	beam.visibility_range_begin_margin = 14.0
	beam.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	var shine := ShaderMaterial.new()
	shine.shader = preload("res://shaders/effects/light_pillar.gdshader")
	shine.set_shader_parameter("color", color)
	beam.material_override = shine
	if size > 0.9:
		body.add_child(beam)
	else:
		beam.free()
		beam = null
	body.set_meta("field", glow)
	body.set_meta("shards", shards)
	body.set_meta("lamp", lamp)
	if beam:
		body.set_meta("shine", beam)


static var _pillar: CylinderMesh

static func _beam() -> CylinderMesh:
	if _pillar == null:
		_pillar = CylinderMesh.new()
		_pillar.top_radius = 2.6
		_pillar.bottom_radius = 1.3
		_pillar.height = 62.0
		_pillar.radial_segments = 16
		_pillar.rings = 1
		_pillar.cap_top = false
		_pillar.cap_bottom = false
	return _pillar


## Shows a gate as far as it is awake, 0 to 1.
func _light(body: Node3D, awake: float) -> void:
	if not is_instance_valid(body):
		return
	(body.get_meta("field") as ShaderMaterial).set_shader_parameter("awake", awake)
	if body.has_meta("stones"):
		(body.get_meta("stones") as ShaderMaterial).set_shader_parameter("power", lerpf(SLEEPS, 1.0, awake))
	(body.get_meta("shards") as Node3D).visible = awake > 0.02
	(body.get_meta("shards") as Node3D).scale = Vector3.ONE * _size(body) * lerpf(0.7, 1.0, awake)
	var lamp: OmniLight3D = body.get_meta("lamp")
	lamp.visible = awake > 0.02
	lamp.light_energy = 2.2 * awake
	if body.has_meta("shine"):
		var beam: MeshInstance3D = body.get_meta("shine")
		beam.visible = awake > 0.02
		(beam.material_override as ShaderMaterial).set_shader_parameter("strength", 0.20 * awake)


static func _size(body: Node3D) -> float:
	return Model.HOME if body.has_meta("part") else 1.0


# --- Those that the player builds -------------------------------------------

func _enter(body: Node3D) -> void:
	if body in _fresh:
		return
	_fresh.append(body)
	_add_light(body, Model.HOME, Color(0.34, 0.92, 1.0))
	main.building.make_usable(body, _text.bind(body), use.bind(body))
	_light(body, 1.0)
	_mark()


## Those from a save are there without a signal.
func find_all() -> void:
	for part: Node3D in main.building.placed_parts():
		if part.get_meta("part") == PART:
			_enter(part)
	for id: String in _old:
		_light(_old[id], 1.0 if is_open(id) else 0.0)


func _find_fresh() -> void:
	var before := _fresh.size()
	_fresh = _fresh.filter(func(gate: Variant) -> bool: return is_instance_valid(gate) and not gate.is_queued_for_deletion())
	if before != _fresh.size():
		_mark()


func _mark() -> void:
	var gate := gate_of(HOME)
	if gate:
		main.atlas.mark("skygate", gate.global_position, "gate", "Your sky gate")
	else:
		main.atlas.unmark("skygate")


# --- Using them -------------------------------------------------------------

func _text(body: Node3D) -> String:
	if travelling:
		return ""
	if body.has_meta("gate") and not is_open(body.get_meta("gate")):
		return "Wake the gate"
	return "Go through the gate"


func use(body: Node3D) -> void:
	if body.has_meta("gate") and not is_open(body.get_meta("gate")):
		wake(body.get_meta("gate"))
		return
	enter(body)


func enter(body: Node3D) -> void:
	var reason := problem()
	if reason != "":
		main.building.message.emit(reason)
		return
	from_gate = body
	main.hud.open_page(PAGE)


## Which gate this is as a goal, "" for one that was built on an isle.
func name_of(body: Node3D) -> String:
	if body == null:
		return ""
	if body.has_meta("gate"):
		return body.get_meta("gate")
	return HOME if outer.isle_at(body.global_position) == null else ""


## Opens the gate of an isle for good.
func wake(id: String) -> void:
	if is_open(id):
		return
	main.progress.mark("gate " + id)
	main.progress.note("gates opened")
	var title: String = main.discovery.title(id)
	main.progress.learn_once("gate " + id, int(outer.rules["gate"]["knowledge"]), "the gate of %s" % title)
	main.progress.notice.emit("island", title, "The gate is awake. It leads home, and to every gate that you have opened")
	var body: Node3D = _old.get(id)
	if body:
		var tween := create_tween()
		tween.tween_method(func(value: float) -> void: _light(body, value), 0.0, 1.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_burst(body, 0.75, 2.4)
		if main.sound:
			main.sound.play("magic", body.global_position + Vector3.UP * 3.0)
			main.sound.play("tower_use", body.global_position)
		main.player.shake(0.35)
		if main.effects:
			for i in 6:
				main.effects.gather(body.to_global(Vector3(cos(i * PI / 3.0) * 2.6, Model.HIGH + sin(i * PI / 3.0) * 2.6, 0)), "crystal")
	opened.emit(id)


## A flash in the field.
func _burst(body: Node3D, strength: float, seconds: float) -> void:
	if not is_instance_valid(body):
		return
	var glow: ShaderMaterial = body.get_meta("field")
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void: glow.set_shader_parameter("burst", value), 0.0, strength, 0.25)
	tween.tween_method(func(value: float) -> void: glow.set_shader_parameter("burst", value), strength, 0.0, seconds)


## In the saddle the use key means getting off, so one rides into the light.
func _ride_in() -> void:
	var riding: bool = main.player.mount != null and not travelling
	var near := false
	if riding:
		for body: Variant in _old.values() + _fresh:
			if not is_instance_valid(body) or body.has_meta("gate") and not is_open(body.get_meta("gate")):
				continue
			var local: Vector3 = body.to_local(main.player.global_position)
			var size := _size(body)
			if local.length() > 9.0:
				continue
			near = true
			if absf(local.z) < 0.9 * size + float(main.player.mount.radius()) + 0.7 and absf(local.x) < 2.0 * size and local.y > -0.5 and local.y < 5.0 * size:
				if _left and main.hud._open_page == "":
					_left = false
					enter(body)
			elif local.length() > 5.5 * size:
				_left = true
	if near != _hinted and main.hud:
		_hinted = near
		main.hud.set_rows("gate", [["", "Ride into the light to go through the gate", 0, "", false]] if near else [])


# --- The journey ------------------------------------------------------------

## Goes to "home" or an isle. `paid` = to an isle whose gate sleeps, for a price.
func travel(to: String, paid := false) -> bool:
	var reason := problem()
	if reason == "" and not paid and not is_open(to):
		reason = "This gate still sleeps"
	if reason == "" and paid and not main.progress.pay(price()):
		reason = "Not enough %s" % main.progress.have(price())
	if reason != "":
		main.building.message.emit(reason)
		return false
	travelling = true
	_go(to, paid)
	return true


func _go(to: String, paid: bool) -> void:
	var player: CharacterBody3D = main.player
	var isle: Node3D = main.discovery.island(to) if to != HOME else null
	var friends := _companions()
	player.asleep = true
	player._shield = 4.0
	if is_instance_valid(from_gate):
		_burst(from_gate, 1.0, 1.4)
	if main.sound:
		main.sound.play("magic")
		main.sound.play("tower_use")
	var color: Color = outer.energy_of(isle.info) if isle else Color(0.34, 0.92, 1.0)
	if _passage:
		await _passage.cover(color, "An unknown isle" if paid and not main.progress.has("discovered " + to) else main.discovery.title(to))
	var place := await _ready_at(to, paid)
	player._shield = 4.0
	player.velocity = Vector3.ZERO
	var mount: Node3D = player.mount
	player.flying = false
	player.global_position = place.origin
	player._previous_position = place.origin
	player._safe = place.origin
	if mount:
		mount.global_position = place.origin
		player.riding.yaw = place.basis.get_euler().y
	player._pivot.rotation = Vector3(-0.12, place.basis.get_euler().y, 0.0)
	player._pivot.snap()
	main.discovery._wait = 0.0
	_left = false
	for i in 4: # until it stands and the friends have ground
		await get_tree().physics_frame
	for friend: Node3D in friends:
		if is_instance_valid(friend):
			friend.calm_down()
			friend._catch_up()
	from_gate = null
	player.asleep = false
	travelling = false
	var body := gate_of(to)
	if body and is_open(to):
		_burst(body, 0.9, 1.6)
	if main.sound:
		main.sound.play("magic", place.origin)
	arrived.emit(to)
	if _passage:
		await _passage.uncover()
	if main.save_game:
		main.save_game.save()


## Friends that go where the player goes.
func _companions() -> Array:
	return main.creatures.friends().filter(func(c: Node3D) -> bool:
		return c.alive() and not c.ridden and c.r.task in ["follow", "defend", "passive"] and c.global_position.distance_to(main.player.global_position) < 160.0)


## Completes the land there and finds the place in front of the gate, or the landing place where the gate still sleeps.
func _ready_at(to: String, paid: bool) -> Transform3D:
	if to == HOME:
		await get_tree().physics_frame
		return home_place()
	var isle: Node3D = main.discovery.island(to)
	if not isle.solid:
		isle.land.pace = 14.0 # nobody sees anything now
		isle.land.complete()
		var began := Time.get_ticks_msec()
		while not isle.solid:
			if Time.get_ticks_msec() - began > 9000:
				isle.land.finish()
			await get_tree().process_frame
		isle.land.pace = isle.land.STEP_MSEC
	var body := raise(isle)
	for i in 3: # until the physics engine knows it
		await get_tree().physics_frame
	return outer.landing(isle) if paid and not is_open(to) else before(body)


## In front of a gate, looking away from it.
func before(body: Node3D) -> Transform3D:
	var size := _size(body)
	for z: float in [-3.4, 3.4]:
		for x: float in [0.0, 1.3, -1.3]:
			var at: Vector3 = main.survival.bed._stand(body.to_global(Vector3(x, Model.FLOOR + 0.1, z) * size), 1.6)
			if at.is_finite():
				var way := body.global_basis.z * signf(z)
				return Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), at + Vector3.UP * 0.05)
	return Transform3D(body.global_basis.orthonormalized(), body.to_global(Vector3(0, 0.6, -5.6 * size)))


func home_place() -> Transform3D:
	var gate := gate_of(HOME)
	return before(gate) if gate else Transform3D(Basis.IDENTITY, main.player.spawn_point)
