class_name Survey
extends RefCounted
## THE SURVEY (research/chapter4-survey.md §3, research/survey-interface-contract.md): the board seen
## through the telescope after the rocket launch, a Galcon board run as a pure sim. Owned bodies build
## drones, drones fly between bodies and convert grey ones. TelescopeView holds the one Survey,
## `load_from(save)` and `load_board(planets)` once, then `step(delta)` every frame, also with the view
## closed. Universe reads `angle`, `owner`, `progress` and `fleets` to draw it. Numbers come from
## tools/survey_sim.py (tuned by `pace.py check`): change them only together with the sim.
## Slice 1 builds the SYSTEM tier only. GALAXY and UNIVERSE (lanes, walkouts, UNAFFILIATED, the
## station) plug in at the marked seams.

## A body converts: its index on the board. The capture beat and the boss reports hang off it.
signal captured(index: int)
## The tier sealed (can_seal): it files itself, no dial. Slice 2 turns the board to the next tier here.
signal tier_sealed(tier: int)

const GREY := 0
const OURS := 1
const UNAFFILIATED := 2  # GALAXY on: walkers picket grey bodies. Nothing turns it on in SYSTEM.

## Drones/s an owned body builds per point of its r0, and resistance a drone takes off per second.
const BUILD := 0.004
const CONVERT := 0.25
## Board widths a drone flies per second at base (12.5 s across).
const SPEED := 0.08
## A hand send: half of the body's whole drones, never less than one.
const SHARE := 0.5
## STANDING ORDERS: every AUTO_PERIOD s (ROUTINE DISPATCH ×0.8 a step), each body without a hand order
## for AUTO_IDLE s sends SHARE (DELEGATED AUTHORITY ×1.25 a step).
const AUTO_PERIOD := 5.0
const AUTO_IDLE := 15.0
## With under one drone and nothing building for this long, one drone leaves home free.
const FREE_DRONE := 10.0
## A tier seals at this share of the board's nodes OURS (and the boss OURS), and files itself.
const FILE_SHARE := 0.75
## The sim turns orbits at this share of the authored orbit_speed.
const ORBIT_SCALE := 0.25
## Per tier: twice the largest top-level orbit distance (SYSTEM: Pluto's 47). Flights are measured in it.
const BOARD_WIDTH: Array[float] = [94.0]
## The largest normal UNIVERSE cluster's r0: nothing builds faster than it (a signed-off holding).
const TOP_R0 := 1.34217728e52  # 1e17 · 20^27
const UNIVERSE_TOTAL := 1.0e30
## Per tier: how many sim drones one speck stands for (tools/survey_sim.py SPECK).
const SPECK: Array[int] = [1, 5, 25]
## The stages, by tier (the slip's stage line).
const TIERS: Array[String] = ["SYSTEM", "GALAXY", "UNIVERSE"]

## A board's bodies come from its Planets (load_board: mass, r0, lanes, title, orbits); the scene is
## the one source. Index 0 is home, and the boss is always the last index on a board (boss(): THE SUN
## on SYSTEM). SYSTEM by index: 0 EARTH, 1 THE MOON, 2 MERCURY, 3 MARS, 4 PLUTO, 5 GANYMEDE, 6 TITAN,
## 7 VENUS, 8 URANUS, 9 NEPTUNE, 10 SATURN, 11 JUPITER, 12 THE SUN.
## The card that makes a SYSTEM body a target (none: from the start).
const SYSTEM_GATE := {4: "extended_survey", 8: "extended_survey", 9: "extended_survey", 12: "rezone_sun"}
## REZONE THE SUN: conversion on the boss ×2.
const SUN_CONVERT := 2.0
## Why a send was refused (`refused`, the slip's words).
const OUT_OF_SCOPE := "OUT OF SCOPE"
const NO_STAFF := "NO STAFF ON SITE"

## Desk cards the sim reads (UpgradeDesk.CARDS, stamped).
const CARD_DRONE := "survey_drone"
const CARD_REPLICATION := "replication_clause"
const CARD_ORDERS := "standing_orders"
const CARD_TARGETING := "targeting"
const CARD_SUN := "rezone_sun"


