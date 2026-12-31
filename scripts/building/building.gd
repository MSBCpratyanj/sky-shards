extends Node3D
## Building with snapping parts, gathering, and the inventory. The parts are described in
## data/parts.json, their models are in part_shapes.gd, and building_grid.gd holds the rules
## for what fits where. Previews and outlines are in building_view.gd, the menu in hud_build.gd.
##
## Every building is a Building object with its own grid, so it can stand at any angle and
## could be moved as a whole. A `spec` describes one part to place:
##   { id, style, building (null for a new one or a free item), place, turn, at: Transform3D, on }

signal inventory_changed
signal selection_changed(index: int) ## -1 = empty hands
signal hotbar_changed
signal aim_changed(info: Dictionary)
signal part_placed(at: Vector3, kind: String)
signal part_removed(at: Vector3, kind: String)
signal part_loosened(at: Vector3, kind: String) ## a blow while it is being taken down
signal taking_down(share: float) ## how far a part has been taken down, 0 = not at all
signal harvested(resource: String, amount: int, at: Vector3)
signal message(text: String)
signal tower_used(tower: Node3D) ## see anchor.gd
signal bench_used ## opens the crafting menu
signal built(id: String, body: Node3D)
signal door_used(body: Node3D)
signal consumed(id: String) ## eaten or drunk
signal unbuilt(id: String)
signal crafted(id: String)
signal taken_down(body: Node3D) ## a part is about to go; what it holds can still be saved
signal improved(body: Node3D) ## it is of a better material now, see building_upgrade.gd

const TAKE_DOWN := 3.0 ## seconds that the button is held to take a part down
const BLOW := 0.55
const Keys = preload("res://scripts/core/keys.gd")
const Controls = preload("res://scripts/core/controls.gd")
const Modes = preload("res://scripts/saves/modes.gd")
const Grid = preload("res://scripts/building/building_grid.gd")
const Shapes = preload("res://scripts/building/part_shapes.gd")
const View = preload("res://scripts/building/building_view.gd")
const Upgrade = preload("res://scripts/building/building_upgrade.gd")
const Overview = preload("res://scripts/building/building_overview.gd")
const OverviewDisplay = preload("res://scripts/ui/hud_overview.gd")
const Save = preload("res://scripts/saves/save_game.gd")

const PARTS_PATH := "res://data/parts.json"
const RECIPES_PATH := "res://data/recipes.json"
const ITEMS_PATH := "res://data/items.json"
const ITEM := "item" ## the style of hotbar entries that are not parts
const REACH := 8.0
const RAY_LENGTH := 60.0 # from the camera, so it has to cover the third person boom too
const SNAP_DISTANCE := 1.7 # how far from the crosshair a free place may be
const LEG_LENGTH := 3.0
const RAISE_STEP := 0.5 # the raise key lifts a new foundation by this, up to RAISE_MAX
const RAISE_MAX := 1.0 # still low enough to jump onto
const PLAYER_HEIGHT := 1.8
const FALL_LOSS_DIVISOR := 5.0 # lose a fifth (20%), rounded down
const NO_AIM := { "kind": "none", "name": "", "resource": "", "amount": 0, "door": "", "tower": false, "bench": false, "use": "", "verb": "Gather", "note": "", "can_place": false, "problem": "" }

var _loose: Node3D # the part that is being taken down
var _loose_for := 0.0
var inventory: Dictionary = { "wood": 60, "stone": 40, "crystal": 12, "berry": 0 }
var parts: Array = [] ## the definitions from parts.json
var recipes: Array = [] ## what a workbench makes, from recipes.json
var items := {} ## id -> what items.json says, with name and text of its recipe
var hotbar: Array[Dictionary] = [] ## { id, style }, style "item" for food and tools; {} for an empty slot
var selected := -1 ## hotbar slot in the hands, -1 = none
var style := "wood" ## material used for the next part chosen in the menu
var buildings: Array[Building] = []
var claimed := false ## a creature in front of the player gets the click, see creatures.gd
var in_use := "" ## the tool that a system wants to be seen in the hand; "" = what is held
var busy := false ## the anchor is using the mouse, so building waits
var forbidden: Callable ## (place) -> why nothing can be built there, or ""
var cheap_bench: Callable ## whether the bench in use has energy
var progress: Node ## progress.gd: technologies and bonuses; null in small tests
var storage: Node ## storage.gd: what lies in crates; null in small tests
var workplace: Node3D ## the bench or fire whose page is open: prices look at the crates around it. null = around the player
var bench: Node3D ## the bench that was used last
var overview: Overview ## the view from above
var upgrade: Upgrade ## rebuilds parts in stone or crystal
var gathering: Node ## gathering.gd: the harvest tool; null in small tests, then a click gathers at once

var _player: CharacterBody3D
var _world: Node3D
var _defs: Dictionary = {}
var _turn := 0
var _raise := 0.0
var _last_slot := 0
var _could_act := false
var _aim_info := NO_AIM
var _aim_target: Object
var _view: View
var _lights: Array = []


class Building:
	var node: Node3D
	var grid := Grid.new()
	var bodies := {} # place -> StaticBody3D
	var dressing := {} # key -> { look, node }: posts and gables, which nobody places by hand


func setup(player: CharacterBody3D, world: Node3D) -> void:
	_player = player
	_world = world
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PARTS_PATH))
	if not data is Array:
		push_error("Building: cannot read " + PARTS_PATH)
		return
	parts = data
	for def: Dictionary in parts:
		_defs[def["id"]] = def
	var made: Variant = JSON.parse_string(FileAccess.get_file_as_string(RECIPES_PATH))
	if made is Array:
		recipes = made
	else:
		push_error("Building: cannot read " + RECIPES_PATH)
	var things: Variant = JSON.parse_string(FileAccess.get_file_as_string(ITEMS_PATH))
	if things is Array:
		for thing: Dictionary in things:
			items[thing["id"]] = thing
	else:
		push_error("Building: cannot read " + ITEMS_PATH)
	for recipe: Dictionary in recipes:
		if items.has(recipe["id"]):
			items[recipe["id"]].merge({ "name": recipe["name"], "about": recipe.get("about", "") })
	for id: String in ["foundation", "wall", "doorway", "window", "floor", "roof", "stairs", "lamp"]:
		if _defs.has(id):
			hotbar.append({ "id": id, "style": _style_for(id, "wood") })


func _ready() -> void:
	_view = View.new()
	add_child(_view)
	upgrade = Upgrade.new()
	upgrade.setup(self)
	add_child(upgrade)
	overview = Overview.new()
	overview.setup(self, _player)
	add_child(overview)
	if _player != null and _player.has_signal("fell"):
		_player.connect("fell", _lose_some.bind(true))
		_player.connect("died", _lose_some.bind(false))
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.autostart = true
	timer.timeout.connect(_update_lights)
	add_child(timer)


## The interface is there now: hints at the crosshair, and the keys of the view from above.
func join(hud: Node) -> void:
	upgrade.hud = hud
	overview.hud = hud
	var display := OverviewDisplay.new()
	display.setup(overview, hud)
	hud.add_display(display)


# --- Choosing a part --------------------------------------------------------

func definition(id: String) -> Dictionary:
	return _defs.get(id, {})


## The technology that a part or recipe still waits for, or "".
func locked(def: Dictionary) -> String:
	var tech: String = def.get("tech", "")
	return "" if progress == null or progress.knows(tech) else progress.tech(tech)["name"]


