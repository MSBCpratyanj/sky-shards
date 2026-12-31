extends "res://scripts/bosses/foe.gd"
## Base of every boss: entrance, three phases, attacks, the weak point, stagger, the grand end. bosses.gd makes it in its
## court (court.gd), the numbers are in data/bosses.json, and scripts/bosses/<id>.gd extends this file. How to make one:
## docs/BOSSES.md.
##
## A boss overrides: prepare(), attack(id, t), and as it likes entrance(t), roam(delta), turned(phase), opened(), closed(),
## soften(zone, amount), blow_felt(zone, amount), pose_more(delta), ending(t). Places are Vector2(x, z) in the court.
##
## `part` is what it does: wake (entrance), rest (between attacks), attack, open (after a large attack: its weak point is
## bare), stagger (the weak point took enough), turn (into the next phase, nothing harms it), end (beaten), away.

signal finished(beaten: bool)
signal changed ## something that the health bar shows
signal spoke(text: String)

const BossRig = preload("res://scripts/bosses/boss_rig.gd")
const Court = preload("res://scripts/bosses/court.gd")
const PHASES := [1.0, 0.66, 0.33, 0.0]
const OWN := 0.25 ## metres of air that it keeps to the player

var court: Court ## where it fights: warnings, blows, things that fly
var data: Dictionary ## all of data/bosses.json
var part := "wake"
var part_time := 0.0
var phase := 1
var tier := 0
var gentle := 0 ## 0, 1, 2: how much easier it has become after defeats
var spot := Vector2.ZERO
var high := 0.0 ## metres of its feet above the floor
var yaw := 0.0 ## in the court; 0 looks towards -z
var weak_open := false
var stagger := 0.0 ## 0..1, full: it falls
var mark_color := Color(1.0, 0.36, 0.26)
var attacking := "" ## id of the attack that runs
var body: BossRig ## the same as rig
var tempo := 1.0 ## how fast time runs in an attack
var stage := 0 ## part of an attack that is made of several, see step()

var _attack_time := 0.0
var _attack_before := -1.0
var _stage_from := 0.0
var _rest := 1.0
var _waits := {} # attack -> seconds
var _last: Array[String] = []
var _queue: Array[String] = []
var _open_left := 0.0
var _goal2 := Vector2.INF
var _speed2 := 0.0
var _shown := Vector2.INF
var _shown_high := 0.0
var _shown_yaw := 0.0
var _halo: MeshInstance3D
var _said := {}
var _high_up := 0.0 # seconds that the player has been out of reach
var _glow := 1.0
var _harmed := {} # who -> how much, for tests
var _solid: Array[Dictionary] = []


# --- For each boss ------------------------------------------------------------

## Before the entrance: looks of what it throws, pillars, first pose. `spot` and `yaw` can be changed.
func prepare() -> void:
	pass


## One step of an attack that began `t` seconds ago; true when it is over. Use now(moment) for what happens once.
func attack(_id: String, _t: float) -> bool:
	return true


## The entrance, `t` from 0 to info.wake.
func entrance(_t: float) -> void:
	pass


## Between attacks: walks towards or away from the player, as `keep` [nearest, farthest] in its data says.
func roam(_delta: float) -> void:
	var to := court.here() - spot
	var keep: Array = info.get("keep", [5.0, 9.0])
	if to.length() > float(keep[1]):
		walk(court.inside(court.here() - to.normalized() * float(keep[0]), 3.0), walk_speed())
	elif to.length() < float(keep[0]) * 0.6:
		walk(court.inside(spot - to.normalized() * 3.0, 3.0), walk_speed() * 0.7)
	else:
		stand()
	turn_to(court.here(), float(info.get("turn", 90.0)))


## A new phase begins (2 or 3).
func turned(_phase: int) -> void:
	pass


## The weak point is bare now, or covered again.
func opened() -> void:
	pass


func closed() -> void:
	pass


## What is left of a blow on a zone, for armour and shields. `mine`: the player struck.
func soften(_zone: Dictionary, amount: float, _mine: bool) -> float:
	return amount


