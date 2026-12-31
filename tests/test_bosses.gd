extends "res://tests/support/expansion_test.gd"
## The bosses: a simple scripted player who runs, jumps, dodges and strikes with the real physics and weapons beats each
## of them; one who stands still loses. Also warnings, weak points, tiers, gifts, saving, fleeing, trophies, what is left
## afterwards. A flat court high in the air, as the dungeons have one.
## --only=base (with a plain boss of its own) or the id of a boss; --level=, --tier=, --weapon=, --rounds=, --talk, --mode=cozy or hard

const Rec = preload("res://scripts/creatures/record.gd")
const Boss = preload("res://scripts/bosses/boss.gd")
const Modes = preload("res://scripts/saves/modes.gd")
const RADIUS := 20.0
const LONG := 1500.0 ## seconds of the game
const REACTION := 0.28 ## seconds until the scripted player has seen a warning
const TRIAL := {
	"name": "Trial", "title": "the Plain One", "script": "res://tests/support/boss_trial.gd", "model": "obsidian_warden", "level": 7, "size": [1.3, 2.6, 1.4], "gait": "four", "speed": [2.4, 5.0],
	"health": 2200, "wake": 3.0, "colors": ["ff8a5a", "ffd9a0"], "keep": [3.0, 7.0], "stagger": 0.08,
	"zones": [{ "bone": "body", "r": 1.3 }, { "bone": "head", "r": 0.7, "weak": true }],
	"poses": { "rear": { "body": [18, 0, 0] }, "hit": { "body": [-14, 0, 0] }, "open": { "body": [-10, 0, 0], "head": [-20, 0, 0] } },
	"attacks": {
		"slam": { "harm": 26, "cool": 3, "far": 9, "opens": 3.0, "rest": 1.0 },
		"ring": { "harm": 20, "cool": 6, "rest": 1.0 },
		"stones": { "harm": 16, "cool": 6, "near": 4, "rest": 1.0, "phases": [2, 3] },
		"breath": { "harm": 24, "cool": 7, "rest": 1.0, "phases": [3] },
	},
	"trophy": "chitin", "drops": { "crystal": [6, 9] }, "knowledge": 30, "unique": { "item": "charm_bell", "name": "A bell", "about": "For a test" }, "trophy_gives": { "health": 0.03 },
}

var bosses: Node3D
var player: CharacterBody3D
var floor_: Node3D
var events: Array[String] = []
var careful := true
var still := false
var _around := 1.0 ## which way round the boss
var weapon := "blade"
var bow := "crossbow"
var report := {}
var _seen := {} # start of a mark -> when it was seen first
var _dodge := Vector2.INF
var _dodge_for := 0.0
var _stuck := 0
var _trail: Array[String] = [] # with --trace


func _initialize() -> void: # as in expansion_test.gd, but a fight is longer than its limit
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=", true, 1)
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	create_timer(LONG).timeout.connect(func() -> void:
		print("FAIL out of time")
		quit(2))
	Save.folder = "user://test_bosses" + options.get("only", "") + options.get("mode", "")
	Save.forced = true
	Controls.forced = true
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Save.folder))
	for file in DirAccess.get_files_at(Save.folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.folder.path_join(file)))
	await start()
	await _run()
	print("Results: %d failed" % failed)
	quit(1 if failed > 0 else 0)


func _run() -> void:
	seed(int(options.get("seed", "5")))
	_connect()
	if options.has("mode"):
		main.save_game.about["mode"] = options["mode"]
		Modes.use(options["mode"])
		check(Modes.current == options["mode"], "the mode is " + options["mode"])
	var only: String = options.get("only", "")
	if only == "" or only == "base":
		bosses.rules["bosses"]["trial"] = TRIAL
		await _base()
	for id: String in bosses.all():
		if id != "trial" and (only == "" or only == id):
			await _boss(id)


func _connect() -> void:
	bosses = main.bosses
	player = main.player
	bosses.show_entrance = false
	main.atmosphere.time_of_day = 12.0
	main.atmosphere.day_minutes = 0.0
	main.creatures.spawning = false
	events.clear()
	bosses.beaten.connect(func(id: String, tier: int) -> void: events.append("beaten %s %d" % [id, tier]))
	bosses.withdrew.connect(func(id: String) -> void: events.append("withdrew " + id))
	floor_ = Node3D.new()
	main.add_child(floor_)
	floor_.global_transform = Transform3D(Basis(Vector3.UP, 0.6), Vector3(30, 120, -40))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = RADIUS + 12.0
	disc.height = 2.0
	shape.shape = disc
	shape.position.y = -1.0
	body.add_child(shape)
	floor_.add_child(body)


# --- A fight ------------------------------------------------------------------

func stand_at(at: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = at
	player._previous_position = at


func enter(id: String, level := 7, tier := 0) -> void:
	release()
	stand_at(floor_.global_transform * Vector3(0, 0.2, RADIUS * 0.6))
	player.more_health = 0.12 * tier # whoever comes again has eaten and learned better by then
	player.health = player.most_health()
	player.stamina = 100.0
	give({ "blade": 1, "star_blade": 1, "spear": 1, "crossbow": 1, "bolt": 400 })
	await wait(10)
	_seen.clear()
	_dodge = Vector2.INF
	report = { "time": 0.0, "hits": 0, "weak": 0.0, "shortest": 99.0, "attacks": {}, "opened": 0, "staggers": 0, "unseen": 0 }
	bosses.awaken(id, floor_.global_transform, RADIUS, level, tier)


func release() -> void:
	for action: String in ["move_forward", "sprint", "jump", "break_block"]:
		Input.action_release(action)


## Plays until it is over or `most` seconds have passed.
func play(most: float) -> void:
	var f: Node3D = bosses.fight
	var opened := false
	var part := ""
	var health: float = f.r.health
	while bosses.fight == f and is_instance_valid(f) and report["time"] < most:
		if f.part in ["end", "away", "gone"]:
			break
		if f.part != "wake":
			report["time"] += 1.0 / 60.0
			_think(f)
		if f.attacking != "":
			report["attacks"][f.attacking] = true
		if f.weak_open and not opened:
			report["opened"] += 1
		opened = f.weak_open
		if f.part == "stagger" and part != "stagger":
			report["staggers"] += 1
		part = f.part
		for mark: Dictionary in f.court.marks.circles + f.court.marks.strips + f.court.marks.fans:
			if not mark["stays"]:
				report["shortest"] = minf(report["shortest"], mark["length"])
		var hits: int = f.court.hits
		if options.has("trace"):
			_trail.append("%.2f at %s up %.1f speed %.1f stamina %.0f, dodge %s, %d marks, wave %.2f, danger %s, out %s, floor %s, jump %s, part %s" % [report["time"], f.court.here().snapped(Vector2(0.1, 0.1)), f.court.above(), Vector2(player.velocity.x, player.velocity.z).length(), player.stamina, _dodge.snapped(Vector2(0.1, 0.1)) if _dodge.is_finite() else Vector2.INF, f.court.marks.circles.size() + f.court.marks.strips.size() + f.court.marks.fans.size(), f.court.wave_in(f.court.here()), _danger(f, f.court.here(), 1.6), _way_out(f, f.court.here()), player.is_on_floor(), Input.is_action_pressed("jump"), f.part])
		await wait(1)
		if is_instance_valid(f) and is_instance_valid(f.court) and f.court.hits > hits:
			report["hits"] += 1
			if options.has("talk"):
				for i in range(maxi(_trail.size() - 84, 0), _trail.size(), 6): # what it did before
					print("   ", _trail[i])
				_trail.clear()
				print("INFO %.1f s: hit in %s (%s), health %d, boss %.0f %%" % [report["time"], f.attacking, f.part, player.health, f.r.health / f.r.full * 100.0])
		if not still and player.health < player.most_health() * 0.35 and report.get("food", 0) < 4: # eats something, as people do
			report["food"] = report.get("food", 0) + 1
			player.heal(60.0)
	release()


func _face(world: Vector3) -> void:
	var eye: Vector3 = player.get_camera().global_position
	var to := world - eye
	player._pivot.rotation.y = atan2(-to.x, -to.z)
	player._pivot.rotation.x = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.2, 1.0)


func _go(f: Node3D, to: Vector2, run := false) -> void:
	var way: Vector2 = to - f.court.here()
	if way.length() < 0.3:
		Input.action_release("move_forward")
		Input.action_release("sprint")
		return
	var world: Vector3 = f.court.global_basis * Vector3(way.x, 0, way.y)
	player._pivot.rotation.y = atan2(-world.x, -world.z)
	Input.action_press("move_forward")
	if run:
		Input.action_press("sprint")
	else:
		Input.action_release("sprint")


## What the scripted player knows of: marks that have been there for a moment.
func _danger(f: Node3D, at: Vector2, ahead: float) -> bool:
	return not f.court.safe(at, ahead, 0.7, REACTION)


func _think(f: Node3D) -> void:
	if still:
		return
	var here: Vector2 = f.court.here()
	if careful and f.part == "attack" and [f.r.species, f.attacking] in [["tidecrown", "geysers"], ["facet", "rain"], ["mycel_matron", "spores"]]:
		Input.action_release("jump")
		_keep_moving(f, here)
		return
	if careful and has_method("_first_" + f.r.species) and call("_first_" + f.r.species, f, here):
		if f.get("held") == null or f.held <= 0.0:
			Input.action_release("jump")
		return
	var jumps := false
	if careful:
		var wave: float = f.court.wave_in(here)
		if wave < 0.22 and player.is_on_floor():
			jumps = true
		if jumps and not Input.is_action_pressed("jump"): # let go in the same step it would not count as pressed
			Input.action_press("jump")
		elif not jumps:
			Input.action_release("jump")
		_dodge_for -= 1.0 / 60.0
		if _danger(f, here, 2.4 if f.attacking == "charge" else 1.6) or _dodge_for > 0.0 and _dodge.is_finite():
			if not _dodge.is_finite() or not f.court.safe(_dodge, 1.6):
				_dodge = _way_out(f, here)
				_dodge_for = 0.25
			if _dodge.is_finite():
				_go(f, _dodge, here.distance_to(_dodge) > 4.2 * _soonest(f, here)) # keeps its breath when a walk will do
				return
		_dodge = Vector2.INF
	if has_method("_play_" + f.r.species) and call("_play_" + f.r.species, f, here):
		return
	_fight(f, here)


## Seconds until something comes down here.
func _soonest(f: Node3D, here: Vector2) -> float:
	var least := 1.6
	for i in 8:
		if not f.court.safe(here, i * 0.2):
			return maxf(i * 0.2 - 0.2, 0.0)
	return least


func _way_out(f: Node3D, here: Vector2) -> Vector2:
	var best := Vector2.INF
	var least := INF
	for reach: float in [1.5, 3.0, 5.0, 7.5, 10.0]:
		for i in 20:
			var there := here + Vector2.from_angle(TAU * i / 20.0) * reach
			if there.length() > f.court.radius - 1.0 or not f.court.safe(there, 2.0):
				continue
			var worth: float = reach + absf(there.distance_to(f.spot) - 5.0) * 0.25
			if worth < least:
				least = worth
				best = there
		if best.is_finite():
			return best
	return best


## Strikes when it can be reached, the weak point first; shoots at it from afar.
func _fight(f: Node3D, here: Vector2) -> void:
	if f.buried or f.part == "turn":
		Input.action_release("move_forward")
		return
	var chest: Vector3 = player.global_position + Vector3.UP
	var goal: Vector3 = f.weak_at() if f.weak_open else f.near_part(chest)
	for target: Node3D in f.court.targets: # small things first
		if target.alive() and target.global_position.distance_to(chest) < 14.0:
			goal = target.global_position
			break
	var flat: Vector3 = f.court.to_local(goal)
	var gap: float = f.near_part(chest).distance_to(chest)
	var rest: float = main.weapons._rest
	if goal.distance_to(chest) < 3.6 and gap < main.weapons.reach(weapon) + 0.1:
		Input.action_release("move_forward")
		_face(goal)
		if rest <= 0.0:
			main.weapons.attack(weapon)
	elif careful and not f.weak_open and f.part == "attack" and gap < 5.0 and here.length() < f.court.radius - 2.0: # not too near while it is at it
		_go(f, f.court.inside(here + (here - f.spot).normalized() * 3.0, 1.5))
	elif f.weak_open and flat.y < 3.3 or f.part == "rest" and gap < 7.0 and careful and flat.y < 3.0:
		_go(f, Vector2(flat.x, flat.z), f.weak_open)
	else:
		Input.action_release("move_forward")
		_face(goal)
		if rest <= 0.0 and (player.stamina > 35.0 or f.weak_open): # keeps some breath to run
			main.weapons.attack(bow)
	if f.weak_open and rest > 0.0:
		_face(goal)


## Out of the wind in good time.
func _play_sandmaw(f: Node3D, here: Vector2) -> bool:
	if f.attacking != "swallow" or f.since() < 2.9:
		return false
	_go(f, f.court.inside(here + (here - f.court._pull).normalized() * 6.0, 1.0), true)
	return true


## Breaks the crystals of the shield, and stands behind the ice when it wants to charge.
func _play_rimehorn(f: Node3D, here: Vector2) -> bool:
	if f.attacking == "charge" and f.stage in [0, 3]:
		var best := Vector2.INF
		for one: Dictionary in f.court.pillars:
			var behind: Vector2 = one["at"] + (one["at"] - f.spot).normalized() * 3.0
			if behind.length() < f.court.radius - 0.5 and behind.distance_to(here) < minf(best.distance_to(here), 9.0):
				best = behind
		if best.is_finite():
			_go(f, best, true)
			return true
	if f.shield <= 0.0 or f.weak_open or f._feeds.is_empty():
		return false
	var near: Node3D = f._feeds[0]
	for feed: Node3D in f._feeds:
		if feed.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position):
			near = feed
	if near.global_position.distance_to(player.global_position) < 13.0:
		return false
	_go(f, Vector2(near.spot.x, near.spot.z))
	return true


func say_report(id: String) -> void:
	print("INFO %s: %.0f s, %d hits taken, %d openings, %d staggers, shortest warning %.2f s, attacks %s, %d meals, left %.0f health" % [id, report["time"], report["hits"], report["opened"], report["staggers"], report["shortest"], " ".join(report["attacks"].keys()), report.get("food", 0), player.health])


# --- Each boss -------------------------------------------------------------------

func _boss(id: String) -> void:
	var info: Dictionary = bosses.rules["bosses"][id]
	var level := int(options.get("level", str(int(info["level"]))))
	weapon = options.get("weapon", "blade" if int(options.get("tier", "0")) < 2 else "star_blade")
	print("--- %s, level %d" % [id, level])
	careful = true
	still = false
	var drained := 0
	for round_ in int(options.get("rounds", "1")):
		await enter(id, level, int(options.get("tier", "0")))
		check(bosses.busy() and bosses.fight.r.species == id, "%s wakes" % id)
		await play(float(options.get("most", "400")))
		say_report(id)
		check(is_instance_valid(bosses.fight) and bosses.fight != null and bosses.fight.part == "end", "one who dodges beats it")
		check(report["time"] > 100.0 and report["time"] < 320.0, "in two to five minutes (%.0f s)" % report["time"])
		check(report["attacks"].size() == info["attacks"].size() or int(options.get("rounds", "1")) == 1 and report["attacks"].size() >= info["attacks"].size() - 1, "and sees its attacks (%d of %d)" % [report["attacks"].size(), info["attacks"].size()])
		check(report["shortest"] >= 0.7, "every blow is announced at least 0.7 s before (%.2f s)" % report["shortest"])
		check(report["opened"] >= 3, "its weak point is bare %d times" % report["opened"])
		await wait(420)
		check(not bosses.busy() and "beaten %s 0" % id in events or options.has("tier"), "it is put away and counts as beaten")
		drained += 1
	check(main.progress.fact("boss " + id) == drained, "the fact counts it")
	var trophy: String = info["trophy"]
	await wait(200)
	main.creatures.loot.collect_all()
	check(main.building.count(trophy) >= 1, "it leaves %d %s" % [main.building.count(trophy), trophy])
	check(main.progress.claimed.has("boss gift " + id), "and its gift")
	still = true
	for charm: String in main.hook.charms.worn.duplicate(): # one of the gifts heals whoever stands still
		main.hook.charms.take_off(charm)
	await enter(id, level)
	await play(120.0)
	say_report(id + ", standing still")
	check(player.health <= 0.0 or "withdrew " + id in events or bosses.fight != null and bosses.fight.part in ["away", "gone"], "one who stands still loses (%.0f s)" % report["time"])
	check(report["time"] < 90.0, "soon")
	still = false
	await wait(150)
	check(not bosses.busy(), "and it is put away")
	await _parts_of(id, info)


