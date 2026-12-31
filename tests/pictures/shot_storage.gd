extends "res://tests/support/expansion_test.gd"
## Pictures of crates, their page, prices with crates, rebuilding in stone, and the view from above.
## -- --out=C:/folder --only=crate,page,prices,upgrade,above --scale=1.4

const Grid = preload("res://scripts/building/building_grid.gd")
const Houses = preload("res://tests/support/houses.gd")
const Gfx = preload("res://scripts/core/gfx.gd")
const THINGS := { "wood": 132, "stone": 87, "crystal": 41, "berry": 14, "hide": 12, "fiber": 26, "honey": 6, "meat": 8, "chitin": 9, "balm": 2, "repair_kit": 1,
	"cargo_bags": 1, "blade": 1, "seedling": 3, "ration": 4, "tonic": 2 }

var b: Node3D
var s: Node3D


func _run() -> void:
	b = main.building
	s = main.storage
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = 14.5
	main.creatures.spawning = false
	give(THINGS)
	main.player.global_position = Vector3(4, main.world.ground_height(4, 6) + 0.1, 6)
	await frames(500)
	Gfx.instance.set_value("ui_scale", float(options.get("scale", "1.0")))
	await frames(10)
	for part in String(options.get("only", "crate,page,prices,upgrade,above")).split(","):
		await call("_" + part)


func put(id: String, at: Vector3, on: Node3D = null) -> Node3D:
	if on == null:
		at.y = main.world.ground_height(at.x, at.z)
	var body: Node3D = b._put({ "id": id, "style": b.definition(id)["styles"].keys()[0], "building": null, "at": Transform3D(Basis(Vector3.UP, 0.3), at), "on": on })
	b.built.emit(id, body)
	return body


func own_eyes() -> void:
	main.player.get_camera().make_current()


func tap(action: String) -> void:
	Input.action_press(action)
	await wait(3)
	Input.action_release(action)
	await wait(3)


func aim(goal: Vector3) -> void:
	for i in 8:
		var way: Vector3 = (goal - main.player.get_camera().global_position).normalized()
		main.player._pivot.rotation = Vector3(asin(way.y), atan2(-way.x, -way.z), 0)
		await frames(4)


func _crate() -> void:
	main.hud.visible = false
	var one := put("crate", Vector3(6, 0, 9))
	var two := put("crate", Vector3(7.3, 0, 8.8))
	s.put(two, "wood", 30)
	var at := one.global_position + Vector3(0.6, 0.4, 0)
	view(at + Vector3(1.0, 1.4, 2.6), at, 45.0)
	await frames(60)
	await save("crate_empty_and_full")
	own_eyes()
	main.hud.visible = true
	main.player.global_position = two.global_position + Vector3(0.5, 0.1, 2.0)
	await aim(two.global_position + Vector3.UP * 0.6)
	await frames(60)
	await save("crate_prompt")
	b.remove(one)
	b.remove(two)
	give(THINGS)


func _page() -> void:
	var crate := put("crate", Vector3(6, 0, 9))
	give({ "wood": 320, "stone": 200 })
	s.put(crate, "wood", 188)
	s.put(crate, "stone", 113)
	s.put(crate, "honey", 4)
	s.put(crate, "star_blade", 1)
	s.put(crate, "meat", 5)
	s.open(crate)
	await frames(80)
	await save("page")
	main.hud._pages["Crate"]["page"].choose("stone", true)
	await frames(20)
	await save("page_take")
	main.hud.close_page()
	b.remove(crate)
	give(THINGS)
	await frames(40)


func _prices() -> void:
	var crate := put("crate", Vector3(6, 0, 9))
	give({ "wood": 200, "stone": 120, "crystal": 41, "meat": 8, "berry": 14 })
	s.put(crate, "wood", 197)
	s.put(crate, "stone", 120)
	s.put(crate, "crystal", 20)
	s.put(crate, "meat", 7)
	s.put(crate, "berry", 13)
	b.choose("wall", "wood")
	b.assign(6, "berry")
	b.choose("wall", "wood")
	await frames(380)
	await save("hotbar")
	main.hud.open_build_menu()
	await frames(60)
	await save("build_menu")
	main.hud.close_build_menu()
	await frames(20)
	b.select(-1)
	b.bench_used.emit()
	await frames(60)
	await save("workbench")
	main.hud._craft.show_page(1)
	await frames(30)
	await save("saddles")
	main.hud._craft.show_page(0)
	main.hud.close_craft_menu()
	await create_timer(0.4).timeout
	var fire := put("campfire", Vector3(4, 0, 9))
	main.survival.cooking.open(fire)
	await frames(60)
	await save("campfire")
	main.hud.close_page()
	b.remove(fire)
	b.remove(crate)
	give(THINGS)


