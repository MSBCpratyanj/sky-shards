extends Node3D
## Two islands that fit together help each other as soon as both are docked, restored, and their
## ruins are open. Which pairs and what they give is in data/resonance.json. Nothing is saved: it all
## follows from facts and from where the islands are.

signal woke(pair: Dictionary)

const PATH := "res://data/resonance.json"
const STEPS := 28

var pairs: Array = []
var rules: Dictionary = {}

var _main: Node
var _arcs: Array[MeshInstance3D] = []


func setup(game: Node) -> void:
	_main = game
	rules = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	pairs = rules["pairs"]


func _ready() -> void:
	for pair: Dictionary in pairs:
		var node := MeshInstance3D.new()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		var look := StandardMaterial3D.new()
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		look.cull_mode = BaseMaterial3D.CULL_DISABLED
		look.albedo_color = Color(Color.html(pair["color"]), 0.32)
		node.material_override = look
		add_child(node)
		_arcs.append(node)
	if _main.anchor:
		_main.anchor.docked.connect(func(_island: Node3D, _seam: PackedVector3Array) -> void: check())
	_main.progress.changed.connect(check)


## What an island still lacks, or "".
func missing(id: String) -> String:
	if not _main.discovery.island(id).docked:
		return "not at home yet"
	if not _main.progress.has("restored " + id):
		return "not restored yet"
	if not _main.progress.has("puzzle " + id):
		return "its ruin is closed"
	return ""


func awake(pair: Dictionary) -> bool:
	return missing(pair["islands"][0]) == "" and missing(pair["islands"][1]) == ""


func strength() -> float:
	return (1.0 + _main.progress.bonus("resonance")) * (1.0 + (float(rules["after_skyheart"]) if _main.progress.has("skyheart") else 0.0))


## Source of bonuses for progress.gd. Each pair counts once.
func bonus(key: String) -> float:
	if key == "resonance":
		return 0.0
	var sum := 0.0
	for pair: Dictionary in pairs:
		if pair["gives"].has(key) and awake(pair):
			sum += float(pair["gives"][key])
	return sum * strength() if sum > 0.0 else 0.0


## After docking, restoring or loading: shows the arcs and tells about new ones.
func check() -> void:
	var count := 0
	for i in pairs.size():
		var pair: Dictionary = pairs[i]
		var on := awake(pair)
		if on:
			count += 1
			if not _arcs[i].visible:
				_arcs[i].mesh = _arc(pair)
			if _main.progress.mark("resonance " + "+".join(PackedStringArray(pair["islands"]))):
				for id: String in pair["islands"]:
					_main.progress.mark("resonant " + id)
				_main.progress.learn_once("resonance " + pair["name"], 15)
				_main.progress.notice.emit("island", "Resonance: " + pair["name"], pair["about"])
				woke.emit(pair)
		_arcs[i].visible = on
	if count > 0:
		_main.progress.reach("resonance any", count)


## A ribbon of light from core to core, high over home.
func _arc(pair: Dictionary) -> ArrayMesh:
	var ends := []
	for id: String in pair["islands"]:
		var ruin: Node3D = _main.ruins.of(id)
		ends.append(ruin.to_global(ruin.CORE + Vector3.UP * 2.6))
	var from: Vector3 = ends[0]
	var to: Vector3 = ends[1]
	var points := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in STEPS + 1:
		var t := float(i) / STEPS
		var at := from.lerp(to, t) + Vector3.UP * sin(t * PI) * (12.0 + from.distance_to(to) * 0.16)
		var way := (to - from).normalized().cross(Vector3.UP)
		var wide := 0.10 + 0.22 * sin(t * PI)
		for side: Vector3 in [way * wide, -way * wide, Vector3.UP * wide, Vector3.DOWN * wide]:
			points.append(at + side)
		if i > 0:
			var a := (i - 1) * 4
			indices.append_array([a, a + 1, a + 5, a, a + 5, a + 4, a + 2, a + 3, a + 7, a + 2, a + 7, a + 6])
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh
