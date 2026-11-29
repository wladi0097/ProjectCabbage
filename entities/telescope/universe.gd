class_name Universe
extends Node3D
## What the telescope shows after the launch (TelescopeView): the solar system, cold and clinical, its
## bodies (Planet) on slow orbits round a pale sun. Hovering a body rings it and names it (the view
## shows the name in the Hand's tooltip slip); `select` focuses it and the camera eases toward it;
## back_out (Esc, or a double-click on empty space or the focused body) eases back. A drag on empty
## space pans the home view (`pan`, clamped to the board's bodies: pan_bounds). The mouse goes through
## `SurveyInput` (click selects, double-click focuses, drag sends drones). `focused` is the hook for
## what exploring a body will do.

signal focused(planet: Planet)

const RAY_LENGTH := 400.0
## The camera eases toward its target at this rate (1/s), and stops FOCUS_DISTANCE body radii off it.
const FOCUS_EASE := 2.5
const FOCUS_DISTANCE := 5.0
## The home view pans as far as it takes to bring the board's outermost body (orbits: their whole
## round) to the middle of the screen, plus this margin (scene units), and no further (pan_bounds).
const PAN_MARGIN := 2.0
## The wheel: one notch scales the home view's distance to the board by this, within ZOOM_MIN (closest)
## and ZOOM_MAX (furthest out) of it.
const ZOOM_STEP := 1.15
const ZOOM_MIN := 0.3
const ZOOM_MAX := 1.6
## The first open's lesson (Survey.teaching): the home view sits this far (scene units) off Earth, Moon
## in frame, and a ghost drag runs from Earth to the Moon every LESSON_LOOP s, growing over LESSON_GROW s.
const LESSON_DISTANCE := 11.0
const LESSON_LOOP := 2.4
const LESSON_GROW := 1.4

var hovered: Planet
## The fight a live drag would start (SurveyInput.attack_preview): x the target, y the drones sent.
var attack := Vector2(-1, 0)
var focus: Planet
## The home view's pan on the board plane (this node's space, y always 0).
var pan := Vector3.ZERO
## The home view's distance to the board, × (the wheel: below 1 is closer).
var zoom := 1.0
## Earth while the first open's lesson is on (the home view sits close on it), else null.
var lesson: Planet
var _lesson_t := 0.0

@onready var camera: Camera3D = $Camera
@onready var _home := camera.transform


func _process(delta: float) -> void:
	camera.transform = camera.transform.interpolate_with(view_of(focus), 1.0 - exp(-FOCUS_EASE * delta))
	_lesson_t += delta
	_servo_left -= delta
	_buzz_left -= delta
	loop(_servo, _servo_left > 0.0)
	loop(_beam_buzz, _buzz_left > 0.0)


## The camera's place (in this node's space) when `planet` is focused: FOCUS_DISTANCE radii off it on
## the side of the camera's home; for null the home view (close on Earth during the lesson), zoomed
## and panned.
func view_of(planet: Planet) -> Transform3D:
	if planet == null:
		var home := _home
		if lesson != null:
			home.origin = to_local(lesson.centre()) + _home.basis.z * LESSON_DISTANCE
		return (home if zoom == 1.0 else dollied(home, zoom)).translated(pan)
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


## Eases back out of a focused body, else back to the unpanned, unzoomed home: false if neither was off.
func back_out() -> bool:
	if focus == null:
		if pan == Vector3.ZERO and zoom == 1.0:
			return false
		pan = Vector3.ZERO
		zoom = 1.0
		return true
	select(null)
	return true


## Pans the home view by `delta` on the board plane (a drag on empty space), clamped to pan_bounds; a
## focused body is let go first. The camera moves with the pan at once, so the board follows the mouse.
func pan_by(delta: Vector3) -> void:
	select(null)
	var to := clamp_pan(pan + delta, pan_bounds(maxi(_home_key.x, 0)))
	camera.position += to - pan
	pan = to


## How far the home view may pan off its aim on board `tier` (x, z on the board plane): from the aim to
## the board's bodies on each side, so every one of them can be brought to the middle of the screen, at
## any zoom (the wheel dollies toward the same aim). SYSTEM's bodies orbit: their whole round counts.
func pan_bounds(tier: int) -> Rect2:
	var aim := dollied(_home, 0.0).origin
	var box := Rect2(Vector2(aim.x, aim.z), Vector2.ZERO)
	for planet in board(tier):
		var at := to_local(planet.centre())
		var reach := planet.radius() + PAN_MARGIN
		if tier == 0:  # The round about the Sun (the origin), moons riding their planet's.
			reach += Vector2(at.x, at.z).length()
			box = box.expand(Vector2(reach, reach)).expand(-Vector2(reach, reach))
		else:
			box = box.expand(Vector2(at.x, at.z) + Vector2(reach, reach)).expand(Vector2(at.x, at.z) - Vector2(reach, reach))
	box.position -= Vector2(aim.x, aim.z)
	return box


