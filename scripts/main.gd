extends Node3D
## Creates the parts of the game and connects them. Each part builds its own nodes.
##
## Options after `--` (used by tests and screenshots):
##   --parts=atmosphere,world   only create these parts
##   --time=6.5                 freeze the clock at this hour
##   --preset=high              graphics preset (see gfx.gd)

const Keys = preload("res://scripts/keys.gd")

var gfx: Node
var atmosphere: Node3D
var world: Node3D
var effects: Node3D
var player: CharacterBody3D
var building: Node3D
var anchor: Node3D
var creatures: Node3D
var hud: Node
var save_game: Node ## saves and loads the home; null when only some parts are created

var _parts := PackedStringArray()


func _ready() -> void:
	Keys.setup()
	var hour := -1.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--parts="):
			_parts = arg.trim_prefix("--parts=").split(",")
		elif arg.begins_with("--time="):
			hour = arg.trim_prefix("--time=").to_float()

	gfx = _create("gfx")
	add_child(gfx)

	if _wants("atmosphere"):
		atmosphere = _create("atmosphere")
		if hour >= 0.0:
			atmosphere.time_of_day = hour
			atmosphere.day_minutes = 0.0
		add_child(atmosphere)
	if _wants("world"):
		world = _create("world")
		add_child(world)
	if _wants("effects"):
		effects = _create("effects")
		add_child(effects)
	if _wants("player"):
		player = _create("player")
		player.spawn_point = world.get_spawn_point() if world else Vector3.ZERO
		player.position = player.spawn_point
		add_child(player)
	if _wants("building") and player:
		building = _create("building")
		building.setup(player, world)
		add_child(building)
	if _wants("anchor") and building and world:
		anchor = _create("anchor")
		anchor.setup(player, world, building)
		add_child(anchor)
	if _wants("creatures") and building and world:
		creatures = _create("creatures")
		creatures.setup(player, world, building, atmosphere)
		add_child(creatures)
	if _parts.is_empty():
		save_game = _create("save_game")
		save_game.setup(self)
		add_child(save_game)
		save_game.prepare(hour >= 0.0)
	if _wants("hud") and building:
		hud = _create("hud")
		hud.setup(player, building, atmosphere, anchor, save_game, creatures)
		if anchor:
			hud.choosing_island = func() -> bool: return anchor.step != anchor.Step.IDLE
		add_child(hud)
	_connect_parts()
	if save_game:
		save_game.restore()


func _process(_delta: float) -> void:
	if player:
		RenderingServer.global_shader_parameter_set("player_position", player.global_position)


func _connect_parts() -> void:
	if player and effects:
		player.footstep.connect(effects.footstep)
		player.landed.connect(func(speed: float) -> void: effects.landed(player.global_position, speed))
	if building:
		building.harvested.connect(func(resource: String, _amount: int, at: Vector3) -> void:
			if player.mount == null:
				player.play_action("gather")
			if effects:
				effects.gather(at, resource))
		building.part_placed.connect(func(at: Vector3, kind: String) -> void:
			player.play_action("place")
			if effects:
				effects.part_placed(at, kind))
		building.part_removed.connect(func(at: Vector3, kind: String) -> void:
			player.play_action("gather")
			if effects:
				effects.part_removed(at, kind))

	if creatures and effects:
		creatures.loved.connect(effects.hearts)
		creatures.dust.connect(effects.creature_dust)
		creatures.smoke.connect(effects.smoke)
		creatures.struck.connect(effects.struck)
		creatures.leaves.connect(effects.leaves)
		creatures.crumbled.connect(effects.crumble)
	if anchor:
		anchor.docked.connect(func(_island: Node3D, seam: PackedVector3Array) -> void:
			if save_game:
				save_game.save()
			player.shake(1.0)
			if effects:
				effects.docked(seam))
		if effects:
			anchor.hooked.connect(func(at: Vector3) -> void: effects.gather(at, "crystal"))
			anchor.pulling.connect(effects.crumble)


func _wants(part: String) -> bool:
	return _parts.is_empty() or part in _parts


func _create(part: String) -> Node:
	var node: Node = load("res://scripts/%s.gd" % part).new()
	node.name = part.capitalize()
	return node
