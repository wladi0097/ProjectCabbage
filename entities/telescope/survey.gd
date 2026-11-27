class_name Survey
extends RefCounted
## THE SURVEY (research/chapter4-survey.md §3, research/survey-interface-contract.md): the board seen
## through the telescope after the rocket launch, a Galcon board run as a pure sim. Owned bodies build
## drones, drones fly between bodies and convert grey ones. TelescopeView holds the one Survey,
## `load_from(save)` once, then `step(delta)` every frame, also with the view closed. Universe reads
## `angle`, `owner`, `progress` and `fleets` to draw it. Numbers come from tools/survey_sim.py (tuned by
## `pace.py check`): change them only together with the sim.
## Slice 1 builds the SYSTEM tier only. GALAXY and UNIVERSE (lanes, walkouts, UNAFFILIATED, the
## station) plug in at the marked seams.

## A body converts: its index on the board. The capture beat and the boss reports hang off it.
signal captured(index: int)

const GREY := 0
const OURS := 1
const UNAFFILIATED := 2  # GALAXY on: walkers picket grey bodies. Nothing turns it on in SYSTEM.

## Drones/s an owned body builds per point of its r0, and resistance a drone takes off per second.
const BUILD := 0.004
const CONVERT := 0.25
## Each SURVEY tree step multiplies its stat by this (+25%, the felt rule).
const STEP := 1.25
## Board widths a drone flies per second at base (12.5 s across).
const SPEED := 0.08
## A hand send: half of the body's whole drones, never less than one.
const SHARE := 0.5
## STANDING ORDERS: every AUTO_PERIOD s (ROUTINE DISPATCH ×0.8 a step), each body without a hand order
## for AUTO_IDLE s sends AUTO_SHARES[DELEGATED AUTHORITY level].
const AUTO_PERIOD := 5.0
const AUTO_IDLE := 15.0
const AUTO_SHARES: Array[float] = [0.5, 0.625, 0.78]
## With under one drone and nothing building for this long, one drone leaves home free.
const FREE_DRONE := 10.0
## The dial's seal breaks at this share of the board's nodes OURS (and the boss OURS).
const FILE_SHARE := 0.75
## The sim turns orbits at this share of the authored orbit_speed.
const ORBIT_SCALE := 0.25
## Per tier: twice the largest top-level orbit distance (SYSTEM: Pluto's 47). Flights are measured in it.
const BOARD_WIDTH: Array[float] = [94.0]
## The largest normal UNIVERSE cluster's r0: nothing builds faster than it (a signed-off holding).
const TOP_R0 := 1.34217728e52  # 1e17 · 20^27
const UNIVERSE_TOTAL := 1.0e30
const SYSTEM_TOTAL := 333450.0

## SYSTEM, by board index (the Planet's `index`): 0 EARTH (home), 1 THE MOON, 2 MERCURY, 3 MARS,
## 4 PLUTO, 5 GANYMEDE, 6 TITAN, 7 VENUS, 8 URANUS, 9 NEPTUNE, 10 SATURN, 11 JUPITER, 12 THE SUN (the
## boss, last). Real masses in Earths (the Sun absorbs the rest so the board sums to SYSTEM_TOTAL) and
## the authored resistance (contract §2.2).
const SYSTEM_MASS: Array[float] = [1.0, 0.0123, 0.0553, 0.107, 0.0022, 0.0248, 0.0225, 0.815, 14.5,
		17.1, 95.2, 317.8, 333003.3609]
const SYSTEM_R0: Array[float] = [100.0, 1.25, 5.0, 15.0, 50.0, 150.0, 150.0, 500.0, 1500.0, 1800.0,
		6000.0, 20000.0, 150000.0]
## The card that makes a body a target (none: from the start).
const SYSTEM_GATE := {4: "extended_survey", 8: "extended_survey", 9: "extended_survey", 12: "rezone_sun"}
const SUN := 12
## REZONE THE SUN: conversion on the Sun ×2.
const SUN_CONVERT := 2.0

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


## Writes the board into `to` (step does it every tick). Flights are kept only as a total, which lands
## at home on load.
func write(to: SaveGame) -> void:
	to.survey_tier = tier
	to.survey_time = time
	to.survey_owner = owner.duplicate()
	to.survey_resist = resist.duplicate()
	to.survey_drones = drones.duplicate()
	to.survey_hand_at = hand_at.duplicate()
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

