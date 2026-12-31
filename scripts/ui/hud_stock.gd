extends HBoxContainer
## "12 / 8 wood": what there is of something and what is needed. If some of it lies in crates close by, a small crate
## with that number follows. Used by the pages of the workbench and the campfire.

const Style = preload("res://scripts/ui/hud_style.gd")

var _amount: Label
var _crate: TextureRect
var _stored: Label
var _gap: Control # so that the number is not taken for the next thing's


func _init(width := 0.0, letters := Style.BODY) -> void:
	mouse_filter = MOUSE_FILTER_PASS
	add_theme_constant_override("separation", 3)
	_amount = Style.label("", letters, Style.TEXT, 600)
	_amount.custom_minimum_size.x = width
	add_child(_amount)
	_crate = Style.picture(Style.resource_icon("crate"), letters + 2.0)
	add_child(_crate)
	_stored = Style.label("", letters - 2, Style.SECOND, 700)
	add_child(_stored)
	_gap = Control.new()
	_gap.custom_minimum_size.x = 8.0
	add_child(_gap)


func tell(have: int, stored: int, need: int, title: String) -> void:
	_amount.text = "%d / %d %s" % [have, need, title]
	_amount.add_theme_color_override("font_color", Style.TEXT if have >= need else Style.DANGER)
	_crate.visible = stored > 0
	_stored.visible = stored > 0
	_gap.visible = stored > 0
	_stored.text = str(stored)
	tooltip_text = "%d with you and %d in crates close by" % [have - stored, stored] if stored > 0 else ""