func blow_felt(_zone: Dictionary, _amount: float) -> void:
	pass


## Once per frame, before the bones are set: bend, shift, light.
func pose_more(_delta: float) -> void:
	pass


## Its end, `t` seconds after the last blow.
func ending(_t: float) -> void:
	pass


## Where it can be hit, once per frame. The base takes the bones of "zones" in its data.
func place_zones() -> void:
	for zone in zones:
		if rig:
			zone["at"] = body.point(zone["bone"], zone["off"])


# --- Making it ----------------------------------------------------------------

func begin(all: Dictionary, own: Dictionary, id: String, where: Court, level: int, at_tier: int, ease_: int) -> void:
	data = all
	court = where
	tier = at_tier
	gentle = ease_
	var rules: Dictionary = all["all"]
	var full := float(own["health"]) * (1.0 + float(rules["health_per_level"]) * (level - int(own.get("level", 5)))) * (1.0 + float(rules["health_per_tier"]) * tier) * float(rules["gentle_health"][gentle])
	own = own.duplicate()
	own["id"] = own.get("model", id) # the file of the model
	make(court.main.creatures, court.main.player, id, own, maxf(full, 100.0), level)
	mark_color = Color.html(info.get("mark", "ff5c42"))
	for row: Dictionary in info.get("zones", []):
		var off: Array = row.get("off", [0, 0, 0])
		zones.append({ "bone": row["bone"], "off": Vector3(off[0], off[1], off[2]), "r": float(row["r"]), "at": court.global_position, "part": row.get("part", row["bone"]), "weak": row.get("weak", false), "solid": row.get("solid", not row.get("weak", false)) })
	tempo = 1.0 / float(rules["gentle_time"][gentle])
	spot = Vector2(0, -court.radius * 0.45)
	yaw = PI
	buried = true # nothing hits it before it stands there


func _ready() -> void:
	_make_body()
	prepare()
	_snap()


func _make_body() -> void:
	var script: Script = load(info["rig"]) if info.has("rig") else BossRig
	body = script.new()
	rig = body
	body.setup(info)
	add_child(body)
	_halo = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * float(info.get("weak_size", 3.2))
	_halo.mesh = quad
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/bosses/boss_weak.gdshader")
	look.set_shader_parameter("color", Color.html(info.get("weak_color", "7df6ff")))
	look.render_priority = 6
	_halo.material_override = look
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.layers = Gfx.AIDS
	_halo.visible = false
	add_child(_halo)


func _give_body_back() -> void:
	if rig:
		remove_child(rig)
		rig.queue_free()
		rig = null
		body = null


func title() -> String:
	return info["name"]


func full_title() -> String:
	return "%s, %s" % [info["name"], info["title"]] if info.get("title", "") != "" else String(info["name"])


# --- Small helpers for attacks --------------------------------------------------

## True in the one step in which this moment of the attack passes.
func now(moment: float) -> bool:
	return _attack_before < moment and _attack_time >= moment


## For attacks of several stages: begins the next one (or a certain one). `since()` and `then()` count from there.
func step(to := -1) -> void:
	stage = to if to >= 0 else stage + 1
	_stage_from = _attack_time


func since() -> float:
	return _attack_time - _stage_from


## Like now(), in this stage. The first step of a stage is then(0.0).
func then(moment: float) -> bool:
	if moment <= 0.0:
		return _attack_before <= _stage_from and _attack_time > _stage_from
	return _attack_before < _stage_from + moment and _attack_time >= _stage_from + moment


## Every `beat` seconds between two moments of the attack.
func each(beat: float, from: float, to: float) -> bool:
	if _attack_time < from or _attack_time > to:
		return false
	return _attack_before < from or floorf((_attack_time - from) / beat) > floorf((_attack_before - from) / beat)


## Real seconds of a time in an attack: warnings are longer after defeats.
func secs(time: float) -> float:
	return time / tempo


