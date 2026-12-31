extends Node3D
## The weapons of the player: which there are (data/weapons.json), attacks, harm and shots.
##
## creatures.gd says every step what stands in front of the player and draws the hints; what happens with a click is
## decided here. A weapon that is selected in the hotbar attacks with the left button, also into the air. Without one,
## the best blade comes to the hand by itself when something dangerous is near, and bare hands work as well.
## Friends are never hurt. Peaceful and dazed creatures are only hurt when the player aims at them with a selected weapon.

const Controls = preload("res://scripts/core/controls.gd")
const Gfx = preload("res://scripts/core/gfx.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Shapes = preload("res://scripts/weapons/weapon_shapes.gd")
const Weather = preload("res://scripts/sky/weather.gd")
const Creature = preload("res://scripts/creatures/creature.gd")

const PATH := "res://data/weapons.json"
const TIRED := 0.5 ## harm of a blow without enough stamina
const EARLY := 0.22 ## seconds that a click is remembered before the next blow is possible
const SPARED := 1.3 ## seconds in which a creature that has just given up is not hit by the next click
const SHOTS := 14
const GLOW := 0.32 ## seconds that a bolt of light glows where it hit
const STICKS := 3.0 ## seconds that a bolt with a shaft stays where it hit
const BLAZE := 0.09 ## seconds of the light at the muzzle
const TRAIL := 26 ## places that the light behind a weapon remembers
const TRAIL_TIME := 0.20
const SWEEPS := ["slash", "cleave"] ## poses that go to and fro

var main: Node
var rules := {} ## id -> entry of data/weapons.json
var drawn := "" ## what the player has just fought with; it stays in the hand for a moment

var _creatures: Node3D
var _building: Node3D
var _player: CharacterBody3D
var _rest := 0.0
var _clicked := 0.0
var _shown_for := 0.0
var _back := false # blows go to and fro
var _dazed_since := {} # creature -> time at which it gave up
var _time := 0.0
var _trail: MeshInstance3D
var _trail_places: Array[Dictionary] = [] # { tip, base, at }
var _trail_left := 0.0
var _trail_of := {}
var _shots: Array[Dictionary] = []
var _count: AmmoCount
var _charge := 1.0 ## of the crystal in the weapon that shoots: 0 = without ammunition, 1 = ready
var _heat := 0.0 # the crystals flare up: at a shot or a hit, and a little when the next shot is ready
var _shown := "" # weapon that is in the hand
var _string := 1.0 # of a crossbow: 1 = drawn
var _loaded := 0.0
var _last_hand := Transform3D.IDENTITY
var _drift := Vector3.ZERO # of ribbons
var _lamp: OmniLight3D # a blade that shines warms the night around it
var _blaze: Node3D
var _blaze_left := 0.0
var _blaze_way := Vector3.FORWARD # of the last shot: the arm already gives way when it leaves


func setup(game: Node) -> void:
	main = game
	_creatures = main.creatures
	_building = main.building
	_player = main.player
	for entry: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(PATH)):
		rules[entry["id"]] = entry
		if Shapes.has(entry["id"]):
			Props.hand_models[entry["id"]] = Shapes.mesh.bind(entry["id"])
	for id: String in Shapes.models().keys() + ["bolt"]: # rendered from the models, see tests/pictures/make_weapon_icons.gd
		Style.more_art[id] = ""
		Style._icons[id] = load("res://assets/icons/%s.png" % id)
	if _creatures:
		_creatures.weapons = self


## The interface is there now, and everything can be added to it: see add_page(), add_bar(), add_display(), set_rows()
## in hud.gd.
func join(hud: Node) -> void:
	_count = AmmoCount.new()
	hud.add_display(_count)