## The wheel (SurveyInput): `notches` toward the board (negative) or away from it, ZOOM_STEP each, held
## within ZOOM_MIN..ZOOM_MAX of the home's distance; a focused body is let go first. The camera eases there.
func zoom_by(notches: int) -> void:
	select(null)
	zoom = clamp_zoom(zoom * pow(ZOOM_STEP, notches))


static func clamp_zoom(factor: float) -> float:
	return clampf(factor, ZOOM_MIN, ZOOM_MAX)


## `offset` flattened onto the board plane and held within `bounds` (x, z).
static func clamp_pan(offset: Vector3, bounds: Rect2) -> Vector3:
	return Vector3(clampf(offset.x, bounds.position.x, bounds.end.x), 0.0, clampf(offset.z, bounds.position.y, bounds.end.y))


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
## GALAXY's home: the same pitch, aimed at ORION SPUR in the middle of the board (three rings of nodes
## round it, CENTRAL FILING at the far, core-side edge), the HEAD OFFICE's scaffold moored off the
## board in the lower-left foreground.
const GALAXY_HOME := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0.7071, -0.7071), Vector3(0, 0.7071, 0.7071)),
		Vector3(0, 52, 82))
## UNIVERSE's home: the same pitch, 1.4 times closer than a full frame of the board would sit, aimed
## 14 units in front of LOCAL GROUP so the near and far holdings share the frame and the far ones stay
## clear of the slip (the HEAD OFFICE on LOCAL GROUP sits a little above the middle).
const UNIVERSE_HOME := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0.7071, -0.7071), Vector3(0, 0.7071, 0.7071)),
		Vector3(0, 47.479, 61.479))
## The HEAD OFFICE section cards, in build order: each one stamped adds its layer to the scaffold.
const STATION_CARDS: Array[String] = ["station_heart", "station_leaves", "station_stalk"]
## Under EXTENDED SURVEY's home every globe is drawn at least this big (scene units) and named.
const EXTENDED_MIN_RADIUS := 0.8
## GALAXY names every body once the wheel has zoomed in this far (galaxy_named).
const GALAXY_NAMES_ZOOM := 0.75
## Drone 1's trail: how long its streak is behind the speck (scene units).
const TRAIL := 4.0
## The tier turn: the camera's home backs off this many times further from the board, and the stars
## per tier (telescope_stars.gdshader): how thick the grain is and how bright.
const TURN_DOLLY := 20.0
const STAR_DENSITY: Array[float] = [1.0, 2.4, 4.0]
const STAR_BRIGHTNESS: Array[float] = [1.0, 0.7, 0.5]

@onready var fleets: SurveyFleets = $Fleets
@onready var _drone_tag: Label3D = $DroneTag
@onready var _drone_trail: MeshInstance3D = $DroneTrail
@onready var _lesson_line: MeshInstance3D = $Lesson/Line
@onready var _lesson_tip: MeshInstance3D = $Lesson/Tip
@onready var pickets: SurveyFleets = $Pickets
@onready var head_office: HeadOffice = $Tiers/Galaxy/HeadOffice
## The commissioned HEAD OFFICE on LOCAL GROUP (UNIVERSE); GALAXY's scaffold stays behind on its board.
@onready var station: HeadOffice = $Tiers/Universe/HeadOffice
@onready var _queue_tags: Array[Label3D] = [$Tiers/Universe/QueueTag1, $Tiers/Universe/QueueTag2,
		$Tiers/Universe/QueueTag3]
@onready var _reveal: AudioStreamPlayer = $Tiers/Universe/Sounds/Reveal
@onready var _reveal_hum: AudioStreamPlayer = $Tiers/Universe/Sounds/RevealHum
@onready var _charge_sound: AudioStreamPlayer = $Tiers/Universe/Sounds/Charge
@onready var _impact: AudioStreamPlayer = $Tiers/Universe/Sounds/Impact
@onready var _impact_grab: AudioStreamPlayer = $Tiers/Universe/Sounds/ImpactGrab
@onready var _ratchet: AudioStreamPlayer = $Tiers/Universe/Sounds/Ratchet
@onready var _servo: AudioStreamPlayer = $Tiers/Universe/Sounds/Servo
@onready var _beam_buzz: AudioStreamPlayer = $Tiers/Universe/Sounds/BeamBuzz
@onready var _base_home := camera.transform
@onready var _stars: ShaderMaterial = camera.environment.sky.sky_material
var _boards := {}
## The (tier, extended) the home was last set for: the home moves only when it changes.
var _home_key := Vector2i(-1, -1)
## A tier turn is dollying out (dolly_out .. end_turn): the old tier stays shown, the home stays back.
var _turning := false


## Moves the camera's home: the ease in _process glides there (never tween the camera itself).
func set_home(t: Transform3D) -> void:
	_home = t
	pan = Vector3.ZERO
	zoom = 1.0


