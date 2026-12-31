extends SceneTree
## How long it takes to load a large island, step by step. Headless: without uploading meshes.
const Land = preload("res://scripts/world/land.gd")
var _last := 0


func _initialize() -> void:
	await process_frame
	root.add_child(load("res://scripts/core/gfx.gd").new())
	var land := Land.new()
	_last = Time.get_ticks_usec()
	land.open("home")
	_say("open: heights and pictures")
	for level in 4:
		for chunk: Dictionary in land.meta["chunks"]:
			land.blob(chunk["keys"][level] + "v").to_vector3_array()
			land.blob(chunk["keys"][level] + "i").to_int32_array()
		_say("decode level %d" % level)
	var faces: Array[PackedVector3Array] = []
	for chunk: Dictionary in land.meta["chunks"]:
		faces.append(land.blob(chunk["keys"][0] + "s").to_vector3_array())
	_say("decode collision")
	for one in faces:
		ConcavePolygonShape3D.new().set_faces(one)
	_say("collision shapes")
	var body := StaticBody3D.new()
	root.add_child(body)
	body.add_child(land)
	land.build(body)
	_say("build() as a whole")
	quit()


func _say(what: String) -> void:
	print("PASS TIME %-30s %6.1f ms" % [what, (Time.get_ticks_usec() - _last) / 1000.0])
	_last = Time.get_ticks_usec()