## A swarm in flight. Drawn from `start_at` (board position at the send) toward the target's live
## position; it lands at `arrive` (sim seconds).
class Fleet:
	var source: int
	var target: int
	var count: float
	var start_at: Vector2
	var sent: float
	var arrive: float
	var hand: bool
	## Drone 1 rides in it (EMPLOYEE OF THE MONTH's tag and trail follow it).
	var drone_1: bool


var save: SaveGame
var tier := 0
## Sim seconds since the board opened: positions derive from it.
var time := 0.0
## Per node, by index: GREY / OURS / UNAFFILIATED, resistance left, drones on site (floats; sends floor
## them), and the sim time of its last hand order (STANDING ORDERS leaves it alone for AUTO_IDLE s).
var owner := PackedByteArray()
var resist := PackedFloat64Array()
var drones := PackedFloat64Array()
var hand_at := PackedFloat64Array()
var fleets: Array[Fleet] = []
var auto_next := AUTO_PERIOD
## Seconds with under one drone and nothing building (the free drone's clock).
var idle := 0.0
## Orbits, from the tier's Planets (load_orbits): distance, rad/s (already × ORBIT_SCALE), the authored
## phase (rotation.y) and the parent's index (-1: top level). Not saved: the scene is the source.
var orbit_distance := PackedFloat64Array()
var orbit_speed := PackedFloat64Array()
var orbit_phase := PackedFloat64Array()
var orbit_parent := PackedInt32Array()
## The board's bodies, from its Planets (load_board): real Earth masses, authored resistance, lanes
## (empty on SYSTEM: all neighbours) and names. Not saved: the scene is the source.
var board_mass := PackedFloat64Array()
var board_r0 := PackedFloat64Array()
var board_lanes: Array[PackedInt32Array] = []
var board_title := PackedStringArray()
## Why the last send was refused (OUT_OF_SCOPE, NO_STAFF; "" when it went or there is nothing to say).
var refused := ""
## Where Drone 1 waits (a body's index; -1 while it flies). Not saved: flights land home on load.
var drone_1 := 0
## The current tier has sealed (tier_sealed went out). Not saved: a loaded sealed board seals again.
var sealed := false


# ---------------------------------------------------------------- the save

## Picks up the board from `save` (empty arrays: not started yet, it starts at the first step after the
## launch). Drones that were in flight at the save land at home.
func load_from(data: SaveGame) -> void:
	save = data
	tier = data.survey_tier
	time = data.survey_time
	owner = data.survey_owner.duplicate()
	resist = data.survey_resist.duplicate()
	drones = data.survey_drones.duplicate()
	hand_at = data.survey_hand_at.duplicate()
	auto_next = data.survey_auto_next
	idle = data.survey_idle
	fleets.clear()
	if started():
		drones[0] += data.survey_away
	data.survey_away = 0.0


## Writes the board into `to` (step does it every tick, so no copies: `to` holds the live arrays, and
## load_from copies them back out). Flights are kept only as a total, which lands at home on load.
func write(to: SaveGame) -> void:
	to.survey_tier = tier
	to.survey_time = time
	to.survey_owner = owner
	to.survey_resist = resist
	to.survey_drones = drones
	to.survey_hand_at = hand_at
	to.survey_auto_next = auto_next
	to.survey_idle = idle
	var away := 0.0
	for f in fleets:
		away += f.count
	to.survey_away = away
	to.universe_owned = maxf(to.universe_owned, owned_percent())


func started() -> bool:
	return not owner.is_empty()


# ---------------------------------------------------------------- multipliers (statics for the tree and the cards)

static func stamped(of: SaveGame, card: String) -> bool:
	return card in of.stamped


## The SURVEY tree's steps (SurveyTree.STEP, the one place they live): FLEET EXPANSION builds faster,
## HOSTILE ONBOARDING converts faster, EXPEDITED TRANSIT flies faster.
static func build_mult(of: SaveGame) -> float:
	return SurveyTree.mult(of, "fleet")