## The camera's home for board `tier`, with EXTENDED SURVEY stamped or not (SYSTEM only).
func home_for(tier: int, extended := false) -> Transform3D:
	if tier > 1:
		return UNIVERSE_HOME
	if tier > 0:
		return GALAXY_HOME
	return EXTENDED_HOME if extended else _base_home


## `home` backed off `factor` (TURN_DOLLY) times further from the board point it looks at, the pitch
## unchanged (below 1: closer, the wheel's zoom).
static func dollied(home: Transform3D, factor := TURN_DOLLY) -> Transform3D:
	var ahead := -home.basis.z
	var aim := home.origin + ahead * (-home.origin.y / ahead.y)
	return Transform3D(home.basis, aim + (home.origin - aim) * factor)


## The tier turn starts (TelescopeView, with the view open): the camera backs off ×20 and the old board
## shrinks to a dot; sync leaves the tiers and the home alone until end_turn.
func dolly_out() -> void:
	back_out()
	_turning = true
	set_home(dollied(_home))
	if _home_key.x >= 0:
		for planet in board(_home_key.x):  # The shrinking board's name tags would pile into one blot.
			planet.show_name(false)


## The tier turn ends behind the shut iris: the next sync shows the new tier and snaps to its home.
func end_turn() -> void:
	_turning = false
	_home_key = Vector2i(-1, -1)


func turning() -> bool:
	return _turning


## Shows only tier `tier`'s board; the others are hidden and out of physics (nothing hidden is picked).
func show_tier(tier: int) -> void:
	for t in $Tiers.get_child_count():
		var node := tier_node(t)
		node.visible = t == tier
		node.process_mode = Node.PROCESS_MODE_INHERIT if t == tier else Node.PROCESS_MODE_DISABLED
	_stars.set_shader_parameter(&"density", STAR_DENSITY[tier])
	_stars.set_shader_parameter(&"brightness", STAR_BRIGHTNESS[tier])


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


## Draws `survey` on the board: the current tier's Planets take their angles and states (the body where a
## works council forms wears the rust warning ring), the fleets in flight their specks, the pickets theirs
## (muted rust-red, a dark core: never our green), fights play out at their bodies (_show_fights), Drone 1 its tag and trail, the HEAD OFFICE scaffold one layer per section card stamped. The
## home moves only when the tier or EXTENDED SURVEY changes (snapped there on the first sync: a load), and
## the wide home names and enlarges the bodies. While a tier turn dollies out, the old board stands still.
func sync(survey: Survey) -> void:
	var save := survey.save
	var key := Vector2i(survey.tier, int(Survey.stamped(save, "extended_survey")))
	var teaching := survey.teaching() and not _turning
	lesson = board(0)[0] if teaching else null
	_lesson_line.visible = false
	_lesson_tip.visible = false
	var snap := false
	if key != _home_key and not _turning:
		snap = key.x != _home_key.x and focus == null  # A load or a new tier: no glide from the old board.
		_home_key = key
		set_home(home_for(key.x, key.y == 1))
		if snap:
			camera.transform = view_of(null)
		show_tier(key.x)
		var wide := key.y == 1 and key.x == 0
		for planet in board(key.x):
			planet.show_min_radius(EXTENDED_MIN_RADIUS if wide else 0.0)
			planet.show_name(wide or (key.x == 2 and tagged_in_universe(planet)))  # GALAXY's: each frame (galaxy_named).
	var built := 0
	for card in STATION_CARDS:
		built += int(Survey.stamped(save, card))
	if head_office.stage != built:
		head_office.show_stage(built)
	# UNIVERSE's station: commissioned only once the survey says so, else the layers built so far.
	var station_stage := HeadOffice.STAGE_COMMISSIONED if save.station_commissioned else built
	if station.stage != station_stage:
		station.show_stage(station_stage)
	var tagged := SurveyTree.level(save, "employee_month") > 0
	_drone_trail.visible = false
	if not _turning:
		for planet in board(key.x):
			planet.keep_name_on_screen(camera)
	if not survey.started() or _turning:  # Turning: the survey is on the next board, the old one is shown.
		fleets.show_fleets([])
		pickets.show_fleets([])
		_flashes.multimesh.visible_instance_count = 0
		_drone_tag.visible = false
		return
	var arriving := survey.arriving()
	var warned := survey.raid_targets() if raid_soon(survey) else PackedInt32Array()
	var blink := fmod(survey.time * RAID_BLINK, 1.0) < 0.5
	for planet in board(survey.tier):
		var i := planet.index
		planet.set_angle(survey.angle(i))
		planet.show_state(survey.owner[i], survey.progress(i))
		# Converted (home aside): the done tick. UNIVERSE: only the tagged ones (37 ticks would be a blot).
		planet.show_done(survey.owner[i] == Survey.OURS and i > 0 and (survey.tier < 2 or tagged_in_universe(planet)))
		var tag := "" if survey.owner[i] == Survey.UNAFFILIATED else Planet.count_text(survey.owner[i] == Survey.OURS, survey.drones[i])
		planet.show_count(tag, Planet.coming_text(arriving[i]))
		planet.warn(survey.walk_at >= 0.0 and survey.walk_from == i)
		# Contested (rivals hold it: a fight to be had) wears the warning; a raid's target flashes it. The
		# rival count stands beside it, steady (threat_text).
		var sending := attack.y if int(attack.x) == i else 0.0
		planet.show_alert(survey.owner[i] == Survey.UNAFFILIATED or (blink and warned.has(i)), threat_text(survey, i, warned.has(i), sending))
		planet.show_stamp("", WON_INK, 0.0)
		planet.show_tag(status_tag(survey, i))
		if survey.tier == 1:
			planet.show_name(galaxy_named(planet, i == 0 or i == survey.boss()))
		if survey.tier == 2:  # Only a grey holding awaits: once ours (or the survey complete) the ring is off.
			hatch(planet, survey.owner[i] == Survey.GREY and survey.countersign_left(i) > 0.0)
	if survey.tier == 1:
		declutter_names(board(1), [board(1)[0], board(1)[survey.boss()], hovered, focus])
	if teaching:
		if snap:  # Again, on Earth where it is now.
			camera.transform = view_of(null)
		if survey.drones[0] >= 1.0:  # Nothing to drag before LAUNCH PAYLOAD.
			_lesson_tip.visible = true
			_show_lesson(lesson.centre(), board(0)[Survey.MOON].centre())
	if survey.station_on():  # An uncommissioned scaffold neither turns nor charges.
		_sync_station(survey)
	var px := SurveyInput.pixel_size(camera, to_global(dollied(camera.transform, 0.0).origin))
	_fights.assign(_fights.filter(func(f: Survey.Fight) -> bool: return f.tier == survey.tier and live(f, survey.time)))
	var busy := {}  # Bodies mid-fight: their pickets are in the fight's ring.
	for f in _fights:
		if fight_k(f, survey.time) < 1.0:
			busy[f.body] = true
	var theirs := picket_specks(survey, board(survey.tier), busy)
	var shown: Array[SurveyFleets.Speck] = []
	var drone_1 := Vector3.INF
	for f in survey.fleets:
		var speck := fleet_speck(survey, f)
		shown.append(speck)
		if f.drone_1:
			drone_1 = SurveyFleets.spot(speck.from, speck.to, speck.t)
			if tagged:
				_trail(speck)
	_show_fights(survey, px, shown, theirs)
	pickets.show_fleets(theirs, survey.tier, px)
	fleets.show_fleets(shown, survey.tier, px)
	# EMPLOYEE OF THE MONTH: Drone 1 wears its name tag, in flight or where it waits.
	if drone_1 == Vector3.INF and survey.drone_1 >= 0:
		drone_1 = to_local(board(survey.tier)[survey.drone_1].centre())
	_drone_tag.visible = tagged and drone_1 != Vector3.INF and survey.tier < 2  # UNIVERSE: one drone is lost in 25-drone specks.
	if _drone_tag.visible:
		_drone_tag.position = drone_1


