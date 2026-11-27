class_name Universe
extends Node3D
## What the telescope shows after the launch (TelescopeView): the solar system, cold and clinical, its
## bodies (Planet) on slow orbits round a pale sun. Hovering a body rings it and names it (the view
## shows the name in the Hand's tooltip slip); `select` focuses it and the camera eases toward it;
## back_out (Esc) eases back. The mouse goes through `SurveyInput` (click selects, double-click
## focuses, drag sends drones). `focused` is the hook for what exploring a body will do.

signal focused(planet: Planet)

const RAY_LENGTH := 400.0
## The camera eases toward its target at this rate (1/s), and stops FOCUS_DISTANCE body radii off it.
const FOCUS_EASE := 2.5
const FOCUS_DISTANCE := 5.0

var hovered: Planet
var focus: Planet

@onready var camera: Camera3D = $Camera
@onready var _home := camera.transform


func _process(delta: float) -> void:
	camera.transform = camera.transform.interpolate_with(view_of(focus), 1.0 - exp(-FOCUS_EASE * delta))


## The camera's place (in this node's space) when `planet` is focused: FOCUS_DISTANCE radii off it on
## the side of the camera's home; the home view itself for null.
func view_of(planet: Planet) -> Transform3D:
	if planet == null:
		return _home
	var at := to_local(planet.centre())
	var from := at + (_home.origin - at).normalized() * planet.size * FOCUS_DISTANCE
	return Transform3D(Basis.looking_at(at - from), from)


## The body under screen point `screen` of this view, or null.
func pick(screen: Vector2) -> Planet:
	var from := camera.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(screen) * RAY_LENGTH)
	var collider := get_world_3d().direct_space_state.intersect_ray(query).get("collider") as Node
	return collider.owner as Planet if collider != null else null


func select(planet: Planet) -> void:
	if planet == focus:
		return
	focus = planet
	focused.emit(planet)


## Eases back out of a focused body: false if none was focused.
func back_out() -> bool:
	if focus == null:
		return false
	select(null)
	return true


func hover(planet: Planet) -> void:
	if planet == hovered:
		return
	if hovered != null:
		hovered.highlight(false)
	hovered = planet
	if planet != null:
		planet.highlight(true)


# --- THE SURVEY (owned by the survey builders) ---
## EXTENDED SURVEY's home: the same pitch as the home view, pulled back to frame out to Pluto (aimed at
## 0, 0, 21).
const EXTENDED_HOME := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0.7071, -0.7071), Vector3(0, 0.7071, 0.7071)),
		Vector3(0, 43.35, 64.35))


## Moves the camera's home: the ease in _process glides there (never tween the camera itself).
func set_home(t: Transform3D) -> void:
	_home = t


## The `Tiers` child for tier 0 SYSTEM / 1 GALAXY / 2 UNIVERSE.
func tier_node(tier: int) -> Node3D:
	return $Tiers.get_child(tier) as Node3D


## The tier's board bodies (index >= 0), in index order: element i is the Survey's node i.
func board(tier: int) -> Array[Planet]:
	var out: Array[Planet] = []
	for node in tier_node(tier).find_children("*", "", true, false):
		var planet := node as Planet
		if planet != null and planet.index >= 0:
			out.append(planet)
	out.sort_custom(func(a: Planet, b: Planet) -> bool: return a.index < b.index)
	return out

@onready var fleets: SurveyFleets = $Fleets
@onready var _drone_tag: Label3D = $DroneTag
@onready var _base_home := camera.transform
var _boards := {}
var _synced := false


## Draws `survey` on the board: the current tier's Planets take their angles and states, the fleets in
## flight their specks, EXTENDED SURVEY its wider home (snapped on the first sync: a load).
func sync(survey: Survey) -> void:
	var save := survey.save
	set_home(EXTENDED_HOME if Survey.stamped(save, "extended_survey") else _base_home)
	if not _synced:
		_synced = true
		if focus == null:
			camera.transform = _home
	if not survey.started():
		fleets.show_fleets([])
		_drone_tag.visible = false
		return
	if not _boards.has(survey.tier):
		_boards[survey.tier] = board(survey.tier)
	for planet: Planet in _boards[survey.tier]:
		planet.set_angle(survey.angle(planet.index))
		planet.show_state(survey.owner[planet.index], survey.progress(planet.index))
	var shown: Array[Dictionary] = []
	var drone_1 := Vector2.INF
	for f in survey.fleets:
		var to := survey.position(f.target)
		var t := inverse_lerp(f.sent, f.arrive, survey.time) if f.arrive > f.sent else 1.0
		shown.append({from = f.start_at, to = to, t = t, count = f.count})
		if drone_1 == Vector2.INF and f.source == 0:
			drone_1 = f.start_at.lerp(to, clampf(t, 0.0, 1.0))
	fleets.show_fleets(shown)
	# EMPLOYEE OF THE MONTH: Drone 1 (the first fleet out of Earth, else Earth) wears its name tag.
	_drone_tag.visible = SurveyTree.level(save, "employee_month") > 0
	if _drone_tag.visible:
		var at := survey.position(0) if drone_1 == Vector2.INF else drone_1
		_drone_tag.position = Vector3(at.x, 3.2, at.y)
