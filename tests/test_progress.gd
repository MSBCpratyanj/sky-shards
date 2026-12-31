extends SceneTree
## Journal, quests, research, surveys and saves of the expansion, headless:
## godot --headless --fixed-fps 60 --path . --script res://tests/test_progress.gd

const Controls = preload("res://scripts/core/controls.gd")
const Save = preload("res://scripts/saves/save_game.gd")
const Progress = preload("res://scripts/progress/progress.gd")

var failed := 0
var main: Node
var notices: Array[String] = []


func _initialize() -> void:
	create_timer(220.0).timeout.connect(quit.bind(2))
	Save.folder = "user://test_progress"
	Save.forced = true
	Controls.forced = true
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Save.folder))
	for file in DirAccess.get_files_at(Save.folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.folder.path_join(file)))
	await _run()
	print("Results: %d failed" % failed)
	quit(1 if failed > 0 else 0)


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func start() -> void:
	if main != null:
		main.queue_free()
		await wait(3)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await wait(40)
	notices.clear()
	main.progress.notice.connect(func(kind: String, title: String, _text: String) -> void: notices.append(kind + ": " + title))


func _run() -> void:
	await start()
	var p: Progress = main.progress
	check(p.problems().is_empty(), "the data files are consistent %s" % [p.problems()])
	check(p.shown().get("id") == "wake", "a new game begins with the first chapter")

	# The spire.
	var spire: Node3D = main.spire.body
	check((spire.get_meta("use_text") as Callable).call() == "Listen to the spire", "the spire can be used")
	(spire.get_meta("use") as Callable).call()
	check(p.done.has("wake") and p.shown()["id"] == "hands", "looking at it finishes the first quest and opens the next")
	check(p.has("record spire_1") and p.knowledge > 0, "with its recording and knowledge (%d)" % p.knowledge)
	var before := p.knowledge
	p.find_record("spire_1")
	check(p.knowledge == before, "a recording pays only once")

	# Gathering counts through the real building code.
	var guard := 0
	while (p.fact("gathered wood") < 10 or p.fact("gathered stone") < 6) and guard < 80:
		var props := get_nodes_in_group("harvestable").filter(func(b: Node) -> bool: return b.get_meta("resource") in ["wood", "stone"] and p.fact("gathered " + b.get_meta("resource")) < 10)
		main.building.harvest(props[0])
		guard += 1
	check(p.done.has("hands"), "gathering finishes the second")

	# Anything done early counts later.
	p.note("tamed any")
	check(not p.done.has("friend"), "a later quest does not finish before its turn")
	p.note("built base")
	p.note("built workbench")
	check(p.done.has("shelter") and p.done.has("friend"), "but counts what was done before it opened")

	main.building.inventory["wood"] = 0
	check((spire.get_meta("use_text") as Callable).call().begins_with("!"), "repairing needs material")
	main.building.inventory.merge({ "wood": 50, "stone": 50, "crystal": 50 }, true)
	(spire.get_meta("use") as Callable).call()
	check(p.has("journal") and main.building.inventory["wood"] == 35, "the repaired spire opens the journal")

	# Research.
	p.knowledge = 24
	check(p.tech_problem("trail_food").begins_with("Needs Careful"), "a technology names what it needs first")
	check(p.buy("foraging") and p.knowledge == 24 and p.done.has("t_research"), "research costs 10, and the first one earns 10")
	check(not p.buy("foraging") and p.knowledge == 24, "and cannot be bought twice")
	check(not p.buy("stout_heart"), "or without the one before it")
	check(p.tech_problem("purifier") != "" and p.tech_problem("sunleaf") != "", "story technologies wait for the story")
	check(is_equal_approx(p.bonus("gather"), 0.2), "its bonus works")
	p.unlock("stout_heart")
	await wait(3)
	check(is_equal_approx(main.player.most_health(), 125.0), "more health is passed on to the player")
	main.player.heal(1000)
	check(is_equal_approx(main.player.health, 125.0), "and can be healed up to")

	# Surveying.
	var found := 0
	for i in 3:
		main.player.global_position = main.discovery.stones["home"][i].global_position + Vector3.UP * 0.2
		await wait(30)
	found = main.discovery.found("home")
	check(found >= 3 and p.fact("survey home") >= 50.0, "walking to marker stones surveys the island (%d)" % found)
	check(p.has("record home_1"), "and finds a record")
	for id: String in main.discovery.stones:
		var stones: Array = main.discovery.stones[id]
		var apart := 100.0
		for a: Variant in stones:
			for b: Variant in stones:
				if a != null and b != null and a != b:
					apart = minf(apart, a.position.distance_to(b.position))
		if apart <= 1.5:
			print("INFO ", stones.map(func(s: Variant) -> Variant: return s.position if s else null))
		check(apart > 1.5, "the stones of %s stand apart (%.1f m)" % [id, apart])

	# Seeing and visiting an island.
	var grove: Node3D = main.discovery.island("grove")
	main.player.flying = false
	main.player.global_position = grove.global_position + Vector3.UP * (grove.height_at(0, 0) + 0.3)
	await wait(30)
	check(p.has("visited grove") and p.has("discovered grove"), "standing on Grove counts as a visit")
	check(p.done.has("grove_1"), "and finishes the first step of its chapter")
	check(main.discovery.stage("grove") == 1, "its stage is Discovered")

	# Saving.
	check(main.save_game.save(), "the home is saved")
	var knowledge := p.knowledge
	var done := p.done.size()
	await start()
	p = main.progress
	await wait(20)
	check(p.knowledge == knowledge and p.done.size() == done, "knowledge and quests are kept (%d, %d)" % [p.knowledge, p.done.size()])
	check(p.knows("foraging") and p.has("record spire_1") and main.discovery.found("home") == found, "technologies, records and surveys too")
	check(notices.is_empty(), "loading announces nothing again %s" % [notices])
	check(is_equal_approx(main.player.most_health(), 125.0), "bonuses are back")

	# A home from before the expansion.
	var path := Save.folder.path_join("home.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	data["version"] = 2
	for key: String in ["progress", "discovery", "spire"]:
		data.erase(key)
	data["world"]["docked"] = { "quarry": [32.0, -0.5, -12.0, 0.4] }
	data["creatures"]["seen"] = { "mossback": { "tamed": 1, "beaten": 0, "ridden": true } }
	data["building"]["inventory"]["hide"] = 7
	main.save_game.enabled = false
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	await start()
	p = main.progress
	await wait(20)
	check(p.has("docked quarry") and p.has("tamed mossback") and p.has("rode mossback"), "an older home keeps its islands and friends")
	check(main.building.inventory["hide"] == 7 and p.fact("gathered hide") == 7, "and its belongings")
	check(main.building.locked(main.building.definition("anchor_tower")) == "", "nothing old is locked")
	check(p.shown().get("id") == "wake", "the story starts at its beginning")
	(main.spire.body.get_meta("use") as Callable).call()
	check(p.done.has("hands"), "and skips what is already there (%s)" % p.shown().get("id"))
	check(p.fact("knowledge") >= 0, "done")