## Draws every weapon once, out of sight, or the picture would stop when the first one is drawn.
func _prewarm() -> void:
	var samples: Array[MeshInstance3D] = []
	for id: String in Shapes.models():
		var sample := MeshInstance3D.new()
		sample.mesh = Shapes.mesh(id)
		sample.layers = 2 # like the player
		sample.extra_cull_margin = 500.0
		sample.position = Vector3(0, -60, 0)
		sample.scale = Vector3.ONE * 0.01
		add_child(sample)
		samples.append(sample)
	for i in 4:
		await get_tree().process_frame
	for sample in samples:
		sample.queue_free()


func _ready() -> void:
	_prewarm()
	_trail = _light(ImmediateMesh.new(), 1.0)
	add_child(_trail)
	var tail := QuadMesh.new()
	tail.size = Vector2(1.7, 0.16)
	tail.center_offset = Vector3(0.85, 0, 0)
	for i in SHOTS:
		var node := MeshInstance3D.new()
		node.top_level = true
		node.visible = false
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for turn in 2: # two crossed ribbons
			var ribbon := _light(tail, 0.0)
			ribbon.top_level = false
			ribbon.visible = true
			ribbon.basis = Basis(Vector3.BACK, turn * PI * 0.5) * Basis(Vector3.UP, -PI * 0.5)
			ribbon.material_override.set_shader_parameter("strength", 0.62)
			node.add_child(ribbon)
		var halo := _glow(0.46)
		node.add_child(halo)
		add_child(node)
		_shots.append({ "node": node, "halo": halo, "on": false, "stuck": 0.0 })
	_blaze = _glow(0.42)
	_blaze.top_level = true
	_blaze.visible = false
	var ray := QuadMesh.new()
	ray.size = Vector2(0.46, 0.15)
	ray.center_offset = Vector3(0.23, 0, 0)
	for turn in 2:
		var ribbon := _light(ray, 0.0)
		ribbon.top_level = false
		ribbon.visible = true
		ribbon.basis = Basis(Vector3.FORWARD, turn * PI * 0.5) * Basis(Vector3.UP, PI * 0.5)
		ribbon.material_override.set_shader_parameter("color", Color(0.12, 0.74, 1.0))
		ribbon.material_override.set_shader_parameter("strength", 0.7)
		_blaze.add_child(ribbon)
	add_child(_blaze)
	_lamp = OmniLight3D.new()
	_lamp.omni_range = 3.2
	_lamp.light_color = Color(1.0, 0.62, 0.26)
	_lamp.light_specular = 0.0
	_lamp.top_level = true
	_lamp.visible = false
	add_child(_lamp)
	if _building:
		_building.crafted.connect(_on_crafted)


