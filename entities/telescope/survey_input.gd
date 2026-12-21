class_name SurveyInput
extends Node3D
## THE SURVEY's mouse on the telescope board (Universe's `SurveyInput`, research/chapter4-survey.md §8):
## hovering rings a body (Universe.hover; a click on a body does nothing by itself, and there is no
## double-click: user 2026-12-20). Pressing on a body we own (or a grey one our drones
## are still converting: Survey.recallable) and dragging draws a line to the cursor, and releasing on a
## body (or within SNAP px of one) sends drones there (Survey.send: the slider's share, below). The line keeps LINE_PX on screen at any zoom and ends in an arrowhead
## on the target's rim. On SYSTEM a drag from a fleet in
## flight (within SNAP px of it) turns it toward the body it is released on (`redirecting`,
## Survey.redirect), home included. A drag on empty space pans the view (`panning`, Universe.pan_by),
## the wheel zooms it (Universe.zoom_by), on every tier.
## A release on empty space, a right click or Esc (cancel) drops the drag. A refused
## send leaves its reason (`refusal`, Survey.refused) for REFUSAL_TIME s, for the view's slip.
## On a lane tier (GALAXY) the drag shows its route along our lanes (`Route`, Survey.route) instead of
## the straight line, and a target with no route of ours says NO STANDING while the cursor is on it.
## On UNIVERSE a click on a cluster issues a directive (`directive`), a right click on a queued one
## takes it back. A click on a body of ours is never a directive.
## Once OVERFLOW is stamped, on a lane tier, the survey's OVERFLOW toggle (TelescopeView's `OverflowMode`,
## `overflow_on`) turns every drag from a body of ours into a route drag (`routing`, Survey.set_standing:
## once full, the body sends what it hires there; free): the line is drawn in the routes' ink (`OverflowLine`,
## `OverflowTip`) and says OVERFLOW at the cursor (cursor_text, TelescopeView's `CursorPill`) instead of a price.
## Dragged back onto the body itself or onto empty space it takes the route off (Survey.clear_standing),
## and so does a click on the drawn route itself (route_at; lit while hovered).
## The routes show as dim arrows (`Standing`, SurveyLanes.arrows) in the drag line's shape.
## A drag from a body of ours sends the share of its interns the survey's slider sets
## (save.survey_send_share, TelescopeView's `SendShare`; never less than one). While a drag
## hovers a body rivals hold, the board
## shows the chance to win it with the drones the release would send (Universe.attack).
## Standing routes that wait on rivals (Survey.route_paused) show greyed (`StandingPaused`).
## TelescopeView hands it the one Survey (`survey`), and plays a sound for each gesture it reports
## (`gestured`).

## A gesture worth a sound (TelescopeView plays the node of that name under its `Sounds`): Grab (a drag
## starts), Send (drones sent, a fleet turned), Route (a standing route drawn), Refused (a refusal on the
## slip), Cancel (a drag dropped, a route or a queue tag taken off), Zoom (a wheel notch that moved the view),
## Calm (a click on a works council).
signal gestured(what: StringName)

## A press that moves less than this (px) is a click; a release this close (px) snaps to a body.
const CLICK := 8.0
const SNAP := 40.0
## The drag line's thickness and its arrowhead's length and width, in screen pixels (the same at any
## zoom: pixel_size).
const LINE_PX := 3.0
const TIP_PX := 16.0
const TIP_WIDTH_PX := 13.0
## Seconds a refused send's reason stays on the slip.
const REFUSAL_TIME := 1.5
var survey: Survey
## The body a live drag sends from (null: no drag).
var dragging: Planet
## The fleet a live drag turns (SYSTEM; null: none).
var redirecting: Survey.Fleet
## The body a live drag with OVERFLOW on draws a route from (null: none).
var routing: Planet
## The OVERFLOW toggle: drags from our bodies draw routes (TelescopeView sets it).
var overflow_on := false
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

