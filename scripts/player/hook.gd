extends Node3D
## The grappling hook, and what else helps to move between the islands on foot: the better gliders, the charms
## (sky/charms.gd) and the charged crystals of a thunderstorm (sky/charged.gd). All numbers: data/sky_gear.json.
##
## The hook flies to what the player looks at, takes hold, and pulls the player there; player.gd asks pull() for its speed
## meanwhile. Behind an edge it pulls over it. Without an edge the player hangs for a moment and is then let down.
## It does not hold while a guardian is awake, nor on the high parts of a ruin before its puzzle is solved, and it does
## not stop a fall if it is below the player.

const Keys = preload("res://scripts/core/keys.gd")
const Controls = preload("res://scripts/core/controls.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Models = preload("res://scripts/sky/gear_models.gd")
const Charms = preload("res://scripts/sky/charms.gd")
const Charged = preload("res://scripts/sky/charged.gd")
const Mark = preload("res://scripts/sky/hud_hook.gd")

enum State { IDLE, FLY, PULL, HANG, LOWER }

const CHEST := Vector3(0, 1.15, 0)
const BODY := 0.36 ## half as wide as the player, with a little room
const TALL := 1.75
const CONE: Array[float] = [0.045, 0.09, 0.16] ## radians beside the crosshair that still count in the air
const FIRM := 0.76 ## how level ground has to be to stand on it, as a normal
const NEAR_ENOUGH := 0.6 ## radians beside the shore that still save somebody who falls
const AFTER := 0.35 ## seconds that the launcher stays in the hand

var main: Node
var rules := {}
var charms: Charms
var charged: Charged
var glider := {} ## how the best glider in the bag flies, see player.gd
var state := State.IDLE
var target := {} ## what is in reach where the player looks: { on, at, normal }; {} = nothing
var useful := false ## whether the mark is worth showing

var _tier := {} # the best hook in the bag, {} for none
var _on: Node3D # what it holds on to
var _held := Vector3.ZERO # where, measured on that
var _normal := Vector3.UP
var _rim_hold := false # it is the shore of a large island
var _out_way := Vector3.BACK # away from the wall, level
var _path: Array[Vector3] = [] # places for the feet, measured on that too
var _way: Array[Vector3] = [] # the same as it was planned, without detours
var _over := false # whether the path ends on firm ground
var _tip := Vector3.ZERO # the claw
var _pause := 0.0
var _time := 0.0
var _least := 0.0 # the smallest distance so far, and since when
var _stuck := 0.0
var _detours := 0 # around things in the way, in this pull
var _rope := 0.0 # metres below the hold while one is let down
var _out := 0.0 # seconds that the launcher is still seen
var _back := 1.0 # 0 = the claw is where it held, 1 = back again
var _wait := 0.0
var _press := false
var _line: MeshInstance3D
var _claw: MeshInstance3D
var _look := StandardMaterial3D.new()
var _told := false


func setup(game: Node) -> void:
	main = game
	rules = JSON.parse_string(FileAccess.get_file_as_string("res://data/sky_gear.json"))
	Style.more_art.merge(Models.icons())
	for tier: Dictionary in rules["hook"]["tiers"]:
		Props.hand_models[tier["id"]] = Models.launcher.bind(tier["id"], false)
	charms = Charms.new()
	charms.name = "Charms"
	charms.setup(main, rules["charms"])
	charged = Charged.new()
	charged.name = "Charged"
	charged.setup(main, rules["charged"])
	main.building.inventory_changed.connect(_look_into_bag)
	main.building.crafted.connect(_on_crafted)


func _ready() -> void:
	add_child(charms)
	add_child(charged)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.5
	tube.bottom_radius = 0.5
	tube.height = 1.0
	tube.radial_segments = 6
	tube.rings = 1
	_look.roughness = 0.8
	_line = MeshInstance3D.new()
	_line.mesh = tube
	_line.material_override = _look
	_claw = MeshInstance3D.new()
	for node: MeshInstance3D in [_line, _claw]:
		node.top_level = true
		node.visible = false
		add_child(node)
	main.player.hook = self
	_look_into_bag()


func join(hud: Node) -> void:
	var mark := Mark.new()
	mark.hook = self
	hud.add_display(mark)
	if hud._bag:
		hud._bag.wear_with(charms)


func _look_into_bag() -> void:
	_tier = {}
	for tier: Dictionary in rules["hook"]["tiers"]:
		if main.building.count(tier["id"]) > 0:
			_tier = tier
	var best: Dictionary = rules["gliders"][0]
	for one: Dictionary in rules["gliders"]:
		if one["id"] == "" or main.building.count(one["id"]) > 0:
			best = one
	if glider.get("id", "none") == best["id"]:
		return
	glider = main.sky.rules["glider"].duplicate() if main.sky else {}
	glider.merge(best, true)
	if main.player.is_node_ready():
		main.player._glider.set_wing(int(glider["wing"]))


func _on_crafted(id: String) -> void:
	if id == "hook_1":
		main.building.message.emit("Look at a rock, tree, wall or cliff in reach and press %s. %s lets go" % [Keys.glyph("hook"), Keys.glyph("jump")])
	elif id == "glider_2" or id == "glider_3":
		main.building.message.emit("From now on you fly with it. Hold %s in the air" % Keys.glyph("jump"))


## A small sign under the feet, for a jump in the air.
func puff(at: Vector3) -> void:
	if main.effects:
		main.effects.landed(at, 4.0)


# --- What is in reach -----------------------------------------------------------

## Why the hook cannot be used now, "" if it can. "-" = without a word.
func problem() -> String:
	var player: CharacterBody3D = main.player
	if _tier.is_empty() or not Controls.active() or player.mount or player.asleep or player.riding.typing or main.building.busy or from_above() or main.anchor and main.anchor.step != main.anchor.Step.IDLE:
		return "-"
	if main.guardians and main.guardians.busy():
		return "The hook finds no hold while a guardian is awake"
	return ""


## Whether the player builds and sees the island from above; keys mean something else then.
func from_above() -> bool:
	var view: Variant = main.building.get("overview")
	return view != null and view.on


## Looks along the crosshair, in the air a little beside it too. Returns { on, at, normal } or {}, or { refused: text }.
func seek(wide: bool) -> Dictionary:
	var camera: Camera3D = main.player.get_camera()
	var from := camera.global_position
	var way := -camera.global_basis.z
	var found := _along(from, way)
	if not found.is_empty() or not wide:
		return found
	var shore := _rim(from, way)
	if not shore.is_empty():
		return shore
	for angle in CONE:
		for i in 8:
			var side := camera.global_basis.x.rotated(way, TAU * i / 8.0)
			var one := _along(from, way.rotated(side, angle))
			if one.has("on"):
				return one
	return found


func _along(from: Vector3, way: Vector3) -> Dictionary:
	var player: CharacterBody3D = main.player
	var chest := player.global_position + CHEST
	var reach := float(_tier["reach"])
	var hit := _ray(from, from + way * (from.distance_to(chest) + reach))
	if hit.is_empty():
		return {}
	var at: Vector3 = hit["position"]
	var far := chest.distance_to(at)
	var nearest := float(rules["hook"]["nearest"]) if player.is_on_floor() else 0.9 # who falls along a cliff may use it
	if far < nearest or far > reach or (at - chest).dot(way) < 0.0 or not _holds(hit["collider"]):
		return {}
	var first := _ray(chest, at + (at - chest).normalized() * 0.2)
	if not first.is_empty() and first["position"].distance_to(at) > 0.6: # something is between; a bulge of the same rock will do
		if first["collider"] != hit["collider"] or first["position"].distance_to(at) > (3.0 if player.is_on_floor() else 5.0) or chest.distance_to(first["position"]) < nearest:
			return {}
		hit = first
		at = first["position"]
	var ruin: Node3D = main.ruins.over(at) if main.ruins else null
	if ruin and ruin.to_local(at).y > 1.6 and not main.progress.has("puzzle " + ruin.id):
		return { "refused": "The old stone lets no claw hold until the ruin is open again" }
	return { "on": hit["collider"], "at": at, "normal": hit["normal"] }


# The large islands have a body only on top; the rock that one sees below their shore is a picture. So the shore is looked for
# with the numbers of the land, and the claw takes hold of its edge.

func _height(land: Node3D, local: Vector3) -> float:
	return main.world.ground_height(local.x, local.z) if land == main.world else float(land.height_at(local.x, local.z))


func _slope(land: Node3D, local: Vector3) -> float:
	var side := Vector3(_height(land, local + Vector3(-0.4, 0, 0)) - _height(land, local + Vector3(0.4, 0, 0)), 0.8, _height(land, local + Vector3(0, 0, -0.4)) - _height(land, local + Vector3(0, 0, 0.4)))
	return side.normalized().y


## The edge of a shore where the player looks, or near enough for somebody who falls. {} for none.
func _rim(from: Vector3, way: Vector3) -> Dictionary:
	var reach := float(_tier["reach"])
	var chest: Vector3 = main.player.global_position + CHEST
	for land: Node3D in [main.world] + main.world.sky_islands:
		if land.land == null:
			continue
		var me := land.to_local(chest)
		var flat := Vector2(me.x, me.z).length()
		var angle := atan2(me.z, me.x)
		var r: float = land.land.rim(angle)
		if flat > r + reach or flat < r - 3.0: # not under the island either
			continue
		var eye := land.to_local(from)
		var look := land.global_basis.inverse() * way
		var start := from.distance_to(chest)
		var found := NAN
		for i in ceili(reach / 0.8):
			var at := eye + look * (start + 0.8 * i)
			var a := atan2(at.z, at.x)
			var gap: float = land.land.rim(a) - Vector2(at.x, at.z).length()
			if gap < -0.5 or gap > 14.0:
				continue
			var deep := _height(land, Vector3(cos(a), 0, sin(a)) * (land.land.rim(a) - maxf(gap, 0.4))) - at.y
			if deep > -0.4 and deep < 3.0 + gap * 1.2:
				found = a
				break
		var straight := not is_nan(found)
		if not straight:
			found = angle
		var side := Vector3(cos(found), 0, sin(found))
		var hold: Vector3 = side * (land.land.rim(found) - 0.4)
		hold.y = _height(land, hold)
		if me.y > hold.y + 1.5: # stands or flies above it, and sees the ground itself
			continue
		var at := land.to_global(hold)
		if not straight and way.angle_to(at - from) > NEAR_ENOUGH:
			continue
		if chest.distance_to(at) > reach or chest.distance_to(at) < 0.9:
			continue
		var between := _ray(chest, at + Vector3.UP * 0.3)
		if between.is_empty() or between["position"].distance_to(at) < 1.2:
			return { "on": land, "at": at, "normal": (land.global_basis * side).normalized(), "rim": true }
	return {}


func _holds(body: Object) -> bool:
	return body is Node3D and not body is CharacterBody3D and not body is Area3D and body != main.player and not body.has_meta("until") and not body.has_meta("amount_here")


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, [main.player.get_rid()]))


