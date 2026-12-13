class_name RocketSite
extends Node3D
## Chapter 4's launch site, seen through the telescope: a pad, six rocket parts and the launch post.
## A part whose card is stamped (save.stamped) lies loose on the grass beside the pad (dropped in with
## a thump the first time it shows up while the site is on screen). The player drags it onto the pad:
## the next part in PARTS order snaps onto the stack and its id goes into save.rocket_assembled; any
## other part, or a drop away from the stack top, goes back to its spot with a notice. Held, a part
## moves on the upright plane through the pad that faces the camera (left/right, up/down, never
## toward or away from it), so it is put on top of the stack where it is seen. With all six on and the
## desk card LAUNCH AUTHORISATION stamped (UpgradeDesk.LAUNCH_CARD, dealt once the six are on), the
## red launch button rises out of the ground the next time the site is on screen; pressing it counts
## down from COUNT_FROM on a paper slip over the launch post (one count per countdown_step, the Voice
## slot starting with the first), vents on the first count, swings the gantry's service arms clear
## on the voice's "three" (ARMS_AT), lights the three lamps on the last three, ignites at IGNITION_AT
## (exhaust, rumble, shake) and lifts off on zero: the camera jolts (LIFT_OFF_KICK, easing off over
## KICK_TIME), shakes with the rumble and tips up after the slow first climb, then `launched` is emitted (the telescope sets save.rocket_launched).
## Front is +z: stencils and the launch post face that way.

signal launched
## The TO DESK sign was clicked: the telescope view goes back to the desk (its 2D tab comes with the universe).
signal to_desk

## The part cards, bottom to top: the order they must be stacked in (agent contract with the cards).
const PARTS := ["rocket_engine", "rocket_fins", "rocket_tank_lower", "rocket_tank_upper",
		"rocket_guidance", "rocket_nose"]
## Each part's node under Parts, in PARTS order.
const NODES := ["Engine", "Fins", "TankLower", "TankUpper", "Guidance", "Nose"]
## How far each part raises the stack (rocket_geo.py: bottom to the top face the next part sits on).
const HEIGHTS := [0.9, 0.8, 1.5, 1.2, 0.7, 1.85]
## Where the engine stands: the steel launch ring's top.
const PAD_TOP := 0.34
## Where each part lies loose (local, on the grass), and how far it reaches from there (fins: tips).
const SPOTS := [Vector3(3.0, 0, 1.6), Vector3(-3.2, 0, 1.8), Vector3(3.0, 0, -1.2),
		Vector3(5.6, 0, 0.2), Vector3(-3.4, 0, -0.6), Vector3(5.4, 0, 2.8)]
const REACH := [0.72, 1.26, 0.72, 0.72, 0.67, 0.54]
## The pad's radius: the launch post and the loose parts stay outside it.
const PAD_RADIUS := 2.3
## A part let go with its bottom within this of the pad's axis (sideways) is over the pad, and it is
## tried on the stack when its bottom is also this far below / above the stack top.
const SNAP_RADIUS := 2.2
const SNAP_BELOW := 0.5
const SNAP_ABOVE := 2.5
## Near the snap point a held part is pulled this much of the way onto it (a gentle magnet).
const MAGNET := 0.5
## A held part stays within this far of the pad sideways, and this far above the stack top.
const DRAG_WIDE := 9.0
const DRAG_HIGH := 6.0
## Held, a part sways this far (rad) so it reads as carried, not stacked.
const SWAY := 0.09
## How quickly a held part catches up with the mouse (1/s).
const FOLLOW := 12.0
## A delivered part falls from this high.
const DROP_HEIGHT := 9.0
## How long the notice over the pad stays up (s).
const NOTICE_TIME := 2.6
const LAMP_LIT := 3.5
## Where the glove's knuckles sit on a held part (see _hold).
const GRIP := Vector3(-0.6, 0.95, 0.5)
## The empty glove floats this much nearer the camera than the pad (m), in front of every loose part.
const HOVER_FRONT := 3.0
## The desk hand's script, for its button tap (tap_lift).
const HandScript := preload("res://globalScripts/hand.gd")
## The glove's lowest point stays this high over the turf (m): where the hover distance would sink it,
## it slides nearer the camera along the mouse ray; a held part is lifted.
const FLOOR_CLEAR := 0.05
## How close (m) two of the glove's corners count as level when finding its lowest point (glove_bottom).
const BOTTOM_TIE := 0.01
## The empty glove's fingertip stops this far short of a solid thing on the mouse ray (the sign, the
## launch post), so the glove stays in front of it instead of sinking into it.
const SURFACE_GAP := 0.05
## How long the fingertip stays down on the red button after the press (s): the cap's dip.
const PRESS_TIME := 0.3

