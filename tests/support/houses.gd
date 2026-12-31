extends RefCounted
## Builds example buildings through the same calls as the player, for tests and pictures.

const Grid = preload("res://scripts/building/building_grid.gd")


## `plan` lists [id, x, storey, z, kind, turn]. Returns the building and what was refused.
static func build(building: Node3D, at: Transform3D, style: String, plan: Array) -> Dictionary:
	var result := { "building": null, "refused": [], "count": 0 }
	for row: Array in plan:
		var def: Dictionary = building.definition(row[0])
		var where := Vector4i(row[1], row[2], row[3], row[4])
		var spec := { "id": row[0], "style": style if def["styles"].has(style) else "wood", "building": result["building"],
				"place": where, "turn": row[5], "at": at * Grid.transform_of(where, row[5]) }
		var trouble: String = building.problem(spec)
		if trouble != "" or not building.place(spec):
			result["refused"].append("%s: %s" % [row, trouble])
			continue
		result["count"] += 1
		if result["building"] == null:
			result["building"] = building.buildings[-1]
		await building.get_tree().physics_frame
	return result


static func cottage() -> Array:
	var F := Grid.FLOOR
	var X := Grid.EDGE_X
	var Z := Grid.EDGE_Z
	var S := Grid.SPACE
	return [
		["foundation", 0, 0, 0, F, 0], ["foundation", 1, 0, 0, F, 0], ["foundation", 0, 0, -1, F, 0], ["foundation", 1, 0, -1, F, 0],
		["doorway", 0, 0, 0, Z, 0], ["window", 1, 0, 0, Z, 0], ["wall", 0, 0, -2, Z, 1], ["window", 1, 0, -2, Z, 1],
		["window", 1, 0, 0, X, 0], ["wall", 1, 0, -1, X, 0], ["wall", -1, 0, 0, X, 1], ["window", -1, 0, -1, X, 1],
		["roof", 0, 1, 0, S, 0], ["roof", 1, 1, 0, S, 0], ["roof", 0, 1, -1, S, 2], ["roof", 1, 1, -1, S, 2],
	]


## Two storeys with stairs, a terrace and a pyramid roof.
static func tower_house() -> Array:
	var F := Grid.FLOOR
	var X := Grid.EDGE_X
	var Z := Grid.EDGE_Z
	var S := Grid.SPACE
	var plan := []
	for x in 2:
		for z in 2:
			plan.append(["foundation", x, 0, -z, F, 0])
	for y in 2:
		plan.append_array([["doorway" if y == 0 else "window", 0, y, 0, Z, 0], ["window" if y == 0 else "wall", 1, y, 0, Z, 0],
				["wall", 0, y, -2, Z, 1], ["window", 1, y, -2, Z, 1], ["wall", 1, y, 0, X, 0],
				["window", 1, y, -1, X, 0], ["window", -1, y, 0, X, 1], ["wall", -1, y, -1, X, 1]])
		if y == 0:
			plan.append(["stairs", 1, 0, 0, S, 0])
			plan.append_array([["floor", 0, 1, 0, F, 0], ["floor", 0, 1, -1, F, 0], ["floor", 1, 1, -1, F, 0]])
	plan.append_array([["roof_corner", 1, 2, 0, S, 0], ["roof_corner", 1, 2, -1, S, 1], ["roof_corner", 0, 2, -1, S, 2], ["roof_corner", 0, 2, 0, S, 3]])
	return plan


## Gathers whatever grows on a plot and returns a place for a building just above its ground.
static func clear_plot(building: Node3D, middle: Vector3, half: float) -> Transform3D:
	for prop: Node3D in building.get_tree().get_nodes_in_group("harvestable"):
		if absf(prop.global_position.x - middle.x) < half + 1.5 and absf(prop.global_position.z - middle.z) < half + 1.5:
			building.harvest(prop)
			if prop.has_method("pick"): # the first time only takes the berries
				building.harvest(prop)
	for i in 3:
		await building.get_tree().physics_frame
	var highest := -INF
	for x: float in [-1.5, 1.5]:
		for z: float in [-1.5, 1.5]:
			highest = maxf(highest, building._sample_ground(Transform3D(Basis.IDENTITY, middle + Vector3(x, 0, z)))["highest"])
	return Transform3D(Basis.IDENTITY, Vector3(middle.x - 1.5, highest + 0.07, middle.z + 1.5))
