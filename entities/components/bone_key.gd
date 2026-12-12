class_name BoneKey
extends RefCounted
## A key or plunger that is a bone of a skinned model (the radio's keys, the supply console's buy
## button). Hovered it sinks a little under the fingertip, pressed it bottoms out in the owner's
## press time, released it springs back with the Interactable's short mechanical overshoot (or to
## the hover sink while the hand is still on it). One stored tween, killed before the next.

## Hovered, the key sinks this share of its full depth (unless its owner gives its own hover_sink).
const HOVER_SINK := 0.15

var _host: Node
var _skeleton: Skeleton3D
var _bone: int
var _depth: Vector3
var _press_time: float
var _hover_sink: float
var _hover := false
var _down := false
var _tween: Tween


## Bone `bone` of `skeleton` sinks by `depth` (bone space) when pressed, in `press_time`, and by
## `hover_sink` of it when hovered; tweens run on `host`.
func _init(host: Node, skeleton: Skeleton3D, bone: String, depth: Vector3, press_time := 0.05,
		hover_sink := HOVER_SINK) -> void:
	_host = host
	_skeleton = skeleton
	_bone = skeleton.find_bone(bone)
	_depth = depth
	_press_time = press_time
	_hover_sink = hover_sink


## How far the key sinks (of its full depth): all the way while `down`, `hover_sink` while `hovered`.
static func sink(hovered: bool, down: bool, hover_sink := HOVER_SINK) -> float:
	return 1.0 if down else (hover_sink if hovered else 0.0)


func hover(on: bool) -> void:
	_hover = on
	if not _down:
		_go(Interactable.HOVER_IN if on else Interactable.HOVER_OUT, Tween.TRANS_CUBIC if on else Tween.TRANS_QUAD)


func press(down: bool) -> void:
	_down = down
	if down:
		_go(_press_time, Tween.TRANS_LINEAR)
	else:
		_go(Interactable.PRESS_UP, -1)


## Where the key's bone sits now (bone space).
func at() -> Vector3:
	return _skeleton.get_bone_pose_position(_bone)


func rest() -> Vector3:
	return _skeleton.get_bone_rest(_bone).origin


func _go(time: float, trans: int) -> void:
	if not is_instance_valid(_skeleton) or not _host.is_inside_tree():
		return  # A late release (the auto-buy's timer) after the console left.
	if _tween != null:
		_tween.kill()
	var from := at()
	var to := rest() + _depth * sink(_hover, _down, _hover_sink)
	_tween = _host.create_tween()
	_tween.tween_method(func(t: float) -> void:
		var k := Interactable.back_out(t) if trans < 0 else Tween.interpolate_value(0.0, 1.0, t, 1.0, trans, Tween.EASE_OUT) as float
		_skeleton.set_bone_pose_position(_bone, from.lerp(to, k)), 0.0, 1.0, time)