@onready var _universe: Universe = get_parent()
@onready var _line: MeshInstance3D = $DragLine
@onready var _tip: MeshInstance3D = $DragTip
@onready var _route: MeshInstance3D = $Route
@onready var _standing: MeshInstance3D = $Standing
@onready var _paused: MeshInstance3D = $StandingPaused
@onready var _route_line: MeshInstance3D = $OverflowLine
@onready var _route_tip: MeshInstance3D = $OverflowTip
## OVERFLOW's lesson ends on the first route drawn (Survey.overflow_teaching): that body's route
## (`routed`) breathes in our ink for ROUTED_TIME s (`routed_left`), ROUTED_BLINK s a beat (route_light).
const ROUTED_TIME := 3.0
const ROUTED_BLINK := 0.6
var routed := -1
var routed_left := 0.0
## A click within ROUTE_PICK px of a drawn OVERFLOW route's line takes the route off (route_at), toggle on
## or off; the route under the cursor (`hover_route`, -1: none) lights up in our ink to show it.
const ROUTE_PICK := 10.0
var hover_route := -1


func _process(delta: float) -> void:
	refusal_left = maxf(0.0, refusal_left - delta)
	routed_left = maxf(0.0, routed_left - delta)
	_show_standing()
	_universe.attack = attack_preview()
	_line.visible = dragging != null or redirecting != null or routing != null
	_tip.visible = false
	_route.visible = false
	_route_line.visible = false
	_route_tip.visible = false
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
			var line := _route_line if routing != null else _line  # A route drag in the routes' ink.
			var tip := _route_tip if routing != null else _tip
			line.global_transform = shapes[0]
			tip.global_transform = shapes[1]
			line.visible = true
			tip.visible = true
			_line.visible = routing == null


## What the cursor says during a drag (TelescopeView draws it in the cursor pill, `CursorPill`): OVERFLOW
## on a route drag; over a body the drag cannot reach, why (cursor_refusal); on a hand send from GALAXY
## on, what a release on the body under it would cost (Survey.send_price: "$5M", "$5M + ¶100K" into a
## war zone); "". No hover slip shows during a drag: this line is the only word at the cursor.
func cursor_text() -> String:
	if routing != null:
		return tr("OVERFLOW")
	if cursor_refusal() != "":
		return tr(cursor_refusal())
	return Survey.bill_text(cursor_bill()) if not cursor_bill().is_empty() else ""


## A live send's target the drag cannot reach: its reason (Survey.NO_STANDING on the lane tiers,
## OUT_OF_SCOPE on SYSTEM, MOON_FIRST in the first lesson); "" otherwise.
func cursor_refusal() -> String:
	var target := _send_target()
	if target == null or survey.reachable(dragging.index, target.index):
		return ""
	if survey.tier > 0:
		return Survey.NO_STANDING
	return Survey.OUT_OF_SCOPE if survey.lesson_allows(target.index) else Survey.MOON_FIRST


## The bill a release on the body under the cursor would pay ({coins, findings}), {} for none (no
## target, out of reach, or a free send).
func cursor_bill() -> Dictionary:
	var target := _send_target()
	if target == null or not survey.reachable(dragging.index, target.index):
		return {}
	var count := survey.send_count(dragging.index, survey.save.survey_send_share)
	var bill := survey.send_price(target.index, count, dragging.index)
	return bill if bill.coins > 0.0 or bill.findings > 0.0 else {}


## A live send the company cannot pay: what it is short ({coins, findings}, Survey.missing); {} if none.
func cursor_missing() -> Dictionary:
	var bill := cursor_bill()
	return {} if bill.is_empty() or survey.affords(bill) else survey.missing(bill)


## The largest slider share a live unaffordable send could pay (Survey.affordable_share); 0.0 for none.
func cursor_affordable() -> float:
	var target := _send_target()
	return survey.affordable_share(dragging.index, target.index, survey.save.survey_send_share) if target != null else 0.0


## The body a live hand send hovers (its target), or null (TelescopeView's send card stands at it).
func send_target() -> Planet:
	return _send_target()