func _light(mesh: Mesh, rim: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = ShaderMaterial.new()
	node.material_override.shader = load("res://shaders/effects/fx_trail.gdshader")
	node.material_override.set_shader_parameter("rim", rim)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	node.visible = false
	return node


## A round light that faces the camera, with a white middle.
func _glow(width: float) -> MeshInstance3D:
	var node: MeshInstance3D = Weather.glow(width, Color(0.10, 0.74, 1.0, 0.85))
	(node.material_override as ShaderMaterial).set_shader_parameter("core", 0.55)
	return node


# --- Which weapon -----------------------------------------------------------

## The weapon that is selected in the hotbar, or "".
func held() -> String:
	if _player.mount != null:
		return ""
	var id: String = _building.held_item()
	return id if rules.has(id) and _building.count(id) > 0 else ""


## The best thing for close fighting that the player owns.
func best() -> String:
	var found := "fist"
	for id: String in rules:
		if rules[id]["kind"] == "melee" and (id == "fist" or _building.count(id) > 0) and _worth(id) > _worth(found):
			found = id
	return found


func _worth(id: String) -> float:
	return float(rules[id]["harm"]) / float(rules[id]["pause"])


## What a click would be done with.
func ready_one() -> String:
	var id := held()
	return id if id != "" else best()


func ranged(id: String) -> bool:
	return rules.has(id) and rules[id]["kind"] == "ranged"


func reach(id: String) -> float:
	return float(rules[id]["reach"])


## What the player shows in the hand while nothing else is held.
func in_hand(danger: bool) -> String:
	if _shown_for > 0.0:
		return drawn
	var id := best()
	return id if danger and id != "fist" else ""


## Shots that are left for a weapon; -1 when it needs none.
func shots_left(id: String) -> int:
	return _building.count(rules[id]["uses"]) if rules[id].has("uses") else -1


## A new weapon goes to a free place of the hotbar.
func _on_crafted(id: String) -> void:
	if not rules.has(id):
		return
	for entry: Dictionary in _building.hotbar:
		if entry.get("id") == id:
			return
	var free := -1
	for i in _building.hotbar.size():
		var entry: Dictionary = _building.hotbar[i]
		if rules.has(entry.get("id", "")) and _building.count(entry["id"]) < 1: # it was made of this one
			free = i
			break
		if free < 0 and entry.is_empty():
			free = i
	_building.assign(free, id)


# --- Attacking --------------------------------------------------------------

## Once per step on foot, from creatures.gd: `near` is the dangerous creature in front of the player, `aimed` the one that
## the player looks at. Both may be null.
func step(near: Creature, aimed: Creature) -> void:
	var id := ready_one()
	if Input.is_action_just_pressed("break_block"):
		_clicked = EARLY
	if _clicked <= 0.0 or _rest > 0.0:
		return
	if held() == "" and near == null:
		_clicked = 0.0
		return
	_clicked = 0.0
	attack(id, _meant(aimed))


## A peaceful or dazed creature that the player clearly aims at.
func _meant(aimed: Creature) -> Creature:
	if held() == "" or aimed == null or aimed.tamed() or not aimed.alive() or aimed.dangerous():
		return null
	return null if aimed.dazed() and _time - float(_dazed_since.get(aimed.get_instance_id(), -99.0)) < SPARED else aimed


## It has given up: the clicks that were still meant for the fight do not hit it. Called by creatures.gd.
func spare(c: Creature) -> void:
	if _dazed_since.size() > 40:
		_dazed_since.clear()
	_dazed_since[c.get_instance_id()] = _time


## One blow or shot. `meant` is a peaceful creature that is hit as well.
func attack(id: String, meant: Creature = null) -> void:
	var rule: Dictionary = rules[id]
	if shots_left(id) == 0:
		_rest = 0.5
		_heat = 0.16 # it only flickers
		_creatures.message.emit("No %s left. A workbench makes more" % String(_building.item(rule["uses"])["name"]).to_lower())
		return
	_rest = float(rule["pause"])
	var price := float(rule["stamina"])
	var strength := 1.0 if _player.stamina >= price else TIRED
	if price > 0.0:
		_player.spend(price)
	drawn = id if id != "fist" else ""
	_shown_for = 1.2 if id != "fist" else 0.0
	var pose: String = rule["pose"]
	if pose in SWEEPS:
		_back = not _back
		pose = pose + "_back" if _back else pose
	_player.play_action(pose)
	_steer()
	if pose != "gather" and rule["kind"] == "melee":
		_begin_trail(rule)
	await get_tree().create_timer(float(rule["wait"]), false, true).timeout
	if not is_inside_tree() or _player.mount != null or _player.health <= 0.0:
		return
	if rule["kind"] == "ranged":
		_shoot(rule, strength)
	else:
		_strike(rule, strength, meant if is_instance_valid(meant) else null)


func _strike(rule: Dictionary, strength: float, meant: Creature) -> void:
	var victims := in_arc(rule, meant)
	for victim in victims:
		var way: Vector3 = ((victim.global_position - _player.global_position) * Vector3(1, 0, 1)).normalized()
		var at := victim.middle() - way * victim.radius() * 0.6 if not victim.apart else victim.hit_place(_player.global_position + Vector3.UP, float(rule["reach"]))
		_blow(rule, strength, victim, way, at)
		_burst(rule, at, way)
	if not victims.is_empty():
		_player.shake(0.10)
		_heat = 1.0 # the energy surges


## Everyone that a blow reaches now, the nearest first.
func in_arc(rule: Dictionary, meant: Creature = null) -> Array[Creature]:
	var list: Array[Creature] = []
	var camera: Camera3D = _player.get_camera()
	if camera == null:
		return list
	var chest := _player.global_position + Vector3.UP
	var ahead := (-camera.global_basis.z * Vector3(1, 0, 1)).normalized()
	var narrow := cos(deg_to_rad(float(rule["arc"]) * 0.5))
	var gaps := {}
	for c: Creature in _creatures.all:
		if not c.dangerous() or c.buried:
			continue
		var centre := c.middle() if not c.apart else c.near_part(chest)
		var to := centre - chest
		var gap := _gap(c, chest)
		var flat := to * Vector3(1, 0, 1)
		if gap > float(rule["reach"]) or flat.length() > (c.radius() if not c.apart else 0.3) + 0.5 and flat.normalized().dot(ahead) < narrow:
			continue
		if not _creatures._ray(chest, centre).is_empty() and not _creatures._ray(chest, c.middle() + Vector3.UP * float(c.info["size"][1]) * 0.4).is_empty():
			continue
		gaps[c] = gap
		list.append(c)
	if list.is_empty() and meant != null and meant.alive() and not meant.tamed() and _gap(meant, chest) <= float(rule["reach"]):
		list.append(meant)
	list.sort_custom(func(a: Creature, b: Creature) -> bool: return gaps.get(a, 0.0) < gaps.get(b, 0.0))
	if list.size() > int(rule["most"]):
		list.resize(int(rule["most"]))
	return list


## Metres of air between somebody's chest and a creature.
func _gap(c: Creature, chest: Vector3) -> float:
	if c.apart:
		return maxf(c.near_part(chest).distance_to(chest) - 0.25, 0.0)
	return minf((c.middle() - chest).length() - c.radius(), (c.global_position - _player.global_position).length() - c.radius())


## Whether a blow with this would reach it, for the hint.
func reaches(id: String, c: Creature) -> bool:
	return ranged(id) or _gap(c, _player.global_position + Vector3.UP) <= reach(id)


## Sparks in the colour of the weapon, and its light for a moment.
func _burst(rule: Dictionary, at: Vector3, way: Vector3) -> void:
	if main.effects and rule.has("sparks"):
		main.effects.zap(at, 1.0, 1.4 if rule["sparks"] == "blaze" else 0.0, rule["sparks"], way)


func _blow(rule: Dictionary, strength: float, victim: Creature, way: Vector3, at: Vector3) -> void:
	_creatures.struck.emit(at)
	if victim.apart:
		victim.struck_at = at
	victim.hurt(float(rule["harm"]) * strength * (1.0 + (main.bosses.more_harm() if main.bosses else 0.0)), _player.global_position, _player)
	var push := float(rule["push"]) * strength
	if push > 0.0 and victim.alive() and not victim.dazed():
		victim.throw(way * push + Vector3.UP * push * 0.4)


# --- Shots ------------------------------------------------------------------

func _shoot(rule: Dictionary, strength: float) -> void:
	if _building.count(rule["uses"]) < 1:
		return
	var aim := aim_point(float(rule["reach"]))
	if aim.is_empty():
		return
	_building.inventory[rule["uses"]] -= 1
	_building.inventory_changed.emit()
	var shot := _free_shot()
	var node: MeshInstance3D = shot["node"]
	var from := _muzzle(rule)
	var to: Vector3 = aim["at"]
	var way := (to - from).normalized()
	if way.length_squared() < 0.5 or way.dot(aim["way"]) < 0.2: # something stands between the hand and the crosshair
		way = aim["way"]
	node.mesh = Shapes.bolt(rule["id"])
	for child: MeshInstance3D in node.get_children():
		child.visible = true
		if child != shot["halo"]:
			child.material_override.set_shader_parameter("color", Color.html(rule["color"]))
	shot["halo"].scale = Vector3.ONE * 0.75
	shot.merge({ "on": true, "stuck": 0.0, "speed": way * float(rule["speed"]), "left": float(rule["reach"]) / float(rule["speed"]),
			"rule": rule, "strength": strength, "meant": _meant(aim["who"]), "age": 0.0 }, true)
	node.global_transform = Transform3D(_along(way), from)
	node.visible = true
	_player.shake(0.06)
	_charge = 0.0
	_heat = 1.0
	_loaded = 0.0
	_blaze_left = BLAZE
	_blaze_way = way
	_draw_blaze()
	if main.effects:
		main.effects.zap(from, 0.5, 0.7)


func _free_shot() -> Dictionary:
	var oldest := _shots[0]
	for shot in _shots:
		if not shot["on"] and shot["stuck"] <= 0.0:
			return shot
		if not shot["on"] and (oldest["on"] or shot["stuck"] < oldest["stuck"]):
			oldest = shot
	return oldest


static func _along(way: Vector3) -> Basis:
	return Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)