## What stands beside body i's warning sign, in its rust: the rival drones holding it, or, on a raid's
## target (`warned`), the raiders coming and the seconds until they hit ("1.2K INBOUND · 6 S"); "" for
## neither. Whenever a fight is coming, the chance to win it follows (Survey.win_chance, the fight rule):
## a drag hovering the body with `sending` drones, our next fleet on its way there, or the garrison
## against the raid.
static func threat_text(survey: Survey, i: int, warned: bool, sending := 0.0) -> String:
	if survey.owner[i] == Survey.UNAFFILIATED:
		if survey.drones[i] < 1.0:
			return ""
		var held := Num.big(floorf(survey.drones[i]))
		var ours := sending if sending > 0.0 else next_fleet_count(survey, i)
		return win_line(held, Survey.win_chance(survey.save, ours, survey.drones[i])) if ours > 0.0 else held
	if not warned:
		return ""
	var left := ceili(maxf(0.0, survey.raid_next - survey.time))
	var raid := TranslationServer.translate("%s INBOUND · %d S") % [Num.big(ceilf(survey.raid_incoming(i))), left]
	return win_line(raid, Survey.win_chance(survey.save, survey.drones[i], survey.raid_incoming(i), true))


## `line` and the chance to win after it ("2.1K · WIN 100%").
static func win_line(line: String, chance: float) -> String:
	return TranslationServer.translate("%s · WIN %d%%") % [line, roundi(100.0 * chance)]


## The drones of our next fleet to land on body i (each fleet fights alone as it lands); 0 for none.
static func next_fleet_count(survey: Survey, i: int) -> float:
	var next: Survey.Fleet = null
	for f in survey.fleets:
		if f.target == i and (next == null or f.arrive < next.arrive):
			next = f
	return next.count if next != null else 0.0


## GALAXY's 48 names would pile up: a body is named while hovered or focused, at all once the wheel has
## zoomed in to GALAXY_NAMES_ZOOM, and home and the boss (`always`) always.
func galaxy_named(planet: Planet, always: bool) -> bool:
	return always or planet == hovered or planet == focus or zoom <= GALAXY_NAMES_ZOOM


