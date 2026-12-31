extends RefCounted
## Which key does what. The player can change them on the Controls page; changes are kept in
## user://keys.cfg. glyph() is what the interface shows for an action.

const Controls = preload("res://scripts/core/controls.gd")

const FILE := "user://keys.cfg"
const DEFAULTS := {
	"move_forward": KEY_W, "move_back": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
	"jump": KEY_SPACE, "sprint": KEY_SHIFT, "descend": KEY_C,
	"use": KEY_E, "eat": KEY_H,
	"build_menu": KEY_B, "rotate_part": KEY_R, "raise_part": KEY_F, "switch_material": KEY_T, "empty_hands": KEY_Q,
	"creature_special": KEY_X, "creature_attack": KEY_V, "call_creatures": KEY_G, "creature_page": KEY_K, "journal": KEY_J, "inventory": KEY_I, "map": KEY_M, "hook": KEY_Z, "build_view": KEY_N, "photo": KEY_F9,
	"slot_1": KEY_1, "slot_2": KEY_2, "slot_3": KEY_3, "slot_4": KEY_4,
	"slot_5": KEY_5, "slot_6": KEY_6, "slot_7": KEY_7, "slot_8": KEY_8,
}
const BUTTONS := { "break_block": MOUSE_BUTTON_LEFT, "place_block": MOUSE_BUTTON_RIGHT }
## Those that can be changed, with their names.
const NAMES := {
	"move_forward": "Forwards", "move_back": "Backwards", "move_left": "Left", "move_right": "Right",
	"jump": "Jump, fly up, glide", "sprint": "Sprint", "descend": "Fly down, dive, stop building", "use": "Use, ride, get off", "eat": "Eat",
	"creature_special": "Mount: special ability", "creature_attack": "Friends: attack", "call_creatures": "Call friends and mount",
	"inventory": "Inventory", "map": "Map", "journal": "Journal", "creature_page": "Creatures, mount inventory", "raise_part": "Raise, feed a friend", "switch_material": "Material, stay or come",
	"build_menu": "Build menu", "rotate_part": "Rotate", "empty_hands": "Put away, boost of the mount", "build_view": "Building: view from above", "hook": "Grappling hook",
	"photo": "Photo mode",
}


static func setup() -> void:
	var file := ConfigFile.new()
	var saved := Controls.may_capture() and file.load(FILE) == OK
	for action: String in DEFAULTS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		if InputMap.action_get_events(action).is_empty():
			var code := int(file.get_value("keys", action, DEFAULTS[action])) if saved and NAMES.has(action) else int(DEFAULTS[action])
			_bind(action, code if code > 0 else int(DEFAULTS[action]))
	for action: String in BUTTONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var button := InputEventMouseButton.new()
			button.button_index = BUTTONS[action]
			InputMap.action_add_event(action, button)


static func _bind(action: String, code: int) -> void:
	InputMap.action_erase_events(action)
	var key := InputEventKey.new()
	key.physical_keycode = code as Key
	InputMap.action_add_event(action, key)


static func code(action: String) -> int:
	for event in InputMap.action_get_events(action) if InputMap.has_action(action) else []:
		if event is InputEventKey:
			return event.physical_keycode
	return DEFAULTS.get(action, 0)


## Gives an action another key. An action that had this key gets the old one of the first.
static func change(action: String, key: int) -> void:
	var before := code(action)
	for other: String in NAMES:
		if other != action and code(other) == key:
			_bind(other, before)
	_bind(action, key)
	_save()


static func reset() -> void:
	for action: String in NAMES:
		_bind(action, DEFAULTS[action])
	_save()


static func _save() -> void:
	if not Controls.may_capture():
		return
	var file := ConfigFile.new()
	for action: String in NAMES:
		file.set_value("keys", action, code(action))
	file.save(FILE)


static func glyph(action: String) -> String:
	if BUTTONS.has(action):
		return "mouse_left" if BUTTONS[action] == MOUSE_BUTTON_LEFT else "mouse_right"
	return key_name(code(action))


static func key_name(key: int) -> String:
	return { KEY_ESCAPE: "Esc", KEY_CTRL: "Ctrl", KEY_SHIFT: "Shift", KEY_SPACE: "Space" }.get(key, OS.get_keycode_string(key as Key))