## The front end of the weapon, or the chest when that is inside a wall.
func _muzzle(rule: Dictionary) -> Vector3:
	var chest := _player.global_position + Vector3.UP * 1.25
	var hand := _hand()
	var front := Shapes.front(rule["id"])
	var at := hand * front if hand != Transform3D.IDENTITY else chest
	if at.distance_to(chest) > 1.8 or not _creatures._ray(chest, at).is_empty():
		return chest
	return at


func _hand() -> Transform3D:
	var tool: MeshInstance3D = _player._model._tool if _player._model else null
	return tool.global_transform if tool != null and tool.is_inside_tree() else Transform3D.IDENTITY


## What is under the crosshair: { at, way, who }. `who` is the wild creature there, or null.
func aim_point(far: float) -> Dictionary:
	var camera: Camera3D = _player.get_camera()
	if camera == null:
		return {}
	var way := -camera.global_basis.z
	var eye := camera.global_position
	var from := eye + way * maxf((_player.global_position + Vector3.UP - eye).dot(way) + 0.35, 0.0) # nothing behind the player
	var to := from + way * far
	var hit: Dictionary = _creatures._ray(from, to)
	if not hit.is_empty():
		to = hit["position"]
	var who: Creature = null
	var least := 1.0
	for c: Creature in _creatures.all:
		if c.tamed() or not c.alive() or c.buried:
			continue
		var t := meets(c, from, to, 0.15)
		if t < least:
			least = t
			who = c
	return { "at": from.lerp(to, least) if who else to, "way": way, "who": who }


