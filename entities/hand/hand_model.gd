class_name HandModel
extends Node3D
## The player's hand on screen, a cartoon clerk's glove in cold grey (three fingers and a
## thumb). Points when idle, opens over something grabbable, closes on what it holds, pinches
## paper by its corner, and leans after the mouse.
## The Hand autoload says where and which pose.

enum Pose { POINT, OPEN, GRAB, PINCH, REACH }

const FINGERS: Array[String] = ["Index", "Middle", "Ring", "Thumb"]
const THUMB := 3
## Per finger: curl of segments 1..3 (degrees, negative bends down toward the palm side) and
## the spread of segment 1 (degrees about up, positive toward the thumb).
## A thumb that is not in use lies along the side of the palm (POINT): curled under it, it took the
## skin at its base along and left a dent in the hand's side.
const POSES := {
	Pose.POINT: [[-8, -4, -3, 4], [-80, -85, -50, 0], [-80, -85, -50, -4], [-18, -20, -12, -28]],
	Pose.OPEN: [[-14, -12, -8, 16], [-10, -12, -8, 0], [-14, -14, -8, -16], [-12, -6, 0, 28]],
	Pose.GRAB: [[-38, -42, -30, 18], [-38, -42, -30, 0], [-38, -42, -30, -18], [-42, -28, -20, 20]],
	Pose.PINCH: [[-50, -55, -35, 6], [-80, -85, -50, 0], [-85, -85, -50, -6], [-28, -16, -10, -38]],
	Pose.REACH: [[-32, -22, -14, 14], [-32, -22, -14, 0], [-32, -22, -14, -14], [-34, -18, -10, 20]],
}
## The thumb's rest direction in the Blender build: forward and out to the left.
const THUMB_YAW := deg_to_rad(40.0)
## The point of the hand that sits on the target, per pose (model space): the index tip
## when pointing, the underside of the palm when open, the knuckles when holding (so the
## fingers wrap the far side of the cabbage), where index and thumb tips meet when pinching.
const ANCHORS := {
	Pose.POINT: Vector3(-0.042, -0.016, -0.154),
	Pose.OPEN: Vector3(0.0, -0.021, -0.055),
	Pose.GRAB: Vector3(0.0, -0.021, -0.066),
	Pose.PINCH: Vector3(-0.039, -0.056, -0.080),
	Pose.REACH: Vector3(0.0, -0.021, -0.066),
}
## Whole-hand pitch per pose (radians, negative tips the fingers down toward the desk).
## The pointing finger stays far shallower than the camera's 61 deg look-down: at -22 deg the camera saw
## it end-on, a stub instead of a finger.
const PITCH := { Pose.POINT: deg_to_rad(-14.0) }
## Whole-hand yaw per pose (0 if not listed): pinching comes in from the lower left, fingers up and right.
const YAW := { Pose.PINCH: deg_to_rad(-35.0) }
const POSE_SPEED := 16.0
const SWAY_SPEED := 9.0
## Radians of lean per m/s of hand speed, and the most it ever leans.
const SWAY_GAIN := 0.14
const MAX_SWAY := 0.6
## Cartoon squash when the hand changes pose: how hard per pose, and how fast it settles.
const PUNCH := { Pose.POINT: 0.3, Pose.OPEN: -0.5, Pose.GRAB: 1.0, Pose.PINCH: 0.6, Pose.REACH: 0.4 }
const PUNCH_SPEED := 10.0
## Seconds after a pose change until the blend is done (exp(-POSE_SPEED * 1.5) ~ 4e-11): the fingers
## then snap to the pose exactly and the skeleton is left alone until the next change.
const SETTLE_TIME := 1.5
## A clerk's impatience (only a glove that `fidgets`, the player's): pointing and left still for
## IDLE_AFTER s, the index taps twice (TAP_CURL deeper, TAP_TIME s each), then again every
## TAP_AGAIN s (random in that range). Any motion ends it.
const IDLE_AFTER := 8.0
const TAP_CURL := -12.0
const TAP_TIME := 0.09
const TAP_AGAIN := Vector2(4.0, 7.0)

var pose := Pose.POINT:
	set(value):
		if value != pose:
			_punch = PUNCH[value]
			_settling = SETTLE_TIME
		pose = value
## The whole glove's turn about up (radians): Hand.heading_of the camera, so it reaches up the screen.
var heading := 0.0
## Uniform scale about the anchor (the hired hands are half size).
@export var size := 1.0
## The cuff's scale (the sleeve bone): below 1 where a long dark sleeve would hide the glove.
@export var sleeve := 1.0
## Taps its index when left idle (the player's glove only).
@export var fidgets := false
var _punch := 0.0
var _angles: Array = POSES[Pose.POINT].duplicate(true)
var _anchor: Vector3 = ANCHORS[Pose.POINT]
var _pitch: float = PITCH.get(Pose.POINT, 0.0)
var _yaw := 0.0
var _sway := Vector3.ZERO
var _last_target := Vector3.ZERO
var _bones: Array[PackedInt32Array] = []
var _sleeve := -1
## Seconds of pose blend left (SETTLE_TIME); 0 once the fingers sit exactly on the pose.
var _settling := 0.0
## Seconds the hand has stood still, and when (on that clock) the next tap starts.
var _idle := 0.0
var _next_tap := IDLE_AFTER

@onready var _skeleton: Skeleton3D = $Model/Armature/Skeleton3D