## The harm of an attack ("harm" in its data), by level, tier and how gentle it has become. The game mode counts later.
func power(id := "", share := 1.0) -> float:
	var rules: Dictionary = data["all"]
	var own := float(info["attacks"].get(id if id != "" else attacking, {}).get("harm", 20.0))
	return own * share * (1.0 + float(rules["harm_per_level"]) * (r.level - int(info.get("level", 5)))) * (1.0 + float(rules["harm_per_tier"]) * tier) * float(rules["gentle_harm"][gentle])


## A pose of the data, reached in so many seconds of the attack. "" is standing. easing: soft, strike, heavy.
func pose(key: String, seconds := 0.5, easing := "soft") -> void:
	if body:
		body.pose(key, secs(seconds), easing)


func ahead2() -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


static func yaw_to(way: Vector2) -> float:
	return atan2(-way.x, -way.y)


## Turns towards a place, at most so many degrees per second. Returns whether it looks there now.
func turn_to(at: Vector2, degrees := 120.0) -> bool:
	var way := at - spot
	if way.length() < 0.3:
		return true
	var wish := yaw_to(way)
	yaw = rotate_toward(yaw, wish, deg_to_rad(degrees) * get_physics_process_delta_time())
	return absf(angle_difference(yaw, wish)) < 0.05


func walk(to: Vector2, speed: float) -> void:
	_goal2 = to
	_speed2 = speed


func stand() -> void:
	_goal2 = Vector2.INF


## A place on its body in the court.
func bone_at(bone: String, off := Vector3.ZERO) -> Vector3:
	return court.to_local(body.point(bone, off)) if body else Vector3(spot.x, high + 2.0, spot.y)


func say(key: String, again := false) -> void:
	var text: String = info.get("say", {}).get(key, "")
	if text != "" and (again or not _said.has(key)):
		_said[key] = true
		spoke.emit(text)


## A call of its own: voice_<id>_<mood>.
func voice(mood: String, louder := 0.0, pitch := 1.0) -> void:
	court.sound("voice_%s_%s" % [r.species, mood], spot, louder, pitch)


## This attack comes next.
func queue(id: String) -> void:
	_queue.append(id)


# --- The weak point ---------------------------------------------------------------

func open_weak(seconds: float) -> void:
	_open_left = maxf(_open_left, seconds)
	if weak_open:
		return
	weak_open = true
	court.sound("boss_weak", spot)
	say("weak")
	opened()
	changed.emit()


func close_weak() -> void:
	_open_left = 0.0
	if not weak_open:
		return
	weak_open = false
	closed()
	changed.emit()


## The place of the weak point in the world.
func weak_at() -> Vector3:
	for zone in zones:
		if zone["weak"]:
			return zone["at"]
	return middle()


func hit_place(from: Vector3, reach: float) -> Vector3:
	if weak_open:
		for zone in zones:
			if zone["weak"] and from.distance_to(zone["at"]) - zone["r"] < reach + 0.6:
				return zone["at"] + (from - zone["at"]).normalized() * minf(zone["r"], from.distance_to(zone["at"]))
	return near_part(from)


func hurt(amount: float, from: Vector3, by: Node3D, _does := "") -> bool:
	var at := struck_at if struck_at.is_finite() else near_part(from + Vector3.UP)
	struck_at = Vector3.INF
	if part in ["wake", "end", "away"] or state == Do.OUT or amount <= 0.0 or buried:
		return false
	if part == "turn":
		return false
	var rules: Dictionary = data["all"]
	var ridden_: bool = by != null and is_instance_valid(by) and by.get("ridden") == true
	var mine := by == _player or ridden_
	if ridden_:
		amount *= float(rules["mount_share"])
	elif not mine:
		amount *= float(rules["friend_share"])
	var zone := zone_at(at)
	amount = soften(zone, amount, mine)
	if amount <= 0.0:
		return false
	var weak: bool = weak_open and zone.get("weak", false)
	if weak:
		amount *= float(rules["weak_factor"])
		stagger += amount / (r.full * float(info.get("stagger", 0.07)))
		court.sound("boss_weak_hit", Vector2.INF)
		court.puff("spark", Vector2(court.to_local(at).x, court.to_local(at).z), 1.0, court.to_local(at).y)
	var bottom: float = r.full * PHASES[phase]
	if not mine: # friends help, but the last blow of a phase belongs to the player
		amount = minf(amount, maxf(r.health - bottom - 1.0, 0.0))
	_harmed[by] = _harmed.get(by, 0.0) + minf(amount, r.health - bottom)
	r.health = maxf(r.health - amount, bottom)
	if rig:
		rig.flinch(clampf(amount / r.full * 40.0, 0.2, 1.0))
	blow_felt(zone, amount)
	changed.emit()
	if r.health <= bottom + 0.001:
		if phase < 3:
			_turn()
		else:
			_fall(by)
	elif stagger >= 1.0 and part != "stagger":
		_stagger()
	return true


