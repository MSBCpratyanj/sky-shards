extends Node3D
## Creates the parts of the game and connects them. Each part builds its own nodes.
##
## Options after `--` (used by tests and screenshots):
##   --parts=atmosphere,world   only create these parts
##   --time=6.5                 freeze the clock at this hour
##   --preset=high              graphics preset (see gfx.gd)
##   --isles=7,dunes            the outer sky with this seed, and only these isles; without a save there is none

const Keys = preload("res://scripts/core/keys.gd")
const Outer = preload("res://scripts/outer/outer.gd")

const Loading = preload("res://scripts/ui/loading.gd")

## In which folder of scripts/ each system lies. A new system needs a line here.
const FOLDERS := {
	"gfx": "core", "effects": "core", "save_game": "saves", "player": "player", "hook": "player",
	"world": "world", "underwater": "world", "anchor": "world", "discovery": "world", "restoration": "world", "resonance": "world", "spire": "world",
	"atmosphere": "sky", "sky": "sky", "supply": "sky", "outer": "outer", "ruins": "ruins", "wrecks": "wrecks", "dungeons": "dungeons",
	"guardians": "guardians", "bosses": "bosses", "creatures": "creatures", "companions": "creatures",
	"building": "building", "storage": "building", "energy": "machines", "gathering": "gathering", "weapons": "weapons", "survival": "survival",
	"progress": "progress", "levels": "progress", "tips": "progress", "hud": "ui", "photo_mode": "ui", "atlas": "ui/map", "sound": "sound",
}
const PLAYER_SYSTEMS: Array[String] = ["atlas", "gathering", "weapons", "survival", "storage", "hook", "levels", "supply", "tips"]

var gfx: Node
var atmosphere: Node3D
var world: Node3D
var effects: Node3D
var player: CharacterBody3D
var underwater: Node3D ## what one sees below the surface of the lakes
var building: Node3D
var anchor: Node3D
var creatures: Node3D
var hud: Node
var progress: Node ## facts, quests, technologies
var discovery: Node3D ## finding and surveying islands
var restoration: Node3D ## the health of the islands
var energy: Node3D ## the crystal energy network and its machines
var sky: Node3D ## calendar, weather, events, currents
var companions: Node ## mastery, expeditions, outposts
var wrecks: Node3D ## what drifts past
var guardians: Node3D ## the guardians of the ruins
var ruins: Node3D ## the ruins behind the islands
var outer: Node3D ## the isles of the outer sky
var bosses: Node3D ## the fights in the dungeons of the isles
var dungeons: Node3D ## the dungeons below them
var resonance: Node3D ## what docked islands do for each other
var spire: Node3D ## the monument at home
var gathering: Node3D ## the harvest tool
var weapons: Node3D ## the weapons of the player
var survival: Node3D ## hunger, cooking, sleeping, the bag after a knock-out
var atlas: Node3D ## the map and its marks
var storage: Node3D ## the crates
var hook: Node3D ## the grappling hook
var levels: Node3D ## experience and levels of the player
var supply: Node3D ## supply pods that fall from the sky
var tips: Node3D ## short hints at the right moment
var sound: Node3D ## everything that is heard; null when only some parts are created
var photo: Node ## the photo mode
var save_game: Node ## saves and loads the home; null when only some parts are created

var _parts := PackedStringArray()
var sky_number := 0 ## seed of the outer sky, 0 = there is none
var _isles := 0
var _only := PackedStringArray()


