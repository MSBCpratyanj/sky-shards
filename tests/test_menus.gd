extends "res://tests/support/expansion_test.gd"
## The pages and windows of the interface: every one opens by its key and by the tabs, everything can be reached, and nothing
## leaves the frame or lies over something else, in all window sizes and scales. Headless.
## --only=ways,reach,layout   (all of them if it is left out)

const Gfx = preload("res://scripts/core/gfx.gd")
const Record = preload("res://scripts/creatures/record.gd")
const Species = preload("res://scripts/creatures/species.gd")
const PARTS := "ways,reach,layout"
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]
const SCALES := [0.7, 1.0, 1.4]
const SLACK := 1.5 ## points that rounding may cost

var hud: Node
var friends: Array = []


func _run() -> void:
	hud = main.hud
	main.creatures.spawning = false
	main.atmosphere.day_minutes = 0.0
	await frames(20)
	for part in String(options.get("only", PARTS)).split(","):
		await call("_" + part)


func press(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await wait(2)


## Lets the short time pass in which the key that closed a page does not open it again.
func settle() -> void:
	await wait(3)
	hud._craft_closed = 0


func put(id: String, at: Vector3) -> Node3D:
	at.y = main.world.ground_height(at.x, at.z)
	var body: Node3D = main.building._put({ "id": id, "style": main.building.definition(id)["styles"].keys()[0], "building": null, "at": Transform3D(Basis(Vector3.UP, 0.3), at), "on": null })
	main.building.built.emit(id, body)
	return body


func befriend(count: int) -> void:
	var order: Array = Species.order()
	while friends.size() < count:
		var r: Record = Record.make(order[friends.size() % 12], main.creatures.new_uid(), main.creatures._rng, 4)
		r.tamed = true
		r.points = 2
		r.name = "Wwwwwwwwwwwwwwwwwwww" if friends.is_empty() else ""
		var spot := Vector3(friends.size() % 6 * 2.5 - 2.0, 0, 12.0 + floorf(friends.size() / 6.0) * 2.5)
		spot.y = main.world.ground_height(spot.x, spot.z) + 0.1
		friends.append(main.creatures._add(r, spot))
	await wait(5)


## What opens the later parts of the journal.
func unlock_journal() -> void:
	main.progress.mark("journal")
	main.progress.mark("tech sparks")


func page_of(id: String) -> Control:
	return { "inventory": hud._bag, "friends": hud._page, "journal": hud._journal, "craft": hud._craft }[id]


## The buttons in a node that can be seen.
func buttons(node: Node) -> Array:
	return node.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree())


func button(node: Node, text: String) -> Button:
	for b: Button in buttons(node):
		if b.text == text:
			return b
	return null


func says(node: Node, text: String) -> bool:
	return node.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.is_visible_in_tree() and text.to_lower() in l.text.to_lower())


func shut() -> void:
	hud.close_inventory()
	hud.close_creature_page()
	hud.close_journal()
	hud.close_craft_menu()
	hud.close_page()
	if hud._build_open:
		hud.close_build_menu()
	await settle()
	await wait(10)


# --- Keys and tabs ----------------------------------------------------------

