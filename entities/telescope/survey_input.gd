class_name SurveyInput
extends Node3D
## THE SURVEY's mouse on the telescope board (Universe's `SurveyInput`, research/chapter4-survey.md §8):
## hovering rings a body (Universe.hover); a click selects it (`selected`, a ring round it, the camera
## stays); a double-click focuses it (Universe.select), and a double-click on empty space or on the
## focused body eases back out (Universe.back_out). Pressing on a body we own (or a grey one our drones
## are still converting: Survey.recallable) and dragging draws a line to the cursor, and releasing on a
## body (or within SNAP px of one) sends drones there (Survey.send). On SYSTEM a drag from a fleet in
## flight (within SNAP px of it) turns it toward the body it is released on (`redirecting`,
## Survey.redirect), home included. A drag on empty space pans the view (`panning`, Universe.pan_by),
## the wheel zooms it (Universe.zoom_by), on every tier.
## A release on empty space, a right click or Esc (cancel) drops the drag. A refused
## send leaves its reason (`refusal`, Survey.refused) for REFUSAL_TIME s, for the view's slip.
## On a lane tier (GALAXY) the drag shows its route along our lanes (`Route`, Survey.route) instead of
## the straight line, and a target with no route of ours says NO STANDING while the cursor is on it.
## On UNIVERSE a click on a cluster issues a directive (`directive`), a right click on a queued one
## takes it back, and holding the mouse during a beam sweeps it (`sweep`, after SWEEPING REFORMS).
## TelescopeView hands it the one Survey (`survey`).

## A press that moves less than this (px) is a click; a release this close (px) snaps to a body.
const CLICK := 8.0
const SNAP := 40.0
## The selection ring's radius in body radii, and the drag line's thickness (scene units).
const RING := 1.7
const LINE := 0.18
## Seconds a refused send's reason stays on the slip.
const REFUSAL_TIME := 1.5
var survey: Survey
## A held mouse is dragging the beam (SWEEPING REFORMS): its release ends the sweep, not a click.
var sweeping := false
var selected: Planet
## The body a live drag sends from (null: no drag).
var dragging: Planet
## The fleet a live drag turns (SYSTEM; null: none).
var redirecting: Survey.Fleet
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
@onready var _ring: MeshInstance3D = $Selection
@onready var _line: MeshInstance3D = $DragLine
@onready var _route: MeshInstance3D = $Route


func _process(delta: float) -> void:
	refusal_left = maxf(0.0, refusal_left - delta)
	# THE SURVEY IS COMPLETE: nothing left to target, the ring comes off.
	_ring.visible = selected != null and not (survey != null and survey.save.survey_done)
	if selected != null:
		_ring.global_position = selected.centre()
		_ring.scale = Vector3.ONE * selected.radius() * RING
	_line.visible = dragging != null or redirecting != null
	_route.visible = false
	if _line.visible:
		var from := dragging.centre() if dragging != null else fleet_spot(redirecting)
		var target := snap(_cursor)
		if dragging != null and _show_route(target):
			_line.visible = false
			return
		var to := target.centre() if target != null else _on_board(_cursor, from.y)
		if from.distance_to(to) > 0.01:
			_line.global_transform = Transform3D(Basis.looking_at(to - from)
					* Basis.from_scale(Vector3(LINE, LINE, from.distance_to(to))), (from + to) / 2.0)


## Re-hovers every frame (TelescopeView), not only on mouse motion: bodies orbit and the camera eases
## under a still mouse, and motion over a control on top of the board never reaches here. `over_board`
## false (the mouse on a control, or off the view) clears the hover and so the slip. A drag keeps its own.
func refresh(over_board: bool) -> void:
	if dragging != null or redirecting != null:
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
			panning = not sweeping and _press_on == null
		return
	var button := event as InputEventMouseButton
	if button == null:
		return
	if button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_universe.zoom_by(-1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		get_viewport().set_input_as_handled()
		return
	if button.button_index == MOUSE_BUTTON_RIGHT and button.pressed and (cancel() or unqueue(snap(button.position))):
		get_viewport().set_input_as_handled()
	if button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed and button.double_click:
		_pressed = false
		double_click(_universe.pick(button.position))
	elif button.pressed:
		_pressed = true
		_press_at = button.position
		_press_on = _universe.pick(button.position)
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
		_release(button.position)
	get_viewport().set_input_as_handled()


func _move(screen: Vector2) -> void:
	_cursor = screen
	if _pressed and dragging == null and redirecting == null and screen.distance_to(_press_at) >= CLICK:
		if _owns(_press_on):
			dragging = _press_on
		elif _press_fleet != null:
			redirecting = _press_fleet
	_universe.hover(snap(screen) if dragging != null or redirecting != null else _universe.pick(screen))


## A double-click on body `hit` focuses it; on empty space (null) or on the body already focused it
## eases back out (out of the focus, else back to the unpanned home).
func double_click(hit: Planet) -> void:
	if hit == null or hit == _universe.focus:
		_universe.back_out()
	else:
		_universe.select(hit)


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


func _release(screen: Vector2) -> void:
	if redirecting != null:
		var target := snap(screen)
		if target != null and target.index >= 0 and not survey.redirect(redirecting, target.index) \
				and survey.refused != "":
			refusal = survey.refused
			refusal_left = REFUSAL_TIME
		redirecting = null
	elif dragging != null:
		var target := snap(screen)
		if target != null and survey != null:
			var teaching := survey.teaching()
			if survey.send(dragging.index, target.index):
				if teaching and not survey.teaching():  # The lesson's send: the instructions wait for the zoom out.
					BossReport.hold = maxf(BossReport.hold, TelescopeView.LESSON_OUT)
				var hint := TelescopeView.HINT_SEND
				if Survey.stamped(survey.save, Survey.CARD_REPLICATION) and not survey.save.tooltips_seen.has(hint):
					survey.save.tooltips_seen.append(hint)
			elif survey.refused != "":
				refusal = survey.refused
				refusal_left = REFUSAL_TIME
		dragging = null
	elif _pressed:
		selected = _press_on
		directive(_press_on)
	_pressed = false


## Drops a live drag: false if there was none.
func cancel() -> bool:
	_pressed = false
	panning = false
	if dragging == null and redirecting == null:
		return false
	dragging = null
	redirecting = null
	return true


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
	_route.mesh = SurveyLanes.ribbons(points, pairs, LINE)  # Rebuilt each frame: owners change mid-drag.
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
		refusal = survey.refused
		refusal_left = REFUSAL_TIME
	return false


## UNIVERSE: a right click on a cluster takes its queue tag off, if it has one (Survey.unqueue).
func unqueue(planet: Planet) -> bool:
	if planet == null or survey == null or survey.tier != 2 or not planet.index in survey.station_queue:
		return false
	survey.unqueue(planet.index)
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
