extends Node3D
## The dungeon in which the player is. It makes the rooms in the background, shows only those that can be seen, moves the few
## real lights to the nearest lamps, keeps the player inside, and tells dungeons.gd what was reached.

signal court_reached
signal solved(number: int)

const Plan = preload("res://scripts/dungeons/plan.gd")
const Room = preload("res://scripts/dungeons/room.gd")
const Mason = preload("res://scripts/dungeons/mason.gd")
const Looks = preload("res://scripts/ancient/looks.gd")
const Court = preload("res://scripts/dungeons/rooms/court.gd")

const LIGHTS := 3 ## real lights besides the one that goes with the player
const BUDGET := 4.0 ## milliseconds for making rooms in one frame
const SEEN := 4 ## cells before and behind the player, up to the next shut gate

var main: Node
var system: Node ## dungeons.gd
var rules := {}
var plan := {}
var biome := "dunes"
var theme := {}
var level := 1
var state := {} ## of this isle, belongs to dungeons.gd
var rooms := {} ## index of the cell -> room
var here := -1 ## the cell in which the player is
var made := 0.0 ## part of the rooms that is ready
var entered := false ## the player is in here

var _order: Array[Dictionary] = []
var _doing: Room
var _task := -1
var _jobs: Array[Callable] = []
var _walls := {} ## index -> a wall of darkness before a cell that is not ready
var _lights: Array[OmniLight3D] = []
var _hero := OmniLight3D.new()
var _lamps: Array[Dictionary] = [] ## of the cells that are seen, in the world
var _look_wait := 0.0
var _seen: Array[int] = []
var _low := -20.0
var _safe := Vector3.INF
var _lost := 0.0


func setup(game: Node, of: Node, what: Dictionary, of_biome: String, how_strong: int, kept: Dictionary) -> void:
	main = game
	system = of
	rules = of.rules
	plan = what
	biome = of_biome
	theme = rules["biomes"].get(biome, rules["biomes"]["dunes"])
	level = how_strong
	state = kept
	name = "Halls"
	_low = Plan.low_of(plan)
	Mason.warm()
	Looks.of(biome + "_deep")
	for id: String in ["deep_flame", "deep_air", "deep_shaft", "deep_fall", "deep_water", "deep_beam"]:
		Room.shader(id)
	_hero.omni_range = 9.5
	_hero.light_energy = 0.0
	_hero.omni_attenuation = 1.3
	_hero.light_specular = 0.3
	_hero.light_color = Color(theme["ambient"]).lightened(0.75)
	add_child(_hero)
	for i in LIGHTS:
		var light := OmniLight3D.new()
		light.light_energy = 0.0
		light.visible = false
		light.omni_attenuation = 1.1
		light.light_specular = 0.6
		light.set_meta("lamp", {})
		add_child(light)
		_lights.append(light)


## Begins to make the cells, `first` before the others.
func begin(first := 0) -> void:
	var list: Array[Dictionary] = []
	for cell: Dictionary in plan["cells"]:
		list.append(cell)
		if cell.has("chamber"):
			list.append(cell["chamber"])
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(a, first) < _rank(b, first))
	_order = list
	for i in range(1, plan["cells"].size()):
		_walls[i] = _dark_wall(plan["cells"][i])


static func _rank(cell: Dictionary, first: int) -> int:
	var i: int = cell["index"]
	if i >= 100:
		return (i - 100) * 2 + 1 + (1000 if i - 100 < first else 0)
	return (i - first) * 2 if i >= first else 1000 + (first - i) * 2


## Nobody walks into a room that is not there yet.
func _dark_wall(cell: Dictionary) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(7, 9, 0.4)
	shape.shape = box
	shape.position.y = 4.0
	body.add_child(shape)
	var node := MeshInstance3D.new()
	var quad := BoxMesh.new()
	quad.size = Vector3(6, 8, 0.1)
	node.mesh = quad
	node.position.y = 3.0
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = Color(0.01, 0.01, 0.015)
	node.material_override = look
	body.add_child(node)
	body.transform = Plan.frame_of(cell) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -Mason.T * 1.6))
	add_child(body)
	return body


# --- Making the rooms -------------------------------------------------------

func is_made(i: int) -> bool:
	return rooms.has(i) and rooms[i].made


func _build() -> void:
	var begin_ := Time.get_ticks_usec()
	while Time.get_ticks_usec() - begin_ < BUDGET * 1000.0:
		if not _jobs.is_empty():
			(_jobs.pop_front() as Callable).call()
			if _jobs.is_empty():
				_finished(_doing)
				_doing = null
			continue
		if _task >= 0:
			if not WorkerThreadPool.is_task_completed(_task):
				return
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			_jobs = _doing.jobs()
			continue
		if _order.is_empty():
			return
		var cell: Dictionary = _order.pop_front()
		_doing = Plan.KINDS[cell["kind"]].new()
		_doing.setup(main, self, cell)
		_doing.transform = Plan.frame_of(cell)
		_doing.visible = false
		add_child(_doing)
		rooms[cell["index"]] = _doing
		_task = WorkerThreadPool.add_task(_doing.work, false, "dungeon room")
		return


