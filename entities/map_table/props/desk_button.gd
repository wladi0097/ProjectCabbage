extends Node3D
## The map table's TO DESK call button (MapTable): an oxblood push button on a sage plinth, its
## engraved plate (`Stencil`) beside it. press() pushes the button in and lets it spring back, with
## the supply console's bakelite button clack (`Press`). Its `Interactable` gives it the desk buttons' feel
## (MapTable lends it to the Hand): hovered, the cap lifts with a tick; held, it is pushed in. `Plate` is its click plate (MapTable.BACK_HALF
## about it, on its frame: FarmTv.rect_uv: its cap and engraved plate, not the whole plinth). The tally's console carries three more of it, plinths sunk.

## How far the button goes in (m), how long a press takes (s) and the part of it going down.
const TRAVEL := 0.006
const PRESS_TIME := 0.2
const DOWN := 0.25

@onready var _button: Node3D = $Button


## How deep the button sits (m) `k` of the way through a press: in fast, out slower.
static func depth(k: float) -> float:
	return TRAVEL * (k / DOWN if k < DOWN else (1.0 - k) / (1.0 - DOWN))


func press() -> void:
	($Press as SoundCue).cue(global_position)
	create_tween().tween_method(_sink, 0.0, 1.0, PRESS_TIME)


## How deep the press has the cap now (m): the sink is added on, so the hover lift stays.
var _sunk := 0.0


func _sink(k: float) -> void:
	_button.position.y += _sunk - depth(k)
	_sunk = depth(k)
