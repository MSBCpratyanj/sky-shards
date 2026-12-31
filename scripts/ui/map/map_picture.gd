extends Node2D
## One island on the map (hud_map.gd): its ground, trees and mist, 1 unit = 1 metre, turned like the island itself.
##
## The ground is painted by shaders/ui/map_island.gdshader from the pictures that land.gd has anyway (what lies where, which
## way it leans), so only the water has to be prepared. That and the streams are made in a thread by start(); finish()
## puts them together. What is known of the island comes from atlas.gd.

const Style = preload("res://scripts/ui/hud_style.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Land = preload("res://scripts/world/land.gd")
const Biomes = preload("res://scripts/biomes/biomes.gd")
const SAND := Color(0.93, 0.78, 0.52)
const LAVA := Color(1.0, 0.46, 0.16)
const ICE := Color(0.66, 0.88, 0.97)

const SHADERS := { "map_island": preload("res://shaders/ui/map_island.gdshader"), "map_fog": preload("res://shaders/ui/map_fog.gdshader") }
const ROOM := 62.0 ## metres around the island for the cliff and the haze
const RAISE := 1.3 ## trees are drawn a little larger than they are
## The colour of an island as a whole, mixed into its grass and rock. Others stay as their land says.
const TONES := { "home": Color(0.50, 0.68, 0.34), "grove": Color(0.30, 0.60, 0.33), "quarry": Color(0.72, 0.64, 0.34), "marsh": Color(0.36, 0.56, 0.46),
	"hollow": Color(0.44, 0.50, 0.58), "storm": Color(0.42, 0.54, 0.62) }
const STONES := { "home": Color(0.66, 0.62, 0.70), "grove": Color(0.60, 0.62, 0.60), "quarry": Color(0.84, 0.66, 0.52), "marsh": Color(0.56, 0.60, 0.62),
	"hollow": Color(0.55, 0.47, 0.72), "storm": Color(0.50, 0.54, 0.72) }
## What stands there, by its name: shape, colours, radius in metres.
const LOOKS := {
	"Elder Tree": ["crown", [Color(0.30, 0.58, 0.34), Color(0.36, 0.62, 0.30), Color(0.25, 0.52, 0.38)], 6.6],
	"Mist Willow": ["crown", [Color(0.50, 0.70, 0.58), Color(0.42, 0.64, 0.60)], 3.6],
	"Bloomwood Tree": ["crown", [Color(0.96, 0.56, 0.70), Color(1.0, 0.62, 0.32), Color(0.70, 0.58, 0.96), Color(0.86, 0.50, 0.76), Color(1.0, 0.56, 0.46)], 2.6],
	"Broadleaf Tree": ["crown", [Color(0.45, 0.70, 0.30), Color(0.32, 0.62, 0.38), Color(0.60, 0.74, 0.30)], 3.0],
	"Skypine": ["pine", [Color(0.16, 0.44, 0.38), Color(0.20, 0.50, 0.40)], 2.5],
	"Glowberry Bush": ["crown", [Color(0.88, 0.42, 0.38)], 1.1],
	"Skystone Boulder": ["stone", [Color(0.74, 0.71, 0.84), Color(0.66, 0.63, 0.76)], 1.2],
	"Great Skystone": ["stone", [Color(0.72, 0.68, 0.82)], 2.1],
	"Lumen Crystal": ["crystal", [Color(0.40, 0.95, 1.0), Color(1.0, 0.52, 0.90), Color(0.46, 0.78, 1.0), Color(0.82, 0.55, 1.0)], 1.4],
	"Great Lumen Crystal": ["crystal", [Color(0.40, 0.95, 1.0), Color(1.0, 0.52, 0.90)], 2.4],
	"Storm Crystal": ["crystal", [Color(0.66, 0.82, 1.0), Color(1.0, 0.95, 0.60)], 3.0],
}
const NEEDLE := ["stone", [Color(0.58, 0.60, 0.78)], 3.0]
const BRIDGE := ["bridge", [Color(0.74, 0.52, 0.32)], 5.4]
const ORDER: Array[String] = ["bridge", "stone", "crystal", "pine", "crown"]
const SHAPES := {
	"crown": '<ellipse cx="38" cy="40" rx="23" ry="22" fill="#0a1230" opacity="0.42"/><path d="M30 6 Q42 4 46 13 Q57 17 54 28 Q58 40 46 44 Q40 54 29 50 Q16 54 12 43 Q2 38 7 27 Q4 14 17 12 Q22 5 30 6Z" fill="#c9c9c9" stroke="#3c3c50" stroke-width="2.6"/><path d="M27 11 Q38 9 42 17 Q48 23 42 30 Q34 37 24 33 Q12 34 13 24 Q14 13 27 11Z" fill="#ffffff"/>',
	"pine": '<ellipse cx="39" cy="41" rx="20" ry="19" fill="#0a1230" opacity="0.42"/><path d="M30 3 L36 14 L48 9 L46 21 L58 26 L48 33 L52 46 L39 44 L32 57 L25 45 L11 49 L14 36 L2 30 L14 23 L11 10 L24 14Z" fill="#c4c4c4" stroke="#33384a" stroke-width="2.6" stroke-linejoin="round"/><path d="M29 14 L33 21 L41 19 L39 27 L45 31 L36 33 L31 42 L26 33 L17 34 L20 27 L16 20 L25 21Z" fill="#ffffff"/>',
	"stone": '<path d="M16 48 L28 58 L52 54 L60 38 L48 26Z" fill="#0a1230" opacity="0.42"/><path d="M10 40 L14 18 L31 7 L49 16 L53 37 L38 50 L20 50Z" fill="#a9a9a9" stroke="#34344a" stroke-width="3" stroke-linejoin="round"/><path d="M14 18 L31 7 L49 16 L33 27 L18 30Z" fill="#ffffff"/>',
	"crystal": '<path d="M28 52 L46 60 L58 42 L44 34Z" fill="#0a1230" opacity="0.42"/><path d="M30 3 L48 26 L36 54 L22 54 L11 26Z" fill="#b9b9b9" stroke="#1c2c4a" stroke-width="3.4" stroke-linejoin="round"/><path d="M30 3 L11 26 L25 31Z" fill="#ffffff"/><path d="M11 26 L25 31 L24 54 L22 54Z" fill="#e4e4e4"/>',
	"bridge": '<path d="M24 4 H40 V60 H24Z" fill="#ffffff" stroke="#3a2416" stroke-width="3"/><path d="M24 13 H40 M24 22 H40 M24 31 H40 M24 40 H40 M24 49 H40" stroke="#3a2416" stroke-width="2.4" opacity="0.7"/>',
}

static var _shapes := {}

var id := ""
var land: Land
var island: Node3D
var done := false ## there is something to see
var veiled := false ## not discovered yet
var looks := LOOKS ## with those of its biome

var _atlas: Node
var _task := -1
var _wet: Image
var _streams: Array[Array] = [] ## arrays of meshes, made in the thread
var _ground: ColorRect
var _things: Node2D
var _dabs := {}
var _mist: ColorRect
var _known: ImageTexture
var _version := -1
var _state := ""


func setup(atlas: Node, island_id: String) -> void:
	_atlas = atlas
	id = island_id
	island = atlas.island(id)
	land = atlas.land(id)
	visible = false
	if _is_outer():
		looks = LOOKS.duplicate()
		looks.merge(Biomes.looks(island.info["biome"]), true)


func _is_outer() -> bool:
	return id != "home" and island.outer


# --- Making it --------------------------------------------------------------

func start() -> void:
	if _task < 0 and not done:
		_task = WorkerThreadPool.add_task(_prepare.bind(land.cells, land.half, land._heights, land._wet.duplicate(true), land._levels), false, "Map of " + id)


## Whether the thread is ready, so that finish() does not wait.
func ready_to_finish() -> bool:
	return _task >= 0 and WorkerThreadPool.is_task_completed(_task)


func finish() -> void:
	if done:
		return
	start()
	_join()
	var side := maxf(land.radius * 2.0, land.map_size) + ROOM * 2.0
	var rims := ImageTexture.create_from_image(_floats(land._rims, land._rims.size(), 1))
	var look := Props.material("land", id)
	var tone: Color = TONES.get(id, _hue(land.meta.get("look", {}).get("grass_hue", [0.7, 1.2, 0.4]), 0.30))
	var stone: Color = STONES.get(id, Color(0.62, 0.58, 0.66))
	if _is_outer():
		tone = Color(island.info.get("tone", tone))
		stone = Color(island.info.get("stone", stone))
	var tint: Array = land.meta.get("look", {}).get("earth_tint", [1.22, 1.0, 0.76])
	_ground = _sheet(side, "map_island", { "splat_map": look.get_shader_parameter("splat_map"), "extra_map": look.get_shader_parameter("extra_map"), "map_size": land.map_size,
		"height_map": ImageTexture.create_from_image(_floats(land._heights, land.cells + 1, land.cells + 1)), "water_map": ImageTexture.create_from_image(_wet), "rim_map": rims,
		"side": side, "drop": clampf(land.depth * 0.42, 18.0, 46.0), "grass": _plain(tone), "moss": _plain(tone.lerp(Color(0.22, 0.44, 0.40), 0.45)),
		"earth": _plain(Color(0.86, 0.72, 0.54).lerp(_hue(tint, 0.42), 0.35)), "rock": _plain(stone) })
	_things = Node2D.new()
	add_child(_things)
	for arrays: Array in _streams:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var node := MeshInstance2D.new()
		node.mesh = mesh
		_things.add_child(node)
	for shape in ORDER:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_2D
		many.use_colors = true
		var quad := QuadMesh.new()
		quad.size = Vector2(2, -2)
		many.mesh = quad
		var node := MultiMeshInstance2D.new()
		node.multimesh = many
		node.texture = _shape(shape)
		node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_things.add_child(node)
		_dabs[shape] = many
	var bytes: PackedByteArray = _atlas.known(id)
	var count: int = _atlas.across(id)
	_known = ImageTexture.create_from_image(Image.create_from_data(count, count, false, Image.FORMAT_L8, bytes))
	_mist = _sheet(side, "map_fog", { "known_map": _known, "rim_map": rims, "known_size": count * float(_atlas.CELL), "side": side })
	_wet = null
	_streams.clear()
	done = true
	visible = true


func _sheet(side: float, shader: String, values: Dictionary) -> ColorRect:
	var sheet := ColorRect.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.size = Vector2(side, side)
	sheet.position = -sheet.size * 0.5
	var material_ := ShaderMaterial.new()
	material_.shader = SHADERS[shader]
	material_.set_shader_parameter("noise_map", Props.macro_texture())
	for key: String in values:
		material_.set_shader_parameter(key, values[key])
	sheet.material = material_
	add_child(sheet)
	return sheet


static func _plain(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)


## A tint of the 3D ground as it looks on paper.
static func _hue(tint: Array, light: float) -> Color:
	return Color(tint[0] * light, tint[1] * light, tint[2] * light).linear_to_srgb()


static func _floats(values: PackedFloat32Array, wide: int, high: int) -> Image:
	var image := Image.create_from_data(wide, high, false, Image.FORMAT_RF, values.to_byte_array())
	image.convert(Image.FORMAT_RH) # which every renderer can blend
	return image


## Makes the pictures of trees and stones, so that the first opening does not wait for them.
static func warm() -> void:
	for shape: String in ORDER:
		_shape(shape)


static func _shape(shape: String) -> Texture2D:
	if not _shapes.has(shape):
		var image := Image.new()
		if image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">%s</svg>' % SHAPES[shape], 1.5) != OK:
			push_error("Map: bad shape " + shape)
		image.generate_mipmaps()
		_shapes[shape] = ImageTexture.create_from_image(image)
	return _shapes[shape]


## In a thread: touches nothing but its arguments, the file and the two results.
func _prepare(cells: int, half: float, heights: PackedFloat32Array, waters: Array, drawn: PackedFloat32Array) -> void:
	var bytes := PackedByteArray()
	bytes.resize((cells + 1) * (cells + 1) * 2)
	for water: Dictionary in waters:
		var box: Rect2 = water["box"]
		var level: float = water["level"]
		for iz in range(maxi(int(box.position.y + half), 0), mini(int(box.end.y + half), cells) + 1):
			for ix in range(maxi(int(box.position.x + half), 0), mini(int(box.end.x + half), cells) + 1):
				var i := iz * (cells + 1) + ix
				if heights[i] < level and is_equal_approx(drawn[i], level):
					bytes[i * 2] = 255
					bytes[i * 2 + 1] = int(clampf((level - heights[i]) / 3.0, 0.0, 1.0) * 255.0)
	_wet = Image.create_from_data(cells + 1, cells + 1, false, Image.FORMAT_RG8, bytes)
	_wet.generate_mipmaps()
	_read_streams()


## Running water, from the file of the island: land.gd forgets it once everything is built.
func _read_streams() -> void:
	var file := FileAccess.open(Land.FOLDER + id + ".land", FileAccess.READ)
	if file == null:
		return
	file.seek(4)
	var size := file.get_32()
	var meta: Dictionary = JSON.parse_string(file.get_buffer(size).get_string_from_utf8())
	for one: Dictionary in meta["falls"]:
		var parts := {}
		for part: String in ["v", "i", "c"]:
			var entry: Array = meta["blobs"][one["key"] + part]
			file.seek(8 + size + int(entry[0]))
			parts[part] = file.get_buffer(int(entry[1])).decompress(int(entry[2]), FileAccess.COMPRESSION_DEFLATE)
		var points: PackedVector3Array = parts["v"].to_vector3_array()
		var foam: PackedColorArray = parts["c"].to_color_array()
		var colors := PackedColorArray()
		colors.resize(points.size())
		for i in points.size():
			points[i] = Vector3(points[i].x, points[i].z, 0.0)
			colors[i] = { "lava": LAVA, "sand": SAND }[one["look"]] if one.has("look") else Color(0.36, 0.76, 0.84).lerp(Color(0.92, 0.98, 1.0), clampf(foam[i].r * 0.8, 0.0, 0.8)) if i < foam.size() else Color(0.36, 0.76, 0.84)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = parts["i"].to_int32_array()
		_streams.append(arrays)
	for one: Dictionary in meta.get("crusts", []):
		var parts := {}
		for part: String in ["v", "i"]:
			var entry: Array = meta["blobs"][one["key"] + part]
			file.seek(8 + size + int(entry[0]))
			parts[part] = file.get_buffer(int(entry[1])).decompress(int(entry[2]), FileAccess.COMPRESSION_DEFLATE)
		var points: PackedVector3Array = parts["v"].to_vector3_array()
		var colors := PackedColorArray()
		for i in points.size():
			points[i] = Vector3(points[i].x, points[i].z, 0.0)
			colors.append(LAVA if one["look"] == "lava" else ICE)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = parts["i"].to_int32_array()
		_streams.append(arrays)


func _join() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _exit_tree() -> void:
	_join()


# --- How it is now ----------------------------------------------------------

## Where it lies and what is known of it. `loose` are the things on it that land_field.gd does not keep.
func refresh(loose: Array) -> void:
	if not done:
		return
	position = Vector2(island.global_position.x, island.global_position.z)
	rotation = -island.global_basis.get_euler().y
	for sheet: ColorRect in [_ground, _mist]:
		sheet.material.set_shader_parameter("turn", rotation)
	veiled = not _atlas.discovered(id)
	_ground.visible = not veiled
	_things.visible = not veiled
	_mist.material.set_shader_parameter("hidden", float(veiled))
	if _version != _atlas.version(id):
		_version = _atlas.version(id)
		var count: int = _atlas.across(id)
		_known.update(Image.create_from_data(count, count, false, Image.FORMAT_L8, _atlas.known(id)))
	_mist.visible = veiled or _atlas.known(id).has(0)
	if veiled:
		return
	var gone := 0
	for item in land.field.items:
		gone += int(item["state"] == land.field.GONE)
	var state := "%.1f %d %d" % [rotation, gone, loose.size()]
	if state != _state:
		_state = state
		_plant(loose)


## The size of a point of the screen in metres.
func set_pixel(metres: float) -> void:
	if done:
		_ground.material.set_shader_parameter("pixel", metres)
		_mist.material.set_shader_parameter("pixel", metres)


func _plant(loose: Array) -> void:
	var rows := {}
	for shape in ORDER:
		rows[shape] = PackedFloat32Array()
	for item in land.field.items:
		if item["state"] == land.field.GONE:
			continue
		var kind: Array = item["kind"]
		var look: Array = looks.get(kind[1], [])
		if look.is_empty():
			var contact: float = item["variant"]["contact"]
			look = BRIDGE if contact < 0.5 else (NEEDLE if contact > 2.0 else [])
		if not look.is_empty() and rows.has(look[0]):
			var at: Vector3 = item["at"].origin
			_dab(rows[look[0]], look, at, item["size"], item["turn"])
	for thing: Array in loose:
		if looks.has(thing[0]) and rows.has(looks[thing[0]][0]):
			_dab(rows[looks[thing[0]][0]], looks[thing[0]], thing[1], 1.0, 0.0)
	for shape in ORDER:
		var many: MultiMesh = _dabs[shape]
		many.instance_count = 0
		many.instance_count = rows[shape].size() / 12
		if many.instance_count > 0:
			many.buffer = rows[shape]


func _dab(row: PackedFloat32Array, look: Array, at: Vector3, size: float, turn: float) -> void:
	var luck := absi(hash(Vector2i(roundi(at.x * 10.0), roundi(at.z * 10.0))))
	var color: Color = look[1][luck % look[1].size()]
	color = color.lightened(0.10 * (luck / 7 % 10) / 10.0) if luck % 2 == 0 else color.darkened(0.12 * (luck / 7 % 10) / 10.0)
	var reach: float = look[2] * size * (1.0 if look == BRIDGE else RAISE)
	var x := Vector2.from_angle(-turn if look == BRIDGE else -rotation) * reach # the shadow falls the same way everywhere
	var y := x.orthogonal() * -1.0
	row.append_array([x.x, y.x, 0.0, at.x, x.y, y.y, 0.0, at.z, color.r, color.g, color.b, 1.0])
