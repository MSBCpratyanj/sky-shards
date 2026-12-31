extends "res://tests/support/expansion_test.gd"
## Pictures and cost of the energy equipment and the machines on a plain stage above the home island.
## --show=energy,machines,off,close,net,cost,live,menu   (without it: all but cost)
##   energy, machines: rows by day and night. off: the machines without energy. close: each one alone.
##   net: connections in play and while building. live: two moments, to see what moves.
##   cost: draw calls, triangles and time for 60 devices. --ids=a,b: only these for "close".

const ENERGY := ["storm_rod", "generator", "relay", "sun_leaf", "battery", "energy_lamp", "wind_catcher"]
const MACHINES := ["garden_bed", "crusher", "harvester", "purifier", "workbench", "crystal_bench", "vault", "lift"]
const STAGE := Vector3(0, 30, 40)

var placed: Array[Node3D] = []


func put(id: String, at: Vector3, turn := 0.0) -> Node3D:
	var def: Dictionary = main.building.definition(id)
	var body: Node3D = main.building._put({ "id": id, "style": def["styles"].keys()[-1], "building": null, "at": Transform3D(Basis(Vector3.UP, turn), STAGE + at), "on": null })
	main.building.built.emit(id, body)
	placed.append(body)
	return body


func clear() -> void:
	for body in placed:
		if is_instance_valid(body):
			main.building.remove(body)
	placed.clear()
	await wait(20)


func charge(part_of_full: float) -> void:
	for device: Variant in main.energy._state:
		if is_instance_valid(device) and main.energy.capacity(device) > 0.0:
			main.energy._state[device]["charge"] = main.energy.capacity(device) * part_of_full


## Goods in the machines, so that the stores show something.
func fill() -> void:
	for device: Variant in main.energy._state:
		if is_instance_valid(device) and device.get_meta("part") in ["garden_bed", "crusher", "harvester"]:
			main.energy._state[device]["store"] = { "berry": 7 } if device.get_meta("part") != "harvester" else { "wood": 26 }


func hour(value: float) -> void:
	main.atmosphere.time_of_day = value
	await wait(150)


func row(ids: Array, gap: float) -> void:
	for i in ids.size():
		put(ids[i], Vector3((i - (ids.size() - 1) * 0.5) * gap, 0, 0))


func power(count: int) -> void:
	for i in count:
		put("generator", Vector3((i - (count - 1) * 0.5) * 3.0, 0, -9.0))
	put("relay", Vector3(0, 0, -5.5))