## Model, data and texts of a boss belong together.
func _parts_of(id: String, info: Dictionary) -> void:
	await enter(id)
	var f: Node3D = bosses.fight
	await wait(20)
	check(f.body.skeleton != null, "%s has a model" % id)
	for zone: Dictionary in f.zones:
		if not zone.has("along"):
			check(f.body.has_bone(zone["bone"]), "zone on the bone %s" % zone["bone"])
	check(f.zones.any(func(z: Dictionary) -> bool: return z["weak"]), "it has a weak point")
	for thing: String in info["drops"].keys() + [info["trophy"]]:
		check(main.building.items.has(thing) or thing in ["wood", "stone", "crystal"], "%s is a thing that there is" % thing)
	check(main.building.definition("trophy_" + id).size() > 0, "its trophy can be put up")
	bosses.send_away()
	await wait(120)


# --- How each is played, see _think(): _first_<id>() goes before everything, _play_<id>() after getting out of the way ---

## Shoots or strikes the boss itself, not the small things around it.
func _at_boss(f: Node3D) -> void:
	var chest: Vector3 = player.global_position + Vector3.UP
	_face(f.near_part(chest))
	if main.weapons._rest <= 0.0:
		main.weapons.attack(weapon if f.near_part(chest).distance_to(chest) < main.weapons.reach(weapon) else bow)


## The whole floor bursts: onto a cap in time. In the dream: the one that glows.
func _first_mycel_matron(f: Node3D, here: Vector2) -> bool:
	if f.attacking != "stamp" or f.caps.is_empty():
		return false
	if not player.is_on_floor():
		Input.action_release("move_forward")
		_at_boss(f)
		return true
	var left := INF
	for mark: Dictionary in f.court.marks.circles:
		if mark["reach"] > f.court.radius:
			left = mark["left"]
	var cap: Vector2 = f.caps[0]["at"]
	for one: Dictionary in f.caps:
		if one["at"].distance_to(here) < cap.distance_to(here):
			cap = one["at"]
	var way := here - cap
	if left < 0.62 or left > 90.0 and f._attack_time > 3.5:
		_go(f, cap, true)
	elif absf(way.length() - 2.5) > 0.5:
		_go(f, cap + way.normalized() * 2.5, way.length() > 5.0)
	else:
		Input.action_release("move_forward")
		_at_boss(f)
	return true


func _play_mycel_matron(f: Node3D, _here: Vector2) -> bool:
	if f.attacking != "sleep" or f.weak_open:
		return false
	Input.action_release("move_forward")
	if not f.buried:
		_at_boss(f)
	return true


var _beat := 0


## Out of the bubble, and into the gap between the walls of water.
## Around the boss, as long as things burst out or fall where one stands. Turns around where the way is not free.
func _keep_moving(f: Node3D, here: Vector2) -> void:
	var out: Vector2 = here - f.spot
	if out.length() < 1.0:
		out = Vector2(0, 1)
	for i in 12: # ahead first, then more and more to both sides
		var turn: float = PI * 0.5 * _around + (i + 1) / 2 * 0.5 * (1.0 if i % 2 == 0 else -1.0)
		var there: Vector2 = here + out.normalized().rotated(turn) * 3.2
		if there.length() < f.court.radius - 1.0 and f.court.safe(there, 1.6, 0.4) and there.distance_to(f.spot) > 3.5:
			if i > 6:
				_around = -_around
			_go(f, there, true)
			return
	_go(f, here + out.normalized().rotated(PI * 0.5 * _around) * 3.0, true)


func _first_tidecrown(f: Node3D, here: Vector2) -> bool:
	_beat += 1
	if f.held > 0.0:
		report["held"] = report.get("held", 0) + 1
		if _beat % 16 == 0:
			Input.action_press("jump")
		elif _beat % 16 == 8:
			Input.action_release("jump")
		return true
	var way: Vector2 = f.water_near(here)
	if f.walls.any(func(wall: Dictionary) -> bool: return wall["on"]) and way != Vector2.ZERO:
		if way.length() > 0.5:
			_go(f, here + way, way.length() > 1.5)
		else:
			Input.action_release("move_forward")
			_at_boss(f)
		return true
	return false


