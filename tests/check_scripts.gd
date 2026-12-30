extends SceneTree
## Loads every script, so mistakes show up at once. Run with --headless.


func _initialize() -> void:
	var bad := 0
	for folder: String in ["res://scripts", "res://scripts/creatures", "res://scripts/ruins", "res://scripts/journal", "res://scripts/sky", "res://scripts/wrecks", "res://scripts/guardians", "res://scripts/biomes", "res://scripts/outer", "res://scripts/dungeons", "res://scripts/dungeons/rooms", "res://tests"]:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				var script: GDScript = load(folder.path_join(file))
				if script == null or not script.can_instantiate():
					bad += 1
					print("FAIL ", folder.path_join(file))
	print("Results: %d failed" % bad)
	quit(1 if bad > 0 else 0)
