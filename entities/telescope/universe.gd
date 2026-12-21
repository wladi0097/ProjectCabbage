class_name Universe
extends Node3D
## What the telescope shows after the launch (TelescopeView): the solar system, cold and clinical, its
## bodies (Planet) on slow orbits round a pale sun. Hovering a body rings it and names it (the view
## shows the name in the Hand's tooltip slip); `select` focuses it and the camera eases toward it;
## back_out (Esc) eases back. A drag on empty
## space pans the home view (`pan`, clamped to the board's bodies: pan_bounds). The mouse goes through
## `SurveyInput` (drag sends drones, wheel zooms). `focused` is the hook for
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
## OVERFLOW's lesson (Survey.overflow_teaching): the home view sits close on home (GALAXY), this many times
## home's distance to the lesson's target off it, so both are in frame.
const OVERFLOW_FRAME := 3.5
const LESSON_LOOP := 2.4
const LESSON_GROW := 1.4

var hovered: Planet
## The header slip's box on this view's screen (px; TelescopeView sets it): no name or count is drawn under it.
var header := Rect2()
## The fight a live drag would start (SurveyInput.attack_preview): [target index, drones sent]. Not a
## Vector2: its 32-bit floats overflow past 3.4e38 and UNIVERSE fleets run to 1e300.
var attack: Array = [-1, 0.0]
var focus: Planet
## The home view's pan on the board plane (this node's space, y always 0).
var pan := Vector3.ZERO
## The home view's distance to the board, × (the wheel: below 1 is closer).
var zoom := 1.0
## Earth while the first open's lesson is on, GALAXY's home during OVERFLOW's (the home view sits close on
## it, `_lesson_distance` off), else null.
var lesson: Planet
var _lesson_distance := LESSON_DISTANCE
var _lesson_t := 0.0

@onready var camera: Camera3D = $Camera
@onready var _home := camera.transform


func _process(delta: float) -> void:
	camera.transform = camera.transform.interpolate_with(view_of(focus), 1.0 - exp(-FOCUS_EASE * delta))
	_lesson_t += delta
	_servo_left -= delta
	_buzz_left -= delta
	_charge_left -= delta
	loop(_servo, _servo_left > 0.0)
	loop(_beam_buzz, _buzz_left > 0.0)
	loop(_charge_sound, _charge_left > 0.0)


## The camera's place (in this node's space) when `planet` is focused: FOCUS_DISTANCE radii off it on
## the side of the camera's home; for null the home view (close on Earth during the lesson), zoomed
## and panned.
func view_of(planet: Planet) -> Transform3D:
	if planet == null:
		var home := _home
		if lesson != null:
			home.origin = to_local(lesson.centre()) + _home.basis.z * _lesson_distance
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
## round it, CENTRAL FENNELING at the far, core-side edge), the HEAD OFFICE's scaffold moored off the
## board in the lower-left foreground.
const GALAXY_HOME := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0.7071, -0.7071), Vector3(0, 0.7071, 0.7071)),
		Vector3(0, 52, 82))
## UNIVERSE's home: the same pitch, 1.4 times closer than a full frame of the board would sit, aimed
## 18.2 units in front of LOCAL GROUP so the near and far holdings share the frame and the far ones stay
## clear of the slip (the HEAD OFFICE on LOCAL GROUP sits a little above the middle). The doubled board
## (tools/make_universe_board.py) is drawn 1.3 times wider, so is this home: the outer belt pans in.
const UNIVERSE_HOME := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0.7071, -0.7071), Vector3(0, 0.7071, 0.7071)),
		Vector3(0, 61.723, 79.923))
## THE HEAD OFFICE flies in from this far above its place (scene units, local) over FLY_SECONDS once
## commissioned; the leaves open after it lands.
const FLY_FROM := Vector3(0.0, 60.0, -40.0)
const FLY_SECONDS := 2.5
## Under EXTENDED SURVEY's home every globe is drawn at least this big (scene units) and named.
const EXTENDED_MIN_RADIUS := 0.8
## GALAXY names every body once the wheel has zoomed in this far (galaxy_named).
const GALAXY_NAMES_ZOOM := 0.75
## Drone 1's trail, in screen pixels (the same at every board and zoom): how long its streak is behind
## the speck and how wide.
const TRAIL_PX := 64.0
const TRAIL_WIDTH_PX := 6.0
## The tier turn: the camera's home backs off this many times further from the board, and the stars
## per tier (telescope_stars.gdshader): how thick the grain is and how bright.
const TURN_DOLLY := 20.0
const STAR_DENSITY: Array[float] = [1.0, 2.4, 4.0]
const STAR_BRIGHTNESS: Array[float] = [1.0, 0.7, 0.5]

@onready var fleets: SurveyFleets = $Fleets
## OVERFLOW's fleets (not sent by hand): freighters flying straight and low (fleet_speck).
@onready var cargo: SurveyFleets = $Cargo
@onready var _drone_trail: MeshInstance3D = $DroneTrail
@onready var _lesson_line: MeshInstance3D = $Lesson/Line
@onready var _lesson_tip: MeshInstance3D = $Lesson/Tip
@onready var pickets: SurveyFleets = $Pickets
## The company police (Survey.police): calm ships blinking red and blue, out to a strike, circling it while
## they end it, home again.
@onready var police: SurveyFleets = $Police
## A coming raid's rust arrows, raiders to our body (_show_raids).
@onready var _raids: MeshInstance3D = $Raids
## THE HEAD OFFICE on LOCAL GROUP (UNIVERSE): hidden until commissioned, never seen before UNIVERSE.
@onready var station: HeadOffice = $Tiers/Universe/HeadOffice
@onready var _station_home := station.position
@onready var _queue_tags: Array[Label3D] = [$Tiers/Universe/QueueTag1, $Tiers/Universe/QueueTag2,
		$Tiers/Universe/QueueTag3]
