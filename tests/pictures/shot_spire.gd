extends "res://tests/support/expansion_test.gd"
## The spire at the start, with fragments, with its frame, and with the Skyheart.


func _run() -> void:
	main.hud.visible = false
	var p: Node = main.progress
	view(Vector3(-3.5, 3.2, 1.5), main.spire.position + Vector3.UP * 5.0, 65.0)
	stand(main.spire, Vector3(1.5, 0.5, 5.5))
	await frames(60)
	await save("1_broken")
	await _near("1_broken_near")
	p.mark("visited spire")
	p.mark("repaired spire")
	for one: Node3D in main.ruins.sanctums:
		p.mark("fragment " + one.id)
	await frames(60)
	await save("2_fragments")
	await _near("2_fragments_near")
	p.mark("frame")
	await frames(400)
	await save("3_frame")
	await _near("3_frame_near")
	p.mark("spire powered")
	p.mark("skyheart")
	await frames(120)
	await save("4_skyheart")
	main.atmosphere.time_of_day = 22.0
	await frames(60)
	await save("5_night")
	await _near("5_night_near")


## Closer, from the side of its stairs.
func _near(file: String) -> void:
	var way: Vector3 = (Vector3(-main.spire.position.x, 0, -main.spire.position.z)).normalized()
	view(main.spire.position + way * 6.6 + way.cross(Vector3.UP) * 1.6 + Vector3.UP * 2.6, main.spire.position + Vector3.UP * 3.6, 82.0)
	await frames(20)
	await save(file)
	view(Vector3(-3.5, 3.2, 1.5), main.spire.position + Vector3.UP * 5.0, 65.0)
