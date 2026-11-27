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
## Under EXTENDED SURVEY's home every globe is drawn at least this big (scene units) and named.
const EXTENDED_MIN_RADIUS := 0.8
## Drone 1's trail: how long its streak is behind the speck (scene units).
const TRAIL := 4.0

@onready var fleets: SurveyFleets = $Fleets
@onready var _drone_tag: Label3D = $DroneTag
@onready var _drone_trail: MeshInstance3D = $DroneTrail
@onready var _base_home := camera.transform
var _boards := {}
## The (tier, extended) the home was last set for: the home moves only when it changes.
var _home_key := Vector2i(-1, -1)


## Moves the camera's home: the ease in _process glides there (never tween the camera itself).
func set_home(t: Transform3D) -> void:
	_home = t


## The camera's home for board `tier`, with EXTENDED SURVEY stamped or not. (GALAXY and UNIVERSE: their
## homes come with the tier turn in slice 2; until then the base home.)
func home_for(tier: int, extended: bool) -> Transform3D:
	return EXTENDED_HOME if tier == 0 and extended else _base_home


## The `Tiers` child for tier 0 SYSTEM / 1 GALAXY / 2 UNIVERSE.
func tier_node(tier: int) -> Node3D:
	return $Tiers.get_child(tier) as Node3D


## The tier's board bodies (index >= 0), in index order: element i is the Survey's node i. Found once
## per tier, then cached (the bodies are authored, they never change).
func board(tier: int) -> Array[Planet]:
	if _boards.has(tier):
		return _boards[tier]
	var out: Array[Planet] = []
	for node in tier_node(tier).find_children("*", "", true, false):
		var planet := node as Planet
		if planet != null and planet.index >= 0:
			out.append(planet)
	out.sort_custom(func(a: Planet, b: Planet) -> bool: return a.index < b.index)
	_boards[tier] = out
	return out


## Draws `survey` on the board: the current tier's Planets take their angles and states, the fleets in
## flight their specks, Drone 1 its tag and trail. The home moves only when the tier or EXTENDED SURVEY
## changes (snapped there on the first sync: a load), and the wide home names and enlarges the bodies.
func sync(survey: Survey) -> void:
	var save := survey.save
	var key := Vector2i(survey.tier, int(Survey.stamped(save, "extended_survey")))
	if key != _home_key:
		var first := _home_key.x < 0
		_home_key = key
		set_home(home_for(key.x, key.y == 1))
		if first and focus == null:
			camera.transform = _home
		var wide := key.y == 1 and key.x == 0
		for planet in board(key.x):
			planet.show_min_radius(EXTENDED_MIN_RADIUS if wide else 0.0)
			planet.show_name(wide)
	var tagged := SurveyTree.level(save, "employee_month") > 0
	_drone_trail.visible = false
	if not survey.started():
		fleets.show_fleets([])
		_drone_tag.visible = false
		return
	for planet in board(survey.tier):
		planet.set_angle(survey.angle(planet.index))
		planet.show_state(survey.owner[planet.index], survey.progress(planet.index))
	var shown: Array[SurveyFleets.Speck] = []
	var drone_1 := Vector3.INF
	for f in survey.fleets:
		var t := inverse_lerp(f.sent, f.arrive, survey.time) if f.arrive > f.sent else 1.0
		var speck := SurveyFleets.Speck.new(f.start_at, survey.position(f.target), t, f.count)
		shown.append(speck)
		if f.drone_1:
			drone_1 = SurveyFleets.spot(speck.from, speck.to, speck.t)
			if tagged:
				_trail(speck)
	fleets.show_fleets(shown)
	# EMPLOYEE OF THE MONTH: Drone 1 wears its name tag, in flight or where it waits.
	if drone_1 == Vector3.INF and survey.drone_1 >= 0:
		drone_1 = to_local(board(survey.tier)[survey.drone_1].centre())
	_drone_tag.visible = tagged and drone_1 != Vector3.INF
	if _drone_tag.visible:
		_drone_tag.position = drone_1


## Drone 1's brighter streak: TRAIL units back along its arc, fading out behind it.
func _trail(speck: SurveyFleets.Speck) -> void:
	var length := speck.from.distance_to(speck.to)
	if length <= 0.0 or speck.t <= 0.0:
		return
	var head := SurveyFleets.spot(speck.from, speck.to, speck.t)
	var tail := SurveyFleets.spot(speck.from, speck.to, maxf(0.0, speck.t - TRAIL / length))
	if head.distance_to(tail) < 0.01:
		return
	_drone_trail.visible = true
	_drone_trail.transform = Transform3D(Basis.looking_at(head - tail) * Basis.from_scale(Vector3(1.0, 1.0, head.distance_to(tail))),
			(head + tail) / 2.0)
