extends Node3D
## What all six encounters share: the court and its ground, waking up, peace, giving up, harm to the
## player, things that fall or fly, devices that can be used, friends that help. This node stands in
## the middle of the court; places are Vector2(x, z) in it.
##
## An encounter overrides begin(), play(delta), end() and sometimes peace(delta).

signal won ## the moment it is calm
signal over(calmed: bool) ## the show is finished and everything is put away

const Body = preload("res://scripts/guardians/body.gd")
const Marks = preload("res://scripts/guardians/marks.gd")
const Pose = preload("res://scripts/guardians/pose.gd")
const Ruin = preload("res://scripts/ruins/ruin_props.gd")
const Props = preload("res://scripts/world/world_props.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")

const WAKING := 3.4
const RESTING := 3.0 ## it enjoys the peace before it goes back
const SETTLING := 2.2
const GIVING_UP := 1.6

var main: Node
var id := ""
var info := {} ## of this guardian, data/guardians.json
var radius := 8.0
var gentle := false ## after some failures
var marks := Marks.new()
var body := Body.new()
var pose: Pose
var step := "wake" ## wake, play, peace, home, tired
var calm := 0.0
var time := 0.0 ## in this step
var spot := Vector2.ZERO ## where the guardian is
var high := 0.0 ## of its feet above the ground
var yaw := 0.0
var home := Vector3.ZERO ## where it sleeps, and which way it looks there
var home_yaw := 0.0
var hits := 0 ## how often the player was hurt here
var noise := 0.0 ## how loud the player is, 0 quiet to 1

var _things: Array[Dictionary] = [] # that fall or fly
var _pool := {} # "stone"/"orb" -> nodes
var _helpers := {} # work -> friends in the court
var _next_look := 0.0
var _said := {}
var _title := ""
var _shown := -1.0
var _was_high := 0.0
var _mend := 0.0


func setup(game: Node, which: String, data: Dictionary, reach: float, easier: bool) -> void:
	main = game
	id = which
	info = data
	radius = reach
	gentle = easier


func _ready() -> void:
	add_child(marks)
	add_child(body)
	marks.lay(radius + 4.0, float(info.get("feel", 1.2)), global_transform, get_world_3d().direct_space_state, [main.player.get_rid()] as Array[RID], bool(info.get("wild", false)))
	body.setup(id)
	pose = body.pose
	pose.kind = ""
	spot = Vector2(home.x, home.z)
	high = home.y - marks.ground(spot)
	yaw = home_yaw
	for kind: String in ["stone", "orb"]:
		_pool[kind] = []
		for i in 6:
			_pool[kind].append(_flyer(kind))
	prepare()
	_draw(0.0)


# --- For each encounter -----------------------------------------------------

func prepare() -> void: ## before it wakes: devices
	pass


func begin() -> void:
	pass


func play(_delta: float) -> void:
	pass


func end() -> void: ## it is calm, or given up: stop everything that hurts
	pass


func pose_more(_delta: float) -> void: ## once per drawn frame
	pass


## Marks that the player should not touch, for tests: whether a place is safe in `ahead` seconds.
func safe(at: Vector2, ahead := 1.2) -> bool:
	for mark in marks.circles:
		if not mark["stays"] and mark["left"] < ahead and at.distance_to(mark["at"]) < float(mark["reach"]) + 0.5:
			return false
	for mark in marks.strips:
		if beside(at, mark["from"], mark["to"]) < float(mark["half"]) + 0.5:
			return false
	return true


# --- Every step -------------------------------------------------------------

func _physics_process(delta: float) -> void:
	time += delta
	_look_around(delta)
	match step:
		"wake":
			pose.sleep = 1.0 - smoothstep(0.7, 2.6, time)
			if time > 2.2 and time - delta <= 2.2:
				main.player.shake(0.35)
				marks.wave(spot, 9.0, radius + 3.0, Color(0.7, 1.0, 0.95))
				puff("dust", spot)
			if time >= WAKING:
				step = "play"
				time = 0.0
				begin()
		"play":
			play(delta)
			_waves()
			_push()
			if calm >= 0.999 and step == "play":
				_win()
		"peace":
			peace(delta)
			if time > RESTING:
				step = "home"
				time = 0.0
		"home":
			if _go_home(delta) or time > 7.0:
				pose.sleep = move_toward(pose.sleep, 1.0, delta / SETTLING)
				if pose.sleep >= 1.0:
					_finish(true)
		"tired":
			pose.sleep = move_toward(pose.sleep, 1.0, delta / GIVING_UP * 1.4)
			if time > GIVING_UP:
				_finish(false)
	_fly(delta)
	marks.step(delta)
	_tell()


