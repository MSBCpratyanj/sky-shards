extends Node3D
## The six bosses of the dungeons in the outer sky. A dungeon calls awaken() with its court; this node makes the court
## and the boss, watches whether the player leaves, falls or is knocked out, and gives what was won. One fight at a time.
## The fights are in scripts/bosses/ (docs/BOSSES.md), the numbers in data/bosses.json.
##
## Facts: "boss <id>" (times beaten), "bosses beaten", "highest boss <id>" (the highest tier beaten, from 1).

signal beaten(boss: String, tier: int)
signal withdrew(boss: String) ## the player fled, fell or was knocked out; it can be tried again
signal began(boss: String)

const Save = preload("res://scripts/saves/save_game.gd")
const Court = preload("res://scripts/bosses/court.gd")
const Boss = preload("res://scripts/bosses/boss.gd")
const Display = preload("res://scripts/ui/hud_boss.gd")
const Loot = preload("res://scripts/weapons/loot.gd")
const Style = preload("res://scripts/ui/hud_style.gd")

const PATH := "res://data/bosses.json"
const AWAY := 6.0 ## metres beyond the court at which it lets go
const DEEP := 7.0 ## metres below its floor
const PATIENCE := 2.0 ## seconds
const MOST_TIER := 9

var main: Node
var rules := {}
var tries := {} ## id -> defeats since it was last beaten; it becomes gentler, see "gentle_after"
var fight: Boss ## the one that is awake, or null
var court: Court
var display: Display
var show_entrance := true ## the camera turns to it while it appears; tests switch it off

var _id := ""
var _away := 0.0
var _given := false # what the one that is awake leaves has been given
var _leave_in := 0.0 # seconds until a beaten one is put away
var _rng := RandomNumberGenerator.new()
var _camera: Camera3D
var _camera_time := 0.0
var _stood := {} # trophy -> how many of it stand


func setup(game: Node) -> void:
	main = game
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if read is Dictionary:
		rules = read
	else:
		push_error("Bosses: cannot read " + PATH)
		rules = { "all": {}, "bosses": {} }
	for id: String in rules["bosses"]:
		for thing: String in rules["bosses"][id].get("icons", {}):
			Style.more_art[thing] = rules["bosses"][id]["icons"][thing]


func _ready() -> void:
	_rng.randomize()
	main.player.died.connect(_lost)
	main.player.fell.connect(_lost)
	main.progress.add_source("bosses", bonus)
	main.building.built.connect(_on_built.bind(1))
	main.building.unbuilt.connect(_on_built.bind(null, -1))


## The interface is there now.
func join(hud: Node) -> void:
	display = Display.new()
	hud.add_display(display)


# --- For the dungeons -------------------------------------------------------------

func all() -> Array[String]:
	var list: Array[String] = []
	list.assign(rules["bosses"].keys())
	return list


## "Sandmaw, the Dune That Hunts"
func title(id: String) -> String:
	var info: Dictionary = rules["bosses"].get(id, {})
	if info.is_empty():
		return id.capitalize()
	return "%s, %s" % [info["name"], info["title"]] if info.get("title", "") != "" else String(info["name"])


func busy() -> bool:
	return fight != null


## Reads the model of a boss in the background, so that it appears without a jerk. Call it when the player is near.
func prepare(id: String) -> void:
	for end: String in [".glb", "_albedo.png", "_normal.png", "_orm.png"]:
		var path := "res://assets/creatures/%s/%s" % [id, id] + end
		if ResourceLoader.exists(path) and not ResourceLoader.has_cached(path):
			ResourceLoader.load_threaded_request(path)


## Wakes a boss. `place` is the middle of a flat floor without anything on it, `radius` its size (18 to 22 m). `tier` 0 is
## the first time, higher is harder and gives more. It rises at the far side: opposite of where the player stands.
func awaken(id: String, place: Transform3D, radius: float, level: int, tier: int) -> void:
	if busy() or not rules["bosses"].has(id):
		return
	var info: Dictionary = rules["bosses"][id]
	var path: String = info.get("script", "res://scripts/bosses/%s.gd" % id)
	if not ResourceLoader.exists(path) or not ResourceLoader.exists("res://assets/creatures/%s/%s.glb" % [info.get("model", id), info.get("model", id)]):
		push_error("Bosses: script or model of %s is missing" % id)
		return
	_id = id
	tier = clampi(tier, 0, MOST_TIER)
	court = Court.new()
	court.name = "Court"
	court.setup(main, radius)
	add_child(court)
	court.global_transform = place.orthonormalized()
	fight = load(path).new()
	fight.begin(rules, info, id, court, clampi(level, 1, 30), tier, _gentleness(id))
	court.boss = fight
	var from := court.here()
	if from.length() > 1.0: # it looks at whoever comes
		fight.spot = -from.normalized() * radius * 0.4
		fight.yaw = Boss.yaw_to(from - fight.spot)
	fight.finished.connect(_over, CONNECT_DEFERRED)
	fight.spoke.connect(main.progress.message.emit)
	court.add_child(fight)
	main.creatures.all.append(fight)
	_away = 0.0
	_given = false
	if display:
		display.begin(fight)
	_look_at_it()
	_draw_weapon(float(info.get("wake", 3.5)) + 1.0)
	began.emit(id)