## The countdown: from COUNT_FROM to lift-off on zero (the only place its length is set). Venting
## starts on the first count, the engine lights IGNITION_AT counts out, the three lamps light on the
## last three counts. The Voice slot (a recorded countdown) starts with COUNT_FROM, so its "lift-off"
## lands at lift_off_time() (4.5 s): the recording's contract.
const COUNT_FROM := 3
const IGNITION_AT := 1
## Extra lines on the slip under the count, by counts left.
const COUNT_NOTES := {
	COUNT_FROM: "Launch sequence initiated. Please remain at your desk.",
	IGNITION_AT: "Ignition. Do not press the button again.",
}
const LIFT_OFF_LINE := "LIFT-OFF. No further action is required."
## Where the countdown slip stands, from the launch post: off to its right, clear of the rocket.
const COUNT_SLIP := Vector3(3.4, 1.4, 0)
## The camera shakes this many times as far as the stack, and tips up this far (rad) after it.
const CAMERA_SHAKE := 4.0
const FOLLOW_TILT := 0.55
## The jolt at lift-off: this much camera offset (m) on top of the rumble's shake, easing off over
## KICK_TIME s as the rocket climbs away. None of it with camera shake off in the settings.
const LIFT_OFF_KICK := 0.5
const KICK_TIME := 1.5
## The gantry's two service arms swing clear of the rocket (Arms/Swing "swing") this long after the
## press: on the Voice's "three" (launch_countdown.wav), well before the engine lights.
const ARMS_AT := 0.9
## The engine's rumble at full, once it is lit.
const RUMBLE_DB := -6.0

## Seconds per count and of the climb out of sight; how high it climbs.
@export var countdown_step := 1.5
@export var flight_time := 6.0
@export var flight_height := 90.0

var save: SaveGame
## Part index -> it is on the grass or the stack (shown); the rest are not bought yet.
var _present := {}
var _dragging := -1
## The held part's drag plane normal (local, horizontal, toward the camera) and the offset from
## the mouse's point on that plane to the part's origin, kept so the part does not jump on pickup.
var _drag_normal := Vector3.BACK
var _grab_offset := Vector3.ZERO
var _busy := -1
var _launching := false
var _flown := false
## The site's camera, taken at the press: the one the launch shakes and tips up.
var _camera: Camera3D
var _shake := 0.0
## The lift-off jolt left (m of camera offset), easing to 0.
var _kick := 0.0
var _notice_left := 0.0
var _menu: CanvasItem
## Seconds the fingertip has left down on the pressed button (PRESS_TIME).
var _pressing := 0.0

