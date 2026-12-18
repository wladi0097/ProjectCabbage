class_name WarSlipCard
extends PanelContainer
## The NEW STRUCTURE ON SITE slip as a flat card (war_slip_card.tscn): the war sheet shows it mid-screen
## while the debut slip on the desk is hovered. Printed like the slip itself (war_slip.tscn's page):
## its map paper and ruled frame, the form line in oxblood, the building's name, then what only this
## card has room for, its line (the flavour) and what it does in plain words, and the slip's foot.
## Never takes the mouse.

@onready var _title: Label = %Title
@onready var _line: Label = %Line
@onready var _body: Label = %Body


## Prints the card for building kind `kind` (WarSlip.STRUCTURES; the labels translate the keys).
func show_structure(kind: String) -> void:
	var said: Array = WarSlip.STRUCTURES[kind]
	_title.text = said[0]
	_line.text = said[1]
	_body.text = said[2]


## The printed words, top to bottom (keys): the form line, the name, the line, the body, the foot.
func words() -> PackedStringArray:
	return PackedStringArray([%FormLine.text, _title.text, _line.text, _body.text, %Foot.text])
