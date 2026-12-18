class_name WarSlipCard
extends PanelContainer
## The NEW STRUCTURE ON SITE slip as a flat card (war_slip_card.tscn): the war sheet shows it mid-screen
## while the debut slip on the desk is hovered. Printed like the slip itself (war_slip.tscn's page):
## its map paper and ruled frame, the form line in oxblood, the building's name, then what only this
## card has room for: what it does in plain words.
## Never takes the mouse.

@onready var _title: Label = %Title
@onready var _body: Label = %Body


## Prints the card for building kind `kind` (WarSlip.STRUCTURES; the labels translate the keys).
func show_structure(kind: String) -> void:
	var said: Array = WarSlip.STRUCTURES[kind]
	_title.text = said[0]
	_body.text = said[1]


## The printed words, top to bottom (keys): the form line, the name, the body.
func words() -> PackedStringArray:
	return PackedStringArray([%FormLine.text, _title.text, _body.text])
