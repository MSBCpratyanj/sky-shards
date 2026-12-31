extends "res://tests/support/expansion_test.gd"
## The map (M), pins, what has been seen, the compass and following. Headless.

const Gfx = preload("res://scripts/core/gfx.gd")

var atlas: Node3D
var map: Control


func _run() -> void:
	main.creatures.spawning = false
	atlas = main.atlas
	map = atlas.page
	brand_new()
	await page()
	await zooming()
	await islands()
	await walking()
	await pins()
	await clicks()
	await marks()
	await compass()
	await following()
	await saving()


func press(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await wait(2)


func button(at: Vector2, which: MouseButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = which
		event.pressed = down
		event.position = at
		map._gui_input(event)


func opened() -> void:
	main.hud._craft_closed = -1000
	main.hud.open_page("map")
	await wait(20)


func brand_new() -> void:
	check(atlas.pins.is_empty() and atlas.followed == "" and atlas.marks.is_empty(), "a new home has no pins and follows nothing")
	check(atlas.explored("home") > 0.01 and atlas.explored("home") < 0.2, "only the ground around the start is known (%d %%)" % roundi(atlas.explored("home") * 100))
	check(atlas.places().all(func(place: Dictionary) -> bool: return atlas.where(place).is_finite()), "every place lies somewhere")
	check(not atlas.quest_goal().is_empty(), "the first quest leads to the spire")


func page() -> void:
	await press(KEY_M)
	await wait(10)
	check(map.visible and main.hud._covered(), "M opens the map")
	check(main.building.busy, "nothing below it reacts")
	var before: int = main.building.buildings.size()
	var at: Vector3 = main.player.global_position
	Input.action_press("move_forward")
	await wait(30)
	Input.action_release("move_forward")
	check(Vector2(main.player.global_position.x - at.x, main.player.global_position.z - at.z).length() < 0.6, "the player stays")
	button(map.size * 0.5 + Vector2(120, 30), MOUSE_BUTTON_RIGHT)
	check(main.building.buildings.size() == before, "nothing is built")
	check(not atlas.compass.visible, "no compass above the map")
	await press(KEY_M)
	await wait(20)
	check(not map.visible and not main.building.busy, "M closes it")
	await wait(20)
	await opened()
	await press(KEY_ESCAPE)
	await wait(20)
	check(not map.visible, "Esc closes it")


func zooming() -> void:
	await opened()
	var ready := 0
	while ready < 600 and not map._shown_islands().all(func(id: String) -> bool: return map._pictures[id].done):
		ready += 1
		await wait(1)
	check(ready < 600, "all pictures were made")
	var mouse := Vector2(300, 200)
	var under: Vector2 = map.to_world(mouse)
	for i in 3:
		map.zoom(1.2, mouse)
	var worst := 0.0
	for i in 60:
		await wait(1)
		worst = maxf(worst, map.to_screen(Vector3(under.x, 0, under.y)).distance_to(mouse))
	check(worst < 1.0, "the place under the mouse stays while zooming (%.2f points)" % worst)
	for i in 40:
		map.zoom(1.3)
	await wait(80)
	check(absf(map._spread - map.CLOSEST) < 0.01, "there is a closest view")
	for i in 60:
		map.zoom(0.7)
	await wait(80)
	check(absf(map._spread - map._widest()) < 0.01, "and a widest one")
	var here: Vector3 = main.player.global_position
	map.jump(Vector2(500, 300), 1.0)
	await press(KEY_SPACE)
	await wait(80)
	check(map.to_screen(here).distance_to(map.size * 0.5) < 3.0, "Space goes to the player")
	check(map.to_screen(here + Vector3(0, 0, -20)).y < map.to_screen(here).y and map.to_screen(here + Vector3(20, 0, 0)).x > map.to_screen(here).x, "north is up, east is right")
	main.hud.close_page()
	await wait(20)


func round_trip(id: String) -> float:
	var worst := 0.0
	var island: Node3D = atlas.island(id)
	for local: Vector3 in [Vector3.ZERO, Vector3(60, 0, -30), Vector3(-90, 0, 70)]:
		var ground := Vector3(local.x, atlas.land(id).height_at(local.x, local.z), local.z)
		var world: Vector3 = island.global_transform * ground
		map.jump(Vector2(world.x + 30.0, world.z), 0.7)
		var back: Vector2 = map.to_world(map.to_screen(world))
		worst = maxf(worst, back.distance_to(Vector2(world.x, world.z)))
		var spot: Array = atlas.on_island(world)
		worst = maxf(worst, spot[1].distance_to(ground) if spot[0] == id else 999.0)
		var picture: Node2D = map._pictures[id] # what is painted there lies where it is
		picture.refresh([])
		worst = maxf(worst, (picture.transform * Vector2(local.x, local.z)).distance_to(Vector2(world.x, world.z)))
	return worst


func islands() -> void:
	for id: String in main.discovery.places(): # the outer sky is only on the map once one knows of it
		if id != "home" and atlas.island(id).outer:
			main.progress.note("isles discovered")
			main.hud.close_page()
			await wait(20)
			await opened()
			break
	for id: String in main.discovery.places():
		var off := round_trip(id)
		check(off < 0.05, "%s: map and world agree (%.4f m)" % [id, off])
	var island: Node3D = main.world.sky_islands[0]
	var id: String = island.info["id"]
	check(not atlas.discovered(id), "%s is unknown at first" % id)
	var number: int = atlas.add_pin(island.to_global(Vector3(40, 5, 20)), 2, "Moves along")
	var before: Vector3 = atlas.where(atlas.find("pin %d" % number))
	island.global_transform = main.anchor.dock_place(island, main.world.berths()[0])
	island.dock(true)
	await wait(5)
	check(round_trip(id) < 0.05, "%s: and after docking" % id)
	check(atlas.discovered(id), "a docked island is known")
	var after: Vector3 = atlas.where(atlas.find("pin %d" % number))
	var local := island.to_local(after)
	check(before.distance_to(after) > 100.0 and Vector2(local.x - 40, local.z - 20).length() < 0.05, "a pin moves with its island")
	atlas.remove_pin(number)


func walking() -> void:
	var before: float = atlas.explored("home")
	var version: int = atlas.version("home")
	for step in 5:
		main.player.global_position = Vector3(10 + step * 14, main.world.ground_height(10 + step * 14, 8) + 0.3, 8)
		main.player.velocity = Vector3.ZERO
		await wait(20)
	check(atlas.explored("home") > before + 0.02, "walking lifts the mist (%d to %d %%)" % [roundi(before * 100), roundi(atlas.explored("home") * 100)])
	check(atlas.version("home") > version and atlas.knows("home", Vector3(66, 0, 8)) and not atlas.knows("home", Vector3(-100, 0, 8)), "where one was, and only there")


func pins() -> void:
	atlas.load_data({})
	for i in atlas.MOST_PINS:
		atlas.add_pin(Vector3(i, 0, i), i % 6, "Pin %d" % i)
	check(atlas.pins.size() == 30 and atlas.add_pin(Vector3.ZERO) == -1, "there is room for 30 pins")
	atlas.change_pin(atlas.pins[0]["number"], 99, "A name that is much too long for a small pin")
	check(atlas.pins[0]["name"].length() <= atlas.LONGEST and atlas.pins[0]["symbol"] == 5, "names and symbols stay in their limits")
	atlas.load_data({})


func clicks() -> void:
	await opened()
	map.jump(Vector2(0, 30), 0.4)
	button(map.to_screen(Vector3(-40, 0, 60)), MOUSE_BUTTON_LEFT)
	await wait(3)
	check(atlas.pins.size() == 1 and map._card != null and map._edit != null, "a click sets a pin and asks for its name")
	var place: Vector3 = atlas.where(atlas.find("pin 1"))
	check(Vector2(place.x + 40, place.z - 60).length() < 0.5, "where it was clicked")
	map._edit.text = "Camp"
	map._edit.text_changed.emit("Camp")
	await press(KEY_M)
	check(map.visible, "M is a letter while a name is typed")
	await press(KEY_ENTER)
	await wait(2)
	check(map._card == null and map.visible and atlas.pins[0]["name"] == "Camp", "Enter keeps the name")
	button(map.to_screen(place) + Vector2(0, -15), MOUSE_BUTTON_LEFT)
	await wait(2)
	check(atlas.pins.size() == 1 and map._card_key == "pin 1", "a click on a pin opens it")
	map._card.find_child("Follow", true, false).pressed.emit()
	await wait(2)
	check(atlas.followed == "pin 1", "it can be followed")
	map.open_card("pin 1")
	await press(KEY_ESCAPE)
	check(map.visible and map._card == null, "Esc closes the card first")
	map.open_card("pin 1")
	map._card.find_child("Remove", true, false).pressed.emit()
	await wait(2)
	check(atlas.pins.is_empty() and atlas.followed == "", "and removed")
	var before: Vector2 = map._focus
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = Vector2(400, 300)
	map._gui_input(down)
	var move := InputEventMouseMotion.new()
	move.position = Vector2(460, 300)
	move.relative = Vector2(60, 0)
	map._gui_input(move)
	down.pressed = false
	down.position = move.position
	map._gui_input(down)
	check(atlas.pins.is_empty() and absf(before.x - map._focus.x - 60 * 0.4) < 0.5, "dragging moves the map and sets no pin")
	main.hud.close_page()
	await wait(20)


func marks() -> void:
	atlas.mark("test", Vector3(30, 2, -40), "bag", "Your bag")
	var place: Dictionary = atlas.find("mark test")
	check(not place.is_empty() and atlas.where(place).is_equal_approx(Vector3(30, 2, -40)), "marks of others are on the map")
	await opened()
	map._look()
	map.jump(Vector2(30, -40), 0.4)
	check(map.mark_at(map.size * 0.5).get("key", "") == "mark test", "and under the mouse")
	atlas.show_kind("bag", false)
	map._look()
	check(map.mark_at(map.size * 0.5).get("key", "") != "mark test", "a kind can be hidden")
	atlas.show_kind("bag", true)
	main.hud.close_page()
	await wait(20)
	atlas._look_around()
	check(atlas.near().any(func(one: Dictionary) -> bool: return one["key"] == "mark test"), "and on the compass")
	atlas.follow("mark test")
	atlas.unmark("test")
	check(atlas.find("mark test").is_empty() and atlas.followed == "", "until they are taken away")


func compass() -> void:
	var c: Control = atlas.compass
	for entry: Array in [["north", Vector3(0, 0, -1), 0.0], ["east", Vector3(1, 0, 0), 90.0], ["south", Vector3(0, 0, 1), 180.0], ["west", Vector3(-1, 0, 0), -90.0]]:
		var way: Vector3 = entry[1]
		main.player._pivot.rotation = Vector3(0, atan2(-way.x, -way.z), 0)
		await wait(6)
		check(absf(angle_difference(c._bearing, deg_to_rad(entry[2]))) < 0.03, "looking %s the compass says %d" % [entry[0], roundi(rad_to_deg(c._bearing))])
	main.player._pivot.rotation = Vector3.ZERO
	var at: Vector3 = main.player.global_position
	atlas.follow("pin %d" % atlas.add_pin(at + Vector3(40, 0, 0)))
	await wait(6)
	var row: Dictionary = c._rows.back()
	check(row["place"]["key"] == atlas.followed and absf(row["turn"] - PI / 2) < 0.05 and row["far"] > 38 and row["far"] < 46, "looking north, a place in the east is a quarter to the right")
	main.hud.show_challenge("A race", 0.5)
	await wait(20)
	var bar: Control = main.hud._challenge
	check(not Rect2(bar.position, bar.size).intersects(Rect2(c.position, Vector2(c.size.x, c.HIGH))), "it makes room for the bar of a challenge")
	main.hud.show_challenge("")
	Gfx.instance.set_value("hud_less", true)
	await wait(4)
	check(c.visible, "with less on the screen it stays while something is followed")
	atlas.follow("")
	await wait(4)
	check(not c.visible, "and goes when nothing is")
	Gfx.instance.set_value("hud_less", false)
	await wait(4)
	check(c.visible, "it comes back")
	atlas.load_data({})


func following() -> void:
	atlas.follow("home")
	await wait(4)
	check(atlas._beam.visible and atlas._beam.global_position.distance_to(atlas.where(atlas.find("home"))) < 0.1, "a light stands over the followed place")
	atlas.follow("")
	await wait(4)
	check(not atlas._beam.visible, "and is gone afterwards")
	atlas.follow("friend nobody")
	await wait(900)
	check(atlas.followed == "", "what is gone is not followed forever")


func saving() -> void:
	atlas.reveal(Vector3(-60, 0, 40), 40.0)
	atlas.add_pin(Vector3(-20, 0, 30), 4, "Cave")
	atlas.follow("pin 1")
	atlas.show_kind("friend", false)
	var data: Dictionary = JSON.parse_string(JSON.stringify(atlas.save_data()))
	print("INFO saved: %d letters" % JSON.stringify(data).length())
	var seen: float = atlas.explored("home")
	atlas.load_data({ "known": {} })
	check(atlas.pins.is_empty() and atlas.explored("home") == 0.0, "an empty map is empty")
	atlas.load_data(data)
	check(atlas.pins.size() == 1 and atlas.pins[0]["name"] == "Cave" and atlas.pins[0]["symbol"] == 4 and atlas.followed == "pin 1" and atlas.hidden == ["friend"], "pins, following and the legend are kept")
	check(is_equal_approx(atlas.explored("home"), seen), "and what was seen")
	var broken := []
	for i in 50:
		broken.append({ "number": 7, "island": "home", "x": 1e30, "z": -1e30, "symbol": 400, "name": "x".repeat(300) })
	broken.append_array([5, "text", null, { "island": "nowhere" }, { "x": "a", "z": [], "name": 4, "symbol": {}, "number": NAN }])
	atlas.load_data({ "pins": broken, "followed": 12, "hidden": ["friend", "friend", 4, "rubbish"], "known": { "home": "???", "grove": 4, "nowhere": "AAAA", "marsh": "AAAA" } })
	check(atlas.pins.size() == atlas.MOST_PINS, "broken data: at most 30 pins")
	var numbers := {}
	for pin: Dictionary in atlas.pins:
		numbers[pin["number"]] = true
	check(numbers.size() == atlas.pins.size(), "each has its own number")
	check(atlas.pins.all(func(pin: Dictionary) -> bool: return absf(pin["x"]) <= 230 and absf(pin["z"]) <= 230 and pin["symbol"] == 5 and pin["name"].length() <= 24), "within its limits")
	check(atlas.hidden == ["friend"] and atlas.followed == "", "and the rest is left out")
	for rubbish: Dictionary in [{ "pins": 4, "known": 7, "hidden": "a", "followed": null }, { "pins": {}, "known": [] }]:
		atlas.load_data(rubbish)
		check(atlas.pins.is_empty() and atlas.followed == "", "rubbish leaves nothing behind")
	atlas.load_data({})
	check(atlas.pins.is_empty() and atlas.explored("home") > 0.01, "an older home without a map starts with one")
	await wait(5)
