extends Node
## Keeps the player's home between sessions: one JSON file, written every half minute, when
## the game is paused, when an island arrives, and on quitting. JSON and not a Godot resource,
## because loading a resource from a file that anyone can edit could run code.
##
## Each system describes itself with save_data() and takes that back with load_data(). The file
## is first written under another name, and the one before it is kept as a backup, so a crash or
## power cut cannot destroy it. A file that cannot be read is put aside, never overwritten.
##
## There can be several homes, each with its own files, see homes.gd. This one is always about the home that is played.

signal message(text: String)

const Controls = preload("res://scripts/core/controls.gd")
const Homes = preload("res://scripts/saves/homes.gd")
const Modes = preload("res://scripts/saves/modes.gd")
const HomePicture = preload("res://scripts/saves/home_picture.gd")

const VERSION := 4
const FILE := "home.json"
const BACKUP := "home_backup.json"
const INTERVAL := 30.0
const PICTURE_PAUSE := 20.0 ## seconds between two pictures when the game is paused
const PICTURE_PLAY := 300.0 ## and during play, where taking one costs a moment

## Systems of the expansion, in the order in which they are put back. Each has save_data() and load_data(),
## and copes with an empty dictionary, which is what an older home gives it.
const SYSTEMS: Array[String] = ["discovery", "restoration", "ruins", "energy", "sky", "companions", "wrecks", "guardians", "spire", "atlas", "gathering", "weapons", "survival", "storage", "hook", "levels", "outer", "dungeons", "supply", "tips", "bosses"]

static var folder := "user://" ## tests use another one. The first home lies in it, the others below it
static var forced := false ## tests turn this on; otherwise only real play is saved

var enabled := false
var home := Homes.FIRST ## the one that is played
var about := Homes.tidy({}) ## its name, mode, day, level and the seconds played
var _main: Node
var _picture := HomePicture.new()
var _picture_age := 1e9
var data_read := {} ## what was in the file, until it has been put back
var _loaded := false # nothing may be written before everything has been put back
var _closing := false
var _note := ""
var _older := false # the home is from before the expansion
var _small := false # it is from when the islands were small


func setup(main: Node) -> void:
	_main = main
	enabled = forced or Controls.may_capture()
	Modes.use(Modes.STANDARD)
	if enabled:
		home = Homes.last(folder)
	add_child(_picture)


## Reads the file. Comes before everything else, because the world depends on what is in it.
func open() -> void:
	if enabled:
		about = Homes.about(folder, home)
		Modes.use(about["mode"])
		data_read = _read()


## Where the files of this home are.
func place() -> String:
	return Homes.path(folder, home)


## Puts back what the interface shows from the start. Call before the HUD is made; restore() does the rest.
func prepare(keep_clock := false) -> void:
	if not enabled:
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	if data_read.is_empty():
		return
	_main.building.load_belongings(_dictionary(data_read.get("building")))
	if _main.atmosphere and not keep_clock:
		_main.atmosphere.time_of_day = fposmod(number(data_read.get("hour"), 16.5), 24.0)


## Puts back islands, buildings and the player.
func restore() -> void:
	if not enabled:
		return
	if not data_read.is_empty():
		if _small and _main.anchor:
			load("res://scripts/saves/save_moves.gd").move(data_read, _main.world, _main.anchor)
		_main.world.load_data(_dictionary(data_read.get("world")))
		if _main.outer:
			_main.outer.prepare(data_read)
	for i in 2: # until the physics engine knows where the islands are now
		await get_tree().physics_frame
	if not data_read.is_empty():
		var begin := Time.get_ticks_msec()
		_main.progress.load_data(_dictionary(data_read.get("progress")))
		_main.apply_bonuses()
		_main.building.load_data(_dictionary(data_read.get("building")))
		print_verbose("Buildings put back in %d ms" % (Time.get_ticks_msec() - begin))
		for i in 2:
			await get_tree().physics_frame
		_main.player.load_data(_dictionary(data_read.get("player")))
		_main.creatures.load_data(_dictionary(data_read.get("creatures")))
		for system: String in SYSTEMS:
			_main.get(system).load_data(_dictionary(data_read.get(system)))
		if _older:
			_main.progress.recognise(_main.world, _main.building, _main.creatures)
		if _small and _note == "":
			_note = "Welcome back! The islands have grown. What you built stands where it stood on them"
		_note = _note if _note != "" else ("Welcome back!" if home == Homes.FIRST else "Welcome back to %s!" % about["name"])
	if _note != "":
		message.emit(_note)
	data_read = {}
	_loaded = true
	get_tree().auto_accept_quit = false # so that closing the window saves first
	var timer := Timer.new()
	timer.wait_time = INTERVAL
	timer.autostart = true
	timer.timeout.connect(save)
	add_child(timer)
	Homes.remember(folder, home)


