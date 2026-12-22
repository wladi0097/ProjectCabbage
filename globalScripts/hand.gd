extends Node
## The player's hand: finds the Interactable under the mouse, grabs it on press, lets go on
## release, and drives the 3D hand that replaces the OS cursor (pointing, open over
## something to take, closed on what it holds). Over UI, while a menu in the "blocks_hand" group is
## open, or while the window is unfocused, the OS cursor comes back and the hand lets go of the mouse.
## A hovered Interactable with a `tooltip` gets a small paper slip beside it saying what it does:
## at once the first time that text is hovered (save.tooltips_seen), after TOOLTIP_DELAY from then on.

const MODEL := preload("res://entities/hand/hand_model.tscn")
## The tooltip slip's face: the theme's Oswald with OswaldSuperscripts first among its fallbacks (powers of ten).
const TIP_FONT := preload("res://assets/fonts/tip_font.tres")
const RAY_LENGTH := 20.0
const PLAY_AREA_LAYER := 2
## The empty hand floats here, above the cabbages on the mat.
const HOVER_HEIGHT := 1.05
## The empty hand's fingertip stops here, just short of the window wall's inner face (z -0.80).
const WALL_Z := -0.76
## How far the hidden mouse may run ahead of a held object: a little slack plus the lag it has
## at its speed (about 1 / Cabbage.follow), so a free drag feels heavy but a held object
## pinned against a wall keeps the mouse with it.
const LEAD_SLACK := 0.08
const LEAD_PER_SPEED := 0.07
## Fingertip height over a hovered button (m, low..high) and the tapping speed (rad/s);
## pressed, the tip sinks this far into it.
const TAP_LIFT := Vector2(0.005, 0.03)
const TAP_SPEED := 9.0
const PRESS_LIFT := -0.006
## The fingertip touches a button this far toward the player from the hovered spot, so the
## glove trails off below it on screen instead of covering it.
const TIP_BACK := 0.04
## A held button keeps the hidden mouse within this of where it was pressed (m), so letting go
## leaves the cursor on the button (the stamp) instead of wherever the mouse drifted meanwhile.
const PRESS_SLACK := 0.01
## Seconds of hovering before a tooltip already seen comes up, its slip's width and its offset
## from the mouse (px).
const TOOLTIP_DELAY := 0.5
const TOOLTIP_WIDTH := 360.0
const TOOLTIP_OFFSET := Vector2(34, -20)
const TOOLTIP_PAPER := Color(0.72, 0.73, 0.69)
const TOOLTIP_INK := Color(0.13, 0.15, 0.14)
## A tooltip coming up fades in over TOOLTIP_FADE s while rising TOOLTIP_RISE px into place.
const TOOLTIP_FADE := 0.12
const TOOLTIP_RISE := 4.0

var hovered: Interactable
var held: Interactable
## A scene's own glove stands in for the cursor (the war sheet's, the rocket site's): any node in the
## STAND_IN group that is on screen (on_screen) keeps the OS cursor hidden even where this hand is not
## shown (while the window has focus). The scene shows its glove only while it has the mouse.
const STAND_IN := &"stands_in_for_hand"
var stand_in: bool:
	get:
		return get_tree().get_nodes_in_group(STAND_IN).any(on_screen)
## The ending (entities/ending/) has the mouse: nothing is hovered or grabbed, the 3D hand is gone,
## and the cursor is left to the cabbage gun's crosshair.
var locked := false
## The OS cursor while locked: shown (the gun's crosshair), or hidden (the gun turned on the player).
var locked_cursor := Input.MOUSE_MODE_VISIBLE

