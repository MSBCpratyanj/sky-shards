extends SceneTree
## Photographs species in a row of poses, on a plain floor under the game's sky.
##   tools\run_hidden.ps1 -GodotArgs "--script res://tests/pictures/shot_rig.gd -- --out=C:/x --species=mossback,skyrill --poses=idle,walk,run,bite,sleep,saddle"

const Rig = preload("res://scripts/creatures/rig.gd")
const Species = preload("res://scripts/creatures/species.gd")

const POSES := {
	"idle": {}, "walk": { "speed": 0, "for": 1.3 }, "walk2": { "speed": 0, "for": 1.75 }, "run": { "speed": 1, "for": 1.1 }, "run2": { "speed": 1, "for": 1.27 },
	"wind": { "act": 1 }, "hit": { "act": 2 }, "wind2": { "act": 1, "second": true }, "hit2": { "act": 2, "second": true },
	"sleep": { "sleep": 1.0 }, "eat": { "eat": 1.0 }, "dazed": { "dazed": 1.0 }, "kneel": { "kneel": 1.0 }, "dead": { "dying": 1.0 }, "dead1": { "dying": 0.22 }, "dead2": { "dying": 0.45 }, "drop": { "flight": 0.4, "falling": 1.0 }, "melt": { "dying": 1.0, "dissolve": 0.45 },
	"fly": { "flight": 1.0, "speed": 2, "for": 1.2 }, "fly2": { "flight": 1.0, "speed": 2, "for": 1.5 }, "glide": { "flight": 1.0, "glide": 1.0, "speed": 2, "for": 1.2 },
	"baby": { "growth": 0.0 }, "saddle": { "tier": 0 }, "full": { "tier": 2 }, "back": { "tier": 2, "angle": 200.0 }, "side": { "angle": -52.0 },
}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var options := { "out": ".", "species": "mossback", "poses": "idle,walk,run,wind,hit,sleep,saddle,full", "time": "10" }
	for arg in OS.get_cmdline_user_args():
		if "=" in arg:
			options[arg.trim_prefix("--").get_slice("=", 0)] = arg.get_slice("=", 1)
	root.size = Vector2i(1280, 720)
	var gfx: Node = load("res://scripts/core/gfx.gd").new()
	root.add_child(gfx)
	var sky: Node = load("res://scripts/sky/atmosphere.gd").new()
	sky.time_of_day = float(options["time"])
	sky.day_minutes = 0.0
	root.add_child(sky)
	var floor := MeshInstance3D.new()
	floor.mesh = PlaneMesh.new()
	floor.mesh.size = Vector2(300, 300)
	var ground := StandardMaterial3D.new()
	ground.albedo_color = Color(0.30, 0.42, 0.32)
	floor.material_override = ground
	root.add_child(floor)
	var camera := Camera3D.new()
	camera.fov = 32
	root.add_child(camera)
	camera.make_current()
	var poses: PackedStringArray = options["poses"].split(",")
	for id: String in options["species"].split(","):
		var info := Species.get_info(id)
		var tall: float = info["size"][1]
		var wide := maxf(tall * 1.5, 3.4)
		if info["ride"]["mode"] in ["fly", "glide"]:
			wide *= 1.35
		var shot := 0
		while shot * 8 < poses.size():
			var rigs := []
			for i in 8:
				if shot * 8 + i >= poses.size():
					break
				var pose: Dictionary = POSES[poses[shot * 8 + i]]
				var rig := Rig.new()
				rig.setup(info)
				root.add_child(rig)
				rig.position = Vector3((i % 4 - 1.5) * wide * 1.25, 0, (i / 4) * -wide * 1.6)
				rig.rotation_degrees.y = 52.0 + float(pose.get("angle", 0.0))
				rigs.append([rig, pose])
			camera.position = Vector3(0, wide * 3.6, wide * 4.9)
			camera.look_at(Vector3(0, tall * 0.4, -wide * 0.62))
			for entry in rigs:
				_apply(entry[0], entry[1], info)
			for i in 12:
				await process_frame
			root.get_texture().get_image().save_png("%s/rig_%s_%d.png" % [options["out"], id, shot])
			print("saved ", id, " ", shot)
			for entry in rigs:
				entry[0].queue_free()
			shot += 1
			await process_frame
	quit()


func _apply(rig: Node3D, pose: Dictionary, info: Dictionary) -> void:
	for key: String in ["sleep", "eat", "dazed", "kneel", "dying", "flight", "falling", "glide", "growth"]:
		if pose.has(key):
			rig.set(key, pose[key])
	if pose.has("dissolve"):
		rig.dissolve(pose["dissolve"], Color(1.0, 0.8, 0.5))
	if pose.has("growth"):
		rig.scale = Vector3.ONE * 0.45
	if pose.has("tier"):
		rig.dress({ "tier": pose["tier"] }, { "armor": pose["tier"] == 2, "bags": pose["tier"] == 2, "decor": pose["tier"] == 2 })
	if pose.has("speed"):
		var pace: float = info["speed"][pose["speed"]] if pose["speed"] < 2 else info["ride"].get("air", [10.0])[0]
		rig.speed = Vector3(0, 0, -pace)
	var time: float = pose.get("for", 1.0)
	if pose.has("act"):
		rig.animate(0.02)
		var move: Dictionary = info["secondary" if pose.has("second") else "primary"]
		rig.act(move["move"], 0.4)
		time = 0.27 if pose["act"] == 1 else 0.43
	for i in roundi(time / 0.01):
		rig.animate(0.01)