@onready var _reveal: AudioStreamPlayer = $Tiers/Universe/Sounds/Reveal
@onready var _reveal_hum: AudioStreamPlayer = $Tiers/Universe/Sounds/RevealHum
## The reveal hum's own level (the scene's), and its running fade.
@onready var _hum_db := _reveal_hum.volume_db
var _hum_fade: Tween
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
	var was := lesson
	lesson = board(0)[0] if teaching else null
	_lesson_distance = LESSON_DISTANCE
	if not _turning and survey.overflow_teaching():
		lesson = board(1)[0]
		_lesson_distance = OVERFLOW_FRAME * lesson.centre().distance_to(board(1)[survey.overflow_target()].centre())
		if was != lesson:  # Close on home from wherever the view was.
			select(null)
			pan = Vector3.ZERO
			zoom = 1.0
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
	station.visible = save.station_commissioned
	var tagged := SurveyTree.level(save, "employee_month") > 0
	_drone_trail.visible = false
	if not _turning:
		for planet in board(key.x):
			planet.keep_name_on_screen(camera)
	if not survey.started() or _turning:  # Turning: the survey is on the next board, the old one is shown.
		_raids.visible = false
		fleets.show_fleets([])
		cargo.show_fleets([])
		pickets.show_fleets([])
		police.show_fleets([])
		_flashes.multimesh.visible_instance_count = 0
		return
	var warned := survey.raid_targets() if raid_soon(survey) else PackedInt32Array()
	var blink := fmod(survey.time * RAID_BLINK, 1.0) < 0.5
	var flag := flagged(survey)
	var coming := survey.arriving()
	for planet in board(survey.tier):
		var i := planet.index
		planet.set_angle(survey.angle(i))
		planet.show_state(survey.owner[i], survey.progress(i))
		# Converted (home aside): the done tick. UNIVERSE: only the tagged ones (37 ticks would be a blot).
		planet.show_done(survey.owner[i] == Survey.OURS and i > 0 and (survey.tier < 2 or tagged_in_universe(planet)))
		var ours := survey.owner[i] == Survey.OURS
		var tag := "" if survey.rival(i) else Planet.count_text(ours, survey.drones[i], survey.hire_cap(i) if ours else 0.0)
		var needs := survey.needs(i)
		var mark := &"intern" if needs >= 0.0 else &""
		if needs >= 0.0:  # Grey: interns spent / interns it takes, the ring's own story.
			tag = Num.big(floorf(survey.spent(i))) if survey.spent(i) >= 1.0 else ""
		elif attack_needs(survey, i) > 0.0:  # Rivals: the interns a good attack takes, by the swords.
			needs = attack_needs(survey, i)
			mark = &"fight"
		planet.show_count(tag, Planet.needs_text(needs, tag != ""), mark,
				survey.hiring_state(i))
		planet.show_coming(Num.big(floorf(coming[i])) if coming[i] >= 1.0 else "")
		planet.show_full(survey.at_cap(i), survey.overflows(i))
		planet.warn(survey.unrest() if survey.walk_from == i else 0.0)
		# Contested (rivals hold it: a fight to be had) wears the ⚠ left of its ring, the pickets and odds
		# right of it; a raid's target carries the RAID line there instead (no ⚠: it is still ours), the
		# rust arrows from the raiders blinking into it (_show_raids).
		# A drag's odds and a raid's are on their cards (TelescopeView): the ring keeps the rival count.
		planet.show_alert(survey.rival(i) and survey.drones[i] >= 1.0,
				threat_text(survey, i, false))
		var since := survey.time - float(_captured_at.get(i, -INF))
		planet.show_stamp(CAPTURE_STAMP, WON_INK, 1.0 - since / STAMP_TIME if since < STAMP_TIME else 0.0)
		var popped := survey.time - float(_walked_at.get(i, -INF))
		planet.show_pop(1.0 - popped / STAMP_TIME if popped < STAMP_TIME else 0.0)
		planet.show_tag(status_tag(survey, i))
		if survey.tier == 1:
			planet.show_name(galaxy_named(planet, i == 0 or i == survey.boss() or i == flag))
		if survey.tier == 2 and not finale:
			planet.show_name(tagged_in_universe(planet) or i == flag)
	_pulse(board(survey.tier)[flag] if flag >= 0 and flag < board(survey.tier).size() else null, survey.time)
	_show_raids(survey, warned, blink)
	var blocked_top: Array = [header] if header.size != Vector2.ZERO else []
	if survey.tier == 0 and header.size != Vector2.ZERO:  # SYSTEM: nothing runs under the header.
		for planet in board(0):
			if planet.name_shown() and planet.name_rect(camera).intersects(header):
				planet.show_name(false)
			if planet.count_rect(camera).intersects(header):
				planet.hide_count()
		# A moon's count never sits on its planet's (Earth's "20 / 80" and the Moon's "0 / 1", user 2026-12-20):
		# home, the hovered body and the lesson's Moon keep theirs.
		declutter_counts(board(0), [board(0)[0], hovered, board(0)[Survey.MOON] if teaching else null], [])
	if true:  # Names never pile into one another (Earth and the Moon) nor run under the header.
		var named := board(survey.tier)[flag] if flag >= 0 and flag < board(survey.tier).size() else null
		declutter_names(board(survey.tier), [board(survey.tier)[0], board(survey.tier)[survey.boss()] if survey.tier == 1 else null,
				named, hovered, focus], blocked_top)
	if survey.tier == 2 and focus == null and zoom >= 1.0:  # Zoomed in, every count fits.
		var keep: Array = [board(2)[0], hovered]
		for i in warned:
			keep.append(board(2)[i])
		for f in _fights:
			if f.tier == 2 and f.body < board(2).size():
				keep.append(board(2)[f.body])
		if survey.walk_at >= 0.0 and survey.walk_from >= 0:
			keep.append(board(2)[survey.walk_from])
		var order := board(2).duplicate()
		order.sort_custom(func(a: Planet, b: Planet) -> bool: return survey.drones[a.index] > survey.drones[b.index])
		var blocked: Array = [station_rect()] if station.is_visible_in_tree() else []
		blocked.append_array(blocked_top)
		var caption := $Tiers/Universe/Caption as Label3D
		if caption.is_visible_in_tree():
			blocked.append(label_rect(camera, caption))
		for planet in board(2):
			if planet.name_shown():
				blocked.append(planet.name_rect(camera))
		declutter_counts(order, keep, blocked)
	if teaching:
		if snap:  # Again, on Earth where it is now.
			camera.transform = view_of(null)
		# Nothing to drag before LAUNCH PAYLOAD; nothing to show while the interns are on their way.
		if survey.drones[0] >= 1.0 and not survey.moon_underway():
			show_ghost(lesson.centre(), board(0)[Survey.MOON].centre())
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
	var freight: Array[SurveyFleets.Speck] = []
	for f in survey.fleets:
		var speck := fleet_speck(survey, f)
		(shown if f.hand else freight).append(speck)
		if f.drone_1 and tagged:  # EMPLOYEE OF THE MONTH: Drone 1's brighter trail (its name tag is gone, user 2026-12-20).
			_trail(speck)
	_show_fights(survey, px, shown, theirs)
	pickets.show_fleets(theirs, survey.tier, px)
	police.show_fleets(police_specks(survey, board(survey.tier)), 0, px)
	fleets.show_fleets(shown, survey.tier, px)
	cargo.show_fleets(freight, survey.tier, px)


