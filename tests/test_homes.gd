extends "res://tests/support/creature_test.gd"
## Several homes: the old single save becomes the first one, going from one to another, copies, names, damage, the page.
## godot --headless --fixed-fps 60 --path . --script res://tests/test_homes.gd [-- --only=old|switch|files|names|page]

const Homes = preload("res://scripts/saves/homes.gd")
const Modes = preload("res://scripts/saves/modes.gd")
const OLD := "res://tests/data/home_v2.json"


func prepare() -> void:
	_empty(Save.folder)
	if "old" in only:
		FileAccess.open(file("home.json"), FileAccess.WRITE).store_string(FileAccess.get_file_as_string(OLD))


func _run() -> void:
	for part: String in ["old", "switch", "files", "names", "page"]:
		if only.is_empty() and part != "old" or part in only:
			await call("_" + part)


## Removes everything below a folder of this test.
func _empty(folder: String) -> void:
	if not folder.begins_with("user://test_homes") or not DirAccess.dir_exists_absolute(folder):
		return
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		_empty(folder.path_join(name))
		DirAccess.remove_absolute(folder.path_join(name))


func file(name: String, id := Homes.FIRST) -> String:
	return Homes.path(Save.folder, id).path_join(name)


func write(path: String, text: String) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_string(text)


func stored(id: String, thing: String) -> int:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file("home.json", id)))
	return int(data["building"]["inventory"].get(thing, -1)) if data is Dictionary else -2


## Waits until the world has been built again.
func arrive() -> bool:
	var before: Variant = main
	for i in 900:
		await physics_frame
		if current_scene != null and not is_same(current_scene, before) and current_scene.save_game != null and current_scene.save_game._loaded:
			main = current_scene
			creatures = main.creatures
			player = main.player
			building = main.building
			await wait(5)
			return true
	return check(false, "the world is built again")


## Starts the program again.
func again() -> void:
	await start(false)
	await until(func() -> bool: return main.save_game._loaded, 10.0)


# --- The save of before ------------------------------------------------------

func _old() -> void:
	await until(func() -> bool: return main.save_game._loaded, 10.0)
	check(main.save_game.home == Homes.FIRST and Homes.ids(Save.folder) == [Homes.FIRST], "the old save is the first home, and the only one")
	check(FileAccess.get_file_as_string(file("home.json")) == FileAccess.get_file_as_string(OLD), "its file is where it was, unchanged by loading")
	check(FileAccess.get_file_as_string(file("home_version_2.json")) == FileAccess.get_file_as_string(OLD), "the copy of the old version is kept as before")
	check(Modes.current == Modes.STANDARD and main.save_game.about["mode"] == "standard" and main.save_game.about["name"] == Homes.USUAL, "it is played in Standard and called %s" % Homes.USUAL)
	check(building.buildings.size() > 3 and "Welcome back" in str(notes), "everything is there")
	var houses: int = building.buildings.size()
	check(main.save_game.save(), "it is saved")
	check(FileAccess.file_exists(file("home.json")) and FileAccess.file_exists(file("home_backup.json")), "in the same place, with the backup")
	check(FileAccess.get_file_as_string(file("home_backup.json")) == FileAccess.get_file_as_string(OLD), "the backup is the file of before")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file("home.json")))
	check(int(data["version"]) == 4 and Save.VERSION == 4 and data.has("player") and data.has("building") and data.has("world") and data.has("creatures"), "in the form that the version of before reads (version 4)")
	# A save of the version of before has none of the new files.
	for name: String in ["homes.json", "home_about.json"]:
		check(FileAccess.file_exists(file(name)), "%s was written" % name)
		DirAccess.remove_absolute(file(name))
	data.erase("home")
	data["levels"] = { "level": 7, "xp": 500.0, "counts": {} }
	data["sky"]["day"] = 11.4
	write(file("home.json"), JSON.stringify(data, "\t"))
	var before := FileAccess.get_file_as_string(file("home.json"))
	var about := Homes.about(Save.folder, Homes.FIRST)
	check(about["day"] == 12 and about["level"] == 7 and about["mode"] == "standard", "without its own file the save says the day and level %s" % str(about))
	main.save_game.enabled = false
	await again()
	check(building.buildings.size() == houses and FileAccess.get_file_as_string(file("home.json")) == before, "a home of the version of before opens, and its file is not touched")
	# The version of before saves again: what it does not know is kept beside it.
	main.save_game.rename_home(Homes.FIRST, "Rosewood")
	main.save_game.set_mode(Homes.FIRST, "cozy")
	main.save_game.enabled = false
	data["levels"]["level"] = 9
	write(file("home.json"), JSON.stringify(data, "\t"))
	var row: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file("home_about.json")))
	row["saved"] = row["saved"] - 5000
	write(file("home_about.json"), JSON.stringify(row))
	about = Homes.about(Save.folder, Homes.FIRST)
	check(about["name"] == "Rosewood" and about["mode"] == "cozy" and about["level"] == 9, "after that the name and mode are still known, and the level is the new one")
	await again()
	check(Modes.current == "cozy" and main.save_game.about["name"] == "Rosewood", "and they count when it is opened")


