extends Node3D
## The harvest tool of the player: holding the button on a tree, rock or crystal loosens it with a beam after a while;
## bushes and fruit are picked by hand. Which tools there are, how fast they work and what each is strong enough for
## stands in data/harvesters.json, their names and prices in items.json and recipes.json.
##
## building.gd says each physics frame what is under the crosshair: describe() completes the hint, work() does the rest.
## In the end building.harvest() is called, which gathers at once; creatures, machines and tests use that directly.
## The model is in harvest_shapes.gd, the beam in harvest_beam.gd, the fruit in fruit_crop.gd, icons in harvest_art.gd.

const Props = preload("res://scripts/world/world_props.gd")
const Shapes = preload("res://scripts/gathering/harvest_shapes.gd")
const Beam = preload("res://scripts/gathering/harvest_beam.gd")
const Art = preload("res://scripts/gathering/harvest_art.gd")
const Crop = preload("res://scripts/gathering/fruit_crop.gd")
const FruitShapes = preload("res://scripts/gathering/fruit_shapes.gd")

const PATH := "res://data/harvesters.json"
const LINGER := 1.2 ## seconds that the tool stays in the hand after there was something to gather
const CHIPS := 0.32 ## seconds between two puffs of chips

var main: Node
var tiers: Array = [] ## the tools from weak to strong
var share := 0.0 ## how far the present thing is, 0 to 1

var _data := {}
var _job := {} # what can be done with the thing under the crosshair, see job()
var _body: Node3D # what is being gathered
var _done: Node3D # was just picked: only a new press fells it
var _pressed := false # the button went down over the world, not in a menu
var _picking := false # by hand it goes on when the button is let go
var _linger := 0.0
var _chips := 0.0
var _time := 0.0
var _hit := Vector3.ZERO
var _shaken: Array[Node3D] = []
var _beam: Beam
var _hud: Node


func setup(game: Node) -> void:
	main = game
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not read is Dictionary:
		push_error("Gathering: cannot read " + PATH)
		return
	_data = read
	tiers = _data["tiers"]
	for tier: Dictionary in tiers:
		Props.hand_models[tier["id"]] = Shapes.tool.bind(tier["id"])
	for fruit: Dictionary in Crop.data()["fruits"]:
		Props.hand_models[fruit["id"]] = FruitShapes.in_hand.bind(fruit)
	Art.add_icons()
	main.building.gathering = self
	main.building.inventory_changed.connect(tidy)
	tidy()


func _ready() -> void:
	_beam = Beam.new()
	add_child(_beam)


## The interface is there now.
func join(hud: Node) -> void:
	_hud = hud


# --- The tool ---------------------------------------------------------------

## The best tool of the player.
func tool() -> Dictionary:
	for i in range(tiers.size() - 1, 0, -1):
		if main.building.count(tiers[i]["id"]) > 0:
			return tiers[i]
	return tiers[0]


func level() -> int:
	return tiers.find(tool()) + 1


func is_tool(id: String) -> bool:
	return tiers.any(func(tier: Dictionary) -> bool: return tier["id"] == id)


## Everybody has one harvester and only the best; a weaker one in the hotbar becomes the new one.
func tidy() -> void:
	var building: Node3D = main.building
	var best: String = tool()["id"]
	var changed := false
	for tier: Dictionary in tiers:
		if tier["id"] != best:
			building.inventory.erase(tier["id"])
	building.inventory[best] = 1
	for i in building.hotbar.size():
		var id: String = building.hotbar[i].get("id", "")
		if id != best and is_tool(id):
			building.hotbar[i] = { "id": best, "style": building.ITEM }
			changed = true
	if changed:
		building.hotbar_changed.emit()
		if building.held_item() == best:
			building.selection_changed.emit(building.selected)


# --- What can be gathered ---------------------------------------------------

## What the player would do with this thing: { verb, seconds, note, resource, amount, by_hand, more }. With a `note` it
## cannot be done, and that says why.
func job(body: Node3D) -> Dictionary:
	var building: Node3D = main.building
	var builds: bool = not building.held().is_empty()
	var crop := Crop.of(body)
	var more: float = 1.0 + building.bonus("gather")
	if crop and crop.ripe() and (crop == body or not builds):
		var what: String = "berry" if crop == body else crop.fruit["id"]
		return { "verb": "Pick", "seconds": float(_data["by_hand"]), "note": "", "resource": what, "by_hand": true, "more": 1.0,
				"name": building.item(what)["name"] if crop != body else body.get_meta("display_name"), "amount": roundi((crop.amount if crop != body else int(body.get_meta("amount"))) * more) }
	if crop == body: # an empty bush is only cleared away while building
		if not builds:
			return { "note": "The berries are growing back" }
		return { "verb": "Hold to dig up", "seconds": float(_data["dig_up"]) / float(tool()["speed"]), "note": "", "resource": "wood", "by_hand": false, "more": 1.0, "amount": 1 }
	var thing: Dictionary = _data["things"].get(body.get_meta("made")[1] if body.has_meta("made") else "", {})
	var needs := int(thing.get("tier", 1))
	if needs > level():
		return { "note": "Needs a better harvester: %s, made at a workbench" % building.item(tiers[needs - 1]["id"])["name"] }
	var gets := 1.0 + float(tool()["more"])
	return { "verb": "Hold to gather" if body.get_meta("resource") != "wood" else "Hold to fell", "seconds": float(thing.get("seconds", _data["seconds"])) / float(tool()["speed"]), "note": "",
			"resource": body.get_meta("resource"), "by_hand": false, "more": gets, "amount": roundi(int(body.get_meta("amount")) * (gets + more - 1.0)) }