func _house(style: String, plan: Array) -> Object:
	give({ "wood": 900, "stone": 900, "crystal": 200 })
	main.player.global_position = Vector3(9, main.world.ground_height(9, 9) + 0.2, 9)
	var plot: Transform3D = await Houses.clear_plot(b, Vector3(0, 0, 2.1), 5.0)
	var made: Dictionary = await Houses.build(b, plot, style, plan)
	print("refused ", made["refused"])
	return made["building"]


func _upgrade() -> void:
	var home: Object = await _house("wood", Houses.cottage())
	var middle: Vector3 = home.node.global_transform * Vector3(1.5, 1.6, -1.5)
	main.player.global_position = home.node.global_transform * Vector3(1.8, 0.0, 6.4) + Vector3.UP * 0.3
	b.choose("wall", "stone")
	await frames(400)
	var goal: Vector3 = home.node.global_transform * Vector3(3.6, 1.2, 1.5)
	await aim(goal)
	await frames(30)
	await save("upgrade_hint")
	Input.action_press("switch_material")
	await wait(28)
	await save("upgrade_ring")
	await wait(30)
	Input.action_release("switch_material")
	await frames(20)
	await save("upgrade_one")
	main.hud.visible = false
	b.select(-1)
	view(middle + Vector3(7, 4, 9), middle, 55.0)
	await frames(40)
	await save("house_mixed")
	for body: Node3D in home.bodies.values():
		b.upgrade.improve(body)
	await frames(40)
	await save("house_stone")
	main.hud.visible = true
	own_eyes()
	for body: Variant in home.bodies.values().duplicate():
		if is_instance_valid(body):
			b.remove(body)
	await frames(90)


func _above() -> void:
	var home: Object = await _house("wood", Houses.tower_house())
	var floor_part: Node3D = home.bodies[Vector4i(0, 0, 0, Grid.FLOOR)]
	var top: Vector3 = floor_part.global_position
	put("workbench", top + Vector3(-0.2, 0, -3.6), floor_part)
	put("lamp", top + Vector3(-1.0, 0, 0.9), floor_part)
	s.put(put("crate", top + Vector3(0.6, 0, -0.5), floor_part), "wood", 40)
	main.player.global_position = home.node.global_transform * Vector3(1.5, 0.0, 5.4) + Vector3.UP * 0.4
	main.player._pivot.rotation = Vector3(-0.25, 0.1, 0)
	await frames(60)
	await save("above_0_before")
	b.choose("crate", "wood")
	await tap("build_view")
	b.overview._goal = home.node.global_transform * Vector3(1.6, 0, -1.6)
	await frames(100)
	await save("above_1_ground")
	b.choose("floor", "wood")
	await tap("jump")
	await frames(60)
	await save("above_2_first")
	b.choose("roof", "wood")
	await tap("jump")
	b.overview._goal = home.node.global_transform * Vector3(-3.0, 0, -0.5)
	await frames(60)
	await save("above_3_roof")
	b.choose("foundation", "stone")
	await tap("sprint")
	await tap("sprint")
	b.overview._goal = home.node.global_transform * Vector3(6.0, 0, -1.0)
	b.overview._turn += 0.6
	b.overview._far_goal = 20.0
	await frames(90)
	await save("above_4_foundation")
	Gfx.instance.set_value("ui_scale", 1.4)
	b.overview._far_goal = 11.0
	b.overview._goal = home.node.global_transform * Vector3(0.6, 0, -1.6)
	b.choose("wall", "stone")
	await frames(380)
	await save("above_5_large")
	main.hud._set_help(true)
	await frames(30)
	await save("above_6_help")
	main.hud._set_help(false)
	Gfx.instance.set_value("ui_scale", 1.0)
	await tap("build_view")
	# Between trees.
	var trees: Array = get_nodes_in_group("harvestable").filter(func(n: Node3D) -> bool: return n.get_meta("resource", "") == "wood" and not n.has_method("pick") and Vector2(n.global_position.x, n.global_position.z).length() < 40.0)
	var tree: Node3D = trees[0]
	main.player.global_position = tree.global_position + Vector3(2.5, 0.6, 2.5)
	await frames(60)
	b.choose("foundation", "wood")
	await tap("build_view")
	b.overview._goal = tree.global_position + Vector3(0.6, 0, 0.6)
	await frames(90)
	await save("above_7_trees")
	await tap("build_view")
	await frames(60)
	await save("above_8_after")
	main.atmosphere.time_of_day = 22.5
	main.player.global_position = home.node.global_transform * Vector3(0.3, 0.1, 0.6)
	b.choose("bed", "wood")
	await tap("build_view")
	b.overview._goal = home.node.global_transform * Vector3(1.6, 0, -1.6)
	await frames(120)
	await save("above_9_night")
	b.select(-1)
	main.atmosphere.time_of_day = 14.5
