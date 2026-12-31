extends MeshInstance3D
## The fruit that hangs in the crown of a tree. It is picked without harming the tree and grows back; felling the tree
## gives what hangs on it. Which trees bear fruit, and which one, follows from their name in the saves (see prop_key()
## in world.gd) and from data/fruits.json, so nothing on the islands changes its place and nothing has to be saved but
## the time until the fruit is back. Models of the fruit are in fruit_shapes.gd.
##
## The body of the tree has this node in its meta "fruit". The body itself has no ripe(): that is how a bush is known.

const Props = preload("res://scripts/world/world_props.gd")
const Shapes = preload("res://scripts/gathering/fruit_shapes.gd")

const PATH := "res://data/fruits.json"
const SEEN := 40.0 ## metres; further away the trees are drawn in groups, without fruit

var left := 0.0 ## seconds until there is fruit again, 0 = ripe
var fruit := {} ## what fruits.json says about it
var amount := 1

static var _data := {}
static var _meshes := {} ## [mesh of the tree, id] -> its fruit


static func data() -> Dictionary:
	if _data.is_empty():
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if read is Dictionary:
			_data = read
		else:
			push_error("Fruit: cannot read " + PATH)
			_data = { "share": 0, "trees": [], "regrow": 420, "fruits": [], "islands": {} }
	return _data


static func is_fruit(id: String) -> bool:
	return data()["fruits"].any(func(one: Dictionary) -> bool: return one["id"] == id)


## What grows back on this body: the bush itself, the fruit of a tree, or null.
static func of(body: Node) -> Node:
	if body.has_method("ripe"):
		return body
	return body.get_meta("fruit") if body.has_meta("fruit") else null


## The fruit that a tree with this name bears, or {}.
static func choose(title: String, key: String) -> Dictionary:
	if not title in data()["trees"]:
		return {}
	var luck := absi(hash("fruit " + key))
	if luck % 100 >= int(data()["share"]):
		return {}
	var chances: Dictionary = data()["islands"].get(key.get_slice(" ", 0), {})
	var total := 0
	for id: String in chances:
		total += int(chances[id])
	if total <= 0:
		return {}
	var pick := luck / 100 % total
	for one: Dictionary in data()["fruits"]:
		pick -= int(chances.get(one["id"], 0))
		if pick < 0:
			return one
	return {}


## Hangs fruit into a tree made by make_prop() in world.gd, if one with this name bears any.
static func hang(body: Node3D, key: String) -> void:
	var made: Array = body.get_meta("made")
	var kind := choose(made[1], key)
	if kind.is_empty() or not made[3].has("crown"):
		return
	var crop := new()
	crop.name = "Fruit"
	crop.fruit = kind
	crop.amount = lerpf(kind["least"], kind["most"] + 0.99, (absi(hash(key)) % 97) / 97.0)
	var place := [made[3]["near"], kind["id"]]
	if not _meshes.has(place):
		_meshes[place] = Shapes.crown(kind, made[3]["crown"], absi(hash(place[1])) + made[3]["crown"].size())
	crop.mesh = _meshes[place]
	crop.scale = (body.get_child(0) as Node3D).scale
	crop.cast_shadow = SHADOW_CASTING_SETTING_OFF
	crop.visibility_range_end = SEEN
	crop.set_process(false)
	body.add_child(crop)
	body.set_meta("fruit", crop)
	body.set_meta("display_name", kind["tree"])


func ripe() -> bool:
	return left <= 0.0


func pick(seconds := INF) -> void:
	left = clampf(seconds, 0.0, float(data()["regrow"]))
	set_process(left > 0.0)
	_show()


func _process(delta: float) -> void:
	left = maxf(left - delta, 0.0)
	_show()
	if ripe():
		set_process(false)


## The fruit appears in the last third of the time and swells.
func _show() -> void:
	var grown := clampf(1.0 - left / (float(data()["regrow"]) * 0.33), 0.0, 1.0)
	visible = grown > 0.02
	material_override = Shapes.growing(grown)
