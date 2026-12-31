extends RefCounted
## The homes of the player on the disk. Only files here: save_game.gd plays one of them, hud_homes.gd shows the list.
##
## The first home is home.json in the player's folder, where it has always been, so older versions of the game still find it.
## Every other home has a folder of its own in homes/, with files of the same names:
##   home.json, home_backup.json   the save and the one before it
##   home_about.json               name, mode, day, level, time played: what the list shows. Can be missing
##   home_picture.jpg              a small picture. Can be missing
## homes.json says which home was played last. Nothing is ever destroyed here: remove() moves a home into deleted/, and
## whoever moves its folder from there into homes/ has it back.
##
## `base` is the player's folder everywhere, Save.folder.

const FIRST := "first"
const ROOMS := "homes"
const DELETED := "deleted"
const INDEX := "homes.json"
const FILE := "home.json"
const BACKUP := "home_backup.json"
const ABOUT := "home_about.json"
const PICTURE := "home_picture.jpg"
const MOST := 12
const LONGEST := 28 ## letters of a name
const USUAL := "My home"
const PICTURE_SIZE := Vector2i(320, 180)

const Modes = preload("res://scripts/saves/modes.gd")


# --- Which there are --------------------------------------------------------

static func path(base: String, id: String) -> String:
	return base if id == FIRST else base.path_join(ROOMS).path_join(id)


static func exists(base: String, id: String) -> bool:
	return [FILE, BACKUP, ABOUT].any(func(file: String) -> bool: return FileAccess.file_exists(path(base, id).path_join(file)))


static func ids(base: String) -> Array[String]:
	var list: Array[String] = []
	if exists(base, FIRST):
		list.append(FIRST)
	var rooms := base.path_join(ROOMS)
	if DirAccess.dir_exists_absolute(rooms):
		for id in DirAccess.get_directories_at(rooms):
			if id != FIRST and exists(base, id):
				list.append(id)
	return list


## The home that the game opens: the one played last. If that is gone, the first, or the one saved last.
static func last(base: String) -> String:
	var all := ids(base)
	var wanted: Variant = _read(base.path_join(INDEX)).get("last")
	if wanted is String and wanted in all:
		return wanted
	return FIRST if all.is_empty() or FIRST in all else latest(base)


## The home that was saved last, without `but`; "" if there is none.
static func latest(base: String, but := "") -> String:
	var best := ""
	var when := -1
	for id in ids(base):
		if id != but and saved_at(base, id) > when:
			when = saved_at(base, id)
			best = id
	return best


static func remember(base: String, id: String) -> bool:
	return _write(base.path_join(INDEX), { "last": id })


## Unix time, 0 if it was never saved.
static func saved_at(base: String, id: String) -> int:
	for file: String in [FILE, BACKUP]:
		if FileAccess.file_exists(path(base, id).path_join(file)):
			return int(FileAccess.get_modified_time(path(base, id).path_join(file)))
	return 0


# --- What is known about one ------------------------------------------------

## { name, mode, day, level, played }, always complete and in range. Without its own file, or if an older version of the
## game has saved since, the save itself is asked.
static func about(base: String, id: String) -> Dictionary:
	var read := _read(path(base, id).path_join(ABOUT))
	var saved := saved_at(base, id)
	if saved > 0 and (read.is_empty() or saved - _number(read.get("saved"), 0.0) > 90.0):
		var data := _read(path(base, id).path_join(FILE))
		if data.is_empty():
			data = _read(path(base, id).path_join(BACKUP))
		var kept: Dictionary = data["home"] if data.get("home") is Dictionary else {}
		for key: String in ["name", "mode", "played"]:
			if not read.has(key) and kept.has(key):
				read[key] = kept[key]
		if data.get("sky") is Dictionary:
			read["day"] = floorf(_number(data["sky"].get("day"), 0.0)) + 1.0
		if data.get("levels") is Dictionary:
			read["level"] = data["levels"].get("level")
		keep_about(base, id, read)
	return tidy(read)