func _ways() -> void:
	for row: Array in [["inventory", KEY_I], ["inventory", KEY_TAB], ["friends", KEY_K], ["journal", KEY_J]]:
		await press(row[1])
		check(hud.tab() == row[0] and page_of(row[0]).visible, "%s opens %s" % [OS.get_keycode_string(row[1]), row[0]])
		await press(row[1])
		await settle()
		check(hud.tab() == "", "and closes it")
		await press(row[1])
		await press(KEY_ESCAPE)
		await settle()
		check(hud.tab() == "" and not hud._menu_open(), "Esc closes it too, and no menu comes")
	await press(KEY_B)
	check(hud._build_open and hud._build.visible, "B opens the build menu")
	await press(KEY_ESCAPE)
	await settle()
	check(not hud._build_open and not hud._menu_open(), "Esc closes it")
	await press(KEY_M)
	check(hud._open_page == "map", "M opens the map")
	(hud._pages["map"]["page"].find_child("Close", true, false) as Button).pressed.emit()
	await settle()
	check(hud._open_page == "", "and its button closes it")
	await wait(30)

	var ids := ["inventory", "friends", "journal", "craft"]
	for from: String in ids:
		for to: String in ids:
			if from == to:
				continue
			if hud.tab() != from:
				if hud.tab() == "":
					hud.open_inventory()
				hud.show_tab(from)
			(page_of(from).find_child("Tab_" + to, true, false) as Button).pressed.emit()
			await wait(1)
			var open := ids.filter(func(id: String) -> bool: return page_of(id).visible)
			check(open == [to] and hud.tab() == to and main.building.busy and not hud._root.visible, "the tab leads from %s to %s" % [from, to])
	hud.show_tab("craft")
	await press(KEY_J)
	check(hud.tab() == "journal", "a key leads to its page also while another is open")
	(hud._journal.find_child("Close", true, false) as Button).pressed.emit()
	await settle()
	check(hud.tab() == "" and hud._root.visible and not main.building.busy, "the button closes it, and the game goes on")

	give({ "wood": 90, "stone": 90, "crystal": 90, "fiber": 90 })
	hud.open_inventory()
	hud.show_tab("craft")
	hud._craft.choose("bolt")
	var had: int = main.building.inventory.get("bolt", 0)
	check(not hud._craft.at_bench() and says(hud._craft, "workbench"), "away from a workbench the page says so")
	hud._craft._make.pressed.emit()
	check(hud._craft._make.disabled and main.building.inventory.get("bolt", 0) == had, "and makes nothing")
	await shut()
	main.building.bench = put("workbench", Vector3(6, 0, 9))
	main.building.bench_used.emit()
	await wait(2)
	hud.show_tab("journal")
	hud.show_tab("craft")
	hud._craft.choose("bolt")
	check(hud._craft.at_bench() and not hud._craft._make.disabled, "at one it is possible, also after a look at another tab")
	hud._craft._make.pressed.emit()
	check(main.building.inventory.get("bolt", 0) > had, "the button makes it")
	hud._journal.show_page("story")
	await press(KEY_E)
	await settle()
	check(hud.tab() == "" and main.building.bench == null, "E closes it, and the bench is left")
	await wait(20)


# --- Everything is there ----------------------------------------------------

func _reach() -> void:
	give({ "wood": 90, "stone": 90, "crystal": 90, "fiber": 90, "berry": 9, "meat": 4, "honey": 5, "blade": 1 })
	for id: String in main.building.items:
		if main.building.items[id].get("group", "") == "charm":
			main.building.inventory[id] = 1
	main.building.inventory_changed.emit()
	await befriend(3)
	hud.open_inventory()
	for text: String in ["All", "Materials", "Food", "Gear", "Charms"]:
		check(button(hud._bag, text) != null, "inventory: " + text)
	check(hud._bag._bar.get_child_count() == 8 and hud._bag._worn.get_child_count() == 2, "eight slots of the hotbar and two charms")
	hud._bag.choose("blade")
	check(says(hud._bag, "Made of"), "a weapon tells what it is made of")

	hud.show_tab("friends")
	for text: String in ["Your friends", "Saddle store", "Bestiary", "Stats", "Bag and gear", "Orders", "Skills", "Family", "Stay here", "Call to me"]:
		check(button(hud._page, text) != null, "friends: " + text)
	for row: Array in [["Stats", "Health"], ["Stats", "Loyalty"], ["Bag and gear", "Armor"], ["Orders", "Patrol"], ["Skills", "Moves in the saddle"], ["Family", "Say goodbye"]]:
		button(hud._page, row[0]).pressed.emit()
		await wait(2)
		check(says(hud._page, row[1]), "friends, %s: %s" % row)
	button(hud._page, "Saddle store").pressed.emit()
	await wait(2)
	check(says(hud._page, "saddle"), "the store of saddles")
	button(hud._page, "Bestiary").pressed.emit()
	await wait(2)
	check(says(hud._page, "?") and says(hud._page, "Taming"), "the bestiary")
	button(hud._page, "Your friends").pressed.emit()

	hud.show_tab("journal")
	var titles: Array = hud._journal.PAGES.map(func(p: Array) -> String: return p[0])
	check(titles == ["story", "islands", "resonance", "research", "sky", "companions", "energy", "records", "tips"], "the journal has its nine pages")
	check(hud._journal._tabs["research"].disabled and hud._journal._tabs["energy"].disabled, "what the story has not opened yet is locked")
	unlock_journal()
	hud._journal.show_page("story")
	for id: String in titles:
		(hud._journal._tabs[id] as Button).pressed.emit()
		await wait(2)
		var shown: Array = titles.filter(func(t: String) -> bool: return hud._journal._pages.has(t) and hud._journal._pages[t].is_visible_in_tree())
		check(shown == [id] and hud._journal._pages[id].find_children("*", "Label", true, false).size() > 1, "journal: " + id)

	hud.show_tab("craft")
	check(hud._craft._rows.size() == main.building.recipes.size(), "every recipe is there")
	button(hud._craft, "Saddles").pressed.emit()
	await wait(2)
	check(buttons(hud._craft).size() > Species.order().size(), "and every saddle")
	button(hud._craft, "Things").pressed.emit()
	await shut()

	await befriend(14)
	hud.open_creature_page(friends.back())
	await wait(6)
	var list: ScrollContainer = hud._page._roster.get_parent()
	var row: Button = hud._page._roster.get_child(13)
	check(row.button_pressed and list.get_global_rect().grow(SLACK).encloses(row.get_global_rect()), "in a long list the chosen friend is in sight")
	await shut()

	hud.open_build_menu()
	check(hud._build._cards.size() == main.building.parts.size(), "every building part is there")
	for style: String in ["Stone", "Wood"]:
		button(hud._build, style).pressed.emit()
		check(main.building.style == style.to_lower(), "in " + style.to_lower())
	hud._build._cards.back().mouse_entered.emit()
	check(says(hud._build._side, hud._build._cards.back().def["name"]), "the right side tells about the part under the mouse")
	await shut()

	var fire := put("campfire", Vector3(4, 0, 9))
	main.survival.cooking.open(fire)
	var page: Control = hud._pages["Cook"]["page"]
	check(page._rows.size() == main.survival.cooking.dishes.size() and page.visible, "every dish at the fire")
	await shut()
	var crate := put("crate", Vector3(7, 0, 9))
	main.storage.put(crate, "wood", 30)
	main.storage.open(crate)
	page = hud._pages["Crate"]["page"]
	for text: String in ["In the crate", "With you"]:
		check(says(page, text), "crate: " + text)
	check(button(page, "Put away what is in here already") != null and button(page, "All") != null, "and what one can do with it")
	await shut()