func _run() -> void:
	main.creatures.visible = false
	main.creatures.process_mode = Node.PROCESS_MODE_DISABLED
	main.hud.visible = false
	main.atmosphere.day_minutes = 0.0
	give({ "wood": 9999, "stone": 9999, "crystal": 9999, "berry": 9 })
	main.progress.unlock("sparks")
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(60, 1, 34)
	floor_mesh.material = load("res://scripts/core/materials.gd").surface("grass", 0.22, Color(0.80, 0.92, 0.84), true, 0.35)
	var stage := StaticBody3D.new()
	var model := MeshInstance3D.new()
	model.mesh = floor_mesh
	stage.add_child(model)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = floor_mesh.size
	stage.add_child(shape)
	stage.position = STAGE + Vector3.DOWN * 0.5
	main.add_child(stage)
	main.player.global_position = STAGE + Vector3(0, 0.1, 15.5)
	var show: PackedStringArray = String(options.get("show", "energy,machines,off,close,net,live,menu")).split(",")

	if "energy" in show:
		row(ENERGY, 2.4)
		for i in 2:
			await hour([10.0, 22.5][i])
			charge(0.7)
			await wait(70)
			view(STAGE + Vector3(0, 3.6, 13.2), STAGE + Vector3(0, 1.75, 0), 40.0)
			await frames(20)
			await save("energy_" + ["day", "night"][i])
		await clear()
	if "machines" in show or "live" in show or "off" in show:
		row(MACHINES, 2.6)
		await hour(10.0)
		fill()
		view(STAGE + Vector3(0, 4.6, 14.0), STAGE + Vector3(0, 0.6, 0), 42.0)
		if "off" in show:
			await frames(20)
			await save("machines_off")
			await hour(22.5)
			await save("machines_off_night")
			await hour(10.0)
		power(5)
		await wait(100)
		if "machines" in show:
			await frames(150)
			await save("machines_day")
			await hour(22.5)
			await save("machines_night")
		await hour(10.0)
		if "live" in show:
			view(STAGE + Vector3(-3.2, 3.0, 6.0), STAGE + Vector3(-3.6, 0.9, 0), 50.0)
			for i in 4:
				await wait(100)
				await save("live_%d" % i)
		await clear()
	if "close" in show:
		var ids: Array = String(options["ids"]).split(",") if options.has("ids") else ENERGY + MACHINES
		for id: String in ids:
			var body := put(id, Vector3.ZERO)
			if not id in ENERGY:
				put("generator", Vector3(1.0, 0, 6.5))
			elif id == "energy_lamp":
				put("generator", Vector3(1.0, 0, 6.9))
			for i in 2:
				main.atmosphere.time_of_day = [10.0, 22.5][i]
				charge(0.7)
				fill()
				await wait(75 if id != "sun_leaf" else 260)
				var bounds: AABB = (body.get_node("Visual") as MeshInstance3D).mesh.get_aabb()
				var middle := body.global_position + bounds.get_center()
				var away := maxf(bounds.size.y * 0.62, Vector2(bounds.size.x, bounds.size.z).length() * 0.5) / tan(deg_to_rad(17.0)) * 1.05
				view(middle + Vector3(-0.42, 0.36, 1.0).normalized() * away, middle, 34.0)
				await frames(12)
				await save("close_%s_%s" % [id, ["day", "night"][i]])
			await clear()
	if "net" in show:
		for spec: Array in [["generator", -7, -2], ["sun_leaf", -5, 2], ["battery", -9, 1], ["relay", -1, -1], ["energy_lamp", 2, 3], ["crusher", 5, -2], ["purifier", 8, 0], ["garden_bed", 5, 2.5], ["relay", 9, 4], ["energy_lamp", -3, 4.5], ["wind_catcher", -10, -3], ["harvester", 1.5, -3]]:
			put(spec[0], Vector3(spec[1], 0, spec[2]))
		view(STAGE + Vector3(2, 7.5, 16.0), STAGE + Vector3(-0.3, 0.6, 0.3), 48.0)
		for i in 2:
			await hour([10.0, 22.5][i])
			main.building.select(-1)
			charge(0.7)
			await wait(80)
			await save("net_play_" + ["day", "night"][i])
			main.building.select(0)
			await wait(80)
			await save("net_build_" + ["day", "night"][i])
			main.building.select(-1)
		await clear()
	if "cost" in show:
		await _cost()
	if "menu" in show:
		main.hud.visible = true
		main.hud._notices.clear()
		main.hud.open_build_menu()
		await frames(200)
		await save("menu")


## A base of 60 devices in one picture, compared with the empty stage.
func _cost() -> void:
	await hour(10.0)
	view(STAGE + Vector3(0, 9.0, 17.0), STAGE + Vector3(0, 0.0, -1.0), 60.0)
	await wait(60)
	await _measure("empty stage")
	var ids := ["generator", "relay", "sun_leaf", "battery", "energy_lamp", "wind_catcher", "crusher", "garden_bed", "storm_rod", "harvester", "energy_lamp", "purifier", "generator", "crystal_bench", "sun_leaf"]
	for i in 60:
		put(ids[i % ids.size()], Vector3(-15.4 + (i % 12) * 2.8, 0, -7.5 + (i / 12) * 3.2))
	await wait(140)
	charge(0.6)
	await wait(70)
	await _measure("60 devices")
	await save("cost")
	await hour(22.5)
	await _measure("60 devices, night")
	main.player.global_position = STAGE + Vector3(0, 0.1, 160)
	await wait(60)
	await _measure("60 devices, night, player far away")
	await clear()


func _measure(label: String) -> void:
	await frames(30)
	var begin := Time.get_ticks_usec()
	var last := begin
	var count := 0
	while last - begin < 3000000:
		await process_frame
		last = Time.get_ticks_usec()
		count += 1
	var info := func(pass_type: int, what: int) -> int: return RenderingServer.viewport_get_render_info(root.get_viewport_rid(), pass_type, what)
	print("COST %-36s %5.2f ms | draws %d + %d shadow | triangles %dk + %dk shadow | process %.2f ms, physics %.2f ms" % [label, (last - begin) / 1000.0 / count,
			info.call(0, 2), info.call(1, 2), info.call(0, 1) / 1000, info.call(1, 1) / 1000,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