@onready var _stack: Node3D = $Stack
@onready var _exhaust: CPUParticles3D = $Stack/Exhaust
@onready var _console: StaticBody3D = $Console
@onready var _cap: Node3D = $Console/CapRest/Cap
## The top of the red button, where the fingertip goes (it dips with the cap).
@onready var _press_tip: Node3D = $Console/CapRest/Cap/Press
@onready var _desk_sign: StaticBody3D = $DeskSign
## Hovered, the TO DESK sign lifts a touch and its arrow slides toward the desk (its "hover" animation).
@onready var _sign_hover: AnimationPlayer = $DeskSign/Hover
var _sign_lit := false
@onready var _lamps: Array[MeshInstance3D] = [$Console/Lamp1, $Console/Lamp2, $Console/Lamp3]
@onready var _dust: CPUParticles3D = $Dust
@onready var _smoke: CPUParticles3D = $Smoke
@onready var _voice: AudioStreamPlayer = $Voice
@onready var _rumble: AudioStreamPlayer = $Rumble
@onready var _arms: AnimationPlayer = $Arms/Swing
## The notice is a paper slip in the game's own type (main theme), pinned over its spot on screen.
@onready var _notice: Control = $Notice
@onready var _notice_text: Label = $Notice/Text
## Where the notice stands (local), under the slip's bottom edge.
var _notice_at := Vector3.ZERO
## The desk's glove, scaled up to the site. HandRig turns it so this camera sees it as the desk camera
## sees the desk hand (the launch camera's turn times the desk camera's inverse): it carries the held
## part by its top.
@onready var _hand: HandModel = $HandRig/Hand
@onready var _glove_mesh: MeshInstance3D = $HandRig/Hand/Model/Armature/Skeleton3D/Hand


## The id of the part that goes on next, "" once all six are on.
static func next_part(game: SaveGame) -> String:
	for id: String in PARTS:
		if not game.rocket_assembled.has(id):
			return id
	return ""


## Parts whose cards are stamped but which are not on the stack yet: they lie on the grass.
static func loose_parts(game: SaveGame) -> PackedStringArray:
	var loose := PackedStringArray()
	for id: String in PARTS:
		if game.stamped.has(id) and not game.rocket_assembled.has(id):
			loose.append(id)
	return loose


## All six parts are on and LAUNCH AUTHORISATION is stamped: the launch button is there.
static func can_launch(game: SaveGame) -> bool:
	return next_part(game) == "" and game.stamped.has(UpgradeDesk.LAUNCH_CARD)


## Puts part `id` on the stack if it is loose and the next one up; returns whether it went on.
static func try_assemble(game: SaveGame, id: String) -> bool:
	if id != next_part(game) or not game.stamped.has(id):
		return false
	game.rocket_assembled.append(id)
	return true


## Where the bottom of the part at stack position `index` sits (local height).
static func stack_height(index: int) -> float:
	var height := PAD_TOP
	for i in index:
		height += HEIGHTS[i]
	return height


## A part let go at `at` (local) lands on the pad.
static func over_pad(at: Vector3) -> bool:
	return Vector2(at.x, at.z).length() <= SNAP_RADIUS


## A part whose bottom is at `at` (local) sits on top of a stack of `stacked` parts closely enough
## to snap on.
static func over_stack(at: Vector3, stacked: int) -> bool:
	var rise := at.y - stack_height(stacked)
	return over_pad(at) and rise >= -SNAP_BELOW and rise <= SNAP_ABOVE


## The drag plane's normal for a camera looking along `forward` (local): horizontal, facing the camera.
static func drag_normal(forward: Vector3) -> Vector3:
	var flat := Vector3(-forward.x, 0, -forward.z)
	return flat.normalized() if flat.length() > 0.01 else Vector3.BACK


## Where a part held with `offset` goes for the mouse ray `from` + t * `dir` (all local): on the
## upright plane through the pad with `normal`, kept out of the ground and near the stack of
## `stacked` parts, and pulled toward the snap point once it is close. null if the ray misses.
static func drag_target(from: Vector3, dir: Vector3, normal: Vector3, offset: Vector3, stacked: int) -> Variant:
	var hit: Variant = Plane(normal, 0.0).intersects_ray(from, dir)
	if hit == null:
		return null
	var target: Vector3 = hit + offset - normal * normal.dot(offset)
	var side := Vector3.UP.cross(normal)
	var across := clampf(target.dot(side), -DRAG_WIDE, DRAG_WIDE)
	var top := stack_height(stacked)
	target = side * across + Vector3.UP * clampf(target.y, LaunchSite.ground_height(target.x, target.z), top + DRAG_HIGH)
	if over_stack(target, stacked):
		target = target.lerp(Vector3(0, top, 0), MAGNET)
	return target


