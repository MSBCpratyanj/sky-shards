extends SceneTree
## Renders the icons of the weapons and of the crossbow bolt from their real models into assets/icons: transparent, 512 x 512,
## all with the same light, distance to the border and turn. Run it again when a model has changed, then import.
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/pictures/make_weapon_icons.gd"

const Shapes = preload("res://scripts/weapons/weapon_shapes.gd")
const SIZE := 512
const BORDER := 0.05

## Where the camera stands (x = right side, y = above, -z = in front of the tip) and how far it is turned around its axis.
const VIEWS := {
	"blade": [Vector3(1, 0.28, -0.22), -0.80],
	"star_blade": [Vector3(1, 0.28, -0.22), -0.80],
	"spear": [Vector3(0.62, 0.34, -0.85), -0.80],
	"crossbow": [Vector3(0.62, 0.95, -0.22), -0.62],
	"sunskipper": [Vector3(1, 0.16, -0.42), -0.42],
	"bolt": [Vector3(0.75, 0.45, -0.70), -0.80],
}


func _initialize() -> void:
	create_timer(60.0).timeout.connect(quit.bind(2))
	await process_frame
	var view := SubViewport.new()
	view.size = Vector2i.ONE * SIZE * 3
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0, 0, 0, 0)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("eef4ff")
	world.environment.ambient_light_energy = 0.75
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment.tonemap_white = 3.0
	view.add_child(world)
	var lights := Node3D.new() # they turn with the camera, so that every icon has them from the same side
	view.add_child(lights)
	for light: Array in [[Vector3(-42, -40, 0), "fff0d8", 2.0], [Vector3(-10, 50, 0), "7fd8ff", 0.8]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = light[0]
		sun.light_color = Color(light[1])
		sun.light_energy = light[2]
		lights.add_child(sun)
	var model := MeshInstance3D.new()
	view.add_child(model)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(camera)
	camera.make_current()
	for id: String in VIEWS:
		model.mesh = Shapes.bolt("crossbow") if id == "bolt" else Shapes.mesh(id)
		var middle := model.mesh.get_aabb().get_center()
		var way: Vector3 = (VIEWS[id][0] as Vector3).normalized()
		camera.look_at_from_position(middle + way * 3.0, middle)
		lights.global_basis = camera.global_basis
		camera.rotate_object_local(Vector3.BACK, VIEWS[id][1])
		camera.size = model.mesh.get_aabb().get_longest_axis_size() * 1.15
		for i in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var used := image.get_used_rect()
		var side := roundi(maxi(used.size.x, used.size.y) * (1.0 + BORDER * 2.0))
		var square := Image.create_empty(side, side, false, image.get_format())
		square.blit_rect(image, used, (Vector2i.ONE * side - used.size) / 2)
		square.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
		square.save_png("res://assets/icons/%s.png" % id)
		print("saved icon ", id, " ", used)
	quit(0)
