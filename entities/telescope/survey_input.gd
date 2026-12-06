class_name SurveyInput
extends Node3D
## THE SURVEY's mouse on the telescope board (Universe's `SurveyInput`, research/chapter4-survey.md §8):
## hovering rings a body (Universe.hover); a click selects it (`selected`, a ring round it, the camera
## stays); a double-click focuses it (Universe.select), and a double-click on empty space or on the
## focused body eases back out (Universe.back_out). Pressing on a body we own (or a grey one our drones
## are still converting: Survey.recallable) and dragging draws a line to the cursor, and releasing on a
## body (or within SNAP px of one) sends drones there (Survey.send: all of them; with Shift held at the
## release, half: Survey.SHARE). The line keeps LINE_PX on screen at any zoom and ends in an arrowhead
## on the target's rim. On SYSTEM a drag from a fleet in
## flight (within SNAP px of it) turns it toward the body it is released on (`redirecting`,
## Survey.redirect), home included. A drag on empty space pans the view (`panning`, Universe.pan_by),
## the wheel zooms it (Universe.zoom_by), on every tier.
## A release on empty space, a right click or Esc (cancel) drops the drag. A refused
## send leaves its reason (`refusal`, Survey.refused) for REFUSAL_TIME s, for the view's slip.
## On a lane tier (GALAXY) the drag shows its route along our lanes (`Route`, Survey.route) instead of
## the straight line, and a target with no route of ours says NO STANDING while the cursor is on it.
## On UNIVERSE a click on a cluster issues a directive (`directive`), a right click on a queued one
## takes it back, and holding the mouse during a beam sweeps it (`sweep`, after SWEEPING REFORMS).
## Once OVERFLOW is stamped, on a lane tier, the tabs of a pressed body of ours get a fourth one,
## OVERFLOW (`StandingTab`): a drag from it onto another body draws the body's route (`routing`,
## Survey.set_standing: once full, the body sends what it hires there); dragged back onto the body itself
## or onto empty space it takes the route off (Survey.clear_standing). The routes show as dim arrows
## (`Standing`, SurveyLanes.arrows) in the drag line's shape. While the body has a route out, a fifth
## handle, CANCEL OVERFLOW (`CancelTab`, `DotCancel`: the arrows struck through), takes it off with a
## click (Survey.clear_standing).
## Every handle label sits on a dark plate (its wide outline) drawn over the board's own labels, and any
## board label (a name, count, RAID line ...) a handle would cover is hidden while the handles are out
## (`_duck_labels`), so the handles read in every view.
## Pressing a body of ours with staff on it puts three share handles round it (`Share100`, `Share50`,
## `Share25`: Survey.SHARES), each a grab icon (`Dot100` ...: a full, half and quarter pie, the standing
## OVERFLOW's looping arrows) on an arc just outside the selection ring with its label beyond it: on the
## right, from a little above the body down past its name (mirrored to the left near the right edge), clear
## of the count above and the name. A drag that starts on a handle's icon or label sends that share
## (`drag_share`). The handles stay out while a drag from the body runs: released on a share handle it
## picks that share (`picked_share`, the handle stays lit) and sends nothing; the next drag from the body
## sends the picked share. A drag from the body with none picked sends all (half with Shift). While a drag
## hovers a body rivals hold, the board
## shows the chance to win it with the drones the release would send (Universe.attack).
## Standing routes that wait on rivals (Survey.route_paused) show greyed (`StandingPaused`).
## TelescopeView hands it the one Survey (`survey`), and plays a sound for each gesture it reports
## (`gestured`).

## A gesture worth a sound (TelescopeView plays the node of that name under its `Sounds`): Select (a
## click on a body), Handle (a press on a handle), Grab (a drag starts), Send (drones sent, a fleet
## turned, a standing route drawn), Refused (a refusal on the slip), Cancel (a drag dropped, a route or a
## queue tag taken off).
signal gestured(what: StringName)

