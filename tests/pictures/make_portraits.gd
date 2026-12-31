extends SceneTree
## Renders the small pictures of the species and their saddles for the interface into
## assets/creatures/portraits. Run it again when a model has changed, then import.
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/pictures/make_portraits.gd [-- --only=mossback]"

const Species = preload("res://scripts/creatures/species.gd")
const Rig = preload("res://scripts/creatures/rig.gd")
const FOLDER := "res://assets/creatures/portraits"
const SIZE := 256

var failed := 0


func _initialize() -> void:
	create_timer(70.0).timeout.connect(quit.bind(2))
	var only := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var view := SubViewport.new()
	view.size = Vector2i(SIZE * 2, SIZE * 2)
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
	world.environment.ambient_light_color = Color("fff3e6")
	world.environment.ambient_light_energy = 0.55
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment.tonemap_white = 3.0
	view.add_child(world)
	for light: Array in [[Vector3(-38, -35, 0), "fff0d8", 2.1], [Vector3(-20, 140, 0), "7fd8ff", 1.0]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = light[0]
		sun.light_color = Color(light[1])
		sun.light_energy = light[2]
		view.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 60.0
	view.add_child(camera)
	camera.make_current()
	var ground := MeshInstance3D.new() # what lies below it is cut off (Hollowjaw stands in the ground)
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(60, 60)
	var plain := StandardMaterial3D.new()
	plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plain.albedo_color = Color.GREEN
	ground.material_override = plain
	ground.position.y = -0.06
	ground.visible = false
	view.add_child(ground)
	for id: String in Species.order():
		if not Species.has_model(id) or not only.is_empty() and id not in only:
			continue
		var info := Species.get_info(id)
		var rig := Rig.new()
		rig.setup(info)
		view.add_child(rig)
		rig.set_look(0.0, 1.0, 1.0)
		for kind: String in ["", "_saddle"]:
			if kind != "":
				rig.dress({ "tier": 0 }, { "armor": false, "bags": false, "decor": false })
				for mesh in rig._body_meshes: # only the saddle
					mesh.visible = false
					mesh.name = "Body" # the rig shows a part named Grown again
			var size: Array = info["size"]
			var tall := float(size[1])
			var middle := Vector3(0, tall * 0.52, 0)
			camera.size = maxf(maxf(tall, float(size[0]) * 2.5), 1.0) * 4.5
			for step in 2: # first far away, to see how large it is
				var way := Vector3(0.75, 0.32, -0.9).normalized()
				camera.look_at_from_position(middle + way * 20.0, middle)
				for i in 8:
					rig.animate(0.016, 2)
					await process_frame
				var picture := view.get_texture().get_image()
				if info["ride"]["mode"] == "burrow":
					ground.visible = true
					for i in 3:
						await process_frame
					var mask := view.get_texture().get_image()
					ground.visible = false
					for y in picture.get_height():
						for x in picture.get_width():
							var seen := mask.get_pixel(x, y)
							if seen.g > 0.5 and seen.r < 0.3 and seen.b < 0.3:
								picture.set_pixel(x, y, Color(0, 0, 0, 0))
				var used := picture.get_used_rect()
				if step == 0 and used.size.x > 4:
					var unit := camera.size / picture.get_height()
					var centre := Vector2(used.position) + used.size * 0.5 - Vector2(picture.get_size()) * 0.5
					middle += camera.global_basis.x * centre.x * unit - camera.global_basis.y * centre.y * unit
					camera.size = maxf(used.size.x, used.size.y) * unit * 1.06
				elif step == 1:
					picture.convert(Image.FORMAT_RGBA8)
					picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
					var file := ProjectSettings.globalize_path("%s/%s%s.png" % [FOLDER, id, kind])
					var tries := 0
					while picture.save_png(file) != OK and tries < 20: # another program may hold it
						tries += 1
						await create_timer(0.5).timeout
					if tries == 20:
						failed += 1
						print("FAIL cannot write ", file)
		rig.queue_free()
	print("Results: %d failed" % failed)
	quit(mini(failed, 1))