func _fall(_by: Node3D) -> void:
	r.health = 0.0
	state = Do.OUT
	foe = null
	_go("end")
	_stop_attack()
	court.clear()
	close_weak()
	stand()
	changed.emit()


# --- What it does ---------------------------------------------------------------

func _go(to: String) -> void:
	part = to
	part_time = 0.0
	changed.emit()


func _stop_attack() -> void:
	attacking = ""
	stage = 0
	_stage_from = 0.0
	if court:
		court.pull(Vector2.ZERO, 0.0, 0.0)
	_attack_time = 0.0
	_attack_before = -1.0


func think(delta: float, night: float) -> void:
	super(delta, night)
	if court == null or not is_inside_tree():
		return
	var before := part_time
	part_time += delta
	for id: String in _waits:
		_waits[id] = maxf(_waits[id] - delta, 0.0)
	match part:
		"wake":
			entrance(part_time)
			if part_time >= float(info.get("wake", 3.6)):
				buried = false
				foe = _player
				_rest = 0.9
				_go("rest")
		"rest":
			roam(delta)
			_rest -= delta
			_watch_height(delta)
			if _rest <= 0.0:
				_begin_attack()
		"attack":
			_attack_before = _attack_time if _attack_time > 0.0 else -1.0
			_attack_time += delta * tempo
			if attack(attacking, _attack_time) and part == "attack":
				_end_attack()
		"open", "stagger":
			_open_left -= delta
			if _open_left <= 0.0:
				var was := part
				close_weak()
				if was == "stagger":
					stagger = 0.0
				pose("", 0.7)
				_rest = 0.7
				_go("rest")
		"turn":
			if before < 0.9 and part_time >= 0.9:
				court.sound("boss_roar", spot)
				voice("angry", 3.0)
				_player.shake(0.7)
				turned(phase)
			if part_time > float(info.get("turning", 2.6)):
				pose("", 0.5)
				_rest = 0.5
				_go("rest")
		"end":
			ending(part_time)
			_die(before)
		"away":
			if part_time > 1.3:
				finished.emit(false)
				part = "gone"
	if weak_open and part == "attack": # opened by the attack itself
		_open_left -= delta
		if _open_left <= 0.0:
			close_weak()
	_walk(delta)
	if part not in ["wake", "end", "away", "gone"] and not buried:
		_push_away(delta)


func _begin_attack() -> void:
	var id := _choose()
	if id == "":
		_rest = 0.4
		return
	_start(id)


## Starts an attack at once, also for tests and pictures.
func _start(id: String) -> void:
	_stop_attack()
	attacking = id
	_waits[id] = float(info["attacks"][id].get("cool", 6.0))
	_last.append(id)
	if _last.size() > 2:
		_last.pop_front()
	stand()
	_go("attack")


func _choose() -> String:
	while not _queue.is_empty():
		var next: String = _queue.pop_front()
		if info["attacks"].has(next):
			return next
	var far: float = court.here().distance_to(spot)
	var list := {}
	var sum := 0.0
	for id: String in info["attacks"]:
		var one: Dictionary = info["attacks"][id]
		if not float(phase) in one.get("phases", [1.0, 2.0, 3.0]) or _waits.get(id, 0.0) > 0.0 or far < float(one.get("near", 0.0)) or far > float(one.get("far", 99.0)) or id == (_last.back() if not _last.is_empty() else ""):
			continue
		var weight := float(one.get("weight", 1.0)) * (0.4 if id in _last else 1.0)
		list[id] = weight
		sum += weight
	var pick := randf() * sum
	for id: String in list:
		pick -= list[id]
		if pick <= 0.0:
			return id
	return ""