func _ready() -> void:
	if save == null:
		save = SaveManager.save
	_menu = get_tree().root.find_child("InGameMenu", true, false) as CanvasItem
	_rebuild()


## Lays the site out from the save without a sound: the stack in order, loose parts on their spots,
## the launch post up once all six are on. Nothing is left once the rocket has gone.
func _rebuild() -> void:
	var assembled := save.rocket_assembled
	for i in PARTS.size():
		var part := _part(i)
		var stacked := assembled.has(PARTS[i])
		if stacked:
			part.reparent(_stack, false)
			part.position = Vector3(0, stack_height(assembled.find(PARTS[i])) - PAD_TOP, 0)
		part.visible = (stacked and not save.rocket_launched) or save.stamped.has(PARTS[i]) and not stacked
		_set_grabbable(i, part.visible and not stacked)
		if part.visible:
			_present[i] = true
	_console.visible = can_launch(save) and not save.rocket_launched
	_console.position.y = 0.0
	if save.rocket_launched:  # The arms stay swung clear of the empty pad.
		_arms.play(&"swing")
		_arms.seek(_arms.current_animation_length, true)
	_set_console_live(_console.visible)


func _part(i: int) -> StaticBody3D:
	return get_node("Parts/" + NODES[i]) if has_node("Parts/" + NODES[i]) else _stack.get_node(NODES[i])


func _set_grabbable(i: int, on: bool) -> void:
	var part := _part(i)
	(part.get_node("Shape") as CollisionShape3D).disabled = not on
	(part.get_node("Interactable") as Interactable).enabled = on


func _set_console_live(on: bool) -> void:
	(_console.get_node("Shape") as CollisionShape3D).disabled = not on
	(_console.get_node("Interactable") as Interactable).enabled = on


func _process(delta: float) -> void:
	_deliver_new()
	if can_launch(save) and not save.rocket_launched and not _launching and watched():
		save.pad_seconds += delta  # AWAITING CLEARANCE.
	if _dragging >= 0:
		_carry(delta)
	_steer_glove(delta)
	if _notice_left > 0.0:
		_notice_left -= delta
		_notice.visible = _notice_left > 0.0
		_pin_notice()
	_stack.position = Vector3(randf_range(-1, 1) * _shake, _stack.position.y, randf_range(-1, 1) * _shake)
	if launching() and _camera != null:  # Only the site's own camera, grabbed at the press.
		# The rocket itself still trembles with camera shake off in the settings.
		var amount := _shake * CAMERA_SHAKE + _kick if SettingsResource.camera_shake_allowed() else 0.0
		_camera.h_offset = randf_range(-1, 1) * amount
		_camera.v_offset = randf_range(-1, 1) * amount


## The button is pressed and the rocket has not flown off yet (countdown, climb, the beat after).
func launching() -> bool:
	return _launching and not _flown


## Someone is looking at the pad: the telescope view showing the site (the lens this site renders
## into is on screen), no boss report or in-game menu over it.
func watched() -> bool:
	var lens := get_viewport().get_parent() as CanvasItem
	return is_visible_in_tree() and lens != null and lens.is_visible_in_tree() and not BossReport.up and not (_menu != null and _menu.visible)


## Drops in each part bought since the last look, once the site is on screen, and raises the launch
## post once the launch is authorised (can_launch).
func _deliver_new() -> void:
	if not is_visible_in_tree() or save.rocket_launched:
		return
	for id in loose_parts(save):
		var i := PARTS.find(id)
		if not _present.has(i):
			_present[i] = true
			_drop_in(i)
	if can_launch(save) and not _console.visible:  # Authorised since the last look: the post comes up.
		_raise_console()