## A live drag (a send, a turned flight or a route) over empty space: letting go there drops it
## (TelescopeView shows the cancel mark at the cursor).
func drops_here() -> bool:
	var live := dragging != null or redirecting != null or routing != null
	return live and snap(_cursor) == null


## The mouse's shape over the board, so what can be done shows before it is done: a closed hand while
## a drag is live, an open hand over what a drag can pick up (a body of ours, a flight on SYSTEM), a
## pointing hand over what a click acts on (a drawn route, a cluster a directive can go to), else the arrow.
func cursor_shape() -> Control.CursorShape:
	if dragging != null or redirecting != null or routing != null or panning:
		return Control.CURSOR_DRAG
	if survey == null or not survey.started():
		return Control.CURSOR_ARROW
	var under := _universe.hovered
	if under != null and survey.walk_at >= 0.0 and under.index == survey.walk_from:  # A council: click it calm.
		return Control.CURSOR_POINTING_HAND
	if under != null and (_owns(under) or _routes_from(under)):
		return Control.CURSOR_CAN_DROP
	if under == null and fleet_near(_cursor) != null:
		return Control.CURSOR_CAN_DROP
	if hover_route >= 0:
		return Control.CURSOR_POINTING_HAND
	if under != null and survey.tier == 2 and under.index > 0 and survey.eligible(under.index):
		return Control.CURSOR_POINTING_HAND
	return Control.CURSOR_ARROW


func cursor() -> Vector2:
	return _cursor