## Completes what building.gd tells the interface about the thing under the crosshair.
func describe(body: Node3D, info: Dictionary) -> void:
	_job = {}
	if _armed():
		info["kind"] = "ground" # the button is for the weapon
		return
	_job = job(body)
	for key: String in ["verb", "note", "resource", "amount", "name"]:
		if _job.has(key):
			info[key] = _job[key]


## A weapon in the hands gets the button.
func _armed() -> bool:
	var thing: String = main.building.held_item()
	return thing != "" and not is_tool(thing) and main.building.item(thing).get("hand", false)


# --- Gathering --------------------------------------------------------------

## Call each physics frame with what is under the crosshair and can be reached, or null, and where the crosshair meets it.
## `free` is whether the button is there for this now.
func work(body: Node3D, at: Vector3, delta: float, free: bool) -> void:
	if Input.is_action_just_pressed("break_block"):
		_pressed = free
		_done = null
	elif not Input.is_action_pressed("break_block"):
		_pressed = false
		_done = null
	if _hud:
		_hud.set_rows("gathering", [["", "Put the %s away to gather" % main.building.item(main.building.held_item())["name"].to_lower(), 0, "", true]] if body != null and _armed() else [])
	var ready: bool = free and body != null and _job.get("note", "?") == ""
	_show_tool(ready and not _job["by_hand"], delta)
	if not ready or body == _done or body != _body and not _pressed or body == _body and not _pressed and not _picking:
		_stop()
		return
	if body != _body or _picking != _job["by_hand"]:
		_stop()
		_body = body
		_picking = _job["by_hand"]
		_chips = CHIPS * 0.6
		_begin()
	_hit = at
	_time += delta
	share = minf(share + delta / maxf(float(_job["seconds"]), 0.05), 1.0)
	_shake()
	if not _picking:
		main.player._model.point(at)
		_chips -= delta
		if _chips <= 0.0:
			_chips = CHIPS
			if main.effects:
				main.effects.part_loosened(at, _job["resource"])
	if share < 1.0:
		main.building.taking_down.emit(share)
		return
	var more: float = _job["more"]
	var by_hand := _picking
	_stop()
	_done = body
	main.building.harvest(body, at, more, by_hand)


func _begin() -> void:
	if _picking:
		main.player.play_action("place")
	else:
		_beam.set_color(Color.html(tool()["beam"]))
	_shaken.clear()
	for visual in _body.get_children():
		if visual is MeshInstance3D:
			_shaken.append(visual)


func _stop() -> void:
	if _body == null and share <= 0.0:
		return
	for visual: Variant in _shaken: # untyped, as the thing may be gone
		if is_instance_valid(visual):
			visual.rotation = Vector3.ZERO
	_shaken.clear()
	_body = null
	_picking = false
	share = 0.0
	main.building.taking_down.emit(0.0)


## It trembles more and more, around its foot.
func _shake() -> void:
	var much := (0.004 + 0.009 * share) * (0.5 if _picking else 1.0)
	var tilt := Vector3(sin(_time * 61.0), 0, sin(_time * 47.0 + 1.0)) * much
	for visual in _shaken:
		visual.rotation = tilt


## It comes to the hand by itself, except when something else is wanted there. For a part or food it only changes places
## while it works.
func _show_tool(wanted: bool, delta: float) -> void:
	var building: Node3D = main.building
	var works := _body != null and not _picking
	if works or wanted and building.selected < 0:
		_linger = LINGER if building.selected < 0 else 0.25
	else:
		_linger -= delta
	if building.in_use != "" and not is_tool(building.in_use):
		return
	building.in_use = tool()["id"] if _linger > 0.0 and not _armed() else ""


func _process(_delta: float) -> void:
	if _body == null or _picking or not is_instance_valid(_body):
		return
	var held: Node3D = main.player._model.tool_node()
	if held and held.mesh != null and is_tool(main.creatures._tool):
		_beam.shine(held.global_transform * Shapes.TIP, _hit)


# --- Saving -----------------------------------------------------------------

## The tool lies in the inventory, and the fruit belongs to the world.
func save_data() -> Dictionary:
	return {}


## Homes from before the tool get their first one.
func load_data(_saved: Dictionary) -> void:
	tidy()