## The weapon is in the hand from the entrance on. Its model loads then, not when the boss is near for the first time.
func _draw_weapon(seconds: float) -> void:
	var weapons: Node = main.creatures.weapons
	if weapons and weapons.best() != "fist":
		weapons.drawn = weapons.best()
		weapons._shown_for = maxf(weapons._shown_for, seconds)


## Ends the fight at once without a winner, for example when the dungeon closes.
func send_away() -> void:
	if fight == null:
		return
	if fight.part == "end": # it is beaten already
		settle()
		return
	_lost()
	_over(false)


## One that turns into light is beaten: nothing of it may be lost if the home is saved or left before it is gone.
func settle() -> void:
	if fight == null or fight.part != "end" or _given:
		return
	_given = true
	tries.erase(_id)
	_give(_id, fight.tier, fight.r.level)
	if display:
		display.finish(true)
	beaten.emit(_id, fight.tier)


func _gentleness(id: String) -> int:
	var steps: Array = rules["all"]["gentle_after"]
	var count := 0
	for limit: float in steps:
		count += int(int(tries.get(id, 0)) >= int(limit))
	return count


# --- While one is awake -------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if fight == null:
		return
	if _leave_in > 0.0:
		_leave_in -= delta
		if _leave_in <= 0.0:
			_clear()
		return
	if fight.part in ["end", "away", "gone"]:
		return
	main.creatures._next_guest = maxf(main.creatures._next_guest, 8.0) # nothing else comes out of the dark now
	var at := court.to_local(main.player.global_position)
	var out := Vector2(at.x, at.z).length() > court.radius + AWAY or at.y < -DEEP
	_away = _away + delta if out else 0.0
	if _away > PATIENCE:
		_lost()


func _lost() -> void:
	if fight != null and fight.part not in ["end", "away", "gone"]:
		fight.give_up()


func _over(won: bool) -> void:
	if fight == null:
		return
	var id := _id
	var tier := fight.tier
	if won:
		settle()
		_leave_in = 2.8 # it turns into light meanwhile
	else:
		tries[id] = mini(int(tries.get(id, 0)) + 1, 99)
		if display:
			display.finish(false)
		var easier: bool = float(tries[id]) in rules["all"]["gentle_after"]
		main.progress.message.emit("%s withdraws and heals.%s" % [fight.title(), " It has grown careless: next time will be a little easier" if easier else ""])
		_clear()
		if main.tips:
			main.tips.happened("boss withdrew")
		withdrew.emit(id)


func _clear() -> void:
	_leave_in = 0.0
	_end_camera()
	if fight != null and is_instance_valid(fight):
		main.creatures.all.erase(fight)
		if main.creatures.target == fight:
			main.creatures.target = null
	if court != null and is_instance_valid(court):
		court.clear()
		court.queue_free()
	fight = null
	court = null


# --- What it gives --------------------------------------------------------------------

## The trophy always, with it something of its own the first time, then resources; more in higher tiers.
func _give(id: String, tier: int, level: int) -> void:
	var info: Dictionary = rules["bosses"][id]
	var more := 1.0 + float(rules["all"]["loot_per_tier"]) * tier + 0.03 * maxi(level - int(info.get("level", 5)), 0)
	var things := {}
	var table: Dictionary = info["drops"]
	var rolled := Loot.roll(table, _rng)
	for thing: String in rolled:
		things[thing] = maxi(roundi(rolled[thing] * more), 1)
	things[info["trophy"]] = 1 + int(tier >= 3) + int(tier >= 6)
	main.creatures.loot.drop(things, fight, 0.6, true)
	var first := int(main.progress.fact("boss " + id)) == 0
	main.progress.note("boss " + id)
	main.progress.note("bosses beaten")
	var best := "highest boss " + id
	if main.progress.fact(best) < tier + 1:
		main.progress.reach(best, tier + 1.0)
	main.progress.learn(roundi(float(info.get("knowledge", 40)) * (1.0 if first else 0.35) * (1.0 + 0.2 * tier)), info["name"])
	var gift: Dictionary = info.get("unique", {})
	if not gift.is_empty() and main.progress.claim("boss gift " + id):
		if gift.has("item"):
			main.progress.give(gift["item"], 1)
		main.progress.notice.emit("record", gift["name"], gift["about"])
	else:
		main.progress.message.emit("%s is beaten" % info["name"])


