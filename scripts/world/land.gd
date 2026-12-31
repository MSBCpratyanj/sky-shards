extends Node3D
## A large island from assets/world/<id>.land (made by tools/world). The ground is cut into chunks of 32 m with four
## levels of detail; below hang the rocks. The ground gets its colours from pictures (splat, extra), not from its
## vertices, so far chunks with few triangles look the same as near ones.
##
## Chunks with caves in them ("deep") have a mesh with its own normals and colours.
##
## The node that carries it is the body for the collisions, so an island that moves takes everything along.
## Home is there at once (settle). Another island first shows a simple version of itself (begin) and is completed in
## small steps when somebody comes near (complete), so that the game does not stutter.

signal completed

const Props = preload("res://scripts/world/world_props.gd")
const Field = preload("res://scripts/world/land_field.gd")
const Flora = preload("res://scripts/world/land_flora.gd")

const Mats = preload("res://scripts/core/materials.gd")

const FOLDER := "res://assets/world/"
const LAYERS: Array[String] = ["grass", "moss", "dirt", "rock"] ## keys of `look` that name a texture, such as "sand"
const CHUNK := 32
const Gfx = preload("res://scripts/core/gfx.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const REACH: Array[float] = [52.0, 104.0, 210.0, 0.0] ## how far each level of detail is used
const MAP_TOO_LOW := -1000.0
const STEP_MSEC := 4.0 ## time per frame for completing an island
const COARSE := 170.0 ## metres from the shore from which the simple version is enough

var id := ""
var meta: Dictionary
var radius := 0.0
var depth := 0.0
var half := 0.0
var cells := 0
var field: Field
var flora: Flora
var grass: Node3D
var ground_map: ImageTexture ## r height, g grass, b moss: for the grass
var map_size := 0.0

var _bytes: PackedByteArray
var _start := 0
var _heights: PackedFloat32Array
var _rims: PackedFloat32Array
var _splat: Image
var _extra: Image
var _density: PackedByteArray
var _wet: Array[Dictionary] = [] ## { level, box } of the still waters
var _levels := PackedFloat32Array() ## of the water that is drawn above each point of the 1 m grid, or MAP_TOO_LOW
var _hot := PackedFloat32Array() ## the same for lava, see land_lava.gd; empty where there is none
var _far_shell: ArrayMesh
var streams := PackedVector3Array() ## places every few metres where water runs, for sound.gd
var falls := PackedVector3Array() ## the same where it falls over the shore
var _covered: Callable
var _cover: Image ## white, black under buildings
var _cover_map: ImageTexture
var _cover_new := false
var done := false ## everything is there
var pace := STEP_MSEC ## milliseconds of a frame that completing it may take; more while nobody sees it
var _body: CollisionObject3D
var _plants: Dictionary
var _jobs: Array[Callable] = []
var _working := false
var _ground: PackedByteArray ## of the ground map while it is made
var _mossy: PackedByteArray
var _near: Node3D ## what is only drawn from close by
var _simple: Array[MeshInstance3D] = []
var _dark: PackedByteArray ## how dark it is in the caves, every 4 m
var _dark_from := Vector3.ZERO
var _dark_size := Vector3i.ZERO


static func exists(island: String) -> bool:
	return FileAccess.file_exists(FOLDER + island + ".land")


## Reads the file. Heights and outline can be asked for after this.
func open(island: String) -> void:
	id = island
	name = "Land"
	_bytes = FileAccess.get_file_as_bytes(FOLDER + island + ".land")
	var size := _bytes.decode_u32(4)
	meta = JSON.parse_string(_bytes.slice(8, 8 + size).get_string_from_utf8())
	_start = 8 + size
	radius = meta["radius"]
	depth = meta["depth"]
	half = meta["half"]
	cells = int(meta["cells"])
	map_size = float(cells + 1)
	_heights = blob("heights").to_float32_array()
	_rims = blob("rims").to_float32_array()
	_density = blob("grass")
	_splat = Image.create_from_data(cells + 1, cells + 1, false, Image.FORMAT_RGBA8, blob("splat"))
	_extra = Image.create_from_data(cells + 1, cells + 1, false, Image.FORMAT_RGBA8, blob("extra"))


func blob(key: String) -> PackedByteArray:
	var entry: Array = meta["blobs"][key]
	if int(entry[2]) == 0:
		return PackedByteArray()
	var from := _start + int(entry[0])
	return _bytes.slice(from, from + int(entry[1])).decompress(int(entry[2]), FileAccess.COMPRESSION_DEFLATE)


# --- Questions --------------------------------------------------------------

func height_at(x: float, z: float) -> float:
	var gx := clampf(x + half, 0.0, cells - 0.001)
	var gz := clampf(z + half, 0.0, cells - 0.001)
	var ix := int(gx)
	var iz := int(gz)
	var i := iz * (cells + 1) + ix
	var tx := gx - ix
	return lerpf(lerpf(_heights[i], _heights[i + 1], tx), lerpf(_heights[i + cells + 1], _heights[i + cells + 2], tx), gz - iz)


func rim(angle: float) -> float:
	var at := fposmod(angle, TAU) / TAU * _rims.size()
	var i := int(at) % _rims.size()
	return lerpf(_rims[i], _rims[(i + 1) % _rims.size()], at - floorf(at))


func inside(x: float, z: float, margin := 0.0) -> bool:
	return sqrt(x * x + z * z) < rim(atan2(z, x)) - margin


func normal_at(x: float, z: float, reach := 0.5) -> Vector3:
	return Vector3(height_at(x - reach, z) - height_at(x + reach, z), reach * 2.0, height_at(x, z - reach) - height_at(x, z + reach)).normalized()


## Height of the water above this point, or far below if it is dry.
func water_at(x: float, z: float) -> float:
	for one in _wet:
		if one["box"].has_point(Vector2(x, z)) and height_at(x, z) < one["level"]:
			return one["level"]
	return MAP_TOO_LOW


## The same, but only where water is drawn. Quick, for things that swim.
func surface_at(x: float, z: float) -> float:
	if absf(x) >= half or absf(z) >= half or _levels.is_empty():
		return MAP_TOO_LOW
	return _levels[roundi(z + half) * (cells + 1) + roundi(x + half)]


## Height of the lava above this point, or far below.
func lava_at(x: float, z: float) -> float:
	if _hot.is_empty() or absf(x) >= half or absf(z) >= half:
		return MAP_TOO_LOW
	return _hot[roundi(z + half) * (cells + 1) + roundi(x + half)]


## How much grass grows here, 0 to 1: nothing on roads, rock, water and under things.
func green_at(x: float, z: float) -> float:
	var ix := clampi(roundi(x + half), 0, cells)
	var iz := clampi(roundi(z + half), 0, cells)
	return _density[iz * (cells + 1) + ix] / 255.0


func is_road(x: float, z: float) -> bool:
	return _splat.get_pixel(clampi(roundi(x + half), 0, cells), clampi(roundi(z + half), 0, cells)).r > 0.6


## What one walks on here: "grass", "stone" or "earth".
func kind_at(x: float, z: float) -> String:
	if green_at(x, z) > 0.2:
		return "grass"
	return "stone" if _splat.get_pixel(clampi(roundi(x + half), 0, cells), clampi(roundi(z + half), 0, cells)).b > 0.5 else String(meta.get("step", "earth"))


## Even, dry ground without anything on it; `from` and `to` are distances from `around`.
func open_spot(rng: RandomNumberGenerator, from := 0.0, to := 0.0, around := Vector2.ZERO, flat := 0.93) -> Vector3:
	var reach := to if to > 0.0 else radius * 0.92
	for attempt in 240:
		var at := around + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf_range(from * from, reach * reach))
		if not inside(at.x, at.y, 6.0) or green_at(at.x, at.y) < 0.3 and attempt < 160 or water_at(at.x, at.y) > MAP_TOO_LOW or lava_at(at.x, at.y) > MAP_TOO_LOW:
			continue
		if normal_at(at.x, at.y, 0.8).y > flat and (field == null or field.room(at) > 1.2):
			return Vector3(at.x, height_at(at.x, at.y), at.y)
	return Vector3(around.x, height_at(around.x, around.y), around.y)


