extends SceneTree
## What the creature tests share: starts the game in its own save folder, puts creatures in place
## and presses keys. The tests run without a window and faster than real time:
## godot --headless --fixed-fps 60 --path . --script res://tests/test_taming.gd [-- --only=mossback,riftclaw]

const Controls = preload("res://scripts/core/controls.gd")
const Save = preload("res://scripts/saves/save_game.gd")
const Species = preload("res://scripts/creatures/species.gd")
const Record = preload("res://scripts/creatures/record.gd")
const Creature = preload("res://scripts/creatures/creature.gd")

var failed := 0
var main: Node
var creatures: Node3D
var player: CharacterBody3D
var building: Node3D
var notes: Array[String] = []
var rows: Array = []
var only := PackedStringArray()
var options := {}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
		elif "=" in arg:
			options[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	create_timer(float(options.get("limit", "240")), true, false, true).timeout.connect(func() -> void:
		print("FAIL out of time")
		quit(2))
	Save.folder = "user://%s%s" % [get_script().resource_path.get_file().get_basename(), "_".join(only).left(40) + options.get("part", "")]
	Save.forced = true
	Controls.forced = true
	seed(7)
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Save.folder))
	for file in DirAccess.get_files_at(Save.folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.folder.path_join(file)))
	await prepare()
	await start()
	await _run()
	print("Results: %d failed" % failed)
	quit(1 if failed > 0 else 0)


func prepare() -> void:
	pass


func _run() -> void:
	pass


func kinds() -> Array:
	return Species.order().filter(func(id: String) -> bool: return Species.has_model(id) and (only.is_empty() or id in only))


func check(ok: bool, label: String) -> bool:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1
	return ok


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


## Waits until `ready` gives true, at most so many seconds.
func until(ready: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if ready.call():
			return true
		await physics_frame
	return false


func start(empty := true) -> void:
	if main != null:
		main.queue_free()
		await wait(3)
	notes.clear()
	main = load("res://main.tscn").instantiate()
	main.ready.connect(func() -> void: main.save_game.message.connect(func(text: String) -> void: notes.append(text)), CONNECT_ONE_SHOT)
	root.add_child(main)
	current_scene = main
	creatures = main.creatures
	player = main.player
	building = main.building
	creatures.message.connect(func(text: String) -> void: notes.append(text))
	creatures.prompt_changed.connect(func(now: Array) -> void: rows = now)
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = 12.0
	if empty:
		creatures.spawning = false
		clear()
	await wait(30)


func clear() -> void:
	if player.mount:
		creatures.dismount(true)
	for creature: Node3D in creatures.all.duplicate():
		creature.queue_free()
	creatures.all.clear()
	creatures.gear.clear()


func place(at: Vector3) -> void:
	player.global_position = at
	player._previous_position = at
	player.velocity = Vector3.ZERO


func look_at_point(at: Vector3) -> void:
	var way: Vector3 = at - (player.global_position + Vector3.UP * 1.5)
	player._pivot.rotation = Vector3(clampf(atan2(way.y, Vector2(way.x, way.z).length()), -0.6, 0.4), atan2(-way.x, -way.z), 0)


func tap(action: String, frames := 2) -> void:
	Input.action_press(action)
	await wait(frames)
	Input.action_release(action)
	await wait(1)


## Open ground on the home island with room around it.
func open_place(room := 3.0) -> Vector3:
	var best := Vector3(0, 1, 6)
	for x in range(-14, 15, 2):
		for z in range(-14, 15, 2):
			var hit: Dictionary = creatures._ray(Vector3(x, 25, z), Vector3(x, -5, z))
			if hit.is_empty() or hit["normal"].y < 0.96 or Vector2(x, z).length() < 4.0:
				continue
			var at: Vector3 = hit["position"]
			if creatures._room_at(at, room):
				return at
	return best


func friend(id: String, at: Vector3, growth := 1.0) -> Creature:
	var record: Record = Record.make(id, creatures.new_uid(), creatures._rng, 3)
	record.tamed = true
	record.mutation = ""
	record.name = "Test " + id
	record.growth = growth
	record.happiness = 90.0
	record.health = record.most("health")
	record.task = "stay"
	return creatures._add(record, at)


func saddle_up(c: Creature, tier := 0) -> void:
	creatures.gear.append({ "uid": creatures.new_uid(), "species": c.r.species, "tier": tier, "wear": 100.0 })
	creatures.equip(c, creatures.gear.back()["uid"])


func rich() -> void:
	for thing: String in ["wood", "stone", "crystal", "berry", "fiber", "honey", "meat", "hide", "chitin", "balm", "repair_kit", "armor_plates", "cargo_bags", "ornaments"]:
		building.inventory[thing] = 500
	building.inventory_changed.emit()