## Where on the way from `a` to `b` a creature is touched first (0..1), or 2. It is an egg as tall and wide as the creature.
static func meets(c: Creature, a: Vector3, b: Vector3, extra := 0.0) -> float:
	if c.apart:
		return c.met(a, b, extra)
	var tall := float(c.info["size"][1]) * c._scale
	var size := Vector3(maxf(c.radius(), 0.25) * 1.15 + extra, tall * 0.55 + extra, maxf(c.radius(), 0.25) * 1.15 + extra)
	var centre := c.global_position + Vector3.UP * lerpf(tall * 0.5, float(c.info["size"][2]) * c._scale, 0.5)
	var from := (a - centre) / size
	var way := (b - a) / size
	var p := way.length_squared()
	if from.length_squared() <= 1.0:
		return 0.0
	if p < 0.000001:
		return 2.0
	var q := from.dot(way)
	var under := q * q - p * (from.length_squared() - 1.0)
	if under < 0.0:
		return 2.0
	var t := (-q - sqrt(under)) / p
	return t if t >= 0.0 and t <= 1.0 else 2.0


func _move_shots(delta: float) -> void:
	for shot in _shots:
		var node: MeshInstance3D = shot["node"]
		if shot["stuck"] > 0.0:
			shot["stuck"] -= delta
			shot["halo"].scale = Vector3.ONE * maxf(sin(PI * clampf(1.0 - shot["age"] / GLOW, 0.0, 1.0) * 0.85), 0.01) * 1.9
			shot["age"] += delta
			if shot["stuck"] <= 0.0 and not shot["on"]:
				node.visible = false
		if not shot["on"]:
			continue
		shot["age"] += delta
		var from := node.global_position
		var to: Vector3 = from + shot["speed"] * delta
		var hit: Dictionary = _creatures._ray(from, to)
		if not hit.is_empty():
			to = hit["position"]
		var victim: Creature = null
		var least := 1.5
		for c: Creature in _creatures.all: # friends and peaceful ones let it pass
			if c.tamed() or c.buried or not c.alive() or not c.dangerous() and not is_same(c, shot["meant"]):
				continue
			var t := meets(c, from, to)
			if t < least:
				least = t
				victim = c
		var way: Vector3 = shot["speed"].normalized()
		var tail := clampf(shot["age"] * float(shot["rule"]["speed"]) / 1.7, 0.05, 1.0)
		for ribbon: MeshInstance3D in node.get_children():
			if ribbon != shot["halo"]:
				ribbon.scale.x = tail
		if victim != null:
			_end_shot(shot, from.lerp(to, least) - way * 0.12, false)
			_blow(shot["rule"], shot["strength"], victim, (way * Vector3(1, 0, 1)).normalized(), from.lerp(to, least))
			continue
		node.global_position = to
		shot["left"] -= delta
		if not hit.is_empty():
			_end_shot(shot, to - way * 0.12, Shapes.models()[shot["rule"]["id"]].has("bolt"))
			_creatures.dust.emit(to, false)
		elif shot["left"] <= 0.0:
			shot["on"] = false
			node.visible = false