## GALAXY's names never pile into one another: going through `bodies` with the ones in `first` (home,
## the boss, the hovered and the focused body) ahead, a name whose box overlaps one already shown is
## hidden (the hover slip and the wheel bring it back).
func declutter_names(bodies: Array[Planet], first: Array) -> void:
	var order: Array[Planet] = []
	for planet in first:
		if planet != null and not order.has(planet):
			order.append(planet)
	for planet in bodies:
		if not order.has(planet):
			order.append(planet)
	var placed: Array[Rect2] = []
	for planet in order:
		if not planet.name_shown():
			continue
		var box := planet.name_rect(camera).grow(2.0)
		if placed.any(func(other: Rect2) -> bool: return other.intersects(box)):
			planet.show_name(false)
		else:
			placed.append(box)


## Body i's status tag (GALAXY): UNDER REVIEW with its seconds left, OVERSTAFFED (more staff on site than
## convert it at once); "" for none.
static func status_tag(survey: Survey, i: int) -> String:
	var lines: Array[String] = []
	var left := survey.review_left(i)
	if left > 0.0:
		lines.append(TranslationServer.translate("UNDER REVIEW · %d S") % ceili(left))
	if survey.overstaffed(i):
		lines.append(TranslationServer.translate(Survey.OVERSTAFFED))
	return "
".join(lines)


## The walkers picketing each UNAFFILIATED body, circling it (PICKET_RING of its radius on `bodies`, the
## board's Planets, else of one unit), turning with the sim's clock.
static func picket_specks(survey: Survey, bodies: Array[Planet] = [], busy := {}) -> Array[SurveyFleets.Speck]:
	var out: Array[SurveyFleets.Speck] = []
	for i in survey.owner.size():
		if survey.owner[i] == Survey.UNAFFILIATED and survey.drones[i] >= 1.0 and not busy.has(i):
			var picket := SurveyFleets.Speck.new(survey.position(i), survey.position(i), 0.5, survey.drones[i])
			picket.ring = SurveyFleets.PICKET_RING * (bodies[i].radius() if i < bodies.size() else 1.0)
			picket.spin = survey.time * SurveyFleets.PICKET_SPIN
			out.append(picket)
	return out


## Fleet `f` as drawn now. SYSTEM: one arc from where it left toward the target's live position. Lane
## boards: along its path, one arc per lane hop (the hop it is on, equal time each); the stream's route
## is the whole path.
static func fleet_speck(survey: Survey, f: Survey.Fleet) -> SurveyFleets.Speck:
	var t := inverse_lerp(f.sent, f.arrive, survey.time) if f.arrive > f.sent else 1.0
	t = clampf(t, 0.0, 1.0)
	if survey.tier == 0 or f.path.size() < 2:
		return SurveyFleets.Speck.new(f.start_at, survey.position(f.target), t, f.count)
	var route := PackedVector2Array()
	for i in f.path:
		route.append(survey.position(i))
	var hops := f.path.size() - 1
	var k := mini(floori(t * hops), hops - 1)
	return SurveyFleets.Speck.new(route[k], route[k + 1], t * hops - k, f.count, route, t)


## The lesson's ghost drag from `from` (Earth) to `to` (the Moon): a line grows out to a tip over
## LESSON_GROW s, holds, and fades, every LESSON_LOOP s (lesson_reach).
func _show_lesson(from: Vector3, to: Vector3) -> void:
	var t := fmod(_lesson_t, LESSON_LOOP)
	var tip := from.lerp(to, lesson_reach(t))
	var fade := clampf((LESSON_LOOP - t) / (LESSON_LOOP - LESSON_GROW), 0.0, 1.0)
	_lesson_tip.global_position = tip
	_lesson_tip.transparency = 1.0 - fade
	_lesson_line.transparency = 1.0 - fade * 0.8
	_lesson_line.visible = from.distance_to(tip) > 0.05
	if _lesson_line.visible:
		_lesson_line.global_transform = Transform3D(Basis.looking_at(tip - from)
				* Basis.from_scale(Vector3(1.0, 1.0, from.distance_to(tip))), (from + tip) / 2.0)


## How far along the ghost drag is `t` s into its loop: eased from 0 at the start to 1 at LESSON_GROW.
static func lesson_reach(t: float) -> float:
	return ease(clampf(t / LESSON_GROW, 0.0, 1.0), 0.5)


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