var _model: HandModel
## Where the mouse ray last hit the hovered thing; frozen while it is held.
var _point := Vector3.ZERO
## Where the hand is on a fixed handle (the handle's own space): under the mouse while hovered, kept while held.
var _on_handle := Vector3.ZERO
## The tooltip slip, the text it is waiting to show (or shows), and the hover left before it does.
var _tip_slip := PanelContainer.new()
var _tip_label := Label.new()
var _tip := ""
var _tip_wait := 0.0
## How far below its place the slip still is while it comes up, and that fade's tween.
var _tip_rise := 0.0
var _tip_fade: Tween
## Tooltip text a view that blocks the hand lends it (show_tip), and the frame it was last lent on.
var _lent_tip := ""
var _lent_frame := -2
## What a view that picks for itself (the map table: its sheets and buttons have no bodies) lends the
## hand (lend): the thing the mouse is on (null: nothing) and the point there, and the frame it was
## last lent on. While lent, the hand hovers, presses and poses for it as for its own pick.
var _lent: Interactable
var _lent_at := Vector3.ZERO
var _lent_hover_frame := -2
## The glove's size the lending view asks for (its camera nearer the paper: smaller).
var _lent_size := 1.0
## What is held was grabbed for such a view (grab(what, false)): the view keeps the mouse, the hand
## does not rein it in.
var _held_lent := false
## The process frame of the window's latest mouse event (tree_under_mouse).
var _mouse_frame := -1


func _ready() -> void:
	_model = MODEL.instantiate()
	_model.fidgets = true
	add_child(_model)
	get_window().window_input.connect(_on_window_input)
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var paper := StyleBoxFlat.new()
	paper.bg_color = TOOLTIP_PAPER
	paper.border_color = TOOLTIP_INK.lightened(0.3)
	paper.set_border_width_all(1)
	paper.set_content_margin_all(10)
	paper.shadow_color = Color(0, 0, 0, 0.35)
	paper.shadow_offset = Vector2(4, 4)
	_tip_slip.add_theme_stylebox_override(&"panel", paper)
	_tip_slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_slip.visible = false
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.custom_minimum_size.x = TOOLTIP_WIDTH
	_tip_label.add_theme_color_override(&"font_color", TOOLTIP_INK)
	_tip_label.add_theme_font_size_override(&"font_size", 17)
	_tip_label.add_theme_font_override(&"font", TIP_FONT)  # The theme's face, plus raised digits (×10¹⁹).
	_tip_slip.add_child(_tip_label)
	layer.add_child(_tip_slip)


