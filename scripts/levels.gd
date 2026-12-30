extends Node3D
## The level of the player: experience for what one does, and knowledge for each new level.

var main: Node


func setup(game: Node) -> void:
	main = game


## The interface is there now, and everything can be added to it: see add_page(), add_bar(), add_display(), set_rows()
## in hud.gd.
func join(_hud: Node) -> void:
	pass


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	return {}


## Called with {} for a home that has nothing of this yet.
func load_data(_data: Dictionary) -> void:
	pass