func bonus(key: String) -> float:
	return progress.bonus(key) if progress else 0.0


## Lets the player use a thing that is not a building part. `text` returns what the use key does, ""
## for nothing, or "!..." for a hint without an action.
static func make_usable(body: CollisionObject3D, text: Callable, action: Callable) -> void:
	body.set_meta("use_text", text)
	body.set_meta("use", action)


## The part in the hands as { id, style }, or empty.
func held() -> Dictionary:
	var entry: Dictionary = hotbar[selected] if selected >= 0 and selected < hotbar.size() else {}
	return {} if entry.get("style") == ITEM else entry


## The food or tool in the hands, or "".
func held_item() -> String:
	var entry: Dictionary = hotbar[selected] if selected >= 0 and selected < hotbar.size() else {}
	return entry["id"] if entry.get("style") == ITEM else ""


func count(id: String) -> int:
	return int(inventory.get(id, 0))


## How much of something there is to pay with: the inventory, and the crates around the bench or the player.
func stock(id: String) -> int:
	return count(id) + (int(storage.nearby(id)) if storage else 0)


## The first thing of a price that there is not enough of, "" if all of it can be paid.
func missing(price: Dictionary) -> String:
	for thing: String in price:
		if stock(thing) < int(price[thing]):
			return thing
	return ""


## Whether the inventory alone pays for it.
func has_all(price: Dictionary) -> bool:
	return price.keys().all(func(thing: String) -> bool: return count(thing) >= int(price[thing]))


## Takes a price from the inventory, and what is not there from the crates. All prices of parts, benches and fires go
## through here. The caller emits inventory_changed when it is done.
func pay(price: Dictionary) -> bool:
	if missing(price) != "":
		return false
	for thing: String in price:
		var own := mini(count(thing), int(price[thing]))
		inventory[thing] = count(thing) - own
		if own < int(price[thing]):
			storage.take(thing, int(price[thing]) - own)
	return true


## Prices look at the crates around this bench or fire from now on; null for around the player.
func work_at(place_of_work: Node3D) -> void:
	workplace = place_of_work
	if storage:
		storage.look()


## What is known about a thing in the inventory: name, group, about, heals ...
func item(id: String) -> Dictionary:
	return items.get(id, { "id": id, "name": id.capitalize(), "group": "material", "about": "" })


## Whether it can be taken in the hands.
func handy(id: String) -> bool:
	return items.has(id) and (items[id].has("verb") or items[id].get("hand", false))


func cost(id: String, part_style: String) -> Dictionary:
	return _defs[id]["styles"][part_style]


## How many of a part can be paid for, with what lies in crates close by.
func affordable(id: String, part_style: String) -> int:
	var most := 9999
	var price := cost(id, part_style)
	for resource: String in price:
		most = mini(most, stock(resource) / int(price[resource]))
	return most


## Takes a hotbar slot into the hands. -1, or the slot already held, empties them.
func select(index: int) -> void:
	if index >= 0 and index < hotbar.size() and hotbar[index].is_empty():
		_last_slot = index # the next part from the menu goes there
		index = -1
	if index < 0 or index >= hotbar.size() or index == selected:
		index = -1
	if index == selected:
		return
	selected = index
	_turn = 0
	_raise = 0.0
	if index >= 0:
		_last_slot = index
	selection_changed.emit(selected)


## Puts a part from the build menu into the hotbar and into the hands.
func choose(id: String, part_style: String) -> void:
	var entry := { "id": id, "style": _style_for(id, part_style) }
	var slot := hotbar.find(entry)
	if slot < 0:
		slot = selected if selected >= 0 else _last_slot
		if hotbar[slot].get("style") == ITEM: # food and tools keep their place if possible
			for i in hotbar.size():
				if hotbar[i].get("style") != ITEM and (hotbar[slot].get("style") == ITEM or hotbar[i].is_empty()):
					slot = i
		hotbar[slot] = entry
		hotbar_changed.emit()
	selected = -1
	select(slot)


## Puts food, a tool or a part into a slot. If it was in another one, the two change places.
func assign(slot: int, id: String, part_style := ITEM) -> void:
	if slot < 0 or slot >= hotbar.size() or not _is_entry(id, part_style):
		return
	var entry := { "id": id, "style": part_style }
	var before := hotbar.find(entry)
	if before == slot:
		return
	if before >= 0:
		hotbar[before] = hotbar[slot]
	hotbar[slot] = entry
	_hotbar_moved()


func clear_slot(slot: int) -> void:
	if slot >= 0 and slot < hotbar.size() and not hotbar[slot].is_empty():
		hotbar[slot] = {}
		_hotbar_moved()


## The hands are empty afterwards, or they would hold something else than before.
func _hotbar_moved() -> void:
	select(-1)
	hotbar_changed.emit()


func _is_entry(id: Variant, part_style: Variant) -> bool:
	return id is String and handy(id) if part_style is String and part_style == ITEM else _is_part(id, part_style)


func switch_style() -> void:
	if held().is_empty():
		return
	var options: Array = _defs[held()["id"]]["styles"].keys()
	if options.size() < 2:
		message.emit("This part has only one material")
		return
	style = options[(options.find(held()["style"]) + 1) % options.size()]
	hotbar[selected] = { "id": held()["id"], "style": style }
	hotbar_changed.emit()
	selection_changed.emit(selected)


func _style_for(id: String, wanted: String) -> String:
	var options: Dictionary = _defs[id]["styles"]
	return wanted if options.has(wanted) else options.keys()[0]


## Whether the use key does something to the part in view.
func wants_use() -> bool:
	return _aim_info["door"] != "" or _aim_info["tower"] or _aim_info["bench"] or _aim_info["use"] != ""


## Whether the raise key does something for the part in the hands.
func raises() -> bool:
	return not held().is_empty() and _defs[held()["id"]]["slot"] == "base"


# --- Placing ----------------------------------------------------------------

## Why the part cannot be placed, or "" if it can.
func problem(spec: Dictionary) -> String:
	if spec.has("problem"):
		return spec["problem"]
	var def: Dictionary = _defs[spec["id"]]
	if locked(def) != "":
		return "Research %s first" % locked(def)
	if forbidden.is_valid() and forbidden.call(spec["at"].origin) != "":
		return forbidden.call(spec["at"].origin)
	if def["slot"] in ["base", "free"] and _world and _world.has_method("drifting_at"):
		var island: Node3D = _world.drifting_at(spec["at"].origin)
		if island != null and not island.outer: # the isles of the outer sky stay where they are
			return "Pull %s home first" % island.title
	if spec["building"] != null:
		var trouble: String = spec["building"].grid.problem(spec["place"], def["slot"], spec["turn"])
		if trouble != "":
			return trouble
	if def["slot"] == "base":
		var trouble := _ground_problem(spec["at"])
		if trouble != "":
			return trouble
	var obstacle := _obstacle(spec)
	if obstacle != "":
		return obstacle
	var short := missing(cost(spec["id"], spec["style"]))
	if short != "":
		return "Not enough " + short
	return ""


func place(spec: Dictionary) -> bool:
	if problem(spec) != "":
		return false
	var def: Dictionary = _defs[spec["id"]]
	pay(cost(spec["id"], spec["style"]))
	var body := _put(spec)
	if body.has_meta("building"):
		_dress(body.get_meta("building"))
	if def["slot"] == "base":
		_settle(body)
	if def["slot"] in ["base", "floor"]:
		_lift_player(body)
	_animate_placed(body)
	inventory_changed.emit()
	part_placed.emit(_middle(body), _effect(body))
	built.emit(spec["id"], body)
	return true