func _drop_in(i: int) -> void:
	var part := _part(i)
	var spot: Vector3 = SPOTS[i]
	part.visible = true
	part.position = spot + Vector3.UP * DROP_HEIGHT
	_busy = i
	var tween := create_tween()
	tween.tween_property(part, "position", spot, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_puff(spot, 1.0)
		$Thump.play())
	tween.tween_property(part, "scale", Vector3(1.08, 0.9, 1.08), 0.06)
	tween.tween_property(part, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		_busy = -1
		_set_grabbable(i, true))


func _puff(at: Vector3, size: float) -> void:
	_dust.position = at
	_dust.scale = Vector3.ONE * size
	_dust.restart()


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed and _dragging < 0:
		var hit := _pick()
		if hit == _console:
			press()
			get_viewport().set_input_as_handled()
		elif hit == _desk_sign:
			to_desk.emit()
			get_viewport().set_input_as_handled()
		elif hit != null:
			var i := NODES.find(String(hit.name))
			if i >= 0 and i != _busy and loose_parts(save).has(PARTS[i]):
				_grab(i)
				$Lift.play()
				get_viewport().set_input_as_handled()
	elif not button.pressed and _dragging >= 0:
		drop(_dragging)
		get_viewport().set_input_as_handled()


## The tooltip of the part or launch post under the mouse ("" while dragging or over nothing that
## takes a hand): the telescope view lends it to the Hand, which is blocked over that view.
func hovered_tip() -> String:
	return _tip_of(_pick() if _dragging < 0 else null)


func _tip_of(hit: Node3D) -> String:
	var it := hit.get_node_or_null(^"Interactable") as Interactable if hit != null else null
	return it.tooltip if it != null and it.enabled else ""


## The part, launch post or sign under the `mouse` pixel (the mouse's own by default), through the
## viewport's camera.
func _pick(mouse := Vector2.INF) -> Node3D:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return null
	if mouse == Vector2.INF:
		mouse = get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(mouse)
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(mouse) * 500.0,
			Interactable.HOVER_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var body := hit.get("collider") as Node3D
	return body if body != null and is_ancestor_of(body) else null


## Picks up part `i`: the drag plane faces the camera, and the part keeps where it was grabbed.
func _grab(i: int) -> void:
	_dragging = i
	_grab_offset = Vector3.ZERO
	_hand.pose = HandModel.Pose.REACH
	_hand.visible = true
	_hold(i, 0.0)
	var ray := _mouse_ray()
	if ray.is_empty():
		return
	_drag_normal = drag_normal(global_basis.inverse() * -get_viewport().get_camera_3d().global_basis.z)
	var hit: Variant = Plane(_drag_normal, 0.0).intersects_ray(ray[0], ray[1])
	if hit != null:
		_grab_offset = _part(i).position - hit
		_grab_offset -= _drag_normal * _drag_normal.dot(_grab_offset)


## The mouse ray through the viewport's camera, in local space: [from, dir], or [] with no camera.
func _mouse_ray() -> Array:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return []
	var mouse := get_viewport().get_mouse_position()
	return [to_local(camera.project_ray_origin(mouse)), global_basis.inverse() * camera.project_ray_normal(mouse)]


## Moves the held part after the mouse on its drag plane.
func _carry(delta: float) -> void:
	var part := _part(_dragging)
	var ray := _mouse_ray()
	if ray.is_empty():
		return
	var hit: Variant = drag_target(ray[0], ray[1], _drag_normal, _grab_offset, save.rocket_assembled.size())
	if hit == null:
		return
	var target: Vector3 = hit
	var t := Time.get_ticks_msec() * 0.001
	# The glove under it stays out of the turf too: the part is lifted by what the glove would sink.
	var grip := global_transform * (target + _grip(_dragging))
	target.y += maxf(turf_sink(grip + glove_drop()), 0.0)
	part.position = part.position.lerp(target, 1.0 - exp(-FOLLOW * delta))
	part.rotation = Vector3(sin(t * 2.3) * SWAY, 0, cos(t * 1.7) * SWAY)
	_hold(_dragging, delta)


