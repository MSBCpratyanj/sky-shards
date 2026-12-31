extends Node
## Takes the small picture of a home for the list of homes: what the player's camera sees, without the interface, drawn once
## in a small view of its own. save_game.gd owns it. Without a window there is no picture.

const Gfx = preload("res://scripts/core/gfx.gd")
const Homes = preload("res://scripts/saves/homes.gd")

var busy := false


## `after` gets the picture a few frames later, or nothing happens at all.
func take(eye: Camera3D, sky: Environment, after: Callable) -> void:
	if busy or eye == null or not eye.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	busy = true
	var view := SubViewport.new()
	view.size = Homes.PICTURE_SIZE * 2 # drawn twice as large, which makes smooth edges
	view.positional_shadow_atlas_size = 0
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var camera := Camera3D.new()
	camera.near = eye.near
	camera.far = eye.far
	camera.fov = clampf(eye.fov, 50.0, 90.0)
	camera.cull_mask = eye.cull_mask & ~Gfx.AIDS
	if sky: # the effects that need several frames or much memory are not worth it here
		var plain := sky.duplicate() as Environment
		for effect: String in ["ssao_enabled", "ssil_enabled", "ssr_enabled", "sdfgi_enabled", "volumetric_fog_enabled"]:
			plain.set(effect, false)
		camera.environment = plain
	add_child(view)
	view.world_3d = eye.get_world_3d()
	view.add_child(camera)
	camera.global_transform = eye.global_transform
	camera.make_current()
	await RenderingServer.frame_post_draw
	if is_inside_tree():
		var image := view.get_texture().get_image()
		if image and not image.is_empty():
			after.call(image)
	view.queue_free()
	busy = false