## Creates the part and enters it in the grid of its building, which is new if there is none.
func _put(spec: Dictionary) -> StaticBody3D:
	var def: Dictionary = _defs[spec["id"]]
	var body := _make_body(def["shape"], spec["style"])
	body.set_meta("part", spec["id"])
	body.set_meta("style", spec["style"])
	var building: Building = spec["building"]
	if def["slot"] == "free":
		add_child(body)
		body.global_transform = spec["at"]
		body.set_meta("on", spec.get("on"))
	else:
		if building == null:
			building = Building.new()
			building.node = Node3D.new()
			add_child(building.node)
			building.node.global_transform = spec["at"]
			buildings.append(building)
		building.node.add_child(body)
		body.transform = Grid.transform_of(spec["place"], spec["turn"])
		body.set_meta("building", building)
		body.set_meta("place", spec["place"])
		building.bodies[spec["place"]] = body
		building.grid.add(spec["place"], def["slot"], spec["turn"], def.get("holds", false))
	if def.get("door", false):
		_add_door(body)
	if def.has("light"):
		_add_light(body, def["light"])
	return body


## Gives a foundation its legs and clears the plants below it.
func _settle(body: Node3D) -> void:
	_add_legs(body, body.get_meta("style"))
	if _world and _world.has_method("cover_ground"):
		_world.cover_ground(body, body.global_transform, Vector2.ONE * Grid.TILE * 0.5)


## Takes a part down, together with everything that only stood because of it. Gives back the
## full cost. Returns how many parts came down.
func remove(body: Node3D) -> int:
	if not is_instance_valid(body) or not body.has_meta("part") or body.is_queued_for_deletion():
		return 0
	var falling: Array[Node3D] = [body]
	var building: Building = body.get_meta("building") if body.has_meta("building") else null
	if building != null:
		building.grid.parts.erase(body.get_meta("place"))
		building.bodies.erase(body.get_meta("place"))
		for loose in building.grid.loose():
			falling.append(building.bodies[loose])
			building.grid.parts.erase(loose)
			building.bodies.erase(loose)
	for child in get_children():
		if child.has_meta("on") and child.get_meta("on") in falling and not child in falling:
			falling.append(child)
	for part in falling:
		_take_down(part)
	if building != null:
		_dress(building)
		if building.bodies.is_empty():
			buildings.erase(building)
			get_tree().create_timer(1.0).timeout.connect(building.node.queue_free)
	inventory_changed.emit()
	return falling.size()


func _take_down(body: Node3D) -> void:
	taken_down.emit(body)
	var price := cost(body.get_meta("part"), body.get_meta("style"))
	for resource: String in price:
		inventory[resource] = int(inventory.get(resource, 0)) + int(price[resource])
	if _world and _world.has_method("uncover_ground"):
		_world.uncover_ground(body, body.global_position, Vector2.ONE * Grid.TILE * 0.5)
	part_removed.emit(_middle(body), _effect(body))
	unbuilt.emit(body.get_meta("part"))
	_animate_broken(_detach_visuals(body))


func _make_body(shape: String, part_style: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var data := Shapes.get_shape(shape, part_style)
	var visual := MeshInstance3D.new()
	visual.name = "Visual"
	visual.mesh = data["mesh"]
	body.add_child(visual)
	for entry: Array in data["shapes"]:
		var collision := CollisionShape3D.new()
		collision.shape = entry[0]
		collision.transform = entry[1]
		body.add_child(collision)
	return body


## Foundations need ground under all four corners, and none of it above their top.
func _ground_problem(at: Transform3D) -> String:
	var ground := _sample_ground(at)
	if ground["highest"] > at.origin.y + 0.03:
		return "Ground too high. Raise the first foundation (%s)" % Keys.glyph("raise_part")
	if ground["lowest"] < at.origin.y - LEG_LENGTH:
		return "No ground below: use a floor or bridge" if is_inf(ground["lowest"]) else "The ground is too steep here"
	return ""


## Highest ground under a cell, and the lowest under its four corners (-INF over the edge).
func _sample_ground(at: Transform3D) -> Dictionary:
	var highest := -INF
	var lowest := INF
	for x in 5:
		for z in 5:
			var height := _ground_below(at * Vector3((x - 2) * 0.74, 0, (z - 2) * 0.74))
			highest = maxf(highest, height)
			if x % 4 == 0 and z % 4 == 0:
				lowest = minf(lowest, height)
	return { "highest": highest, "lowest": lowest }


func _ground_below(at: Vector3) -> float:
	var skip: Array[RID] = []
	if _player:
		skip.append(_player.get_rid())
	for attempt in 4:
		var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.5, at + Vector3.DOWN * (LEG_LENGTH + 2.0), 1, skip)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return -INF
		if not _part_of(hit["collider"]) and not hit["collider"].is_in_group("harvestable"):
			return hit["position"].y
		skip.append(hit["rid"])
	return -INF


## What stands where the part would go: the player, a tree, or another building.
func _obstacle(spec: Dictionary) -> String:
	var def: Dictionary = _defs[spec["id"]]
	var query := PhysicsShapeQueryParameters3D.new()
	for solid: Dictionary in Shapes.get_shape(def["shape"], spec["style"])["solids"]:
		var size: Vector3
		var centre: Vector3
		var turn := Basis.IDENTITY
		if solid.has("corners"): # slopes: a smaller box in their middle is enough
			var bounds := AABB(solid["corners"][0], Vector3.ZERO)
			for corner: Vector3 in solid["corners"]:
				bounds = bounds.expand(corner)
			size = bounds.size * Vector3(0.8, 0.5, 0.5)
			centre = bounds.get_center()
		else:
			size = solid["size"] - Vector3.ONE * 0.08
			centre = solid["centre"]
			turn = solid["basis"]
		var box := BoxShape3D.new()
		box.size = size.max(Vector3.ONE * 0.03)
		query.shape = box
		query.transform = spec["at"] * Transform3D(turn, centre)
		query.collision_mask = 1
		for hit in get_world_3d().direct_space_state.intersect_shape(query, 24):
			var other: Object = hit["collider"]
			if other == _player:
				if not def["slot"] in ["base", "floor"] or _player.global_position.y < spec["at"].origin.y - 1.2:
					return "You are in the way"
			elif other.is_in_group("harvestable"):
				return "%s is in the way" % other.get_meta("display_name", "Something")
			else:
				var part := _part_of(other)
				if part == null or part == spec.get("on"):
					continue
				if spec["building"] == null or not part.has_meta("building") or part.get_meta("building") != spec["building"]:
					return "%s is in the way" % _defs[part.get_meta("part")]["name"]
	return ""


## Everything that has been built, without posts and gables.
func placed_parts() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for building in buildings:
		result.append_array(building.bodies.values())
	for child in get_children():
		if child.has_meta("part"):
			result.append(child)
	return result


## The part that a body belongs to: the part itself, its door, or a post or gable of it.
func _part_of(body: Object) -> Node3D:
	if body == null:
		return null
	if body.has_meta("belongs_to"):
		body = body.get_meta("belongs_to")
	return body as Node3D if is_instance_valid(body) and body.has_meta("part") else null


