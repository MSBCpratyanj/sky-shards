extends Node3D
## The eggs of tamed creatures. An egg lies where its parents were, needs time, and less of it where it is warm: beside a
## fire or a burning lamp, or with a parent near. creatures.gd owns this and turns a hatched egg into a creature.

const Gfx = preload("res://scripts/core/gfx.gd")
const Save = preload("res://scripts/saves/save_game.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const Egg = preload("res://scripts/creatures/egg.gd")
const Record = preload("res://scripts/creatures/record.gd")

const STEP := 0.5
const MINUTES := 0.3 ## for each minute that its kind needs to grow up; "minutes" of "egg" in data/species.json goes before
const FIRE := 1.5 ## what a fire or a lamp adds to 1
const PARENT := 0.5 ## and a parent
const FIRE_REACH := 5.5
const PARENT_REACH := 6.0
const REACH := 5.5 ## metres at which one can look at it

var eggs: Array[Egg] = []
var dark := 0.0 ## of the night

var _m: Node3D
var _wait := 0.0


func setup(manager: Node3D) -> void:
	_m = manager


## Lays an egg at a place in the world. The young one is known from now on.
func lay(young: Record, at: Vector3, parents: Array[String]) -> Egg:
	var egg := Egg.new()
	egg.setup(young)
	egg.parents = parents
	egg.total = seconds(young.info)
	egg.left = egg.total
	add_child(egg)
	egg.global_position = at
	eggs.append(egg)
	_feel(egg)
	return egg


static func seconds(info: Dictionary) -> float:
	return float(info.get("egg", {}).get("minutes", float(info["growth"]) * MINUTES)) * 60.0


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = STEP
	dark = _m.night()
	for egg in eggs:
		_feel(egg)
		_hold(egg)
	tick(STEP)


## Also called by survival/bed.gd for the hours of a night that go by at once.
func tick(time: float) -> void:
	for egg in eggs.duplicate():
		egg.left -= time * egg.warmth
		if egg.left <= 0.0:
			eggs.erase(egg)
			egg.burst()
			_m.hatch(egg)


## What keeps it warm.
func _feel(egg: Egg) -> void:
	egg.warmth = 1.0
	egg.warmed_by = ""
	var names := PackedStringArray()
	var source := _heat(egg.global_position)
	if source != "":
		egg.warmth += FIRE
		names.append(source)
	for uid in egg.parents:
		var parent: Node3D = _m.find(uid)
		if parent and parent.alive() and parent.global_position.distance_to(egg.global_position) < PARENT_REACH:
			egg.warmth += PARENT
			names.append(parent.title())
			break
	egg.warmed_by = " and ".join(names)


## The name of a fire or burning lamp beside a place, or "". Any part with "light" or "warms" in data/parts.json counts.
func _heat(at: Vector3) -> String:
	for part: Node3D in _m._building.placed_parts():
		if part.global_position.distance_to(at) > FIRE_REACH:
			continue
		var def: Dictionary = _m._building.definition(part.get_meta("part"))
		if not def.has("light") and not def.has("warms"):
			continue
		if def.get("energy", {}).has("uses") and not (_m.jobs.energy() and _m.jobs.energy().burns(part)):
			continue
		return "the " + String(def["name"]).to_lower()
	for creature: Node3D in _m.all:
		if creature.lantern and creature.alive() and creature.global_position.distance_to(at) < FIRE_REACH:
			return creature.title()
	return ""


## The floor under it can be taken away. Then it is brought to the workbench.
func _hold(egg: Egg) -> void:
	var at := egg.global_position
	if not at.is_finite() or _m._ray(at + Vector3.UP * 0.6, at + Vector3.DOWN * 1.0).is_empty():
		var ground: Dictionary = _m._ray(at + Vector3.UP * 0.6, at + Vector3.DOWN * 8.0) if at.is_finite() else {}
		if ground.is_empty():
			at = _m.base()
			ground = _m._ray(at + Vector3.UP * 3.0, at + Vector3.DOWN * 5.0)
		if not ground.is_empty():
			egg.global_position = ground["position"]


## The egg that the player looks at, or null.
func in_view(camera: Camera3D, chest: Vector3) -> Egg:
	var best: Egg = null
	var least := 1.0
	var way := -camera.global_basis.z
	for egg in eggs:
		var middle := egg.middle()
		if chest.distance_to(middle) > REACH:
			continue
		var along := (middle - camera.global_position).dot(way)
		var off := (camera.global_position + way * along).distance_to(middle) / 0.8
		if along > 0.0 and off < least and _m._ray(chest, middle).is_empty():
			least = off
			best = egg
	return best


## As creatures.gd card_of().
func card_of(egg: Egg) -> Dictionary:
	return { "name": "Egg", "kind": "%s egg" % egg.record.info["name"], "level": 0, "rarity": "common", "stage": "Adult", "tamed": true, "hostile": false, "points": 0, "hint": "",
			"bars": [["Hatches", egg.share(), "egg", time_text(egg)], ["Warmth", warm_share(egg), "warmth", warm_text(egg)]],
			"sign": sign_of(egg) }


func sign_of(egg: Egg) -> Array:
	if egg.share() > 0.9:
		return ["egg", "It is about to hatch", Style.ACCENT]
	if egg.warmed_by == "":
		return ["warmth", "A fire or lamp helps", Style.SECOND]
	return ["warmth", "Kept warm by %s" % egg.warmed_by, Style.SECOND]


static func time_text(egg: Egg) -> String:
	var time := ceili(maxf(egg.left, 0.0) / egg.warmth)
	return "%d:%02d" % [time / 60, time % 60]


static func warm_share(egg: Egg) -> float:
	return (egg.warmth - 0.6) / (0.4 + FIRE + PARENT)


static func warm_text(egg: Egg) -> String:
	return "Cool" if egg.warmth < 1.2 else ("Mild" if egg.warmth < 1.0 + FIRE else "Warm")


# --- Saving -----------------------------------------------------------------

func save_data() -> Array:
	return eggs.map(func(egg: Egg) -> Dictionary:
		var at := egg.global_position
		return { "young": egg.record.to_data(), "left": egg.left, "at": [at.x, at.y, at.z], "parents": egg.parents })


## `taken`: the uid of everyone who is there already.
func load_data(data: Variant, taken: Dictionary) -> void:
	for egg in eggs:
		egg.queue_free()
	eggs.clear()
	for row: Variant in Save.list(data):
		if not row is Dictionary or _m.family() >= _m.MOST_FRIENDS:
			continue
		var young: Record = Record.from_data(row.get("young"))
		if young == null or not young.tamed or taken.has(young.uid):
			continue
		taken[young.uid] = true
		var at: Array = Save.list(row.get("at"))
		var place: Vector3 = _m.base()
		if at.size() == 3:
			place = Vector3(Save.number(at[0], place.x), Save.number(at[1], place.y), Save.number(at[2], place.z))
		var parents: Array[String] = []
		for uid: Variant in Save.list(row.get("parents")).slice(0, 2):
			if uid is String:
				parents.append(uid)
		var egg := lay(young, place, parents)
		egg.left = clampf(Save.number(row.get("left"), egg.total), 1.0, egg.total)