# --- Before it is built -----------------------------------------------------

## Darker, bare ground around something that is placed by code.
func stamp(at: Vector2, wide: float) -> void:
	var reach := ceili(wide * 1.8)
	var middle := Vector2i(roundi(at.x + half), roundi(at.y + half))
	for iz in range(maxi(middle.y - reach, 0), mini(middle.y + reach, cells) + 1):
		for ix in range(maxi(middle.x - reach, 0), mini(middle.x + reach, cells) + 1):
			var free := smoothstep(wide * 0.5, wide * 1.8, Vector2(ix - half, iz - half).distance_to(at))
			var i := iz * (cells + 1) + ix
			_density[i] = mini(_density[i], int(free * 255.0))
			var color := _extra.get_pixel(ix, iz)
			color.a = minf(color.a, lerpf(0.5, 1.0, free))
			_extra.set_pixel(ix, iz, color)


# --- Building it ------------------------------------------------------------

## Builds everything at once. `kinds` and `plants` are what world.gd has to offer, `covered` tells what is under a building.
func settle(body: CollisionObject3D, world: Node3D, kinds: Dictionary, plants: Dictionary, covered: Callable) -> void:
	_prepare(body, world, kinds, plants, covered)
	finish()


## Shows only what can be seen from afar.
func begin(body: CollisionObject3D, world: Node3D, kinds: Dictionary, plants: Dictionary, covered: Callable) -> void:
	_prepare(body, world, kinds, plants, covered)
	_build_simple()
	_near.visible = false


