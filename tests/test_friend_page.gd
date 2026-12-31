extends "res://tests/support/creature_test.gd"
## The card at the crosshair and the page of a friend: what they say, that every button works, that nothing is cut off at the
## usual window sizes. Also farmers and garden beds, and mounts that swim fast.
## --part=1 card and page, --part=2 all species and sizes, --part=3 garden beds and swimming

var hud: Node
var page: Control
var friend_page: Control


func _run() -> void:
	hud = main.hud
	page = hud._page
	friend_page = page._friend
	rich()
	match int(options.get("part", "1")):
		1:
			await _card()
			await _opening()
			await _stats()
			await _bag()
			await _orders()
			await _family()
			await _others()
		2:
			await _sizes()
			await _kinds()
		3:
			await _beds()
			await _swimmers()


## The hud ignores a page that is asked for within a quarter of a second after one was closed. Tests run faster than that.
func _show(creature: Creature = null) -> void:
	hud._craft_closed = -1000
	hud.open_creature_page(creature)


func button(name_or_text: String) -> Button:
	for node: Button in page.find_children("*", "Button", true, false):
		if (node.name == name_or_text or node.text == name_or_text) and node.is_visible_in_tree():
			return node
	return null


func press(name_or_text: String) -> bool:
	var node := button(name_or_text)
	if node == null or node.disabled:
		return false
	node.pressed.emit()
	await wait(3)
	return true


func texts() -> Array:
	return hud._prompt.find_children("Text", "Label", true, false).filter(func(l: Label) -> bool: return hud._prompt_text != "[]").map(func(l: Label) -> String: return l.text)


# --- The card -------------------------------------------------------------------

func _card() -> void:
	var at := open_place(4.0)
	place(at + Vector3(0, 0.1, 3.6))
	var c := friend("mossback", at)
	c.r.name = "Rosa"
	look_at_point(c.middle())
	await wait(20)
	check(creatures.target == c and hud._card.visible, "one looks at a friend and sees its card")
	check(texts() == ["Come along", "Look after Rosa"], "without a saddle: %s" % [texts()])
	saddle_up(c)
	await wait(20)
	check(texts() == ["Ride", "Look after Rosa"], "with a saddle: %s" % [texts()])
	var health: Label = hud._card._rows["Health"][1]
	check(health.text == "%d / %d" % [c.r.whole("health"), c.r.whole("health")], "the card gives the health as every page does (%s)" % health.text)
	check(hud._card._rows.keys() == ["Health", "Food"], "health and food, no more")
	building.select(1)
	await wait(20)
	check(texts() == ["Ride", "Look after Rosa"], "a part in the hands adds nothing to that: %s" % [texts()])
	building.select(-1)
	await tap("switch_material")
	check(c.r.task == "follow", "T asks it to come along, also when the card does not say so")
	await tap("switch_material")
	check(c.r.task == "stay", "and to stay")
	c.r.hunger = 20.0
	await wait(20)
	check(texts()[0] == "Feed honey" and creatures.card_of(c)["sign"][1] == "Is hungry", "a hungry one asks for food first: %s" % [texts()])
	var honey: int = building.inventory["honey"]
	await tap("raise_part")
	check(building.inventory["honey"] == honey - 1, "and F gives it")
	c.r.hunger = 80.0
	hud._craft_closed = -1000
	await tap("creature_page")
	await wait(5)
	check(hud._page_open and page.chosen == c and friend_page.is_visible_in_tree(), "K opens its page")
	hud.close_creature_page()
	await wait(30)
	clear()
	await wait(20)
	check(not hud._card.visible, "the card goes with the creature")
	var wild: Creature = creatures.add_wild("mossback", "home", at, 3)
	wild._until = 1e9
	look_at_point(wild.middle())
	await wait(14)
	check(hud._card._rows.keys() == ["Health"] and hud._card._hint.text != "", "a wild one: health and how to win it over (%s)" % hud._card._hint.text)
	wild.r.progress = 30.0
	wild.r.effect = 50.0
	await wait(14)
	check(hud._card._rows.keys() == ["Health", "Taming", "Gentle hand"], "more only when it matters")
	hud._craft_closed = -1000
	await tap("creature_page")
	await wait(5)
	check(hud._page_open and page._tab == "bestiary" and page._kind == "mossback", "K shows what is known about its kind")
	hud.close_creature_page()
	await wait(30)
	clear()


