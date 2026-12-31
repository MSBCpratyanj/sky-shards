extends Node3D
## The guardians of the ruins, and the last one over the spire. They are calmed, never killed, and all
## six in a different way (scripts/guardians/). One is awake at a time. Losing costs nothing: the court
## is put in order and it sleeps again. What was calmed is a fact in progress.gd; here only the failed
## tries are kept, because after two of them a guardian becomes gentler.

signal calmed(id: String)
signal withdrew(id: String) ## the player fled, fell or was knocked out; it can be tried again

const Save = preload("res://scripts/saves/save_game.gd")
const Body = preload("res://scripts/guardians/body.gd")
const Encounter = preload("res://scripts/guardians/encounter.gd")
const FIGHTS := {
	"grove": preload("res://scripts/guardians/grove.gd"),
	"quarry": preload("res://scripts/guardians/quarry.gd"),
	"marsh": preload("res://scripts/guardians/marsh.gd"),
	"hollow": preload("res://scripts/guardians/hollow.gd"),
	"storm": preload("res://scripts/guardians/storm.gd"),
	"skyheart": preload("res://scripts/guardians/skyheart.gd"),
}
const PATH := "res://data/guardians.json"
const AWAY := 14.0 ## metres beyond the court at which it lets go of the player
const PATIENCE := 3.0 ## seconds
const GENTLE_AFTER := 2 ## failed tries

var main: Node
var rules := {}
var tries := {} ## id -> failed tries since it was last calmed
var fight: Encounter ## the one that runs, or null

var _away := 0.0
var _island: Node3D # the ruin; when it moves the court moves with it
var _place := Transform3D.IDENTITY
var _sleepers := {} # id -> Array of WeakRef


func setup(game: Node) -> void:
	main = game
	rules = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	for id: String in FIGHTS:
		if not rules.get("guardians", {}).has(id):
			push_error("Guardians: %s is missing in %s" % [id, PATH])


func _ready() -> void:
	if main.player:
		main.player.died.connect(_lost)
		main.player.fell.connect(_lost)


func _exit_tree() -> void:
	Body.wait_for_all()


# --- For the ruins ----------------------------------------------------------

## Wakes a guardian in its arena: `place` is the middle of a flat court, `radius` its size, -z leads
## to the entrance.
func awaken(id: String, place: Transform3D, radius: float) -> void:
	if busy() or not FIGHTS.has(id):
		return
	place = place.orthonormalized()
	fight = FIGHTS[id].new()
	fight.setup(main, id, rules["guardians"][id].merged(rules["all"]), radius, int(tries.get(id, 0)) >= GENTLE_AFTER)
	fight.transform = global_transform.affine_inverse() * place
	_wake_place(id, place, radius)
	_island = main.ruins.of(id) if main.ruins else null
	if _island and _island.global_position.distance_to(place.origin) > 2.0:
		_island = null
	_place = _island.global_transform.affine_inverse() * place if _island else place
	fight.won.connect(_won)
	fight.over.connect(_over)
	_away = 0.0
	add_child(fight)
	_show_sleepers(id, false)


func busy() -> bool:
	return fight != null


## A still shape of a guardian for the place where it sleeps, looking towards -z. It
## hides by itself while the guardian is awake, and once calmed its eyes are softly lit. The place
## itself has to stop people from walking through it.
func sleeper(id: String) -> Node3D:
	var statue := Body.new()
	statue.name = "Sleeper"
	if not FIGHTS.has(id):
		return statue
	Body.prepare(id)
	statue.setup(id, true)
	if not _sleepers.has(id):
		_sleepers[id] = []
	_sleepers[id].append(weakref(statue))
	statue.set_meta("dressed", false)
	statue.tree_entered.connect(_dress.bind(statue), CONNECT_ONE_SHOT)
	return statue


# --- Sleepers ---------------------------------------------------------------

func _dress(statue: Body) -> void:
	while not Body.is_ready(statue.id):
		await get_tree().process_frame
		if not is_instance_valid(statue):
			return
	statue.dress()
	statue.set_meta("dressed", true)
	statue.light_eyes(main.progress != null and main.progress.has("guardian " + statue.id))


func _statues(id: String) -> Array[Body]:
	var list: Array[Body] = []
	for ref: WeakRef in _sleepers.get(id, []):
		var statue: Object = ref.get_ref()
		if statue != null and is_instance_valid(statue):
			list.append(statue)
	return list


func _show_sleepers(id: String, on: bool) -> void:
	for statue in _statues(id):
		statue.visible = on
		if on and statue.get_meta("dressed"):
			statue.light_eyes(main.progress.has("guardian " + id))


## It gets up where its sleeping shape lies, or else at the back of the court.
func _wake_place(id: String, place: Transform3D, radius: float) -> void:
	fight.home = Vector3(0, 0, radius * 0.66) if id != "skyheart" else Vector3(0, 7.7, 0)
	for statue in _statues(id):
		if statue.is_inside_tree():
			var at := place.affine_inverse() * statue.global_transform
			if at.origin.length() < radius + 6.0:
				fight.home = at.origin
				fight.home_yaw = at.basis.get_euler().y
				return


# --- While one is awake -----------------------------------------------------

func _physics_process(delta: float) -> void:
	if fight == null:
		return
	if _island and is_instance_valid(_island):
		fight.global_transform = _island.global_transform * _place
	var away: float = fight.to_local(main.player.global_position).length()
	_away = _away + delta if away > fight.radius + AWAY else 0.0
	if _away > PATIENCE:
		_lost()


func _lost() -> void:
	if fight != null:
		fight.give_up()


func _won() -> void:
	var id := fight.id
	tries.erase(id)
	if main.progress.mark("guardian " + id):
		main.progress.note("guardians")
		main.progress.find_record("guardian_1")
		main.progress.find_record(id + "_5")
	main.progress.message.emit(fight.info["say"]["calm"])


func _over(calm: bool) -> void:
	var id := fight.id
	fight.queue_free()
	fight = null
	_show_sleepers(id, true)
	if calm:
		calmed.emit(id)
		return
	tries[id] = int(tries.get(id, 0)) + 1
	main.progress.message.emit(rules["all"]["asleep_gentle" if tries[id] >= GENTLE_AFTER else "asleep"])
	withdrew.emit(id)


# --- Saving -----------------------------------------------------------------

## An encounter is not kept: after loading the guardian sleeps.
func save_data() -> Dictionary:
	return { "tries": tries }


func load_data(data: Dictionary) -> void:
	if fight != null:
		fight.show_bar("")
		var id := fight.id
		fight.queue_free()
		fight = null
		_show_sleepers(id, true)
	tries = {}
	if data.get("tries") is Dictionary:
		for id: Variant in data["tries"]:
			if id is String and FIGHTS.has(id):
				tries[id] = clampi(int(Save.number(data["tries"][id], 0)), 0, 99)
	for id: String in _sleepers: # facts may have been loaded just now
		for statue in _statues(id):
			if statue.get_meta("dressed"):
				statue.light_eyes(main.progress.has("guardian " + id))