## Starts to build the rest, a little in every frame.
func complete() -> void:
	_working = true


## Builds the rest now.
func finish() -> void:
	while not _jobs.is_empty():
		_jobs.pop_front().call()
	_finished()


func _finished() -> void:
	if done:
		return
	done = true
	_working = false
	_near.visible = true
	for node in _simple:
		node.visible = false
	_bytes = PackedByteArray()
	completed.emit()


func _prepare(body: CollisionObject3D, world: Node3D, kinds: Dictionary, plants: Dictionary, covered: Callable) -> void:
	_covered = covered
	_body = body
	_plants = plants
	_near = Node3D.new()
	_near.name = "Near"
	add_child(_near)
	field = Field.new()
	field.setup(world, self)
	for kind: String in meta["things"]:
		var rows := blob("t_" + kind).to_float32_array()
		if not kinds.has(kind):
			push_error("Land: nothing called '%s' can stand on %s" % [kind, id])
			continue
		field.add(kinds[kind], rows)
		for i in range(0, rows.size(), 5):
			if rows[i + 1] > height_at(rows[i], rows[i + 2]) - 2.5: # not for what lies in a cave below
				stamp(Vector2(rows[i], rows[i + 2]), float(kinds[kind][2][0]["contact"]) * rows[i + 4] * 0.8)
	add_child(field)
	field.build()
	if meta.has("dark"):
		_dark = blob("dark")
		_dark_from = Vector3(meta["dark"]["from"][0], meta["dark"]["from"][1], meta["dark"]["from"][2])
		_dark_size = Vector3i(int(meta["dark"]["size"][0]), int(meta["dark"]["size"][1]), int(meta["dark"]["size"][2]))
	_dress()
	_build_water()
	_build_crusts()
	for chunk: Dictionary in meta["chunks"]:
		_jobs.append(_build_ground.bind(chunk))
		for level in REACH.size():
			_jobs.append(_build_chunk.bind(chunk, level))
	for piece in 8:
		_jobs.append(_build_underside.bind(piece))
	_ground = PackedByteArray()
	_ground.resize((cells + 1) * (cells + 1) * 12)
	for row in range(0, cells + 1, 24):
		_jobs.append(_fill_ground_map.bind(row, mini(row + 24, cells + 1)))
	_jobs.append(_build_ground_map)
	_jobs.append(_build_plants)


