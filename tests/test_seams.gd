extends SceneTree
## Checks by calculation, at every berth of home: a docked island can be walked onto, and it keeps
## clear of home on its way. godot --headless --path . --script res://tests/test_seams.gd


func _initialize() -> void:
	await process_frame
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var failed := 0
	for island: Node3D in main.world.sky_islands:
		if island.outer:
			continue
		var steep := []
		var touching := []
		for angle: float in main.world.berths():
			var place: Transform3D = main.anchor.dock_place(island, angle)
			var slope := _steepest(main.world, island, place, angle)
			if slope > 45.0:
				steep.append("%d: %d degrees" % [roundi(rad_to_deg(angle)), roundi(slope)])
			var gap := _clearance(main, island, place)
			if gap < 0.5:
				touching.append("%d: %.1f m" % [roundi(rad_to_deg(angle)), gap])
		print("%s %s: the seam can be walked everywhere %s" % ["PASS" if steep.is_empty() else "FAIL", island.title, steep])
		print("%s %s: keeps clear of home on its way %s" % ["PASS" if touching.is_empty() else "FAIL", island.title, touching])
		failed += int(not steep.is_empty()) + int(not touching.is_empty())
	print("Results: %d failed" % failed)
	quit(1 if failed > 0 else 0)


## The easiest of a few lines next to each other, as a player picks one: its steepest 30 cm at
## the seam or on the island. Cliffs that home already has further in do not count.
func _steepest(world: Node3D, island: Node3D, place: Transform3D, angle: float) -> float:
	var inverse := place.affine_inverse()
	var out := Vector3(cos(angle), 0, sin(angle))
	var best := 90.0
	for lane in [-3.0, -1.5, 0.0, 1.5, 3.0]:
		var worst := 0.0
		var last := NAN
		var was_home := true
		for k in 20:
			var p: Vector3 = out * (world.home_rim(angle) - 4.5 + k * 0.3) + Vector3(-out.z, 0, out.x) * lane
			var local := inverse * p
			var height := -20.0
			var on_home := true
			if Vector2(p.x, p.z).length() < world.home_rim(atan2(p.z, p.x)):
				height = world.ground_height(p.x, p.z)
			if Vector2(local.x, local.z).length() < island.rim(atan2(local.z, local.x)):
				var other: float = island.height_at(local.x, local.z) + place.origin.y
				on_home = height > other
				height = maxf(height, other)
			if k > 0 and not (on_home and was_home):
				worst = maxf(worst, rad_to_deg(atan(absf(height - last) / 0.3)))
			last = height
			was_home = on_home
		best = minf(best, worst)
	return best


## Smallest gap between the shores until the last straight metres begin.
func _clearance(main: Node, island: Node3D, place: Transform3D) -> float:
	var path: Dictionary = main.anchor.make_path(island, place)
	var nearest := INF
	for k in 22:
		var at: Transform3D = main.anchor.place_on_path(path, k / 40.0)
		for s in 24:
			var way := TAU * s / 24.0
			var shore: Vector3 = at * (Vector3(cos(way), 0, sin(way)) * island.rim(way))
			nearest = minf(nearest, Vector2(shore.x, shore.z).length() - main.world.home_rim(atan2(shore.z, shore.x)))
	return nearest
