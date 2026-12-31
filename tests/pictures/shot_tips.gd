extends "res://tests/support/expansion_test.gd"
## Pictures of the tips: --only=card, page or loading. --size=1600x900, --ui=1.4

const Gfx = preload("res://scripts/core/gfx.gd")
const Loading = preload("res://scripts/ui/loading.gd")


func _run() -> void:
	main.creatures.spawning = false
	if options.has("size"):
		root.size = Vector2i(int(options["size"].get_slice("x", 0)), int(options["size"].get_slice("x", 1)))
	Gfx.instance.set_value("ui_scale", float(options.get("ui", "1")))
	main.hud._set_help(false)
	stand(main.world, Vector3(0, 0.6, 3))
	await frames(40)
	for part: String in ["card", "page", "loading"]:
		if options.get("only", part) == part:
			await call("_" + part)


func _card() -> void:
	give({ "wood": 50, "stone": 60, "crystal": 70, "berry": 8 })
	await frames(30)
	await save("no_tip_%s" % options.get("ui", "1"))
	for id: String in ["night", "crystal"]:
		main.tips.tell(id)
		await frames(50)
		await save("tip_%s_%s" % [id, options.get("ui", "1")])


func _page() -> void:
	for id: String in ["build", "turn", "crystal"]:
		main.tips.tell(id)
	main.hud.open_inventory()
	main.hud.show_tab("journal")
	main.hud._journal.show_page("tips")
	main.hud._journal._pages["tips"]._chosen = "build"
	main.hud._journal.refresh()
	await frames(30)
	await save("tips_page")
	main.hud.close_journal()


func _loading() -> void:
	for i in 2:
		var picture := Loading.new()
		root.add_child(picture)
		await frames(6)
		await save("loading_%d" % i)
		picture.free()
