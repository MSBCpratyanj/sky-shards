extends Node3D
## The map of the sky: islands, places worth knowing, and marks of the player and of other systems. It keeps what the
## player has seen, the pins and what is followed; hud_map.gd shows all of it, hud_compass.gd what is near or followed,
## map_beam.gd the light over the followed place.
##
## A place is a Dictionary: { key, kind (see KINDS), title, about, icon, color, node, at, face }. `at` is measured on `node`, or
## in the world if that is null; where() gives the place in the world. North is -z.

signal marks_changed ## marks, pins or what is followed
signal known_changed(id: String) ## more of an island has been seen

const Save = preload("res://scripts/saves/save_game.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const MapPage = preload("res://scripts/ui/map/hud_map.gd")
const Compass = preload("res://scripts/ui/map/hud_compass.gd")
const Beam = preload("res://scripts/ui/map/map_beam.gd")
const Icons = preload("res://scripts/ui/map/map_icons.gd")

const CELL := 8.0 ## metres along one square of what is known
const SIGHT := 34.0 ## metres that the player sees around
const STONE_SIGHT := 60.0 ## around a marker stone that was read
const MOST_PINS := 30
const LONGEST := 24 ## letters of a name
const LOST := 24 ## looks (twice per second) until something that is gone is no longer followed
## What can be shown and hidden: kind -> name.
const KINDS := { "place": "Places", "quest": "Quest goal", "tower": "Anchor towers", "building": "Buildings", "friend": "Friends", "bag": "Bags and beds", "pin": "Your pins" }
## Places of an island's own file that have a name for the player.
const NAMES := { "sanctuary": "Old sanctuary", "lake": "Lake", "peak": "Peak", "farm": "Fields", "forest": "Forest", "lookout": "Lookout", "glade": "Glade", "spring": "Spring",
	"pool": "Pool", "mere": "Mere", "cavern": "Cavern", "crystals": "Crystal field", "gallery": "Gallery", "mouth": "Cave mouth", "west_yard": "West yard", "sump": "Sump", "tarn": "Tarn" }
## Parts that are shown one by one: part -> [icon, kind].
const PARTS := { "anchor_tower": ["map_tower", "tower"], "workbench": ["map_bench", "building"], "campfire": ["map_fire", "building"] }

var main: Node
var marks := {} ## id -> { at: Vector3, kind, title }; not saved, their owners set them again
var pins: Array[Dictionary] = [] ## { number, island, x, z, symbol, name }; x and z on the island, or in the world if it is ""
var followed := "" ## key of a place
var hidden: Array[String] = [] ## kinds that the map leaves out
var page: MapPage
var compass: Compass
var target := {} ## the followed place, {} for none

var _known := {} ## island -> PackedByteArray, 255 where the player has been near
var _versions := {} ## island -> counts up with each change
var _inside := {} ## island -> how many squares it has
var _stones := {} ## island -> where its marker stones are
var _seen_at := Vector3.INF
var _wait := 0.0
var _look := 0.0
var _numbers := 0
var _missed := 0
var _near: Array[Dictionary] = [] ## what the compass shows
var _beam: Beam


func setup(game: Node) -> void:
	main = game
	Icons.register()
	for id: String in main.discovery.places():
		var squares := PackedByteArray()
		squares.resize(across(id) * across(id))
		_known[id] = squares
		_versions[id] = 0
		_stones[id] = main.discovery.stones[id].map(func(stone: Node3D) -> Vector3: return stone.position if stone else Vector3.INF)
	main.discovery.read.connect(func(at: Vector3) -> void:
		reveal(at, STONE_SIGHT)
		_survey(on_island(at)[0]))
	marks_changed.connect(_look_around)


func _ready() -> void:
	_beam = Beam.new()
	add_child(_beam)


## The interface is there now, and everything can be added to it: see add_page(), add_bar(), add_display(), set_rows()
## in hud.gd.
func join(hud: Node) -> void:
	page = MapPage.new()
	page.setup(self)
	hud.add_page("map", page, "map")
	compass = Compass.new()
	compass.setup(self, hud)
	hud.add_display(compass)


# --- Islands ----------------------------------------------------------------

## The node that carries an island; the world itself for home.
func island(id: String) -> Node3D:
	return main.discovery.island(id)


func land(id: String) -> Node3D:
	return main.world.land if id == "home" else island(id).land


func discovered(id: String) -> bool:
	return id == "home" or main.progress.has("discovered " + id) or main.progress.has("visited " + id) or island(id).docked


## The island above or below a place of the world, and the place on it: [id, Vector3]. "" and the same place in the open sky.
func on_island(at: Vector3) -> Array:
	for one: Node3D in main.world.sky_islands:
		var local := one.to_local(at)
		if Vector2(local.x, local.z).length() < one.rim(atan2(local.z, local.x)):
			return [one.info["id"], local]
	return ["home" if Vector2(at.x, at.z).length() < main.world.home_rim(atan2(at.z, at.x)) else "", at]


## The place in the world of a point on an island, on its ground.
func on_ground(id: String, x: float, z: float) -> Vector3:
	return island(id).global_transform * Vector3(x, land(id).height_at(x, z), z) if id != "" else Vector3(x, 6.0, z)


# --- What is known ----------------------------------------------------------

func across(id: String) -> int:
	return ceili(land(id).half * 2.0 / CELL)


## White squares for what the player has seen, row by row from the north-west of the island.
func known(id: String) -> PackedByteArray:
	return _known[id]


func version(id: String) -> int:
	return _versions[id]


func knows(id: String, local: Vector3) -> bool:
	var count := across(id)
	var at := Vector2i(((Vector2(local.x, local.z) + Vector2.ONE * count * CELL * 0.5) / CELL).floor())
	return at.x >= 0 and at.y >= 0 and at.x < count and at.y < count and _known[id][at.y * count + at.x] > 0


## 0 to 1: how much of an island has been seen.
func explored(id: String) -> float:
	var count := across(id)
	if not _inside.has(id):
		_inside[id] = 0
		for i in count * count:
			_inside[id] += int(_is_inside(id, i, count))
	var seen := 0
	for i in count * count:
		if _known[id][i] > 0 and _is_inside(id, i, count):
			seen += 1
	return float(seen) / maxi(_inside[id], 1)


func _is_inside(id: String, i: int, count: int) -> bool:
	return land(id).inside((i % count + 0.5 - count * 0.5) * CELL, (i / count + 0.5 - count * 0.5) * CELL)


## The mist lifts around a place of the world.
func reveal(at: Vector3, reach: float) -> void:
	for id: String in _known:
		var local := island(id).to_local(at)
		if Vector2(local.x, local.z).length() < land(id).radius * 1.3 + reach:
			_lift(id, local, reach)


func _lift(id: String, local: Vector3, reach: float) -> void:
	var count := across(id)
	var middle := Vector2(local.x, local.z) / CELL + Vector2.ONE * count * 0.5
	var far := reach / CELL
	var changed := false
	for iz in range(maxi(floori(middle.y - far), 0), mini(ceili(middle.y + far), count)):
		for ix in range(maxi(floori(middle.x - far), 0), mini(ceili(middle.x + far), count)):
			if _known[id][iz * count + ix] == 0 and Vector2(ix + 0.5, iz + 0.5).distance_to(middle) <= far:
				_known[id][iz * count + ix] = 255
				changed = true
	if changed:
		_versions[id] += 1
		known_changed.emit(id)


## Who has read all marker stones of an island knows all of it.
func _survey(id: String) -> void:
	if id != "" and main.discovery.found(id) >= main.discovery.STONES:
		_known[id].fill(255)
		_versions[id] += 1
		known_changed.emit(id)


# --- Looking around ---------------------------------------------------------

func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.25
		var at: Vector3 = main.player.global_position
		if at.distance_to(_seen_at) > 3.0:
			_seen_at = at
			var spot := on_island(at)
			var above: float = spot[1].y - land(spot[0]).height_at(spot[1].x, spot[1].z) if spot[0] != "" else 0.0
			reveal(at, SIGHT + clampf(above * 0.6, 0.0, 36.0)) # from high up one sees more
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		_look_around()


func _process(_delta: float) -> void:
	if not target.is_empty():
		_beam.show_at(where(target), main.player.get_camera())


## Looks up what the compass and the beam need, twice per second and when something changes.
func _look_around() -> void:
	if compass == null:
		return
	var before: String = target.get("key", "")
	target = find(followed)
	if followed != "" and target.is_empty():
		_missed += 1
		if _missed > LOST:
			follow("")
			return
	else:
		_missed = 0
	if target.is_empty():
		_beam.stop()
	elif before != followed or target["color"] != _beam.color:
		_beam.begin(target)
	var player: Vector3 = main.player.global_position
	_near = []
	var home := _home()
	if where(home).distance_to(player) > 45.0:
		_near.append(home)
	var goal := quest_goal()
	if not goal.is_empty():
		_near.append(goal)
	for id: String in marks:
		_near.append(_mark(id))
	for friend: Node3D in main.creatures.friends():
		var far := friend.global_position.distance_to(player)
		if friend != main.player.mount and friend.r.task != "follow" and far > 15.0 and far < 150.0:
			_near.append(_friend(friend))
	_near = _near.filter(func(place: Dictionary) -> bool: return place["key"] != followed)
	if not target.is_empty():
		_near.append(target)


## What the compass shows; the followed place comes last.
func near() -> Array[Dictionary]:
	return _near


# --- Places -----------------------------------------------------------------

func where(place: Dictionary) -> Vector3:
	return place["node"].global_transform * place["at"] if is_instance_valid(place["node"]) else place["at"]


func _place(key: String, kind: String, title: String, about: String, icon: String, color: Color, node: Node3D, at := Vector3.ZERO) -> Dictionary:
	return { "key": key, "kind": kind, "title": title, "about": about, "icon": icon, "color": color, "node": node, "at": at, "face": false }


## Everything that the map can show now.
func places() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	list.append(_home())
	if main.progress.has("visited spire"):
		list.append(_place("spire", "place", "Anchor Spire", "Monument of the builders", "map_spire", Style.SECOND, main.spire))
	for ruin: Node3D in main.ruins.sanctums:
		if knows(ruin.id, ruin.position) or main.progress.has("puzzle " + ruin.id):
			list.append(_place("ruin " + ruin.id, "place", "Ruin of %s" % main.discovery.title(ruin.id), "Opened" if ruin.solved() else "Still closed", "map_ruin", Color.html(ruin.info["color"]), ruin))
	for id: String in _known:
		if not discovered(id):
			continue
		var spots: Dictionary = land(id).meta["places"]
		for spot: String in spots:
			var at := Vector3(spots[spot][0], spots[spot][1], spots[spot][2])
			var own: bool = id != "home" and island(id).outer and not spot in ["landing", "gate", "dungeon"]
			if (NAMES.has(spot) or own) and knows(id, at):
				list.append(_place("name %s %s" % [id, spot], "place", NAMES.get(spot, spot.replace("_", " ").capitalize()), "On %s" % main.discovery.title(id), "", Style.TEXT, island(id), at))
	if main.wrecks.wreck != null and main.wrecks.phase in [main.wrecks.Phase.COMING, main.wrecks.Phase.BERTHED]:
		list.append(_place("visitor", "place", String(main.wrecks._name()).capitalize(), "Only passes by", "map_visitor", Color("ffd479"), main.wrecks.wreck))
	list.append_array(_far_places())
	list.append_array(_built())
	for friend: Node3D in main.creatures.friends():
		if friend != main.player.mount:
			list.append(_friend(friend))
	for id: String in marks:
		list.append(_mark(id))
	for pin in pins:
		list.append(_pin(pin))
	var goal := quest_goal()
	if not goal.is_empty():
		list.append(goal)
	return list


## The place with this key, or {}.
func find(key: String) -> Dictionary:
	if key == "":
		return {}
	match key.get_slice(" ", 0):
		"home":
			return _home()
		"quest":
			return quest_goal()
		"pin":
			for pin in pins:
				if key == "pin %d" % pin["number"]:
					return _pin(pin)
			return {}
		"mark":
			return _mark(key.trim_prefix("mark ")) if marks.has(key.trim_prefix("mark ")) else {}
		"friend":
			var friend: Node3D = main.creatures.find(key.trim_prefix("friend "))
			return _friend(friend) if friend and friend.tamed() and friend != main.player.mount else {}
	for place in places():
		if place["key"] == key:
			return place
	return {}


## Where the player lives: the largest building, or the middle of the island.
func _home() -> Dictionary:
	var best := Vector3.INF
	var most := 3
	for building: RefCounted in main.building.buildings:
		if building.bodies.size() > most and is_instance_valid(building.node):
			most = building.bodies.size()
			best = building.node.global_position
	if best == Vector3.INF:
		best = main.creatures.base()
	return _place("home", "place", "Home", "Where you live", "map_home", Style.ACCENT, null, best)


## Whether the isles of the outer sky are on the map: once one was seen, the story leads there, or the player is far out.
func far_sky() -> bool:
	if main.outer == null or main.outer.isles().is_empty():
		return false
	var at: Vector3 = main.player.global_position
	return main.progress.fact("isles discovered") > 0.0 or main.progress.done.has(main.outer.CHAPTER) or Vector2(at.x, at.z).length() > 850.0


## The gates and the ways down on the isles.
func _far_places() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if main.outer == null:
		return list
	for isle: Node3D in main.outer.isles():
		var id: String = isle.info["id"]
		var awake: bool = main.outer.gates.is_open(id)
		var gate: Vector3 = main.outer.spot(isle, "gate")
		if awake or discovered(id) and knows(id, gate):
			list.append(_place("gate " + id, "place", "Gate of %s" % isle.title, "Awake. Every gate leads here" if awake else "Asleep. Put a hand on it to wake it", "map_gate", main.outer.energy_of(isle.info) if awake else Style.MUTED, isle, gate + Vector3.UP * 2.0))
		var way_down: Vector3 = main.outer.spot(isle, "dungeon")
		if discovered(id) and isle.place("dungeon").is_finite() and (knows(id, way_down) or main.progress.has("dungeon " + id)):
			list.append(_place("dungeon " + id, "place", "The way down on %s" % isle.title, "You have seen its last hall" if main.progress.has("dungeon " + id) else "Nobody knows what is down there", "map_dungeon", Color("c9b6ff"), isle, way_down))
	return list


func _built() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for part: Node3D in main.building.placed_parts():
		var id: String = part.get_meta("part")
		if PARTS.has(id):
			var spot := on_island(part.global_position)
			var ground: String = main.discovery.title(spot[0]) if spot[0] != "" else "a bridge"
			var color := Style.SECOND if id == "anchor_tower" else Color("e8b27c")
			list.append(_place("part %s %d %d %d" % [id, roundi(part.global_position.x), roundi(part.global_position.y), roundi(part.global_position.z)], PARTS[id][1], main.building.definition(id)["name"], "On %s" % ground, PARTS[id][0], color, part))
	return list


func _friend(friend: Node3D) -> Dictionary:
	var doing: String = { "follow": "Comes along", "stay": "Waits here", "gather": "Gathers", "work": "Works", "patrol": "Keeps watch", "defend": "Guards", "transport": "Carries things", "power": "Drives machines", "guard": "Guards the base" }.get(friend.r.task, "Friend")
	var place := _place("friend " + friend.r.uid, "friend", friend.r.name, "%s. %s" % [friend.r.info["name"], doing], friend.r.species, Color("9fe8a0"), friend)
	place["face"] = true
	return place


func _mark(id: String) -> Dictionary:
	var one: Dictionary = marks[id]
	var look: Array = { "bag": ["map_bag", Color("ffd479"), "What you lost lies here"], "bed": ["map_bed", Color("b9a7ff"), "You wake up here"], "gate": ["map_gate", Color("57ebff"), "Leads to every gate that you have woken"],
			"supply": ["map_supply", Color("ffb35e"), "Go there and hold the use key to open it"] }.get(one["kind"], ["map_mark", Style.TEXT, ""])
	return _place("mark " + id, "bag", one["title"], look[2], look[0], look[1], null, one["at"])


func _pin(pin: Dictionary) -> Dictionary:
	var symbol: Array = Icons.PINS[pin["symbol"]]
	var id: String = pin["island"]
	var node: Node3D = island(id) if id != "" else null
	var at := Vector3(pin["x"], land(id).height_at(pin["x"], pin["z"]) if id != "" else 6.0, pin["z"])
	return _place("pin %d" % pin["number"], "pin", pin["name"] if pin["name"] != "" else symbol[1], "Your pin", symbol[0], symbol[2], node, at)


## Where the shown quest leads, or {} if nobody can say.
func quest_goal() -> Dictionary:
	var quest: Dictionary = main.progress.shown()
	for goal: Dictionary in quest.get("goals", []):
		if main.progress.goal_met(goal) or goal.get("optional", false):
			continue
		var fact: String = goal["fact"]
		var id := fact.get_slice(" ", 1)
		var node: Node3D = null
		var at := Vector3.ZERO
		if fact in ["visited spire", "repaired spire", "frame", "spire powered", "guardian skyheart", "skyheart"]:
			node = main.spire
		elif _known.has(id):
			match fact.get_slice(" ", 0):
				"puzzle", "fragment", "guardian":
					node = main.ruins.of(id)
				"discovered", "visited", "survey":
					node = island(id)
					at.y = land(id).height_at(0.0, 0.0)
				"cleansed":
					node = _blight(id)
		if node == null and main.outer:
			var far: Array = main.outer.goal(fact)
			if not far.is_empty():
				node = far[0]
				at = far[1]
		if node != null:
			return _place("quest", "quest", quest["title"], goal["text"], "map_quest", Style.ACCENT, node, at)
	return {}


## The nearest crystal that still has to be cleansed.
func _blight(id: String) -> Node3D:
	var best: Node3D = null
	for site: Dictionary in main.restoration.sites.get(id, []):
		if site["kind"] == "crystal" and not site["done"] and (best == null or _way(site["node"]) < _way(best)):
			best = site["node"]
	return best


func _way(node: Node3D) -> float:
	return node.global_position.distance_to(main.player.global_position)


# --- Pins and following -----------------------------------------------------

## A new pin at a place of the world. Returns its number, or -1 if there are too many.
func add_pin(at: Vector3, symbol := 0, title := "") -> int:
	if pins.size() >= MOST_PINS:
		return -1
	var spot := on_island(at)
	_numbers += 1
	pins.append({ "number": _numbers, "island": spot[0], "x": spot[1].x, "z": spot[1].z, "symbol": clampi(symbol, 0, Icons.PINS.size() - 1), "name": title.strip_edges().left(LONGEST) })
	marks_changed.emit()
	return _numbers


func pin(number: int) -> Dictionary:
	for one in pins:
		if one["number"] == number:
			return one
	return {}


func change_pin(number: int, symbol: int, title: String) -> void:
	var one := pin(number)
	if not one.is_empty():
		one["symbol"] = clampi(symbol, 0, Icons.PINS.size() - 1)
		one["name"] = title.strip_edges().left(LONGEST)
		marks_changed.emit()


func remove_pin(number: int) -> void:
	pins.erase(pin(number))
	if followed == "pin %d" % number:
		followed = ""
	marks_changed.emit()


## Shows the way to a place, "" to none.
func follow(key: String) -> void:
	followed = key
	_missed = 0
	marks_changed.emit()


func show_kind(kind: String, on: bool) -> void:
	hidden.erase(kind)
	if not on:
		hidden.append(kind)


# --- Marks ------------------------------------------------------------------

## Shows something on the map and the compass until unmark(). `kind` chooses the icon: "bag", "bed", "pin" ...
func mark(id: String, at: Vector3, kind: String, title: String) -> void:
	marks[id] = { "at": at, "kind": kind, "title": title }
	marks_changed.emit()


func unmark(id: String) -> void:
	if marks.erase(id):
		if followed == "mark " + id:
			followed = ""
		marks_changed.emit()


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	var seen := {}
	for id: String in _known:
		if _known[id].has(255):
			seen[id] = _pack(_known[id])
	return { "pins": pins.duplicate(true), "followed": followed, "hidden": hidden.duplicate(), "known": seen }


## Called with {} for a home that has nothing of this yet.
func load_data(data: Dictionary) -> void:
	pins.clear()
	_numbers = 0
	for row: Variant in Save.list(data.get("pins")):
		if row is Dictionary and pins.size() < MOST_PINS:
			_load_pin(row)
	followed = data["followed"].left(80) if data.get("followed") is String else ""
	hidden.clear()
	for kind: Variant in Save.list(data.get("hidden")):
		if kind is String and KINDS.has(kind) and not kind in hidden:
			hidden.append(kind)
	var seen: Variant = data.get("known")
	for id: String in _known:
		_known[id].fill(0)
		if seen is Dictionary and seen.get(id) is String:
			_unpack(seen[id], _known[id])
		_versions[id] += 1
		_survey(id)
	if not seen is Dictionary:
		_remember()
	_seen_at = Vector3.INF
	_missed = 0
	marks_changed.emit()


func _load_pin(row: Dictionary) -> void:
	var id: String = row["island"] if row.get("island") is String else ""
	if id != "" and not _known.has(id):
		return
	var most: float = land(id).half if id != "" else 3500.0
	var number := int(clampf(Save.number(row.get("number"), 0.0), 0.0, 1e6))
	if number < 1 or not pin(number).is_empty():
		number = _numbers + 1
	_numbers = maxi(_numbers, number)
	pins.append({ "number": number, "island": id, "x": clampf(Save.number(row.get("x"), 0.0), -most, most), "z": clampf(Save.number(row.get("z"), 0.0), -most, most),
		"symbol": int(clampf(Save.number(row.get("symbol"), 0.0), 0.0, Icons.PINS.size() - 1.0)), "name": row["name"].strip_edges().left(LONGEST) if row.get("name") is String else "" })


## An older home does not say where the player has been, but what was read and built there does.
func _remember() -> void:
	reveal(Vector3.ZERO, 45.0)
	for id: String in _stones:
		for i in _stones[id].size():
			if main.discovery.stones[id][i] == null:
				_lift(id, _stones[id][i], STONE_SIGHT)
	for part: Node3D in main.building.placed_parts():
		reveal(part.global_position, SIGHT)


static func _pack(squares: PackedByteArray) -> String:
	var bits := PackedByteArray()
	bits.resize(ceili(squares.size() / 8.0))
	for i in squares.size():
		if squares[i] > 0:
			bits[i >> 3] |= 1 << (i & 7)
	return Marshalls.raw_to_base64(bits)


static func _unpack(text: String, squares: PackedByteArray) -> void:
	if text.length() > 4000 or text.length() % 4 != 0 or RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$").search(text) == null:
		return
	var bits := Marshalls.base64_to_raw(text)
	if bits.size() != ceili(squares.size() / 8.0):
		return
	for i in squares.size():
		if bits[i >> 3] & 1 << (i & 7):
			squares[i] = 255