# --- The page -------------------------------------------------------------------

func _opening() -> void:
	var at := open_place(4.0)
	place(at + Vector3(0, 0.1, 3.0))
	check(friend_page.stage.view == null, "no second view while the page is closed")
	_show()
	await wait(3)
	check(not friend_page.is_visible_in_tree() and page._body.get_child_count() == 1, "without friends it says how to find some")
	hud.close_creature_page()
	await wait(30)
	var c := friend("mossback", at)
	c.r.name = "Rosa"
	friend("skyrill", at + Vector3(5, 0, 0))
	await wait(20)
	var begin := Time.get_ticks_usec()
	_show(c)
	print("INFO opening takes %.1f ms" % ((Time.get_ticks_usec() - begin) / 1000.0))
	begin = Time.get_ticks_usec()
	for i in 10:
		page.refresh()
	print("INFO refreshing takes %.1f ms" % ((Time.get_ticks_usec() - begin) / 10000.0))
	await wait(3)
	var stage: Control = friend_page.stage
	var rig: Node3D = stage._rig
	check(stage.view != null and rig != null and rig.id == "mossback" and rig != c.rig, "the living creature is shown")
	check(page._roster.get_child_count() == 2, "beside the list of all friends")
	var turned: float = stage._yaw
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	stage._gui_input(down)
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(100, 0)
	stage._gui_input(move)
	check(absf(stage._yaw - turned) > 0.8, "the mouse turns it")
	stage._dragging = false
	page._roster.get_child(1).pressed.emit()
	await wait(3)
	check(page.chosen.r.species == "skyrill" and stage._rig.id == "skyrill", "a click in the list shows another one")
	page._roster.get_child(0).pressed.emit()
	await wait(3)
	var edit: LineEdit = friend_page._name
	edit.grab_focus()
	edit.text = "Clover"
	edit.text_submitted.emit(edit.text)
	await wait(3)
	check(c.title() == "Clover" and edit.text == "Clover", "it gets another name")
	hud.close_creature_page()
	await wait(30)
	check(stage.view == null and stage._rig == null, "closed, the second view is gone")


func _open(id: String, kind := "mossback") -> Creature:
	clear()
	var at := open_place(4.0)
	place(at + Vector3(0, 0.1, 3.0))
	var c := friend(kind, at)
	await wait(5)
	_show(c)
	page.show_page(id)
	await wait(3)
	return c


func _close() -> void:
	hud.close_creature_page()
	await wait(30)


func _stats() -> void:
	var c := await _open("stats")
	c.r.points = 5
	c.r.xp = 12.0
	page.refresh()
	await wait(3)
	for skill: String in Record.SKILLS:
		var before: float = c.r.most(skill)
		check(await press("Plus_" + skill) and c.r.most(skill) > before, "a point makes %s better" % skill)
	check(c.r.points == 0 and button("Plus_health").disabled, "then there are none left")
	var wrong := []
	for skill: String in ["health", "stamina", "carry"]:
		if not page._live[skill][1].text.ends_with("/ %d" % c.r.whole(skill)):
			wrong.append(skill)
	check(wrong.is_empty() and page._live["health"][1].text == creatures.card_of(c)["bars"][0][3], "page and card give the same numbers %s" % [wrong])
	await _close()


