extends "res://tests/support/expansion_test.gd"
## Pictures of mastery, expeditions and outposts. -- --out=C:/folder [--only=pages|charms|light] --time=10

const Record = preload("res://scripts/creatures/record.gd")

var c: Node
var cr: Node3D


func _run() -> void:
	c = main.companions
	cr = main.creatures
	cr.spawning = false
	for creature: Node3D in cr.all.duplicate():
		creature.queue_free()
	cr.all.clear()
	main.progress.mark("journal")
	give({ "wood": 140, "stone": 90, "crystal": 22, "berry": 35, "fiber": 40, "honey": 6, "hide": 8, "meat": 12 })
	var only: String = options.get("only", "")
	if only in ["", "charms"]:
		await _charms()
	if only in ["", "pages"]:
		await _pages()
	if only in ["", "light"]:
		await _light()


func friend(id: String, at: Vector3, name: String, level := 4) -> Node3D:
	var r: RefCounted = Record.make(id, cr.new_uid(), cr._rng, level)
	r.tamed = true
	r.mutation = ""
	r.name = name
	r.happiness = 90.0
	r.loyalty = 70.0
	r.trust = 80.0
	r.hunger = 85.0
	r.health = r.most("health")
	r.task = "stay"
	var one: Node3D = cr._add(r, at)
	var ground: Vector3 = one.ground(at + Vector3.UP * 4.0, 4.0, 12.0)
	one.global_position = ground if ground.is_finite() else at
	one.set_nest(one.global_position)
	return one


func _charms() -> void:
	main.hud.visible = false
	var at := Vector3(0, 60, 0)
	var floor_ := StaticBody3D.new() # a stage in the sky, so that nothing stands in the way
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(30, 1, 12)
	var slab := MeshInstance3D.new()
	slab.mesh = BoxMesh.new()
	slab.mesh.size = box.shape.size
	slab.material_override = StandardMaterial3D.new()
	slab.material_override.albedo_color = Color("4f6a58")
	floor_.add_child(box)
	floor_.add_child(slab)
	floor_.position = at - Vector3(0, 0.5, 0)
	main.add_child(floor_)
	main.player.global_position = at + Vector3(0, 0.2, 5)
	var row := [["mossback", 1], ["skyrill", 2], ["shardback", 3], ["dewbell", 3], ["riftclaw", 2], ["wyrmcoil", 3]]
	var all := []
	for i in row.size():
		var one := friend(row[i][0], at + Vector3(i * 3.6 - 9.0, 0, 0), "A")
		one._yaw = PI
		one._until = 1e9
		c.mastery[one.r.uid] = { "deeds": 1.0, "rank": row[i][1] }
		c._apply(one.r)
		one.show_rank()
		all.append(one)
	await wait(50)
	view(at + Vector3(0, 3.2, 12.0), at + Vector3(0, 1.5, 0), 60.0)
	await frames(30)
	await save("charms")
	for i in [1, 2, 5]:
		var one: Node3D = all[i]
		var top: Vector3 = one.rig.top()
		view(top + Vector3(0.6, 0.5, 2.6), top - Vector3(0, 0.2, 0), 50.0)
		await frames(12)
		await save("charm_%d" % row[i][1] if i != 5 else "charm_wyrm")
	for one: Node3D in all:
		one.queue_free()
	cr.all.clear()
	floor_.queue_free()
	main.player.global_position = Vector3(0, 1, 5)
	main.hud.visible = true


func _pages() -> void:
	var eye := root.get_node_or_null("Eye")
	if eye:
		eye.queue_free()
	var p: Node = main.progress
	for id: String in ["grove", "quarry", "marsh"]:
		main.discovery._sight(id)
	for tech: String in ["kinship", "travellers", "outposts"]:
		p.unlock(tech)
	var list := [["mossback", "Rosa"], ["bramblekin", "Knot"], ["petalfin", "Zephyr"], ["cloudbison", "Cumulus"], ["riftclaw", "Edge"], ["shardback", "Flint"], ["dewbell", "Drizzle"], ["skyrill", "Mochi"]]
	var all := []
	for i in list.size():
		all.append(friend(list[i][0], Vector3(i * 2.0 - 8.0, 0, 9), list[i][1]))
	await wait(10)
	c.deed(all[0].r, "harvest berry", 27.0)
	c.deed(all[4].r, "calm", 40.0)
	c.deed(all[5].r, "harvest stone", 60.0)
	c.send("gathering", [all[1].r.uid])
	c.trips[0]["chance"] = 1.0
	c.pass_time(0.4)
	c.send("relics", [all[2].r.uid, all[4].r.uid])
	c.pass_time(0.2)
	await wait(5)
	main.hud._notices.clear()
	main.hud.open_journal("companions")
	var page: Control = main.hud._journal._pages["companions"]
	page._type = "plants"
	page._choose(all[0].r.uid)
	page._choose(all[6].r.uid)
	await frames(30)
	await save("trips")
	page._crew = []
	page._part = "posts"
	page._friend = all[5].r.uid
	page.refresh()
	await frames(20)
	await save("found")
	c.found("cinder_rock", "mining", all[5].r.uid)
	c.pass_time(1.1)
	c.upgrade("cinder_rock")
	page._friend = all[3].r.uid
	page.refresh()
	await frames(20)
	await save("outpost")
	main.hud._notices.clear()
	main.hud.close_journal()
	await frames(30)
	main.hud.open_creature_page(all[0])
	await frames(20)
	await save("creature")
	main.hud._page.away = cr.absent[-1].uid
	main.hud._page.refresh()
	await frames(20)
	await save("creature_away")
	main.hud.close_creature_page()


func _light() -> void:
	main.atmosphere.time_of_day = 22.0
	main.hud.visible = false
	c.outposts["cinder_rock"] = { "type": "mining", "level": 1, "crew": [], "store": {}, "part": {}, "fed": 99.0, "hungry": false, "supplies": true, "wait": 0.0, "auto": 99.0, "learned": 0 }
	await wait(80)
	var islet: Vector3 = c._islets["cinder_rock"].global_position
	view(islet + Vector3(-14, 9, -34), islet + Vector3(0, 3, 0), 50.0)
	await frames(40)
	await save("light")