func _process(delta: float) -> void:
	_picture_age += delta
	if _loaded and not get_tree().paused:
		about["played"] += delta


## Writes the file. Returns whether the home is safe on the disk.
func save() -> bool:
	if not enabled:
		return true
	if not _loaded:
		return false
	if _main.bosses:
		_main.bosses.settle()
	var data := {
		"version": VERSION, "saved": Time.get_datetime_string_from_system(false, true),
		"hour": _main.atmosphere.time_of_day if _main.atmosphere else 16.5,
		"player": _main.player.save_data(), "building": _main.building.save_data(), "world": _main.world.save_data(_main.anchor),
		"creatures": _main.creatures.save_data(), "progress": _main.progress.save_data(),
	}
	for system: String in SYSTEMS:
		data[system] = _main.get(system).save_data()
	about["day"] = floori(_main.sky.day) + 1
	about["level"] = _main.levels.level
	data["home"] = { "name": about["name"], "mode": about["mode"], "played": roundi(about["played"]) }
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(place()))
	var fresh := place().path_join("home_new.json")
	var file := FileAccess.open(fresh, FileAccess.WRITE)
	if file == null:
		return _failed(FileAccess.get_open_error())
	var fine := file.store_string(JSON.stringify(data, "\t"))
	file.close()
	if not fine or _parse(fresh).is_empty(): # for example a full disk
		return _failed(ERR_FILE_CANT_WRITE)
	if FileAccess.file_exists(place().path_join(FILE)):
		_move(FILE, BACKUP)
	var error := _move("home_new.json", FILE)
	if error != OK:
		return _failed(error)
	Homes.keep_about(folder, home, about)
	_take_picture()
	return true


func _take_picture() -> void:
	if _picture_age < (PICTURE_PAUSE if get_tree().paused else PICTURE_PLAY) or _main.player == null or _main.photo and _main.photo.on:
		return
	_picture_age = 0.0
	var id := home
	_picture.take(_main.player.get_camera(), _main.atmosphere.environment() if _main.atmosphere else null, func(image: Image) -> void: Homes.keep_picture(folder, id, image))


# --- Other homes ------------------------------------------------------------
# Each of these returns why it was not done, "" = it is done, or the world is being built again.

## Goes to another home. The present one is saved first; if that fails, one stays here.
func open_home(id: String) -> String:
	if id == home or not id in Homes.ids(folder):
		return "This home is not there any more"
	return _go_to(id) if save() else "Your home could not be saved, so you are still here"


func new_home(title: String, mode: String) -> String:
	var trouble := Homes.problem(folder)
	if trouble != "":
		return trouble
	if not save():
		return "Your home could not be saved, so you are still here"
	var id := Homes.create(folder, title, mode)
	return _go_to(id) if id != "" else "The new home could not be written to the disk"


func copy_home(id: String) -> String:
	if id == home and not save():
		return "Your home could not be saved"
	var trouble := Homes.problem(folder)
	return trouble if trouble != "" else ("" if Homes.copy(folder, id) != "" else "It could not be copied")


func rename_home(id: String, title: String) -> String:
	if Homes.clean_name(title) == "":
		return "A home needs a name"
	if not Homes.rename(folder, id, title):
		return "The name could not be written to the disk"
	if id == home:
		about["name"] = Homes.clean_name(title)
	return ""


func set_mode(id: String, mode: String) -> String:
	if not Homes.set_mode(folder, id, mode):
		return "This could not be written to the disk"
	if id == home:
		about["mode"] = Modes.known(mode)
		Modes.use(mode)
	return ""


## Puts a home into the folder "deleted". Without the present one, the one saved last comes next, or a new one.
func delete_home(id: String) -> String:
	if id == home:
		save()
	if Homes.remove(folder, id) == "":
		return "It could not be moved. Is a file of it open somewhere?"
	if id != home:
		return ""
	_loaded = false # it must not be written again
	var next := Homes.latest(folder)
	return _go_to(next if next != "" else Homes.FIRST, true)


## Builds the world again, with another home in it.
func _go_to(id: String, anyway := false) -> String:
	if not Homes.remember(folder, id) and not anyway:
		return "This could not be written to the disk"
	_loaded = false
	get_tree().paused = false
	get_tree().reload_current_scene()
	return ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and enabled and is_inside_tree():
		# Before anything was put back there is nothing new to save.
		if save() or not _loaded or _closing:
			get_tree().quit()
		_closing = true # it could not be saved: the next attempt closes anyway


func _exit_tree() -> void:
	if enabled:
		get_tree().auto_accept_quit = true


# --- Files ------------------------------------------------------------------