func _build_plants() -> void:
	flora = Flora.new()
	flora.setup(self, _plants, _covered)
	_near.add_child(flora)
	_cover = Image.create_empty((cells + 1) * 2, (cells + 1) * 2, false, Image.FORMAT_R8)
	_cover.fill(Color.WHITE)
	_cover_map = ImageTexture.create_from_image(_cover)
	grass = load("res://scripts/world/land_grass.gd").new()
	grass.lay(self, _cover_map)
	_near.add_child(grass)


## How dark it is at a place on the island: 0 in the open, 1 deep in a cave.
func dark_at(at: Vector3) -> float:
	if _dark.is_empty():
		return 0.0
	var p := (at - _dark_from) / 4.0
	if p.x < 0.0 or p.y < 0.0 or p.z < 0.0 or p.x >= _dark_size.x or p.y >= _dark_size.y or p.z >= _dark_size.z or at.y > height_at(at.x, at.z) + 0.5:
		return 0.0
	return _dark[(int(p.y) * _dark_size.z + int(p.z)) * _dark_size.x + int(p.x)] / 255.0


## Something was built or removed: `around` in the world.
func refresh_covers(around: Vector3, reach: float) -> void:
	if not done:
		return # it looks at everything when it is completed
	var at := to_local(around)
	var middle := Vector2i(int((at.x + map_size * 0.5) * 2.0), int((at.z + map_size * 0.5) * 2.0))
	var far := ceili(reach * 2.0) + 2
	var most := _cover.get_width() - 1
	if middle.x < -far or middle.y < -far or middle.x > most + far or middle.y > most + far:
		return
	for iz in range(maxi(middle.y - far, 0), mini(middle.y + far, most) + 1):
		for ix in range(maxi(middle.x - far, 0), mini(middle.x + far, most) + 1):
			var p := Vector3((ix + 0.5) * 0.5 - map_size * 0.5, 0.0, (iz + 0.5) * 0.5 - map_size * 0.5)
			p.y = height_at(p.x, p.z)
			_cover.set_pixel(ix, iz, Color.BLACK if _covered.call(to_global(p), 0.3) else Color.WHITE)
	_cover_new = true
	flora.refresh(at, reach + 1.0)


func _process(_delta: float) -> void:
	if _working:
		var until := Time.get_ticks_usec() + int(pace * 1000.0)
		while not _jobs.is_empty() and Time.get_ticks_usec() < until:
			_jobs.pop_front().call()
		if _jobs.is_empty():
			_finished()
	if _cover_new:
		_cover_new = false
		_cover_map.update(_cover)
	if done and not _simple.is_empty() and Engine.get_process_frames() % 20 == 0:
		var camera := get_viewport().get_camera_3d()
		var close := camera == null or camera.global_position.distance_to(global_position) < radius + COARSE
		if close != _near.visible:
			_near.visible = close
			for node in _simple:
				node.visible = not close


