extends "res://tests/support/creature_test.gd"
## Pictures of creatures at work at home. --out=C:/folder --only=haul,power,guard,garden,page  --night picture of the guard is taken at midnight.

const Jobs = preload("res://scripts/creatures/jobs.gd")

var out := ""
var camera: Camera3D
var at := Vector3.ZERO


func prepare() -> void:
	out = options.get("out", "")
	DirAccess.make_dir_recursive_absolute(out)


func _run() -> void:
	rich()
	camera = Camera3D.new()
	camera.fov = 50.0
	camera.far = 900.0
	root.add_child(camera)
	at = open_place(7.0)
	main.atmosphere.time_of_day = 10.0
	building.inventory["stone"] = 500
	place(at + Vector3(0, 0.1, 12.0))
	for part: String in ["haul", "power", "garden", "guard", "page"]:
		if only.is_empty() or part in only:
			clear()
			for body: Node3D in building.placed_parts():
				building.remove(body)
			await wait(70)
			main.hud.visible = false
			await call("_" + part)
	quit(0)


func put(id: String, to: Vector3, turn := 0.0) -> Node3D:
	var def: Dictionary = building.definition(id)
	var ground: Dictionary = creatures._ray(to + Vector3.UP * 6.0, to + Vector3.DOWN * 6.0)
	var body: Node3D = building._put({ "id": id, "style": def["styles"].keys()[0], "building": null, "at": Transform3D(Basis(Vector3.UP, turn), ground["position"] if ground else to), "on": null })
	building.built.emit(id, body)
	return body


func worker(id: String, task: String, to: Vector3) -> Creature:
	var c := friend(id, to)
	c.r.hunger = 100.0
	c.r.mutation = ""
	c.r.hue = 0.0
	c.set_task(task)
	return c


func save(file: String) -> void:
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))


func see(from: Vector3, to: Vector3) -> void:
	camera.make_current()
	camera.global_position = from
	camera.look_at(to)


func _haul() -> void:
	var crate := put("crate", at + Vector3(2.5, 0, 0), 0.4)
	put("crate", at + Vector3(3.6, 0, 0.9), 1.1)
	var c := worker("coralstrider", "stay", at + Vector3(1.0, 0, -2))
	c.r.bag = {}
	saddle_up(c, 1)
	creatures.wear(c, "bags", true)
	var from := Node3D.new()
	creatures.add_child(from)
	from.global_position = at + Vector3(-2.5, 0.3, 0.5)
	creatures.loot.drop({ "stone": 8, "hide": 3, "honey": 4 }, from, 0.0)
	see(at + Vector3(0.5, 2.6, 7.0), at + Vector3(0, 0.8, 0))
	await wait(60)
	await save("haul_before")
	c.set_task("transport")
	await until(func() -> bool: return c.work.says == "Picks things up" and c._flat(at + Vector3(-2.5, 0, 0.5)) < 2.6, 12.0)
	await save("haul_fetch")
	await until(func() -> bool: return main.storage.filled(crate) > 0 or c.work.says == "Brings things to a crate" and c._flat(crate.global_position) < 2.6, 25.0)
	await save("haul_crate")


func _power() -> void:
	var machine := put("crusher", at)
	put("generator", at + Vector3(4.0, 0, -3.0))
	var c := worker("stormshell", "stay", at + Vector3(-5, 0, 1))
	see(at + Vector3(-3.0, 2.2, -6.5), at + Vector3(-1.4, 1.0, 0))
	await wait(50)
	await save("power_before")
	c.set_task("power")
	await until(func() -> bool: return main.energy.helped(machine), 25.0)
	await wait(60)
	for i in 3:
		await until(func() -> bool: return creatures.moves._beams.any(func(b: Dictionary) -> bool: return b["on"] and b["left"] > 0.2), 4.0)
		await save("power_%d" % i)
		await wait(15)


func _garden() -> void:
	for i in 3:
		put("garden_bed", at + Vector3(i * 2.4 - 2.4, 0, 0))
	var c := worker("rootling", "work", at + Vector3(0, 0, -3))
	see(at + Vector3(1.0, 2.6, 7.0), at + Vector3(0, 0.7, 0))
	await until(func() -> bool: return c.rig != null and c.rig.acting(), 15.0)
	await wait(12)
	await save("garden")


func _guard() -> void:
	main.atmosphere.time_of_day = 23.5
	put("campfire", at)
	var c := worker("riftclaw", "guard", at + Vector3(2, 0, 0))
	await wait(60 * 5)
	var foe: Creature = creatures.add_wild("gloomskitter", "home", c.global_position + Vector3(-4, 0.3, -2), 6)
	for i in 3:
		await wait(45)
		var middle: Vector3 = (c.global_position + foe.global_position) * 0.5 if is_instance_valid(foe) else c.global_position
		see(middle + Vector3(1.0, 2.6, 6.5), middle + Vector3.UP)
		await save("guard_%d" % i)


func _page() -> void:
	main.hud.visible = true
	main.hud._set_help(false)
	player._pivot.get_node_or_null("Camera3D")
	var c := worker("stormshell", "transport", at)
	c.r.name = "Rosa"
	place(at + Vector3(0, 0.1, 5.0))
	look_at_point(c.middle())
	camera.current = false
	for cam: Camera3D in main.find_children("*", "Camera3D", true, false):
		if player.is_ancestor_of(cam):
			cam.make_current()
	await wait(60)
	await save("card_trouble")
	main.hud._craft_closed = -1000
	main.hud.open_creature_page(c)
	main.hud._page.show_page("orders")
	await wait(60)
	await save("page_orders")