## Sparks, and the light swells up and goes out. A bolt with a shaft sticks there for a moment.
func _end_shot(shot: Dictionary, at: Vector3, sticks: bool) -> void:
	var node: MeshInstance3D = shot["node"]
	shot["on"] = false
	shot["age"] = 0.0
	shot["stuck"] = STICKS if sticks else GLOW
	if not sticks:
		node.mesh = null
	node.global_position = at
	for child: Node3D in node.get_children():
		child.visible = child == shot["halo"]
	if main and main.effects:
		main.effects.zap(at, 1.0, 0.0, shot["rule"]["sparks"], -(shot["speed"] as Vector3).normalized())


## How many shots are in the air, for tests and pictures.
func flying() -> int:
	return _shots.filter(func(shot: Dictionary) -> bool: return shot["on"]).size()


# --- The light behind a weapon ----------------------------------------------

func _begin_trail(rule: Dictionary) -> void:
	_trail_places.clear()
	_trail_left = float(rule["wait"]) + 0.16
	_trail_of = rule
	_trail.material_override.set_shader_parameter("color", Color.html(rule["color"]))
	_trail.material_override.set_shader_parameter("rim", 1.0 if rule["pose"] in SWEEPS else 0.0)


func _draw_trail(delta: float) -> void:
	_trail_left -= delta
	var hand := _hand()
	var since := float(_trail_of["wait"]) + 0.16 - _trail_left
	if _trail_left > 0.0 and hand != Transform3D.IDENTITY and since > (0.05 if _trail_of["pose"] in SWEEPS else float(_trail_of["wait"]) - 0.11):
		var tip := hand * Vector3(0, 0, -float(_trail_of["length"]))
		var base := hand * Vector3(0, 0, -float(_trail_of["length"]) * 0.30)
		if _trail_places.size() > 1 and tip.distance_to(_trail_places[1]["tip"]) < 0.05: # many pictures per second need no more places
			_trail_places.pop_front()
		_trail_places.push_front({ "tip": tip, "base": base, "at": _time })
	while not _trail_places.is_empty() and (_trail_places.size() > TRAIL or _time - float(_trail_places.back()["at"]) > TRAIL_TIME):
		_trail_places.pop_back()
	var mesh: ImmediateMesh = _trail.mesh
	mesh.clear_surfaces()
	_trail.visible = _trail_places.size() > 1
	if not _trail.visible:
		return
	_trail.global_transform = Transform3D.IDENTITY
	var stab: bool = _trail_of["pose"] == "stab"
	var eye := get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() else Vector3.ZERO
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var count := _trail_places.size()
	for i in count - 1:
		for part in 4:
			if part == 0 and i > 0:
				continue
			var t := part / 3.0
			var now: Array[Vector3] = []
			for key: String in ["tip", "base"]: # a round way through the places
				now.append((_trail_places[i][key] as Vector3).cubic_interpolate(_trail_places[i + 1][key], _trail_places[maxi(i - 1, 0)][key], _trail_places[mini(i + 2, count - 1)][key], t))
			if stab: # it moves along itself: a streak that faces the camera
				var across: Vector3 = (_trail_places[0]["tip"] - _trail_places[-1]["tip"]).cross(now[0] - eye).normalized() * 0.11
				now = [now[0] + across, now[0] - across]
			var age := clampf((_time - lerpf(_trail_places[i]["at"], _trail_places[i + 1]["at"], t)) / TRAIL_TIME, 0.0, 1.0)
			mesh.surface_set_uv(Vector2(age, 1.0))
			mesh.surface_add_vertex(now[0])
			mesh.surface_set_uv(Vector2(age, 0.0))
			mesh.surface_add_vertex(now[1])
	mesh.surface_end()