## The pictures that say what lies where.
func _dress() -> void:
	_splat.generate_mipmaps()
	_extra.generate_mipmaps()
	var splat := ImageTexture.create_from_image(_splat)
	var extra := ImageTexture.create_from_image(_extra)
	var look: Dictionary = meta.get("look", {})
	for kind: String in ["land", "land_deep"] if meta.has("dark") else ["land"]:
		var material := Props.material(kind, id)
		material.set_shader_parameter("splat_map", splat)
		material.set_shader_parameter("extra_map", extra)
		material.set_shader_parameter("map_size", map_size)
		for layer: String in LAYERS: # another ground than grass, moss, earth and rock
			if look.has(layer):
				for map: String in ["albedo", "normal"]:
					if layer != "moss" or map == "albedo":
						material.set_shader_parameter(layer + "_" + map, Mats.texture(look[layer], map))
		for tint: String in look:
			if look[tint] is float and tint in ["drift_share", "heat", "gravel_moss"]:
				material.set_shader_parameter(tint, look[tint])
			if not look[tint] is Array:
				continue
			var c: Array = look[tint]
			material.set_shader_parameter(tint, Vector3(c[0], c[1], c[2]) if tint in ["grass_hue", "gravel_tint"] else Color(c[0], c[1], c[2]))
	if look.has("rock_tint") and id != "home":
		var tint: Array = look["rock_tint"]
		Props.material("terrain", "cliff" + id).set_shader_parameter("stone_tint", Vector3(tint[0] / 0.86, tint[1] / 0.82, tint[2] / 0.88))
	if look.has("moss"):
		for layer: String in ["near", "far"]:
			Props.material("grass", layer + id).set_shader_parameter("moss_albedo", Mats.texture(look["moss"], "albedo"))
	if look.has("tall"): # how much higher the grass is than usual
		for layer: String in ["near", "far"]:
			Props.material("grass", layer + id).set_shader_parameter("tallness", float(look["tall"]))
	if look.has("grass"): # the top of the hanging rocks is of the same stuff
		var cliff := Props.material("terrain", "cliff" + id)
		cliff.set_shader_parameter("grass_albedo", Mats.texture(look["grass"], "albedo"))
		cliff.set_shader_parameter("grass_hue", Vector3(look["grass_hue"][0], look["grass_hue"][1], look["grass_hue"][2]))
		cliff.set_shader_parameter("drift_share", look.get("drift_share", 1.0))
		for layer: String in LAYERS:
			if look.has(layer):
				for map: String in ["albedo", "normal"]:
					cliff.set_shader_parameter(layer + "_" + map, Mats.texture(look[layer] if layer != "dirt" else look.get("rock", "rock"), map)) # no belt of earth under the rim
	if look.has("grass_hue"):
		for layer: String in ["near", "far"]:
			var hue: Array = look.get("blade_hue", look["grass_hue"]) # blades may be green where the ground is sand
			Props.material("grass", layer + id).set_shader_parameter("grass_hue", Vector3(hue[0], hue[1], hue[2]))


func _build_ground(chunk: Dictionary) -> void:
	var ground := ConcavePolygonShape3D.new()
	ground.set_faces(blob(chunk["keys"][0] + "s").to_vector3_array())
	var shape := CollisionShape3D.new()
	shape.shape = ground
	_body.add_child(shape)


func _build_chunk(chunk: Dictionary, level: int) -> void:
	var key: String = chunk["keys"][level]
	var deep: bool = chunk.get("deep", false)
	var last := level
	while last + 1 < REACH.size() and chunk["keys"][last + 1] == key: # one mesh for two distances
		last += 1
	if level > 0 and chunk["keys"][level - 1] == key:
		return
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = blob(key + "v").to_vector3_array()
	data[Mesh.ARRAY_INDEX] = blob(key + "i").to_int32_array()
	if deep:
		data[Mesh.ARRAY_NORMAL] = blob(key + "n").to_vector3_array()
		data[Mesh.ARRAY_COLOR] = _colors(blob(key + "c"))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh.surface_set_material(0, Props.material("land_deep" if deep else "land", id))
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if level == 0 or deep and level < 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Gfx.instance.show_between(node, REACH[level - 1] if level > 0 else 0.0, REACH[last])
	_near.add_child(node)
	# Distances are measured to the middle of the bounds: with bounds of their own there would be places
	# from where neither of two levels is seen.
	var all: Array = chunk.get_or_add("nodes", [])
	var bounds: AABB = mesh.get_aabb() if all.is_empty() else (all[0] as MeshInstance3D).custom_aabb.merge(mesh.get_aabb())
	all.append(node)
	for one: MeshInstance3D in all:
		one.custom_aabb = bounds


static func _colors(bytes: PackedByteArray) -> PackedColorArray:
	var result := PackedColorArray()
	result.resize(bytes.size() / 4)
	for i in result.size():
		result[i] = Color8(bytes[i * 4], bytes[i * 4 + 1], bytes[i * 4 + 2], bytes[i * 4 + 3])
	return result


func _build_underside(piece: int) -> void:
	for level in 2:
		var node := MeshInstance3D.new()
		node.mesh = _rock_mesh(["u%d_%d" % [piece, level]])
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 150.0 if level == 0 else 0.0
		node.visibility_range_begin = 150.0 if level == 1 else 0.0
		_near.add_child(node)
		if level == 1: # the same bounds for both, see _build_chunk
			var first: MeshInstance3D = _near.get_child(-2)
			first.custom_aabb = first.mesh.get_aabb().merge(node.mesh.get_aabb())
			node.custom_aabb = first.custom_aabb