func _bag() -> void:
	var c := await _open("bag")
	check(await press("Put_wood") and c.r.bag.get("wood", 0) == 10, "a click puts 10 wood into its bag")
	check(await press("Put_berry") and c.r.bag.get("berry", 0) == 10, "and 10 berries")
	check(await press("Take_wood") and not c.r.bag.has("wood"), "a click takes them out")
	check(await press("Take all") and c.r.bag.is_empty() and building.inventory["berry"] == 500, "or all at once")
	check(button("Put_blade") == null, "tools stay with the player")
	creatures.gear.append({ "uid": creatures.new_uid(), "species": "mossback", "tier": 1, "wear": 40.0 })
	page.refresh()
	check(await press("Put on") and not c.r.saddle.is_empty(), "the saddle is put on")
	check(await press("Mend") and c.r.saddle["wear"] == 100.0, "and mended")
	for i in 3:
		await press("Put on")
	check(not false in c.r.worn.values(), "so are armor, bags and ornaments")
	for i in 4:
		await press("Take off")
	check(c.r.saddle.is_empty() and not true in c.r.worn.values() and creatures.gear.size() == 1, "all of it comes off again")
	await _close()


func _orders() -> void:
	var c := await _open("orders")
	var given := []
	for order: String in ["follow", "defend", "passive", "stay", "patrol", "return", "work", "transport", "gatherberry"]:
		await press("Order_" + order)
		if c.r.task + c.r.gathers == order and button("Order_" + order).button_pressed and c.r.passive == (order == "passive"):
			given.append(order)
	check(given.size() == 9, "nine orders work: %s" % [given])
	c.set_task("stay")
	page.refresh()
	check(await press("Follow me") and c.r.task == "follow" and button("Stay here") != null, "the big button too")
	c.r.hunger = 50.0
	page.refresh()
	check(await press("Feed honey"), "it can be fed here")
	await _close()
	c = await _open("orders", "riftclaw")
	check(button("Order_work") == null and button("Order_patrol") != null, "only what its kind can do is offered")
	saddle_up(c)
	await wait(5)
	check(await press("Ride"), "a press on Ride")
	await wait(40)
	check(player.mount == c and not hud._page_open, "and one sits in the saddle")
	creatures.dismount(true)
	await wait(30)


func _family() -> void:
	var a := await _open("family")
	check(button("Have young").disabled, "alone it has no young")
	var b := friend("mossback", a.global_position + Vector3(3, 0, 0))
	a.r.female = true
	b.r.female = false
	page.refresh()
	await wait(3)
	check(await press("Have young") and creatures.nests.eggs.size() == 1, "a pair has an egg")
	check(friend_page._side.get_node_or_null("Egg") != null, "and the page of a parent shows it")
	creatures.nests.eggs[0].left = 0.1
	await wait(40)
	check(creatures.friends().size() == 3, "out of which a young one comes")
	check(await press("Let it go") and creatures.friends().size() == 3 and button("Keep it") != null, "letting go asks again")
	check(await press("Keep it") and button("Let it go") != null, "one can think better of it")
	await press("Let it go")
	page.show_page("stats")
	page.show_page("family")
	await wait(3)
	check(button("Let it go") != null, "another page forgets the question")
	await press("Let it go")
	check(await press("Really let %s go" % a.title()), "the second press")
	await wait(60)
	check(creatures.friends().size() == 2 and page.chosen in creatures.friends(), "lets it go, and another friend is shown")
	await _close()


func _others() -> void:
	var c := await _open("skills")
	check(friend_page._side.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == c.info["special"]["name"]), "its abilities are explained")
	check(await press("Saddle store") and not friend_page.is_visible_in_tree() and friend_page.stage.view == null, "the saddle store is there, without the second view")
	check(await press("Bestiary") and page._body.get_child_count() == 1, "and the bestiary")
	check(await press("Your friends") and friend_page.is_visible_in_tree(), "and back")
	c.queue_free()
	creatures.all.erase(c)
	await wait(3)
	page._friend.show_page("stats")
	await wait(3)
	check(page.chosen == null and not friend_page.is_visible_in_tree(), "a friend that is gone leaves no page behind")
	check(await press("Close") and not hud._page_open, "a cross closes the page")
	await wait(30)


