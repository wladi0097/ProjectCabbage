class_name ChutePanel
extends Node3D
## The chute's panel (desk card chute_panel): a cog switch (CogSwitch) bolted on the stock counter's
## nameplate just left of its digits, facing the desk camera (on a short boss, no desk plate), there
## once the card is stamped. Clicked, it opens the chute sheet
## (chute_sheet.tscn); its lamp is lit while the chute is open (not save.chute_blocked, the lever's
## own state). A child of the chute (worlds/components/cabbage_feeder.gd): the sheet reads the
## cabbages on the mat from it.

const CARD := "chute_panel"
const Feeder := preload("res://worlds/components/cabbage_feeder.gd")

## What the lamp shows (the chute open or not).
var _shown_open := true

@onready var _switch: CogSwitch = $Switch
@onready var _sheet: ChuteSheet = $Sheet/Sheet
@onready var _feeder := get_parent() as Feeder


func _ready() -> void:
	_switch.flicked.connect(_sheet.open)
	_show_switch()


func _process(_delta: float) -> void:
	var save := SaveManager.save
	if _switch.visible != save.stamped.has(CARD):
		_show_switch()
		if _switch.visible:  # Stamped just now: it falls onto the chute (shown at once on a load).
			_switch.drop_in()
	elif _shown_open == save.chute_blocked:
		_show_switch()
	if _sheet.visible and _feeder != null:
		_sheet.mat = _feeder.mat_kinds


## The switch shows once the card is stamped, its lamp lit while the chute is open.
func _show_switch() -> void:
	var save := SaveManager.save
	_switch.visible = save.stamped.has(CARD)
	_switch.set_enabled(_switch.visible)
	_shown_open = not save.chute_blocked
	_switch.show_on(_shown_open)