func _rock_mesh(keys: Array) -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for key: String in keys:
		var first := points.size()
		points.append_array(blob(key + "v").to_vector3_array())
		normals.append_array(blob(key + "n").to_vector3_array())
		colors.append_array(blob(key + "c").to_color_array())
		var part := blob(key + "i").to_int32_array()
		if first > 0:
			for i in part.size():
				part[i] += first
		indices.append_array(part)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh.surface_set_material(0, Props.material("terrain", "cliff" + ("" if id == "home" else id)))
	return mesh


## The whole island in two meshes, for the distance.
func _build_simple() -> void:
	var points := PackedVector3Array()
	var indices := PackedInt32Array()
	for chunk: Dictionary in meta["chunks"]:
		var key: String = chunk.get("far", chunk["keys"][3])
		var first := points.size()
		points.append_array(blob(key + "v").to_vector3_array())
		var part := blob(key + "i").to_int32_array()
		for i in part.size():
			part[i] += first
		indices.append_array(part)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_INDEX] = indices
	var top := ArrayMesh.new()
	top.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	top.surface_set_material(0, Props.material("land", id))
	for mesh: ArrayMesh in [top, _rock_mesh(range(8).map(func(i: int) -> String: return "u%d_1" % i))]:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_simple.append(node)


func _build_water() -> void:
	var own: Dictionary = meta.get("look", {}).get("water", {}) # an isle whose water has another colour: names as in the shader
	for key: String in own:
		Props.material("land_water", id).set_shader_parameter(key, Color(own[key][0], own[key][1], own[key][2]) if own[key] is Array else own[key])
	for one: Dictionary in meta["waters"]:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = blob(one["key"] + "v").to_vector3_array()
		data[Mesh.ARRAY_TEX_UV] = blob(one["key"] + "u").to_vector2_array()
		data[Mesh.ARRAY_INDEX] = blob(one["key"] + "i").to_int32_array()
		var up := PackedVector3Array()
		up.resize(data[Mesh.ARRAY_VERTEX].size())
		up.fill(Vector3.UP)
		data[Mesh.ARRAY_NORMAL] = up
		var variant := "cave" if one.get("cave", false) else ("spoiled" if one.get("spoiled", false) else (id if own else ""))
		if one.has("tint"): # water of another colour: deep, middle, shore, and how much it mirrors
			variant = id + String(one["key"])
			for part: String in one["tint"]:
				var value: Variant = one["tint"][part]
				Props.material("land_water", variant).set_shader_parameter(part, Color(value[0], value[1], value[2]) if value is Array else value)
		_add_water(data, "land_water", variant)
		var box := Rect2(Vector2(data[Mesh.ARRAY_VERTEX][0].x, data[Mesh.ARRAY_VERTEX][0].z), Vector2.ZERO)
		var level := float(one["level"])
		if _levels.is_empty():
			_levels.resize((cells + 1) * (cells + 1))
			_levels.fill(MAP_TOO_LOW)
		var under_ground: bool = one.get("cave", false)
		for at: Vector3 in data[Mesh.ARRAY_VERTEX]:
			box = box.expand(Vector2(at.x, at.z))
			if not under_ground:
				_levels[roundi(at.z + half) * (cells + 1) + roundi(at.x + half)] = level
		if not one.get("cave", false):
			_wet.append({ "level": float(one["level"]), "box": box })
	for one: Dictionary in meta["falls"]:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = blob(one["key"] + "v").to_vector3_array()
		data[Mesh.ARRAY_TEX_UV] = blob(one["key"] + "u").to_vector2_array()
		data[Mesh.ARRAY_TEX_UV2] = blob(one["key"] + "w").to_vector2_array()
		data[Mesh.ARRAY_COLOR] = blob(one["key"] + "c").to_color_array()
		data[Mesh.ARRAY_INDEX] = blob(one["key"] + "i").to_int32_array()
		var tool := SurfaceTool.new()
		tool.create_from_arrays(data)
		tool.generate_normals()
		if one.has("look"): # lava or sand
			_add_water(tool.commit_to_arrays(), "land_%s_flow" % one["look"])
			Props.material("land_%s_flow" % one["look"]).set_shader_parameter("body_albedo", Mats.texture("crust" if one["look"] == "lava" else "sand", "albedo"))
			continue
		_add_water(tool.commit_to_arrays(), "land_river")
		_add_mist(blob(one["key"] + "m").to_float32_array())
		_note_water(data[Mesh.ARRAY_VERTEX])