# --- Sizes and kinds --------------------------------------------------------------

func _sizes() -> void:
	var at := open_place(4.0)
	place(at + Vector3(0, 0.1, 3.0))
	var c := friend("obsidian_warden", at)
	c.r.name = "Grandmother Boulderheart" # as long as a name can be
	c.r.mutation = "prismatic"
	c.r.parents = ["Grandmother Boulderheart", "Grandfather Boulderheart"]
	c.r.points = 3
	saddle_up(c, 2)
	c.r.saddle["wear"] = 60.0
	var b := friend("obsidian_warden", at + Vector3(4, 0, 0))
	b.r.name = "Grandfather Boulderheart"
	c.r.female = true
	b.r.female = false
	for i in 12:
		friend("skyrill", at + Vector3(4 + i, 0, 3))
	for thing: String in building.items:
		building.inventory[thing] = 500
	building.inventory_changed.emit()
	await wait(20)
	_show(c)
	hud._base.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for size: Vector2 in [Vector2(1280, 720), Vector2(1249, 702), Vector2(1000, 560)]: # the second is a window of 1024 x 576
		hud._base.size = size
		for id: String in page.PAGES:
			page.show_page(id)
			await wait(4)
			var wrong := _cut_off(page.get_global_rect())
			check(wrong.is_empty(), "%d x %d, %s: nothing is cut off %s" % [size.x, size.y, id, wrong])
			var bar: ScrollContainer = friend_page._scroll
			if size.x == 1280 and friend_page._side.size.y > bar.size.y + 1.0:
				print("INFO %s is %d high in a room of %d" % [id, friend_page._side.size.y, bar.size.y])
		for id: String in ["saddles", "bestiary"]:
			page._tab = id
			page.refresh()
			await wait(4)
			var wrong := _cut_off(page.get_global_rect())
			check(wrong.is_empty(), "%d x %d, %s: nothing is cut off %s" % [size.x, size.y, id, wrong])
	hud._base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page._tab = "friends"
	await _close()


## Everything that is wider than the place it is in, or outside the window.
func _cut_off(window: Rect2) -> Array:
	var wrong := []
	var panel: Control = page._centre.get_child(0)
	if not window.grow(1.0).encloses(panel.get_global_rect()):
		wrong.append("panel %s" % panel.get_global_rect())
	var room := panel.get_global_rect().grow(1.0)
	for node: Control in panel.find_children("*", "Control", true, false):
		if not node.is_visible_in_tree() or node.size.x < 1.0:
			continue
		var rect := node.get_global_rect()
		if rect.position.x < room.position.x or rect.end.x > room.end.x:
			wrong.append("%s %s" % [node.get("text") if node.get("text") else node.get_class(), rect])
		elif rect.end.y > room.end.y and not _scrolls(node):
			wrong.append("%s %s" % [node.get("text") if node.get("text") else node.get_class(), rect])
	return wrong.slice(0, 4)


func _scrolls(node: Node) -> bool:
	while node != page:
		if node is ScrollContainer:
			return true
		node = node.get_parent()
	return false


func _kinds() -> void:
	clear()
	var at := open_place(4.0)
	place(at + Vector3(0, 0.1, 3.0))
	var shown := 0
	for id: String in kinds():
		var c := friend(id, at)
		c.r.points = 1
		c.r.rank = 3 if shown % 2 == 0 else 1
		saddle_up(c, shown % 3)
		hud._page_open = true
		page.open(c)
		var fine := true
		for part: String in page.PAGES:
			page.show_page(part)
			fine = fine and friend_page._side.get_child_count() >= 2 # the page of values is two groups
		await wait(2)
		var box: AABB = friend_page.stage._box
		fine = fine and friend_page.stage._rig.id == id and box.size.y > 0.4 and box.size.y < 8.0
		shown += int(fine)
		if not fine:
			print("FAIL %s: %s" % [id, box])
		clear()
	check(shown == kinds().size(), "every page of %d species" % shown)
	page.refresh()
	await _close()