## The mark is only there when the hook would be of use: in the air, for something high up, or across a gap.
func _is_useful() -> bool:
	if target.is_empty() or not target.has("on"):
		return false
	var player: CharacterBody3D = main.player
	if not player.is_on_floor():
		return player._air_time > 0.25 or state == State.HANG or state == State.LOWER
	var way: Vector3 = target["at"] - player.global_position
	if way.y > float(rules["hook"]["useful_height"]):
		return true
	if way.length() < float(rules["hook"]["useful_gap"]):
		return false
	var middle: Vector3 = player.global_position + way * 0.5 + Vector3.UP
	return _ray(middle, middle + Vector3.DOWN * 7.0).is_empty()


# --- Shooting -------------------------------------------------------------------

func _shoot() -> bool:
	var why := problem()
	if why != "":
		if why != "-":
			main.building.message.emit(why)
		return false
	var hangs := state == State.HANG or state == State.LOWER
	if _pause > 0.0 or state == State.FLY:
		return false
	var found := seek(not main.player.is_on_floor())
	if not found.has("on"):
		_pause = 0.2
		main.building.message.emit(found.get("refused", "Nothing to hold on to within %d m" % int(_tier["reach"])))
		return false
	var cost := float(rules["hook"]["stamina"])
	if main.player.tired or main.player.stamina < cost:
		_pause = 0.2
		main.building.message.emit("Too tired for the hook")
		return false
	main.player.spend(cost)
	_pause = float(rules["hook"]["pause_hanging" if hangs else "pause"])
	_on = found["on"]
	_held = _on.to_local(found["at"])
	_normal = found["normal"]
	_rim_hold = found.has("rim")
	_tip = muzzle()
	_set_state(State.FLY)
	_claw.mesh = Models.claw(_tier["id"])
	var look: Dictionary = Models.LOOKS[_tier["id"]]
	_look.albedo_color = look["rope"]
	_look.emission_enabled = _tier["id"] == "hook_2"
	_look.emission = look["gem"]
	_look.emission_energy_multiplier = 0.9
	main.player.play_action("place")
	return true


