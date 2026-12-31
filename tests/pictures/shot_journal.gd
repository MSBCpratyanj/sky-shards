extends SceneTree
## Pictures of the journal, the tracker and a notice.
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/pictures/shot_journal.gd -- --out=C:/folder --time=10 [--only=research]"

const Controls = preload("res://scripts/core/controls.gd")

var out := ""
var main: Node


func _initialize() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	create_timer(80.0).timeout.connect(quit.bind(2))
	Controls.forced = true
	await process_frame
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _settle(60)
	var p: Node = main.progress
	if only == "" or only == "play":
		p.mark("visited spire")
		await _settle(60)
		await _save("play")
	p.note("gathered wood", 20)
	p.note("gathered stone", 20)
	p.note("built base")
	p.note("built workbench")
	p.note("tamed any")
	p.mark("repaired spire")
	p.mark("journal")
	p.unlock("sparks")
	p.mark("puzzle grove")
	p.mark("restored grove")
	for id: String in ["grove", "quarry", "storm"]:
		main.discovery._sight(id)
	p.mark("visited grove")
	main.discovery._read("home", 0)
	main.discovery._read("home", 1)
	main.discovery._read("home", 2)
	p.knowledge = 80
	for id: String in ["foraging", "seeds", "surveying", "kinship"]:
		p.unlock(id)
	main.hud._notices.clear()
	main.hud.open_journal("story")
	for page: Array in main.hud._journal.PAGES:
		if only != "" and only != page[0]:
			continue
		main.hud._journal.show_page(page[0])
		if page[0] == "research":
			main.hud._journal._pages["research"]._chosen = "trail_food"
			main.hud._journal.refresh()
		await _settle(25)
		await _save(page[0])
	quit()


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
	print("saved ", file)