func _lift_player(body: Node3D) -> void:
	if _player == null:
		return
	var feet := body.global_transform.affine_inverse() * _player.global_position
	if absf(feet.x) < Grid.TILE * 0.5 + 0.3 and absf(feet.z) < Grid.TILE * 0.5 + 0.3 and feet.y < 0.02 and feet.y > -1.25:
		_player.global_position.y = body.global_position.y + 0.02


# --- Finding the place under the crosshair ----------------------------------

## The best place for the held part, or empty. A spec with "problem" is shown in red.
func find_spec(id: String, part_style: String, ray: Dictionary) -> Dictionary:
	var def: Dictionary = _defs[id]
	var hit: Dictionary = ray["hit"]
	if def["slot"] == "free":
		if hit.is_empty() or hit["normal"].y < 0.75 or hit["collider"].is_in_group("harvestable"):
			return {}
		var yaw := snappedf(_player.get_camera().global_rotation.y, PI * 0.25) + _turn * PI * 0.25
		var on := _part_of(hit["collider"])
		if on != null:
			yaw += angle_difference(snappedf(on.global_rotation.y, PI * 0.25), on.global_rotation.y)
		return { "id": id, "style": part_style, "building": null, "place": Vector4i.ZERO, "turn": 0,
				"at": Transform3D(Basis(Vector3.UP, yaw), hit["position"]), "on": on }

	var snapped := _snap(id, part_style, ray)
	if not snapped.is_empty():
		return snapped
	if hit.is_empty():
		return {}
	if def["slot"] != "base":
		return {}
	if hit["normal"].y < 0.5 or _part_of(hit["collider"]) != null or hit["collider"].is_in_group("harvestable"):
		return {}
	# A new building, turned like the camera, just above the highest ground below it.
	var yaw := snappedf(_player.get_camera().global_rotation.y + _turn * PI / 12.0, PI / 12.0)
	var at := Transform3D(Basis(Vector3.UP, yaw), hit["position"])
	var highest: float = _sample_ground(at)["highest"]
	if not is_inf(highest):
		at.origin.y = highest + 0.07 + _raise
	return { "id": id, "style": part_style, "building": null, "place": Vector4i.ZERO, "turn": 0, "at": at }


## Free places of nearby buildings that this part fits, best match with the crosshair first.
func _snap(id: String, part_style: String, ray: Dictionary) -> Dictionary:
	var def: Dictionary = _defs[id]
	var slot: String = def["slot"]
	var above := overview.on
	var lift: float = { "wall": 1.0, "stairs": 1.1, "roof": 0.7, "tower": 1.5 }.get(slot, 0.0) if not above else 0.0
	var chest := _player.global_position + Vector3.UP
	var found: Array[Dictionary] = []
	for building in buildings:
		var inverse := building.node.global_transform.affine_inverse()
		var from: Vector3 = inverse * ray["from"]
		var way: Vector3 = inverse.basis * ray["way"]
		var middle: Vector3 = inverse * chest
		if above: # only the floor that one looks at, around the crosshair
			middle = from + way * maxf((overview.storey(slot) * Grid.STOREY - from.y) / minf(way.y, -0.05), 0.0) + Vector3.UP
		var cell := Vector3i(roundi(middle.x / Grid.TILE), floori((middle.y - 0.6) / Grid.STOREY), roundi(middle.z / Grid.TILE))
		for x in range(cell.x - 3, cell.x + 4):
			for z in range(cell.z - 3, cell.z + 4):
				for y in range(maxi(cell.y - 1, 0), cell.y + 3) if not above else [overview.storey(slot)]:
					for kind in Grid.kinds(slot):
						var at := Vector4i(x, y, z, kind)
						var point := Grid.transform_of(at, 0).origin + Vector3(0, lift, 0)
						var along := clampf((point - from).dot(way), 0.0, ray["length"] + 0.7 if not above else RAY_LENGTH)
						var off := (from + way * along).distance_to(point)
						var away := point.distance_to(middle)
						if off < SNAP_DISTANCE and away < REACH:
							found.append({ "score": off + away * 0.08, "building": building, "place": at, "way": way })
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] < b["score"])
	for option in found:
		var building: Building = option["building"]
		var turn := _auto_turn(building, option["place"], def, option["way"])
		if building.grid.problem(option["place"], slot, turn) == "":
			return { "id": id, "style": part_style, "building": building, "place": option["place"], "turn": turn,
					"at": building.node.global_transform * Grid.transform_of(option["place"], turn) }
	return {}


## A sensible direction to start with; the rotate key adds to it.
func _auto_turn(building: Building, at: Vector4i, def: Dictionary, way: Vector3) -> int:
	var ahead := 0
	for i in 4:
		if Vector3(Grid.SIDES[i]).dot(way) > Vector3(Grid.SIDES[ahead]).dot(way):
			ahead = i
	match def["slot"]:
		"stairs":
			return (ahead + 2 + _turn) % 4 # up, away from the player
		"floor", "tower":
			return (ahead + _turn) % 4
		"roof":
			var walls := []
			for side: Array in [[Vector4i(at.x, at.y - 1, at.z, Grid.EDGE_Z)], [Vector4i(at.x, at.y - 1, at.z, Grid.EDGE_X)],
					[Vector4i(at.x, at.y - 1, at.z - 1, Grid.EDGE_Z)], [Vector4i(at.x - 1, at.y - 1, at.z, Grid.EDGE_X)]]:
				walls.append(building.grid.parts.has(side[0]))
			for side in Grid.SIDES: # continue the slope of a neighbour
				var next := Vector4i(at.x + side.x, at.y, at.z + side.z, Grid.SPACE)
				if def["shape"] == "roof" and building.grid.parts.has(next) and _is_slope(building, next):
					var same: int = building.grid.parts[next]["turn"]
					if walls[same] and Grid.SIDES[same] != side and Grid.SIDES[same] != -side:
						return (same + _turn) % 4
			for i in 4: # the low side goes over a wall
				if walls[i] and (def["shape"] == "roof" or walls[(i + 1) % 4]):
					return (i + _turn) % 4
			return (ahead + 2 + _turn) % 4
	return _turn % 4


func _is_slope(building: Building, at: Vector4i) -> bool:
	return building.bodies.has(at) and building.bodies[at].get_meta("part") == "roof"


## Whether a full wall stands there: a low roof that meets a taller storey needs no gable.
func _is_closed(building: Building, at: Vector4i) -> bool:
	return building.bodies.has(at) and building.bodies[at].get_meta("part") in ["wall", "window"]


# --- Posts, gables and ridges -----------------------------------------------

