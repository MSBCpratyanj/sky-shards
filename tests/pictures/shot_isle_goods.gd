extends "res://tests/support/expansion_test.gd"
## Pictures of what is made from the materials of the outer isles, on a courtyard above the home island.
## tools\run_hidden.ps1 -Limit 200 -GodotArgs "--script res://tests/pictures/shot_isle_goods.gd -- --out=C:/folder"
## --only=yard,each,icons,menus,bench   --goods=ember_brazier,...: only these for "each"   --hours=day,night,dusk   --minutes=2 gives more time
## bench: what the six parts cost in the view of "yard" (vsync off, by day and night).

const Houses = preload("res://tests/support/houses.gd")
const Grid = preload("res://scripts/building/building_grid.gd")
const Goods = preload("res://scripts/outer/goods.gd")
const Gfx = preload("res://scripts/core/gfx.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const STAGE := Vector3(0, 34, 44)
const HOURS := { "day": 10.0, "dusk": 18.7, "night": 22.5 }
const PLENTY := { "wood": 900, "stone": 900, "crystal": 300, "fiber": 90, "honey": 12, "meat": 12, "berry": 40, "glowcap": 22, "emberstone": 14, "prism_salt": 18, "silkpetal": 31, "sunglass": 12, "pearl": 7, "rime": 9, "marrowstone": 17, "resin": 16 }

var placed: Array[Node3D] = []


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(options["out"])
	main.creatures.spawning = false
	main.creatures.visible = false
	main.atmosphere.day_minutes = 0.0
	main.hud.visible = false
	main.hud._set_help(false)
	print("INFO %s | %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()])
	give(PLENTY)
	for part in String(options.get("only", "yard,each,icons,menus")).split(","):
		await call("_" + part)


func put(id: String, at: Vector3, turn := 0.0) -> Node3D:
	var body: Node3D = main.building._put({ "id": id, "style": main.building.definition(id)["styles"].keys()[0], "building": null, "at": Transform3D(Basis(Vector3.UP, turn), STAGE + at), "on": null })
	main.building.built.emit(id, body)
	placed.append(body)
	return body


func hour(name_: String) -> void:
	main.atmosphere.time_of_day = HOURS[name_]
	await wait(130)


func hours() -> PackedStringArray:
	return String(options.get("hours", "day,night")).split(",")


## Ground of grass, and on it a floor of stone with walls on two sides.
func _ground() -> void:
	if main.has_node("Stage"):
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(46, 1, 40)
	mesh.material = load("res://scripts/core/materials.gd").surface("grass", 0.22, Color(0.80, 0.92, 0.84), true, 0.35)
	var stage := StaticBody3D.new()
	stage.name = "Stage"
	var model := MeshInstance3D.new()
	model.mesh = mesh
	stage.add_child(model)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = mesh.size
	stage.add_child(shape)
	main.add_child(stage)
	stage.position = STAGE + Vector3(0, -0.57, 0)
	main.player.global_position = STAGE + Vector3(0, 0.1, 16)
	await wait(5)
	var plan := []
	for x in 5:
		for z in 4:
			plan.append(["foundation", x, 0, -z, Grid.FLOOR, 0])
	for x in 5:
		plan.append(["window" if x in [1, 3] else "wall", x, 0, -4, Grid.EDGE_Z, 1])
	for z in 3:
		plan.append(["wall" if z != 1 else "doorway", -1, 0, -z - 1, Grid.EDGE_X, 1])
	var made: Dictionary = await Houses.build(main.building, Transform3D(Basis.IDENTITY, STAGE + Vector3(-6.0, 0, 3.0)), "stone", plan)
	print("INFO courtyard: %d parts, refused: %s" % [made["count"], made["refused"]])


func _yard() -> void:
	await _ground()
	put("marrow_arch", Vector3(0.0, 0, 3.0))
	put("pearl_fountain", Vector3(0.0, 0, -1.6))
	put("silk_canopy", Vector3(-4.6, 0, -3.9))
	put("ember_brazier", Vector3(3.1, 0, 1.0))
	put("prism_lamp", Vector3(4.6, 0, -4.6))
	put("glowcap_lantern", Vector3(-3.0, 0, 1.2), 0.5)
	put("glowcap_lantern", Vector3(1.7, 0, -6.2), 2.6)
	if options.has("bench"):
		return
	for when in hours():
		await hour(when)
		view(STAGE + Vector3(4.6, 3.6, 11.2), STAGE + Vector3(-0.3, 0.9, -1.6), 50.0)
		await frames(50)
		await save("yard_" + when)
		view(STAGE + Vector3(6.6, 1.9, 1.4), STAGE + Vector3(0.6, 0.9, -5.4), 58.0)
		await frames(40)
		await save("corner_" + when)
		view(STAGE + Vector3(-3.6, 5.2, 0.6), STAGE + Vector3(-4.6, 1.9, -3.9), 55.0)
		await frames(40)
		await save("silk_" + when)
	await clear()


func clear() -> void:
	for body in placed:
		if is_instance_valid(body):
			main.building.remove(body)
	placed.clear()
	await wait(40)


func _each() -> void:
	await _ground()
	const FROM := { "silk_canopy": Vector3(2.3, 1.75, 4.6), "marrow_arch": Vector3(1.7, 1.7, 4.9), "pearl_fountain": Vector3(1.2, 1.75, 2.7), "prism_lamp": Vector3(1.3, 1.6, 2.6) }
	const TO := { "silk_canopy": Vector3(0, 1.45, 0), "marrow_arch": Vector3(0, 1.65, 0), "pearl_fountain": Vector3(0, 0.72, 0), "ember_brazier": Vector3(0, 0.72, 0), "prism_lamp": Vector3(0, 0.75, 0), "glowcap_lantern": Vector3(0, 0.95, 0) }
	for when in hours():
		await hour(when)
		for id in String(options.get("goods", ",".join(Goods.SHAPES))).split(","):
			put(id, Vector3(0, 0, -3.0), 0.0)
			await wait(30)
			view(STAGE + Vector3(0, 0, -3.0) + FROM.get(id, Vector3(1.0, 1.35, 2.2)), STAGE + Vector3(0, 0, -3.0) + TO[id], 50.0)
			await frames(40)
			await save("%s_%s" % [id, when])
			await clear()


## All new icons large, and the food in the hand.
func _icons() -> void:
	var back := ColorRect.new()
	back.color = Color("232a45")
	back.size = root.size
	root.add_child(back)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.position = Vector2(40, 40)
	back.add_child(grid)
	for id: String in ["charm_rime", "charm_hearth", "charm_mask", "charm_sail", "charm_feather", "glowcap_soup", "tide_broth", "amber_tea", "berry_tea", "hearty_stew", "glow", "tide", "fresh", "warmth", "mending"]:
		grid.add_child(Style.picture(Style.resource_icon(id), 170.0))
	await frames(6)
	await save("icons")
	back.queue_free()
	const HELD := ["hearty_stew", "glowcap_soup", "tide_broth", "amber_tea", "berry_tea"] # the first and the last are older
	for kind: String in HELD:
		var held := MeshInstance3D.new()
		held.mesh = load("res://scripts/world/world_props.gd").in_hand(kind)
		main.add_child(held)
		held.global_position = STAGE + Vector3(-0.36 + 0.18 * HELD.find(kind), 3.0, 0)
	await hour("day")
	view(STAGE + Vector3(0, 3.42, 0.42), STAGE + Vector3(0, 2.94, -0.04), 50.0)
	await frames(30)
	await save("dishes")


func _menus() -> void:
	await _ground()
	var hud: Node = main.hud
	hud.visible = true
	main.atmosphere.time_of_day = HOURS["day"]
	if root.has_node("Eye"):
		root.get_node("Eye").queue_free()
		main.player.get_camera().make_current()
	await frames(420) # the pictures of the building parts
	give({ "charm_rime": 1, "charm_hearth": 1, "charm_mask": 1, "charm_sail": 1, "glowcap_soup": 2, "tide_broth": 1, "amber_tea": 3 })
	hud.open_build_menu()
	await _shot("build_top")
	var build: Node = hud._build
	for card: Control in build._cards:
		if card.def["id"] == "pearl_fountain":
			build.show_part(card)
	for scroll: ScrollContainer in build.find_children("*", "ScrollContainer", true, false):
		scroll.scroll_vertical = 9999
	await _shot("build_isles")
	hud.close_build_menu()
	give({ "charm_sail": 0, "charm_mask": 0 })
	hud.open_craft_menu()
	hud._craft.choose("charm_mask")
	hud._craft._things.scroll_vertical = 9999
	await _shot("craft")
	hud.close_craft_menu()
	give({ "charm_sail": 1, "charm_mask": 1 })
	hud.open_inventory()
	hud._bag.show_group("charm")
	hud._bag.choose("charm_mask")
	await _shot("bag_charms")
	hud._bag.show_group("food")
	hud._bag.choose("glowcap_soup")
	await _shot("bag_food")
	hud.close_inventory()
	await frames(60)
	var fire := put("campfire", Vector3(0, 0, 12))
	main.survival.cooking.here = fire
	hud.open_page("Cook")
	await frames(3)
	for scroll: ScrollContainer in hud._pages["Cook"]["page"].find_children("*", "ScrollContainer", true, false):
		scroll.scroll_vertical = 9999
	await _shot("cook")
	hud.close_page()
	for kind: String in ["glow", "tide", "fresh"]:
		main.survival.effects[kind] = 312.0
	main.survival._show()
	main.player.global_position = STAGE + Vector3(0, 0.1, 9)
	main.atmosphere.time_of_day = HOURS["night"]
	await _shot("play_glow", 200)


func _shot(file: String, wait_for := 25) -> void:
	main.hud._notices.clear()
	main.hud._clear_toasts()
	await frames(wait_for)
	await save(file)


## The frame time with and without the parts, in the same view. By night also without each of their lights, and with the
## projector of the prism lamp switched off.
func _bench() -> void:
	options["bench"] = ""
	await _yard()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	view(STAGE + Vector3(4.6, 3.6, 11.2), STAGE + Vector3(-0.3, 0.9, -1.6), 50.0)
	print("INFO preset %s" % Gfx.instance.get("preset"))
	for when: String in ["day", "night"]:
		await hour(when)
		var told := []
		for shown: bool in [true, false, true, false]:
			for body in placed:
				body.visible = shown
			told.append("%s %s" % ["with" if shown else "without", await _time()])
		for body in placed:
			body.visible = true
		print("BENCH %s: %s" % [when, " | ".join(told)])
	var lamp: OmniLight3D
	var lights: Array[OmniLight3D] = []
	for body in placed:
		for light: OmniLight3D in body.find_children("*", "OmniLight3D", true, false):
			lights.append(light)
			if light.has_node("Colors"):
				lamp = light
	for turn in 2:
		var all := await _time()
		lamp.shadow_enabled = false # so the picture is not thrown either
		var plain := await _time()
		lamp.shadow_enabled = true
		for light in lights:
			light.set_meta("off", true)
			light.visible = false
		var dark := await _time()
		for light in lights:
			light.set_meta("off", false)
			light.visible = true
		print("BENCH night: all %s | no projector %s | none of the %d lights %s" % [all, plain, lights.size(), dark])


func _time() -> String:
	await frames(60)
	var from := Time.get_ticks_usec()
	await frames(240)
	return "%.2f ms, %d draws" % [(Time.get_ticks_usec() - from) / 240000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