## The body a live hand send hovers (its target), or null.
func _send_target() -> Planet:
	if dragging == null or survey == null or dragging.index < 0:
		return null
	var target := snap(_cursor)
	return null if target == null or target == dragging or target.index < 0 else target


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
		if panning:
			_universe.pan_by(_on_board(was, 0.0) - _on_board(motion.position, 0.0))
		elif _pressed and dragging == null and redirecting == null and not _owns(_press_on) \
				and motion.position.distance_to(_press_at) > CLICK:
			panning = _press_on == null and not lesson_holds()
		return
	var button := event as InputEventMouseButton
	if button == null:
		return
	if button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if not lesson_holds():
			var was := _universe.zoom
			_universe.zoom_by(-1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
			if _universe.zoom != was:
				gestured.emit(&"Zoom")
		get_viewport().set_input_as_handled()
		return
	if button.button_index == MOUSE_BUTTON_RIGHT:
		if button.pressed and (cancel() or unqueue(snap(button.position))):
			get_viewport().set_input_as_handled()
		return
	if button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_pressed = true
		_press_at = button.position
		var hit := _universe.pick(button.position)
		if hit != null and hit.index != 0 and survey != null and survey.overflow_teaching():
			_pressed = false  # OVERFLOW's lesson: only home answers a click.
			lesson_holds()
			get_viewport().set_input_as_handled()
			return
		_press_on = hit
		_press_fleet = fleet_near(button.position) if _press_on == null else null
		_cursor = button.position
	elif panning:
		panning = false
		_pressed = false
	else:
		_release(button.position)
	get_viewport().set_input_as_handled()


func _move(screen: Vector2) -> void:
	_cursor = screen
	if _pressed and dragging == null and redirecting == null and routing == null \
			and screen.distance_to(_press_at) >= CLICK:
		if overflow_on and _routes_from(_press_on):
			routing = _press_on
		elif _owns(_press_on):
			dragging = _press_on
		elif _press_fleet != null:
			redirecting = _press_fleet
		if dragging != null or redirecting != null or routing != null:
			gestured.emit(&"Grab")
	var live := dragging != null or redirecting != null or routing != null
	var under := snap(screen) if live else _universe.pick(screen)
	_universe.hover(under)
	hover_route = route_at(screen) if not live and under == null else -1


## The first open's lesson (Survey.teaching) keeps the view close on Earth and the Moon, OVERFLOW's
## (Survey.overflow_teaching) close on home: a wheel notch or a pan is refused (true;
## Survey.MOON_FIRST or OVERFLOW_FIRST on the slip, under the lesson hint) until the lesson is done.
## Orders off the lesson are the survey's to refuse (Survey.lesson_allows, send, set_standing).
func lesson_holds() -> bool:
	if survey == null or not (survey.teaching() or survey.overflow_teaching()):
		return false
	refusal = Survey.MOON_FIRST if survey.teaching() else Survey.OVERFLOW_FIRST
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
	return _universe.to_global(SurveyFleets.spot(speck.from, speck.to, speck.t, speck.arc, speck.lift))


## A release at `screen`: a drag sends (the slider's share), a redirect
## turns, a press that never moved on a cluster issues a directive (UNIVERSE), on a route takes it off.
func _release(screen: Vector2) -> void:
	if routing != null:
		standing_release(screen)
	elif redirecting != null:
		var target := snap(screen)
		if target != null and target.index >= 0:
			if survey.redirect(redirecting, target.index):
				gestured.emit(&"Send")
			elif survey.refused != "":
				_refuse()
		redirecting = null
	elif dragging != null:
		var target := snap(screen)
		if target != null and survey != null:
			if survey.send(dragging.index, target.index, survey.save.survey_send_share):
				gestured.emit(&"Send")
			elif survey.refused != "":
				_refuse()
		dragging = null
	elif _pressed and _press_on == null and route_at(screen) >= 0:
		if survey.clear_standing(route_at(screen)):
			gestured.emit(&"Cancel")
		hover_route = -1
	elif _pressed and not calm(_press_on):
		directive(_press_on)
	_pressed = false


## A click on a body where a works council is forming calms it (Survey.calm; a burst off the body, a soft tick, Calm). False if
## there was no council there.
func calm(planet: Planet) -> bool:
	if planet == null or survey == null or not survey.calm(planet.index):
		return false
	planet.calmed()
	gestured.emit(&"Calm")
	return true


## A refused order: its reason (survey.refused) goes on the slip for REFUSAL_TIME s, with a sound.
func _refuse() -> void:
	refusal = survey.refused
	refusal_left = REFUSAL_TIME
	gestured.emit(&"Refused")


## Drops a live drag (a standing route's too): false if there was none.
func cancel() -> bool:
	_pressed = false
	panning = false
	if dragging == null and redirecting == null and routing == null:
		return false
	dragging = null
	redirecting = null
	routing = null
	gestured.emit(&"Cancel")
	return true


## The release of a route drag (OVERFLOW on) at `screen`: draws the body's route onto
## the body it lands on (Survey.set_standing; a refusal goes on the slip), or takes it off back on the
## body itself or over empty space.
func standing_release(screen: Vector2) -> void:
	var from := routing
	routing = null
	if not _routes_from(from):
		return
	var target := snap(screen)
	var first := survey.overflow_teaching()
	if target == null or target.index < 0:
		if survey.clear_standing(from.index):
			gestured.emit(&"Cancel")
	elif survey.set_standing(from.index, target.index):
		gestured.emit(&"Route")
		if target != from and first:
			routed = from.index
			routed_left = ROUTED_TIME
	elif survey.refused != "":
		_refuse()


## Whether a drag from `planet` with OVERFLOW on draws a route: OVERFLOW stamped, a lane
## tier, a body of ours.
func _routes_from(planet: Planet) -> bool:
	return planet != null and survey != null and survey.started() and survey.tier > 0 and planet.index >= 0 \
			and survey.owner[planet.index] == Survey.OURS and Survey.stamped(survey.save, Survey.CARD_ORDERS)


## The standing routes as dim arrows, body rim to body rim (rebuilt each frame: owners and routes change),
## each lit by the survey_route shader (route_light); a route waiting on rivals (Survey.route_paused)
## greyed in `StandingPaused`.
func _show_standing() -> void:
	_standing.visible = false
	_paused.visible = false
	_lit = 0.0
	if survey == null or not survey.started() or survey.tier == 0 or survey.save.survey_done:
		return
	var board := _universe.board(survey.tier)
	var ends := PackedVector3Array()
	var lights := PackedVector2Array()
	var waiting := PackedVector3Array()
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
		else:
			ends.append_array(rims)
			var light := route_light(i)
			lights.append(light)
			_lit = maxf(_lit, light.x)
	if not ends.is_empty():
		_standing.mesh = SurveyLanes.arrows(ends, LINE_PX * px, TIP_PX * px, TIP_WIDTH_PX * px, lights)
		_standing.visible = _standing.mesh != null
	if not waiting.is_empty():
		_paused.mesh = SurveyLanes.arrows(waiting, LINE_PX * px, TIP_PX * px, TIP_WIDTH_PX * px)
		_paused.visible = _paused.mesh != null


## The body whose drawn OVERFLOW route (rim to rim, as _show_standing draws it) passes within ROUTE_PICK
## px of screen point `screen` (the nearest), or -1.
func route_at(screen: Vector2) -> int:
	if survey == null or not survey.started() or survey.tier == 0 or survey.save.survey_done:
		return -1
	var board := _universe.board(survey.tier)
	var camera := _universe.camera
	var best := -1
	var best_d := ROUTE_PICK
	for i in mini(survey.standing.size(), board.size()):
		var j := survey.standing[i]
		if j < 0 or j >= board.size() or j == i or survey.owner[i] != Survey.OURS:
			continue
		var a := board[i].centre()
		var b := board[j].centre()
		var along := (b - a).normalized()
		a += along * board[i].radius() * 1.1
		b -= along * board[j].radius() * 1.1
		if camera.is_position_behind(a) or camera.is_position_behind(b):
			continue
		var d := Geometry2D.get_closest_point_to_segment(screen, camera.unproject_position(a),
				camera.unproject_position(b)).distance_to(screen)
		if d <= best_d:
			best = i
			best_d = d
	return best


## Every active OVERFLOW route streams soft dashes of our ink from source to target, endlessly and at one
## pace, so the hires leaving a full body are seen going. The survey_route shader draws it from TIME alone
## (its `spacing` and `hz` must equal these): FLOW_SPACING shaft widths apart, FLOW_HZ dashes passing a
## point a second. Nothing here restarts on a send or a mesh rebuild, so the loop never hitches.
const FLOW_SPACING := 8.0
const FLOW_HZ := 1.25
## The brightest any route is lit this frame (0..1; route_light's x).
var _lit := 0.0


## How strongly a dash lights the point `along` shaft widths from a route's source at `time` s (0..1):
## the survey_route shader's flow, a pure function of place and clock that repeats every FLOW_SPACING
## widths and every 1 / FLOW_HZ s, smooth across the wrap.
static func flow_ink(along: float, time: float) -> float:
	var phase := fposmod(along / FLOW_SPACING - time * FLOW_HZ, 1.0)
	return pow(0.5 - 0.5 * cos(TAU * phase), 3.0)


## Route `i`'s light for the survey_route shader: x lights the whole arrow (1 while hovered, the lesson's
## route breathing in and out on ROUTED_BLINK beats).
func route_light(i: int) -> Vector2:
	var whole := 1.0 if i == hover_route else 0.0
	if i == routed and routed_left > 0.0:
		whole = maxf(whole, 0.5 - 0.5 * cos(TAU * (ROUTED_TIME - routed_left) / ROUTED_BLINK))
	return Vector2(whole, 0.0)


## Whether a route is lit beyond its dim ink and flow right now (hovered, the lesson's blink).
func pulse_shown() -> bool:
	return _lit > 0.0


## The fight a live drag would start: [target index, drones the release sends] while it hovers a body
## rivals hold; [-1, 0.0] for none (Universe.attack).
func attack_preview() -> Array:
	if dragging == null or survey == null or not survey.started() or dragging.index < 0:
		return [-1, 0.0]
	var target := snap(_cursor)
	if target == null or target.index < 0 or survey.owner[target.index] != Survey.UNAFFILIATED:
		return [-1, 0.0]
	return [target.index, survey.send_count(dragging.index, survey.save.survey_send_share)]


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
