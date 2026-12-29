extends RefCounted
## How a wild creature is won over. Each species has its own way ("tame" in data/species.json).
##
## Friendly ones: do what they like until `charm` is full, then offer food. Hostile ones: find
## their weak moment. They lie dazed for some seconds, and only then can they be fed.
## Food fills r.progress; harm and mistakes lower r.effect, which makes all food count for less.

const Species = preload("res://scripts/creatures/species.gd")

const WAYS := {
	"slow": ["Walk up slowly. Do not run", "It is used to you"],
	"still": ["Stand still beside it", "It trusts you"],
	"lamp": ["It only comes closer in the light of a lamp or fire", "It likes the light"],
	"gift": ["It would like a gift: %s", "It likes your gift"],
	"chase": ["Run along with it", "It enjoyed the race"],
	"bush": ["Pick a glowberry bush near it", "It smells the berries"],
	"herd": ["Walk beside it for a while", "You belong to the herd"],
	"jump": ["Jump three times near it", "It likes to jump with you"],
	"grove": ["Stand with it near a tree", "It listens to the leaves"],
}
const HARD_WAYS := {
	"tire": "Dodge its attacks until it is tired (%d more)",
	"weaken": "Weaken it, but do not beat it",
	"light": "Lure it into the light of a lamp or fire",
	"crash": "Let it charge into a rock, a tree or a wall",
	"still_hostile": "It hunts by sound. Stand quite still",
	"bait": "Throw it some meat, then stand back",
	"drain": "Keep away until its thunder is used up (%d more)",
}

var charm := 0.0 ## 0..1, friendly ones eat when it is full
var tries := 0
var gift_given := false

var _c: Node3D
var _m: Node3D
var _player: CharacterBody3D
var _round := 1.0 # which way around its nest it races
var _way := ""
var _rest := 0.0 # until the weak moment can come again
var _quiet := 0.0
var _smell := 0.0
var _seen_jump := false
var _gave_up := false


func _init(creature: Node3D, manager: Node3D, player: CharacterBody3D) -> void:
	_c = creature
	_m = manager
	_player = player
	_way = creature.info["tame"]["way"]


func progress_now() -> float:
	return _c.r.progress


## Food it takes now: how much of the way one piece is.
func worth(food: String) -> float:
	var value := float(_c.info["food"].get(food, 0.0))
	var hard: float = 1.0 + 0.04 * (_c.r.level - 1)
	return 100.0 / float(_c.info["tame"]["count"]) * value * _c.r.effect / 100.0 / hard * (1.0 + _m.bonus("trust"))


## Whether it would eat out of the hand now.
func ready() -> bool:
	if _c.r.tamed or not _c.alive() or _c.eating():
		return false
	if _c.hostile():
		return _c.dazed()
	return charm >= 1.0 and _c.full <= 0.0 and _c.state != _c.Do.FLEE


## What the player should do, in one line.
func hint() -> String:
	if _c.hostile():
		if _c.dazed():
			return "Feed it now! %d s" % ceili(_c.daze_left())
		var key := "still_hostile" if _way == "still" else _way
		var text: String = HARD_WAYS[key]
		return text % maxi(int(_c.info["tame"].get("tries", 3)) - tries, 1) if "%d" in text else text
	if _c.full > 0.0:
		return "It is enjoying its meal"
	var texts: Array = WAYS[_way]
	if charm >= 1.0:
		return texts[1]
	return texts[0] % _price_text() if "%s" in texts[0] else texts[0]


func gift() -> Dictionary:
	return _c.info["tame"].get("gift", {}) if _way == "gift" and not gift_given and not _c.hostile() else {}


func give() -> void:
	gift_given = true
	charm = 1.0
	_c.cheer(2.0)


func _price_text() -> String:
	var texts := PackedStringArray()
	for thing: String in gift():
		texts.append("%d %s" % [int(gift()[thing]), thing])
	return ", ".join(texts)


## Each step while the player is within 30 m.
func step(delta: float, near: float) -> void:
	if _c.r.tamed:
		return
	_rest = maxf(_rest - delta, 0.0)
	_smell = maxf(_smell - delta, 0.0)
	if _c.r.progress > 0.0 and near > 16.0 and not _c.dazed():
		_c.r.progress = maxf(_c.r.progress - delta * 0.15, 0.0)
	if _c.r.effect < 100.0 and _c.angry <= 0.0:
		_c.r.effect = minf(_c.r.effect + delta * 0.4, 100.0)
	var pace := Vector2(_player.velocity.x, _player.velocity.z).length()
	if _c.hostile():
		_step_hostile(delta, near, pace)
		return
	if _c.asleep() and _way != "still":
		return
	var gain := 0.0
	match _way:
		"slow":
			gain = 0.30 if near < 5.0 + _c.radius() and pace < 5.6 else 0.0
		"still":
			gain = 0.30 if near < 7.0 + _c.radius() and pace < 0.4 else (-0.5 if pace > 6.0 and near < 10.0 else 0.0)
		"lamp":
			gain = 0.45 if _m.lit(_c.global_position) or _m.lantern_near(_c.global_position, _c) else -0.1
		"gift":
			charm = 1.0 if gift_given else 0.0
		"chase":
			gain = 0.14 if near < 11.0 and pace > 5.0 and _c.velocity.length() > 2.0 else (0.0 if charm >= 1.0 else -0.02)
		"bush":
			charm = 1.0 if _smell > 0.0 else 0.0
		"herd":
			gain = 0.12 if near < 8.0 + _c.radius() and pace < 6.0 else (-0.2 if pace > 6.5 and near < 12.0 else 0.0)
		"jump":
			var jumping: bool = not _player.is_on_floor() and _player.velocity.y > 1.0
			if jumping and not _seen_jump and near < 8.0:
				charm = minf(charm + 0.34, 1.0)
				_c.cheer(0.8)
			_seen_jump = jumping
		"grove":
			gain = 0.30 if near < 6.0 + _c.radius() and _m.tree_near(_c.global_position, 9.0) else 0.0
	charm = clampf(charm + gain * delta, 0.0, 1.0)


