extends RefCounted
## The creatures: what they call when nothing happens, when they are alarmed or angry, hurt or happy, and the steps of
## those that are heavy. Their state is looked at ten times per second and compared with what it was.

const Creature = preload("res://scripts/creatures/creature.gd")

const MOODS: Array[String] = ["idle", "angry", "hurt", "happy"]
const LOOK := 0.1
const NEAR := 48.0 ## metres from the player's ear; what is further away is not looked at
const HEAVY := 2.2 ## metres long: from here on the steps are heard
const CHATTER := 1.6 ## seconds between two calls of creatures that only pass the time


## What was known about a creature.
class Known:
	var health := 0.0
	var foe: Node3D
	var state := 0
	var glad := 0.0
	var dashed := false
	var melted := false
	var at := Vector3.ZERO
	var walked := 0.0
	var next := 0.0 # when it calls again
	var seen := 0.0


var _sound: Node
var _main: Node
var _known := {} # Creature -> Known
var _wait := 0.0
var _chat := 0.0
var _clean := 10.0


func _init(sound: Node) -> void:
	_sound = sound
	_main = sound.main


func step(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = LOOK
	var ear: Vector3 = _sound.ear()
	var now: float = _sound.clock
	for c: Creature in _main.creatures.all:
		if is_instance_valid(c) and c.is_inside_tree() and c.global_position.distance_squared_to(ear) < NEAR * NEAR:
			_watch(c, now)
	_clean -= LOOK
	if _clean <= 0.0:
		_clean = 10.0
		for c: Variant in _known.keys():
			if not is_instance_valid(c) or now - _known[c].seen > 20.0:
				_known.erase(c)


func _watch(c: Creature, now: float) -> void:
	var known: Known = _known.get(c)
	if known == null or now - known.seen > 1.0: # new, or it was far away: nothing has happened yet
		if known == null:
			known = Known.new()
			_known[c] = known
		known.health = c.r.health
		known.foe = c.foe if is_instance_valid(c.foe) else null
		known.state = c.state
		known.at = c.global_position
		known.next = now + randf_range(2.0, 22.0)
	known.seen = now
	if known.health - c.r.health > c.r.most("health") * 0.015:
		say(c, "hurt", 0.0, 0.85 if not c.alive() else 1.0)
	elif c.alive() and not c.buried:
		if c.glad > known.glad + 0.3:
			say(c, "happy")
		elif c.foe != null and known.foe == null or c.state == Creature.Do.FLEE and known.state != Creature.Do.FLEE:
			say(c, "angry")
		elif now >= known.next:
			_pass_time(c, known, now)
	var dashes := c.dashing()
	if dashes and not known.dashed:
		_sound.play("charge", c.global_position)
	if c._motes and not known.melted:
		_sound.play("melt", c.global_position)
	_step(c, known)
	known.melted = c._motes
	known.dashed = dashes
	known.health = c.r.health
	known.foe = c.foe if is_instance_valid(c.foe) else null
	known.state = c.state
	known.glad = c.glad


func _pass_time(c: Creature, known: Known, now: float) -> void:
	known.next = now + randf_range(9.0, 30.0)
	if now < _chat or c.asleep() or not c.state in [Creature.Do.IDLE, Creature.Do.WANDER, Creature.Do.EAT, Creature.Do.FOLLOW, Creature.Do.WORK]:
		return
	_chat = now + CHATTER
	say(c, "idle", -4.0)


## Lets a creature call. Young ones have a higher voice.
func say(c: Creature, mood: String, louder := 0.0, pitch := 1.0) -> bool:
	var id := "voice_%s_%s" % [c.r.species, mood]
	if not _sound.rules.has(id):
		return false
	return _sound.play(id, c.middle(), louder, pitch * lerpf(1.4, 1.0, clampf(c.r.growth, 0.0, 1.0)))


func _step(c: Creature, known: Known) -> void:
	var gap := c.global_position.distance_to(known.at)
	known.at = c.global_position
	var length := float(c.info["size"][1]) * c._scale
	if gap > 4.0 or c.hovers() or c.flying or c.buried or c.aloft > 0.2 or c.afloat or not (c.ridden or length >= HEAVY):
		return
	known.walked += gap
	if known.walked > 0.7 + length * 0.35:
		known.walked = 0.0
		var weight := clampf((length - 1.4) / 2.6, 0.0, 1.0)
		_sound.play("heavy_step", c.global_position, lerpf(-12.0, 0.0, weight), lerpf(1.35, 0.85, weight))