## Lakes that are no water: lava, which hurts, and ice, which one walks on. The simple version of the island shows them too.
func _build_crusts() -> void:
	for one: Dictionary in meta.get("crusts", []):
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = blob(one["key"] + "v").to_vector3_array()
		data[Mesh.ARRAY_TEX_UV] = blob(one["key"] + "u").to_vector2_array()
		data[Mesh.ARRAY_INDEX] = blob(one["key"] + "i").to_int32_array()
		var up := PackedVector3Array()
		up.resize(data[Mesh.ARRAY_VERTEX].size())
		up.fill(Vector3.UP)
		data[Mesh.ARRAY_NORMAL] = up
		_add_water(data, "land_" + one["look"])
		var material := Props.material("land_" + one["look"])
		for layer: String in ["crust"] if one["look"] == "lava" else ["ice", "snow"]:
			material.set_shader_parameter(layer + "_albedo", Mats.texture(layer, "albedo"))
	if meta["blobs"].has("hot"):
		_hot = blob("hot").to_float32_array()
		add_child(load("res://scripts/world/land_lava.gd").new())


func _add_water(data: Array, shader: String, variant := "") -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh.surface_set_material(0, Props.material(shader, variant))
	if variant == "cave":
		Props.material(shader, variant).set_shader_parameter("cave", 1.0)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _note_water(points: PackedVector3Array) -> void:
	var seen := {}
	for at in points:
		var cell := Vector3i((at / 5.0).round())
		if at.y > -32.0 and not seen.has(cell):
			seen[cell] = true
			if at.y < -3.0 and not inside(at.x, at.z, 1.5):
				falls.append(at)
			else:
				streams.append(at)


## Spray where water lands or breaks up: soft pictures that turn to the camera. `rows` are x, y, z, size.
func _add_mist(rows: PackedFloat32Array) -> void:
	if rows.is_empty():
		return
	var b := MeshBuilder.new()
	for i in range(0, rows.size(), 4):
		var first := b.verts.size()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			b.add(Vector3(rows[i], rows[i + 1], rows[i + 2]), Vector3.UP, Color.WHITE, corner, Vector2(rows[i + 3], fposmod(i * 0.171, 1.0)))
		b.indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, Props.material("land_mist"))
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 9.0
	node.visibility_range_end = 260.0
	add_child(node)


func _fill_ground_map(from: int, to: int) -> void:
	if _mossy.is_empty():
		_mossy = _splat.get_data()
	for i in range(from * (cells + 1), to * (cells + 1)):
		_ground.encode_float(i * 12, _heights[i])
		_ground.encode_float(i * 12 + 4, _density[i] / 255.0)
		_ground.encode_float(i * 12 + 8, _mossy[i * 4 + 1] / 255.0)


func _build_ground_map() -> void:
	var image := Image.create_from_data(cells + 1, cells + 1, false, Image.FORMAT_RGBF, _ground)
	image.convert(Image.FORMAT_RGBAH)
	ground_map = ImageTexture.create_from_image(image)
	_ground = PackedByteArray()
	_mossy = PackedByteArray()


## The whole island, for the hologram of the anchor. Only for islands that began with a simple version.
func shell() -> ArrayMesh:
	if _far_shell == null:
		_far_shell = ArrayMesh.new()
		for node in _simple:
			_far_shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, node.mesh.surface_get_arrays(0))
			_far_shell.surface_set_material(_far_shell.get_surface_count() - 1, node.mesh.surface_get_material(0))
	return _far_shell