## Adds what a carpenter would add: a post where walls end or meet, boards that close the open
## sides of roofs, and a cap where two slopes meet. Only touches what changed.
func _dress(building: Building) -> void:
	var wanted := {} # key -> [shape, style, Transform3D, body it belongs to]
	for at: Vector4i in building.bodies:
		var body: Node3D = building.bodies[at]
		var info: Dictionary = building.grid.parts[at]
		if info["slot"] == "wall":
			var ends := [Vector2i(at.x, at.z - 1), Vector2i(at.x, at.z)] if at.w == Grid.EDGE_X else [Vector2i(at.x - 1, at.z), Vector2i(at.x, at.z)]
			for end: Vector2i in ends:
				var key := ["post", end.x, at.y, end.y]
				if wanted.has(key) and (wanted[key][0] == "post" or not info["holds"]):
					continue
				wanted[key] = ["post" if info["holds"] else "short_post", body.get_meta("style"),
						Transform3D(Basis.IDENTITY, Vector3((end.x + 0.5) * Grid.TILE, at.y * Grid.STOREY, (end.y + 0.5) * Grid.TILE)), body]
		elif info["slot"] == "roof":
			for side in 4:
				var ours := _roof_edge(building, at, side)
				if ours == Vector2.ZERO:
					continue
				var next := Vector4i(at.x + Grid.SIDES[side].x, at.y, at.z + Grid.SIDES[side].z, Grid.SPACE)
				var theirs := _roof_edge(building, next, (side + 2) % 4)
				var turn := Basis(Vector3.UP, side * PI * 0.5)
				var where := Transform3D(turn, Vector3(at.x * Grid.TILE, at.y * Grid.STOREY, at.z * Grid.TILE) + turn * Vector3(0, 0, Grid.TILE * 0.5))
				if theirs == Vector2(ours.y, ours.x):
					if ours == Vector2.ONE and side < 2:
						wanted[["ridge", at, side]] = ["ridge", body.get_meta("style"), where, body]
				elif (theirs.x + theirs.y < ours.x + ours.y or theirs == ours) and not _is_closed(building, Grid.walls_of(at.x, at.y, at.z)[side]):
					var shape: String = "gable_full" if ours == Vector2.ONE else ("gable_left" if ours.y > 0.0 else "gable_right")
					wanted[["gable", at, side]] = [shape, body.get_meta("style"), where, body]
	for key: Array in building.dressing.keys():
		if not wanted.has(key) or wanted[key] != building.dressing[key]["look"]:
			building.dressing[key]["node"].queue_free()
			building.dressing.erase(key)
	for key: Array in wanted:
		if not building.dressing.has(key):
			var node := _make_body(wanted[key][0], wanted[key][1])
			node.set_meta("belongs_to", wanted[key][3])
			building.node.add_child(node)
			node.transform = wanted[key][2]
			building.dressing[key] = { "look": wanted[key], "node": node }


## Height (0 or 1) of a roof at the left and right end of one side, seen from outside.
func _roof_edge(building: Building, at: Vector4i, side: int) -> Vector2:
	if not building.bodies.has(at) or building.grid.parts[at]["slot"] != "roof":
		return Vector2.ZERO
	var corners := [0, 0, 1, 1] if building.bodies[at].get_meta("part") == "roof" else [0, 0, 0, 1]
	var own := posmod(side - int(building.grid.parts[at]["turn"]), 4)
	return Vector2(corners[own], corners[(own + 1) % 4])


func _add_legs(body: Node3D, part_style: String) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var corner := Vector3(x, 0, z) * (Grid.TILE * 0.5 - 0.27)
			if _ground_below(body.global_transform * corner) > body.global_position.y - 0.3:
				continue # it would be completely in the ground
			var leg := MeshInstance3D.new()
			leg.mesh = Shapes.get_shape("leg", part_style)["mesh"]
			leg.position = corner
			body.add_child(leg)


# --- Doors and lights -------------------------------------------------------

func _add_door(body: Node3D) -> void:
	var data := Shapes.get_shape("door", Upgrade.door_style(body.get_meta("style")))
	var leaf := AnimatableBody3D.new()
	leaf.name = "Door"
	leaf.sync_to_physics = false
	leaf.collision_layer = 1
	leaf.position = Vector3(-Shapes.DOOR.x * 0.5 + 0.01, 0, 0)
	leaf.set_meta("belongs_to", body)
	var visual := MeshInstance3D.new()
	visual.mesh = data["mesh"]
	leaf.add_child(visual)
	for entry: Array in data["shapes"]:
		var collision := CollisionShape3D.new()
		collision.shape = entry[0]
		collision.transform = entry[1]
		leaf.add_child(collision)
	body.add_child(leaf)


## Swings the door away from whoever opens it.
func use_door(body: Node3D) -> void:
	var leaf: Node3D = body.get_node_or_null("Door")
	if leaf == null:
		return
	var open: bool = not body.get_meta("open", false)
	body.set_meta("open", open)
	door_used.emit(body)
	var angle := 0.0
	if open:
		var side := (body.global_transform.affine_inverse() * _player.global_position).z if _player else 1.0
		angle = 1.75 if side > 0.0 else -1.75
	if body.has_meta("swing") and is_instance_valid(body.get_meta("swing")):
		body.get_meta("swing").kill()
	var tween := leaf.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(leaf, "rotation:y", angle, 0.45)
	body.set_meta("swing", tween)


func _add_light(body: Node3D, info: Dictionary) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color.html(info["color"])
	light.omni_range = info["range"]
	light.omni_attenuation = 1.3
	light.light_specular = 0.2
	light.distance_fade_enabled = true
	light.distance_fade_begin = 28.0
	light.distance_fade_length = 10.0
	light.position.y = info["height"]
	light.set_meta("energy", info["energy"])
	body.add_child(light)
	if info.has("throws"): # the prism lamp
		Shapes.Goods.throw_colors(light)
	_lights.append(light)
	_update_lights()


## Lamps are hardly visible by day but would still cost time, so they follow the night.
func _update_lights() -> void:
	var atmosphere: Node = get_node_or_null("../Atmosphere")
	var night: float = atmosphere.night_shown() if atmosphere else 1.0
	for light in _lights.duplicate(): # untyped, as it may hold freed lights
		if not is_instance_valid(light):
			_lights.erase(light)
			continue
		light.visible = night > 0.05 and not light.get_meta("off", false)
		light.light_energy = light.get_meta("energy") * night


# --- Gathering --------------------------------------------------------------

## `at` is where the effects appear; by default the middle of the prop. A bush gives its berries
## and stays; without berries it is dug up. `more` is how much more a creature or a good tool gets out of it. A tree is
## felled together with its fruit; with `fruit_only` only that is picked, if there is any.
func harvest(body: Node, at := Vector3.INF, more := 1.0, fruit_only := false) -> bool:
	var got := take(body, at, fruit_only)
	if got.is_empty():
		return false
	var amount := roundi(int(got["amount"]) * (more + bonus("gather")))
	if got["resource"] != "":
		inventory[got["resource"]] = int(inventory.get(got["resource"], 0)) + amount
	var fiber := int(got["fiber"])
	if fiber > 0:
		inventory["fiber"] = int(inventory.get("fiber", 0)) + fiber
	for fruit: String in got.get("fruit", {}):
		var count := roundi(int(got["fruit"][fruit]) * (more + bonus("gather")))
		inventory[fruit] = int(inventory.get(fruit, 0)) + count
		get_tree().create_timer(0.45).timeout.connect(harvested.emit.bind(fruit, count, got["at"])) # after the wood, or one covers the other
	inventory_changed.emit()
	harvested.emit(got["resource"], amount, got["at"])
	return true