## A press that moves less than this (px) is a click; a release this close (px) snaps to a body.
const CLICK := 8.0
const SNAP := 40.0
## The selection ring's radius in body radii; the drag line's thickness and its arrowhead's length and
## width, in screen pixels (the same at any zoom: pixel_size).
const RING := 1.7
const LINE_PX := 3.0
const TIP_PX := 16.0
const TIP_WIDTH_PX := 13.0
## Seconds a refused send's reason stays on the slip.
const REFUSAL_TIME := 1.5
## The handles' dots sit TAB_OFF px outside the selection ring (at least TAB_ARC px from the body's
## centre, so a speck-sized body still spreads them), at TAB_ANGLES (degrees, screen space: 0 right,
## negative up); a label starts TAB_LABEL px past its dot. A press within TAB_REACH px of a dot, or on
## its label, takes the handle; a label is kept TAB_EDGE px inside the frame (else the arc flips). All of
## them are px at a 1080-high view and grow with it, as the fixed-size labels do (ui_scale).
const TAB_OFF := 18.0
const TAB_ARC := 96.0
const TAB_ANGLES: Array[float] = [-40.0, -15.0, 10.0, 35.0, 60.0]
const TAB_LABEL := 22.0
const TAB_REACH := 16.0
const TAB_EDGE := 16.0
## A hovered handle (no button held, the cursor on its icon or label): the icon eases to HOVER_GROW its
## size over about HOVER_TIME s, icon and label go to full ink (from REST_INK), the label says what a drag
## sends ("50% · 17.4K"; OVERFLOW what it does) and the cursor turns to a pointing hand. Mid-drag only
## the share handles light up, saying what a release there picks.
const HOVER_GROW := 1.25
const HOVER_TIME := 0.1
const REST_INK := Color(0.72, 0.76, 0.74, 0.8)
const ROUTE_HOVER := "OVERFLOW · WHEN FULL, HIRES GO HERE"
## The tab that draws an OVERFLOW route (after the three share tabs, Survey.SHARES), and the one that
## cancels the body's route (only while it has one).
const ROUTE_TAB := 3
const CANCEL_TAB := 4
## How faint (GeometryInstance3D.transparency: 1, gone) a board label a handle would cover goes while the handles
## are out; the px of clearance kept round each handle.
const DUCKED := 1.0
const DUCK_PAD := 4.0
var survey: Survey
## A held mouse is dragging the beam (SWEEPING REFORMS): its release ends the sweep, not a click.
var sweeping := false
var selected: Planet
## The body a live drag sends from (null: no drag).
var dragging: Planet
## The fleet a live drag turns (SYSTEM; null: none).
var redirecting: Survey.Fleet
## The body a live drag from the OVERFLOW tab draws a route from (null: none).
var routing: Planet
## A held mouse that pressed on empty space and moved is panning the view.
var panning := false
## The last refused send's reason (Survey.OUT_OF_SCOPE, Survey.NO_STAFF) while refusal_left > 0.
var refusal := ""
var refusal_left := 0.0
var _pressed := false
var _press_at := Vector2.ZERO
var _press_on: Planet
var _press_fleet: Survey.Fleet
var _cursor := Vector2.ZERO
## The body of ours whose share tabs are out (null: none), the share a press on a tab picked (-1: the
## press was not on a tab), and the share the live drag sends (-1: all, or half with Shift).
var tabs_on: Planet
var _press_share := -1.0
var _press_route := false
var _press_cancel := false
## The board labels hidden under the handles this frame (restored the next).
var _ducked: Array[Label3D] = []
var drag_share := -1.0
## The share a drag released on a share handle picked for body `_picked_on` (-1: none): the next drag
## from that body sends it.
var picked_share := -1.0
var _picked_on: Planet

@onready var _universe: Universe = get_parent()
@onready var _ring: MeshInstance3D = $Selection
@onready var _line: MeshInstance3D = $DragLine
@onready var _tip: MeshInstance3D = $DragTip
@onready var _route: MeshInstance3D = $Route
@onready var _standing: MeshInstance3D = $Standing
@onready var _paused: MeshInstance3D = $StandingPaused
@onready var _pulse: MeshInstance3D = $StandingPulse
@onready var _tabs: Array[Label3D] = [$Share100, $Share50, $Share25, $StandingTab, $CancelTab]
@onready var _dots: Array[Sprite3D] = [$Dot100, $Dot50, $Dot25, $DotRoute, $DotCancel]
## Each handle's resting label (the scene's) and icon size, and how far each icon has grown (1..HOVER_GROW).
@onready var _tab_rest: Array = _tabs.map(func(tab: Label3D) -> String: return tab.text)
@onready var _dot_px: float = _dots[0].pixel_size
var _grow: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.0]
## The handle under the cursor (-1: none).
var hovered_tab := -1