## What stands right of body i's ring, in rust: the rival drones holding it while a fleet of ours flies at
## it (idle: nothing, user 2026-12-20: two bare numbers on one body), or, on a raid's target of
## ours (`warned`), the RAID: the raiders coming, the seconds until they hit and the chance our garrison
## holds ("RAID 4.4K · 6 S · YOU HOLD 91%"); "" for neither. On a held body the chance to win follows
## whenever a fight is coming (Survey.win_chance, the fight rule): a drag hovering it with `sending` drones
## says what goes against what ("21.6K VS 8.9K · YOU WIN 78%"), our next fleet on its way just the odds.
static func threat_text(survey: Survey, i: int, warned: bool, sending := 0.0) -> String:
	if survey.rival(i):
		if survey.drones[i] < 1.0:
			return ""
		var held := Num.big(floorf(survey.drones[i]))
		if sending > 0.0:
			return TranslationServer.translate("%s VS %s · YOU WIN %d%%") % [Num.big(floorf(sending)), held,
					percent(Survey.win_chance(survey.save, sending, survey.drones[i]))]
		var ours := next_fleet_count(survey, i)
		# Idle: nothing here (the swords' figure over it is the one number to read; the pickets are on its card).
		return win_line(held, Survey.win_chance(survey.save, ours, survey.drones[i])) if ours > 0.0 else ""
	if not warned:
		return ""
	var left := ceili(maxf(0.0, survey.raid_next - survey.time))
	return TranslationServer.translate("RAID %s · %d S · YOU HOLD %d%%") % [Num.big(ceilf(survey.raid_incoming(i))),
			left, percent(Survey.win_chance(survey.save, survey.drones[i], survey.raid_incoming(i)))]


## The interns of ours an attack on rival body i needs for a good chance (Survey.to_win, SURE odds); 0 for
## none (not held by rivals).
static func attack_needs(survey: Survey, i: int) -> float:
	return survey.to_win(i) if survey.owner[i] == Survey.UNAFFILIATED and survey.drones[i] >= 1.0 else 0.0


## A body converted (Survey.captured) wears CAPTURE_STAMP for STAMP_TIME s; a walkout (Survey's
## NOTE_WALKOUT) pops the picket sign off the body it left. When (sim time) each body last did.
const CAPTURE_STAMP := "+1"
var _captured_at := {}
var _walked_at := {}


func mark_captured(i: int, time: float) -> void:
	_captured_at[i] = time


func mark_walkout(i: int, time: float) -> void:
	if i >= 0:
		_walked_at[i] = time


## `line` and our chance to win after it ("2.1K · YOU WIN 100%").
static func win_line(line: String, chance: float) -> String:
	return TranslationServer.translate("%s · YOU WIN %d%%") % [line, percent(chance)]


## A chance 0..1 as a whole percent.
static func percent(chance: float) -> int:
	return roundi(100.0 * chance)


## The body the tape last named (Survey.flagged) while its FLAG_TIME s run, else -1.
const FLAG_TIME := 5.0
const FLAG_BLINK := 2.0


static func flagged(survey: Survey) -> int:
	return survey.flagged if survey.time - survey.flagged_at < FLAG_TIME else -1


## The body the tape names pulses its rim (FLAG_BLINK times a second) and shows its name (sync); the one
## pulsed before gets its hover rim back.
var _pulsed: Planet


func _pulse(planet: Planet, time: float) -> void:
	if _pulsed != null and _pulsed != planet:
		_pulsed.highlight(_pulsed == hovered)
	_pulsed = planet
	if planet != null:
		planet.highlight(planet == hovered or fmod(time * FLAG_BLINK, 1.0) < 0.5)


func pulsed() -> Planet:
	return _pulsed


## A coming raid: one rust arrow from the raiding grievance (Survey.raider) to the body of ours it hits (rim to rim),
## blinking with the RAID line (`blink`), so a raid never reads as "rivals hold this body".
func _show_raids(survey: Survey, warned: PackedInt32Array, blink: bool) -> void:
	_raids.visible = false
	if warned.is_empty() or not blink:
		return
	var bodies := board(survey.tier)
	var ends := PackedVector3Array()
	var px := 0.0
	for i in survey.owner.size():
		var j := survey.raid_target(i) if i == survey.raider() else -1
		if j < 0 or not warned.has(j) or i >= bodies.size() or j >= bodies.size():
			continue
		var a := to_local(bodies[i].centre())
		var b := to_local(bodies[j].centre())
		var along := (b - a).normalized()
		if px == 0.0:
			px = SurveyInput.pixel_size(camera, bodies[j].centre())
		ends.append_array([a + along * bodies[i].radius() * Planet.PROGRESS_RING,
				b - along * bodies[j].radius() * Planet.PROGRESS_RING])
	if ends.is_empty():
		return
	_raids.mesh = SurveyLanes.arrows(ends, SurveyInput.LINE_PX * px, SurveyInput.TIP_PX * px, SurveyInput.TIP_WIDTH_PX * px)
	_raids.visible = _raids.mesh != null


func raids_shown() -> bool:
	return _raids.visible


## The drones of our next fleet to land on body i (each fleet fights alone as it lands); 0 for none.
static func next_fleet_count(survey: Survey, i: int) -> float:
	var next: Survey.Fleet = null
	for f in survey.fleets:
		if f.target == i and (next == null or f.arrive < next.arrive):
			next = f
	return next.count if next != null else 0.0


## GALAXY's 38 names would pile up: a body is named while hovered or focused, at all once the wheel has
## zoomed in to GALAXY_NAMES_ZOOM, and home and the boss (`always`) always.
func galaxy_named(planet: Planet, always: bool) -> bool:
	return always or planet == hovered or planet == focus or zoom <= GALAXY_NAMES_ZOOM