func _physics_process(_delta: float) -> void:
	if locked:
		if held != null:
			_release()
		_set_hovered(null)
		return
	if held != null and (not is_instance_valid(held) or not held.enabled
			or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		_release()
	if held == null:
		# Over a GUI control (the projector overlay) nothing behind it is hovered or caught.
		if lending():
			_set_hovered(_lent if is_instance_valid(_lent) else null)
		else:
			_set_hovered(null if get_viewport().gui_get_hovered_control() != null else _pick())
		if hovered != null and hovered.catchable and hovered.grabbable() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			grab(hovered)


func _process(delta: float) -> void:
	if locked:
		_model.visible = false
		_show_tooltip("", delta)
		if Input.mouse_mode != locked_cursor:
			Input.mouse_mode = locked_cursor
		return
	var tree := tree_under_mouse()
	var in_game := shows_hand(get_window().has_focus() and get_viewport().get_camera_3d() != null \
			and get_viewport().gui_get_hovered_control() == null and not get_tree().get_nodes_in_group(&"blocks_hand").any(func(n: Node) -> bool:
				return n is CanvasItem and (n as CanvasItem).is_visible_in_tree()), tree)
	if tree != null:
		# Its shapes (pointing on a node, drag while panning) also from a tree in a SubViewport (TV, depot).
		DisplayServer.cursor_set_shape(int(tree.mouse_default_cursor_shape) as DisplayServer.CursorShape)
	_model.visible = in_game
	var own := hovered.tooltip if in_game and held == null and is_instance_valid(hovered) else ""
	# A boss report up takes the mouse (its paper or veil): no slip then, lent or own. Docked over the
	# survey it does not, and the board's slips stay.
	_show_tooltip("" if BossReport.blocks_mouse else (_lent_tip if lent_tip_live() else own), delta)
	var mode := Input.MOUSE_MODE_HIDDEN if in_game or (stand_in and get_window().has_focus() and tree == null) else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode
	var lent := lending()
	_model.size = _lent_size if lent else 1.0  # Also while hidden: the next view must not find it lent.
	if not in_game:
		return
	_model.heading = heading_of(get_viewport().get_camera_3d().global_basis)
	if lent and not (held != null and held.pressable):
		_point = _lent_at  # A held button keeps the spot it was pressed on.
	var touching := held if is_instance_valid(held) else hovered
	var pressing := is_instance_valid(touching) and touching.pressable
	# Paper is only pinched once held: hovered, the hand stays with the mouse. A pinched handle (the
	# projector's pull tab: carried and reach) is already pinched while hovered.
	var carrying := is_instance_valid(touching) and touching.carried and (held != null or touching.reach)
	var reaching := is_instance_valid(touching) and touching.reach
	_model.pose = pose_now()
	if pressing:
		# Only the fingertip goes onto a button, tapping while it hovers, so the hand doesn't cover it.
		var lift := tap_lift(Time.get_ticks_msec() / 1000.0, held != null)
		if held != null and not _held_lent:
			var mouse := point_on_height(_point.y)
			_warp_to(mouse, rein(_point, mouse, PRESS_SLACK))
		# A lent spot is where the mouse is (a box on a paper, a cap): the tip goes right onto it.
		var back := 0.0 if lent or _held_lent else TIP_BACK
		_model.move_to(_point + Basis(Vector3.UP, _model.heading) * Vector3(0.0, lift, back) * _model.size, delta)
	elif (held != null or reaching) and (lent or _held_lent):
		_model.move_to(_point + Vector3.UP * touching.grip_height, delta)  # On the lent point.
	elif on_fixed_handle(touching, carrying):
		var thing := touching.get_parent() as Node3D
		_model.move_to(handle_spot(thing, point_on_height(_point.y), held != null), delta)
	elif held != null or reaching:
		# On what it holds (held paper by its pinched corner) or on a hovered handle (half closed).
		# A held physics body lags the mouse, so the mouse is reined in to it; elsewhere it stays put.
		var thing := touching.get_parent() as Node3D
		if thing is RigidBody3D:
			var mouse := point_on_height(thing.global_position.y)
			var lead := LEAD_SLACK + (thing as RigidBody3D).linear_velocity.length() * LEAD_PER_SPEED
			_warp_to(mouse, rein(thing.global_position, mouse, lead))
		var offset := touching.carry_offset if carrying else Vector3.UP * touching.grip_height
		_model.move_to(thing.global_position + offset, delta)
	else:
		var mouse := point_on_height(HOVER_HEIGHT)
		# The window wall stands only behind the desk's mat, not at a lent view (the map table).
		var stopped := mouse if lent else Vector3(mouse.x, mouse.y, maxf(mouse.z, WALL_Z))
		_warp_to(mouse, stopped)
		_model.move_to(stopped, delta)


## The glove's pose for what it holds or hovers. A display that only explains itself
## (Interactable.info_only: a counter, a gauge, the slate's price) leaves it pointing.
func pose_now() -> HandModel.Pose:
	var touching := held if is_instance_valid(held) else hovered
	var real := is_instance_valid(touching)
	var reaching := real and touching.reach
	return HandModel.pose_for(held != null, is_instance_valid(hovered) and not hovered.info_only(), real and touching.pressable,
			real and touching.carried and (held != null or reaching), reaching)


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT or not button.pressed:
		return
	if hovered != null and held == null and hovered.grabbable():
		grab(hovered)
		get_viewport().set_input_as_handled()


## Whether the 3D hand is the cursor: the 3D view has the mouse (`in_view`) and no upgrade tree is under
## it (`tree`): over a tree the system cursor shows, wherever the tree is (projector, TV, telescope, depot).
static func shows_hand(in_view: bool, tree: UpgradeTree) -> bool:
	return in_view and tree == null


## The upgrade tree the mouse is on (it heard the window's latest mouse event), or null.
func tree_under_mouse() -> UpgradeTree:
	for tree: UpgradeTree in get_tree().get_nodes_in_group(&"upgrade_trees"):
		if tree.has_mouse(_mouse_frame):
			return tree
	return null


func _on_window_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse_frame = Engine.get_process_frames()


## Whether `node` is drawn: shown in its tree and, inside a SubViewport (the telescope's lens), the
## viewport's container shown too, all the way up.
static func on_screen(node: Node) -> bool:
	while node != null:
		if (node is Node3D and not (node as Node3D).is_visible_in_tree()) \
				or (node is CanvasItem and not (node as CanvasItem).is_visible_in_tree()):
			return false
		node = node.get_viewport().get_parent()
	return true


## The camera's turn about up from the desk camera's (radians): the way "up the screen" points on the
## desk, so the glove reaches up the screen at any table (the map table's camera looks along +x).
static func heading_of(camera: Basis) -> float:
	var up_screen := camera.y - camera.z  # Its look and its up: one of them lies along the desk.
	return atan2(-up_screen.x, -up_screen.z)


## A view that picks for itself lends the hand `what` the mouse is on (null: nothing) at `at`, the glove
## `size` big; called
## every frame it has the mouse (no call: the hand picks for itself again).
func lend(what: Interactable, at: Vector3, size := 1.0) -> void:
	_lent = what
	_lent_at = at
	_lent_size = size
	_lent_hover_frame = Engine.get_process_frames()


## Whether a view lent the hand what it is on this frame or the last.
func lending() -> bool:
	return Engine.get_process_frames() - _lent_hover_frame <= 1


## Takes hold of `what` (pressed, held): `own` false for a view that keeps the mouse itself (lend).
func grab(what: Interactable, own := true) -> void:
	held = what
	_held_lent = not own
	held.grabbed.emit()


## The seconds of hovering before tooltip text is shown: none if it has never been `seen`.
static func tooltip_delay(seen: bool) -> float:
	return TOOLTIP_DELAY if seen else 0.0


## A view that blocks the hand (the telescope's own 3D world) shows `text` in the tooltip slip, with
## the usual delay; called every frame it hovers something ("" or no call: the hand's own tooltip again).
func show_tip(text: String) -> void:
	_lent_tip = text
	_lent_frame = Engine.get_process_frames()


## Whether a view lent tooltip text this frame or the last (process order between them varies).
func lent_tip_live() -> bool:
	return Engine.get_process_frames() - _lent_frame <= 1


## Shows tooltip `text` beside the mouse once it has waited its tooltip_delay ("" hides it).
func _show_tooltip(text: String, delta: float) -> void:
	var save := SaveManager.save
	if text != _tip and text != "" and _tip_slip.visible:
		# The slip already up, its text changed (a count ticking on a hovered body): rewritten in place,
		# never hidden and faded in again, so it does not flicker.
		_tip = text
		_tip_label.text = tr(_tip)
		_tip_slip.reset_size()
	elif text != _tip:
		_tip = text
		_tip_wait = tooltip_delay(save.tooltips_seen.has(text))
		_tip_slip.visible = false
	if _tip == "":
		return
	_tip_wait -= delta
	if _tip_wait > 0.0:
		return
	if not _tip_slip.visible:
		_tip_label.text = tr(_tip)
		_tip_slip.reset_size()
		_tip_slip.visible = true
		_tip_slip.modulate.a = 0.0
		_tip_rise = TOOLTIP_RISE
		if _tip_fade != null:
			_tip_fade.kill()
		_tip_fade = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tip_fade.tween_property(_tip_slip, "modulate:a", 1.0, TOOLTIP_FADE)
		_tip_fade.tween_property(self, "_tip_rise", 0.0, TOOLTIP_FADE)
		if not save.tooltips_seen.has(_tip):
			save.tooltips_seen.append(_tip)
	var view := get_viewport().get_visible_rect().size
	var at := get_viewport().get_mouse_position() + TOOLTIP_OFFSET + Vector2(0, _tip_rise)
	if at.x + _tip_slip.size.x > view.x:
		at.x -= _tip_slip.size.x + TOOLTIP_OFFSET.x * 2.0  # No room right of the mouse: left of it.
	_tip_slip.position = at.clamp(Vector2.ZERO, view - _tip_slip.size)


## Where the mouse ray crosses the horizontal plane at `height`.
func point_on_height(height: float) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var mouse := get_viewport().get_mouse_position()
	var hit: Variant = Plane(Vector3.UP, height).intersects_ray(
			camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	return hit if hit != null else Vector3(0.0, height, 0.0)


## Whether the hand rides fixed handle `touching` (handle_spot): only a reach handle (phone, lever) not
## `carrying` and not a moving body. Anything else held (ledger, spike, telescope) keeps the hand on
## its grip, never on a spot taken on another handle.
static func on_fixed_handle(touching: Variant, carrying: bool) -> bool:
	# Untyped on purpose: a handle freed this frame still comes in and must read as "not one".
	return is_instance_valid(touching) and touching is Interactable and (touching as Interactable).reach \
			and not carrying and not (touching as Interactable).get_parent() is RigidBody3D


## Where the hand goes on fixed handle `thing` (the phone, a lever; not a body that moves by itself):
## hovered, `mouse` (where the mouse's ray meets the handle), so the hand stays under the mouse like the
## map table's buttons instead of jumping onto the handle's centre; `holding`, the spot it took hold
## of, riding with the handle as it swings.
func handle_spot(thing: Node3D, mouse: Vector3, holding: bool) -> Vector3:
	if not holding:
		_on_handle = thing.global_transform.affine_inverse() * mouse
	return thing.global_transform * _on_handle


## How high the fingertip floats over a button: tapping between TAP_LIFT.x and .y while
## hovering, pressed in (below the surface) while held.
static func tap_lift(time: float, pressed: bool) -> float:
	return PRESS_LIFT if pressed else lerpf(TAP_LIFT.x, TAP_LIFT.y, 0.5 + 0.5 * cos(time * TAP_SPEED))


## `point` pulled back to within `limit` of `anchor` on the horizontal plane.
static func rein(anchor: Vector3, point: Vector3, limit: float) -> Vector3:
	var lead := Vector3(point.x - anchor.x, 0.0, point.z - anchor.z)
	return point if lead.length() <= limit else Vector3(anchor.x, point.y, anchor.z) + lead.normalized() * limit


## The OS cursor is hidden, so when the hand cannot follow, the mouse is moved back to the hand
## instead of running on: no dead travel when coming back from a wall.
func _warp_to(mouse: Vector3, allowed: Vector3) -> void:
	if not mouse.is_equal_approx(allowed):
		get_viewport().warp_mouse(get_viewport().get_camera_3d().unproject_position(allowed))


func _release() -> void:
	var letting_go := held
	held = null
	_held_lent = false
	if is_instance_valid(letting_go):
		letting_go.released.emit()


func _pick() -> Interactable:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return null
	var mouse := get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(mouse)
	var query := PhysicsRayQueryParameters3D.create(from,
			from + camera.project_ray_normal(mouse) * RAY_LENGTH, ~(PLAY_AREA_LAYER | Convertible.LAYER))
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	_point = hit.get("position", _point)
	return Interactable.of(hit.get("collider"))


func _set_hovered(next: Interactable) -> void:
	if next == hovered:
		return
	if is_instance_valid(hovered):
		hovered.unhovered.emit()
	hovered = next
	if next != null:
		next.hovered.emit()