## Gathers something without giving it to anyone: { resource, amount, fiber, at }, or {}. A felled tree with fruit also has
## { fruit: { id: amount } }.
func take(body: Node, at := Vector3.INF, fruit_only := false) -> Dictionary:
	if not is_instance_valid(body) or not body.is_in_group("harvestable"):
		return {}
	if body.is_queued_for_deletion() or body.has_meta("harvested"):
		return {}
	if body.has_method("pick") and body.ripe():
		body.pick()
		return { "resource": "berry", "amount": int(body.get_meta("amount")), "fiber": 1, "at": at if at.is_finite() else body.global_position + Vector3.UP * 0.5 }
	var crop: Node = body.get_meta("fruit") if body.has_meta("fruit") else null
	var hangs: bool = crop != null and crop.ripe()
	if fruit_only and hangs:
		crop.pick()
		return { "resource": crop.fruit["id"], "amount": crop.amount, "fiber": 0, "at": at if at.is_finite() else body.global_position + Vector3.UP * 2.0 }
	body.set_meta("harvested", true)
	body.remove_from_group("harvestable")
	if _world and _world.has_method("remember_gathered"):
		_world.remember_gathered(body)
	if body.has_method("pick"):
		body.set_meta("resource", "wood")
		body.set_meta("amount", 1)
	var resource: String = body.get_meta("resource", "")
	var amount := int(body.get_meta("amount", 0))
	if body is Node3D:
		if not at.is_finite():
			at = body.global_position + Vector3.UP * 0.7
		var leftover := _detach_visuals(body)
		leftover.add_to_group("sinking") # its leaves stay open around the camera, see world.gd
		_animate_harvested(leftover)
	else:
		at = Vector3.ZERO
		body.queue_free()
	var got := { "resource": resource, "amount": amount, "fiber": 1 if resource == "wood" else 0, "at": at }
	if hangs:
		got["fruit"] = { crop.fruit["id"]: crop.amount }
	return got


# --- Crafting ---------------------------------------------------------------

## Why something cannot be made, or "".
func craft_problem(recipe: Dictionary) -> String:
	if locked(recipe) != "":
		return "Research %s first" % locked(recipe)
	if recipe.has("most") and stock(recipe["id"]) >= int(recipe["most"]):
		return "You have one"
	var short := missing(craft_prices(recipe))
	return "" if short == "" else "Not enough %s" % item(short)["name"].to_lower()


## A crystal bench with energy makes everything cheaper.
func craft_price(recipe: Dictionary, resource: String) -> int:
	var amount := int(recipe["price"][resource])
	return ceili(amount * 0.75) if cheap_bench.is_valid() and cheap_bench.call() else amount


func craft_prices(recipe: Dictionary) -> Dictionary:
	var price := {}
	for resource: String in recipe["price"]:
		price[resource] = craft_price(recipe, resource)
	return price


func craft(recipe: Dictionary) -> bool:
	if craft_problem(recipe) != "" or not pay(craft_prices(recipe)):
		return false
	var gives := maxi(int(recipe.get("gives", 1)), 1) # small things are made in bundles
	inventory[recipe["id"]] = int(inventory.get(recipe["id"], 0)) + gives
	inventory_changed.emit()
	message.emit("%s made" % recipe["name"] if gives == 1 else "%d %s made" % [gives, recipe["name"].to_lower()])
	crafted.emit(recipe["id"])
	return true


## The eat key: takes what fits best to hunger and wounds, see survival.gd.
func eat() -> void:
	var survival: Node = _player.get("survival")
	if survival == null:
		consume("berry")
		return
	var choice: String = survival.best_food()
	if choice != "":
		consume(choice)
	else:
		message.emit(survival.why_no_food())


## Eats or drinks one of something. Returns whether it did.
func consume(id: String) -> bool:
	var thing := item(id)
	if not thing.has("verb"):
		return false
	if count(id) < 1:
		message.emit("No %s left" % thing["name"].to_lower())
		return false
	var survival: Node = _player.get("survival")
	var hurt: bool = thing.has("heals") and _player.health < _player.most_health()
	var worn: bool = thing.has("stamina") and _player.stamina < _player.MAX_STAMINA * 0.95
	if not hurt and not worn and not (thing.has("cures") and _player.ailing()) and not (survival and survival.wants(thing)):
		message.emit("You do not need that now")
		return false
	inventory[id] = count(id) - 1
	inventory_changed.emit()
	if thing.has("cures"):
		_player.cure()
	if hurt:
		_player.heal(float(thing["heals"]))
	_player.refresh(float(thing.get("stamina", 0.0)))
	if survival:
		survival.eaten(thing)
	consumed.emit(id)
	_player.play_action("place")
	return true


## Whether a lamp or fire shines on this place. Night creatures keep out of the light.
func light_near(at: Vector3) -> Light3D:
	for light in _lights: # untyped, as it may hold freed lights
		if is_instance_valid(light) and light.is_inside_tree() and light.global_position.distance_to(at) < light.omni_range * 0.8:
			return light
	return null


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	var free := get_children().filter(func(c: Node) -> bool: return c.has_meta("part") and not c.is_queued_for_deletion())
	var things := []
	for thing: Node3D in free:
		var on: Variant = thing.get_meta("on") if thing.has_meta("on") else null
		var below: Variant = null # [building, place] or [other thing]
		if is_instance_valid(on) and on.has_meta("building"):
			var place: Vector4i = on.get_meta("place")
			below = [buildings.find(on.get_meta("building")), place.x, place.y, place.z, place.w]
		elif is_instance_valid(on) and on in free:
			below = [free.find(on)]
		things.append({ "part": thing.get_meta("part"), "style": thing.get_meta("style"), "at": Save.from_place(thing.global_transform), "on": below })
	var houses := []
	for building in buildings:
		var rows := [] # [part, style, x, storey, z, kind, turn, angle of its door]
		for place: Vector4i in building.bodies:
			var body: Node3D = building.bodies[place]
			var angle := 0.0
			if body.get_meta("open", false):
				angle = 1.75 if body.get_node("Door").rotation.y > 0.0 else -1.75
			rows.append([body.get_meta("part"), body.get_meta("style"), place.x, place.y, place.z, place.w, building.grid.parts[place]["turn"], angle])
		houses.append({ "at": Save.from_place(building.node.global_transform), "parts": rows })
	return { "inventory": inventory, "hotbar": hotbar, "style": style, "buildings": houses, "things": things }


## What the interface shows from the start. Does not tell anyone, as nobody is listening yet.
func load_belongings(data: Dictionary) -> void:
	var saved: Variant = data.get("inventory")
	if saved is Dictionary:
		for resource: String in saved:
			inventory[resource] = clampi(int(Save.number(saved[resource], 0.0)), 0, 999999)
	var slots := Save.list(data.get("hotbar"))
	for i in mini(slots.size(), hotbar.size()):
		if slots[i] is Dictionary and slots[i].is_empty():
			hotbar[i] = {}
		elif slots[i] is Dictionary and _is_entry(slots[i].get("id"), slots[i].get("style")):
			hotbar[i] = { "id": slots[i]["id"], "style": slots[i]["style"] }


## Puts up everything at once, without paying or asking what is in the way. Parts that no
## longer exist in parts.json are left out, and so is what only stood because of them.
func load_data(data: Dictionary) -> void:
	var by_index := []
	for house: Variant in Save.list(data.get("buildings")):
		by_index.append(_load_building(house) if house is Dictionary else null)
	var things := []
	var saved := Save.list(data.get("things"))
	for thing: Variant in saved:
		things.append(null)
		if not thing is Dictionary or not _is_part(thing.get("part"), thing.get("style")) or _defs[thing["part"]]["slot"] != "free":
			continue
		var at: Variant = Save.to_place(thing.get("at"))
		if at != null:
			things[-1] = _put({ "id": thing["part"], "style": thing["style"], "building": null, "at": at, "on": null })
	for i in things.size():
		if things[i] == null:
			continue
		var below := _numbers(saved[i].get("on"))
		if below.size() == 1 and below[0] >= 0 and below[0] < things.size() and below[0] != i:
			things[i].set_meta("on", things[below[0]])
		elif below.size() == 5 and below[0] >= 0 and below[0] < by_index.size() and by_index[below[0]] != null:
			things[i].set_meta("on", by_index[below[0]].bodies.get(Vector4i(below[1], below[2], below[3], below[4])))
	upgrade.look_again()


