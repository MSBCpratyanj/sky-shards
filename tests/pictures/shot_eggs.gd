extends "res://tests/support/creature_test.gd"
## Pictures of eggs: all kinds in a row, by night, near a fire with the card, and how one hatches. --out=C:/folder --show=kinds,night,card,hatch

var out := ""
var camera: Camera3D
var at := Vector3.ZERO


func prepare() -> void:
	out = options.get("out", "")
	DirAccess.make_dir_recursive_absolute(out)


func _run() -> void:
	rich()
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.far = 900.0
	root.add_child(camera)
	at = open_place(7.0)
	main.hud._set_help(false)
	for part: String in ["kinds", "night", "card", "hatch"]:
		if part in options.get("show", "kinds,night,card,hatch"):
			clear()
			for egg: Node3D in creatures.nests.eggs:
				egg.queue_free()
			creatures.nests.eggs.clear()
			main.hud.visible = false
			main.atmosphere.time_of_day = 10.0
			await call("_" + part)
	quit(0)


func save(file: String) -> void:
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))


func see(from: Vector3, to: Vector3) -> void:
	camera.make_current()
	camera.global_position = from
	camera.look_at(to)


func lay(id: String, to: Vector3, mutation := "") -> Node3D:
	var r: Record = Record.make(id, "e%s%d" % [id, randi()], creatures._rng, 1)
	r.tamed = true
	r.mutation = mutation
	r.hue = 0.0
	r.shade = 1.0
	var ground: Dictionary = creatures._ray(to + Vector3.UP * 5.0, to + Vector3.DOWN * 5.0)
	return creatures.nests.lay(r, ground["position"] if ground else to, [] as Array[String])


func _kinds() -> void:
	place(at + Vector3(0, 0.1, 14))
	main.world.cover_ground("eggs", Transform3D(Basis.IDENTITY, at), Vector2(6.0, 4.0))
	var ids := kinds()
	for part in 2:
		for egg: Node3D in creatures.nests.eggs:
			egg.queue_free()
		creatures.nests.eggs.clear()
		for i in 12:
			lay(ids[part * 12 + i], at + Vector3(i % 6 * 1.25 - 3.1, 0, i / 6 * 1.5 - 0.7))
		see(at + Vector3(0, 3.4, 7.6), at + Vector3(0, 0.25, 0.1))
		await wait(40)
		await save("eggs_%d" % part)


func _night() -> void:
	main.atmosphere.time_of_day = 23.5
	place(at + Vector3(0, 0.1, 14))
	var list := ["", "albino", "shadow", "golden", "prismatic"]
	for i in 5:
		lay(["mossback", "riftclaw", "skyrill", "petalfin", "wyrmcoil"][i], at + Vector3(i * 1.5 - 3.0, 0, 0), list[i])
		var young := friend("skyrill", at + Vector3(i * 1.7 - 3.4, 0, -2.2), 0.45)
		young.r.mutation = list[i]
		young._give_body_back()
		if young._light:
			young._light.free()
			young._light = null
		young.set_task("stay")
		young._until = 1e9
		young.face(at + Vector3(0, 0, 10))
	see(at + Vector3(0, 2.2, 7.0), at + Vector3(0, 0.5, -0.5))
	await wait(90)
	await save("eggs_night")


func _card() -> void:
	main.hud.visible = true
	place(at + Vector3(0, 0.1, 3.4))
	var def: Dictionary = building.definition("campfire")
	var fire: Node3D = building._put({ "id": "campfire", "style": def["styles"].keys()[0], "building": null, "at": Transform3D(Basis.IDENTITY, creatures._ray(at + Vector3(1.7, 5, -0.5), at + Vector3(1.7, -5, -0.5))["position"]), "on": null })
	building.built.emit("campfire", fire)
	var egg := lay("coralstrider", at)
	var a := friend("coralstrider", at + Vector3(-2.6, 0, -1.6))
	a.set_task("stay")
	a._until = 1e9
	egg.parents = [a.r.uid] as Array[String]
	egg.left = egg.total * 0.4
	for cam: Camera3D in main.find_children("*", "Camera3D", true, false):
		if player.is_ancestor_of(cam):
			cam.make_current()
	look_at_point(egg.middle())
	await wait(60)
	await save("egg_card")


func _hatch() -> void:
	place(at + Vector3(0, 0.1, 14))
	var egg := lay("mossback", at)
	egg.record.growth = 0.02
	see(at + Vector3(0.6, 1.3, 3.4), at + Vector3(0, 0.35, 0))
	egg.left = egg.total * 0.03
	await wait(45)
	await save("hatch_0")
	egg.left = 0.0
	await until(func() -> bool: return egg.broken(), 2.0)
	await wait(6)
	await save("hatch_1")
	await wait(14)
	await save("hatch_2")
	await wait(80)
	await save("hatch_3")
