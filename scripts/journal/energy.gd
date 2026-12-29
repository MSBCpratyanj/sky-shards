extends "res://scripts/journal/page.gd"
## All energy networks: what they make, use and store, and which devices are without energy.


func refresh() -> void:
	clear()
	var line := row(18)
	add_child(line)
	var list := scrolled(line, 660.0, 10)
	var nets: Array = main.energy.networks.filter(func(net: Dictionary) -> bool: return net["nodes"].all(func(d: Variant) -> bool: return is_instance_valid(d)))
	if nets.is_empty():
		list.add_child(text("No energy yet. Research First Sparks, then place a generator from the build menu. Devices join by themselves when they stand within 7 metres; relays reach 14.", Style.BODY, Style.MUTED, 640))
	for i in nets.size():
		list.add_child(framed(_net(nets[i], i)))
	var help := column(8)
	help.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(help)
	help.add_child(heading("Good to know"))
	for hint: String in ["Cells fill when more is made than used.", "When there is too little, the devices placed last go dark first.", "Machines stop when they are full. Look at one and press the use key to empty it.", "Storm rods make most in a thunderstorm, wind catchers in any strong wind.", "Look at a generator, a collector or a cell to improve it, up to level 3."]:
		help.add_child(text(hint, Style.BODY, Style.TEXT, 340))


func tick() -> void:
	refresh()


func _net(net: Dictionary, number: int) -> Control:
	var box := column(7)
	var place: String = main.discovery.place_at(net["nodes"][0].global_position)
	box.add_child(text("Network %d%s" % [number + 1, ", " + main.discovery.title(place) if place != "" else ""], Style.LARGE, Style.TEXT, 0.0, 700))
	var numbers := row(22)
	box.add_child(numbers)
	var fine: bool = net["makes"] >= net["uses"] or net["stored"] > 0.0
	numbers.add_child(text("Makes %.1f" % net["makes"], Style.BODY, Style.SECOND, 0.0, 600))
	numbers.add_child(text("Uses %.1f" % net["uses"], Style.BODY, Style.TEXT if fine else Style.DANGER, 0.0, 600))
	if net["room"] > 0.0:
		numbers.add_child(text("Stored %d / %d" % [net["stored"], net["room"]], Style.BODY, Style.TEXT, 0.0, 600))
		numbers.add_child(bar(net["stored"] / net["room"], Color("c0a5ff"), 120))
	var counts := {}
	for device: Node3D in net["nodes"]:
		var info: Dictionary = main.energy.energy_of(device)
		var key := [main.building.definition(device.get_meta("part"))["name"], info.has("uses") and main.energy.uses(device) > 0.0 and not main.energy.powered(device)]
		counts[key] = int(counts.get(key, 0)) + 1
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 14)
	box.add_child(flow)
	for key: Array in counts:
		flow.add_child(text("%d × %s%s" % [counts[key], key[0], " (no energy)" if key[1] else ""], Style.SMALL, Style.DANGER if key[1] else Style.MUTED))
	return box