static func tidy(read: Dictionary) -> Dictionary:
	var title := clean_name(read.get("name"))
	return { "name": title if title != "" else USUAL, "mode": Modes.known(read.get("mode")), "day": int(clampf(_number(read.get("day"), 1.0), 1.0, 1e6)),
			"level": int(clampf(_number(read.get("level"), 1.0), 1.0, 999.0)), "played": clampf(_number(read.get("played"), 0.0), 0.0, 1e9) }


static func keep_about(base: String, id: String, data: Dictionary) -> bool:
	var row := tidy(data)
	row["saved"] = saved_at(base, id)
	return _write(path(base, id).path_join(ABOUT), row)


## A name as it can be shown in one line; "" if nothing is left of it.
static func clean_name(text: Variant) -> String:
	if not text is String:
		return ""
	var clean := ""
	for letter: String in (text as String).left(400):
		var code := letter.unicode_at(0)
		if code == 0x00A0 or code == 9 or code == 10 or code == 13:
			letter = " "
		elif code < 32 or code >= 0x7F and code < 0xA0 or code in [0x200B, 0x200E, 0x200F] or code >= 0x2028 and code <= 0x202E or code == 0xFEFF:
			continue # what cannot be seen, or would turn the writing around
		if letter != " " or not clean.ends_with(" "):
			clean += letter
	return clean.strip_edges().left(LONGEST).strip_edges()


## A name that no other home has: "Bay", "Bay 2", "Bay 3".
static func free_name(base: String, wanted: String) -> String:
	var taken := ids(base).map(func(id: String) -> String: return String(about(base, id)["name"]).to_lower())
	var stem := clean_name(wanted)
	var title := stem
	var count := 2
	while title.to_lower() in taken:
		var ending := " %d" % count
		title = stem.left(LONGEST - ending.length()).strip_edges() + ending
		count += 1
	return title


## The small picture, or null.
static func picture(base: String, id: String) -> Image:
	var file := path(base, id).path_join(PICTURE)
	if not FileAccess.file_exists(file):
		return null
	var bytes := FileAccess.get_file_as_bytes(file)
	if bytes.size() < 100 or bytes.size() > 4000000 or bytes[0] != 0xFF or bytes[1] != 0xD8 or bytes[bytes.size() - 2] != 0xFF or bytes[bytes.size() - 1] != 0xD9:
		return null # no picture, or only half of one
	var image := Image.new()
	return image if image.load_jpg_from_buffer(bytes) == OK and not image.is_empty() else null


static func keep_picture(base: String, id: String, image: Image) -> bool:
	if image == null or image.is_empty() or not DirAccess.dir_exists_absolute(path(base, id)):
		return false
	var small := image.duplicate() as Image
	small.convert(Image.FORMAT_RGB8)
	if small.get_size() != PICTURE_SIZE:
		small.resize(PICTURE_SIZE.x, PICTURE_SIZE.y, Image.INTERPOLATE_LANCZOS)
	return small.save_jpg(path(base, id).path_join(PICTURE), 0.88) == OK


# --- New, copy, remove ------------------------------------------------------

## Why there cannot be one more, "" if there can.
static func problem(base: String) -> String:
	return "There is room for %d homes. Delete one first" % MOST if ids(base).size() >= MOST else ""


## A new home that nobody has seen yet. Returns its id, or "" if it could not be written.
static func create(base: String, title: String, mode: String) -> String:
	if problem(base) != "":
		return ""
	var id := _free_id(base)
	var fine := clean_name(title)
	if DirAccess.make_dir_recursive_absolute(path(base, id)) != OK or not keep_about(base, id, { "name": fine if fine != "" else free_name(base, USUAL), "mode": mode }):
		return ""
	return id