## GALAXY's names never pile into one another: going through `bodies` with the ones in `first` (home,
## the boss, the hovered and the focused body) ahead, a name whose box overlaps one already shown is
## hidden (the hover slip and the wheel bring it back).
func declutter_names(bodies: Array[Planet], first: Array, blocked: Array = []) -> void:
	var order: Array[Planet] = []
	for planet in first:
		if planet != null and not order.has(planet):
			order.append(planet)
	for planet in bodies:
		if not order.has(planet):
			order.append(planet)
	var placed: Array[Rect2] = []
	placed.assign(blocked)
	for planet in order:
		if not planet.name_shown():
			continue
		var box := planet.name_rect(camera).grow(2.0)
		if placed.any(func(other: Rect2) -> bool: return other.intersects(box)):
			planet.show_name(false)
		else:
			placed.append(box)


## UNIVERSE's home view: owned clusters crowd round LOCAL GROUP, so a count that would overlap one
## already placed (in `order`: the biggest garrisons first) or a `blocked` box (the HEAD OFFICE, the names
## and the NOT TO SCALE caption) is hidden.
## The `keep` ones (home, the hovered, a raid's target, a fight's or a walkout's body) always show.
func declutter_counts(order: Array[Planet], keep: Array, blocked: Array) -> void:
	var placed: Array[Rect2] = []
	placed.assign(blocked)
	var kept: Array[Planet] = []
	for planet in keep:
		if planet != null and not kept.has(planet):
			kept.append(planet)
	var all: Array[Planet] = kept.duplicate()
	for planet in order:
		if not kept.has(planet):
			all.append(planet)
	for planet in all:
		var box: Rect2 = planet.count_rect(camera)
		if box.size == Vector2.ZERO:
			continue
		box = box.grow(2.0)
		if not kept.has(planet) and placed.any(func(other: Rect2) -> bool: return other.intersects(box)):
			planet.hide_count()
		else:
			placed.append(box)


## A fixed-size, billboarded `label`'s box on `eye`'s screen (px): pixel_size · height / (2 · tan(fov / 2))
## px a point, as Planet.name_rect. A left-aligned label runs right from its anchor, a right-aligned one left;
## a top-aligned one hangs below it, a bottom-aligned one stands on it. Several lines: the whole block.
static func label_rect(eye: Camera3D, label: Label3D) -> Rect2:
	var height := maxf(1.0, eye.get_viewport().get_visible_rect().size.y)
	var px := label.pixel_size * height / (2.0 * tan(deg_to_rad(eye.fov) * 0.5))
	var font := label.font if label.font != null else ThemeDB.fallback_font
	var text := label.tr(label.text)
	var size := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size)
	var extent := Vector2(size.x, float(label.font_size) if text.count("\n") == 0 else size.y) * px
	var mid := eye.unproject_position(label.global_position) + Vector2(label.offset.x, -label.offset.y) * px
	if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT:
		mid.x += extent.x / 2.0
	elif label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		mid.x -= extent.x / 2.0
	if label.vertical_alignment == VERTICAL_ALIGNMENT_TOP:
		mid.y += extent.y / 2.0
	elif label.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM:
		mid.y -= extent.y / 2.0
	return Rect2(mid - extent / 2.0, extent)


## The HEAD OFFICE on `camera`'s screen (px): a ball as wide as its barrel reaches (it turns to any side),
## so no count is drawn over the model.
func station_rect() -> Rect2:
	var at := station.global_position
	var muzzle := station.get_node(^"Model/Station/Muzzle") as Node3D
	var reach := Vector2(muzzle.global_position.x - at.x, muzzle.global_position.z - at.z).length()
	var box := Rect2(camera.unproject_position(at), Vector2.ZERO)
	for edge: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3.UP, Vector3.DOWN]:
		box = box.expand(camera.unproject_position(at + edge * reach))
	return box


## Body i's status tag (GALAXY): OVERSTAFFED with the headcount that works (more staff on site than
## convert it at once: the rest wait); "" for none.
static func status_tag(survey: Survey, i: int) -> String:
	if not survey.overstaffed(i):  # Most bodies, every frame: nothing to say.
		return ""
	return TranslationServer.translate("OVERSTAFFED · %s AT WORK") % Num.big(floorf(Survey.headcount(survey.save, survey.r0(i))))


## The walkers picketing each UNAFFILIATED body, circling it (PICKET_RING of its radius on `bodies`, the
## board's Planets, else of one unit), turning with the sim's clock.
## The police (Survey.police: one ship a unit): circling each body on strike they work on (POLICE_RING of
## its radius on `bodies`, turning against the pickets), and along their lane path in flight.
static func police_specks(survey: Survey, bodies: Array[Planet] = []) -> Array[SurveyFleets.Speck]:
	var out: Array[SurveyFleets.Speck] = []
	for i in survey.police_on.size():
		if survey.police_on[i] >= 1.0 and survey.owner[i] == Survey.STRIKING:
			var on := SurveyFleets.Speck.new(survey.position(i), survey.position(i), 0.5, survey.police_on[i])
			on.ring = POLICE_RING * (bodies[i].radius() if i < bodies.size() else 1.0)
			on.spin = -survey.time * SurveyFleets.PICKET_SPIN
			out.append(on)
	for f in survey.police:
		out.append(fleet_speck(survey, f))
	return out


const POLICE_RING := 1.8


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
	var speck: SurveyFleets.Speck
	if survey.tier == 0 or f.path.size() < 2:
		speck = SurveyFleets.Speck.new(f.start_at, survey.position(f.target), t, f.count)
	else:
		var route := PackedVector2Array()
		for i in f.path:
			route.append(survey.position(i))
		var hops := f.path.size() - 1
		var k := mini(floori(t * hops), hops - 1)
		speck = SurveyFleets.Speck.new(route[k], route[k + 1], t * hops - k, f.count, route, t)
	if not f.hand:  # OVERFLOW's freighters: straight and low (SurveyFleets.CARGO_LIFT).
		speck.arc = 0.0
		speck.lift = SurveyFleets.CARGO_LIFT
	return speck