# --- Garden beds, swimming ----------------------------------------------------------

func _beds() -> void:
	var at := open_place(4.0)
	place(at + Vector3(0, 0.1, 6.0))
	var def: Dictionary = building.definition("garden_bed")
	var beds := []
	for i in 2:
		var spot := at + (Vector3(4, 0, 0) if i == 0 else Vector3(60, 0, 0))
		var body: Node3D = building._put({ "id": "garden_bed", "style": def["styles"].keys()[0], "building": null, "at": Transform3D(Basis.IDENTITY, spot), "on": null })
		building.built.emit("garden_bed", body)
		beds.append(body)
	await wait(70)
	var state: Dictionary = main.energy._state
	var c := friend("mossback", at)
	c.r.hunger = 100.0
	c.set_task("work")
	state[beds[0]]["time"] = 0.0
	state[beds[1]]["time"] = 0.0
	await wait(60 * 20)
	var near: float = state[beds[0]]["time"] + main.energy.stored(beds[0]) * 80.0
	var far: float = state[beds[1]]["time"] + main.energy.stored(beds[1]) * 80.0
	check(near > far * 1.5, "a bed near a farmer at work grows faster (%.0f s against %.0f s in 20 s)" % [near, far])
	state[beds[0]]["store"] = { "berry": 5, "fiber": 3 }
	var berries: int = building.inventory["berry"]
	await until(func() -> bool: return main.energy.stored(beds[0]) == 0, 15.0)
	check(main.energy.stored(beds[0]) == 0 and int(c.r.bag.get("berry", 0)) + int(building.inventory["berry"]) - berries >= 5, "and brings home what it has grown %s" % c.r.bag)
	building.remove(beds[1])
	building.remove(beds[0])
	await wait(70)
	check(c.alive(), "a bed can go while a farmer works")


## Rides over the lake at home, and measures how fast each of them really is.
func _swimmers() -> void:
	clear()
	var land: Node3D = main.world.land
	var deep := Vector3.ZERO
	var most := 0.0
	for x in range(-150, 151, 2):
		for z in range(-150, 151, 2):
			var level: float = land.surface_at(x, z)
			var depth: float = level - land.height_at(x, z)
			if level > -5.0 and level < 5.0 and depth > most:
				most = depth
				deep = Vector3(x, level, z)
	var speeds := {}
	for id: String in ["mossback", "reedhopper", "thornmaw", "stormshell"]:
		clear()
		player.global_position = deep + Vector3.UP * 2.0
		var c := friend(id, deep)
		await wait(40)
		player.set_mount(c)
		player._pivot.rotation.y = 0.0
		await wait(60)
		var fastest := 0.0
		Input.action_press("move_forward")
		for i in 60:
			await wait(1)
			if player.swimming:
				fastest = maxf(fastest, Vector2(player.velocity.x, player.velocity.z).length())
		Input.action_release("move_forward")
		var dry: float = float(c.info["ride"]["speed"][0]) * c.r.most("speed") if c.r.most("speed") < 3.0 else float(c.info["ride"]["speed"][0])
		speeds[id] = snappedf(fastest / dry, 0.01)
		print("INFO %s: %.1f m/s in the water" % [id, fastest])
		player.set_mount(null, deep + Vector3.DOWN)
		await wait(20)
	check(speeds["mossback"] > 0.4 and speeds["mossback"] < 0.85, "most kinds are slower in the water: %s" % [speeds])
	for id: String in ["reedhopper", "thornmaw", "stormshell"]:
		check(speeds[id] > speeds["mossback"] * 1.5, "a %s is at home there" % id)
	clear()
