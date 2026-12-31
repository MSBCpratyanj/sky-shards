extends SceneTree
## Snapping and support rules. No window needed:
## godot --headless --path . --script res://tests/test_grid.gd

const Grid = preload("res://scripts/building/building_grid.gd")
var failed := 0


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1


func _initialize() -> void:
	var g := Grid.new()
	var wall := Vector4i(0, 0, 0, Grid.EDGE_Z)
	check(g.problem(wall, "wall") != "", "a wall needs a floor")
	check(g.problem(Vector4i(0, 1, 0, Grid.FLOOR), "base") != "", "foundations only on the ground")
	g.add(Vector4i(0, 0, 0, Grid.FLOOR), "base", 0)
	check(g.problem(wall, "wall") == "", "a wall stands on a foundation")
	check(g.problem(Vector4i(-1, 0, 0, Grid.EDGE_X), "wall") == "", "also on the side it shares with the next cell")
	check(g.problem(Vector4i(1, 0, 0, Grid.EDGE_X), "wall") != "", "but not one cell further")
	var upstairs := Vector4i(0, 1, 0, Grid.FLOOR)
	check(g.problem(upstairs, "floor") != "", "an upper floor needs a wall")
	g.add(wall, "wall", 0, false)
	check(g.problem(upstairs, "floor") != "", "a railing does not hold a floor")
	g.parts[wall]["holds"] = true
	check(g.problem(upstairs, "floor") == "", "a full wall does")
	check(g.problem(wall, "wall") != "", "two parts never share a place")
	check(g.problem(Vector4i(0, 1, 0, Grid.SPACE), "roof") == "", "a roof sits on the wall")
	g.add(Vector4i(0, 0, 0, Grid.SPACE), "stairs", 0)
	check(g.problem(upstairs, "floor") != "", "no floor over the stairs")
	check(Grid.uphill(0) == Vector3i(0, 0, -1), "stairs with turn 0 go towards -z")
	check(g.problem(Vector4i(0, 1, -1, Grid.FLOOR), "floor") == "", "a floor can start at the top of the stairs")
	check(g.problem(Vector4i(0, 1, 1, Grid.FLOOR), "floor") == "" , "and on the other cell of the wall")

	# A two-storey corner with a bridge: removing the wall drops what it carried, no more.
	g.add(Vector4i(0, 1, 1, Grid.FLOOR), "floor", 0)
	g.add(Vector4i(1, 1, 1, Grid.FLOOR), "floor", 0)
	g.add(Vector4i(0, 1, 1, Grid.EDGE_Z), "wall", 0, true)
	g.add(Vector4i(1, 0, 0, Grid.FLOOR), "floor", 0)
	check(g.loose().is_empty(), "everything is held")
	g.parts.erase(wall)
	var loose := g.loose()
	check(loose.size() == 3 and not Vector4i(1, 0, 0, Grid.FLOOR) in loose, "without the wall 3 parts fall")

	for turn in 4: # the rule for stairs and their model must agree
		var up := Grid.transform_of(Vector4i.ZERO, turn).basis * Vector3(0, 0, -1)
		check(up.is_equal_approx(Vector3(Grid.uphill(turn))), "stairs turn %d" % turn)
	print("Results: %d failed" % failed)
	quit(1 if failed > 0 else 0)
