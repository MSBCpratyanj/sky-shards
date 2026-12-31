extends Node3D
## What lies in crates, and which of them a bench, a fire or a builder can reach.
##
## A crate is a part with `stores` in data/parts.json: how many things fit into it. building.gd pays all prices through
## stock() and pay(), which look here for what the inventory does not have. nearby() only looks up a sum: the crates in
## reach are searched twice a second and when something changes. What is in a crate is known by the body of the part and
## saved by its place, like the fires of survival/cooking.gd. Whatever takes a crate away, its contents come back.

const Save = preload("res://scripts/saves/save_game.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const Cooking = preload("res://scripts/survival/cooking.gd")
const Page = preload("res://scripts/ui/pages/hud_crate.gd")
const Builder = preload("res://scripts/building/part_builder.gd")

const PAGE := "Crate"
const REACH := 20.0 ## metres from the bench, the fire or the player
const LOOK := 0.5 ## seconds between two looks at what is in reach
const MOST := 99999
const ART := """<path d="M8 20 L32 9 L56 20 L32 31Z" fill="#f0c088" stroke="#5a3115" stroke-width="3" stroke-linejoin="round"/><path d="M8 20 L32 31 V57 L8 46Z" fill="#c98a4f" stroke="#5a3115" stroke-width="3" stroke-linejoin="round"/>
<path d="M56 20 L32 31 V57 L56 46Z" fill="#9c6236" stroke="#5a3115" stroke-width="3" stroke-linejoin="round"/><path d="M12 28 L28 48 M52 28 L36 48" stroke="#5a3115" stroke-width="3.5" stroke-linecap="round"/><path d="M20 14.500 L44 25.500" stroke="#5a3115" stroke-width="2.500"/>"""

signal changed

var main: Node
var crates := {} ## body -> { thing: amount }
var here: Node3D ## the crate of the open page

var _building: Node3D
var _hud: Node
var _near: Array[Node3D] = [] # the crates in reach, the nearest first
var _sums := {} # what lies in them together
var _wait := 0.0

static var _rope: ArrayMesh


func setup(game: Node) -> void:
	main = game
	_building = main.building
	_building.storage = self
	Style.more_art["crate"] = ART
	_building.built.connect(func(_id: String, body: Node3D) -> void: _enter(body))
	_building.taken_down.connect(_empty)


## The interface is there now, and everything can be added to it: see add_page(), add_bar(), add_display(), set_rows()
## in hud.gd.
func join(hud: Node) -> void:
	_hud = hud
	var page := Page.new()
	page.setup(self)
	hud.add_page(PAGE, page)
	_building.join(hud)


func _enter(body: Node3D) -> void:
	if crates.has(body) or not _building.definition(body.get_meta("part")).has("stores"):
		return
	crates[body] = {}
	_building.make_usable(body, _text.bind(body), open.bind(body))
	look()


func _text(crate: Node3D) -> String:
	var amount := filled(crate)
	return "Open the empty crate" if amount == 0 else "Open the crate (%d of %d)" % [amount, room(crate)]


func open(crate: Node3D) -> void:
	here = crate
	_hud.open_page(PAGE)


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		look()


# --- One crate --------------------------------------------------------------

## How many things fit into it.
func room(crate: Node3D) -> int:
	return int(_building.definition(crate.get_meta("part"))["stores"])


func filled(crate: Node3D) -> int:
	var sum := 0
	for id: String in crates.get(crate, {}):
		sum += int(crates[crate][id])
	return sum


func count(crate: Node3D, id: String) -> int:
	return int(crates.get(crate, {}).get(id, 0))


## The harvester belongs to the player: without one he would find a new one in his bag.
func may_store(id: String) -> bool:
	return not (main.gathering and main.gathering.is_tool(id))


## Puts something from the inventory into a crate. Returns how much of it fitted.
func put(crate: Node3D, id: String, amount: int) -> int:
	if not crates.has(crate) or not may_store(id):
		return 0
	amount = mini(mini(amount, _building.count(id)), room(crate) - filled(crate))
	if amount <= 0:
		return 0
	_building.inventory[id] = _building.count(id) - amount
	crates[crate][id] = count(crate, id) + amount
	_changed(crate)
	return amount


## Puts in what a friend brings, which was never in the inventory. Returns what did not fit.
func stow(crate: Node3D, things: Dictionary) -> Dictionary:
	var left := {}
	var free := room(crate) - filled(crate) if crates.has(crate) else 0
	for id: String in things:
		var some := mini(int(things[id]), free) if may_store(id) else 0
		if some > 0:
			crates[crate][id] = count(crate, id) + some
			free -= some
		if int(things[id]) > some:
			left[id] = int(things[id]) - some
	if crates.has(crate):
		_changed(crate)
	return left


## Takes something out of a crate into the inventory. Returns how much.
func fetch(crate: Node3D, id: String, amount: int) -> int:
	amount = mini(amount, count(crate, id))
	if amount <= 0:
		return 0
	_drop(crate, id, amount)
	_building.inventory[id] = _building.count(id) + amount
	_changed(crate)
	return amount


## Puts away everything that this crate has some of already. Returns how many things went in.
func put_alike(crate: Node3D) -> int:
	var sum := 0
	for id: String in crates.get(crate, {}).keys():
		sum += put(crate, id, _building.count(id))
	return sum


func _drop(crate: Node3D, id: String, amount: int) -> void:
	crates[crate][id] = count(crate, id) - amount
	if crates[crate][id] <= 0:
		crates[crate].erase(id)


func _changed(crate: Node3D) -> void:
	_dress(crate)
	look()
	_building.inventory_changed.emit()
	changed.emit()


## The crate goes, for whatever reason: the player gets what was in it. building.gd tells everyone afterwards.
func _empty(body: Node3D) -> void:
	if not crates.has(body):
		return
	var sum := filled(body)
	_give(crates[body])
	crates.erase(body)
	look()
	if sum > 0:
		_building.message.emit("The crate held %d things. You have them now" % sum)


func _give(things: Dictionary) -> void:
	for id: String in things:
		_building.inventory[id] = _building.count(id) + int(things[id])


# --- What is in reach -------------------------------------------------------

## Where prices are paid: at the bench or fire whose page is open, otherwise where the player is.
func centre() -> Vector3:
	return _building.workplace.global_position if is_instance_valid(_building.workplace) else main.player.global_position


## Looks again which crates are in reach. The numbers of the hotbar follow when that changes something.
func look() -> void:
	_wait = LOOK
	var at := centre()
	_near.clear()
	for crate: Variant in crates.keys():
		if is_instance_valid(crate) and crate.global_position.distance_to(at) < REACH:
			_near.append(crate)
	_near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	var before := _sums
	_sums = {}
	for crate in _near:
		for id: String in crates[crate]:
			_sums[id] = int(_sums.get(id, 0)) + int(crates[crate][id])
	if _sums != before:
		_building.hotbar_changed.emit()


## How much of something lies in the crates in reach.
func nearby(id: String) -> int:
	return int(_sums.get(id, 0))


## All things that lie in the crates in reach.
func things() -> Array:
	return _sums.keys()


## Pays from the crates in reach, the nearest first. Only building.gd calls this, after it asked nearby().
func take(id: String, amount: int) -> void:
	for crate in _near:
		var some := mini(amount, count(crate, id))
		if some > 0:
			_drop(crate, id, some)
			_dress(crate)
			amount -= some
		if amount <= 0:
			break
	look()
	changed.emit()


# --- What one sees ----------------------------------------------------------

## A crate that holds something is tied up with a rope, so that one finds the empty ones.
func _dress(crate: Node3D) -> void:
	var rope: MeshInstance3D = crate.get_node_or_null("Rope")
	if crates[crate].is_empty():
		if rope:
			rope.visible = false
		return
	if rope == null:
		rope = MeshInstance3D.new()
		rope.name = "Rope"
		rope.mesh = _rope_mesh()
		rope.visibility_range_end = 45.0
		crate.add_child(rope)
	rope.visible = true


static func _rope_mesh() -> ArrayMesh:
	if _rope:
		return _rope
	const S := 0.445 # just outside the corners of the crate
	const R := 0.021
	var b := Builder.new(77)
	for turn: Basis in [Basis.IDENTITY, Basis(Vector3.UP, PI * 0.5)]:
		var ring := [Vector3(-S, 0.02, 0), Vector3(-S, 0.875, 0), Vector3(S, 0.875, 0), Vector3(S, 0.02, 0)]
		for i in 3:
			b.tube("linen", turn * ring[i], turn * ring[i + 1], R, R, 6)
	for side: float in [-1.0, 1.0]: # a bow on top
		var middle := Vector3(0, 0.885, 0)
		var out := middle + Vector3(0.13 * side, 0.02, 0.07)
		b.tube("linen", middle, out, 0.017, 0.022, 6)
		b.tube("linen", out, middle + Vector3(0.12 * side, 0.01, -0.03), 0.022, 0.017, 6)
		b.tube("linen", middle, middle + Vector3(0.09 * side, -0.004, 0.17), 0.016, 0.012, 6)
	b.box("linen", Vector3(0, 0.89, 0), Vector3(0.07, 0.05, 0.07), 0.014)
	_rope = b.mesh()
	return _rope


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	var rows := []
	for crate: Variant in crates:
		if is_instance_valid(crate) and not crate.is_queued_for_deletion() and not crates[crate].is_empty():
			var at: Vector3 = crate.global_position
			rows.append({ "at": [at.x, at.y, at.z], "things": crates[crate].duplicate() })
	return { "crates": rows }


## Called with {} for a home that has nothing of this yet. What lay in a crate that is not there any more is given to
## the player.
func load_data(data: Dictionary) -> void:
	for body: Node3D in _building.placed_parts():
		_enter(body)
	var free := crates.keys()
	for row: Variant in Save.list(data.get("crates")):
		if not row is Dictionary or not row.get("things") is Dictionary:
			continue
		var things := {}
		for id: Variant in row["things"]:
			var amount := clampi(int(Save.number(row["things"][id], 0.0)), 0, MOST)
			if amount > 0:
				things[str(id)] = amount
		var crate := _nearest(free, Cooking.place_of(row.get("at")))
		if crate == null:
			_give(things)
			continue
		free.erase(crate)
		crates[crate] = things
		_dress(crate)
	look()
	_building.inventory_changed.emit()


## The crate that stands where one was saved. Crates can stand close together, so the closest counts.
func _nearest(bodies: Array, at: Vector3) -> Node3D:
	var best: Node3D = null
	var least := 0.6
	for body: Node3D in bodies:
		var away := body.global_position.distance_to(at)
		if away < least:
			least = away
			best = body
	return best