## Whether the gift of a boss is owned. For those that are not things but powers: "ember_edge" of Cinderjaw.
func owns(id: String) -> bool:
	return main.progress.claimed.has("boss gift " + id)


## What the player's blows gain from gifts, as a share: asked by weapons.gd.
func more_harm() -> float:
	var sum := 0.0
	for id: String in rules["bosses"]:
		var gift: Dictionary = rules["bosses"][id].get("unique", {})
		if gift.has("harm") and owns(id):
			sum += float(gift["harm"])
	return sum


## A trophy that stands somewhere gives a little: "trophies" in the data, part "trophy_<id>". Each counts once.
func bonus(key: String) -> float:
	var sum := 0.0
	for id: String in rules["bosses"]:
		if _stood.get("trophy_" + id, 0) > 0:
			sum += float(rules["bosses"][id].get("trophy_gives", {}).get(key, 0.0))
	return sum


func _on_built(part: String, _body: Variant, much: int) -> void:
	if part.begins_with("trophy_"):
		_stood[part] = maxi(int(_stood.get(part, 0)) + much, 0)
		main.apply_bonuses()


# --- The entrance -----------------------------------------------------------------------

## The camera looks at it for a moment and comes back. The player can move all the time.
func _look_at_it() -> void:
	if not show_entrance or main.player.get_camera() == null or not main.player.get_camera().current:
		return
	_camera = Camera3D.new()
	_camera.fov = main.player.get_camera().fov
	_camera.far = main.player.get_camera().far
	add_child(_camera)
	_camera.global_transform = main.player.get_camera().global_transform
	_camera_time = 0.0
	_camera.make_current()


func _process(delta: float) -> void:
	if _camera == null:
		return
	_camera_time += delta
	var own: Camera3D = main.player.get_camera()
	var long := float(fight.info.get("wake", 3.6)) if fight else 0.0
	if fight == null or fight.part != "wake" and _camera_time > long + 0.1 or not _camera.current:
		_end_camera()
		return
	var tall := float(fight.info["size"][1])
	var there := court.place(fight.spot, tall * 0.55)
	var side := court.global_basis * Vector3(-fight.ahead2().y, 0, fight.ahead2().x)
	var front := court.global_basis * Vector3(fight.ahead2().x, 0, fight.ahead2().y)
	var eye := there + front * (tall * 1.15 + 4.0) + side * (2.5 - 0.8 * _camera_time) + Vector3.UP * (1.6 - tall * 0.42)
	var hero := Transform3D(Basis.looking_at(there + Vector3.UP * 0.4 - eye), eye)
	var t := smoothstep(0.0, 0.9, _camera_time) * (1.0 - smoothstep(long - 0.75, long, _camera_time))
	_camera.global_transform = own.global_transform.interpolate_with(hero, t)
	_camera.fov = lerpf(own.fov, 62.0, t)
	if _camera_time >= long:
		_end_camera()


func _end_camera() -> void:
	if _camera != null:
		if _camera.current:
			main.player.get_camera().make_current()
		_camera.queue_free()
		_camera = null


# --- Saving -----------------------------------------------------------------------------

## A fight is not kept: after loading the boss is asleep.
func save_data() -> Dictionary:
	return { "tries": tries }


func load_data(data: Dictionary) -> void:
	if fight != null:
		if display:
			display.finish(false)
		_clear()
	tries = {}
	if data.get("tries") is Dictionary:
		for id: Variant in data["tries"]:
			if id is String and rules["bosses"].has(id):
				tries[id] = clampi(int(Save.number(data["tries"][id], 0)), 0, 99)
	_count_trophies.call_deferred()


## What stood already when the game was loaded.
func _count_trophies() -> void:
	_stood = {}
	for body: Node3D in main.building.placed_parts():
		var part := String(body.get_meta("part"))
		if part.begins_with("trophy_"):
			_stood[part] = int(_stood.get(part, 0)) + 1
	main.apply_bonuses()
