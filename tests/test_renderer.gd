extends SceneTree
## The renderer chosen in the menu stays chosen: the file, broken files, and new games that read it. The games started here
## are headless and get a user folder of their own under .godot, so nothing of the player is touched.

const Choice = preload("res://scripts/core/renderer_choice.gd")
const Menu = preload("res://scripts/ui/pages/hud_menu.gd")

var failed := 0


func _initialize() -> void:
	if "--tell" in OS.get_cmdline_user_args(): # one of the games that are started below
		print("METHOD ", ProjectSettings.get_setting("rendering/renderer/rendering_method"), " NAME ", ProjectSettings.get_setting("application/config/name"), " RUNS ", RenderingServer.get_current_rendering_method())
		quit()
		return
	Choice.file = "user://test_renderer.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Choice.file))
	_file()
	_arguments()
	_starts()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Choice.file))
	print("Results: %d failed" % failed)
	quit(1 if failed > 0 else 0)


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1


func _file() -> void:
	check(ProjectSettings.get_setting("application/config/project_settings_override") == Choice.FILE, "project.godot names the file")
	check(Choice.remembered() == "", "nothing is remembered at first")
	check(Choice.settle("gl_compatibility", "gl_compatibility") == "" and Choice.remembered() == "gl_compatibility", "what runs is written down")
	check(Choice.settle("forward_plus", "gl_compatibility") != "" and Choice.remembered() == "gl_compatibility", "what does not run is not, and the player is told")
	check(Choice.settle("forward_plus", "forward_plus") == "" and Choice.remembered() == "forward_plus", "and back again")
	check(Choice.settle("", "forward_plus") == "" and not Choice.remember("dreams"), "nonsense is left out")
	for text: String in ["", "[[[", "[rendering]\nrenderer/rendering_method=5", "[rendering]\nrenderer/rendering_method=\"mobile\""]:
		FileAccess.open(Choice.file, FileAccess.WRITE).store_string(text)
		check(Choice.remembered() == "", "a broken file counts as none: " + text.replace("\n", " ").left(40))
	Choice.file = "user://no such folder/renderer.cfg"
	check(Choice.settle("gl_compatibility", "gl_compatibility") != "", "a folder that cannot be written: a kind message, no error")
	Choice.file = "user://test_renderer.cfg"


func _arguments() -> void:
	var args := Menu.restart_arguments("gl_compatibility")
	check(Choice.asked(args) == "gl_compatibility", "the restarted game is asked for the renderer")
	check(args.count(Choice.TRIAL) == 1 and args.find("--") < args.find(Choice.TRIAL) and args.find("--") >= 0, "and to remember it")
	check(Choice.asked(PackedStringArray(["--path", "x"])) == "" and Choice.asked(PackedStringArray(["--rendering-method"])) == "", "without an argument nothing is asked")


## Real starts with a user folder of their own.
func _starts() -> void:
	var base := ProjectSettings.globalize_path("res://.godot/test_renderer")
	var folder := base.path_join("Godot/app_userdata/Sky Shards")
	DirAccess.make_dir_recursive_absolute(folder)
	var was := OS.get_environment("APPDATA")
	OS.set_environment("APPDATA", base)
	var target := folder.path_join("renderer.cfg")
	DirAccess.remove_absolute(target)
	check("METHOD forward_plus NAME Sky Shards" in _start(), "without a file the game chooses by itself")
	Choice.file = target
	for method: String in ["gl_compatibility", "forward_plus"]:
		Choice.remember(method)
		var said := _start()
		check("METHOD %s NAME Sky Shards" % method in said and not "ERROR" in said, "a new game starts with %s" % method)
	FileAccess.open(target, FileAccess.WRITE).store_string("")
	check("METHOD forward_plus NAME Sky Shards" in _start(), "an empty file does no harm")
	DirAccess.remove_absolute(target)
	OS.set_environment("APPDATA", was)


func _start() -> String:
	var out := []
	OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/test_renderer.gd", "--", "--tell"], out, true)
	return "\n".join(out)