func _set_state(to: State) -> void:
	state = to
	_time = 0.0
	_stuck = 0.0
	_least = INF


## Whether it moves the player now.
func holds() -> bool:
	return state >= State.PULL


## The line comes back, and the player keeps the speed.
func let_go() -> void:
	if state == State.IDLE:
		return
	if holds():
		main.player.swung = true
	_back = 0.0
	_path.clear()
	_set_state(State.IDLE)


func anchor() -> Vector3:
	return _on.to_global(_held)


func _catch() -> void:
	_set_state(State.PULL)
	_detours = 0
	_plan()
	if main.effects:
		main.effects.crumble(_tip)
	main.player.shake(0.12)


## Where the feet go: over the edge above or beside the hold if there is one with room to stand, else to the hold itself.
func _plan() -> void:
	_path.clear()
	_over = false
	var at := anchor()
	var chest: Vector3 = main.player.global_position + CHEST
	_out_way = Vector3(_normal.x, 0, _normal.z)
	if _out_way.length() < 0.35 or _normal.y < -0.5:
		_out_way = (chest - at) * Vector3(1, 0, 1)
	_out_way = _out_way.normalized() if _out_way.length() > 0.01 else Vector3.BACK
	if _rim_hold:
		_plan_rim(at)
	elif not _is_tree():
		if _normal.y > FIRM and _room(at + Vector3.UP * 0.08): # looks at the ground itself
			_path = [at + Vector3.UP * (1.0 if chest.y < at.y + 1.0 else 0.4), at + Vector3.UP * 0.1]
			if chest.y < at.y + 0.6: # from below: past the edge first
				_out_way = ((chest - at) * Vector3(1, 0, 1)).normalized()
				var edge := _edge(at, (chest - at) * Vector3(1, 0, 1))
				if edge.is_finite():
					_path.push_front(edge)
			_over = true
		else:
			_plan_edge(at, chest)
	if _path.is_empty():
		var away := _normal if _normal.y > -0.5 else (chest - at).normalized()
		_path = [at + away * 0.65 - CHEST]
	for i in _path.size():
		_path[i] = _on.to_local(_path[i])
	_way = _path.duplicate()