static func conversion_mult(of: SaveGame) -> float:
	return SurveyTree.mult(of, "onboard")


static func speed_mult(of: SaveGame) -> float:
	return SurveyTree.mult(of, "transit")


## ROUTINE DISPATCH: the autopilot's period ×0.8 a step.
static func auto_period(of: SaveGame) -> float:
	return AUTO_PERIOD * SurveyTree.mult(of, "dispatch")


## DELEGATED AUTHORITY: the share the autopilot sends (50 → 62.5 → 78%).
static func auto_share(of: SaveGame) -> float:
	return SHARE * SurveyTree.mult(of, "delegate")


## Drones/s an owned body with authored resistance `resistance` builds (0 before SELF-REPLICATION CLAUSE).
static func build_rate(of: SaveGame, resistance: float) -> float:
	if not stamped(of, CARD_REPLICATION):
		return 0.0
	return BUILD * minf(resistance, TOP_R0) * build_mult(of)


## The tape's places for a universe share `pct` (%): log10 of the converted Earths, 0 at the launch
## (Earth alone), 30 at 100%. Every survey card and tree gate is one of these.
static func tape_places(pct: float) -> float:
	return log(maxf(pct * 1e28, 1.0)) / log(10.0)


# ---------------------------------------------------------------- the board

func mass(i: int) -> float:
	return board_mass[i]


func r0(i: int) -> float:
	return board_r0[i]


func size() -> int:
	return board_r0.size()


## The boss: the last index on every board (THE SUN on SYSTEM). The seal needs it, REZONE THE SUN
## speeds conversion on it.
func boss() -> int:
	return size() - 1


## Takes the tier's bodies from its Planets (`planets[i]` has index i): mass, r0, lanes and name, and
## their orbits (load_orbits).
func load_board(planets: Array) -> void:
	var mass_of := PackedFloat64Array()
	var r0_of := PackedFloat64Array()
	var lanes: Array[PackedInt32Array] = []
	var titles := PackedStringArray()
	for p: Planet in planets:
		mass_of.append(p.mass)
		r0_of.append(p.r0)
		lanes.append(PackedInt32Array(p.lanes))
		titles.append(p.title)
	set_board(mass_of, r0_of, lanes, titles)
	load_orbits(planets)


## The board as plain numbers (tests, and load_board).
func set_board(mass_of: PackedFloat64Array, r0_of: PackedFloat64Array, lanes: Array[PackedInt32Array] = [],
		titles := PackedStringArray()) -> void:
	board_mass = mass_of
	board_r0 = r0_of
	board_lanes = lanes
	board_title = titles


## How far a grey body is converted (OURS 1, GREY 1 − r/r0, UNAFFILIATED 0).
func progress(i: int) -> float:
	if owner[i] == OURS:
		return 1.0
	if owner[i] == UNAFFILIATED:
		return 0.0
	return clampf(1.0 - resist[i] / r0(i), 0.0, 1.0)


## Converted Earths: Σ mass · progress. Partial conversion counts.
func converted() -> float:
	var total := 0.0
	for i in owner.size():
		total += mass(i) * progress(i)
	return total


## The share of the universe converted, in percent (save.universe_owned keeps its high-water mark).
func owned_percent() -> float:
	return 100.0 * converted() / UNIVERSE_TOTAL


## Our drones: garrisons plus flights.
func fleet_total() -> float:
	var total := 0.0
	for i in owner.size():
		if owner[i] != UNAFFILIATED:
			total += drones[i]
	for f in fleets:
		total += f.count
	return total


## Whether `target` can be sent to from `source` now: not the sender, and its card is stamped. SYSTEM
## has no lanes: every body neighbours every other. (GALAXY: lanes and routing through OURS nodes.)
func reachable(source: int, target: int) -> bool:
	if save == null or source == target:
		return false
	return tier != 0 or not SYSTEM_GATE.has(target) or stamped(save, SYSTEM_GATE[target])