# --- Nothing leaves its place -----------------------------------------------

func _layout() -> void:
	await _look_at_all("empty", [SIZES[0]], [1.0])
	for id: String in main.building.items: # one of everything, and many of it
		main.building.inventory[id] = 99999
	main.building.inventory_changed.emit()
	for id: String in Species.order():
		main.creatures.gear.append({ "uid": main.creatures.new_uid(), "species": id, "tier": 1, "wear": 40.0 })
		main.creatures.seen[id] = { "tamed": 12, "beaten": 345, "ridden": true }
	await befriend(14)
	for id: String in ["grove", "quarry", "marsh", "hollow", "storm"]:
		main.discovery._sight(id)
	unlock_journal()
	main.progress.knowledge = 99999
	hud.open_inventory()
	for again: String in ["first", "again"]:
		for id: String in ["friends", "journal", "craft", "inventory"]:
			var from := Time.get_ticks_usec()
			hud.show_tab(id)
			print("INFO opening %s, full, %s: %.1f ms" % [id, again, (Time.get_ticks_usec() - from) / 1000.0])
			await wait(3)
	await shut()
	await _look_at_all("full", SIZES, SCALES)


func _look_at_all(state: String, sizes: Array, scales: Array) -> void:
	for area: Vector2i in sizes:
		for scale: float in scales:
			root.size = area
			Gfx.instance.set_value("ui_scale", scale)
			await wait(3)
			print("INFO %s %s at %d %%: the picture is %s" % [state, area, roundi(scale * 100.0), root.get_visible_rect().size])
			var faults := PackedStringArray()
			hud.open_inventory()
			for group: String in ["all", "food", "charm"]:
				hud._bag.show_group(group)
				await _inspect(hud._bag, "inventory " + group, faults)
			hud._bag.show_group("all")
			if state == "full":
				for id: String in ["blade", "crossbow", "berry"]:
					hud._bag.choose(id)
					await _inspect(hud._bag, "inventory " + id, faults)
			hud.show_tab("friends")
			for id: String in (hud._page.PAGES if state == "full" else ["stats"]):
				hud._page.show_page(id)
				await _inspect(hud._page, "friends " + id, faults)
			for id: String in ["saddles", "bestiary", "friends"]:
				hud._page._tab = id
				hud._page.refresh()
				await _inspect(hud._page, "friends " + id, faults)
			hud.show_tab("journal")
			for entry: Array in hud._journal.PAGES:
				hud._journal.show_page(entry[0])
				hud._journal.refresh()
				await _inspect(hud._journal, "journal " + entry[0], faults)
				if entry[0] == "companions" and hud._journal._pages.has("companions"):
					for part: String in ["posts", "trips"]:
						hud._journal._pages["companions"]._part = part
						hud._journal.refresh()
						await _inspect(hud._journal, "journal " + part, faults)
			hud.show_tab("craft")
			for index in [1, 0]:
				hud._craft.show_page(index)
				await _inspect(hud._craft, "crafting %d" % index, faults)
			await shut()
			hud.open_build_menu()
			await _inspect(hud._build, "build", faults)
			await shut()
			main.survival.cooking.open(put("campfire", Vector3(4, 0, 9)))
			await _inspect(hud._pages["Cook"]["page"], "cook", faults)
			await shut()
			main.storage.open(put("crate", Vector3(7, 0, 9)))
			await _inspect(hud._pages["Crate"]["page"], "crate", faults)
			await shut()
			check(faults.is_empty(), "%s, %d x %d at %d %%: nothing is cut or covered" % [state, area.x, area.y, roundi(scale * 100.0)])
			for fault in faults:
				print("     ", fault)


