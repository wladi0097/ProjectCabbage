class_name Retirement
extends Node
## DESK RATIONALISATION (research/chapter4-survey.md §9a): the desk compacts in phases. A prop that
## goes, or the merged console that takes its place (`arrives`), carries one of these as a child
## (retirement.tscn), set to its `phase` (phase_of: 1 at the rocket launch, 2 once UNIVERSE opens;
## only phase 2 retires anything, the archive drawer taking the ledger binder and the memo folder).
## Loaded past its phase, a retiring prop is simply gone and the merged console simply there.
## Live, the merged console conducts: once the phase is reached and the desk is in view (not
## looking through `telescope`), it posts MEMO 4-R on `memo` (MilestoneMemo.post), the retiring
## props of its phase lift straight up and away GAP s apart in their `order` (a steel scrape,
## `Lift`), and after the last one it drops onto the desk with a thud (`Thud`) and a squash.
## A retired prop is hidden and none of its Interactables answer any more; `reveal` (a blanking
## plate where it stood) comes up in its place. A retired prop keeps its position and its script running.

const GROUP := &"retirement"
## Seconds between two props lifting off, how high they go (m) and how long the lift and the
## merged console's drop take (the supply console's chapter 3 lift).
const GAP := 0.4
const HEIGHT := 1.6
const LIFT_TIME := 0.45
const DROP_TIME := 0.45
## MEMO 4-R, split over the paper's three lines (the last one follows "Effective immediately: "),
## each short enough for its line.
const MEMO_RE := "4-R: DESK RATIONALISATION, PHASE %d"
const MEMO_NOTE := "The following items duplicate the function of other items."
const MEMO_LINE := "removal this shift. Please do not wave."

@export var phase := 1
## Retiring props lift in this order (0 first).
@export var order := 0
## This is the merged console: hidden until its phase, then it drops in.
@export var arrives := false
## Shown where the prop stood once it is gone (optional).
@export var reveal: Node3D
## The merged console posts the phase's memo here (a MilestoneMemo) and waits while the telescope looks.
@export var memo: Node
@export var telescope: Telescope
## The memo's last line (after "Effective immediately: "): a phase may say where things went.
@export var memo_line := MEMO_LINE

## The phase has played out for this prop (gone, or arrived).
var done := false

@onready var _prop: Node3D = get_parent()
@onready var _rest := _prop.position
@onready var _scale := _prop.scale


## The desk's rationalisation phase for `save`: 0 before the launch, 1 after it, 2 once UNIVERSE opens.
static func phase_of(save: SaveGame) -> int:
	if not save.rocket_launched:
		return 0
	return 2 if save.survey_tier >= 2 else 1


## Whether `node` carries a Retirement and has retired (lifted away for good).
static func gone(node: Node) -> bool:
	var own := node.get_node_or_null(^"Retirement") as Retirement
	return own != null and own.done and not own.arrives


func _ready() -> void:
	add_to_group(GROUP)
	set_process(arrives)
	# Deferred: the prop's own _ready (after this child's) may set its visibility.
	if phase_of(SaveManager.save) >= phase:
		_settle.call_deferred()
	elif arrives:
		_hide.call_deferred()


func _process(_delta: float) -> void:
	if done or phase_of(SaveManager.save) < phase or (telescope != null and telescope.is_looking()):
		return
	var leaving := retiring(get_tree().get_nodes_in_group(GROUP), phase)
	for k in leaving.size():
		leaving[k].lift(k * GAP)
	if memo != null:
		memo.post({re = tr(MEMO_RE) % phase, note = MEMO_NOTE, bonus = memo_line})
	drop(leaving.size() * GAP + LIFT_TIME)


## The retiring props among `nodes` (Retirements) for `of_phase` not yet gone, in their order.
static func retiring(nodes: Array, of_phase: int) -> Array[Retirement]:
	var out: Array[Retirement] = []
	for node: Retirement in nodes:
		if not node.arrives and not node.done and node.phase == of_phase:
			out.append(node)
	out.sort_custom(func(a: Retirement, b: Retirement) -> bool: return a.order < b.order)
	return out


## Lifts the prop straight up and away after `delay` s; it is gone from now on.
func lift(delay := 0.0) -> void:
	done = true
	_enable(false)
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func() -> void: $Lift.cue(_prop.global_position))
	tween.tween_property(_prop, "position", _rest + _up() * HEIGHT, LIFT_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_settle)


## The merged console drops onto the desk after `delay` s, with a thud and a squash.
func drop(delay := 0.0) -> void:
	done = true
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func() -> void:
		_prop.position = _rest + _up() * HEIGHT
		_prop.visible = true)
	tween.tween_property(_prop, "position", _rest, DROP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_enable(true)
		$Thud.cue(_prop.global_position))
	tween.tween_property(_prop, "scale", _scale * Vector3(1.06, 0.88, 1.06), 0.06)
	tween.tween_property(_prop, "scale", _scale, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## The phase is over for this prop: a retiring one hidden (its blank shown), a merged one in place.
func _settle() -> void:
	done = true
	_prop.position = _rest
	_prop.visible = arrives
	_enable(arrives)
	if reveal != null:
		reveal.visible = not arrives


func _hide() -> void:
	_prop.visible = false
	_enable(false)


func _enable(on: bool) -> void:
	for found in _prop.find_children("*", "", true, false):
		if found is Interactable:
			(found as Interactable).enabled = on


## World up in the prop's parent space (a prop may sit under a turned or scaled parent).
func _up() -> Vector3:
	var parent := _prop.get_parent_node_3d()
	return Vector3.UP if parent == null else (parent.global_basis.inverse() * Vector3.UP)