## A SURVEY tree node's level (`save.survey_tree`, id → level; 0 while the tree is not built).
static func level(of: SaveGame, id: String) -> int:
	var tree: Variant = of.get("survey_tree")
	return int(tree.get(id, 0)) if tree is Dictionary else 0


static func stamped(of: SaveGame, card: String) -> bool:
	return card in of.stamped


## FLEET EXPANSION: drone building ×1.25 a step.
static func build_mult(of: SaveGame) -> float:
	return pow(STEP, level(of, "fleet"))


## HOSTILE ONBOARDING: conversion ×1.25 a step.
static func conversion_mult(of: SaveGame) -> float:
	return pow(STEP, level(of, "onboard"))


## EXPEDITED TRANSIT: flight speed ×1.25 a step.
static func speed_mult(of: SaveGame) -> float:
	return pow(STEP, level(of, "transit"))


## ROUTINE DISPATCH: the autopilot's period ×0.8 a step.
static func auto_period(of: SaveGame) -> float:
	return AUTO_PERIOD * pow(0.8, level(of, "dispatch"))


## DELEGATED AUTHORITY: the share the autopilot sends.
static func auto_share(of: SaveGame) -> float:
	return AUTO_SHARES[mini(level(of, "delegate"), AUTO_SHARES.size() - 1)]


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
	return SYSTEM_MASS[i]


func r0(i: int) -> float:
	return SYSTEM_R0[i]


func size() -> int:
	return SYSTEM_R0.size()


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


## Whether body `i` can be sent to now: not the sender, and its card is stamped. SYSTEM has no lanes:
## every body neighbours every other. (GALAXY: lanes and routing through OURS nodes.)
func reachable(i: int) -> bool:
	return save != null and (not SYSTEM_GATE.has(i) or stamped(save, SYSTEM_GATE[i]))


## The dial's seal can break: at least 75% of the nodes OURS and the boss (the Sun) OURS.
## (GALAXY: also no grievance older than 60 s.)
func can_seal() -> bool:
	if not started():
		return false
	var ours := owner.count(OURS)
	return ours >= FILE_SHARE * owner.size() and owner[owner.size() - 1] == OURS


func _start() -> void:
	var n := size()
	tier = 0
	time = 0.0
	owner.resize(n)
	owner.fill(GREY)
	owner[0] = OURS
	resist = PackedFloat64Array(SYSTEM_R0)
	resist[0] = 0.0
	drones.resize(n)
	drones.fill(0.0)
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
		while up != null and not planets.has(up):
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
## Refused (false) with under one drone, from a body not ours, or to a target not reachable.
func send(source: int, target: int, share := SHARE, hand := true) -> bool:
	if not started() or source == target or owner[source] != OURS or drones[source] < 1.0 or not reachable(target):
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
	fleets.append(f)
	if hand:
		hand_at[source] = time
	return true


# ---------------------------------------------------------------- the step

## One tick of `dt` seconds. Nothing before the launch; the board opens at the first step after it.
func step(dt: float) -> void:
	if save == null or not save.rocket_launched:
		return
	if not started():
		_start()
	time += dt
	if not save.survey_payload and stamped(save, CARD_DRONE):  # LAUNCH PAYLOAD: Drone 1 waits at Earth.
		save.survey_payload = true
		drones[0] += 1.0
	_land()
	_build_and_convert(dt)
	_free_drone(dt)
	if stamped(save, CARD_ORDERS) and time >= auto_next:
		auto_next = time + auto_period(save)
		_autopilot()
	write(save)


func _land() -> void:
	for f: Fleet in fleets.duplicate():
		if f.arrive > time:
			continue
		fleets.erase(f)
		drones[f.target] += f.count  # Grey: it starts converting. Ours: it joins the garrison. (GALAXY: a clash at UNAFFILIATED.)


func _build_and_convert(dt: float) -> void:
	var rate := CONVERT * conversion_mult(save)
	for i in owner.size():
		if owner[i] == OURS:
			var built := build_rate(save, r0(i)) * dt
			drones[i] += built
			save.drones_built += built
		elif owner[i] == GREY and drones[i] > 0.0:
			resist[i] -= drones[i] * rate * (SUN_CONVERT if i == SUN and stamped(save, CARD_SUN) else 1.0) * dt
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
			if owner[j] != GREY or not reachable(j):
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
