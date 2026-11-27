class_name ArchiveDrawer
extends Node3D
## The ARCHIVE DRAWER (research/chapter4-survey.md §9a): DESK RATIONALISATION phase 2 retires the
## ledger binder and the FILES folder when UNIVERSE opens, and this open steel drawer drops onto the
## desk's left edge in their place (its Retirement arrives at phase 2 and posts MEMO 4-R). Two
## hanging folders stand in it: LEDGER opens the ledger's book, FILES (the second tab) the memo files.
## A folder shows once its record exists (the ledger card stamped, a memo filed); hovered, it rises.

const Memo := preload("res://entities/milestone/milestone_memo.gd")
## How far a hovered folder rises out of the drawer (m) and how long that takes (s).
const HOVER_LIFT := 0.03
const HOVER_TIME := 0.15

@export var ledger: Ledger
## The MilestoneMemo whose files the FILES folder opens.
@export var memo: CanvasLayer

@onready var _ledger_folder: Node3D = $Ledger
@onready var _files_folder: Node3D = $Files


func _ready() -> void:
	_wire(_ledger_folder, func() -> void: ledger.open())
	_wire(_files_folder, func() -> void: (memo as Memo).open_files())


func _process(_delta: float) -> void:
	_ledger_folder.visible = Ledger.unlocked(SaveManager.save)
	_files_folder.visible = not Profile.filed().is_empty()


func _wire(folder: Node3D, open: Callable) -> void:
	var hit: Interactable = folder.get_node("Hit/Interactable")
	var rest := folder.position
	var up := folder.basis.y
	var lifting: Array[Tween] = [null]
	var lift := func(height: float) -> void:
		if lifting[0] != null:
			lifting[0].kill()
		lifting[0] = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		lifting[0].tween_property(folder, "position", rest + up * height, HOVER_TIME)
	hit.grabbed.connect(open)
	hit.hovered.connect(lift.bind(HOVER_LIFT))
	hit.unhovered.connect(lift.bind(0.0))