func _process(delta: float) -> void:
	_draw(delta)


func _draw(delta: float) -> void:
	pose.time += delta
	pose.calm = move_toward(pose.calm, calm, delta * 0.6)
	body.position = Vector3(spot.x, marks.ground(spot) + high, spot.y) if step != "wake" or time > 0.1 else home
	body.rotation.y = yaw
	pose_more(delta)
	body.animate()


func _win() -> void:
	step = "peace"
	time = 0.0
	calm = 1.0
	_stop()
	pose.extra["rest"] = 1.0
	marks.wave(spot, 7.0, radius + 4.0, Color(0.5, 1.0, 0.85))
	marks.wave(spot, 4.5, radius + 4.0, Color(0.8, 1.0, 0.7))
	for i in 6:
		puff("leaves" if i % 2 == 0 else "glints", spot + Vector2.from_angle(TAU * i / 6.0) * 2.4, 0.6)
	for friend: Node3D in _friends():
		friend.cheer(3.0)
	won.emit()


## The player has left or was knocked out.
func give_up() -> void:
	if step == "peace" or step == "home":
		_finish(true)
	elif step != "tired":
		step = "tired"
		time = 0.0
		_stop()


func _stop() -> void:
	end()
	marks.clear()
	for thing in _things:
		thing["node"].visible = false
	_things.clear()
	pose.wind = 0.0
	pose.strike = 0.0
	pose.stagger = 0.0


func _finish(calmed: bool) -> void:
	set_physics_process(false)
	show_bar("")
	over.emit(calmed)


func peace(_delta: float) -> void:
	yaw = lerp_angle(yaw, yaw_to(here()), 0.03)


## Walks or floats back to where it slept. True when it is there.
func _go_home(delta: float) -> bool:
	pose.extra["rest"] = move_toward(pose.more("rest"), 0.0, delta * 1.5)
	var to := Vector2(home.x, home.z)
	high = move_toward(high, home.y - marks.ground(to), delta * 3.0)
	if spot.distance_to(to) > 0.15:
		walk(to, float(info.get("pace", 1.4)) * 1.7, delta)
		return false
	pose.walk = move_toward(pose.walk, 0.0, delta * 3.0)
	yaw = rotate_toward(yaw, home_yaw, delta * 2.2)
	return absf(angle_difference(yaw, home_yaw)) < 0.05


# --- The guardian -----------------------------------------------------------

func yaw_to(at: Vector2) -> float:
	var way := at - spot
	return atan2(-way.x, -way.y) if way.length() > 0.05 else yaw


func ahead() -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


func turn_to(at: Vector2, speed: float, delta: float) -> void:
	yaw = rotate_toward(yaw, yaw_to(at), speed * delta)


func walk(to: Vector2, speed: float, delta: float) -> void:
	turn_to(to, 2.4, delta)
	var facing := clampf(cos(angle_difference(yaw, yaw_to(to))), 0.0, 1.0)
	spot = spot.move_toward(to, speed * facing * delta)
	pose.walk = move_toward(pose.walk, facing, delta * 3.0)
	pose.phase = fposmod(pose.phase + speed * facing * delta / float(info.get("stride", 2.4)), 1.0)


func stand(delta: float) -> void:
	pose.walk = move_toward(pose.walk, 0.0, delta * 3.0)


# --- The player and friends -------------------------------------------------

## Where the player is, in the court.
func here() -> Vector2:
	var at := to_local(main.player.global_position)
	return Vector2(at.x, at.z)


## How far the feet of the player (or the mount) are above the ground.
func above() -> float:
	return to_local(main.player.global_position).y - marks.ground(here())