# ---------------------------------------------------------------- fights (research/chapter4-survey.md)
## The sim settles a clash or raid at once (Survey.fought); the board plays it at its body over
## FIGHT_TIME s: both sides' ships close in from FIGHT_RING to CLOSE_RING body radii (clear of the
## conversion gauge, Planet.PROGRESS_RING, and the body's own glow) in two rings turning
## against each other, blinking out in small flashes as each side's losses come in (at most FIGHT_SHIPS
## a side), the count tag ticking down to the sim's result; then the stamp (WON +n green, LOST rust)
## fades over STAMP_TIME s. Fights run on sim time: one fought while the view was shut has played out
## by the time it opens (no backlog). Only the view: nothing here touches the Survey.
const FIGHT_TIME := 2.0
const STAMP_TIME := 1.6
const FIGHT_SHIPS := 24
const FIGHT_RING := 4.6
const CLOSE_RING := 2.7
const FIGHT_SPIN := 1.1
## A flash lasts FLASH_TIME s and grows to FLASH_PX pixels across.
const FLASH_TIME := 0.3
const FLASH_PX := 18.0
## A raid's target flashes the warning for RAID_WARN s before the raid (Survey.RAID_WARN), blinking
## RAID_BLINK times a second.
const RAID_WARN := Survey.RAID_WARN
const RAID_BLINK := 4.0
const WON_INK := Planet.DONE_INK
const LOST_INK := Color(0.62, 0.45, 0.41, 1.0)
const FLASH_OURS := Color(0.86, 0.92, 0.9, 1.0)
const FLASH_THEIRS := Color(0.76, 0.56, 0.5, 1.0)

@onready var _flashes: MultiMeshInstance3D = $Flashes
## The fights still playing or stamped, at most one a body (Survey.fought, by way of fight).
var _fights: Array[Survey.Fight] = []


## A fight to play (Survey.fought): it replaces one still on the same body; played-out ones go.
func fight(f: Survey.Fight) -> void:
	_fights.assign(_fights.filter(func(o: Survey.Fight) -> bool: return o.body != f.body and o.tier == f.tier and live(o, f.at)))
	_fights.append(f)


func fights() -> Array[Survey.Fight]:
	return _fights


## The next raid comes within RAID_WARN s (GALAXY on, the tier not sealed).
static func raid_soon(survey: Survey) -> bool:
	return survey.raid_soon()


## Fight `f` is still on the board at sim time `time` (playing or stamped).
static func live(f: Survey.Fight, time: float) -> bool:
	return time - f.at < FIGHT_TIME + STAMP_TIME


## How far through its FIGHT_TIME fight `f` is at `time` (0..1).
static func fight_k(f: Survey.Fight, time: float) -> float:
	return clampf((time - f.at) / FIGHT_TIME, 0.0, 1.0)


## Our drones the count tag shows during fight `f`: from those that went in down to the sim's result.
static func fight_count(f: Survey.Fight, time: float) -> float:
	return lerpf(f.ours_in, f.ours_out, fight_k(f, time))


## One side's ships in a fight: x at the start (its drones at `per` a ship, at most FIGHT_SHIPS), y at
## the end (the same share of them as survives).
static func fight_ships(drones: float, left: float, per: int) -> Vector2i:
	var start := mini(FIGHT_SHIPS, SurveyFleets.specks(drones, per))
	return Vector2i(start, roundi(start * clampf(left / drones, 0.0, 1.0)) if drones > 0.0 else 0)


## The stamp fight `f` ends with: WON +n (n commendations; WON with none) or LOST.
func stamp_text(f: Survey.Fight) -> String:
	if not f.won:
		return tr("LOST")
	return tr("WON +%s") % Num.big(f.paid) if f.paid > 0 else tr("WON")


## Draws every live fight: their rings into `ours` / `theirs` (the fleets' and pickets' specks), the
## count tags while they play, the stamps after, and the flashes.
func _show_fights(survey: Survey, px: float, ours: Array[SurveyFleets.Speck], theirs: Array[SurveyFleets.Speck]) -> void:
	var bodies := board(survey.tier)
	var per := Survey.SPECK[survey.tier]
	var flashes := _flashes.multimesh
	var lit := 0
	for f in _fights:
		if f.body >= bodies.size():
			continue
		var planet := bodies[f.body]
		var k := fight_k(f, survey.time)
		if k >= 1.0:
			var fade := 1.0 - (survey.time - f.at - FIGHT_TIME) / STAMP_TIME
			planet.show_stamp(stamp_text(f), WON_INK if f.won else LOST_INK, fade)
			continue
		planet.show_count(Num.big(floorf(fight_count(f, survey.time))))
		var at := survey.position(f.body)
		var reach := planet.radius() * lerpf(FIGHT_RING, CLOSE_RING, ease(k, 0.4))
		for side in 2:
			var ships := fight_ships(f.theirs_in if side == 1 else f.ours_in, f.theirs_out if side == 1 else f.ours_out, per)
			var lost := ships.x - ships.y
			var ring := SurveyFleets.Speck.new(at, at, 0.5, (ships.x - floori(lost * k)) * per)
			ring.ring = reach
			ring.spin = _fight_spin(f, side, survey.time, ships.x)
			ring.slots = ships.x
			(theirs if side == 1 else ours).append(ring)
			for m in range(1, lost + 1):  # Loss m blinks out at m / lost of the fight, from the ring's last place.
				var when := f.at + FIGHT_TIME * m / lost
				var age := survey.time - when
				if age < 0.0 or age >= FLASH_TIME or lit >= flashes.instance_count:
					continue
				var r := planet.radius() * lerpf(FIGHT_RING, CLOSE_RING, ease(fight_k(f, when), 0.4))
				var a := _fight_spin(f, side, when, ships.x) + TAU * (ships.x - m) / ships.x
				var grow := age / FLASH_TIME
				var size := FLASH_PX * px * (0.35 + 0.65 * grow)
				flashes.set_instance_transform(lit, Transform3D(Basis.from_scale(Vector3.ONE * size),
						Vector3(at.x + cos(a) * r, SurveyFleets.LIFT, at.y + sin(a) * r)))
				var ink := FLASH_THEIRS if side == 1 else FLASH_OURS
				flashes.set_instance_color(lit, Color(ink, 1.0 - grow))
				lit += 1
	flashes.visible_instance_count = lit