func _ready() -> void:
	Keys.setup()
	var loading: Node
	if Loading.wanted():
		loading = Loading.new()
		add_child(loading)
		for i in 2: # so that it is on the screen before the work begins
			await get_tree().process_frame
	var hour := -1.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--parts="):
			_parts = arg.trim_prefix("--parts=").split(",")
		elif arg.begins_with("--time="):
			hour = arg.trim_prefix("--time=").to_float()
		elif arg.begins_with("--isles="):
			for word in arg.trim_prefix("--isles=").split(","):
				if word.is_valid_int():
					_isles = word.to_int()
				else:
					_only.append(word)
					_isles = maxi(_isles, 1)

	gfx = _create("gfx")
	add_child(gfx)

	if _wants("atmosphere"):
		atmosphere = _create("atmosphere")
		if hour >= 0.0:
			atmosphere.time_of_day = hour
			atmosphere.day_minutes = 0.0
		add_child(atmosphere)
	if _parts.is_empty():
		save_game = _create("save_game")
		save_game.setup(self)
		save_game.open()
	if _wants("world"):
		world = _create("world")
		sky_number = _isles
		if save_game and save_game.enabled:
			sky_number = Outer.seed_of(save_game.data_read, save_game.home)
		if sky_number > 0:
			world.isles = Outer.plan(sky_number, _only, save_game.data_read.get("outer", {}) if save_game and save_game.data_read.get("outer") is Dictionary else {})
		add_child(world)
	if _wants("effects"):
		effects = _create("effects")
		add_child(effects)
	if _wants("player"):
		player = _create("player")
		player.spawn_point = world.get_spawn_point() if world else Vector3.ZERO
		player.position = player.spawn_point
		player.world = world
		add_child(player)
	if player and world:
		underwater = _create("underwater")
		underwater.setup(self)
		add_child(underwater)
	if _wants("building") and player:
		building = _create("building")
		building.setup(player, world)
		progress = _create("progress")
		progress.setup(building)
		add_child(progress)
		building.progress = progress
		add_child(building)
	if _wants("anchor") and building and world:
		anchor = _create("anchor")
		anchor.setup(player, world, building)
		add_child(anchor)
	if _wants("creatures") and building and world:
		creatures = _create("creatures")
		creatures.setup(player, world, building, atmosphere)
		add_child(creatures)
	if _wants("discovery") and creatures:
		discovery = _create("discovery")
		discovery.setup(player, world, progress)
		add_child(discovery)
		restoration = _create("restoration")
		restoration.setup(world, building, creatures, progress, discovery)
		add_child(restoration)
		progress.add_source("restoration", restoration.bonus)
		energy = _create("energy")
		energy.setup(world, building, progress, discovery, restoration, atmosphere)
		add_child(energy)
		for system: String in ["sky", "companions", "wrecks", "guardians"]:
			var node := _create(system)
			node.setup(self)
			set(system, node)
			add_child(node)
		energy.sky = sky
		world.sky = sky
		if anchor:
			anchor.sky = sky
			anchor.wrecks = wrecks
		building.cheap_bench = energy.bench_ready
		progress.add_source("companions", companions.bonus)
		ruins = _create("ruins")
		ruins.setup(self)
		add_child(ruins)
		discovery.ruins = ruins
		resonance = _create("resonance")
		resonance.setup(self)
		add_child(resonance)
		progress.add_source("resonance", resonance.bonus)
		spire = _create("spire")
		spire.setup(self)
		add_child(spire)
		outer = _create("outer")
		outer.number = sky_number
		outer.setup(self)
		add_child(outer)
		bosses = _create("bosses")
		bosses.setup(self)
		add_child(bosses)
		dungeons = _create("dungeons")
		dungeons.setup(self)
		add_child(dungeons)
		for system: String in PLAYER_SYSTEMS:
			var node := _create(system)
			node.setup(self)
			set(system, node)
			add_child(node)
	if _parts.is_empty():
		add_child(save_game)
		save_game.prepare(hour >= 0.0)
	if _wants("hud") and building:
		hud = _create("hud")
		hud.main = self
		hud.setup(player, building, atmosphere, anchor, save_game, creatures)
		if anchor:
			hud.choosing_island = func() -> bool: return anchor.step != anchor.Step.IDLE
		add_child(hud)
		if atlas:
			for system: String in PLAYER_SYSTEMS:
				get(system).join(hud)
			outer.join(hud)
		if bosses:
			bosses.join(hud)
		if atmosphere:
			photo = _create("photo_mode")
			photo.setup(self)
			add_child(photo) # after the hud, so that it gets the keys first
	_connect_parts()
	if progress and creatures:
		_connect_progress()
	if _wants("sound") and hud and levels:
		sound = _create("sound")
		sound.setup(self)
		add_child(sound)
	if player and progress and hud:
		player.fell_hard.connect(func(_harm: float) -> void:
			hud.show_toast("A hard landing. Hold %s in the air to open the glider" % hud.Keys.glyph("jump") if progress.knows("glider") else "A hard landing. Water breaks a fall"))
	if save_game:
		save_game.restore()
	if hud and save_game:
		preload("res://scripts/core/renderer_choice.gd").begin(get_tree(), hud.show_toast)
	if loading:
		loading.finish()