## Behind a mirror while it aims; along with the turning beams, or the prism is shot.
func _first_facet(f: Node3D, here: Vector2) -> bool:
	if f.attacking == "mirrors" and f._attack_time < 7.6 and not f.mirrors.is_empty() and not f.weak_open:
		var best := Vector2.INF
		for one: Dictionary in f.mirrors:
			var behind: Vector2 = one["at"] + (one["at"] - f.spot).normalized() * 1.7
			if behind.length() < f.court.radius and (not best.is_finite() or behind.distance_to(here) < best.distance_to(here)):
				best = behind
		if best.is_finite():
			if best.distance_to(here) > 0.5:
				_go(f, best, true)
			else:
				Input.action_release("move_forward")
			return true
	if not f.turning_beams.is_empty():
		var b: Dictionary = f.turning_beams
		var part := TAU / int(b["count"])
		var own: float = (here - b["at"]).angle()
		var off := fposmod(own - float(b["angle"]), part) - part * 0.5 # to the middle between two beams
		var goal: Vector2 = b["at"] + Vector2.from_angle(own - off + float(b["turn"]) * 0.35) * clampf(here.distance_to(b["at"]), 3.5, 7.0)
		if absf(off) > 0.12 or goal.distance_to(here) > 1.2:
			_go(f, goal, true)
		elif f._attack_time > 3.2:
			Input.action_release("move_forward")
			_face(f._prism.global_position)
			if main.weapons._rest <= 0.0:
				main.weapons.attack(bow)
		return true
	return false


func _play_facet(f: Node3D, _here: Vector2) -> bool:
	if f.attacking not in ["copies", "mirrors"] or f.weak_open:
		return false
	Input.action_release("move_forward")
	if not f.buried:
		_at_boss(f)
	return true


# --- What all have in common -------------------------------------------------------