## The tier seals: at least 75% of the nodes OURS and the boss OURS.
## (GALAXY: also no grievance older than 60 s.)
func can_seal() -> bool:
	if not started():
		return false
	return owner.count(OURS) >= seal_needs() and owner[boss()] == OURS


## How many nodes the seal needs OURS (75% of the board, rounded up).
func seal_needs() -> int:
	return ceili(FILE_SHARE * size() - 1e-9)


## Opens board `new_tier` fresh: home OURS with `carried` drones (the fleet carried over from the last
## tier; 0 on the first board), everything else GREY.
func _start(new_tier: int, carried := 0.0) -> void:
	var n := size()
	tier = new_tier
	time = 0.0
	owner.resize(n)
	owner.fill(GREY)
	owner[0] = OURS
	resist = board_r0.duplicate()
	resist[0] = 0.0
	drones.resize(n)
	drones.fill(0.0)
	drones[0] = carried
	drone_1 = 0
	sealed = false
	hand_at.resize(n)
	hand_at.fill(-AUTO_IDLE)
	fleets.clear()
	auto_next = AUTO_PERIOD
	idle = 0.0


# ---------------------------------------------------------------- positions

## Takes the orbits from the tier's Planets, `planets[i]` being the body with index i: distance,
## orbit_speed, the authored phase rotation.y, and the parent = the nearest Planet ancestor in the list.
func load_orbits(planets: Array) -> void:
	var distance := PackedFloat64Array()
	var speed := PackedFloat64Array()
	var phase := PackedFloat64Array()
	var parent := PackedInt32Array()
	for p: Planet in planets:
		distance.append(p.distance)
		speed.append(p.orbit_speed)
		phase.append(p.rotation.y)
		var up := p.get_parent()
		while up != null and not (up is Planet and planets.has(up)):
			up = up.get_parent()
		parent.append(planets.find(up) if up != null else -1)
	set_orbits(distance, speed, phase, parent)


## The orbits as plain numbers (authored speeds: the sim scales them by ORBIT_SCALE).
func set_orbits(distance: PackedFloat64Array, speed: PackedFloat64Array, phase: PackedFloat64Array,
		parent: PackedInt32Array) -> void:
	orbit_distance = distance
	orbit_speed = PackedFloat64Array()
	for s in speed:
		orbit_speed.append(s * ORBIT_SCALE)
	orbit_phase = phase
	orbit_parent = parent


## Body i's orbit angle about its parent (what Planet.set_angle takes: its rotation.y).
func angle(i: int) -> float:
	if i >= orbit_phase.size():
		return 0.0
	return orbit_phase[i] + orbit_speed[i] * time


## Body i's position on the board plane (x, z in scene units), composed through its parent: a moon
## hangs off its planet's Body, which carries the planet's turn.
func position(i: int) -> Vector2:
	if i >= orbit_distance.size():
		return Vector2.ZERO
	var turn := _turn(i)
	var at := Vector2(cos(turn), -sin(turn)) * orbit_distance[i]
	return at + position(orbit_parent[i]) if orbit_parent[i] >= 0 else at


func _turn(i: int) -> float:
	return angle(i) + (_turn(orbit_parent[i]) if orbit_parent[i] >= 0 else 0.0)


## Seconds a send from a to b takes now: the straight line at the send (the bodies keep turning).
func flight_time(a: int, b: int) -> float:
	var widths := position(a).distance_to(position(b)) / BOARD_WIDTH[tier]
	return widths / (SPEED * speed_mult(save))


# ---------------------------------------------------------------- sends

