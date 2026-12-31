extends "res://scripts/bosses/boss.gd"
## A plain boss for tests/test_bosses.gd and an example of how one is made: one attack of each kind.


func prepare() -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.35
	ball.height = 0.7
	court.look("ball", ball)


func attack(id: String, t: float) -> bool:
	match id:
		"slam":
			if now(0.0):
				turn_to(court.here(), 9999.0)
				pose("rear", 0.9)
				court.circle(spot + ahead2() * 3.0, 4.0, secs(1.2), power(), { "look": "stone", "shake": 0.4, "push": 7.0 })
			if now(1.0):
				pose("hit", 0.2, "strike")
			return t > 1.6
		"ring":
			if now(0.0):
				pose("rear", 0.8)
				court.circle(spot, 3.0, secs(1.1), power(), { "look": "dust", "shake": 0.5 })
			if now(1.1):
				pose("hit", 0.15)
				court.wave(spot, 9.0, power(), "fire")
			return t > 2.0
		"stones":
			if each(0.35, 0.2, 1.7):
				court.hurl("ball", bone_at("head"), court.inside(court.here()), secs(1.3), 1.8, power(), { "health": 1.0 })
			return t > 3.2
		"breath":
			if now(0.0):
				court.fan(spot, court.here() - spot, 28.0, 12.0, secs(1.3), power(), { "look": "" })
			return t > 1.8
	return true
