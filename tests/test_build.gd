extends SceneTree
## Building with real key presses and clicks: menu, snapping, doors, stairs, taking down.
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/test_build.gd -- --out=C:/folder"

const Controls = preload("res://scripts/core/controls.gd")
const Grid = preload("res://scripts/building/building_grid.gd")
const Houses = preload("res://tests/support/houses.gd")
var failed := 0
var out := ""
var main: Node
var player: CharacterBody3D
var building: Node3D


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	create_timer(80.0).timeout.connect(quit.bind(2))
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


func tap(action: String) -> void:
	Input.action_press(action)
	await wait(2)
	Input.action_release(action)
	await wait(4)


func key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await wait(2)


func aim_at(point: Vector3) -> void:
	for i in 6:
		var way: Vector3 = (point - player.get_camera().global_position).normalized()
		player._pivot.rotation.y = atan2(-way.x, -way.z)
		player._pivot.rotation.x = asin(way.y)
		await wait(4)


func stand(at: Vector3) -> void:
	player.position = at
	player.velocity = Vector3.ZERO
	await wait(12)


func shot(file: String) -> void:
	await wait(14)
	await process_frame
	if out != "":
		root.get_texture().get_image().save_png(out.path_join(file))


func wealth() -> Dictionary:
	return building.inventory.duplicate()