## A lesson's ghost drag from `from` to `to` (global; Earth to the Moon, or OVERFLOW's handle onto the next
## body): a line grows out to a tip over LESSON_GROW s, holds, and fades, every LESSON_LOOP s
## (lesson_reach). `px` (scene units a screen pixel, > 0) sizes it in pixels, as thick as the drag line;
## 0 keeps the scene's size (SYSTEM's close view). sync hides it each frame.
func show_ghost(from: Vector3, to: Vector3, px := 0.0) -> void:
	var t := fmod(_lesson_t, LESSON_LOOP)
	var tip := from.lerp(to, lesson_reach(t))
	var fade := clampf((LESSON_LOOP - t) / (LESSON_LOOP - LESSON_GROW), 0.0, 1.0)
	var thick := 1.0 if px <= 0.0 else SurveyInput.LINE_PX * px / (_lesson_line.mesh as BoxMesh).size.x
	_lesson_tip.visible = true
	_lesson_tip.scale = Vector3.ONE * (1.0 if px <= 0.0 else SurveyInput.TIP_PX * 2.0 * px)
	_lesson_tip.global_position = tip
	_lesson_tip.transparency = 1.0 - fade
	_lesson_line.transparency = 1.0 - fade * 0.8
	_lesson_line.visible = from.distance_to(tip) > 0.05
	if _lesson_line.visible:
		_lesson_line.global_transform = Transform3D(Basis.looking_at(tip - from)
				* Basis.from_scale(Vector3(thick, thick, from.distance_to(tip))), (from + tip) / 2.0)


## How far along the ghost drag is `t` s into its loop: eased from 0 at the start to 1 at LESSON_GROW.
static func lesson_reach(t: float) -> float:
	return ease(clampf(t / LESSON_GROW, 0.0, 1.0), 0.5)


## Drone 1's brighter streak, fading out behind it: TRAIL_PX back along its hop (never past where the hop
## left), TRAIL_WIDTH_PX wide, facing the camera. Sized in pixels: in scene units it was a thin line at
## the SYSTEM home and a wide grey band once zoomed in on a GALAXY body.
func _trail(speck: SurveyFleets.Speck) -> void:
	var head := SurveyFleets.spot(speck.from, speck.to, speck.t)
	var px := SurveyInput.pixel_size(camera, to_global(head))
	var ends := trail_ends(speck, px)
	if ends.is_empty():
		return
	_drone_trail.visible = true
	_drone_trail.transform = trail_transform(ends[0], ends[1], px, camera.transform.basis.z)


## The streak's head (the speck) and tail on `speck`'s hop (Universe-local), `px` scene units a pixel;
## empty while it is under a pixel long (just off the source).
static func trail_ends(speck: SurveyFleets.Speck, px: float) -> PackedVector3Array:
	var length := speck.from.distance_to(speck.to)
	if length <= 0.0 or speck.t <= 0.0:
		return PackedVector3Array()
	var head := SurveyFleets.spot(speck.from, speck.to, speck.t)
	var tail := SurveyFleets.spot(speck.from, speck.to, maxf(0.0, speck.t - TRAIL_PX * px / length))
	if head.distance_to(tail) < px:
		return PackedVector3Array()
	return PackedVector3Array([head, tail])


## The streak (a unit plane, its fade along -Z) from `tail` to `head`, TRAIL_WIDTH_PX · `px` wide, its face
## turned toward `facing` (the camera's back), so it never shows edge-on or as a slanted band.
static func trail_transform(head: Vector3, tail: Vector3, px: float, facing := Vector3.UP) -> Transform3D:
	var along := head - tail
	var up := facing if along.cross(facing).length_squared() > 1e-8 else Vector3.UP
	return Transform3D(Basis.looking_at(along, up) * Basis.from_scale(Vector3(TRAIL_WIDTH_PX * px, 1.0, along.length())),
			(head + tail) / 2.0)


# ---------------------------------------------------------------- fights (research/chapter4-survey.md)
## The sim settles a clash or raid at once (Survey.fought); the board plays it at its body over
## FIGHT_TIME s as two fleets clashing: the attackers (ours on an attack, rivals on a raid) close in
## from the side they came from (Fight.from) and swarm the body turning one way, the defenders hold an
## orbit turning the other (rival pickets keep their picket ring; our garrison scrambles off the body).
## Short tracer bolts fly between them; each side's losses pop out in small flashes, debris drifting
## off (fight_ships: at most FIGHT_SHIPS a side, the share the sim lost), the count tags ticking down
## with them. After CLASH_END the loser's last ships break and flee, raiders that won go home, our
## survivors settle onto the body. The body keeps its old ownership tint and the ⚠ until the playback
## ends; then the ⚠ turns into the stamp (PICKETS CLEARED / RETAINED +n in green, LOST in rust), which fades
## over STAMP_TIME s. Fights run on sim time: one fought while the view was shut has played out by the
## time it opens (no backlog). Only the view: nothing here touches the Survey.
const FIGHT_TIME := 3.0
const STAMP_TIME := 1.6
const FIGHT_SHIPS := 24
## Playback shares (0..1): attackers close in until APPROACH, wrap the body by ENVELOP; losses pop from POP_START to CLASH_END;
## after it the loser's last ROUT share (at most ROUT_MAX ships) flees instead of popping.
const APPROACH := 0.25
const ENVELOP := 0.5
const POP_START := 0.18
const CLASH_END := 0.82
## The first volley (share): both sides start trading bolts, and the fight's sound hits (TelescopeView).
const CONTACT := POP_START * 0.6
const ROUT := 0.25
const ROUT_MAX := 4
## Rings in ring units (a body radius): raiders start FAR_RING out, attackers swarm at SWARM_RING
## weaving SWARM_WEAVE in and out, defenders orbit at the pickets' ring, the fleeing go FLEE_RING out.
## A ring unit is never under UNIT_PX pixels (a far GALAXY or UNIVERSE node is a speck: its fight
## still shows round it).
const FAR_RING := 4.6
const SWARM_RING := 2.6
const SWARM_WEAVE := 0.45
const SWARM_SPIN := 0.9
const SPREAD := 1.5
const FLEE_RING := 6.0
const UNIT_PX := 26.0
## A pop lasts FLASH_TIME s and grows to FLASH_PX pixels across; its debris drifts DEBRIS_TIME s.
const FLASH_TIME := 0.3
const FLASH_PX := 12.0
const DEBRIS_TIME := 0.5
const DEBRIS_PX := 4.0
## A volley every TRACER_TICK s, at most TRACERS bolts a fight, each TRACER_PX long; a kill's bolt
## lands on its victim over the KILL_LEAD s before it pops.
const TRACER_TICK := 0.11
const TRACERS := 6
const TRACER_PX := 14.0
const TRACER_WIDTH_PX := 2.5
const KILL_LEAD := 0.12
## A raid's target flashes the warning for RAID_WARN s before the raid (Survey.RAID_WARN), blinking
## RAID_BLINK times a second.
const RAID_WARN := Survey.RAID_WARN
const RAID_BLINK := 4.0
## The last this many seconds before a raid tick once a second (raid_tick).
const RAID_TICKS := 3
const WON_INK := Planet.DONE_INK
const LOST_INK := Color(0.62, 0.5, 0.48, 1.0)
## Our bolts and pops pale with the board's green in them, theirs a muted rust-grey (never orange).
const FLASH_OURS := Color(0.78, 0.9, 0.74, 1.0)
const FLASH_THEIRS := Color(0.72, 0.6, 0.58, 1.0)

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