## Another home with the same content. Returns its id, or "" if that failed; then nothing of it is left.
static func copy(base: String, id: String) -> String:
	if not exists(base, id) or problem(base) != "":
		return ""
	var fresh := _free_id(base)
	var from := path(base, id)
	var to := path(base, fresh)
	var data := about(base, id)
	data["name"] = free_name(base, data["name"])
	if DirAccess.make_dir_recursive_absolute(to) != OK:
		return ""
	var fine := true
	for file: String in [PICTURE, BACKUP, FILE]:
		if fine and FileAccess.file_exists(from.path_join(file)):
			fine = DirAccess.copy_absolute(from.path_join(file), to.path_join(file)) == OK and FileAccess.get_md5(from.path_join(file)) == FileAccess.get_md5(to.path_join(file))
	if fine and keep_about(base, fresh, data):
		return fresh
	for file: String in [FILE, BACKUP, PICTURE, ABOUT]:
		if FileAccess.file_exists(to.path_join(file)):
			DirAccess.remove_absolute(to.path_join(file))
	DirAccess.remove_absolute(to)
	return ""


static func rename(base: String, id: String, title: String) -> bool:
	return clean_name(title) != "" and _change(base, id, "name", clean_name(title))


static func set_mode(base: String, id: String, mode: String) -> bool:
	return _change(base, id, "mode", mode)


static func _change(base: String, id: String, key: String, value: Variant) -> bool:
	if not exists(base, id):
		return false
	var data := about(base, id)
	data[key] = value
	return keep_about(base, id, data)


## Moves a home into the folder of the deleted ones. Returns where it is now, "" if it could not be moved.
static func remove(base: String, id: String) -> String:
	if not exists(base, id):
		return ""
	var from := path(base, id)
	var title := String(about(base, id)["name"]).validate_filename().strip_edges()
	while title.ends_with(".") or title.ends_with(" "): # Windows leaves these out
		title = title.left(-1)
	var stem := base.path_join(DELETED).path_join((Time.get_datetime_string_from_system(false, true).replace(":", "-") + " " + title).strip_edges())
	var to := stem
	var count := 2
	while DirAccess.dir_exists_absolute(to):
		to = "%s (%d)" % [stem, count]
		count += 1
	DirAccess.make_dir_recursive_absolute(base.path_join(DELETED))
	if id != FIRST:
		return to if DirAccess.rename_absolute(from, to) == OK else ""
	# The first one lies among other files of the player: only what belongs to it goes, the save first.
	if DirAccess.make_dir_recursive_absolute(to) != OK:
		return ""
	var files: Array[String] = [FILE, BACKUP, ABOUT, PICTURE]
	for file in DirAccess.get_files_at(base):
		if file.begins_with("home_version_"):
			files.append(file)
	for file in files:
		if FileAccess.file_exists(from.path_join(file)) and DirAccess.rename_absolute(from.path_join(file), to.path_join(file)) != OK:
			if file == FILE:
				DirAccess.remove_absolute(to)
				return ""
	return to


static func _free_id(base: String) -> String:
	if not exists(base, FIRST):
		return FIRST
	var number := 2
	while DirAccess.dir_exists_absolute(path(base, "home_%d" % number)):
		number += 1
	return "home_%d" % number


# --- Small files ------------------------------------------------------------

static func _read(file: String) -> Dictionary:
	if not FileAccess.file_exists(file):
		return {}
	var json := JSON.new() # unlike JSON.parse_string this does not print errors
	return json.data if json.parse(FileAccess.get_file_as_string(file)) == OK and json.data is Dictionary else {}


## Under another name first, so that a crash leaves the old file or the new one, never half of one.
static func _write(file: String, data: Dictionary) -> bool:
	var fresh := file + ".new"
	var out := FileAccess.open(fresh, FileAccess.WRITE)
	if out == null:
		return false
	var fine := out.store_string(JSON.stringify(data, "\t"))
	out.close()
	return fine and _read(fresh).size() == data.size() and DirAccess.rename_absolute(fresh, file) == OK


static func _number(value: Variant, fallback: float) -> float:
	return float(value) if (value is float or value is int) and is_finite(value) else fallback