func _finished(room: Room) -> void:
	var i: int = room.spec["index"]
	made = float(rooms.size()) / maxf(rooms.size() + _order.size(), 1.0)
	if room.spec.has("number") and is_solved(room.spec["number"]):
		room.already()
	if room.spec["kind"] == "way" and state["secrets"].has(i):
		room.open_secret(true)
	if room.spec["kind"] == "goal" and state["court"] and all_solved():
		room.gate.open(true)
	if room.spec["kind"] == "court" and state["beaten"]:
		room.gate.open(true)
	if _walls.has(i):
		_walls[i].queue_free()
		_walls.erase(i)
	_look_wait = 0.0


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


# --- Every step -------------------------------------------------------------

func _process(delta: float) -> void:
	_build()
	if entered:
		_shine(delta)


func _physics_process(delta: float) -> void:
	if not entered:
		return
	var player: Node3D = main.player
	var at := to_local(player.global_position)
	var now := _cell_of(at)
	if now != here and now >= 0:
		_go_to(now)
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = 0.25
		_look()
	for i: int in _seen:
		var room: Room = rooms[i]
		room.clock += delta
		if i == here:
			room.tried += delta
			room.step(delta)
	_guard(at, delta)


## The cell that holds a place; the one where the player was before comes first.
func _cell_of(at: Vector3) -> int:
	if here >= 0 and _in(here, at):
		return here
	for by in range(1, 5):
		for i: int in [here + by, here - by, here + 100, here - 100]:
			if rooms.has(i) and _in(i, at):
				return i
	for i: int in rooms:
		if _in(i, at):
			return i
	return -1


func _in(i: int, at: Vector3) -> bool:
	if not rooms.has(i):
		return false
	var room: Room = rooms[i]
	var local := room.transform.affine_inverse() * at
	return room.made and room.holds(local, 1.02) and local.y > room.bottom() - 4.0 and local.y < room.h + 8.0


func _go_to(i: int) -> void:
	if rooms.has(here):
		rooms[here].leave()
	here = i
	rooms[here].enter()
	_look_wait = 0.0
	system.moved(rooms[here])


## Which cells are drawn: those before and behind up to the next shut gate.
func _look() -> void:
	if here < 0:
		return
	var base := here if here < 100 else here - 100
	var list: Array[int] = [base]
	for way: int in [1, -1]:
		for by in range(1, SEEN + 1):
			var i := base + way * by
			var gate_of := i - 1 if way > 0 else i
			if not is_made(i) or is_made(gate_of) and rooms[gate_of].gate != null and not rooms[gate_of].gate.is_open and rooms[gate_of].gate._at <= 0.0:
				break
			var front: Variant = rooms[i if way < 0 else i].get("_front") if way > 0 else rooms[i + 1].get("_front")
			if front != null and not front.is_open and front._at <= 0.0:
				break
			list.append(i)
	for i in list.duplicate():
		if is_made(i + 100) and (rooms[i].get("secret_open") == true or here == i + 100):
			list.append(i + 100)
	_seen = list
	_lamps.clear()
	for i: int in rooms:
		var room: Room = rooms[i]
		room.visible = list.has(i)
		if room.visible:
			for one in room.lamps:
				if not one.has("still"):
					_lamps.append({ "at": room.to_global(one["at"]), "of": one })


## The nearest lamps get the real lights. They fade over, so nothing jumps.
func _shine(delta: float) -> void:
	var player: Node3D = main.player
	var eye := player.global_position + Vector3.UP * 1.2
	var camera: Camera3D = player._pivot.camera
	var back := (camera.global_position - eye) * Vector3(1, 0, 1)
	_hero.global_position = eye + Vector3.UP * 1.5 + back.limit_length(1.6) + camera.global_basis.x * 0.9
	_hero.light_energy = move_toward(_hero.light_energy, 3.0, delta * 2.0)
	var near := _lamps.duplicate()
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["at"] as Vector3).distance_squared_to(eye) < (b["at"] as Vector3).distance_squared_to(eye))
	near.resize(mini(near.size(), LIGHTS))
	var wanted := near.map(func(one: Dictionary) -> Dictionary: return one["of"])
	for light in _lights:
		var lamp: Dictionary = light.get_meta("lamp")
		if lamp.is_empty() or not wanted.any(func(one: Dictionary) -> bool: return is_same(one, lamp)):
			light.light_energy = move_toward(light.light_energy, 0.0, delta * 3.0)
			if light.light_energy <= 0.0:
				light.set_meta("lamp", {})
				light.visible = false
				for one: Dictionary in near:
					if not _lights.any(func(other: OmniLight3D) -> bool: return is_same(other.get_meta("lamp"), one["of"])):
						light.set_meta("lamp", one["of"])
						light.global_position = one["at"]
						light.light_color = one["of"]["color"]
						light.omni_range = float(one["of"]["reach"]) * 0.9
						light.visible = true
						break
		else:
			var full := 0.9 * float(lamp["power"])
			if lamp["flicker"]:
				var t := Time.get_ticks_msec() * 0.001 + light.get_index() * 7.0
				full *= 0.92 + 0.08 * sin(t * 9.0) * sin(t * 5.3 + 1.0) + 0.05 * sin(t * 17.0)
			light.light_energy = move_toward(light.light_energy, full, delta * 2.4)