func _read() -> Dictionary:
	var damaged := false
	for file: String in [FILE, BACKUP]:
		if not FileAccess.file_exists(place().path_join(file)):
			continue
		var data := _parse(place().path_join(file))
		if not data.is_empty():
			if damaged:
				_note = "Your last save was damaged, so an older one was loaded"
			elif file == BACKUP:
				_note = "Welcome back!"
			_keep_older(file, int(number(data.get("version"), 1.0)))
			return _migrate(data)
		damaged = true
		_put_aside(file, "home_unreadable")
	if damaged:
		_note = "Your save could not be read. It was kept as home_unreadable"
	return {}


## The content of a save, or an empty dictionary if it is not one that this version can read.
func _parse(path: String) -> Dictionary:
	var json := JSON.new() # unlike JSON.parse_string this does not print errors
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	var version := int(number(json.data.get("version"), 0.0))
	return json.data if version >= 1 and version <= VERSION else {}


## Brings the data of older versions up to date, one version at a time.
func _migrate(data: Dictionary) -> Dictionary:
	if int(number(data.get("version"), 1.0)) == 1:
		_migrate_creatures(data)
		data["version"] = 2
	if int(number(data.get("version"), 2.0)) == 2: # nothing changes place; progress.gd looks at what is there
		_older = true
		data["version"] = 3
	if int(number(data.get("version"), 3.0)) == 3: # the rest needs the islands: restore() lets save_moves.gd do it
		_small = true
		data["version"] = 4
	return data


## Version 2 brought the 24 species. Friends of the first kinds live on as the species that is most
## like them, with their name and place, and with a saddle if they had one.
func _migrate_creatures(data: Dictionary) -> void:
	const HEIRS := { "puffling": "skyrill", "rockback": "mossback", "griffin": "petalfin" }
	var rows := []
	var old := _dictionary(data.get("creatures"))
	for key: Variant in old:
		var kind := str(key).get_slice(" ", 0)
		var creature := _dictionary(old[key])
		if not HEIRS.has(kind) or not creature.get("name") is String or creature["name"] == "":
			continue
		var row := { "uid": "old-" + str(key).replace(" ", "-"), "species": HEIRS[kind], "name": creature["name"], "tamed": true, "female": rows.size() % 2 == 1, "growth": 1.0, "level": 2, "points": 1,
				"trust": 100.0, "loyalty": 70.0, "progress": 100.0, "happiness": 80.0, "hunger": 80.0, "task": "stay" if creature.get("staying") == true else "follow", "at": creature.get("at") }
		if creature.get("saddled") == true:
			row["saddle"] = { "uid": "old-saddle-" + str(key).replace(" ", "-"), "species": HEIRS[kind], "tier": 0, "wear": 100.0 }
		rows.append(row)
	data["creatures"] = { "all": rows }
	# A saddle fits one species now: those in the inventory turn back into what they were made of.
	var inventory := _dictionary(_dictionary(data.get("building")).get("inventory"))
	var spare := maxi(int(number(inventory.get("saddle"), 0.0)), 0)
	if spare > 0:
		for part: Array in [["hide", 3], ["wood", 6], ["crystal", 2]]:
			inventory[part[0]] = number(inventory.get(part[0]), 0.0) + spare * part[1]
	inventory.erase("saddle")


func _move(from: String, to: String) -> Error:
	var target := ProjectSettings.globalize_path(place().path_join(to))
	if FileAccess.file_exists(target):
		DirAccess.remove_absolute(target)
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(place().path_join(from)), target)


## A copy of a home from an older version of the game, so that nobody has to trust the conversion.
func _keep_older(file: String, version: int) -> void:
	var copy := place().path_join("home_version_%d.json" % version)
	if version < VERSION and not FileAccess.file_exists(copy):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(place().path_join(file)), ProjectSettings.globalize_path(copy))


func _put_aside(file: String, title: String) -> void:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var target := "%s_%s.json" % [title, stamp]
	var count := 2
	while FileAccess.file_exists(place().path_join(target)):
		target = "%s_%s_%d.json" % [title, stamp, count]
		count += 1
	_move(file, target)


func _failed(error: int) -> bool:
	push_warning("Save: " + error_string(error))
	message.emit("Your home could not be saved (%s)" % error_string(error).to_lower())
	return false


# --- Reading values that may be missing or of the wrong kind ------------------

static func number(value: Variant, fallback: float) -> float:
	return float(value) if (value is float or value is int) and is_finite(value) else fallback


static func list(value: Variant) -> Array:
	return value if value is Array else []


static func _dictionary(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


## A place that is upright: [x, y, z, turn].
static func from_place(at: Transform3D) -> Array:
	return [at.origin.x, at.origin.y, at.origin.z, at.basis.get_euler().y]


## The opposite; null if it is not a list of four numbers.
static func to_place(value: Variant) -> Variant:
	if not value is Array or value.size() != 4 or not value.all(func(n: Variant) -> bool: return (n is float or n is int) and is_finite(n) and absf(n) < 10000.0):
		return null
	return Transform3D(Basis(Vector3.UP, value[3]), Vector3(value[0], value[1], value[2]))
