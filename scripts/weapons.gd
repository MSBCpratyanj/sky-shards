extends Node3D
## The weapons of the player: which there are (data/weapons.json), attacks, harm and shots.
##
## creatures.gd says every step what stands in front of the player and draws the hints; what happens with a click is
## decided here. A weapon that is selected in the hotbar attacks with the left button, also into the air. Without one,
## the best blade comes to the hand by itself when something dangerous is near, and bare hands work as well.
## Friends are never hurt. Peaceful and dazed creatures are only hurt when the player aims at them with a selected weapon.

const Controls = preload("res://scripts/controls.gd")
const Style = preload("res://scripts/hud_style.gd")
const Props = preload("res://scripts/world_props.gd")
const Models = preload("res://scripts/weapon_models.gd")
const Creature = preload("res://scripts/creatures/creature.gd")

const PATH := "res://data/weapons.json"
const TIRED := 0.5 ## harm of a blow without enough stamina
const EARLY := 0.22 ## seconds that a click is remembered before the next blow is possible
const SPARED := 1.3 ## seconds in which a creature that has just given up is not hit by the next click
const SHOTS := 14
const TRAIL := 26 ## places that the light behind a weapon remembers
const TRAIL_TIME := 0.20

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


func setup(game: Node) -> void:
	main = game
	_creatures = main.creatures
	_building = main.building
	_player = main.player
	for entry: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(PATH)):
		rules[entry["id"]] = entry
		if Models.ART.has(entry["id"]):
			Props.hand_models[entry["id"]] = Models.weapon.bind(entry["id"])
	for id: String in Models.ART:
		Style.more_art[id] = Models.ART[id]
	if _creatures:
		_creatures.weapons = self


## The interface is there now, and everything can be added to it: see add_page(), add_bar(), add_display(), set_rows()
## in hud.gd.
func join(hud: Node) -> void:
	_count = AmmoCount.new()
	hud.add_display(_count)


func _ready() -> void:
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
			node.add_child(ribbon)
		add_child(node)
		_shots.append({ "node": node, "on": false, "stuck": 0.0 })
	if _building:
		_building.crafted.connect(_on_crafted)


func _light(mesh: Mesh, rim: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = ShaderMaterial.new()
	node.material_override.shader = load("res://shaders/fx_trail.gdshader")
	node.material_override.set_shader_parameter("rim", rim)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	node.visible = false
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
		_creatures.message.emit("No %s left. A workbench makes more" % String(_building.item(rule["uses"])["name"]).to_lower())
		return
	_rest = float(rule["pause"])
	var price := float(rule["stamina"])
	var strength := 1.0 if _player.stamina >= price else TIRED
	if price > 0.0:
		_player.refresh(-minf(price, _player.stamina))
	drawn = id if id != "fist" else ""
	_shown_for = 1.2 if id != "fist" else 0.0
	var pose: String = rule["pose"]
	if pose == "slash":
		_back = not _back
		pose = "slash_back" if _back else "slash"
	_player.play_action(pose)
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
		var at := victim.middle() - way * victim.radius() * 0.6
		_blow(rule, strength, victim, way, at)
	if not victims.is_empty():
		_player.shake(0.10)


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
		var to := c.middle() - chest
		var gap := _gap(c, chest)
		var flat := to * Vector3(1, 0, 1)
		if gap > float(rule["reach"]) or flat.length() > c.radius() + 0.5 and flat.normalized().dot(ahead) < narrow:
			continue
		if not _creatures._ray(chest, c.middle()).is_empty() and not _creatures._ray(chest, c.middle() + Vector3.UP * float(c.info["size"][1]) * 0.4).is_empty():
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
	return minf((c.middle() - chest).length() - c.radius(), (c.global_position - _player.global_position).length() - c.radius())


## Whether a blow with this would reach it, for the hint.
func reaches(id: String, c: Creature) -> bool:
	return ranged(id) or _gap(c, _player.global_position + Vector3.UP) <= reach(id)


func _blow(rule: Dictionary, strength: float, victim: Creature, way: Vector3, at: Vector3) -> void:
	_creatures.struck.emit(at)
	victim.hurt(float(rule["harm"]) * strength, _player.global_position, _player)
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
	node.mesh = Models.weapon(rule["uses"])
	for ribbon in node.get_children():
		ribbon.visible = true
		ribbon.material_override.set_shader_parameter("color", Color.html(rule["color"]))
	shot.merge({ "on": true, "stuck": 0.0, "speed": way * float(rule["speed"]), "left": float(rule["reach"]) / float(rule["speed"]),
			"rule": rule, "strength": strength, "meant": _meant(aim["who"]), "age": 0.0 }, true)
	node.global_transform = Transform3D(_along(way), from)
	node.visible = true
	_player.shake(0.06)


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
	var at := hand * Vector3(0, 0.08, -float(rule["length"])) if hand != Transform3D.IDENTITY else chest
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
		for ribbon in node.get_children():
			ribbon.scale.x = tail
		if victim != null:
			shot["on"] = false
			node.visible = false
			_blow(shot["rule"], shot["strength"], victim, (way * Vector3(1, 0, 1)).normalized(), from.lerp(to, least))
			continue
		node.global_position = to
		shot["left"] -= delta
		if not hit.is_empty(): # it sticks there for a moment
			shot["on"] = false
			shot["stuck"] = 3.0
			node.global_position = to - way * 0.18
			for ribbon in node.get_children():
				ribbon.visible = false
			_creatures.dust.emit(to, false)
		elif shot["left"] <= 0.0:
			shot["on"] = false
			node.visible = false


## How many shots are in the air, for tests and pictures.
func flying() -> int:
	return _shots.filter(func(shot: Dictionary) -> bool: return shot["on"]).size()


# --- The light behind a weapon ----------------------------------------------

func _begin_trail(rule: Dictionary) -> void:
	_trail_places.clear()
	_trail_left = float(rule["wait"]) + 0.16
	_trail_of = rule
	_trail.material_override.set_shader_parameter("color", Color.html(rule["color"]))
	_trail.material_override.set_shader_parameter("rim", 1.0 if rule["pose"] == "slash" else 0.0)


func _draw_trail(delta: float) -> void:
	_trail_left -= delta
	var hand := _hand()
	var since := float(_trail_of["wait"]) + 0.16 - _trail_left
	if _trail_left > 0.0 and hand != Transform3D.IDENTITY and since > (0.05 if _trail_of["pose"] == "slash" else float(_trail_of["wait"]) - 0.11):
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


# --- Every frame ------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_rest -= delta
	_clicked -= delta


func _process(delta: float) -> void:
	_time += delta
	_shown_for -= delta
	_move_shots(delta)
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
