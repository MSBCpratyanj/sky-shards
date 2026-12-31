extends SceneTree
## Loads every script, so mistakes show up at once. Run with --headless. Also looks that no script or shader lies outside
## the folders of the features, see "Where things are" in CLAUDE.md.


func _initialize() -> void:
	var bad := 0
	for folder in _folders("res://scripts") + _folders("res://tests"):
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				var script: GDScript = load(folder.path_join(file))
				if script == null or not script.can_instantiate():
					bad += 1
					print("FAIL ", folder.path_join(file))
	for loose in Array(DirAccess.get_files_at("res://scripts")) + Array(DirAccess.get_files_at("res://shaders")):
		if loose.get_extension() in ["gd", "gdshader", "gdshaderinc"] and loose != "main.gd":
			bad += 1
			print("FAIL ", loose, " belongs into a folder")
	print("Results: %d failed" % bad)
	quit(1 if bad > 0 else 0)


## The folder and all folders in it, so that a new one is not forgotten.
func _folders(at: String) -> Array[String]:
	var all: Array[String] = [at]
	for inner in DirAccess.get_directories_at(at):
		all.append_array(_folders(at.path_join(inner)))
	return all