## Looks for ground above a wall, a cliff or the underside of something: from inside outwards, the last firm place is where
## one stands afterwards, and the way there leads around whatever lies further out.
func _plan_edge(at: Vector3, chest: Vector3) -> void:
	var high := float(rules["hook"]["ledge"])
	var firm := Vector3.INF
	var top := -INF
	var far := 0.0
	for i in 18:
		var along := -7.8 + 0.6 * i
		var probe := at + _out_way * along
		var hit := _ray(probe + Vector3.UP * high, probe + Vector3.DOWN * 0.3)
		if hit.is_empty() or not _holds(hit["collider"]):
			continue
		var place: Vector3 = hit["position"]
		if hit["normal"].y > FIRM and place.y > at.y - 0.3 and _room(place + Vector3.UP * 0.1):
			firm = place
			top = place.y
		top = maxf(top, place.y)
		far = maxf(along, 0.0)
	if not firm.is_finite():
		return
	var beside := at + _out_way * (far + 1.0)
	beside.y = top + 0.6
	if _clear(chest, beside + CHEST) and _clear(beside + CHEST, Vector3(firm.x, top + 0.6, firm.z) + CHEST):
		_path = [beside, Vector3(firm.x, top + 0.6, firm.z), firm + Vector3.UP * 0.3]
		_over = true


## The same for the shore of an island, whose rock below has no body.
func _plan_rim(at: Vector3) -> void:
	var land: Node3D = _on
	var local := land.to_local(at)
	var way := Vector3(local.x, 0, local.z).normalized()
	var r := Vector2(local.x, local.z).length()
	var top := local.y
	var firm := Vector3.INF
	var level := 0 # places in a row
	var best := 0.6 # if there is no good place, the least steep one
	var spare := Vector3.INF
	var high := top
	for i in range(1, 17):
		var place := way * (r - 0.6 * i)
		place.y = _height(land, place)
		top = maxf(top, place.y)
		var slope := _slope(land, place) if _room(land.to_global(place) + Vector3.UP * 0.15) else 0.0
		level = level + 1 if slope > FIRM else 0
		if slope > best:
			best = slope
			spare = place
			high = top
		if level == 2:
			firm = place
			break
	if not firm.is_finite():
		firm = spare
		top = high
	if not firm.is_finite():
		return
	var beside := way * (r + 1.3)
	_path = [land.to_global(Vector3(beside.x, top + 0.6, beside.z)), land.to_global(Vector3(firm.x, top + 0.6, firm.z)), land.to_global(firm) + Vector3.UP * 0.3]
	_over = true