## The raid's last RAID_TICKS s, counted down (3, 2, 1: whole seconds left, rounded up); 0 before them
## and with no raid coming. The view ticks on each (TelescopeView RaidTick).
static func raid_tick(survey: Survey) -> int:
	var left := ceili(survey.raid_next - survey.time)
	return left if raid_soon(survey) and left > 0 and left <= RAID_TICKS else 0


## Fight `f` is still on the board at sim time `time` (playing or stamped).
static func live(f: Survey.Fight, time: float) -> bool:
	return time - f.at < FIGHT_TIME + STAMP_TIME


## How far through its FIGHT_TIME fight `f` is at `time` (0..1).
static func fight_k(f: Survey.Fight, time: float) -> float:
	return clampf((time - f.at) / FIGHT_TIME, 0.0, 1.0)


## How far the losses have come in at playback share `k` (0 before POP_START, 1 from CLASH_END).
static func loss_k(k: float) -> float:
	return clampf((k - POP_START) / (CLASH_END - POP_START), 0.0, 1.0)


## Our drones the count tag shows during fight `f`: from those that went in down to the sim's result.
static func fight_count(f: Survey.Fight, time: float) -> float:
	return lerpf(f.ours_in, f.ours_out, loss_k(fight_k(f, time)))


## The rival drones beside the ⚠ during fight `f`, down to the sim's result the same way.
static func rival_count(f: Survey.Fight, time: float) -> float:
	return lerpf(f.theirs_in, f.theirs_out, loss_k(fight_k(f, time)))


## One side's ships in a fight: x at the start (its drones at `per` a ship, at most FIGHT_SHIPS), y at
## the end (the same share of them as survives).
static func fight_ships(drones: float, left: float, per: int) -> Vector2i:
	var start := mini(FIGHT_SHIPS, SurveyFleets.specks(drones, per))
	return Vector2i(start, roundi(start * clampf(left / drones, 0.0, 1.0)) if drones > 0.0 else 0)


## Of a side's lost ships (`ships`: fight_ships), how many flee at the end instead of popping: the
## loser's last ROUT share (at least one, at most ROUT_MAX); the winner's never.
static func routed(ships: Vector2i, loser: bool) -> int:
	var lost := ships.x - ships.y
	return clampi(ceili(lost * ROUT), 1, ROUT_MAX) if loser and lost >= 2 else 0


## A side's ships gone from the board at playback share `k`: the popped ones so far (the last ships
## first), and the fleeing ones once the playback ends. At k = 1 that is every ship it lost.
static func ships_down(ships: Vector2i, loser: bool, k: float) -> int:
	var flee := routed(ships, loser)
	var pops := ships.x - ships.y - flee
	return floori(pops * loss_k(k) + 1e-6) + (flee if k >= 1.0 else 0)


## The stamp fight `f` ends with: PICKETS CLEARED (an attack won: the body is grey again, ours to
## convert, never "acquired" while its ring still fills), RETAINED (a raid beaten off), or LOST.
func stamp_text(f: Survey.Fight) -> String:
	if not f.won:
		return tr("LOST")
	return tr("RETAINED") if f.raid else tr("PICKETS CLEARED")


## The ownership tint body `f.body` wears while fight `f` plays: what it was before (ours on a raid,
## the rivals' on an attack). The sim's new owner shows only once the playback ends.
static func owner_before(f: Survey.Fight) -> int:
	return Survey.OURS if f.raid else Survey.UNAFFILIATED


## One fight as the board draws it: where (board plane), its ring unit and body radius, the side the
## attackers come from, and per side (0 ours, 1 theirs) its ships (fight_ships) and whether it lost.
class Clash:
	var f: Survey.Fight
	var at: Vector2
	var unit: float
	var body_r: float
	var heading: float
	var ships: Array[Vector2i] = []
	var loser: Array[bool] = []

	## Side `side` attacks (ours on an attack, theirs on a raid).
	func attacks(side: int) -> bool:
		return (side == 1) == f.raid


## Ship `i` of side `side` of clash `c` at sim time `time`, offset from the body (board plane).
static func ship_spot(c: Clash, side: int, i: int, time: float) -> Vector2:
	var k := fight_k(c.f, time)
	var t := time - c.f.at
	var n := c.ships[side].x
	var e := smoothstep(0.0, APPROACH, k)
	var spot: Vector2
	if c.attacks(side):
		# A wedge on the way in, then the swarm wraps the whole body.
		var round_k := smoothstep(APPROACH, ENVELOP, k)
		var width := lerpf(SPREAD * lerpf(0.4, 1.0, e), TAU * (n - 1) / n, round_k)
		var s := ((float(i) / (n - 1)) - 0.5) * width if n > 1 else 0.0
		var far := (FAR_RING if c.f.raid else SWARM_RING * 1.5) + 0.3 * (i % 3)
		var r := lerpf(far, SWARM_RING, e) + SWARM_WEAVE * sin(5.0 * t + 1.7 * i) * e
		var a := c.heading + s - SWARM_SPIN * maxf(0.0, t - APPROACH * FIGHT_TIME)
		spot = Vector2.from_angle(a) * r * c.unit
	else:
		var start := c.body_r * 0.9 if side == 0 else SurveyFleets.PICKET_RING * c.body_r
		var hold := (SurveyFleets.PICKET_RING + 0.12 * sin(7.0 * t + i)) * c.unit
		var a := (c.f.at + 2.0 * t) * SurveyFleets.PICKET_SPIN + TAU * i / n
		spot = Vector2.from_angle(a) * lerpf(start, hold, e)
	if k <= CLASH_END:
		return spot
	# The end: the loser's fleeing ships and raiders that won break away, our survivors settle onto the
	# body, rival pickets that held fall back to their picket ring.
	var q := ease((k - CLASH_END) / (1.0 - CLASH_END), 1.8)
	var leaves := i >= c.ships[side].y or (c.attacks(side) and side == 1)
	if leaves:
		var away := Vector2.from_angle(c.heading) if c.attacks(side) else spot.normalized()
		return spot.lerp(away * FLEE_RING * c.unit, q)
	var rest := c.body_r * 0.9 if side == 0 else SurveyFleets.PICKET_RING * c.body_r
	return spot.lerp(spot.normalized() * rest, q)


