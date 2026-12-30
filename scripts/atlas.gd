extends Node3D
## The map of the sky: islands, places worth knowing, and marks of the player and of other systems.

signal marks_changed

var main: Node
var marks := {} ## id -> { at: Vector3, kind, title }; not saved, their owners set them again


func setup(game: Node) -> void:
	main = game


## The interface is there now, and everything can be added to it: see add_page(), add_bar(), add_display(), set_rows()
## in hud.gd.
func join(_hud: Node) -> void:
	pass


# --- Marks ------------------------------------------------------------------

## Shows something on the map and the compass until unmark(). `kind` chooses the icon: "bag", "bed", "pin" ...
func mark(id: String, at: Vector3, kind: String, title: String) -> void:
	marks[id] = { "at": at, "kind": kind, "title": title }
	marks_changed.emit()


func unmark(id: String) -> void:
	if marks.erase(id):
		marks_changed.emit()


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	return {}


## Called with {} for a home that has nothing of this yet.
func load_data(_data: Dictionary) -> void:
	pass
