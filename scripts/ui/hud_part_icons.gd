extends RefCounted
## Takes one small picture of every building part at start, with the models used in the game.

const Shapes = preload("res://scripts/building/part_shapes.gd")
const PIXELS := 192


## Calls `ready(key, texture)` for each picture, key is "id/style". One part per frame, so
## the game keeps running smoothly; `host` has to be in the tree.
static func render(host: Node, parts: Array, ready: Callable) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var view := _stage()
	host.add_child(view)
	var model: MeshInstance3D = view.get_node("Model")
	var camera: Camera3D = view.get_node("Camera")
	for def: Dictionary in parts:
		for style: String in def["styles"]:
			var mesh: Mesh = Shapes.get_shape(def["shape"], style)["mesh"]
			var bounds := mesh.get_aabb()
			model.mesh = mesh
			model.position = -bounds.get_center()
			var flat := Vector2(bounds.size.x, bounds.size.z).length()
			camera.size = maxf(flat * 0.98, bounds.size.y * 0.90 + flat * 0.42) * 1.04
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			if not is_instance_valid(view) or not view.is_inside_tree():
				return
			var image := view.get_texture().get_image()
			image.convert(Image.FORMAT_RGBA8)
			image.fix_alpha_edges()
			image.generate_mipmaps()
			ready.call(def["id"] + "/" + style, ImageTexture.create_from_image(image))
	view.queue_free()


static func _stage() -> SubViewport:
	var view := SubViewport.new()
	view.size = Vector2i(PIXELS, PIXELS)
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS # freed when all pictures are taken
	var model := MeshInstance3D.new()
	model.name = "Model"
	view.add_child(model)

	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(5.0, 4.2, 7.0)
	camera.basis = Basis.looking_at(-camera.position)
	view.add_child(camera)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58.0, -22.0, 0.0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.95, 0.86)
	view.add_child(sun)

	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0, 0, 0, 0)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.72, 0.76, 1.0)
	world.environment.ambient_light_energy = 0.45
	view.add_child(world)
	return view