func _end_attack() -> void:
	var one: Dictionary = info["attacks"][attacking]
	var opens := float(one.get("opens", 0.0))
	var rest := float(one.get("rest", 1.0)) * float(data["all"]["rest_by_phase"][phase - 1])
	_stop_attack()
	if opens > 0.0:
		expose(opens)
	else:
		_rest = rest
		pose("", 0.6)
		_go("rest")


## Large attacks end like this: it stands there worn out and its weak point is bare. An attack may also call it itself and return.
func expose(seconds: float) -> void:
	_stop_attack()
	pose("open" if info.get("poses", {}).has("open") else "", 0.5)
	_go("open")
	open_weak(seconds)


func _stagger() -> void:
	_stop_attack()
	court.marks.clear()
	stagger = 1.0
	pose("stagger" if info["poses"].has("stagger") else "open", 0.35, "heavy")
	voice("hurt", 2.0)
	court.sound("boss_stagger", spot)
	_player.shake(0.5)
	court.puff("dust", spot, 4.0)
	say("stagger")
	_go("stagger")
	weak_open = true
	_open_left = float(info.get("staggered", 4.5))
	opened()


func _turn() -> void:
	phase += 1
	_stop_attack()
	_queue.clear()
	court.clear()
	stagger = 0.0
	close_weak()
	stand()
	pose("roar" if info["poses"].has("roar") else "", 0.7)
	voice("hurt", 2.0)
	court.sound("boss_phase", spot)
	say("phase%d" % phase, true)
	_go("turn")


## The player fled, fell or was knocked out.
func give_up() -> void:
	if part in ["end", "away", "gone"]:
		return
	_stop_attack()
	close_weak()
	court.clear()
	foe = null
	buried = true
	stand()
	_go("away")
	court.puff("smoke", spot, 3.0, 1.5)


func _die(before: float) -> void:
	var long := float(info.get("dying", 3.0))
	if before <= 0.0:
		pose("stagger" if info["poses"].has("stagger") else "", 0.8)
		voice("hurt", 4.0, 0.8)
		court.sound("boss_roar", spot, 0.0, 0.75)
		_player.shake(0.8)
	for i in 5: # light breaks out of it, faster and faster
		var moment := long * (1.0 - pow(1.0 - (i + 1.0) / 5.5, 1.5))
		if before < moment and part_time >= moment:
			var at: Vector3 = zones[i % zones.size()]["at"] if not zones.is_empty() else middle()
			_m.dust.emit(at, true)
			court.main.effects.zap(at, 1.0, 2.0, "blaze" if i % 2 else "zap")
			_player.shake(0.25 + 0.08 * i)
	if before < long and part_time >= long:
		_m.passing.turn_to_light(self)
		court.sound("boss_end", spot)
		court.wave(spot, 9.0, 0.0, "wind", { "tall": -9.0 })
		finished.emit(true)
	if part_time >= long and rig:
		rig.dissolve(clampf((part_time - long) / 2.4, 0.0, 1.0), _m.passing.color_of(self))
		if part_time > long + 2.5:
			rig.visible = false


## One who stays in the air on a flyer is called down: nothing here can be won from out of reach.
func _watch_height(delta: float) -> void:
	_high_up = _high_up + delta if _player.mount != null and court.above() > 3.5 else maxf(_high_up - delta * 2.0, 0.0)
	if _high_up > 5.0:
		_high_up = 0.0
		voice("angry", 2.0)
		court.sound("boss_roar", spot)
		_player.shake(0.8)
		_m.thrown_off()
		spoke.emit("The roar throws you out of the saddle")


func _walk(delta: float) -> void:
	if not _goal2.is_finite():
		return
	var way := _goal2 - spot
	var step := _speed2 * delta
	if way.length() <= step:
		spot = _goal2
		stand()
	else:
		spot = court.inside(spot + way.normalized() * step, 1.0)