## A fight ring's turn at `time`: ours one way, theirs the other, half a place apart.
static func _fight_spin(f: Survey.Fight, side: int, time: float, places: int) -> float:
	var turned := FIGHT_SPIN * (time - f.at)
	return -turned + PI / places if side == 1 else turned


# ---------------------------------------------------------------- UNIVERSE (slice 3)
## After commissioning and after each shot the HEAD OFFICE's leaves ease to their rest at this rate
## (open amount per second).
const LEAF_EASE := 1.2
## The ratchet ticks once per this much turn.
const RATCHET := deg_to_rad(15.0)

## The commissioning tween (the leaves opening once): the frame-by-frame leaves wait for it.
var _opening: Tween
var _last_heading := NAN
var _turned := 0.0
var _was_firing := false
var _was_charging := false
## The servo whine and the beam's buzz loop while the station turns / fires and stop LOOP_HOLD s after
## the last frame that did (a frame with no step between two that turn does not cut them).
const LOOP_HOLD := 0.15
var _servo_left := 0.0
var _buzz_left := 0.0


## Keeps looping `player` going while `on`, stops it once not.
static func loop(player: AudioStreamPlayer, on: bool) -> void:
	if on and not player.playing:
		player.play()
	elif not on and player.playing:
		player.stop()


## UNIVERSE names only home and the holdings on the board (37 tags would be one blot); the hover slip
## names the rest.
static func tagged_in_universe(planet: Planet) -> bool:
	return planet.index == 0 or planet.r0 > Survey.TOP_R0


## The thin grey hatch ring round a holding while it awaits countersignature.
static func hatch(planet: Planet, on: bool) -> void:
	var ring := planet.get_node_or_null(^"Body/Globe/Hatch") as Node3D
	if ring != null:
		ring.visible = on


static func is_hatched(planet: Planet) -> bool:
	var ring := planet.get_node_or_null(^"Body/Globe/Hatch") as Node3D
	return ring != null and ring.visible


## The heading (Survey.station_yaw's and HeadOffice.set_yaw's sense: 0 points the barrel along -Z)
## that aims at offset `at` from the station.
static func heading_to(at: Vector3) -> float:
	return atan2(-at.x, -at.z)


## Commissioning, on landing in UNIVERSE (TelescopeView, once, after the turn): the scaffold has fallen
## away, the leaves open once over OPEN_SECONDS, the reveal plays. The Survey fires the first directive.
func commission() -> void:
	station.show_stage(HeadOffice.STAGE_COMMISSIONED)
	station.set_open(0.0)
	if _opening != null:
		_opening.kill()
	_opening = station.open_leaves(1.0, HeadOffice.OPEN_SECONDS)
	_reveal.play()
	_reveal_hum.play()


func commissioning() -> bool:
	return _opening != null and _opening.is_running()


func _sync_station(survey: Survey) -> void:
	if finale:  # FINAL DIRECTIVE: the finale turns the station, not the Survey.
		_sync_finale(get_process_delta_time())
		show_queue([])
		return
	show_station(survey.station_yaw, survey.station_charge, survey.station_firing, survey.beam_target,
			SurveyTree.level(survey.save, "open_door") > 0, get_process_delta_time())
	show_queue(Array(survey.station_queue))