func _run() -> void:
	await process_frame
	Controls.forced = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	player = main.player
	building = main.building
	await wait(100)
	check(building.held().is_empty(), "hands are empty at the start")
	var plot: Transform3D = await Houses.clear_plot(building, Vector3(0, 0, 2.1), 3.0)
	var rich := wealth()

	# The menu, by mouse.
	await key(KEY_B)
	await wait(20)
	check(main.hud._build.visible, "B opens the build menu")
	await shot("menu.png")
	var card: Button = main.hud._build._cards.filter(func(c: Button) -> bool: return c.def["id"] == "foundation")[0]
	card.pressed.emit()
	await wait(12)
	check(not main.hud._build.visible and building.held().get("id") == "foundation", "choosing a part closes it and takes the part")

	# Foundation on the ground, a second one snapped to it.
	await stand(Vector3(0, 1.0, 7.0))
	await aim_at(Vector3(-1.5, plot.origin.y, 3.6))
	await shot("ghost_foundation.png")
	var level: float = building._view._ghost_goal.origin.y
	await tap("raise_part")
	check(absf(building._view._ghost_goal.origin.y - level - 0.5) < 0.01, "F raises a foundation (%.2f to %.2f)" % [level, building._view._ghost_goal.origin.y])
	await tap("place_block")
	check(building.buildings.size() == 1, "right click places a foundation")
	if building.buildings.is_empty():
		return
	check(building.inventory["wood"] == rich["wood"] - 3, "and takes its price")
	var home: Object = building.buildings[0]
	var node: Node3D = home.node
	check(home.bodies.values()[0].get_children().filter(func(c: Node) -> bool: return c is MeshInstance3D).size() == 5, "a raised foundation has four legs")
	await aim_at(node.global_transform * Vector3(3.0, 0, 0))
	await tap("place_block")
	check(building.buildings.size() == 1 and home.bodies.size() == 2, "the next one snaps to it")

	# Walls and a door, from the hotbar.
	await stand(node.global_transform * Vector3(0, 0.1, 0.3))
	check(player.is_on_floor() and absf(player.position.y - node.global_position.y) < 0.05, "you can stand on it")
	await tap("slot_3")
	check(building.held().get("id") == "doorway", "number keys choose a part")
	await aim_at(node.global_transform * Vector3(0, 1.0, -1.5))
	await shot("ghost_wall.png")
	await tap("place_block")
	var door_place := Vector4i(0, 0, -1, Grid.EDGE_Z)
	check(home.bodies.has(door_place), "a doorway snaps to the edge")
	check(home.dressing.size() == 2, "it gets a post at both ends")
	if home.bodies.has(door_place):
		var door: Node3D = home.bodies[door_place]
		await tap("empty_hands")
		await aim_at(door.global_transform * Vector3(0, 1.0, 0))
		await tap("use")
		await wait(40)
		check(absf(door.get_node("Door").rotation.y) > 1.5, "E opens the door")
		await shot("door.png")
		var before: int = home.bodies.size()
		Input.action_press("break_block")
		await wait(200)
		Input.action_release("break_block")
		check(home.bodies.size() == before, "holding the button with empty hands does not damage it")
		await tap("slot_2")
		await aim_at(door.global_transform * Vector3(0.9, 1.0, 0))
		await tap("break_block")
		check(home.bodies.size() == before, "one click does not take a part down")
		Input.action_press("break_block")
		await wait(120)
		await shot("take_down.png")
		Input.action_release("break_block")
		await wait(100)
		check(home.bodies.size() == before, "letting go too early leaves it as it is")
		Input.action_press("break_block")
		await wait(190)
		check(home.bodies.size() == before - 1 and not home.bodies.has(door_place), "three seconds take it down")
		Input.action_release("break_block")
		await tap("descend")
		check(building.held().is_empty(), "C stops building")
		await tap("slot_3")
		await aim_at(node.global_transform * Vector3(0, 1.0, -1.5))
		await tap("place_block")
		await tap("empty_hands")
		door = home.bodies[door_place]
		await aim_at(door.global_transform * Vector3(0, 1.0, 0))
		await tap("use")
		await wait(40)
		player._pivot.rotation.y = node.global_rotation.y
		Input.action_press("move_forward")
		await wait(40)
		Input.action_release("move_forward")
		check((node.global_transform.affine_inverse() * player.position).z < -1.8, "you can walk through the open door")

	# Material and wrong places.
	await stand(node.global_transform * Vector3(0, 0.1, 0.3))
	await tap("slot_2")
	await tap("switch_material")
	check(building.held() == { "id": "wall", "style": "stone" }, "T changes the material")
	await tap("switch_material")
	await tap("slot_6")
	await aim_at(node.global_transform * Vector3(3.0, 0.5, 0.3))
	var count: int = home.bodies.size()
	await tap("place_block")
	check(home.bodies.size() == count, "a roof cannot float")
	await shot("refused.png")

	# Everything comes down with what carried it, and everything is paid back.
	for body: Node3D in home.bodies.values():
		if is_instance_valid(body) and not body.is_queued_for_deletion():
			building.remove(body)
	check(wealth() == rich, "taking all down gives back exactly what it cost")
	check(building.buildings.is_empty(), "nothing is left")
	building.inventory = { "wood": 999, "stone": 999, "crystal": 999 }
	await stand(Vector3(0, 1.0, 9.0))
	await wait(70)
	var house: Dictionary = await Houses.build(building, plot, "stone", Houses.tower_house())
	check(house["refused"].is_empty() and house["count"] == 28, "a two-storey house can be built %s" % str(house["refused"]))
	home = house["building"]
	node = home.node

	# Up the stairs on foot.
	await stand(node.global_transform * Vector3(3.0, 0.1, 1.2) + Vector3(0, 0.0, 0.0))
	player._pivot.rotation.y = node.global_rotation.y
	Input.action_press("move_forward")
	await wait(75)
	Input.action_release("move_forward")
	check(player.position.y > node.global_position.y + Grid.STOREY - 0.1, "you can walk up the stairs (%.2f m)" % (player.position.y - node.global_position.y))
	await shot("upstairs.png")
	var walls: int = home.bodies.size()
	var fell := 0
	for z: int in [0, -2]:
		fell += building.remove(home.bodies[Vector4i(0, 0, z, Grid.EDGE_Z)])
	check(home.bodies.size() == walls - fell and home.grid.loose().is_empty(), "taking walls away leaves nothing floating (%d parts fell)" % fell)

	# Decoration, and a bridge that reaches over the edge.
	await stand(Vector3(0, 1.0, 9.0))
	building.choose("lamp", "wood")
	await aim_at(player.position + Vector3(1.0, 0.0, -2.0))
	var things: int = building.get_children().filter(func(c: Node) -> bool: return c.has_meta("part")).size()
	await tap("place_block")
	check(building.get_children().filter(func(c: Node) -> bool: return c.has_meta("part")).size() == things + 1, "a lamp stands on the ground")
	var plan := [["foundation", 0, 0, 0, Grid.FLOOR, 0]]
	for i in range(1, 6):
		plan.append(["bridge", i, 0, 0, Grid.FLOOR, 1])
	plan.append(["anchor_tower", 0, 0, 0, Grid.SPACE, 0])
	var east := Vector3(17.0, 0, 0)
	for prop: Node3D in get_nodes_in_group("harvestable"):
		if prop.position.x > 14.0 and absf(prop.position.z) < 4.0:
			building.harvest(prop)
	await wait(4)
	east.y = building._sample_ground(Transform3D(Basis.IDENTITY, east))["highest"] + 0.6
	var bridge: Dictionary = await Houses.build(building, Transform3D(Basis.IDENTITY, east), "wood", plan)
	check(bridge["refused"].is_empty(), "a bridge and an anchor tower at the edge %s" % str(bridge["refused"]))
	await stand(east + Vector3(4.5, 0.3, 0))
	player._pivot.rotation = Vector3(-0.12, -PI * 0.5, 0)
	Input.action_press("move_forward")
	await wait(110)
	Input.action_release("move_forward")
	check(player.position.x > 27.0 and absf(player.position.y - east.y) < 0.1, "you can walk out over the edge (%.1f m)" % player.position.x)
	player._pivot.rotation = Vector3(-0.2, PI * 0.5 - 0.35, 0)
	await shot("bridge.png")
