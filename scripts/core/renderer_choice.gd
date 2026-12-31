extends RefCounted
## Remembers which renderer the player chose, also after the game was closed.
##
## Godot picks the renderer long before any script runs. It reads one more settings file for that, named in project.godot
## (application/config/project_settings_override): user://renderer.cfg. So the choice is there from the first picture on,
## without a second start, and nothing outside the player's own folder is written.
##
## A renderer that does not run on this PC must not lock the player out: the menu restarts the game with the choice only as
## an argument, and it is written down after the game has really run with it for a while.

const FILE := "user://renderer.cfg"
const METHODS: Array[String] = ["forward_plus", "gl_compatibility"]
const TRIAL := "--keep-renderer" ## asks the restarted game to remember what it was started with
const PROVEN := 8.0 ## seconds that it has to run first

static var file := FILE ## tests use another one


## Called when the game has started. `tell` shows a text to the player.
static func begin(tree: SceneTree, tell: Callable) -> void:
	if not TRIAL in OS.get_cmdline_user_args():
		return
	tree.create_timer(PROVEN).timeout.connect(func() -> void:
		var text := settle(asked(OS.get_cmdline_args()), RenderingServer.get_current_rendering_method())
		if text != "" and tell.is_valid():
			tell.call(text))


## What the command line asks for, or "".
static func asked(args: PackedStringArray) -> String:
	var i := args.rfind("--rendering-method")
	return args[i + 1] if i >= 0 and i + 1 < args.size() else ""


## Writes the choice down if it is what runs now. Returns what the player should know, or "".
static func settle(wanted: String, running: String) -> String:
	if not wanted in METHODS:
		return ""
	if wanted != running:
		return "This PC cannot use the renderer that you chose"
	return "" if remember(wanted) else "The renderer could not be remembered: it lasts until you quit"


## False if the file cannot be written.
static func remember(method: String) -> bool:
	if not method in METHODS:
		return false
	var out := FileAccess.open(file, FileAccess.WRITE)
	if out == null:
		return false
	out.store_string("; The renderer chosen in the menu of Sky Shards. Without this file the game chooses by itself.\nconfig_version=5\n\n[rendering]\n\nrenderer/rendering_method=\"%s\"\n" % method)
	out.close()
	return remembered() == method


## The choice in the file, or "" if there is none that can be used.
static func remembered() -> String:
	var read := ConfigFile.new()
	if not FileAccess.file_exists(file) or read.load(file) != OK:
		return ""
	var method: Variant = read.get_value("rendering", "renderer/rendering_method", "")
	return method if method is String and method in METHODS else ""
