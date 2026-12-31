extends "res://tests/support/creature_test.gd"
## Photographs species in the running game: without a saddle, with it, ridden, and in motion.
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/pictures/shot_creatures.gd -- --out=C:/folder --only=mossback,skyrill"
## Files: <id>_bare.png, <id>_saddle.png, <id>_ride.png, <id>_move.png. --tier=0..2, --worn=yes, --time=9.5

var out := ""
var camera: Camera3D


func _run() -> void:
	out = options.get("out", "")
	main.atmosphere.time_of_day = float(options.get("time", "10.0"))
	main.hud.visible = false
	camera = Camera3D.new()
	camera.fov = 38.0
	camera.far = 900.0
	root.add_child(camera)
	var at := _stage()
	for id: String in kinds():
		clear()
		var size: Array = Species.get_info(id)["size"]
		var big := maxf(float(size[1]), float(size[0]) * 2.6) * float({ "gloomskitter": 1.35, "tempest_kite": 1.1, "skyrill": 1.2 }.get(id, 1.0))
		place(at + Vector3(0, 0.1, 9.0))
		var c := friend(id, at)
		c.r.mutation = ""
		c.r.hue = 0.0
		c.r.shade = 1.0
		c._yaw = 0.0
		c.set_nest(at)
		c._until = 1e9 # stands still
		camera.make_current()
		_aim(c, 1.0 + big * 2.5, 2.45)
		c.face(camera.global_position)
		c._head_goal = Vector2.ZERO
		await _settle(35)
		_save(id + "_bare")
		saddle_up(c, int(options.get("tier", "0")))
		if options.has("worn"):
			c.r.worn = { "armor": true, "bags": true, "decor": true }
			c.dress()
		await _settle(12)
		c.glad = 0.0
		await _settle(25)
		_save(id + "_saddle")
		creatures.ride(c)
		camera.make_current()
		await _settle(75)
		_aim(c, 1.4 + big * 2.6, 2.3)
		await _settle(8)
		_save(id + "_ride")
		await _motion(c, big, at)
	quit(0)


## A place where nothing stands between the camera and the creature. Tall plants there are hidden.
func _stage() -> Vector3:
	var best := Vector3(0, 1, 6)
	var least := INF
	for x in range(-13, 14, 1):
		for z in range(-13, 14, 1):
			if Vector2(x, z).length() < 5.0:
				continue
			var hit: Dictionary = creatures._ray(Vector3(x, 25, z), Vector3(x, -5, z))
			if hit.is_empty() or hit["normal"].y < 0.97 or not creatures._room_at(hit["position"], 3.4):
				continue
			var at: Vector3 = hit["position"]
			var bad := 0.0
			for angle: float in [2.45, 2.3, 1.9]:
				var way := Vector3.FORWARD.rotated(Vector3.UP, PI - angle)
				for away: float in [3.0, 6.0, 9.0]:
					var over := at + way * away
					var ground: Dictionary = creatures._ray(over + Vector3.UP * 14.0, over + Vector3.DOWN * 6.0)
					bad += 3.0 if ground.is_empty() else maxf(ground["position"].y - at.y, 0.0) * 4.0 + maxf(at.y - ground["position"].y - 1.0, 0.0)
				if not creatures._ray(at + Vector3.UP * 1.4, at + Vector3.UP * 3.0 + way * 9.0).is_empty():
					bad += 8.0
			if bad < least:
				least = bad
				best = at
	print("INFO stage %s, %.1f" % [best, least])
	var front := Vector3.FORWARD.rotated(Vector3.UP, PI - 2.2)
	for i in 4:
		main.world.cover_ground("photo%d" % i, Transform3D(Basis(Vector3.UP, atan2(front.x, front.z)), best + front * (3.0 + i * 1.7)), Vector2(1.6 + i * 0.5, 0.9))
	return best


func _aim(c: Creature, away: float, angle: float) -> void:
	var middle := c.global_position + Vector3.UP * float(c.info["size"][1]) * 0.55
	var way := -Basis(Vector3.UP, c.rotation.y).z
	camera.global_position = middle + way.rotated(Vector3.UP, PI - angle) * away + Vector3.UP * away * 0.22
	camera.look_at(middle)


func _motion(c: Creature, big: float, at: Vector3) -> void:
	var mode: String = c.info["ride"]["mode"]
	place(at + Vector3(0, 0.1 if mode != "glide" else 9.0, 0))
	player._pivot.rotation = Vector3(0, 0.0, 0)
	if mode == "fly":
		Input.action_press("jump")
		await _settle(35)
		Input.action_release("jump")
	Input.action_press("move_forward")
	Input.action_press("sprint")
	if mode == "glide":
		Input.action_press("jump")
	for i in 26:
		await _settle(1)
		_aim(c, 1.8 + big * 2.8, 1.9)
	_save(c.r.species + "_move")
	for action: String in ["move_forward", "sprint", "jump"]:
		Input.action_release(action)
	player.flying = false


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _save(file: String) -> void:
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