func _load_building(data: Dictionary) -> Building:
	var at: Variant = Save.to_place(data.get("at"))
	if at == null:
		return null
	var building: Building = null
	for row: Variant in Save.list(data.get("parts")):
		if not row is Array or row.size() < 7 or not _is_part(row[0], row[1]):
			continue
		var where := _numbers(row.slice(2, 7))
		var slot: String = _defs[row[0]]["slot"]
		if where.size() != 5 or slot == "free" or not where[3] in Grid.kinds(slot):
			continue
		var place := Vector4i(where[0], where[1], where[2], where[3])
		if building != null and building.bodies.has(place):
			continue
		var body := _put({ "id": row[0], "style": row[1], "building": building, "place": place, "turn": posmod(where[4], 4), "at": at })
		building = body.get_meta("building")
		var angle := Save.number(row[7], 0.0) if row.size() > 7 else 0.0
		if angle != 0.0 and body.has_node("Door"):
			body.set_meta("open", true)
			body.get_node("Door").rotation.y = clampf(angle, -1.75, 1.75)
	if building == null:
		return null
	for place in building.grid.loose():
		building.bodies[place].queue_free()
		building.bodies.erase(place)
		building.grid.parts.erase(place)
	if building.bodies.is_empty():
		buildings.erase(building)
		building.node.queue_free()
		return null
	_dress(building)
	for body: Node3D in building.bodies.values():
		if _defs[body.get_meta("part")]["slot"] == "base":
			_settle(body)
	return building


func _is_part(id: Variant, part_style: Variant) -> bool:
	return id is String and part_style is String and _defs.has(id) and _defs[id]["styles"].has(part_style)


## A list of whole numbers, or an empty one if anything else is in it.
func _numbers(value: Variant) -> Array[int]:
	var result: Array[int] = []
	for entry: Variant in Save.list(value):
		if not (entry is float or entry is int) or not is_finite(entry) or absf(entry) > 1000.0:
			return []
		result.append(roundi(entry))
	return result


## What is lost lies in a bag that can be picked up again, see survival/bags.gd. Tools stay in the belt.
func _lose_some(fell: bool) -> void:
	var share := clampf(1.0 - bonus("keep"), 0.0, 1.0) / FALL_LOSS_DIVISOR * Modes.number("loss")
	var lost := {}
	for key: String in inventory:
		var some := floori(inventory[key] * share + 0.0001)
		if some > 0 and not item(key).get("hand", false):
			lost[key] = some
			inventory[key] -= some
	inventory_changed.emit()
	var survival: Node = _player.get("survival")
	var where: String = survival.bags.leave(lost, fell) if survival and not lost.is_empty() else ""
	message.emit(("You fell!" if fell else "Knocked out!") + (" Your bag lies " + where if where != "" else ""))


# --- Aiming and input -------------------------------------------------------

func _physics_process(delta: float) -> void:
	overview.step(delta)
	var active := Controls.active() and (not busy or overview.on)
	# The click that captures the mouse, or picks a part in the menu, must not also act.
	var can_act := active and _could_act
	_could_act = active
	if not active or _player == null or _player.get_camera() == null:
		_view.show_ghost({}, false)
		_view.show_outline(null, null)
		_set_aim(null, NO_AIM)
		_loosen(null, 0.0)
		upgrade.work(null, delta)
		if gathering:
			gathering.work(null, Vector3.ZERO, delta, false)
		return
	_read_keys()

	var ray := _cast_ray() if not overview.on else overview.cast_ray()
	var hit: Dictionary = ray["hit"]
	var target: Node3D = hit["collider"] if not hit.is_empty() else null
	var part := _part_of(target)
	var tree: Node3D = target if target != null and target.is_in_group("harvestable") and not overview.on else null
	var info := NO_AIM.duplicate()
	var spec := {}
	var trouble := ""
	if not held().is_empty():
		spec = find_spec(held()["id"], held()["style"], ray)
		trouble = problem(spec) if not spec.is_empty() else _hint(hit)
		if overview.on and not spec.is_empty() and not overview.reaches(spec["at"].origin):
			trouble = "Too far away from you"
	info["can_place"] = not spec.is_empty() and trouble == ""
	info["can_raise"] = not spec.is_empty() and spec["building"] == null and _defs[spec["id"]]["slot"] == "base"
	info["problem"] = trouble

	if tree != null:
		var resource: String = tree.get_meta("resource", "")
		info.merge({ "kind": "harvestable", "name": tree.get_meta("display_name", resource.capitalize()),
				"resource": resource, "amount": int(tree.get_meta("amount", 0)) }, true)
		if tree.has_method("pick") and not tree.ripe(): # only cleared away while building
			info.merge({ "verb": "Dig up", "resource": "wood", "amount": 1 } if not held().is_empty() else { "note": "The berries are growing back" }, true)
		if gathering:
			gathering.describe(tree, info)
	elif part != null:
		info.merge({ "kind": "part", "name": _defs[part.get_meta("part")]["name"] }, true)
		if overview.on:
			pass # from up there nothing can be used
		elif part.has_node("Door"):
			info["door"] = "Close" if part.get_meta("open", false) else "Open"
		info["tower"] = part.get_meta("part") == "anchor_tower" and not overview.on
		info["bench"] = part.get_meta("part") in ["workbench", "crystal_bench"] and not overview.on
	elif target != null:
		info["kind"] = "ground"
	if target != null and target.has_meta("use_text") and (part != null or tree == null) and not overview.on:
		info["use"] = (target.get_meta("use_text") as Callable).call()
	_view.show_ghost(spec, info["can_place"])
	# Parts are only outlined when a click would do something to them.
	var marked: Node3D = tree if tree != null and info["kind"] == "harvestable" else (part if not held().is_empty() or info["door"] != "" or info["tower"] or info["bench"] else null)
	_view.show_outline(marked, _outline_of(marked))
	_set_aim(tree if tree != null else (part if part != null else (target if info["use"] != "" else null)), info)

	upgrade.work(part if not held().is_empty() else null, delta)
	# Empty hands never damage a building.
	_loosen(part if can_act and tree == null and not claimed and not held().is_empty() else null, delta)
	if gathering:
		gathering.work(tree, hit.get("position", Vector3.ZERO), delta, can_act and not claimed)
	if not can_act:
		return
	if Input.is_action_just_pressed("use") and info["door"] != "":
		use_door(part)
	elif Input.is_action_just_pressed("use") and info["tower"]:
		tower_used.emit(part)
		return
	elif Input.is_action_just_pressed("use") and info["bench"]:
		bench = part
		bench_used.emit()
		return
	elif Input.is_action_just_pressed("use") and info["use"] != "":
		if info["use"].begins_with("!"):
			message.emit(info["use"].substr(1))
		else:
			(target.get_meta("use") as Callable).call()
		return
	if Input.is_action_just_pressed("break_block") and not claimed:
		if tree != null and info["note"] != "":
			message.emit(info["note"])
		elif tree != null and gathering == null:
			harvest(tree, hit["position"])
	elif Input.is_action_just_pressed("place_block") and not held().is_empty():
		if trouble != "" or spec.is_empty() or not place(spec):
			message.emit(trouble)
	elif Input.is_action_just_pressed("place_block") and held_item() != "":
		consume(held_item())