## Lets go of part `i` where it is: on the stack if its bottom is at the stack top and it is the
## next one up, back to its spot with a notice otherwise.
func drop(i: int) -> void:
	_dragging = -1
	_hand.visible = false
	var part := _part(i)
	create_tween().tween_property(part, "rotation", Vector3.ZERO, 0.12)
	var on_top := over_stack(part.position, save.rocket_assembled.size())
	if on_top and try_assemble(save, PARTS[i]):
		_snap(i)
		return
	_say("Out of sequence. Parts are fitted from the bottom up." if on_top
			else "Parts are fitted on the pad. Not on the grass.", SPOTS[i] + Vector3.UP * (HEIGHTS[i] + 1.2))
	$Refuse.play()
	_busy = i
	var tween := create_tween()
	tween.tween_property(part, "position", SPOTS[i] + Vector3.UP * 0.3, 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_property(part, "position", SPOTS[i], 0.15).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: _busy = -1)


## Shows `text` over `at` (local) for NOTICE_TIME.
func _say(text: String, at: Vector3) -> void:
	_notice_text.text = tr(text)
	_notice_at = at
	_notice.reset_size()
	_notice.visible = true
	_notice_left = NOTICE_TIME
	_pin_notice()


## Puts the notice slip on screen centred over its spot, its bottom edge there.
func _pin_notice() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var at := to_global(_notice_at)
	_notice.visible = _notice.visible and not camera.is_position_behind(at)
	_notice.position = camera.unproject_position(at) - Vector2(_notice.size.x / 2.0, _notice.size.y)


## The mouse is on the site: it is watched, the window has focus and the mouse is over the lens this
## site renders into (not a button over it). The glove is the cursor then (Hand's stand-in: the OS
## cursor hides).
func has_mouse() -> bool:
	var lens := get_viewport().get_parent() as Control
	return watched() and get_window().has_focus() and lens.get_viewport().gui_get_hovered_control() == lens


## The glove is the cursor while the site has the mouse or a part is held: it carries the held part
## (_hold). Over the launch post the fingertip snaps onto the red button, tapping, and stays down on it
## through the press (like the desk hand on a desk button). Empty elsewhere, it floats HOVER_FRONT
## nearer than the pad on the mouse ray, or just short of a solid thing nearer (the TO DESK sign, the
## site sign), so its anchor is on the pixel the click goes to: open over a part it can take, pointing
## elsewhere (the sign too).
func _steer_glove(delta: float) -> void:
	_pressing = maxf(_pressing - delta, 0.0)
	_hand.visible = _dragging >= 0 or has_mouse()
	if _hand.visible and _dragging < 0:
		aim_glove(get_viewport().get_mouse_position(), delta)
	else:
		_light_sign(false)


## The TO DESK sign answers the mouse on it as the desk's buttons do: it plays its hover animation
## on, and back off once the mouse leaves.
func _light_sign(on: bool) -> void:
	if on == _sign_lit:
		return
	_sign_lit = on
	if on:
		_sign_hover.play(&"hover")
	else:
		_sign_hover.play_backwards(&"hover")


## The empty glove for the mouse on pixel `mouse` (see _steer_glove).
func aim_glove(mouse: Vector2, delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var hit := _pick(mouse)
	_light_sign(hit == _desk_sign and _pressing <= 0.0)
	if hit == _console or _pressing > 0.0:
		_hand.pose = HandModel.Pose.POINT
		var lift := HandScript.tap_lift(Time.get_ticks_msec() / 1000.0, _pressing > 0.0) * _hand.size
		_glove_to(_press_tip.global_position + _press_tip.global_basis.y.normalized() * lift, delta)
		return
	var takes := hit != null and hit != _desk_sign and _tip_of(hit) != ""
	_hand.pose = HandModel.Pose.OPEN if takes else HandModel.Pose.POINT
	var from := camera.project_ray_origin(mouse)
	var dir := camera.project_ray_normal(mouse)
	var depth := camera.global_position.distance_to(global_position) - HOVER_FRONT
	hover_glove(from, dir, minf(depth, solid_distance(from, dir) - SURFACE_GAP), delta)


## How far along the ray `from` + t * `dir` (global) the first solid thing is (any collider in the
## site's world: parts, the launch post, the signs; the turf has none, see turf_sink), INF if none.
func solid_distance(from: Vector3, dir: Vector3) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 500.0))
	return from.distance_to(hit.position) if not hit.is_empty() else INF