## The clash fight `f` makes on the survey's board (null when its body is not on it), `px` scene
## units a pixel.
func clash_of(survey: Survey, f: Survey.Fight, px: float) -> Clash:
	var bodies := board(survey.tier)
	if f.body >= bodies.size():
		return null
	var c := Clash.new()
	c.f = f
	c.at = survey.position(f.body)
	c.body_r = bodies[f.body].radius()
	c.unit = maxf(c.body_r, UNIT_PX * px)
	var from := survey.position(f.from) - c.at if f.from >= 0 and f.from != f.body else Vector2.ZERO
	c.heading = from.angle() if from.length_squared() > 1e-8 else f.body * 2.39996
	var per := Survey.SPECK[survey.tier]
	c.ships.assign([fight_ships(f.ours_in, f.ours_out, per), fight_ships(f.theirs_in, f.theirs_out, per)])
	c.loser.assign([not f.won, f.won])
	return c


## A cheap repeatable roll in 0..1 for the volleys.
static func _roll(a: float, b: int, c: int) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453, 1.0)


## Draws every live fight: its ships into `ours` / `theirs` (the fleets' and pickets' specks), the
## body's old tint, ⚠ and ticking counts while it plays, the stamp after, and the bolts, pops and debris.
func _show_fights(survey: Survey, px: float, ours: Array[SurveyFleets.Speck], theirs: Array[SurveyFleets.Speck]) -> void:
	var flashes := _flashes.multimesh
	var lit: Array[int] = [0]
	var bodies := board(survey.tier)
	for f in _fights:
		var c := clash_of(survey, f, px)
		if c == null:
			continue
		var planet := bodies[f.body]
		var k := fight_k(f, survey.time)
		if k >= 1.0:
			planet.show_alert(false)  # The result is on the body's fight card (TelescopeView), not on the map.
			continue
		planet.show_state(owner_before(f), 0.0)
		planet.show_done(false)
		planet.show_count(Num.big(floorf(fight_count(f, survey.time))))
		var rivals := Num.big(ceilf(rival_count(f, survey.time)))
		planet.show_alert(not f.raid, tr("RAID %s") % rivals if f.raid else rivals)
		var alive: Array[int] = []
		for side in 2:
			var ships := c.ships[side]
			var down := ships_down(ships, c.loser[side], k)
			var pops := ships.x - ships.y - routed(ships, c.loser[side])
			alive.append(ships.x - down)
			var speck := SurveyFleets.Speck.new(c.at, c.at, 0.5, 0.0)
			for i in ships.x - down:
				var here := ship_spot(c, side, i, survey.time)
				var ahead := ship_spot(c, side, i, survey.time + 0.03) - here
				speck.placed.append(SurveyFleets.ship(_lifted(c.at + here), Vector3(ahead.x, 0.0, ahead.y), px))
			if not speck.placed.is_empty():
				(theirs if side == 1 else ours).append(speck)
			# Each pop: a bolt from the other side lands on the victim, it flashes, its debris drifts off.
			var ink := FLASH_THEIRS if side == 1 else FLASH_OURS
			var foe_ink := FLASH_OURS if side == 1 else FLASH_THEIRS
			for m in pops:
				var when := f.at + FIGHT_TIME * lerpf(POP_START, CLASH_END, float(m + 1) / pops)
				var victim := ships.x - 1 - m
				var age := survey.time - when
				var foes := c.ships[1 - side].x - ships_down(c.ships[1 - side], c.loser[1 - side], fight_k(f, when))
				if age >= -KILL_LEAD and age < 0.0 and foes > 0:
					var shooter := ship_spot(c, 1 - side, m % foes, survey.time)
					var target := ship_spot(c, side, victim, survey.time)
					_bolt(flashes, lit, c.at + shooter, c.at + target, 1.0 + age / KILL_LEAD, foe_ink, px)
				if age < 0.0 or age >= DEBRIS_TIME:
					continue
				var spot := ship_spot(c, side, victim, when)
				if age < FLASH_TIME:
					var grow := age / FLASH_TIME
					_dot(flashes, lit, c.at + spot, FLASH_PX * px * (0.35 + 0.65 * grow), Color(ink, 1.0 - grow))
				for d in 2:
					var drift := spot.normalized().rotated(0.6 * (d * 2 - 1)) * c.unit * 0.9 * (age / DEBRIS_TIME)
					_dot(flashes, lit, c.at + spot + drift, DEBRIS_PX * px, Color(ink.darkened(0.2), 0.8 * (1.0 - age / DEBRIS_TIME)))
		# The volleys: both sides trade bolts while both still stand.
		if k < CONTACT or k > CLASH_END + 0.04 or alive[0] == 0 or alive[1] == 0:
			continue
		var t := survey.time - f.at
		var tick := floori(t / TRACER_TICK)
		var phase := fmod(t, TRACER_TICK) / TRACER_TICK
		for s in mini(TRACERS, 2 * mini(alive[0], alive[1])):
			var side := s % 2
			var from := ship_spot(c, side, floori(_roll(f.at, tick, s) * alive[side]), survey.time)
			var to := ship_spot(c, 1 - side, floori(_roll(f.at, tick, s + 17) * alive[1 - side]), survey.time)
			_bolt(flashes, lit, c.at + from, c.at + to, phase, FLASH_THEIRS if side == 1 else FLASH_OURS, px)
	flashes.visible_instance_count = lit[0]


static func _lifted(at: Vector2) -> Vector3:
	return Vector3(at.x, SurveyFleets.LIFT, at.y)