## Taking a part down needs the button held for a while. Letting go or looking away starts again.
func _loosen(part: Node3D, delta: float) -> void:
	if part != null and Input.is_action_just_pressed("break_block"):
		_loose = part
		_loose_for = 0.0
	if _loose == null:
		return
	if not is_instance_valid(_loose) or part != _loose or not Input.is_action_pressed("break_block"):
		_loose = null
		_loose_for = 0.0
		taking_down.emit(0.0)
		return
	var blows := int(_loose_for / BLOW)
	_loose_for += delta
	if int(_loose_for / BLOW) > blows and _loose_for < TAKE_DOWN - 0.1:
		part_loosened.emit(_middle(part), _effect(part))
	taking_down.emit(minf(_loose_for / TAKE_DOWN, 1.0))
	if _loose_for >= TAKE_DOWN:
		_loose = null
		taking_down.emit(0.0)
		var count := remove(part)
		if count > 1:
			message.emit("%d parts came down. You got everything back." % count)


func _read_keys() -> void:
	for i in hotbar.size():
		if Input.is_action_just_pressed("slot_%d" % (i + 1)):
			select(i)
	if Input.is_action_just_pressed("rotate_part"):
		_turn += 1
	if Input.is_action_just_pressed("raise_part"):
		_raise = _raise + RAISE_STEP if _raise < RAISE_MAX else 0.0
	if Input.is_action_just_pressed("empty_hands") or selected >= 0 and not _player.swimming and Input.is_action_just_pressed("descend"): # it dives in the water
		select(-1)
	if Input.is_action_just_pressed("eat"):
		eat()


## What to do when no place was found.
func _hint(hit: Dictionary) -> String:
	var slot: String = _defs[held()["id"]]["slot"]
	if slot == "free" or slot == "base":
		return "Aim at flat ground" if slot == "base" else "Aim at the ground or a floor"
	if buildings.is_empty():
		return "Place a foundation first"
	return Grid.NEEDS[slot]


func _set_aim(target: Object, info: Dictionary) -> void:
	if target == _aim_target and info == _aim_info:
		return
	_aim_target = target
	_aim_info = info
	aim_changed.emit(info)


## Ray through the screen centre: { from, way, length, hit }. Hits out of reach do not count.
func _cast_ray() -> Dictionary:
	var camera: Camera3D = _player.get_camera()
	var centre := camera.get_viewport().get_visible_rect().size * 0.5
	var from := camera.project_ray_origin(centre)
	var way := camera.project_ray_normal(centre)
	var query := PhysicsRayQueryParameters3D.create(from, from + way * RAY_LENGTH, 1, [_player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var chest := _player.global_position + Vector3.UP * (PLAYER_HEIGHT * 0.5)
	var length := from.distance_to(chest) + REACH
	if not hit.is_empty():
		length = minf(length, from.distance_to(hit["position"]))
		if chest.distance_to(hit["position"]) > REACH:
			hit = {}
	return { "from": from, "way": way, "length": length, "hit": hit }


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and Controls.active() and (not busy or overview.on) and not hotbar.is_empty():
		var step := int(event.button_index == MOUSE_BUTTON_WHEEL_DOWN) - int(event.button_index == MOUSE_BUTTON_WHEEL_UP)
		if step != 0:
			var next := posmod(selected + step, hotbar.size()) if selected >= 0 else _last_slot
			for i in hotbar.size(): # past empty slots, and from above past everything that is no part
				if not hotbar[next].is_empty() and not (overview.on and hotbar[next].get("style") == ITEM):
					break
				next = posmod(next + step, hotbar.size())
			if next != selected:
				select(next)


# --- Animations -------------------------------------------------------------

func _effect(body: Node3D) -> String:
	return _defs[body.get_meta("part")].get("effect", body.get_meta("style"))


func _middle(body: Node3D) -> Vector3:
	return body.global_transform * (body.get_node("Visual") as MeshInstance3D).mesh.get_aabb().get_center()


func _outline_of(body: Node3D) -> Mesh:
	if body == null or not body.has_meta("part"):
		return null
	return Shapes.get_shape(_defs[body.get_meta("part")]["shape"], body.get_meta("style"))["outline"]


## The part drops the last bit into place.
func _animate_placed(body: Node3D) -> void:
	for visual in body.get_children():
		if not visual is MeshInstance3D:
			continue
		var rest: Vector3 = visual.position
		visual.position = rest + Vector3(0, 0.22, 0)
		visual.scale = Vector3.ONE * 0.94
		var tween: Tween = visual.create_tween().set_parallel()
		tween.tween_property(visual, "position", rest, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tween.tween_property(visual, "scale", Vector3.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Frees the body (and its collision) now, but keeps what it looked like for an animation.
func _detach_visuals(body: Node3D) -> Node3D:
	_view.forget(body)
	var leftover := Node3D.new()
	add_child(leftover)
	leftover.global_transform = body.global_transform
	for child in body.get_children():
		if child is Node3D and not child is CollisionShape3D and not child is CollisionPolygon3D:
			if child is CollisionObject3D:
				child.collision_layer = 0
			child.reparent(leftover)
	if body is CollisionObject3D:
		body.collision_layer = 0 # stop blocking rays before the free happens
	body.queue_free()
	return leftover


func _animate_broken(leftover: Node3D) -> void:
	var spin := Vector3(randf_range(-0.5, 0.5), randf_range(-0.7, 0.7), randf_range(-0.5, 0.5))
	var tween := leftover.create_tween()
	tween.tween_property(leftover, "scale", Vector3.ONE * 1.07, 0.05).set_ease(Tween.EASE_OUT)
	tween.tween_property(leftover, "scale", Vector3.ONE * 0.02, 0.17) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(leftover, "rotation", spin, 0.17)
	tween.tween_callback(leftover.queue_free)


func _animate_harvested(leftover: Node3D) -> void:
	var rest := leftover.transform
	var side := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
	var axis := side if side.is_normalized() else Vector3.RIGHT
	# Two quick shakes that die out, then it sinks and shrinks into the ground.
	var pose := func(t: float) -> void:
		var shake := sin(t * 55.0) * 0.10 * clampf(1.0 - t / 0.32, 0.0, 1.0)
		var shrink := clampf((t - 0.20) / 0.35, 0.0, 1.0)
		var size := maxf(1.0 - shrink * shrink * shrink, 0.01)
		var squash := Vector3(size, size * (1.0 - 0.06 * sin(minf(t / 0.12, 1.0) * PI)), size)
		leftover.transform = Transform3D(
				Basis(axis, shake) * Basis(Vector3.UP, shrink * shrink * 1.2) * rest.basis * Basis.from_scale(squash),
				rest.origin + Vector3.DOWN * 0.1 * shrink)
	var tween := leftover.create_tween()
	tween.tween_method(pose, 0.0, 0.55, 0.55)
	for light: Light3D in leftover.find_children("*", "Light3D", true, false):
		tween.parallel().tween_property(light, "light_energy", 0.0, 0.5)
	tween.tween_callback(leftover.queue_free)