func _ready() -> void:
	for finger in FINGERS:
		_bones.append(PackedInt32Array([1, 2, 3].map(func(i: int) -> int:
				return _skeleton.find_bone("%s%d" % [finger, i]))))
	_sleeve = _skeleton.find_bone("Sleeve")
	_apply_angles()


## Puts `anchor` of the current pose on `target`, leaning with the motion since last frame.
func move_to(target: Vector3, delta: float) -> void:
	if delta > 0.0:
		var velocity := (target - _last_target) / delta if _last_target != Vector3.ZERO else Vector3.ZERO
		var parent := get_parent_node_3d()
		if parent != null:
			velocity = parent.global_basis.orthonormalized().inverse() * velocity  # Leans in its own frame.
		velocity = Basis(Vector3.UP, -heading) * velocity
		_sway = _sway.lerp(sway(velocity), 1.0 - exp(-SWAY_SPEED * delta))
		if _settling > 0.0:
			_settling -= delta
			# Done blending: land on the pose exactly (one last skeleton update).
			var t := 1.0 if _settling <= 0.0 else 1.0 - exp(-POSE_SPEED * delta)
			_anchor = _anchor.lerp(ANCHORS[pose], t)
			_pitch = lerpf(_pitch, PITCH.get(pose, 0.0), t)
			_yaw = lerpf(_yaw, YAW.get(pose, 0.0), t)
			_angles = blend(_angles, POSES[pose], t)
			_apply_angles()
		_punch *= exp(-PUNCH_SPEED * delta)
		if fidgets:
			_fidget(target, delta)
	_last_target = target
	basis = Basis(Vector3.UP, heading) * Basis.from_euler(_sway + Vector3(_pitch, _yaw, 0.0)) * Basis.from_scale(squash(_punch) * size)
	global_position = target - basis * _anchor


## Idle and pointing: taps the index now and then (tap_curl), straight back on any motion.
func _fidget(target: Vector3, delta: float) -> void:
	if target != _last_target or pose != Pose.POINT or _settling > 0.0:
		if _idle > IDLE_AFTER:
			_apply_angles()  # Mid-tap: the finger back on its pose.
		_idle = 0.0
		_next_tap = IDLE_AFTER
		return
	_idle += delta
	var tap := _idle - _next_tap
	if tap < 0.0:
		return
	var curl := tap_curl(tap)
	_apply_angles(curl)
	if tap >= TAP_TIME * 4.0:
		_next_tap = _idle + randf_range(TAP_AGAIN.x, TAP_AGAIN.y)


## The index's extra curl (degrees) `t` s into a double tap: down and up twice, TAP_TIME each way.
static func tap_curl(t: float) -> float:
	if t < 0.0 or t >= TAP_TIME * 4.0:
		return 0.0
	return TAP_CURL * sin(PI * fmod(t, TAP_TIME * 2.0) / (TAP_TIME * 2.0))


## Buttons (`pressing`) are pointed at and pressed with the index, never grabbed; paper
## (`carrying`) is pinched by a corner, and handles (`reaching`) are already half gripped
## while hovered.
static func pose_for(holding: bool, hovering: bool, pressing := false, carrying := false, reaching := false) -> Pose:
	if carrying and (holding or hovering):
		return Pose.PINCH
	if reaching and hovering and not holding:
		return Pose.REACH
	return Pose.POINT if pressing else Pose.GRAB if holding else Pose.OPEN if hovering else Pose.POINT


## Lean as Euler angles: moving forward tips the fingers down, sideways rolls the hand
## and turns it a little into the motion, like a hand dragged by its wrist.
static func sway(velocity: Vector3) -> Vector3:
	var lean := Vector3(velocity.z, -velocity.x * 0.5, -velocity.x) * SWAY_GAIN
	return lean.clamp(-Vector3.ONE * MAX_SWAY, Vector3.ONE * MAX_SWAY)


## Volume-ish squash: positive flattens and widens (a clench), negative stretches (a pop).
static func squash(punch: float) -> Vector3:
	return Vector3(1.0 + 0.08 * punch, 1.0 - 0.14 * punch, 1.0 + 0.04 * punch)


## Rotation of one finger segment for a curl and (segment 0 only) a spread, in degrees.
static func segment_rotation(finger: int, segment: int, curl: float, spread: float) -> Quaternion:
	var side := Vector3.RIGHT.rotated(Vector3.UP, THUMB_YAW) if finger == THUMB else Vector3.RIGHT
	var q := Quaternion(side, deg_to_rad(curl))
	if segment == 0:
		q = Quaternion(Vector3.UP, deg_to_rad(spread)) * q
	return q


static func blend(from: Array, to: Array, t: float) -> Array:
	var out := []
	for f in from.size():
		out.append(range(4).map(func(k: int) -> float: return lerpf(from[f][k], to[f][k], t)))
	return out


## `index_tap`: extra curl (degrees) on the index's first segment (the idle tap).
func _apply_angles(index_tap := 0.0) -> void:
	# the sleeve stays level while the glove pitches
	_skeleton.set_bone_pose_rotation(_sleeve, Quaternion(Vector3.RIGHT, -_pitch))
	_skeleton.set_bone_pose_scale(_sleeve, Vector3.ONE * sleeve)
	for f in FINGERS.size():
		for s in 3:
			var bone := _bones[f][s]
			var rest := _skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
			var curl: float = _angles[f][s] + (index_tap if f == 0 and s == 0 else 0.0)
			_skeleton.set_bone_pose_rotation(bone, segment_rotation(f, s, curl, _angles[f][3]) * rest)
