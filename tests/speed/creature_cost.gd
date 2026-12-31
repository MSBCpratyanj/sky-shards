extends "res://tests/support/creature_test.gd"
## How long the creature code takes per frame, in microseconds for each creature.
## godot --headless --path . --script res://tests/speed/creature_cost.gd


func _run() -> void:
	clear()
	place(open_place() + Vector3(0, 0.1, 0))
	var list := []
	var ids := kinds()
	for i in ids.size():
		var c := friend(ids[i], player.global_position + Vector3(i % 6 * 2.5 - 6.0, 0, -3.0 - i / 6 * 2.5))
		c.r.task = "stay"
		saddle_up(c, 2)
		list.append(c)
	await wait(30)
	var eye: Vector3 = player.global_position + Vector3(0, 2, 4)
	var times := { "think": 0.0, "move all": 0.0, "rig detail 2": 0.0, "rig detail 1": 0.0, "rig detail 0": 0.0 }
	var each := {}
	for n in 60:
		await process_frame
		for c in list:
			var t := Time.get_ticks_usec()
			c.think(0.016, 0.0)
			times["think"] += Time.get_ticks_usec() - t
			t = Time.get_ticks_usec()
			c.move(0.016, eye, 0.0)
			times["move all"] += Time.get_ticks_usec() - t
			for detail in 3:
				t = Time.get_ticks_usec()
				c.rig.animate(0.016, detail)
				var took := Time.get_ticks_usec() - t
				times["rig detail %d" % detail] += took
				if detail == 2:
					each[c.r.species] = each.get(c.r.species, 0.0) + took / 60.0
	for key: String in times:
		print("INFO %s: %.0f us" % [key, times[key] / 60.0 / list.size()])
	print("INFO by species %s" % each)
	quit(0)
