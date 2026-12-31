extends "res://tests/support/expansion_test.gd"
## Nobody may be caught between solids: stands close around the spire and jumps, and walks out of the corners in which
## the player once stuck. Headless.

const SPIRE := Vector3(4, 0, -11)
const CORNERS: Array[Vector3] = [Vector3(2.11595, 0.2223, -9.680775), Vector3(4.106174, 0.292062, -8.399077)]


func _run() -> void:
	await start()
	main.creatures.spawning = false
	var player: CharacterBody3D = main.player
	var stuck := 0
	for i in 72:
		for away: float in [2.3, 2.6, 2.9]:
			var at := SPIRE + Vector3(sin(TAU * i / 72.0), 0, cos(TAU * i / 72.0)) * away
			player.global_position = at + Vector3.UP * (main.world.ground_height(at.x, at.z) + 0.05)
			player.velocity = Vector3.ZERO
			await wait(5)
			var y := player.global_position.y
			player.velocity.y = 6.0
			await wait(24)
			if player.global_position.y < y + 0.4:
				stuck += 1
	check(stuck == 0, "one can jump everywhere around the spire (%d of 216 not)" % stuck)
	Input.action_press("move_forward")
	for spot in CORNERS:
		var out := 0
		for turn in 8:
			player.global_position = spot
			player.velocity = Vector3.ZERO
			player._pivot.rotation.y = TAU * turn / 8.0
			await wait(90)
			if player.global_position.distance_to(spot) > 1.0:
				out += 1
		check(out >= 4, "one walks out of the corner at %s (%d of 8 ways)" % [spot, out])
	Input.action_release("move_forward")
