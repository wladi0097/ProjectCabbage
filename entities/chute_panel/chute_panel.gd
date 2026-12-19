class_name ChutePanel
extends Node3D
## The chute's panel (desk card chute_panel): a cog switch (CogSwitch) bolted on the stock counter's
## lower edge just under its nameplate, left of the digits, so the plate stays readable; it faces the desk camera (on a short boss, no desk plate), there
## once the card is stamped. Clicked, it opens the chute sheet
## (chute_sheet.tscn); its lamp is lit while the chute is open (not save.chute_blocked, the lever's
## own state). A child of the chute (worlds/components/cabbage_feeder.gd).

const CARD := "chute_panel"

## What the lamp shows (the chute open or not).
var _shown_open := true

@onready var _switch: CogSwitch = $Switch
@onready var _sheet: ChuteSheet = $Sheet/Sheet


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


## The switch shows once the card is stamped, its lamp lit while the chute is open.
func _show_switch() -> void:
	var save := SaveManager.save
	_switch.visible = save.stamped.has(CARD)
	_switch.set_enabled(_switch.visible)
	_shown_open = not save.chute_blocked
	_switch.show_on(_shown_open)