# --- The weapon in the hand --------------------------------------------------

## Its crystals: they flare with a shot or a hit. One that shoots is dim after a shot, fills up until the next one is
## possible, and flares once when it is ready. Without ammunition it stays dark, and nothing lies in a crossbow.
func _tend_weapon(delta: float) -> void:
	_heat = maxf(_heat - delta * (6.0 if _heat > 0.3 else 1.4), 0.0)
	_blaze_left -= delta
	_draw_blaze()
	var tool: MeshInstance3D = _player._model.tool_node() if _player and _player._model else null
	var id := ""
	if tool != null and tool.mesh != null and tool.mesh.has_meta("hold"):
		id = _shown if _shown != "" and Shapes.mesh(_shown) == tool.mesh else _which(tool.mesh)
	if id != _shown:
		_shown = id
		_last_hand = tool.global_transform if id != "" else Transform3D.IDENTITY
		_drift = Vector3.ZERO
		_charge = 1.0
		_loaded = 1.0
		_heat = minf(_heat, 0.3)
	_shine(id, tool)
	if id == "":
		return
	var look := Shapes.material(id)
	look.set_shader_parameter("flash", _heat)
	if ranged(id):
		var before := _charge
		var empty := shots_left(id) == 0
		_charge = maxf(_charge - delta * 2.5, 0.0) if empty else minf(_charge + delta / (float(rules[id]["pause"]) - float(rules[id]["wait"])), 1.0)
		if before < 1.0 and _charge >= 1.0:
			_heat = maxf(_heat, 0.3)
		look.set_shader_parameter("charge", _charge * _charge * (3.0 - 2.0 * _charge))
		if Shapes.models()[id].has("pull"):
			var drawn_now := 0.0 if empty else smoothstep(0.30, 0.90, _charge)
			if _charge < 0.25 and not empty: # it trembles after the shot
				drawn_now = -0.10 * cos(_charge * 95.0) * (1.0 - _charge * 4.0)
			_string = lerpf(_string, drawn_now, 1.0 - exp(-90.0 * delta))
			_loaded = move_toward(_loaded, 1.0 if _charge >= 0.98 and not empty else 0.0, delta * (9.0 if _charge >= 0.98 else 60.0))
			look.set_shader_parameter("pulled", _string)
			look.set_shader_parameter("loaded", _loaded)
	elif Shapes.models()[id].has("ribbon"): # they stay behind when the weapon moves, and hang down
		var hand := tool.global_transform
		var tip := Vector3(0, -0.05, -float(rules[id]["length"]) * 0.6)
		var speed := (hand * tip - _last_hand * tip) / maxf(delta, 0.001)
		_last_hand = hand
		var goal := hand.basis.inverse() * (-speed * 0.035 + Vector3.DOWN * 0.05).limit_length(0.20)
		_drift = _drift.lerp(goal, 1.0 - exp(-9.0 * delta))
		look.set_shader_parameter("drift", _drift)