func _look_around(delta: float) -> void:
	# Noise: running and landing are loud, walking is not, waiting makes none.
	var speed := Vector2(main.player.velocity.x, main.player.velocity.z).length()
	var loud := clampf((speed - 1.0) / 6.4, 0.0, 1.0)
	if main.player.mount != null:
		loud *= 0.55 if main.player.flying else 0.85
	noise = move_toward(noise, loud, delta * (1.3 if loud > noise else 0.65))
	if _was_high < -5.5 and main.player.is_on_floor():
		noise = minf(noise + 0.3, 1.0)
	_was_high = main.player.velocity.y
	_next_look -= delta
	if _next_look > 0.0:
		return
	_next_look = 1.0
	_helpers.clear()
	for friend: Node3D in _friends():
		for work: String in friend.info.get("work", []):
			_helpers[work] = int(_helpers.get(work, 0)) + 1
	if step == "play" and helpers("heal") > 0 and main.player.health < main.player.most_health():
		_mend += 1.0
		if _mend >= 3.0:
			_mend = 0.0
			main.player.heal(float(info["help"]["heal"]))


func _friends() -> Array[Node3D]:
	var list: Array[Node3D] = []
	if main.creatures:
		for friend: Node3D in main.creatures.friends():
			if friend.alive() and to_local(friend.global_position).length() < radius + 5.0:
				list.append(friend)
	return list


## How many friends in the court can do a kind of work.
func helpers(work: String) -> int:
	return int(_helpers.get(work, 0))


func hurt(amount: float, from: Vector2) -> bool:
	if step != "play":
		return false
	amount *= (0.6 if gentle else 1.0) * (0.7 if helpers("guard") > 0 else 1.0) * (0.7 if main.player.mount != null else 1.0)
	if not main.player.take_damage(amount, to_global(Vector3(from.x, 0, from.y))):
		return false
	hits += 1
	if main.effects:
		main.effects.struck(main.player.global_position + Vector3.UP)
	return true


## Hurts the player if they are in a circle and not high above it.
func strike(at: Vector2, reach: float, damage: float, tall := 2.2) -> bool:
	return here().distance_to(at) < reach + 0.2 and above() < tall and hurt(damage, at)


func _waves() -> void:
	for mark in marks.waves:
		if mark["damage"] > 0.0 and not mark["hit"] and absf(here().distance_to(mark["at"]) - float(mark["reach"])) < 0.42 and above() < 0.38:
			mark["hit"] = true
			hurt(mark["damage"], mark["at"])


## Nobody stands inside a guardian.
func _push() -> void:
	if high > 1.5:
		return
	var way := here() - spot
	var gap := float(info.get("girth", 1.2)) + 0.35 - way.length()
	if gap > 0.0 and above() < float(info.get("tall", 4.0)):
		way = way.normalized() if way.length() > 0.01 else -ahead()
		main.player.nudge(global_basis * Vector3(way.x, 0, way.y) * minf(gap, 0.12))


# --- Things that fall or fly ------------------------------------------------