## The place beside the rim on the way from `at` to the player.
func _edge(at: Vector3, way: Vector3) -> Vector3:
	var far := way.length()
	if far < 0.5:
		return Vector3.INF
	way /= far
	for i in range(1, ceili(far / 0.7) + 1):
		var probe := at + way * (0.7 * i)
		if _ray(probe + Vector3.UP * 1.5, probe + Vector3.DOWN * 1.2).is_empty():
			return probe + way * 0.6 + Vector3.UP * 0.7
	return Vector3.INF


func _is_tree() -> bool:
	return _on.has_meta("resource") and _on.get_meta("resource") == "wood"


func _room(feet: Vector3) -> bool:
	return _ray(feet + Vector3.UP * 0.05, feet + Vector3.UP * TALL).is_empty()


func _clear(from: Vector3, to: Vector3) -> bool:
	return _ray(from, to).is_empty()


# --- Pulling ---------------------------------------------------------------------

## The speed of the player while it holds. Called by player.gd instead of walking.
func pull(speed: Vector3, wish: Vector3, delta: float) -> Vector3:
	var player: CharacterBody3D = main.player
	if not is_instance_valid(_on) or not _on.is_inside_tree() or player.global_position.distance_to(anchor()) > float(_tier.get("reach", 0.0)) * 1.5 + 4.0:
		let_go()
		return speed
	if Input.is_action_just_pressed("jump") and not player.riding.typing:
		var up := 7.0 if state != State.PULL else 2.5
		let_go()
		player._model.jump()
		return Vector3(speed.x, maxf(speed.y, minf(maxf(speed.y, 0.0) + up, 14.0)), speed.z) if speed.y > -8.0 else speed
	_time += delta
	return _reel(speed, wish, delta) if state == State.PULL else _dangle(speed, wish, delta)


func _reel(speed: Vector3, wish: Vector3, delta: float) -> Vector3:
	var player: CharacterBody3D = main.player
	var numbers: Dictionary = rules["hook"]
	var goal := _on.to_global(_path[0])
	var way := goal - player.global_position
	var far := way.length()
	var last := _path.size() == 1
	if far < (0.45 if last else 0.8):
		_path.pop_front()
		_least = INF
		_stuck = 0.0
		if _path.is_empty():
			if _over:
				let_go()
				main.player.swung = false
				return -_out_way * 2.0
			_rope = 0.0
			_path = [_on.to_local(goal)]
			_set_state(State.HANG)
		return speed
	if far < _least - 0.05 or _time < 1.0 and speed.dot(way) < 0.0: # nearer, or still stopping a fall
		_least = far
		_stuck = 0.0
	else:
		_stuck += delta
		if _over and _stuck > 0.2 and _detours < 4 and player.get_slide_collision_count() > 0 and goal.y > player.global_position.y: # around a bulge: out, up, and in again
			_detours += 1
			var past: Vector3 = player.global_position + _out_way * (1.0 + _detours) + Vector3.DOWN * 0.4
			_path = _way.duplicate()
			_path.push_front(_on.to_local(Vector3(past.x, _on.to_global(_way[0]).y, past.z)))
			_path.push_front(_on.to_local(past))
			_least = INF
			_stuck = 0.0
			return speed
		if _stuck > 0.45:
			if _over and far > 1.0: # hangs where it is, and can look for a better hold
				_over = false
				_path = [_on.to_local(player.global_position)]
				_rope = 0.0
				_set_state(State.HANG)
			elif _over or player.global_position.distance_to(anchor()) > 3.5:
				let_go()
			else: # something is in the way, but it is close enough to hang there
				_path = [_on.to_local(player.global_position)]
				_rope = 0.0
				_set_state(State.HANG)
			return speed
	if player.is_on_floor() and _time > 0.6 and not _over and way.y < 0.4 and far < 2.0:
		let_go() # stands at it
		return speed
	var fast := float(_tier["speed"]) * (1.0 if not last or not _over and far > 2.5 else clampf(far / 2.0, 0.45, 1.0))
	var wanted := way / far * fast
	if wish.length_squared() > 0.01: # sideways one can swing around what is in the way
		var side := wish - (way / far) * wish.dot(way / far)
		wanted += side * float(numbers["sway"])
	var next := speed.move_toward(wanted, float(numbers["grip"]) * delta)
	if wanted.y < 0.0:
		if speed.y < wanted.y: # below the player it gives no hold against the fall
			next.y = speed.y - player.GRAVITY * delta
		else:
			next.y = maxf(next.y, -float(numbers["down"]))
	return next