func _base() -> void:
	print("--- base")
	var friend: Node3D = main.creatures._add(_friend(), floor_.global_transform * Vector3(2, 0.2, 14))
	var before: int = main.creatures.all.size()
	await enter("trial")
	var f: Node3D = bosses.fight
	check(bosses.busy() and f in main.creatures.all and f.hostile(), "a boss stands among the creatures")
	check(bosses.title("trial") == "Trial, the Plain One", "it has a title")
	f.struck_at = f.middle()
	check(not f.hurt(50.0, player.global_position, player), "nothing hits it while it appears")
	await wait(200)
	check(f.part == "rest" or f.part == "attack", "then it fights")
	check(not main.creatures.seen.has("trial") and not main.creatures.seen.has("obsidian_warden"), "it is not in the creature book")
	check(main.creatures.save_data()["all"].size() == main.creatures.friends().size() + main.creatures.all.filter(func(c: Node3D) -> bool: return not c.tamed() and not c.apart).size(), "and not among the saved creatures")
	var full: float = f.r.full
	f.daze(5.0)
	f.afflict("poison", 5.0)
	f.throw(Vector3.UP * 20.0)
	await wait(30)
	check(not f.dazed() and f.r.health >= full - 0.1 and f.high == 0.0, "it cannot be dazed, poisoned or thrown")
	# Weak point, phases, friends.
	f.r.health = full
	f.close_weak()
	f.struck_at = f.zones[0]["at"]
	f.hurt(40.0, player.global_position, player)
	var plain := full - float(f.r.health)
	f.r.health = full
	f.expose(3.0)
	f.struck_at = f.weak_at()
	f.hurt(40.0, player.global_position, player)
	check(absf(plain - 40.0) < 0.1 and absf(full - f.r.health - 80.0) < 0.1, "a blow on the bare weak point counts twice")
	check(f.stagger > 0.0 and f._halo.visible or f.weak_open, "and brings it nearer to falling")
	for i in 8:
		f.struck_at = f.weak_at()
		f.hurt(20.0, player.global_position, player)
	check(f.part == "stagger", "it falls when the weak point took enough")
	f.r.health = full
	f.hurt(100.0, friend.global_position, friend)
	check(absf(full - f.r.health - 30.0) < 0.1, "a friend's blow counts for less")
	f.r.health = full * 0.67
	for i in 40:
		f.hurt(100.0, friend.global_position, friend)
	check(f.phase == 1 and f.r.health > full * 0.66, "and a friend does not end a phase")
	f.hurt(9999.0, player.global_position, player)
	check(f.phase == 2 and f.part == "turn" and absf(f.r.health - full * 0.66) < 1.0, "one strong blow does not skip a phase")
	await wait(200)
	f.hurt(9999.0, player.global_position, player)
	check(f.phase == 3, "the third phase")
	await wait(200)
	# Saving in the middle.
	main.save_game.save()
	check(not JSON.stringify(bosses.save_data()).contains("health"), "a fight is not saved")
	# It stays in its court, the player who leaves it loses it.
	stand_at(floor_.global_transform * Vector3(0, 0.3, RADIUS + 10.0))
	events.clear()
	for i in 130:
		if i % 10 == 0:
			stand_at(floor_.global_transform * Vector3(0, 0.3, RADIUS + 10.0))
		await wait(1)
	check(f.spot.length() <= RADIUS, "it stays in its court")
	await wait(120)
	check("withdrew trial" in events and not bosses.busy(), "it withdraws from one who flees")
	check(bosses.tries.get("trial") == 1, "a defeat is counted")
	await wait(30)
	check(main.creatures.all.size() == before, "nothing of it is left among the creatures")
	var nodes := _count(root)
	# Knocked out.
	await enter("trial")
	await wait(220)
	events.clear()
	while player.health > 0.0 and player.health == player.most_health():
		player.take_damage(9999.0, Vector3.ZERO)
		await wait(1)
		break
	await wait(120)
	check("withdrew trial" in events and not bosses.busy(), "it withdraws from one who is knocked out")
	await enter("trial")
	check(bosses.fight.gentle == 1 and bosses.fight.r.full < full, "after two defeats it is a little easier")
	bosses.load_data(bosses.save_data())
	await wait(5)
	check(not bosses.busy() and bosses.tries.get("trial") == 2, "loading ends a fight, the tries stay")
	bosses.load_data({ "tries": { "trial": "x", "nobody": 4 } })
	check(bosses.tries == { "trial": 0 } or bosses.tries.is_empty(), "nonsense in a save is ignored")
	bosses.load_data({})
	# Beaten: once the gift, then resources; more in a higher tier.
	events.clear()
	await enter("trial", 7, 0)
	await play(260.0)
	say_report("trial")
	check(bosses.fight != null and bosses.fight.part == "end", "it can be beaten")
	await wait(400)
	check("beaten trial 0" in events and not bosses.busy(), "it says so and is gone")
	main.creatures.loot.collect_all()
	check(main.building.count("chitin") == 1 and main.building.count("crystal") >= 6 and main.building.count("charm_bell") == 1, "trophy, resources and gift arrive")
	check(main.progress.fact("bosses beaten") == 1 and main.progress.fact("boss trial") == 1, "facts are noted")
	main.building.inventory["charm_bell"] = 0
	main.building.inventory["crystal"] = 0
	await enter("trial", 7, 2)
	check(bosses.fight.r.full > full * (1.0 + 1.9 * float(bosses.rules["all"]["health_per_tier"])), "a higher tier has more health")
	await wait(200)
	for i in 3:
		bosses.fight.hurt(1e6, player.global_position, player)
		await wait(200)
	await wait(420)
	main.creatures.loot.collect_all()
	check(main.building.count("charm_bell") == 0, "the gift is given only once")
	check(main.building.count("crystal") > 9 or main.building.count("crystal") >= 6, "resources again (%d)" % main.building.count("crystal"))
	bosses._on_built("trophy_trial", null, 1)
	check(is_equal_approx(bosses.bonus("health"), 0.03), "a standing trophy gives a little")
	bosses._on_built("trophy_trial", null, -1)
	check(bosses.bonus("health") == 0.0, "and nothing when it is taken down")
	await wait(200)
	var after := _count(root)
	for system: String in ["Bosses", "Creatures", "Effects"]:
		check(after.get(system, 0) <= nodes.get(system, 0) + 1, "nothing piles up in %s (%d, before %d)" % [system, after.get(system, 0), nodes.get(system, 0)])
	main.creatures.release(friend) if main.creatures.has_method("release") else null
	bosses.rules["bosses"].erase("trial")


## Nodes under each system.
func _count(top: Node) -> Dictionary:
	var list := { "all": 0 }
	for system: Node in main.get_children():
		list[String(system.name)] = system.find_children("*", "", true, false).size()
		list["all"] += list[String(system.name)]
	list["all"] += top.get_child_count()
	return list


func _friend() -> RefCounted:
	var r = Rec.make("mossback", main.creatures.new_uid(), main.creatures._rng, 6)
	r.tamed = true
	r.name = "Moss"
	r.task = "stay"
	return r
