class_name MenuBook
extends Node3D
## A small binder from the ledger's shelf with a gear on its cover, on the desk from the first day.
## Hovered it rustles, lifts and tips its front edge up like the ledger; clicked, it thumps open on
## the in-game menu, the same one Esc opens.

## The in-game menu (MainStoryWorld: UI/InGameMenu).
@export var menu: Control

var _lifting: Tween

@onready var _book: Node3D = $Book
@onready var _model: Node3D = $Book/Model
@onready var _rest := _model.position
@onready var _latch: AudioStreamPlayer = $Latch
@onready var _hover: AudioStreamPlayer = $Hover


func _ready() -> void:
	var hit: Interactable = $Book/Hit/Interactable
	hit.grabbed.connect(open_menu)
	hit.hovered.connect(_hover.play)
	hit.hovered.connect(_lift.bind(Ledger.HOVER_LIFT))
	hit.unhovered.connect(_lift.bind(0.0))


func open_menu() -> void:
	_latch.play()
	menu.show()


## Lifts the book's look `height` above where it lies and tips it as much as the ledger does, eased.
## Its Hit stays put, so the lift never takes the book out from under the mouse (a hover flicker).
func _lift(height: float) -> void:
	if _lifting != null:
		_lifting.kill()
	_lifting = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_lifting.tween_property(_model, "position", _rest + Vector3.UP * height / _book.scale.y, Ledger.HOVER_TIME)
	_lifting.parallel().tween_property(_model, "rotation:x", -Ledger.HOVER_TILT * height / Ledger.HOVER_LIFT, Ledger.HOVER_TIME)