# --- Going from one to another ----------------------------------------------

func _switch() -> void:
	var saver: Node = main.save_game
	building.inventory["wood"] = 111
	main.atmosphere.time_of_day = 9.0
	main.levels.level = 3
	check(saver.open_home("home_9") != "" and saver.open_home("../elsewhere") != "" and saver.open_home(saver.home) != "", "one cannot go to a home that is not there, or to this one")
	check(saver.new_home("Bay", "hard") == "", "a new home is made")
	check(stored(Homes.FIRST, "wood") == 111, "the first one was saved before that")
	await arrive()
	saver = main.save_game
	check(saver.home == "home_2" and saver.about["name"] == "Bay" and Modes.current == "hard", "the game goes on in the new one, in its mode")
	check(building.inventory["wood"] == 60 and building.buildings.is_empty() and main.levels.level == 1 and main.sky.day < 1.0, "which begins at the beginning")
	check(not paused and main.player.can_process() and not main.hud._menu_open(), "and is not paused")
	building.inventory["wood"] = 222
	main.survival.hunger = 44.0
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	check(saver.open_home(Homes.FIRST) == "", "back to the first")
	await arrive()
	saver = main.save_game
	check(saver.home == Homes.FIRST and building.inventory["wood"] == 111 and Modes.current == "standard" and main.levels.level == 3, "it is as it was")
	check(absf(main.atmosphere.time_of_day - 9.0) < 0.2, "also its clock")
	check(stored("home_2", "wood") == 222 and stored(Homes.FIRST, "wood") == 111, "both are on the disk")
	saver.open_home("home_2")
	await arrive()
	check(building.inventory["wood"] == 222 and absf(main.survival.hunger - 44.0) < 1.5 and Modes.current == "hard", "and the second again, with its hunger")
	await again()
	check(main.save_game.home == "home_2" and building.inventory["wood"] == 222 and "Bay" in str(notes), "the program opens the one played last %s" % str(notes))
	# Many times: nothing piles up.
	for i in 3:
		main.save_game.open_home(Homes.FIRST if i % 2 == 0 else "home_2")
		await arrive()
	var now := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	print("INFO nodes: %d at first, %d after going back and forth" % [nodes, now])
	check(now < nodes * 1.15 and root.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Main")).size() <= 1, "nothing of the other worlds is left")
	# It cannot be saved: one stays.
	main.save_game.open_home("home_2")
	await arrive()
	building.inventory["wood"] = 333
	DirAccess.make_dir_absolute(file("home_new.json", "home_2"))
	var trouble: String = main.save_game.open_home(Homes.FIRST)
	await wait(10)
	check(trouble != "" and main.save_game.home == "home_2" and building.inventory["wood"] == 333 and stored("home_2", "wood") == 222, "if it cannot be saved one stays, and it says so (%s)" % trouble)
	check(main.save_game.new_home("X", "cozy") != "" and Homes.ids(Save.folder).size() == 2, "and no new home is made then")
	DirAccess.remove_absolute(file("home_new.json", "home_2"))
	check(main.save_game.save() and stored("home_2", "wood") == 333, "afterwards it can be saved again")
	# The time that was played counts only while one plays.
	var played: float = main.save_game.about["played"]
	await wait(60)
	var more: float = main.save_game.about["played"]
	paused = true
	await wait(60)
	check(more > played + 0.8 and is_equal_approx(main.save_game.about["played"], more), "time is counted, but not in the menu")
	paused = false


# --- Files -------------------------------------------------------------------

func _files() -> void:
	if main.save_game.home != Homes.FIRST or Homes.ids(Save.folder).size() > 1:
		await _fresh()
	var base := Save.folder
	building.inventory["wood"] = 100
	main.save_game.save()
	var picture := Image.create(640, 360, false, Image.FORMAT_RGBA8)
	picture.fill(Color(0.8, 0.3, 0.2))
	check(Homes.picture(base, Homes.FIRST) == null, "without a picture there is none")
	check(Homes.keep_picture(base, Homes.FIRST, picture) and Homes.picture(base, Homes.FIRST).get_size() == Homes.PICTURE_SIZE, "a picture is kept, small")
	check(FileAccess.get_file_as_bytes(file(Homes.PICTURE)).size() < 40000, "and takes little room")

	# A copy.
	building.inventory["wood"] = 101
	check(main.save_game.copy_home(Homes.FIRST) == "" and stored("home_2", "wood") == 101, "the copy of the present home has what was not saved yet")
	check(Homes.about(base, "home_2")["name"] == Homes.USUAL + " 2" and Homes.picture(base, "home_2") != null, "with a name of its own and the picture")
	building.inventory["wood"] = 5
	main.save_game.save()
	check(stored("home_2", "wood") == 101 and stored(Homes.FIRST, "wood") == 5, "they are independent")
	check(main.save_game.rename_home("home_2", "  Cliff   House \n") == "" and Homes.about(base, "home_2")["name"] == "Cliff House", "a home gets another name")
	check(main.save_game.rename_home("home_2", " \t ") != "" and Homes.about(base, "home_2")["name"] == "Cliff House", "an empty name is refused")
	check(main.save_game.set_mode("home_2", "hard") == "" and Homes.about(base, "home_2")["mode"] == "hard" and Modes.current == "standard", "the mode of another home does not change this one")
	check(main.save_game.set_mode(Homes.FIRST, "cozy") == "" and Modes.current == "cozy", "the mode of this one counts at once")
	main.save_game.set_mode(Homes.FIRST, "standard")

	# Broken small files.
	write(file(Homes.PICTURE, "home_2"), "no picture")
	check(Homes.picture(base, "home_2") == null, "a broken picture is no picture")
	var bytes := FileAccess.get_file_as_bytes(file(Homes.PICTURE))
	FileAccess.open(file(Homes.PICTURE, "home_2"), FileAccess.WRITE).store_buffer(bytes.slice(0, bytes.size() / 2))
	check(Homes.picture(base, "home_2") == null, "nor is half of one")
	for text: String in ["", "{", "[1, 2]", '{"name": 5, "mode": "nightmare", "day": "x", "level": -3, "played": 1e300}', '{"name": null, "saved": 99999999999}']:
		write(file(Homes.ABOUT, "home_2"), text)
		var about := Homes.about(base, "home_2")
		check(about["name"] is String and about["name"] != "" and about["mode"] == "standard" and about["day"] >= 1 and about["level"] >= 1 and about["played"] >= 0.0 and about["played"] <= 1e9, "nonsense about a home: %s" % str(about))
	for text: String in ["", "nonsense", '{"last": 7}', '{"last": "home_77"}', '{"last": "../../x"}']:
		write(base.path_join(Homes.INDEX), text)
		check(Homes.last(base) == Homes.FIRST, "nonsense in homes.json opens the first home (%s)" % text)

	# A damaged save in another folder is treated as in the first one.
	Homes.remember(base, "home_2")
	main.save_game.enabled = false
	DirAccess.copy_absolute(file("home.json", "home_2"), file("home_backup.json", "home_2"))
	write(file("home.json", "home_2"), "{ \"version\": 4, \"buil")
	await again()
	check(main.save_game.home == "home_2" and building.inventory["wood"] == 101 and "older" in str(notes), "half a file: the backup of the same home is used %s" % str(notes))
	check(_count(Homes.path(base, "home_2"), "home_unreadable") == 1 and _count(base, "home_unreadable") == 0, "the damaged file stays with its home")
	check(main.save_game.save(), "it can be saved")
	main.save_game.enabled = false
	write(file("home.json", "home_2"), "x")
	write(file("home_backup.json", "home_2"), "")
	await again()
	check(building.inventory["wood"] == 60 and "could not be read" in str(notes) and stored(Homes.FIRST, "wood") == 5, "nothing readable: this home begins anew and says so, the other one is not touched")
	building.inventory["wood"] = 202
	main.save_game.save()

	# Deleting another one, then the present one.
	check(main.save_game.delete_home(Homes.FIRST) == "" and Homes.ids(base) == ["home_2"], "the first home leaves the list")
	var bin := base.path_join(Homes.DELETED)
	var gone := DirAccess.get_directories_at(bin)
	check(gone.size() == 1 and FileAccess.file_exists(bin.path_join(gone[0]).path_join("home.json")) and FileAccess.file_exists(bin.path_join(gone[0]).path_join("home_backup.json")) and not FileAccess.file_exists(base.path_join("home.json")), "its files lie in the folder of the deleted (%s)" % str(gone))
	check(Homes.last(base) == "home_2", "the other one is played")
	# Back again: its folder belongs into homes/.
	DirAccess.rename_absolute(bin.path_join(gone[0]), base.path_join(Homes.ROOMS).path_join("came back"))
	check("came back" in Homes.ids(base) and Homes.about(base, "came back")["name"] == Homes.USUAL and stored("came back", "wood") == 5, "whoever moves the folder back has it again")
	check(main.save_game.delete_home("home_2") == "", "the present home can be deleted")
	await arrive()
	check(main.save_game.home == "came back" and building.inventory["wood"] == 5 and Homes.ids(base) == ["came back"], "then the game goes on in the other one")
	check(main.save_game.delete_home("came back") == "", "and the last one, too")
	await arrive()
	check(main.save_game.home == Homes.FIRST and building.inventory["wood"] == 60 and DirAccess.get_directories_at(bin).size() == 2, "then a new one begins, and both deleted ones are kept")
	main.save_game.save()
	check(FileAccess.file_exists(base.path_join("home.json")), "it is the first one, where every version of the game finds it")

	# No more than there is room for.
	while Homes.ids(base).size() < Homes.MOST:
		if Homes.create(base, "Many", "standard") == "":
			break
	check(Homes.ids(base).size() == Homes.MOST and Homes.MOST >= 5, "%d homes" % Homes.MOST)
	check(main.save_game.new_home("One more", "standard") != "" and main.save_game.copy_home(Homes.FIRST) != "" and Homes.ids(base).size() == Homes.MOST, "not one more")


func _count(folder: String, begin: String) -> int:
	return Array(DirAccess.get_files_at(folder)).filter(func(name: String) -> bool: return name.begins_with(begin)).size()


## A single new home, as if the program was started for the first time.
func _fresh() -> void:
	main.save_game.enabled = false
	_empty(Save.folder)
	await again()


func _names() -> void:
	await _fresh()
	main.save_game.save()
	var base := Save.folder
	check(Homes.clean_name("  a\tb\n\u0007c  ") == "a b c" and Homes.clean_name(5) == "" and Homes.clean_name("\u202Eabc\u200B") == "abc", "what cannot be seen is left out of names")
	check(Homes.clean_name("x".repeat(5000)).length() == Homes.LONGEST, "long names are cut")
	var odd := ["CON", "..", "...   ", "a/b\\c:d*?\"<>|", "घर", "家 🏝", "{name}", "%s %d", "x".repeat(300), "'; DROP", "home.json", "Bay.", "%"]
	for title: String in odd:
		var id := Homes.create(base, title, "cozy")
		var name: String = Homes.about(base, id)["name"]
		var fine := id != "" and name == Homes.clean_name(title)
		var to := Homes.remove(base, id)
		check(fine and to != "" and not Homes.exists(base, id) and Homes.exists(base.path_join(Homes.DELETED).path_join(to.get_file()), Homes.FIRST), "“%s” can be made and deleted (%s)" % [title.left(30), to.get_file()])
	check(Homes.ids(base) == [Homes.FIRST], "nothing else is left")
	Homes.create(base, "Bay", "standard")
	check(Homes.free_name(base, "bay") == "bay 2" and Homes.free_name(base, "Hill") == "Hill" and Homes.free_name(base, "x".repeat(28)).length() == 28, "names that are free")


# --- The page ----------------------------------------------------------------

func _page() -> void:
	await _fresh()
	building.inventory["wood"] = 70
	main.hud.open_menu()
	await wait(3)
	var menu: Control = main.hud._menu
	menu._nav[menu.HOMES].pressed.emit()
	await wait(3)
	var page: Control = menu._homes
	check(menu._page == "homes" and menu._pages["homes"].visible and _cards(page).size() == 1, "the page shows this home")
	check(_texts(page).has(Homes.USUAL) and _texts(page).has("Standard") and _texts(page).has("You are here") and _button(page, "Play") == null, "with its name and mode, and without a button to go there")
	page.new_button.pressed.emit()
	await wait(3)
	var field: LineEdit = page.find_children("*", "LineEdit", true, false)[0]
	check(field.has_focus(), "a new home asks for its name")
	field.text = "Sea %s Bay"
	field.text_changed.emit(field.text)
	_button(page, "Cozy").pressed.emit()
	await wait(3)
	field = page.find_children("*", "LineEdit", true, false)[0]
	check(field.text == "Sea %s Bay" and _button(page, "Cozy").button_pressed and Modes.all()["cozy"]["about"] in _texts(page), "the mode is explained, and the name is still there")
	_button(page, "Starthere").pressed.emit()
	await arrive()
	check(main.save_game.about["name"] == "Sea %s Bay" and Modes.current == "cozy" and stored(Homes.FIRST, "wood") == 70 and not paused, "it begins there")
	building.inventory["wood"] = 71

	main.hud.open_menu()
	await wait(3)
	menu = main.hud._menu
	page = menu._homes
	menu._nav[menu.HOMES].pressed.emit()
	await wait(3)
	check(_cards(page).size() == 2 and _cards(page)[0].get_meta("home") == "home_2", "both are listed, this one first")
	_button(_cards(page)[1], "Options").pressed.emit()
	await wait(3)
	_button(page, "Rename").pressed.emit()
	await wait(3)
	field = page.find_children("*", "LineEdit", true, false)[0]
	field.text = "Old Oak"
	field.text_submitted.emit(field.text)
	await wait(3)
	check(_texts(page).has("Old Oak") and Homes.about(Save.folder, Homes.FIRST)["name"] == "Old Oak", "renamed in the page")
	_button(page, "Hard").pressed.emit()
	await wait(3)
	check(Homes.about(Save.folder, Homes.FIRST)["mode"] == "hard" and Modes.current == "cozy", "its mode can be changed from here")
	_button(page, "Copy").pressed.emit()
	await wait(3)
	check(_cards(page).size() == 3 and _texts(page).has("Old Oak 2"), "copied")
	_button(page, "Delete").pressed.emit()
	await wait(3)
	check(Homes.ids(Save.folder).size() == 3 and _texts(page).any(func(text: String) -> bool: return "deleted" in text and "Old Oak" in text), "deleting asks first, and says what happens")
	menu.back()
	await wait(3)
	check(menu._page == "homes" and page._doing == "" and page._chosen != "", "Esc closes the question first")
	menu.back()
	await wait(3)
	check(menu._page == "homes" and page._chosen == "", "then the options")
	menu.back()
	await wait(3)
	check(menu._page == "", "then the page")
	menu._nav[menu.HOMES].pressed.emit()
	await wait(3)
	var first: Control = _cards(page).filter(func(c: Control) -> bool: return c.get_meta("home") == "home_3")[0]
	_button(first, "Options").pressed.emit()
	await wait(3)
	_button(page, "Delete").pressed.emit()
	await wait(3)
	var gone: Array = page.find_children("Delete", "Button", true, false)
	gone.back().pressed.emit()
	await wait(3)
	check(Homes.ids(Save.folder).size() == 2 and _cards(page).size() == 2 and DirAccess.get_directories_at(Save.folder.path_join(Homes.DELETED)).size() == 1, "a second press deletes")
	_button(_cards(page)[1], "Play").pressed.emit()
	await arrive()
	check(main.save_game.home == Homes.FIRST and building.inventory["wood"] == 70 and Modes.current == "hard" and stored("home_2", "wood") == 71, "Play goes there")
	check(not paused and main.hud.visible, "and the game runs")


func _cards(page: Control) -> Array:
	return page._list.get_children().filter(func(c: Node) -> bool: return c.has_meta("home"))


func _button(within: Node, title: String) -> Button:
	var found := within.find_children(title, "Button", true, false)
	return found[0] if not found.is_empty() else null


func _texts(page: Node) -> Array:
	return page.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