## A round flash `size` across at `at` (board plane) into the next free instance of `flashes`.
static func _dot(flashes: MultiMesh, lit: Array[int], at: Vector2, size: float, ink: Color) -> void:
	if lit[0] >= flashes.instance_count:
		return
	flashes.set_instance_transform(lit[0], Transform3D(Basis.from_scale(Vector3.ONE * size), _lifted(at)))
	flashes.set_instance_color(lit[0], ink)
	lit[0] += 1


## A tracer bolt `phase` (0..1) of the way from `from` to `to`: a thin streak along the shot.
static func _bolt(flashes: MultiMesh, lit: Array[int], from: Vector2, to: Vector2, phase: float, ink: Color, px: float) -> void:
	if lit[0] >= flashes.instance_count or from.distance_squared_to(to) < 1e-8:
		return
	var at := from.lerp(to, clampf(phase, 0.0, 1.0))
	var ahead := Vector3(to.x - from.x, 0.0, to.y - from.y)
	var look := Basis.looking_at(ahead).scaled_local(Vector3(TRACER_WIDTH_PX * px, TRACER_WIDTH_PX * px, TRACER_PX * px))
	flashes.set_instance_transform(lit[0], Transform3D(look, _lifted(at)))
	flashes.set_instance_color(lit[0], Color(ink, 0.95))
	lit[0] += 1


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
## The servo whine, the charge hum and the beam's buzz loop while the station turns / charges / fires and
## stop LOOP_HOLD s after the last frame that did (a frame with no step between two that turn does not cut them).
const LOOP_HOLD := 0.15
## The charge hum comes in only from this share of the charge on (its last seconds: the whole charge
## is a minute or more, and a hum that long droned on; user 2026-12-21), its pitch rising CHARGE_PITCH
## from there to full, toward the beam's buzz.
const CHARGE_HUM_FROM := 0.85
const CHARGE_PITCH := Vector2(0.55, 0.8)
## The commissioning hum fades this far over the OPEN_SECONDS after the leaves open, then stops.
const REVEAL_HUM_FADE_DB := 40.0
var _servo_left := 0.0
var _buzz_left := 0.0
var _charge_left := 0.0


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


## The heading (Survey.station_yaw's and HeadOffice.set_yaw's sense: 0 points the barrel along -Z)
## that aims at offset `at` from the station.
static func heading_to(at: Vector3) -> float:
	return atan2(-at.x, -at.z)


## Commissioning, the first time UNIVERSE shows the station up (TelescopeView, once): it flies in built
## from FLY_FROM over FLY_SECONDS, then the leaves open once over OPEN_SECONDS and the reveal plays. The
## Survey fires the first directive.
func commission() -> void:
	station.set_open(0.0)
	if _opening != null:
		_opening.kill()
	station.position = _station_home + FLY_FROM
	_opening = create_tween()
	_opening.tween_property(station, "position", _station_home, FLY_SECONDS) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_opening.tween_method(station.set_open, 0.0, 1.0, HeadOffice.OPEN_SECONDS) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_reveal.play()
	# The hum's file loops (the ending holds it): here it holds while the leaves open, then fades and stops.
	if _hum_fade != null:
		_hum_fade.kill()
	_reveal_hum.volume_db = _hum_db
	_reveal_hum.play()
	_hum_fade = create_tween()
	_hum_fade.tween_property(_reveal_hum, "volume_db", _hum_db - REVEAL_HUM_FADE_DB, HeadOffice.OPEN_SECONDS) \
			.set_delay(FLY_SECONDS + HeadOffice.OPEN_SECONDS)
	_hum_fade.tween_callback(func() -> void:
		_reveal_hum.stop()
		_reveal_hum.volume_db = _hum_db)


func commissioning() -> bool:
	return _opening != null and _opening.is_running()


func _sync_station(survey: Survey) -> void:
	if finale:  # FINAL DIRECTIVE: the finale turns the station, not the Survey.
		_sync_finale(get_process_delta_time())
		show_queue([])
		return
	show_station(survey.station_yaw, survey.charge_fraction(), survey.station_firing, survey.beam_target,
			SurveyTree.level(survey.save, "open_door") > 0, get_process_delta_time())
	var preview := hovered.index if hovered != null and survey.eligible(hovered.index) \
			and not hovered.index in survey.station_queue and survey.station_queue.size() < Survey.QUEUE else -1
	show_queue(Array(survey.station_queue), preview)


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
	if charging and charge >= CHARGE_HUM_FROM:
		_charge_left = LOOP_HOLD
		_charge_sound.pitch_scale = lerpf(CHARGE_PITCH.x, CHARGE_PITCH.y, inverse_lerp(CHARGE_HUM_FROM, 1.0, charge))
	_was_firing = firing
	if commissioning():
		return
	var rest := maxf(HeadOffice.DOOR_AMOUNT if door else 0.0, 1.0 if firing else clampf(charge, 0.0, 1.0))
	station.set_open(move_toward(station.open_amount, rest, LEAF_EASE * delta))


## Puts the numbered tags 1-3 on the clusters queued for a directive, in queue order; the next free tag
## stands faint on cluster `preview` (hovered, a directive can go there: a click puts it there for good).
const PREVIEW_FADE := 0.55


func show_queue(queue: Array, preview := -1) -> void:
	var clusters := board(2)
	for k in _queue_tags.size():
		var tag := _queue_tags[k]
		var i := int(queue[k]) if k < queue.size() else preview if k == queue.size() else -1
		tag.visible = i >= 0 and i < clusters.size()
		tag.transparency = PREVIEW_FADE if k >= queue.size() else 0.0
		if tag.visible:
			tag.position = tier_node(2).to_local(clusters[i].centre())


## The queue tag standing faint on a hovered cluster (show_queue's preview), or -1.
func queue_preview() -> int:
	for k in _queue_tags.size():
		if _queue_tags[k].visible and _queue_tags[k].transparency > 0.0:
			return k
	return -1


# ---------------------------------------------------------------- FINAL DIRECTIVE (slice 4)
## FINAL DIRECTIVE: HOME MARKET (research/chapter4-survey.md §6): the camera eases in on LOCAL GROUP,
## the station turns to face it at FINALE_TURN whatever the STRATEGIC PIVOT level (an echo of chapter
## 5's gun turning on the player: slow, fixed), then tips its barrel up at the same rate until it looks
## down the camera's line, charges (TelescopeView sets finale_charge) and fires at the camera
## (finale_firing). While `finale` runs it takes over from the Survey's station_yaw. Slower than
## the station in play (Survey.turn_rate, 12 degrees/s): the turn is felt.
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