## Sends from owned body `source` to `target`: floor(floor(drones) · share), never less than one.
## Refused (false) with under one drone (`refused` NO_STAFF), to a target not reachable (OUT_OF_SCOPE),
## or silently to itself or from a body not ours. Drone 1 always goes with a send from where it waits.
func send(source: int, target: int, share := SHARE, hand := true) -> bool:
	refused = ""
	if not started() or source == target or owner[source] != OURS:
		return false
	if not reachable(source, target):
		refused = OUT_OF_SCOPE
		return false
	if drones[source] < 1.0:
		refused = NO_STAFF
		return false
	var count := maxf(1.0, floorf(floorf(drones[source]) * share))
	drones[source] -= count
	var f := Fleet.new()
	f.source = source
	f.target = target
	f.count = count
	f.start_at = position(source)
	f.sent = time
	f.arrive = time + flight_time(source, target)
	f.hand = hand
	f.drone_1 = source == drone_1
	if f.drone_1:
		drone_1 = -1
	fleets.append(f)
	if hand:
		hand_at[source] = time
	return true


# ---------------------------------------------------------------- the step

## One tick of `dt` seconds. Nothing before the launch; the board opens at the first step after it.
func step(dt: float) -> void:
	if save == null or not save.rocket_launched or size() == 0:
		return
	if not started():
		_start(tier)
	time += dt
	if not save.survey_payload and stamped(save, CARD_DRONE):  # LAUNCH PAYLOAD: Drone 1 waits at Earth.
		save.survey_payload = true
		drones[0] += 1.0
	_land()
	_build_and_convert(dt)
	_free_drone(dt)
	if not sealed and can_seal():  # The tiers go up by themselves, one way (slice 2: the GALAXY turn).
		sealed = true
		tier_sealed.emit(tier)
	if stamped(save, CARD_ORDERS) and time >= auto_next:
		auto_next = time + auto_period(save)
		_autopilot()
	write(save)


func _land() -> void:
	for k in range(fleets.size() - 1, -1, -1):
		var f := fleets[k]
		if f.arrive > time:
			continue
		fleets.remove_at(k)
		if f.drone_1:
			drone_1 = f.target
		drones[f.target] += f.count  # Grey: it starts converting. Ours: it joins the garrison. (GALAXY: a clash at UNAFFILIATED.)


func _build_and_convert(dt: float) -> void:
	var rate := CONVERT * conversion_mult(save)
	for i in owner.size():
		if owner[i] == OURS:
			var built := build_rate(save, r0(i)) * dt
			drones[i] += built
			save.drones_built += built
		elif owner[i] == GREY and drones[i] > 0.0:
			resist[i] -= drones[i] * rate * (SUN_CONVERT if i == boss() and stamped(save, CARD_SUN) else 1.0) * dt
			if resist[i] <= 0.0:  # The drones are not used up: they stay as its garrison.
				resist[i] = 0.0
				owner[i] = OURS
				save.bodies_converted += 1
				captured.emit(i)


func _free_drone(dt: float) -> void:
	if save.survey_payload and fleet_total() < 1.0 and not stamped(save, CARD_REPLICATION):
		idle += dt
		if idle >= FREE_DRONE:
			idle = 0.0
			drones[0] += 1.0
			save.replacements += 1
	else:
		idle = 0.0


## STANDING ORDERS: each owned body idle for AUTO_IDLE s sends its share to the nearest reachable grey
## body (the weakest one after PERFORMANCE-BASED TARGETING). (GALAXY: a grievance it can beat first.)
func _autopilot() -> void:
	var share := auto_share(save)
	var weakest := stamped(save, CARD_TARGETING)
	for i in owner.size():
		if owner[i] != OURS or drones[i] < 1.0 or time - hand_at[i] < AUTO_IDLE:
			continue
		var best := -1
		for j in owner.size():
			if owner[j] != GREY or not reachable(i, j):
				continue
			if best < 0 or _better(i, j, best, weakest):
				best = j
		if best >= 0:
			send(i, best, share, false)


## Whether target j beats target k for a send from i: least resistance, or nearest (then least resistance).
func _better(i: int, j: int, k: int, weakest: bool) -> bool:
	if weakest:
		return resist[j] < resist[k]
	var tj := flight_time(i, j)
	var tk := flight_time(i, k)
	return tj < tk or (tj == tk and resist[j] < resist[k])