## Puts the empty glove's anchor on the ray `from` + t * `dir` (global) at `depth`, or nearer along it
## where the glove would dip into the turf there (the anchor stays on the mouse's pixel either way).
func hover_glove(from: Vector3, dir: Vector3, depth: float, delta: float) -> void:
	var target := from + dir * depth
	var below := glove_drop()
	for k in 3:  # The turf rolls: settle on the height under the glove's new lowest point.
		var sink := turf_sink(target + below)
		if sink <= 0.0 or dir.y > -0.01:
			break
		target -= dir * (sink / -dir.y)
	_glove_to(target, delta)


## How far `low` (global) is below the turf plus FLOOR_CLEAR (negative: that far above it). The site
## stands at the launch site's origin, so its local x, z are the turf's.
func turf_sink(low: Vector3) -> float:
	var at := to_local(low)
	return LaunchSite.ground_height(at.x, at.z) + FLOOR_CLEAR - at.y


## The glove's lowest point (global): the corners of its box, the cuff cut to the glove's sleeve scale,
## as the glove stands now (pose, size, lean, HandRig's turn). Corners within a few mm of the lowest
## share it (weighted by height, BOTTOM_TIE): two nearly level corners swapping places with the lean
## would jump the hover target across the turf and back every frame, a jitter.
func glove_bottom() -> Vector3:
	var box := _glove_mesh.get_aabb()
	box.size.z -= maxf(box.end.z, 0.0) * (1.0 - _hand.sleeve)  # The cuff runs back (+z) from the wrist.
	var corners: Array[Vector3] = []
	var lowest := INF
	for k in 8:
		corners.append(_glove_mesh.global_transform * box.get_endpoint(k))
		lowest = minf(lowest, corners[k].y)
	var low := Vector3.ZERO
	var total := 0.0
	for p: Vector3 in corners:
		var w := exp((lowest - p.y) / BOTTOM_TIE)
		low += p * w
		total += w
	return low / total


## From the glove's anchor for its pose to its lowest point (global), as it stands now.
func glove_drop() -> Vector3:
	return glove_bottom() - _hand.global_transform * (HandModel.ANCHORS[_hand.pose] as Vector3)


## The glove holds part `i` by its top edge on the upper left, knuckles there (GRIP, in the part's
## size: x and z of its reach, y of its height).
func _hold(i: int, delta: float) -> void:
	_glove_to(_part(i).global_transform * _grip(i), delta)


## Where the glove's knuckles sit on part `i` (in the part's space).
func _grip(i: int) -> Vector3:
	return Vector3(GRIP.x * REACH[i], GRIP.y * HEIGHTS[i], GRIP.z * REACH[i])


## Puts the glove's anchor for its pose on `target` (global).
func _glove_to(target: Vector3, delta: float) -> void:
	# HandModel offsets its anchor in its parent's space: undo HandRig's tip on that offset.
	var anchor := HandModel.ANCHORS[_hand.pose] as Vector3
	_hand.move_to(target + _hand.basis * anchor - _hand.global_basis * anchor, delta)