func _process(_delta: float) -> void:
	if player:
		RenderingServer.global_shader_parameter_set("player_position", player.global_position)


func _connect_parts() -> void:
	if player and effects:
		player.footstep.connect(effects.footstep)
		player.landed.connect(func(speed: float) -> void: effects.landed(player.global_position, speed))
		player.splashed.connect(effects.splash)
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
		building.part_loosened.connect(func(at: Vector3, kind: String) -> void:
			player.play_action("gather")
			if effects:
				effects.part_loosened(at, kind))
		building.part_removed.connect(func(at: Vector3, kind: String) -> void:
			player.play_action("gather")
			if effects:
				effects.part_removed(at, kind))

	if creatures and effects:
		creatures.loved.connect(effects.hearts)
		creatures.dust.connect(effects.creature_dust)
		creatures.smoke.connect(effects.smoke)
		creatures.struck.connect(effects.struck)
		creatures.powered.connect(func(at: Vector3, warm: bool) -> void: effects.zap(at, 0.7, 0.6, "blaze" if warm else "zap"))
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


## Values that are used every frame are copied from progress.gd when they change.
func apply_bonuses() -> void:
	progress.forget_bonuses()
	player.more_health = progress.bonus("health")
	world.regrow_factor = 1.0 + progress.bonus("regrow")


## What happens in the game becomes facts, see progress.gd.
func _connect_progress() -> void:
	progress.changed.connect(apply_bonuses)
	progress.mark("discovered home")
	if effects:
		discovery.read.connect(func(at: Vector3) -> void: effects.gather(at, "crystal"))
		restoration.mended.connect(func(at: Vector3, kind: String) -> void: effects.gather(at, "wood" if kind == "plants" else ("stone" if kind == "damage" else "crystal")))
		spire.framed.connect(func(at: Vector3) -> void: effects.gather(at, "stone"))
		spire.whole.connect(func(at: Vector3) -> void:
			effects.gather(at, "crystal")
			player.shake(0.5))
		ruins.lit.connect(func(at: Vector3, kind: String) -> void: effects.gather(at, kind))
		spire.repaired.connect(func(at: Vector3) -> void: effects.gather(at, "crystal"))
	building.harvested.connect(func(resource: String, amount: int, _at: Vector3) -> void:
		if resource != "":
			progress.note("gathered " + resource, amount)
			progress.note("gathered any", amount))
	building.built.connect(func(id: String, _body: Node3D) -> void:
		progress.note("built " + id)
		progress.note("built any")
		if building.definition(id)["slot"] == "base":
			progress.note("built base"))
	building.crafted.connect(func(id: String) -> void: progress.note("crafted " + id))
	creatures.noted.connect(_on_creature_noted)
	if anchor:
		anchor.docked.connect(func(island: Node3D, _seam: PackedVector3Array) -> void:
			if progress.mark("docked " + island.info["id"]):
				progress.mark("connected " + island.info["id"])
				progress.note("docked any"))


func _on_creature_noted(species: String, what: String) -> void:
	if what == "seen":
		if progress.mark("seen " + species):
			progress.note("species seen")
	elif what == "tamed" or what == "born":
		if progress.fact("tamed " + species) < 1.0:
			progress.note("species tamed")
		progress.note("tamed " + species)
		progress.note("tamed any")
		if what == "born":
			progress.note("bred any")
	elif what == "ridden":
		progress.mark("rode any")
		if progress.mark("rode " + species):
			progress.note("species ridden")


func _wants(part: String) -> bool:
	return _parts.is_empty() or part in _parts


func _create(part: String) -> Node:
	var node: Node = load("res://scripts/%s/%s.gd" % [FOLDERS[part], part]).new()
	node.name = part.capitalize()
	return node