func _process(delta: float) -> void:
	refusal_left = maxf(0.0, refusal_left - delta)
	# THE SURVEY IS COMPLETE: nothing left to target, the ring comes off.
	_ring.visible = selected != null and not (survey != null and survey.save.survey_done)
	if selected != null:
		_ring.global_position = selected.centre()
		_ring.scale = Vector3.ONE * selected.radius() * RING
	_show_standing()
	_show_tabs(delta)
	_universe.attack = attack_preview()
	_line.visible = dragging != null or redirecting != null or routing != null
	_tip.visible = false
	_route.visible = false
	if _line.visible:
		var from := dragging.centre() if dragging != null else routing.centre() if routing != null else fleet_spot(redirecting)
		var target := snap(_cursor)
		if dragging != null and _show_route(target):
			_line.visible = false
			return
		var to := target.centre() if target != null else _on_board(_cursor, from.y)
		if target != null and from.distance_to(to) > target.radius() * 1.2:  # The point rests on its rim.
			to -= (to - from).normalized() * target.radius() * 1.1
		_line.visible = from.distance_to(to) > 0.01
		if _line.visible:
			var shapes := arrow(from, to, pixel_size(_universe.camera, to))
			_line.global_transform = shapes[0]
			_tip.global_transform = shapes[1]
			_tip.visible = true


## Scene units one screen pixel spans at `at` (global) seen through `camera` (perspective, its fov the
## vertical one): sizes given in pixels read the same at any zoom.
static func pixel_size(camera: Camera3D, at: Vector3) -> float:
	var depth := maxf(0.01, -(camera.global_transform.affine_inverse() * at).z)
	var height := maxf(1.0, camera.get_viewport().get_visible_rect().size.y)
	return 2.0 * depth * tan(deg_to_rad(camera.fov) * 0.5) / height


## The drag line from `from` to `to` (global), `px` scene units a pixel: the shaft (a unit box) LINE_PX
## thick up to the arrowhead's base, and the arrowhead (a unit prism, its point up +Y) TIP_PX long and
## TIP_WIDTH_PX wide with its point on `to`. A drag shorter than the arrowhead is all point.
static func arrow(from: Vector3, to: Vector3, px: float) -> Array[Transform3D]:
	var length := from.distance_to(to)
	var look := Basis.looking_at(to - from)
	var tip := minf(TIP_PX * px, length)
	var base := to + (from - to) * tip / length
	var shaft := Transform3D(look * Basis.from_scale(Vector3(LINE_PX * px, LINE_PX * px, maxf(length - tip, 0.001))),
			(from + base) / 2.0)
	var head := Transform3D(look * Basis(Vector3.RIGHT, -PI / 2.0) * Basis.from_scale(Vector3(TIP_WIDTH_PX * px, tip, LINE_PX * px)),
			(base + to) / 2.0)
	return [shaft, head]


