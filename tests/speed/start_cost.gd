extends SceneTree
## How long each system takes when the game starts. Every system is timed from its creation to that of the next.
## godot --headless --path . --script res://tests/speed/start_cost.gd   (headless: without the work of the graphics card)

var _last := 0
var _name := ""


func _initialize() -> void:
	await process_frame
	var main: Node = load("res://main.tscn").instantiate()
	main.child_entered_tree.connect(_next)
	_last = Time.get_ticks_msec()
	var begin := _last
	root.add_child(main)
	_next(null)
	print("INFO total %d ms" % (Time.get_ticks_msec() - begin))
	quit()


func _next(node: Node) -> void:
	var now := Time.get_ticks_msec()
	if _name != "" and now - _last > 15:
		print("INFO %5d ms %s" % [now - _last, _name])
	_last = now
	_name = str((node.get_script() as Script).resource_path.get_file()) if node and node.get_script() else ""
