extends RefCounted
## Whether the player is in control (mouse captured). Tests set `forced` instead of
## capturing the real mouse, so they never disturb whoever is using the computer.

static var forced := false


static func active() -> bool:
	return forced or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


## False in test, screenshot and benchmark runs.
static func may_capture() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out") or arg.begins_with("--bench"):
			return false
	return not "--script" in OS.get_cmdline_args()


static func capture() -> void:
	if may_capture():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


static func release() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