## Nobody falls out of a dungeon: whoever is below the floor or outside for a moment is put back.
func _guard(at: Vector3, delta: float) -> void:
	var inside := here >= 0 and _in(here, at)
	_lost = 0.0 if inside else _lost + delta
	if inside and main.player.is_on_floor():
		_safe = main.player.global_position
	if here >= 0 and (_lost > 0.6 or at.y < _low):
		_lost = 0.0
		put_back(rooms[here], 0.0)


## Back to the start of a room.
func put_back(room: Room, harm := 0.0) -> void:
	main.player._put_back(room.to_global(room.start()))
	face(room)
	if harm > 0.0:
		main.player._shield = 0.0
		main.player.take_damage(minf(harm, maxf(main.player.health - 1.0, 0.0)), main.player.global_position + Vector3.UP)
		main.player.velocity = Vector3.ZERO


## The player looks into the room.
func face(room: Room, turn := 0.0) -> void:
	main.player._pivot.rotation = Vector3(-0.12, room.global_rotation.y + PI + turn, 0.0)
	main.player._pivot.snap()


func nearest_fire(ear: Vector3) -> Vector3:
	var best := Vector3.INF
	for one in _lamps:
		if one["of"]["flicker"] and (not best.is_finite() or ear.distance_squared_to(one["at"]) < ear.distance_squared_to(best)):
			best = one["at"]
	return best if best.is_finite() and ear.distance_to(best) < 14.0 else Vector3.INF


# --- For the rooms ----------------------------------------------------------

func sound(id: String, at: Vector3, louder := 0.0, pitch := 1.0) -> void:
	if main.get("sound"):
		main.sound.play(id, at, louder, pitch)


func words(kind: String) -> Array:
	return rules["words"].get(kind, [])


func is_solved(number: int) -> bool:
	return state["solved"].has(number)


func left() -> int:
	return int(plan["rooms"]) - state["solved"].size()


func all_solved() -> bool:
	return left() <= 0


func room_solved(room: Room) -> void:
	var number: int = room.spec["number"]
	if not state["solved"].has(number):
		state["solved"].append(number)
	solved.emit(number)
	system.room_solved(self, room)
	_look_wait = 0.0


## The first room that is not solved, or the hall with the great door.
func next_room() -> int:
	for cell: Dictionary in plan["cells"]:
		if cell.has("number") and not is_solved(cell["number"]) or cell["kind"] == "goal":
			return cell["index"]
	return 0


func ride_text() -> String:
	if state["solved"].is_empty():
		return ""
	return "Ride the light to the great door" if all_solved() else "Ride the light to where you left off"


func ride() -> void:
	if ride_text() != "":
		system.ride(next_room())


func leave() -> void:
	system.leave()


func secret_found(way: Room, at_once: bool) -> void:
	var i: int = way.spec["index"]
	if not state["secrets"].has(i):
		state["secrets"].append(i)
	_look_wait = 0.0
	if not at_once:
		system.secret_found()


func is_taken(chamber: Room) -> bool:
	return state["taken"].has(int(chamber.spec["index"]))


func take_secret(chamber: Room) -> void:
	state["taken"].append(int(chamber.spec["index"]))
	system.give_secret(chamber.chest)


func is_chest_taken() -> bool:
	return state["chest"]


func take_chest() -> void:
	state["chest"] = true
	system.give_chest(rooms[plan["cells"].size() - 1].chest)


func court_index() -> int:
	return plan["cells"].size() - 2


## The free floor in the court, or null before it is made.
func court() -> Court:
	return rooms[court_index()] as Court if is_made(court_index()) else null


## The water over a place of the world, -1000 where there is none.
func water_level(at: Vector3) -> float:
	var i := _cell_of(to_local(at))
	if i < 0:
		return -1000.0
	var room: Room = rooms[i]
	var level_: float = room.water_at(room.to_local(at))
	return room.global_position.y + level_ if level_ > -900.0 else -1000.0