## Draws the HEAD OFFICE: turned to heading `yaw` (the ratchet ticks every RATCHET of turn),
## the beam from the lens to cluster `target` while `firing` (the impact plays as it starts), the
## charge motes while it charges, and the leaves peeling back with the charge, fully open on the shot,
## resting a crack open under OPEN DOOR POLICY (`door`). They ease there at LEAF_EASE over `delta` s.
func show_station(yaw: float, charge: float, firing: bool, target: int, door: bool, delta: float) -> void:
	var heading := yaw
	if not is_nan(_last_heading):
		var step := absf(angle_difference(_last_heading, heading))
		_turned += step
		if step > 0.0:
			_servo_left = LOOP_HOLD
		if _turned >= RATCHET:
			_turned = fmod(_turned, RATCHET)
			_ratchet.play()
	_last_heading = heading
	station.set_yaw(heading)
	var clusters := board(2)
	station.beam.visible = firing and target >= 0 and target < clusters.size()
	if station.beam.visible:
		station.beam_to(clusters[target].centre())
		_buzz_left = LOOP_HOLD
	if firing and not _was_firing:
		_impact.play()
		_impact_grab.play()
	var charging := not firing and charge > 0.0 and charge < 1.0
	station.charge.visible = charging
	station.charge.emitting = charging
	station.set_charging(charging)
	if charging and not _was_charging:
		_charge_sound.play()
	_was_firing = firing
	_was_charging = charging
	if commissioning():
		return
	var rest := maxf(HeadOffice.DOOR_AMOUNT if door else 0.0, 1.0 if firing else clampf(charge, 0.0, 1.0))
	station.set_open(move_toward(station.open_amount, rest, LEAF_EASE * delta))


## Puts the numbered tags 1-3 on the clusters queued for a directive, in queue order.
func show_queue(queue: Array) -> void:
	var clusters := board(2)
	for k in _queue_tags.size():
		var tag := _queue_tags[k]
		var i := int(queue[k]) if k < queue.size() else -1
		tag.visible = i >= 0 and i < clusters.size()
		if tag.visible:
			tag.position = tier_node(2).to_local(clusters[i].centre())


# ---------------------------------------------------------------- FINAL DIRECTIVE (slice 4)
## FINAL DIRECTIVE: HOME MARKET (research/chapter4-survey.md §6): the camera eases in on LOCAL GROUP,
## the station turns to face it at FINALE_TURN whatever the STRATEGIC PIVOT level (an echo of chapter
## 5's gun turning on the player: slow, fixed), then tips its barrel up at the same rate until it looks
## down the camera's line, charges (TelescopeView sets finale_charge) and fires at the camera
## (finale_firing). While `finale` runs it takes over from the Survey's station_yaw. Slower than
## PIVOT's top rate (Survey.turn_rate, 12.2 degrees/s): the turn is felt.
const FINALE_TURN := deg_to_rad(7.0)

var finale := false
var finale_yaw := 0.0
var finale_pitch := 0.0
var finale_charge := 0.0
var finale_firing := false


## One frame of the finale's turn: from heading `from` toward `to`, at most FINALE_TURN · `dt`, the
## short way round. No PIVOT level or card speeds it up.
static func finale_turn(from: float, to: float, dt: float) -> float:
	return from + clampf(angle_difference(from, to), -FINALE_TURN * dt, FINALE_TURN * dt)


## The finale starts from the station's heading `from_yaw`: the camera eases in on LOCAL GROUP.
func start_finale(from_yaw: float) -> void:
	finale = true
	finale_yaw = from_yaw
	finale_pitch = 0.0
	finale_charge = 0.0
	finale_firing = false
	show_tier_labels(false)
	var home := board(2)
	if not home.is_empty():
		select(home[0])


## UNIVERSE's name tags and its caption: hidden while the finale fills the frame with the station.
func show_tier_labels(on: bool) -> void:
	for planet in board(2):
		planet.show_name(on and tagged_in_universe(planet))
	($Tiers/Universe/Caption as Label3D).visible = on


func end_finale() -> void:
	finale = false
	finale_firing = false
	finale_pitch = 0.0
	station.set_pitch(0.0)  # The barrel lies level again for the survey's own turns.
	station.beam.visible = false
	_buzz_left = 0.0  # The hard cut to the desk cuts the buzz with it.
	_servo_left = 0.0
	loop(_beam_buzz, false)
	loop(_servo, false)
	show_tier_labels(true)
	select(null)


## The heading and pitch (radians) that point the barrel at where the camera comes to rest.
func finale_aim() -> Vector2:
	var to := to_global(view_of(focus).origin) - station.station.global_position
	return Vector2(heading_to(to), atan2(to.y, Vector2(to.x, to.z).length()))


## Whether the barrel looks down the camera's line.
func finale_aimed() -> bool:
	var aim := finale_aim()
	return absf(angle_difference(finale_yaw, aim.x)) < 0.001 and absf(finale_pitch - aim.y) < 0.001


func _sync_finale(delta: float) -> void:
	var aim := finale_aim()
	if absf(angle_difference(finale_yaw, aim.x)) >= 0.001:
		finale_yaw = finale_turn(finale_yaw, aim.x, delta)
	else:
		finale_yaw = aim.x
		var tipped := move_toward(finale_pitch, aim.y, FINALE_TURN * delta)
		if tipped != finale_pitch:  # Tipping the barrel up runs the same servo.
			_servo_left = LOOP_HOLD
		finale_pitch = tipped
	show_station(finale_yaw, finale_charge, false, -1, false, delta)
	station.set_pitch(finale_pitch)
	station.beam.visible = finale_firing
	if finale_firing:
		_buzz_left = LOOP_HOLD
		station.set_open(1.0)
		station.beam_to(camera.global_position)