## Re-hovers every frame (TelescopeView), not only on mouse motion: bodies orbit and the camera eases
## under a still mouse, and motion over a control on top of the board never reaches here. `over_board`
## false (the mouse on a control, or off the view) clears the hover and so the slip. A drag keeps its own.
func refresh(over_board: bool) -> void:
	if dragging != null or redirecting != null or routing != null:
		return
	_universe.hover(_universe.pick(get_viewport().get_mouse_position()) if over_board else null)


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		var was := _cursor
		_move(motion.position)
		if sweeping:
			survey.sweep(true, sweep_direction(motion.position))
		elif panning:
			_universe.pan_by(_on_board(was, 0.0) - _on_board(motion.position, 0.0))
		elif _pressed and dragging == null and redirecting == null and not _owns(_press_on) \
				and motion.position.distance_to(_press_at) > CLICK:
			sweeping = sweep(true)  # Only a held mouse that moves sweeps: a short press stays a click.
			panning = not sweeping and _press_on == null and not lesson_holds()
		return
	var button := event as InputEventMouseButton
	if button == null:
		return
	if button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if not lesson_holds():
			_universe.zoom_by(-1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		get_viewport().set_input_as_handled()
		return
	if button.button_index == MOUSE_BUTTON_RIGHT:
		if button.pressed and (cancel() or unqueue(snap(button.position))):
			get_viewport().set_input_as_handled()
		return
	if button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed and button.double_click:
		_pressed = false
		double_click(_universe.pick(button.position))
	elif button.pressed:
		_pressed = true
		_press_at = button.position
		var tab := tab_at(button.position)
		_press_share = Survey.SHARES[tab] if tab >= 0 and tab < ROUTE_TAB else -1.0
		_press_route = tab == ROUTE_TAB
		_press_cancel = tab == CANCEL_TAB
		_press_on = tabs_on if tab >= 0 else _universe.pick(button.position)
		if tab >= 0:
			gestured.emit(&"Handle")
		tabs_on = _press_on if _has_staff(_press_on) else null
		if tabs_on != _picked_on:  # Another body: its own handles, nothing picked yet.
			picked_share = -1.0
			_picked_on = tabs_on
		_press_fleet = fleet_near(button.position) if _press_on == null else null
		_cursor = button.position
	elif sweeping:
		sweep(false)
		sweeping = false
		_pressed = false
	elif panning:
		panning = false
		_pressed = false
	else:
		_release(button.position, button.shift_pressed)
	get_viewport().set_input_as_handled()


func _move(screen: Vector2) -> void:
	_cursor = screen
	if _pressed and not _press_cancel and dragging == null and redirecting == null and routing == null \
			and screen.distance_to(_press_at) >= CLICK:
		if _press_route and _routes_from(_press_on):
			routing = _press_on
		elif _owns(_press_on):
			dragging = _press_on
			drag_share = _press_share if _press_share > 0.0 else picked_share if _press_on == _picked_on else -1.0
		elif _press_fleet != null:
			redirecting = _press_fleet
		if dragging != null or redirecting != null or routing != null:
			gestured.emit(&"Grab")
	_universe.hover(snap(screen) if dragging != null or redirecting != null or routing != null else _universe.pick(screen))


## A double-click on body `hit` focuses it; on empty space (null) or on the body already focused it
## eases back out (out of the focus, else back to the unpanned home).
func double_click(hit: Planet) -> void:
	if hit == null or hit == _universe.focus:
		_universe.back_out()
	elif not lesson_holds():
		_universe.select(hit)


## The first open's lesson (Survey.teaching) keeps the view close on Earth and the Moon: a wheel notch, a
## pan or a focus is refused (true; Survey.MOON_FIRST on the slip, under the lesson hint) until the Moon is
## ours. Orders away from the Moon are the survey's to refuse (Survey.lesson_allows).
func lesson_holds() -> bool:
	if survey == null or not survey.teaching():
		return false
	refusal = Survey.MOON_FIRST
	refusal_left = REFUSAL_TIME
	return true


## The fleet in flight whose speck is within SNAP px of screen point `screen` (the nearest), or null.
## SYSTEM only: only there a fleet can be turned (Survey.redirect).
func fleet_near(screen: Vector2) -> Survey.Fleet:
	if survey == null or survey.tier != 0:
		return null
	var best: Survey.Fleet
	var best_d := SNAP
	for f in survey.fleets:
		var at := fleet_spot(f)
		if _universe.camera.is_position_behind(at):
			continue
		var d := _universe.camera.unproject_position(at).distance_to(screen)
		if d <= best_d:
			best = f
			best_d = d
	return best


## Where fleet `f`'s speck is drawn now (global).
func fleet_spot(f: Survey.Fleet) -> Vector3:
	var speck := Universe.fleet_speck(survey, f)
	return _universe.to_global(SurveyFleets.spot(speck.from, speck.to, speck.t))


## A release at `screen`: a drag sends (all its drones; `half`, Shift held: Survey.SHARE), a redirect
## turns, a press that never moved selects.
func _release(screen: Vector2, half := false) -> void:
	_press_route = false
	if _press_cancel:  # A click on CANCEL OVERFLOW: the body's route comes off, the handles stay.
		_press_cancel = false
		if _press_on != null and _press_on.index >= 0 and survey.clear_standing(_press_on.index):
			gestured.emit(&"Cancel")
	elif routing != null:
		standing_release(screen)
		tabs_on = null
	elif redirecting != null:
		var target := snap(screen)
		if target != null and target.index >= 0:
			if survey.redirect(redirecting, target.index):
				gestured.emit(&"Send")
			elif survey.refused != "":
				_refuse()
		redirecting = null
	elif dragging != null and drag_picks(screen) >= 0:  # Dropped on a share handle: that share is picked.
		picked_share = Survey.SHARES[drag_picks(screen)]
		_picked_on = dragging
		dragging = null
		drag_share = -1.0
		gestured.emit(&"Handle")
		_lesson_done()
	elif dragging != null:
		var target := snap(screen)
		if target != null and survey != null:
			if survey.send(dragging.index, target.index, share_of_drag(half)):
				gestured.emit(&"Send")
				var hint := TelescopeView.HINT_SEND
				if Survey.stamped(survey.save, Survey.CARD_REPLICATION) and not survey.save.tooltips_seen.has(hint):
					survey.save.tooltips_seen.append(hint)
				_lesson_done()
			elif survey.refused != "":
				_refuse()
		dragging = null
		drag_share = -1.0
		tabs_on = null
	elif _pressed:
		selected = _press_on
		directive(_press_on)
		if _press_on != null:
			gestured.emit(&"Select")
	_pressed = false


## The share handle (an index into Survey.SHARES) a live drag from the body released at `screen` lands on,
## or -1 (the OVERFLOW handles and a drag from a handle pick nothing).
func drag_picks(screen: Vector2) -> int:
	if dragging == null or dragging != tabs_on:
		return -1
	var tab := tab_at(screen)
	return tab if tab >= 0 and tab < ROUTE_TAB else -1


## The first GALAXY drag that sends or picks a share ends the handles lesson (TelescopeView.HINT_HANDLES).
func _lesson_done() -> void:
	if survey != null and survey.tier == 1 and not survey.save.tooltips_seen.has(TelescopeView.HINT_HANDLES):
		survey.save.tooltips_seen.append(TelescopeView.HINT_HANDLES)


## A refused order: its reason (survey.refused) goes on the slip for REFUSAL_TIME s, with a sound.
func _refuse() -> void:
	refusal = survey.refused
	refusal_left = REFUSAL_TIME
	gestured.emit(&"Refused")


## Drops a live drag (a standing route's too): false if there was none.
func cancel() -> bool:
	_pressed = false
	panning = false
	_press_route = false
	_press_cancel = false
	if dragging == null and redirecting == null and routing == null:
		return false
	dragging = null
	drag_share = -1.0
	tabs_on = null
	redirecting = null
	routing = null
	gestured.emit(&"Cancel")
	return true


## The release of a drag from the OVERFLOW tab at `screen`: draws the body's route onto
## the body it lands on (Survey.set_standing; a refusal goes on the slip), or takes it off back on the
## body itself or over empty space.
func standing_release(screen: Vector2) -> void:
	var from := routing
	routing = null
	if not _routes_from(from):
		return
	var target := snap(screen)
	if target == null or target.index < 0:
		if survey.clear_standing(from.index):
			gestured.emit(&"Cancel")
	elif survey.set_standing(from.index, target.index):
		gestured.emit(&"Send")
	elif survey.refused != "":
		_refuse()


## Whether `planet` can draw an OVERFLOW route (its OVERFLOW tab): OVERFLOW stamped, a lane
## tier, a body of ours.
func _routes_from(planet: Planet) -> bool:
	return planet != null and survey != null and survey.started() and survey.tier > 0 and planet.index >= 0 \
			and survey.owner[planet.index] == Survey.OURS and Survey.stamped(survey.save, Survey.CARD_ORDERS)


## The standing routes as dim arrows, body rim to body rim (rebuilt each frame: owners and routes change);
## a route waiting on rivals (Survey.route_paused) greyed in `StandingPaused`.
func _show_standing() -> void:
	_standing.visible = false
	_paused.visible = false
	_pulse.visible = false
	if survey == null or not survey.started() or survey.tier == 0 or survey.save.survey_done:
		return
	var board := _universe.board(survey.tier)
	var ends := PackedVector3Array()
	var waiting := PackedVector3Array()
	var firing := PackedVector3Array()
	var px := 0.0
	for i in mini(survey.standing.size(), board.size()):
		var j := survey.standing[i]
		if j < 0 or j >= board.size() or survey.owner[i] != Survey.OURS:
			continue
		var a := to_local(board[i].centre())
		var b := to_local(board[j].centre())
		var along := (b - a).normalized()
		if px == 0.0:
			px = pixel_size(_universe.camera, board[i].centre())
		var rims := [a + along * board[i].radius() * 1.1, b - along * board[j].radius() * 1.1]
		if survey.route_paused(i):
			waiting.append_array(rims)
		elif pulsing(survey, i):
			firing.append_array(rims)
		else:
			ends.append_array(rims)
	if not firing.is_empty():
		_pulse.mesh = SurveyLanes.arrows(firing, LINE_PX * px, TIP_PX * px, TIP_WIDTH_PX * px)
		_pulse.visible = _pulse.mesh != null
	if not ends.is_empty():
		_standing.mesh = SurveyLanes.arrows(ends, LINE_PX * px, TIP_PX * px, TIP_WIDTH_PX * px)
		_standing.visible = _standing.mesh != null
	if not waiting.is_empty():
		_paused.mesh = SurveyLanes.arrows(waiting, LINE_PX * px, TIP_PX * px, TIP_WIDTH_PX * px)
		_paused.visible = _paused.mesh != null


## An OVERFLOW route lights up in our ink for PULSE s each time it sends (Survey.standing_fired), so the
## hires leaving a full body are seen going.
const PULSE := 0.6


static func pulsing(of: Survey, i: int) -> bool:
	return of.time - float(of.standing_fired.get(i, Survey.NEVER)) < PULSE


func pulse_shown() -> bool:
	return _pulse.visible


## Whether `planet` is a body of ours with a whole drone on it (its share tabs come out on a press).
func _has_staff(planet: Planet) -> bool:
	return _owns(planet) and survey.owner[planet.index] == Survey.OURS and survey.drones[planet.index] >= 1.0


## The share the live drag sends at its release: its tab's, else all (half with Shift, `half`).
func share_of_drag(half: bool) -> float:
	if drag_share > 0.0:
		return drag_share
	return Survey.SHARE if half else Survey.HAND


## How much bigger than at a 1080-high view the board's fixed-size labels (and so the handles) are.
func ui_scale() -> float:
	return maxf(1.0, _universe.camera.get_viewport().get_visible_rect().size.y) / 1080.0


## The handles' arc round `planet` mirrors to the left when a label on the right-hand arc would
## run past the right edge of the frame.
func tabs_flipped(planet: Planet) -> bool:
	var right := _universe.camera.get_viewport().get_visible_rect().size.x - TAB_EDGE
	for k in _tabs.size():
		if label_spot(planet, k, false).x + tab_width(k) > right:
			return true
	return false


## Where handle `k`'s grab dot stands on screen round `planet` (`flipped`: on the mirrored arc).
func tab_spot(planet: Planet, k: int, flipped := false) -> Vector2:
	var camera := _universe.camera
	var ring := planet.radius() * RING / pixel_size(camera, planet.centre())
	var angle := deg_to_rad(180.0 - TAB_ANGLES[k] if flipped else TAB_ANGLES[k])
	return camera.unproject_position(planet.centre()) + Vector2.from_angle(angle) * maxf(ring + TAB_OFF * ui_scale(), TAB_ARC * ui_scale())


## Where handle `k`'s label starts (it runs outward from there: right, or left on the mirrored arc).
func label_spot(planet: Planet, k: int, flipped := false) -> Vector2:
	return tab_spot(planet, k, flipped) + Vector2((-TAB_LABEL if flipped else TAB_LABEL) * ui_scale(), 0.0)


## The handle under screen point `screen` (an index into Survey.SHARES, or ROUTE_TAB), or -1: its dot,
## or anywhere along its label.
func tab_at(screen: Vector2) -> int:
	if not _tabs_shown():
		return -1
	var flipped := tabs_flipped(tabs_on)
	for k in _tabs.size():
		if not _handle_shown(k):
			continue
		if tab_spot(tabs_on, k, flipped).distance_to(screen) <= TAB_REACH * ui_scale():
			return k
		var at := screen - label_spot(tabs_on, k, flipped)
		var along := -at.x if flipped else at.x
		if absf(at.y) <= TAB_REACH * 0.8 * ui_scale() and along >= 0.0 and along <= tab_width(k):
			return k
	return -1


## Tab `k`'s text width on screen (px): a fixed-size label is the same size at any distance.
func tab_width(k: int) -> float:
	var tab := _tabs[k]
	var font := tab.font if tab.font != null else ThemeDB.fallback_font
	var camera := _universe.camera
	var height := maxf(1.0, camera.get_viewport().get_visible_rect().size.y)
	var to_screen := tab.pixel_size * height / (2.0 * tan(deg_to_rad(camera.fov) * 0.5))
	return font.get_string_size(tab.tr(tab.text), HORIZONTAL_ALIGNMENT_LEFT, -1, tab.font_size).x * to_screen


## Whether handle `k` is out round tabs_on (the handles shown): the shares always, OVERFLOW where a
## route can be drawn, CANCEL OVERFLOW only while the body has one.
func _handle_shown(k: int) -> bool:
	if k == ROUTE_TAB:
		return _routes_from(tabs_on)
	if k == CANCEL_TAB:
		return _routes_from(tabs_on) and tabs_on.index < survey.standing.size() and survey.standing[tabs_on.index] >= 0
	return true


## The handles are out round tabs_on: pressed, and they stay while a drag from it runs (to pick a share).
func _tabs_shown() -> bool:
	return (dragging == null or dragging == tabs_on) and routing == null and _has_staff(tabs_on) \
			and not _universe.camera.is_position_behind(tabs_on.centre())


## Puts the handles round the body they are out for: each icon on the arc, its label outward from it; the
## one under the cursor (no button held, or a share handle mid-drag) grows, goes to full ink and says what
## a drag sends; the picked share stays lit.
func _show_tabs(delta := 0.0) -> void:
	var on := _tabs_shown()
	var over := tab_at(_cursor) if on and not _pressed else drag_picks(_cursor) if on else -1
	hovered_tab = over
	var lens := get_viewport().get_parent() as Control  # The telescope's lens: its cursor is the one shown.
	if lens != null:
		lens.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if over >= 0 else Control.CURSOR_ARROW
	var flipped := tabs_flipped(tabs_on) if on else false
	var camera := _universe.camera
	var depth := -(camera.global_transform.affine_inverse() * tabs_on.centre()).z if on else 0.0
	if on:  # EMPLOYEE OF THE MONTH's tag would sit under the handles (Universe.sync shows it again next frame).
		(_universe.get_node(^"DroneTag") as Node3D).visible = false
	for k in _tabs.size():
		var shown := on and _handle_shown(k)
		_tabs[k].visible = shown
		_dots[k].visible = shown
		if not shown:
			continue
		_dots[k].global_position = camera.project_position(tab_spot(tabs_on, k, flipped), depth)
		_tabs[k].global_position = camera.project_position(label_spot(tabs_on, k, flipped), depth)
		_tabs[k].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if flipped else HORIZONTAL_ALIGNMENT_LEFT
		var lit := k == over or (k < ROUTE_TAB and tabs_on == _picked_on and Survey.SHARES[k] == picked_share)
		_tabs[k].text = hover_text(k) if lit else _tab_rest[k]
		_tabs[k].modulate = Color.WHITE if lit else REST_INK
		_dots[k].modulate = Color.WHITE if lit else REST_INK
		_grow[k] = move_toward(_grow[k], HOVER_GROW if lit else 1.0, (HOVER_GROW - 1.0) * delta / HOVER_TIME)
		_dots[k].pixel_size = _dot_px * _grow[k]
	_duck_labels(on, flipped)


## The screen boxes (px) the shown handles take round tabs_on: each icon and its label, padded by DUCK_PAD.
func handle_rects(flipped: bool) -> Array[Rect2]:
	var boxes: Array[Rect2] = []
	var reach := TAB_REACH * ui_scale()
	for k in _tabs.size():
		if not _tabs[k].visible:
			continue
		boxes.append(Rect2(tab_spot(tabs_on, k, flipped) - Vector2.ONE * reach, Vector2.ONE * reach * 2.0).grow(DUCK_PAD))
		var start := label_spot(tabs_on, k, flipped)
		var width := tab_width(k)
		boxes.append(Rect2(start - Vector2(width if flipped else 0.0, reach), Vector2(width, reach * 2.0)).grow(DUCK_PAD))
	return boxes


## Hides (DUCKED) every board label (names, counts, tags, RAID lines ...) a shown handle would cover, and
## brings back the ones hidden last frame (the board itself sets what each says and whether it shows).
func _duck_labels(on: bool, flipped: bool) -> void:
	for label in _ducked:
		if is_instance_valid(label):
			label.transparency = 0.0
	_ducked.clear()
	if not on or survey == null:
		return
	var boxes := handle_rects(flipped)
	var camera := _universe.camera
	for planet in _universe.board(survey.tier):
		for label in planet.labels():
			if not label.is_visible_in_tree() or camera.is_position_behind(label.global_position):
				continue
			var box := Universe.label_rect(camera, label)
			if boxes.any(func(b: Rect2) -> bool: return b.intersects(box)):
				label.transparency = DUCKED
				_ducked.append(label)


## The board labels hidden under the handles right now.
func ducked_labels() -> Array[Label3D]:
	return _ducked


## What a drag from handle `k` would send, for its hovered label: the share and the drones ("50% · 17.4K"),
## or what OVERFLOW does.
func hover_text(k: int) -> String:
	if k == CANCEL_TAB:
		return _tab_rest[k]
	if k == ROUTE_TAB:
		return tr(ROUTE_HOVER)
	return "%s · %s" % [_tab_rest[k], Num.big(survey.send_count(tabs_on.index, Survey.SHARES[k]))]


## How far handle `k`'s icon has grown (1 at rest, HOVER_GROW hovered).
func tab_grow(k: int) -> float:
	return _grow[k]


## The fight a live drag would start: [target index, drones the release sends] while it hovers a body
## rivals hold; [-1, 0.0] for none (Universe.attack).
func attack_preview() -> Array:
	if dragging == null or survey == null or not survey.started() or dragging.index < 0:
		return [-1, 0.0]
	var target := snap(_cursor)
	if target == null or target.index < 0 or survey.owner[target.index] != Survey.UNAFFILIATED:
		return [-1, 0.0]
	return [target.index, survey.send_count(dragging.index, share_of_drag(Input.is_key_pressed(KEY_SHIFT)))]


## The body a release at `screen` lands on: the one under it, else the nearest board body whose
## centre is within SNAP px; null on empty space.
func snap(screen: Vector2) -> Planet:
	var hit := _universe.pick(screen)
	if hit != null:
		return hit
	var camera := _universe.camera
	var best: Planet
	var best_d := SNAP
	for planet in _universe.board(survey.tier if survey != null else 0):
		if not planet.is_visible_in_tree() or camera.is_position_behind(planet.centre()):
			continue
		var d := camera.unproject_position(planet.centre()).distance_to(screen)
		if d <= best_d:
			best = planet
			best_d = d
	return best


## On a lane tier, draws the drag's route to `target` along our lanes (true), or puts NO STANDING on
## the slip when there is none. False off the lane tiers, or with no target: the straight line shows.
func _show_route(target: Planet) -> bool:
	if target == null or survey == null or survey.tier == 0 or target.index < 0 or target == dragging:
		return false
	var hops := survey.route(dragging.index, target.index)
	var points := PackedVector3Array()
	var pairs: Array[Vector2i] = []
	var board := _universe.board(survey.tier)
	for k in hops.size():
		points.append(to_local(board[hops[k]].centre()))
		if k > 0:
			pairs.append(Vector2i(k - 1, k))
	_route.mesh = SurveyLanes.ribbons(points, pairs, LINE_PX * pixel_size(_universe.camera, dragging.centre()))  # Rebuilt each frame: owners change mid-drag.
	if _route.mesh == null:
		refusal = Survey.NO_STANDING
		refusal_left = REFUSAL_TIME
		return false
	_route.visible = true
	return true


## UNIVERSE: a click on a cluster that is not ours issues a directive to it (Survey.queue_directive puts
## it in the station's queue, the tags 1-3 show the order). A refusal (NOT ELIGIBLE, QUEUE FULL) goes
## on the slip like a refused send. False if nothing was queued.
func directive(planet: Planet) -> bool:
	if planet == null or survey == null or survey.tier != 2 or not survey.started() or planet.index <= 0 \
			or survey.owner[planet.index] == Survey.OURS:
		return false
	if survey.queue_directive(planet.index):
		return true
	if survey.refused != "":
		_refuse()
	return false


## UNIVERSE: a right click on a cluster takes its queue tag off, if it has one (Survey.unqueue).
func unqueue(planet: Planet) -> bool:
	if planet == null or survey == null or survey.tier != 2 or not planet.index in survey.station_queue:
		return false
	survey.unqueue(planet.index)
	gestured.emit(&"Cancel")
	return true


## SWEEPING REFORMS: holding the mouse down during a beam and moving it over CLICK px (a shorter press
## is a click: a directive, the beam runs on) drags it (Survey.sweep(true)) toward the
## side of the barrel the cursor is on (`sweep_direction`); letting go ends the sweep (false). True
## while a hold has a sweep going.
func sweep(hold: bool) -> bool:
	if survey == null or survey.tier != 2:
		return false
	if hold and not (Survey.stamped(survey.save, Survey.CARD_SWEEP) and survey.station_firing):
		return false
	survey.sweep(hold, sweep_direction(_cursor))
	return hold


## Which way a sweep drags with the cursor at `screen`: +1 when the cursor's heading from the HEAD
## OFFICE lies at a larger yaw than the barrel's (Survey.station_yaw), else -1.
func sweep_direction(screen: Vector2) -> float:
	var at := _on_board(screen, _universe.station.global_position.y) - _universe.station.global_position
	return 1.0 if angle_difference(survey.station_yaw, Universe.heading_to(at)) >= 0.0 else -1.0


## Whether a drag from `planet` sends: ours, or grey with our drones still on it (Survey.recallable).
func _owns(planet: Planet) -> bool:
	return planet != null and survey != null and survey.started() and planet.index >= 0 \
			and (survey.owner[planet.index] == Survey.OURS or survey.recallable(planet.index))


## Where screen point `screen` meets the board plane at height `y` (Universe space = world here).
func _on_board(screen: Vector2, y: float) -> Vector3:
	var camera := _universe.camera
	var hit: Variant = Plane(Vector3.UP, y).intersects_ray(camera.project_ray_origin(screen),
			camera.project_ray_normal(screen))
	return hit if hit != null else camera.project_position(screen, 30.0)