## Part `i` (already recorded) clicks onto the stack: down onto the studs, a small bounce.
func _snap(i: int) -> void:
	var part := _part(i)
	_set_grabbable(i, false)
	part.reparent(_stack)
	var rest := Vector3(0, stack_height(save.rocket_assembled.size() - 1) - PAD_TOP, 0)
	var tween := create_tween()
	tween.tween_property(part, "position", rest + Vector3.UP * 0.25, 0.12)
	tween.tween_property(part, "position", rest, 0.1).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		$Snap.play()
		_puff(Vector3(0, PAD_TOP, 0), 0.5))
	tween.tween_property(part, "scale", Vector3(1.06, 0.92, 1.06), 0.05)
	tween.tween_property(part, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## The launch post comes up out of the ground beside the pad.
func _raise_console() -> void:
	_console.visible = true
	_console.position.y = -1.6
	_puff(_console.position * Vector3(1, 0, 1), 0.7)
	$Rise.play()
	var tween := create_tween()
	tween.tween_property(_console, "position:y", 0.0, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_set_console_live.bind(true))


## Seconds from the press to lift-off (the Voice recording's "lift-off").
func lift_off_time() -> float:
	return COUNT_FROM * countdown_step


## The slip's text with `left` counts to go: the count (and its note), LIFT_OFF_LINE on zero.
static func countdown_line(left: int) -> String:
	if left <= 0:
		return TranslationServer.translate(LIFT_OFF_LINE)
	var line := TranslationServer.translate("T-MINUS %d") % left
	if COUNT_NOTES.has(left):
		line += "\n" + TranslationServer.translate(COUNT_NOTES[left])
	return line


## The red button: counts down from COUNT_FROM (see the class notes), the rocket lifts off on zero
## and flies out of sight, and `launched` is emitted. Only once, and only with all six parts on.
func press() -> void:
	if _launching or not can_launch(save) or save.rocket_launched:
		return
	_launching = true
	_camera = get_viewport().get_camera_3d()
	_set_console_live(false)
	_pressing = PRESS_TIME
	$Press.play()
	_voice.play()
	var cap := create_tween()
	cap.tween_property(_cap, "position:y", -0.04, 0.08)
	cap.tween_property(_cap, "position:y", 0.0, 0.2)
	_count(COUNT_FROM)
	create_tween().tween_callback(_arms.play.bind(&"swing")).set_delay(ARMS_AT)
	var tween := create_tween()
	for left in range(COUNT_FROM - 1, -1, -1):
		tween.tween_interval(countdown_step)
		tween.tween_callback(_count.bind(left))
	tween.tween_property(_stack, "position:y", PAD_TOP + flight_height, flight_time) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(self, "_shake", 0.0, flight_time)
	tween.parallel().tween_property(_rumble, "volume_db", -40.0, flight_time).set_ease(Tween.EASE_IN)
	if _camera != null:  # Held on the pad through the slow first climb, then it looks up after the rocket.
		tween.parallel().tween_property(_camera, "rotation:x", _camera.rotation.x + FOLLOW_TILT, flight_time * 0.75) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(flight_time * 0.15)
	tween.tween_interval(countdown_step)  # The smoke hangs a beat over the empty pad.
	tween.tween_callback(func() -> void:
		_stack.visible = false
		_exhaust.emitting = false
		_smoke.emitting = false
		_rumble.stop()
		_flown = true
		if _camera != null:
			_camera.h_offset = 0.0
			_camera.v_offset = 0.0
		launched.emit())


## One count of the countdown, `left` to go: the slip, the tick, and what happens on that count.
func _count(left: int) -> void:
	_say(countdown_line(left), _console.position + COUNT_SLIP)
	if left > 0:
		$Tick.play()
	if left == COUNT_FROM:
		_smoke.emitting = true
		_shake = 0.006
	if left > 0 and left <= _lamps.size():
		var lamp := _lamps[_lamps.size() - left]
		(lamp.get_surface_override_material(0) as StandardMaterial3D).emission_energy_multiplier = LAMP_LIT
		_shake += 0.008
	if left == IGNITION_AT:
		$Ignite.play()
		_exhaust.emitting = true
		_rumble.volume_db = -30.0
		_rumble.play()
		create_tween().tween_property(_rumble, "volume_db", RUMBLE_DB, IGNITION_AT * countdown_step)
		_shake += 0.02
	if left == 0:
		$LiftOff.play()
		_puff(Vector3(0, PAD_TOP, 0), 3.0)
		_shake = 0.07
		_kick = LIFT_OFF_KICK
		create_tween().tween_property(self, "_kick", 0.0, KICK_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
