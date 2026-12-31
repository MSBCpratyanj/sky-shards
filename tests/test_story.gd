extends "res://tests/support/expansion_test.gd"
## The end of the story at the spire: fragments, frame, energy, last guardian, Skyheart, and after.


func _run() -> void:
	var p: Node = main.progress
	var s: Node = main.spire
	give({ "wood": 200, "stone": 200, "crystal": 200 })
	use(s.body)
	check(p.has("visited spire"), "the spire is heard")
	use(s.body)
	check(p.has("repaired spire") and main.building.inventory["wood"] == 185, "and repaired")
	check(use_text(s.body) == "", "without fragments there is nothing else to do")
	for one: Node3D in main.ruins.sanctums:
		p.mark("fragment " + one.id)
		p.note("fragments")
	await wait(3)
	check(s._fragments.all(func(g: Node3D) -> bool: return g.visible), "five fragments circle around it")
	check(use_text(s.body).begins_with("Raise the frame"), "then it wants a frame")
	use(s.body)
	check(p.has("frame") and main.building.inventory["stone"] == 145, "which is paid for")
	check(use_text(s.body).begins_with("!The frame needs energy"), "then energy: %s" % use_text(s.body))
	use(s.body)
	for i in 2:
		var at := Vector3(s.position.x + 3.0 + i * 2.0, 0, s.position.z + 4.0)
		at.y = main.world.ground_height(at.x, at.z)
		var body: Node3D = main.building._put({ "id": "generator", "style": "stone", "building": null, "at": Transform3D(Basis.IDENTITY, at), "on": null })
		main.building.built.emit("generator", body)
	await wait(130)
	check(p.has("spire powered") and use_text(s.body) == "Wake the last guardian", "two generators are enough")
	use(s.body)
	await wait(10)
	if not main.guardians.busy():
		print("INFO the last guardian does not exist yet")
	p.mark("guardian skyheart")
	main.guardians.calmed.emit("skyheart")
	s._use()
	check(p.has("skyheart"), "the Skyheart is put together")
	await wait(340)
	check(s._heart.visible and s._pillar.visible and use_text(s.body) == "", "and shines over the spire")
	check(main.save_game.save(), "saved")
	await start()
	await wait(60)
	check(main.spire._heart.visible and main.spire._order > 0.99 and not main.spire._fragments[0].visible, "it still does after loading")