func _flyer(kind: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if kind == "stone":
		node.mesh = Props.boulder(0.75, 5, 6, 0)
	else:
		var sphere := SphereMesh.new()
		sphere.radius = 0.34
		sphere.height = 0.68
		sphere.radial_segments = 14
		sphere.rings = 7
		node.mesh = sphere
		var look := ShaderMaterial.new()
		look.shader = load("res://shaders/effects/fx_orb.gdshader")
		node.material_override = look
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	return node


## A stone from above or a ball from `from` (in the court) that lands when its circle is full.
func throw_at(kind: String, from: Vector3, at: Vector2, reach: float, seconds: float, damage: float, color: Color, done := Callable()) -> void:
	var node: MeshInstance3D = null
	for one: MeshInstance3D in _pool[kind]:
		if not one.visible and not _things.any(func(t: Dictionary) -> bool: return t["node"] == one):
			node = one
			break
	marks.circle(at, reach, seconds, color, func() -> void:
		strike(at, reach, damage)
		puff("stone" if kind == "stone" else "splash", at)
		if kind == "stone":
			main.player.shake(0.12)
		if done.is_valid():
			done.call())
	if node == null:
		return
	var end_ := Vector3(at.x, marks.ground(at) + 0.3, at.y)
	if kind == "stone":
		from = end_ + Vector3.UP * 13.0
	else:
		(node.material_override as ShaderMaterial).set_shader_parameter("color", color)
	_things.append({ "node": node, "kind": kind, "from": from, "to": end_, "left": seconds, "length": seconds, "flight": 0.62 if kind == "stone" else minf(seconds, 1.0) })


func _fly(delta: float) -> void:
	for thing: Dictionary in _things.duplicate():
		thing["left"] -= delta
		var node: MeshInstance3D = thing["node"]
		if thing["left"] <= 0.0:
			node.visible = false
			_things.erase(thing)
			continue
		var t := 1.0 - float(thing["left"]) / float(thing["flight"])
		node.visible = t > 0.0
		if t <= 0.0:
			continue
		if thing["kind"] == "stone":
			node.position = (thing["from"] as Vector3).lerp(thing["to"], t * t)
			node.rotation = Vector3(t * 3.0, t * 2.0, 0)
		else:
			node.position = (thing["from"] as Vector3).lerp(thing["to"], t) + Vector3.UP * sin(t * PI) * 2.2


# --- Showing ----------------------------------------------------------------

func lift(at: Vector2, up := 0.0) -> Vector3:
	return Vector3(at.x, marks.ground(at) + up, at.y)


func puff(kind: String, at: Vector2, up := 0.3) -> void:
	var e: Node3D = main.effects
	if e == null:
		return
	var place := to_global(lift(at, up))
	match kind:
		"stone": e.gather(place, "stone")
		"crystal": e.gather(place, "crystal")
		"leaves": e.leaves(place)
		"glints": e.creature_dust(place, true)
		"splash": e.part_placed(place, "crystal")
		"dust": e.landed(place, 10.0)


func bolt(from: Vector3, to: Vector3, color: Color, straight := false) -> void:
	if main.creatures:
		main.creatures.moves.beam(to_global(from), to_global(to), color, straight)


## A line for the player, each only once in an encounter unless `again`.
func say(key: String, again := false) -> void:
	var text: String = info["say"].get(key, "")
	if text == "" or _said.has(key) and not again:
		return
	_said[key] = true
	main.progress.message.emit(text)


func title(text: String) -> void:
	_title = text


func _tell() -> void:
	if step == "wake" or step == "home" or step == "tired" or not is_physics_processing():
		return
	show_bar(String(info["name"]) + (": " + _title if _title != "" and step == "play" else ""))


func show_bar(text: String) -> void:
	if text == "":
		if _shown >= 0.0 and main.hud:
			main.hud.show_challenge("")
		_shown = -1.0
		return
	var key := calm + text.hash() % 1000
	if absf(key - _shown) < 0.004 or main.hud == null:
		return
	_shown = key
	main.hud.show_challenge(text, calm, Color.html(info["calm_color"]))


# --- Devices ----------------------------------------------------------------

## Something that can be used. `wide` and `tall` are its body.
func device(at: Vector2, wide: float, tall: float, text: Callable, action: Callable) -> StaticBody3D:
	var thing := StaticBody3D.new()
	thing.collision_layer = 1
	var shape := CollisionShape3D.new()
	var round_ := CylinderShape3D.new()
	round_.radius = wide
	round_.height = tall
	shape.shape = round_
	shape.position.y = tall * 0.5
	thing.add_child(shape)
	thing.position = lift(at)
	add_child(thing)
	main.building.make_usable(thing, text, action)
	return thing


## Carved stone of the same purple grey as the ruins.
static func ruin_stone() -> ShaderMaterial:
	if _ruin_stone == null:
		_ruin_stone = Props.material("prop_stone", "carved").duplicate()
		_ruin_stone.set_shader_parameter("stone_tint", Color(0.72, 0.62, 0.80))
		_ruin_stone.set_shader_parameter("brightness", 0.95)
		_ruin_stone.set_shader_parameter("moss_amount", 0.18)
	return _ruin_stone

static var _ruin_stone: ShaderMaterial


func add_mesh(mesh: Mesh, parent: Node3D, shadow := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


## How far a point is from the piece between a and b.
static func beside(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