## Nobody stands inside of it.
func _push_away(delta: float) -> void:
	if _player.mount != null:
		return
	var feet := _player.global_position
	var out := Vector3.ZERO
	for zone in zones:
		if not zone["solid"]:
			continue
		var way: Vector3 = feet - zone["at"]
		if way.y > zone["r"] * 0.9 or way.y < -zone["r"] - 1.7:
			continue
		var level := absf(clampf(zone["at"].y, feet.y, feet.y + 1.7) - zone["at"].y)
		var wide := sqrt(maxf(zone["r"] * zone["r"] - level * level, 0.0)) * 0.92 + OWN
		var flat := Vector3(way.x, 0, way.z)
		if flat.length() < wide:
			out += (flat.normalized() if flat.length() > 0.01 else Vector3.BACK) * (wide - flat.length())
	if out != Vector3.ZERO:
		_player.nudge(out.limit_length(9.0 * delta))


# --- Drawing ----------------------------------------------------------------------

func _snap() -> void:
	_shown = spot
	_shown_high = high
	_shown_yaw = yaw
	position = Vector3(spot.x, high, spot.y)
	rotation.y = yaw


## For places it goes to at once, such as out of the floor.
func jump_to(at: Vector2) -> void:
	spot = at
	_snap()


func move(delta: float, _eye: Vector3, night: float) -> void:
	if rig == null or delta <= 0.0:
		return
	var before := _shown
	var turn_before := _shown_yaw
	var follow := 1.0 - exp(-28.0 * delta)
	_shown = _shown.lerp(spot, follow)
	_shown_high = lerpf(_shown_high, high, follow)
	_shown_yaw = lerp_angle(_shown_yaw, yaw, follow)
	position = Vector3(_shown.x, _shown_high, _shown.y)
	rotation.y = _shown_yaw
	var way := (_shown - before) / delta
	if way.length() > 40.0:
		way = Vector2.ZERO
	rig.speed = Basis(Vector3.UP, _shown_yaw).inverse() * Vector3(way.x, 0, way.y)
	rig.turning = wrapf(_shown_yaw - turn_before, -PI, PI) / delta
	rig.alert = move_toward(rig.alert, 1.0 if part in ["attack", "rest"] else 0.0, delta * 2.0)
	var want := float(info.get("glow", [1.0, 1.3, 1.8])[phase - 1])
	if part == "turn":
		want *= 1.6 + 0.6 * sin(part_time * 18.0)
	elif part == "end":
		want = 1.0 + part_time * 2.0
	_glow = lerpf(_glow, want, 1.0 - exp(-4.0 * delta))
	rig.glow = _glow
	if part == "away":
		rig.fade(clampf(part_time / 1.2, 0.0, 1.0))
	var look := Vector2.ZERO
	if part in ["attack", "rest", "wake"]:
		var to := _player.global_position + Vector3.UP * 1.2 - (rig.global_transform * Vector3(0, float(info["size"][2]), 0))
		var local := global_basis.inverse() * to
		look = Vector2(clampf(atan2(-local.x, -local.z), -0.8, 0.8) if local.z < 2.0 else 0.0, clampf(atan2(local.y, Vector2(local.x, local.z).length()), -0.6, 0.4)) * float(info.get("looks", 1.0))
	_look = _look.lerp(look, 1.0 - exp(-4.0 * delta))
	rig.look = _look
	body.light("weak", _weak_light())
	pose_more(delta)
	rig.animate(delta, 2)
	place_zones()
	_show_weak(delta, night)


func _weak_light() -> float:
	return 4.0 + 2.5 * sin(_clock * 9.0) if weak_open else 0.7 + 0.25 * phase


## The sign of an open weak point, in the world.
func _show_weak(_delta: float, _night: float) -> void:
	_halo.visible = weak_open and state != Do.OUT
	if _halo.visible:
		_halo.global_position = weak_at()
		(_halo.material_override as ShaderMaterial).set_shader_parameter("left", clampf(_open_left / 1.0, 0.0, 1.0))