func _step_hostile(delta: float, near: float, pace: float) -> void:
	if _c.dazed() or not _c.alive() or _rest > 0.0:
		return
	var health: float = _c.r.health / _c.r.most("health")
	if health < 0.35 and _way == "weaken":
		open(18.0)
		return
	if health < 0.18 and not _gave_up: # any of them gives up once, but it holds the blows against the player
		_gave_up = true
		open(9.0)
		return
	match _way:
		"light":
			if _m.lit(_c.global_position):
				_c.afflict("blind", 6.0)
				open(13.0)
		"still":
			_quiet = _quiet + delta if pace < 0.4 and near < 16.0 and _c.angry <= 0.0 else 0.0
			if _quiet > 3.5:
				_quiet = 0.0
				open(14.0)


## The weak moment.
func open(seconds: float) -> void:
	tries = 0
	_rest = seconds + 14.0
	_c.daze(seconds)
	_m.opened(_c)


## Whether it sees or hears the player.
func notices() -> bool:
	if _way == "still" and _c.hostile() and _c.angry <= 0.0:
		return Vector2(_player.velocity.x, _player.velocity.z).length() > 0.6
	return true


func drawn_to_light() -> bool:
	return _way == "light"


# --- What happens to it -----------------------------------------------------

## Its leap or charge has gone past everyone.
func missed() -> void:
	if _way == "tire" and _c.hostile():
		tries += 1
		if tries >= int(_c.info["tame"]["tries"]):
			open(14.0)


func crashed() -> void:
	if _way == "crash" and _c.hostile():
		open(14.0)
	elif _way == "tire":
		missed()


## Its thunder has gone off.
func discharged() -> void:
	if _way == "drain" and _c.hostile():
		tries += 1
		if tries >= int(_c.info["tame"]["tries"]):
			open(15.0)


func hurt() -> void:
	charm = 0.0
	_c.r.trust = maxf(_c.r.trust - 8.0, 0.0)


func recovered() -> void:
	_c.angry = 0.0
	if _gave_up: # it has had enough
		_c._flee(_player.global_position, 6.0)
	_c.r.health = maxf(_c.r.health, _c.r.most("health") * (0.3 if _gave_up else 0.5))


func scared() -> void:
	charm = 0.0
	_c.r.effect = maxf(_c.r.effect - 4.0, 10.0)
	_c.r.trust = maxf(_c.r.trust - 3.0, 0.0)


## Berries were picked somewhere.
func picked(at: Vector3) -> void:
	if _way == "bush" and at.distance_to(_c.global_position) < 14.0:
		_smell = 45.0
		_c.face(at)


func felled(at: Vector3) -> void:
	if _way == "grove" and at.distance_to(_c.global_position) < 14.0:
		scared()
		_c.r.effect = maxf(_c.r.effect - 12.0, 10.0)


## It has eaten something. Returns true when that made it a friend.
func eaten(food: String) -> bool:
	var gain := worth(food)
	_c.r.progress = minf(_c.r.progress + gain, 100.0)
	_c.r.trust = minf(_c.r.trust + gain * 0.8, 100.0)
	_c.r.hunger = minf(_c.r.hunger + 14.0, 100.0)
	_c.r.happiness = minf(_c.r.happiness + 6.0, 100.0)
	_c.cheer(1.6)
	if food == "balm":
		_c.more_daze(5.0)
		_c.r.effect = minf(_c.r.effect + 10.0, 100.0)
	if not _c.hostile():
		_c.full = 2.5
		if _way != "gift":
			charm = 0.0 if _way in ["jump", "chase"] else 0.35
	return _c.r.progress >= 100.0


# --- How it behaves towards the player --------------------------------------

## True if its way of being tamed decides what it does now.
func leads() -> bool:
	if _c.hostile() or _c.full > 0.0 or _c.asleep():
		return false
	var near: float = _c.global_position.distance_to(_player.global_position)
	var gap: float = near - _c.radius()
	match _way:
		"chase":
			if near < 9.0 and charm < 1.0 and Vector2(_player.velocity.x, _player.velocity.z).length() > 1.5:
				# Circles around its nest, just fast enough to be caught up with.
				var out: Vector3 = (_c.global_position - _c.nest()) * Vector3(1, 0, 1)
				if _c._blocked > 0.5: # the shore or a rock: the other way around
					_c._blocked = 0.0
					_round = -_round
				var along := out.normalized().cross(Vector3.UP) * _round if out.length() > 1.0 else Vector3.FORWARD * _round
				_c.state = _c.Do.GO
				_c.go(_c.nest() + (out.normalized() * 6.0 + along * 5.0), 7.0, 0.5)
				return true
		"herd":
			if gap < 9.0 and charm < 1.0:
				_c.stroll(9.0)
				return true
	var calm: bool = charm > 0.25 and _c.global_position.distance_to(_player.global_position) < 9.0
	if calm:
		_c.state = _c.Do.GO
		_c.face(_player.global_position)
		if gap > 2.2:
			_c.go(_player.global_position, _c.walk_speed() * 0.9, 1.8 + _c.radius())
		else:
			_c.halt()
		return true
	return false