## Writes down every text and button of a page that leaves the frame, is wider than its place, or lies over another one.
func _inspect(page: Control, title: String, faults: PackedStringArray) -> void:
	await wait(3)
	await process_frame
	if not page.visible:
		faults.append(title + " is not open")
		return
	var frame: Rect2 = (page._frame as Control).get_global_rect()
	var window := root.get_visible_rect()
	if not window.grow(SLACK).encloses(frame):
		faults.append("%s: the frame %s leaves the window" % [title, frame])
	var seen: Array = [] # [control, what is seen of it]
	for node: Control in page._frame.find_children("*", "Control", true, false):
		if not node.is_visible_in_tree() or not (node is Label or node is Button or node is LineEdit):
			continue
		var place := node.get_global_rect()
		if place.size.x < 1.0 or place.size.y < 1.0:
			continue
		var part := place
		var sideways := false
		var up: Node = node.get_parent()
		while up != page:
			if up is ScrollContainer:
				part = part.intersection((up as Control).get_global_rect())
				sideways = sideways or up.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
				if up.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and part.has_area() and part.size.x < place.size.x - SLACK:
					faults.append("%s: %s is cut at the side by %.0f" % [title, _name_of(node), place.size.x - part.size.x])
			elif up is Control and up.clip_contents:
				part = part.intersection((up as Control).get_global_rect())
			up = up.get_parent()
		if not part.has_area():
			continue
		if not frame.grow(SLACK).encloses(part):
			faults.append("%s: %s leaves the frame: %s in %s" % [title, _name_of(node), part, frame])
		if node is Label and not node.clip_text and node.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and node.get_minimum_size().x > node.size.x + SLACK:
			faults.append("%s: %s is wider than its place" % [title, _name_of(node)])
		seen.append([node, part])
	for i in seen.size():
		for k in range(i + 1, seen.size()):
			var a: Control = seen[i][0]
			var b: Control = seen[k][0]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a):
				continue
			var both: Rect2 = (seen[i][1] as Rect2).intersection(seen[k][1])
			if both.size.x > SLACK and both.size.y > SLACK and _ink(a, both) and _ink(b, both):
				faults.append("%s: %s lies over %s (%s)" % [title, _name_of(a), _name_of(b), both])


## Whether something of the control is drawn in this area: a label may be larger than its text.
func _ink(node: Control, area: Rect2) -> bool:
	if not node is Label:
		return true
	var label: Label = node
	if label.text.strip_edges() == "":
		return false
	var place := label.get_global_rect()
	var share := place.size / label.size
	for i in label.text.length():
		var letter := label.get_character_bounds(i)
		if letter.has_area() and Rect2(place.position + letter.position * share, letter.size * share).grow(-1.0).intersects(area):
			return true
	return false


func _name_of(node: Control) -> String:
	var text := String(node.get("text")).replace("\n", " ").left(34)
	return "\"%s\"" % text if text != "" else String(node.get_parent().name) + "/" + String(node.name)
