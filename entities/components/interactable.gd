class_name Interactable
extends Node
## Makes its parent CollisionObject3D hoverable and grabbable by the Hand autoload.
## The parent reacts to the signals; the Hand only picks, grabs and swaps the cursor.

@warning_ignore("unused_signal")
signal hovered
@warning_ignore("unused_signal")
signal unhovered
@warning_ignore("unused_signal")
signal grabbed
@warning_ignore("unused_signal")
signal released

## Layer of hover_box bodies (the cards' one: the hand's ray finds it, nothing collides with it).
const HOVER_LAYER := 8
## The default feel (see has_feel): a quiet metal tick on hover, and its timings (s): lifting in,
## settling back, pressing down, and the release's short mechanical overshoot (BACK_SWING: ~2.7 %).
const HOVER_TICK := preload("res://entities/components/hover_tick.tscn")
const HOVER_IN := 0.1
const HOVER_OUT := 0.14
const PRESS_DOWN := 0.06
const PRESS_UP := 0.15
const BACK_SWING := 0.85

@export var enabled := true
## What it does, shown next to it while hovered (Hand: at once the first time, after a second later).
@export_multiline var tooltip := ""
## A button to press rather than a thing to pick up: the hand points at it, tapping its finger,
## and presses in while held.
@export var pressable := false
## Held, the palm rests this far above the parent's centre (a cabbage's radius by default).
@export var grip_height := 0.135
## A handle: hovered, the hand already closes half on it, ready to grab (a fixed handle: under the
## mouse, not on its centre: Hand.handle_spot).
@export var reach := false
## While true, the hand also grabs it by sweeping into it with the button already held (catching
## something in the air), not only by pressing over it.
var catchable := false
## Carried from below like a sheet of paper: held, the hand turns palm up and sits
## carry_offset from the parent (the parent keeps it current, e.g. under a lifted card).
@export var carried := false
var carry_offset := Vector3.ZERO
## The default feel for a button or handle (pressable or reach) whose owner does not react to hover
## itself: hovered, a quiet metal tick, and feel_node (if set) moves feel_offset (its parent's space)
## and turns feel_turn (rad); a button presses feel_node in by press_offset while held and springs
## back on release; a handle stays lifted while held. Like expensive office equipment: small, quick, weighty.
## feel_node is a look part beside the parent body, never the body or above it: a pick box that lifts
## slides out from under the mouse at its edge and the hover flickers on and off.
@export var feel_node: Node3D
@export var feel_offset := Vector3.ZERO
@export var feel_turn := Vector3.ZERO
@export var press_offset := Vector3.ZERO
## The default feel for something that is not a button either (a lamp that only explains itself).
@export var feel_hover := false
## Never the default feel: the owner reacts to hover some other way. An owner connected to `hovered`
## is skipped anyway, so nothing doubles.
@export var own_hover := false
## The hover tick's bus, if not the desk's (the map table's buttons: SfxMap, heard while the camera is there).
@export var tick_bus := &""

var _hover := false
var _held := false
## The feel applied to feel_node now: x the hover lift, y the press (each 0..1).
var _pose := Vector2.ZERO
var _feel: Tween
var _tick: SoundCue


func _ready() -> void:
	get_parent().set_meta(&"interactable", self)
	hovered.connect(_on_hovered)
	unhovered.connect(_on_unhovered)
	grabbed.connect(_on_grabbed)
	released.connect(_on_released)


## Gets the default feel: a button, handle or feel_hover thing (never a cabbage) whose owner has no
## hover reaction of its own.
func has_feel() -> bool:
	if own_hover or catchable or not (pressable or reach or feel_hover):
		return false
	return hovered.get_connections().all(func(c: Dictionary) -> bool: return (c.callable as Callable).get_object() == self)


## Something to grab or press: its owner listens to `grabbed`. A display that only explains itself
## (a hover_box, the price slate's board, a gauge) is not: the hand shows its tooltip and leaves it be.
func grabbable() -> bool:
	return grabbed.get_connections().any(func(c: Dictionary) -> bool: return (c.callable as Callable).get_object() != self)


## Only explains itself (a counter, a gauge, the price slate's board, the reminder slip, the map's clock):
## nothing to press, reach for, carry or grab, so the hand keeps pointing over it.
func info_only() -> bool:
	return not (pressable or reach or carried or grabbable())


## Hovered, held or neither, the feel's target: (lift, press).
func feel_target() -> Vector2:
	if _held and (pressable or feel_hover) and not reach:
		return Vector2(0.0, 1.0)
	return Vector2(1.0 if _hover or _held else 0.0, 0.0)


func _on_hovered() -> void:
	_hover = true
	if not has_feel():
		return
	if _tick == null:
		_tick = HOVER_TICK.instantiate()
		if tick_bus != &"":
			_tick.bus = tick_bus
		add_child(_tick)
	var at := feel_node if is_instance_valid(feel_node) else get_parent() as Node3D
	_tick.cue(at.global_position if at != null else Vector3.ZERO)
	_feel_to(HOVER_IN, Tween.TRANS_CUBIC)


func _on_unhovered() -> void:
	_hover = false
	if has_feel():
		_feel_to(HOVER_OUT, Tween.TRANS_QUAD)


func _on_grabbed() -> void:
	_held = true
	if has_feel():
		_feel_to(PRESS_DOWN, Tween.TRANS_QUAD)


func _on_released() -> void:
	_held = false
	if has_feel():
		_feel_to(PRESS_UP, -1)


## Eases the pose to feel_target in `time`: `trans` with EASE_OUT, or -1 for the release's
## small overshoot (back_out).
func _feel_to(time: float, trans: int) -> void:
	if _feel != null:
		_feel.kill()
	var from := _pose
	var to := feel_target()
	_feel = create_tween()
	_feel.tween_method(func(t: float) -> void:
		var k := back_out(t) if trans < 0 else Tween.interpolate_value(0.0, 1.0, t, 1.0, trans, Tween.EASE_OUT) as float
		_apply(from.lerp(to, k)), 0.0, 1.0, time)


## Moves feel_node by the change from the last pose (added on, so the owner's own motion stays).
func _apply(pose: Vector2) -> void:
	var step := pose - _pose
	_pose = pose
	if not is_instance_valid(feel_node):
		return
	feel_node.position += feel_offset * step.x + press_offset * step.y
	feel_node.rotation += feel_turn * step.x


## BACK easing out with a mechanical overshoot of BACK_SWING (about 2.7 % at 0.85), not a bounce.
static func back_out(t: float, swing := BACK_SWING) -> float:
	var u := t - 1.0
	return 1.0 + (swing + 1.0) * u * u * u + swing * u * u


static func of(object: Object) -> Interactable:
	if object == null or not object.has_meta(&"interactable"):
		return null
	if object is Node3D and not (object as Node3D).is_visible_in_tree():
		return null  # Hidden (not on the desk yet): nothing to hover.
	var found := object.get_meta(&"interactable") as Interactable
	return found if found != null and found.enabled else null


## Makes `box` (in `target`'s space) of a display hoverable for its `text` only (a counter, a gauge):
## a body on the cards' layer, found by the hand's ray, colliding with nothing.
static func hover_box(target: Node3D, box: AABB, text: String) -> Interactable:
	var body := StaticBody3D.new()
	body.collision_layer = HOVER_LAYER
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = box.size
	shape.shape = cube
	shape.position = box.get_center()
	body.add_child(shape)
	var hover := Interactable.new()
	hover.tooltip = text
	body.add_child(hover)
	target.add_child(body)
	return hover