func _which(mesh: Mesh) -> String:
	for id: String in Shapes.models():
		if Shapes.mesh(id) == mesh:
			return id
	return ""


## A little warm light around a blade that burns, only at night and not with the low graphics.
func _shine(id: String, tool: MeshInstance3D) -> void:
	var strength := float(Shapes.models()[id].get("lamp", 0.0)) if id != "" else 0.0
	if strength > 0.0:
		strength *= main.atmosphere.night_amount() if main.atmosphere else 0.0
		if Gfx.instance != null and Gfx.instance.preset == "low":
			strength = 0.0
	_lamp.visible = strength > 0.02
	if _lamp.visible:
		_lamp.light_energy = strength * (1.0 + 0.12 * sin(_time * 2.3) + _heat)
		_lamp.global_position = tool.global_transform * Vector3(0, 0, -float(rules[id]["length"]) * 0.55)


## The barrel follows the crosshair as long as the arm is up.
func _steer() -> void:
	var body: Node3D = _player._model
	if body and body.aims() and ranged(ready_one()):
		var aim := aim_point(reach(ready_one()))
		if not aim.is_empty():
			body.aim_at(aim["at"])


func _draw_blaze() -> void:
	_blaze.visible = _blaze_left > 0.0
	var hand := _hand()
	if _blaze.visible and hand != Transform3D.IDENTITY and ranged(_shown):
		var left := _blaze_left / BLAZE
		_blaze.global_transform = Transform3D(Basis.looking_at(_blaze_way, Vector3.UP if absf(_blaze_way.y) < 0.98 else Vector3.RIGHT) * (0.55 + 0.6 * left), hand * Shapes.front(_shown))


# --- Every frame ------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_rest -= delta
	_clicked -= delta


func _process(delta: float) -> void:
	_time += delta
	_shown_for -= delta
	_move_shots(delta)
	_steer()
	_tend_weapon(delta)
	if _trail_left > 0.0 or not _trail_places.is_empty():
		_draw_trail(delta)
	if _count:
		var id := held()
		var left := shots_left(id) if id != "" and Controls.active() and not _building.busy else -1
		_count.show_count(left, rules[id]["uses"] if left >= 0 else "")


# --- Saving -----------------------------------------------------------------

## Weapons and their shots are things of the inventory, so there is nothing of its own to keep.
func save_data() -> Dictionary:
	return {}


## Called with {} for a home that has nothing of this yet.
func load_data(_data: Dictionary) -> void:
	for shot in _shots:
		shot["on"] = false
		shot["stuck"] = 0.0
		shot["node"].visible = false


# --- How many shots are left ------------------------------------------------

## A small number below the crosshair while a weapon that shoots is held.
class AmmoCount extends HBoxContainer:
	var _icon: TextureRect
	var _number: Label
	var _shown := -1
	var _what := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		add_theme_constant_override("separation", 4)
		_icon = Style.picture(null, 22.0)
		add_child(_icon)
		_number = Style.outline(Style.label("", Style.BODY, Style.TEXT, 700))
		add_child(_number)

	func place(area: Vector2) -> void:
		size = Vector2.ZERO
		position = (area * 0.5 + Vector2(-get_combined_minimum_size().x * 0.5, 26.0)).round()

	func show_count(left: int, what: String) -> void:
		if left == _shown and what == _what:
			return
		_shown = left
		_what = what
		visible = left >= 0
		if not visible:
			return
		_icon.texture = Style.resource_icon(what)
		_number.text = str(left)
		_number.add_theme_color_override("font_color", Style.DANGER if left == 0 else Style.TEXT)
		place((get_parent() as Control).size)