func _dangle(speed: Vector3, wish: Vector3, delta: float) -> Vector3:
	var player: CharacterBody3D = main.player
	var numbers: Dictionary = rules["hook"]
	if state == State.HANG:
		player.refresh(-4.0 * delta)
		if _time > float(numbers["hang"]) and _ground_below() or Input.is_action_pressed("descend"):
			_set_state(State.LOWER)
		elif player.stamina < 2.0:
			let_go()
	else:
		_rope += float(numbers["lower"]) * delta
		if _rope > float(numbers["extra_rope"]) or player.is_on_floor() and _time > 0.2:
			let_go()
			return Vector3(speed.x, minf(speed.y, 0.0), speed.z)
	var goal := _on.to_global(_path[0]) + Vector3.DOWN * _rope + wish * 0.8
	return speed.lerp(((goal - player.global_position) * 6.0).limit_length(8.0), 1.0 - exp(-10.0 * delta))


## Above nothing one hangs on for as long as there is breath, to look for a better hold.
func _ground_below() -> bool:
	var feet: Vector3 = main.player.global_position
	return not _ray(feet, feet + Vector3.DOWN * (float(rules["hook"]["extra_rope"]) + 5.0)).is_empty()


func _physics_process(delta: float) -> void:
	_pause -= delta
	_out -= delta
	if _tier.is_empty() and state == State.IDLE:
		target = {}
		useful = false
		return
	var pressed := Input.is_action_just_pressed("hook")
	if state != State.IDLE:
		_out = AFTER
		var why := problem()
		if why != "" or not is_instance_valid(_on) or not _on.is_inside_tree():
			let_go()
			if why.length() > 1:
				main.building.message.emit(why)
		elif state == State.FLY:
			_fly(delta)
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.1 if main.player.is_on_floor() else 0.05
		target = seek(not main.player.is_on_floor()) if state != State.PULL and state != State.FLY and problem() == "" else {}
		useful = _is_useful()
	if pressed:
		if state == State.PULL or holds() and not seek(true).has("on"):
			let_go()
		else:
			_shoot()


func _fly(delta: float) -> void:
	var way := anchor() - _tip
	var step := float(rules["hook"]["flight"]) * delta
	if way.length() > step:
		_tip += way.normalized() * step
		return
	_tip = anchor()
	_catch()


# --- What one sees ------------------------------------------------------------------

func muzzle() -> Vector3:
	var tool: MeshInstance3D = main.player._model.tool_node()
	if tool and tool.is_inside_tree() and main.building.in_use == _tier.get("id", "-") and tool.global_position.distance_to(main.player.shown_at) < 3.0:
		return tool.global_transform * Models.MOUTH
	return main.player.shown_at + CHEST


func _process(delta: float) -> void:
	var shows := state != State.IDLE or _back < 1.0
	if state != State.IDLE or _out > 0.0:
		if _tier.has("id"):
			main.building.in_use = _tier["id"]
			_told = true
			if state != State.IDLE and is_instance_valid(_on):
				main.player._model.point(anchor())
	elif _told:
		_told = false
		if main.building.in_use in ["hook_1", "hook_2"]:
			main.building.in_use = ""
	_line.visible = shows
	_claw.visible = shows
	if not shows:
		return
	var from := muzzle()
	var tip := _tip
	if holds() and is_instance_valid(_on):
		_tip = anchor()
		tip = _tip
	elif state == State.IDLE:
		_back = minf(_back + delta * 5.0, 1.0)
		tip = _tip.lerp(from, smoothstep(0.0, 1.0, _back))
	var way := tip - from
	var far := maxf(way.length(), 0.01)
	var up := way / far
	if way.length() < 0.05:
		_line.visible = false
		_claw.visible = false
		return
	var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	_line.global_transform = Transform3D(Basis(side * 0.05, up * far, side.cross(up) * 0.05), from + way * 0.5)
	_claw.global_transform = Transform3D(Basis.looking_at(up, Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT), tip - up * 0.12)


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	return { "charms": charms.save_data(), "charged": charged.save_data() }


## Called with {} for a home that has nothing of this yet.
func load_data(data: Dictionary) -> void:
	let_go()
	_back = 1.0
	_look_into_bag()
	charms.load_data(_part(data.get("charms")))
	charged.load_data(_part(data.get("charged")))


static func _part(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}
