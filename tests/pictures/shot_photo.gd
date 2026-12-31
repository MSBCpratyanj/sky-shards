extends "res://tests/support/creature_test.gd"
## Pictures of the photo mode, and by it. -- --out=C:/folder

const Photo = preload("res://scripts/ui/photo_mode.gd")
const Gfx = preload("res://scripts/core/gfx.gd")
const Houses = preload("res://tests/support/houses.gd")

var out := ""


func _run() -> void:
	out = options.get("out", "")
	Photo.folder = out.path_join("taken")
	main.hud._set_help(false)
	building.inventory = { "wood": 900, "stone": 900, "crystal": 90, "berry": 12 }
	var plot: Transform3D = await Houses.clear_plot(building, Vector3(0, 0, 2.1), 3.0)
	await Houses.build(building, plot, "wood", Houses.cottage())
	building.place({ "id": "lamp", "style": "wood", "building": null, "place": Vector4i.ZERO, "turn": 0, "at": Transform3D(Basis.IDENTITY, Vector3(5, building._ground_below(Vector3(5, 2, 8)), 8)) })
	var at := Vector3(6, 1, 12)
	place(at)
	player._pivot.rotation = Vector3(-0.1, 0.55, 0)
	main.atmosphere.time_of_day = 16.6
	building.choose("wall", "wood")
	var c := friend("mossback", at + Vector3(2.5, 0, -1.5))
	c.r.health *= 0.5
	await create_timer(1.5).timeout
	await _shoot("before")
	var photo: Node = main.photo
	photo.enter()
	await _shoot("panel_100")
	for size: float in [0.7, 1.4]:
		photo.leave()
		await create_timer(0.3).timeout
		Gfx.instance.set_value("ui_scale", size)
		photo.enter()
		await _shoot("panel_%d" % roundi(size * 100))
	root.size = Vector2i(1024, 576)
	await _shoot("panel_140_1024")
	root.size = Vector2i(1280, 720)
	photo.leave()
	await create_timer(0.3).timeout
	Gfx.instance.set_value("ui_scale", 1.0)
	photo.enter()
	photo.leave()
	await create_timer(0.3).timeout
	place(open_place(6.0) + Vector3.UP * 0.1)
	await create_timer(0.8).timeout
	photo.enter()
	# In front of the player, looking back at them.
	var head: Vector3 = photo._middle
	photo.camera.global_position = head + Vector3(-1.2, 0.2, 2.6)
	_look(photo, head)
	photo.set_pose("look")
	await create_timer(0.8).timeout
	await photo.snap()
	photo._panel.refresh()
	await _shoot("toast")
	photo.blur = 0.7
	photo.zoom = 1.6
	photo._panel.refresh()
	await _shoot("blur")
	for pose: String in ["gather", "place", "slash"]:
		photo.set_pose(pose)
		await create_timer(0.5).timeout
		await photo.snap()
	photo.set_hour(21.5)
	photo.blur = 0.0
	photo.zoom = 1.0
	photo.roll = 12.0
	photo.set_pose("was")
	photo.set_seen(false)
	photo.camera.global_position = head + Vector3(4, 3, 9)
	_look(photo, head + Vector3(-2, 0, -4))
	photo._panel.refresh()
	await create_timer(1.0).timeout
	await photo.snap()
	await _shoot("night")
	photo.leave()
	await create_timer(1.2).timeout
	await _shoot("after")
	print("INFO taken: %s" % str(Array(photo.taken).map(func(f: String) -> String: return f.get_file())))
	print("INFO blur %s, mouse %d" % [Photo.has_blur(), Input.mouse_mode])


func _look(photo: Node, at: Vector3) -> void:
	var way: Vector3 = (at - photo.camera.global_position).normalized()
	photo._yaw = atan2(-way.x, -way.z)
	photo._pitch = asin(way.y)


func _shoot(file: String) -> void:
	await create_timer(0.35).timeout
	await process_frame
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
