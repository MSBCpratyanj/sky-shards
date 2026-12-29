extends RefCounted
## What will happen in the sky. Everything here is a pure function of the seed and the day, so the
## forecast is always true and nothing of it has to be saved. A day is 1.0, midnight is a whole number.
##
## Visits: every second day has one, the days between only while the bonus "visitors" is there.
## `rich` remembers from which day on the bonus was how large, so nothing that is already here changes.

const KINDS: Array[String] = ["station", "transport", "platform", "settlement", "garden"]
const GAP := 0.04 ## days between two visits

var seed_number := 1
var rules := {}
var booked := {} ## numbers of the visits that stay longer
var rich: Array = [] ## [day, bonus], the oldest first

var _weather_known := {} # block -> kind


func _roll(what: String, number: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_number, what, number])
	return rng.randf()


func forget() -> void:
	_weather_known.clear()


# --- Visitors ---------------------------------------------------------------

func _bonus_at(day: float) -> float:
	var bonus := 0.0
	for entry: Array in rich:
		if day >= entry[0]:
			bonus = entry[1]
	return bonus


## The visit of one day, {} if nobody comes. `number` is that day.
func visit(number: int) -> Dictionary:
	if number < 1:
		return {}
	var plan: Dictionary = rules["calendar"]
	var start := number + lerpf(plan["visit_start"][0], plan["visit_start"][1], _roll("visit", number))
	if number % 2 == 0 and not booked.has(number) and _roll("more", number) >= _bonus_at(start):
		return {}
	var length := lerpf(plan["visit_days"][0], plan["visit_days"][1], _roll("length", number))
	var end := start + length * (1.0 + (float(plan["booked_longer"]) if booked.has(number) else 0.0))
	if booked.has(number - 1): # the next one waits until a booked one has left
		start = maxf(start, float(visit(number - 1).get("end", 0.0)) + GAP)
	var kind := _kind(number)
	return { "id": "%s_%d" % [kind, number], "kind": kind, "seed": hash([seed_number, "inside", number]) & 0x7fffffff, "start": start, "end": end, "number": number }


## All kinds come once in ten days, and never the same twice in a row.
func _kind(number: int) -> String:
	if number % 2 == 1:
		return KINDS[_order(floori(number / 2.0))]
	var others := KINDS.filter(func(kind: String) -> bool: return kind != _kind(number - 1) and kind != _kind(number + 1))
	return others[int(_roll("other", number) * others.size())]


func _order(index: int) -> int:
	var order := _shuffled(floori(index / 5.0))
	if index >= 5 and order[0] == _shuffled(floori(index / 5.0) - 1)[4]:
		var first: int = order[0]
		order[0] = order[1]
		order[1] = first
	return order[index % 5]


func _shuffled(round_number: int) -> Array:
	var order := [0, 1, 2, 3, 4]
	for i in range(4, 0, -1):
		var other := int(_roll("order%d" % i, round_number) * (i + 1))
		var kept: int = order[i]
		order[i] = order[other]
		order[other] = kept
	return order


func visits(from_day: float, days: float) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for number in range(maxi(floori(from_day) - 1, 1), floori(from_day + days) + 1):
		var one := visit(number)
		if not one.is_empty() and one["end"] > from_day and one["start"] <= from_day + days:
			list.append(one)
	return list


# --- Weather ----------------------------------------------------------------

func block_days() -> float:
	return float(rules["weather"]["block_hours"]) / 24.0


func block_of(day: float) -> int:
	return floori(day / block_days() + 0.0001)


func weather(block: int) -> String:
	if not _weather_known.has(block):
		if _weather_known.size() > 400:
			_weather_known.clear()
		_weather_known[block] = _weather(block)
	return _weather_known[block]


func _weather(block: int) -> String:
	var start := block * block_days()
	if start < float(rules["weather"]["first_days"]) - 0.001:
		return "clear"
	var kind := _drawn(block)
	if kind == "storm":
		if start < float(rules["weather"]["calm_days"]):
			return "rain"
		return "clear" if _drawn(block - 1) == "storm" else "storm"
	if _drawn(block + 1) == "storm": # it announces itself
		return "rain"
	if kind != "clear" and _drawn(block - 1) != "clear" and _drawn(block - 2) != "clear":
		return "clear"
	return kind


func _drawn(block: int) -> String:
	var kinds: Dictionary = rules["weather"]["kinds"]
	var hour := fposmod(block * float(rules["weather"]["block_hours"]), 24.0)
	var weights := {}
	var sum := 0.0
	for kind: String in kinds:
		var weight := float(kinds[kind].get("weight", 0.0))
		if hour >= 20.0 or hour < 3.0:
			weight = float(kinds[kind].get("night_weight", weight))
		if kind == "fog":
			weight *= 3.0 if hour >= 3.0 and hour < 11.0 else 0.4 # it comes with the morning
		weights[kind] = weight
		sum += weight
	var pick := _roll("weather", block) * sum
	for kind: String in weights:
		pick -= weights[kind]
		if pick < 0.0:
			return kind
	return "clear"


## The weather as stretches { id, start, end }.
func forecast(from_day: float, days: float) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var length := block_days()
	for block in range(block_of(from_day), block_of(from_day + days) + 1):
		var id := weather(block)
		if not list.is_empty() and list[-1]["id"] == id:
			list[-1]["end"] = (block + 1) * length
		else:
			list.append({ "id": id, "start": block * length, "end": (block + 1) * length })
	return list


# --- Good currents ----------------------------------------------------------

## When pulling an island costs less: always the same hours of every third day.
func good_currents(island: String, from_day: float, days: float) -> Array[Dictionary]:
	var plan: Dictionary = rules["calendar"]
	var every: float = plan["current_every"]
	var offset := _roll("current " + island, 0) * (every - float(plan["current_days"]))
	var list: Array[Dictionary] = []
	for number in range(maxi(floori(from_day / every) - 1, 0), floori((from_day + days) / every) + 1):
		var start := number * every + offset
		if start + float(plan["current_days"]) > from_day and start <= from_day + days:
			list.append({ "id": island, "start": start, "end": start + float(plan["current_days"]) })
	return list
