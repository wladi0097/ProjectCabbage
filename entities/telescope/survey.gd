class_name Survey
extends RefCounted
## THE SURVEY (research/chapter4-survey.md §3, research/survey-interface-contract.md): the board seen
## through the telescope after the rocket launch, a Galcon board run as a pure sim. Owned bodies build
## drones, drones fly between bodies and convert grey ones. TelescopeView holds the one Survey,
## `load_from(save)` and `load_board(planets)` once, then `step(delta)` every frame, also with the view
## closed. Universe reads `angle`, `owner`, `progress` and `fleets` to draw it. Numbers come from
## tools/survey_sim.py (tuned by `pace.py check`): change them only together with the sim.
## SYSTEM (slice 1) and GALAXY (slice 2: lanes, walkouts, UNAFFILIATED raids, clashes, commendations,
## incidents, the merger and the tier turn). UNIVERSE (slice 3): THE HOLDINGS (sign-off ladder, the
## countersignature wait) and THE HEAD OFFICE station (aim, charge, queue, directives, the sweep).

## A body converts: its index on the board. The capture beat and the boss reports hang off it.
signal captured(index: int)
## THE HEAD OFFICE fired a directive at cluster `target` (the beam starts now, BEAM s).
signal directive_fired(target: int)
## Holding `index` took a sign-off: `signed` of the `needed` on its ladder.
signal holding_signed(index: int, signed: int, needed: int)
## The tier sealed (can_seal): it files itself, no dial. The listener loads the next tier's Planets
## and calls advance(planets). After a reload a sealed board that never turned sends it once more.
signal tier_sealed(tier: int)
## A line for the survey tape (incidents, walkouts, the merger), shown under the slip (TelescopeView.show_tape).
signal taped(line: String)
## A clash or raid was fought (Universe.fight plays it on the board; the outcome is already settled).
signal fought(fight: Fight)
## Drones went out (send): by hand, or by STANDING ORDERS (`fleet.hand` false).
signal sent(fleet: Fleet)

## SYSTEM's Moon (index): the first open's lesson sends there (teaching).
const MOON := 1
const GREY := 0
const OURS := 1
const UNAFFILIATED := 2  # GALAXY on: walkers picket grey bodies. Nothing turns it on in SYSTEM.

## Drones/s an owned body builds per point of its r0, and resistance a drone takes off per second.
const BUILD := 0.004
const CONVERT := 0.25
## Board widths a drone flies per second at base (14.3 s across SYSTEM, 3 s a lane hop: HOP): slow enough
## that EXPEDITED TRANSIT (×1.5 a step, every trip a third shorter, SurveyTree.STEP) is felt.
const SPEED := 0.07
## A drag sends all of the body's whole drones (HAND), Shift+drag SHARE of them, never less than one;
## a drag from one of the share tabs beside a pressed body sends its share (SHARES).
const HAND := 1.0
const SHARE := 0.5
const SHARES: Array[float] = [1.0, 0.5, 0.25]
## STANDING ORDERS: every AUTO_PERIOD s (÷(1 + ORDERS_TEMPO·n) with n BOOST points in "orders": 5 → 4 → 3.3 →
## 2.9 s), each body without a hand order for AUTO_IDLE s sends AUTO_SHARE of its drones (×(1 + ORDERS_SHARE·n):
## 2 → 4 → 6 → 8 %; three points match the old ROUTINE DISPATCH II + DELEGATED AUTHORITY II) along
## its drawn route (`standing`): a trickle, the player's drags stay the main act. A body with no route
## holds its staff, until PERFORMANCE-BASED TARGETING sends it next door. Standing orders never start a
## fight: a route to (or through) a body rivals hold pauses (route_paused) until it is theirs no more,
## and a body a raid is about to hit (RAID_WARN) keeps its garrison.
const AUTO_SHARE := 0.02
const AUTO_PERIOD := 5.0
const AUTO_IDLE := 15.0
const ORDERS_SHARE := 1.0
const ORDERS_TEMPO := 0.25
## With under one drone and nothing building for this long, one drone leaves home free.
const FREE_DRONE := 10.0
## A tier seals at this share of the board's nodes OURS (and the boss OURS), and files itself.
const FILE_SHARE := 0.75
## The sim turns orbits at this share of the authored orbit_speed.
const ORBIT_SCALE := 0.25
## Per tier: twice the largest top-level orbit distance (SYSTEM: Pluto's 47, GALAXY: ORION SPUR's 44.8,
## UNIVERSE: AUBERGINE CAPITAL's 64.1177 on the doubled board, drawn 1.3 times wider; GALAXY: PEA-SEUS H's 60.07).
## SYSTEM flights are measured in it.
const BOARD_WIDTH: Array[float] = [94.0, 120.1309, 128.2354]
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
const OUT_OF_SCOPE := "OUT OF SCOPE · NEEDS A FORM"
const NO_STAFF := "NO STAFF ON SITE"
## The first open's lesson (teaching): an order or a camera move away from Earth and the Moon.
const MOON_FIRST := "THE MOON FIRST · PER PROCEDURE"
## A lane board's target with no path along lanes through bodies we own.
const NO_STANDING := "NO STANDING · NOT NEXT TO OURS"
## A drag onto a grey holding a route reaches: only the station signs it off.
const HEAD_OFFICE_ONLY := "HEAD OFFICE ONLY"

## Per tier: board widths one lane hop costs in flight, 3 s at base on GALAXY and UNIVERSE (user
## 2026-11-28: lanes cost time, so EXPEDITED TRANSIT and the routes count; it was 1.7 and 1.4 s). More than
## the drawn length (GALAXY lanes average 0.09 board widths): a lane is red tape, not distance. SYSTEM
## flies the straight line instead.
const HOP: Array[float] = [0.0, 0.21, 0.21]
## GALAXY's headcount: only the drones that would convert a grey body in SIEGE s (at the HOSTILE
## ONBOARDING level) work on it at once (headcount); the rest idle on site, OVERSTAFFED, so a surplus
## opens a second siege instead of piling on (research/survey_fun_review.md change 2).
const SIEGE := 8.0
const OVERSTAFFED := "OVERSTAFFED"
## UNDER REVIEW (GALAXY): every REVIEW_EVERY to REVIEW_EVERY + REVIEW_SPREAD s one frontier grey body is
## flagged for REVIEW_TIME s; while flagged its acquisition effort counts ×REVIEW_EFFORT (it converts ×4).
## The autopilot's fallback never picks it: landing staff in time is a hand skill.
const REVIEW_EVERY := 35.0
const REVIEW_SPREAD := 10.0
const REVIEW_TIME := 20.0
const REVIEW_EFFORT := 0.25
## Each BOOST point in a stat (save.spec) multiplies it by 1 + POINT.
const POINT := 0.25
## Walkouts (GALAXY on, from the DRIFT_POINTS-th BOOST point bought): the bank grows by
## fleet · DRIFT_K · points^1.2 per second (RETENTION SCHEME ×0.8 a step). Past DRIFT_AT of the fleet,
## WALK_GAP s after the last walkout and with under GRIEVANCES open, a works council forms; WALK_WARN s
## later up to WALK_MAX of the fleet walks out.
const DRIFT_K := 1.0e-3
const DRIFT_POINTS := 2
const DRIFT_AT := 0.05
const WALK_GAP := 45.0
const WALK_WARN := 10.0
const WALK_MAX := 0.15
const GRIEVANCES := 3
## UNAFFILIATED bodies raid every RAID_EVERY s with half their garrison; their drones fight at THEIRS
## each. A body won back goes GREY at RETAKE of its r0. The seal waits for grievances older than
## GRIEVANCE_OLD s.
const RAID_EVERY := 20.0
## The board warns of a raid this many seconds before it hits (long enough to send staff in or pull
## them out); standing orders hold the target's garrison meanwhile.
const RAID_WARN := 8.0
const THEIRS := 1.75
const RETAKE := 0.25
const GRIEVANCE_OLD := 60.0
## A won battle pays at most this many commendations (one per speck destroyed).
const COMMEND_MAX := 200
## FILE THE INCIDENTS numbers every battle from here (the earlier ones were never filed).
const INCIDENT_FIRST := 4117
const INCIDENT_NAMES: Array[String] = ["Q3 ALIGNMENT", "RESTRUCTURING", "TOWN HALL", "PERFORMANCE REVIEW",
		"RIGHTSIZING", "TRUST FALL", "LISTENING SESSION", "HOSTILE TAKEOVER", "EXIT INTERVIEW", "GARDEN LEAVE",
		"MANDATORY FUN DAY", "BRING YOUR DRONE TO WORK DAY"]

## SUGGESTION BOX (HUMAN RESOURCES): every SUGGESTION_EVERY s the tape files the next of SUGGESTIONS,
## numbered from 1 (save.suggestions_filed), in turn.
const SUGGESTION_EVERY := 60.0
const SUGGESTIONS: Array[String] = ["INSTALL A SECOND MOON FOR MORALE", "REPLACE THE VACUUM WITH OPEN-PLAN SEATING",
		"RENAME GRAVITY TO DOWNWARD ALIGNMENT", "ONE FREE CABBAGE PER THOUSAND LIGHT YEARS", "SHORTER LIGHT YEARS",
		"A CABBAGE FOR EVERY STAR. THEN A SECOND ONE", "CASUAL FRIDAYS FOR THE OUTER ARM", "FEWER SUGGESTIONS"]

## Desk cards the sim reads (UpgradeDesk.CARDS, stamped).
const CARD_DRONE := "survey_drone"
const CARD_REPLICATION := "replication_clause"
const CARD_ORDERS := "standing_orders"
const CARD_TARGETING := "targeting"
const CARD_SUN := "rezone_sun"
const CARD_INCIDENTS := "file_incidents"
const CARD_AGILE := "agile"
const CARD_STALK := "station_stalk"
const CARD_STANDING := "standing_directive"
const CARD_SWEEP := "sweeping_reforms"

## THE HOLDINGS' sign-off ladder, smallest holding (by mass) to largest: 79 sign-offs in all.
const LADDER: Array[int] = [2, 3, 4, 6, 9, 13, 18, 24]
## THE HEAD OFFICE (§5): seconds to a full charge (SHORTER NOTICE PERIOD), degrees a second it turns
## (STRATEGIC PIVOT), seconds the beam holds, the countersignature wait after a sign-off
## (COUNTERSIGNATURE), directives it can queue, seconds a sweep drags. The tree's steps: SurveyTree.STEP.
const CHARGE := 22.0
const TURN := 4.0
const BEAM := 1.2
const WAIT := 20.0
const QUEUE := 3
const SWEEP_TIME := 5.0
## Why a directive was refused (`refused`).
const NOT_ELIGIBLE := "NO STANDING. NOT NEXT TO A CLUSTER OF OURS."
const QUEUE_FULL := "QUEUE FULL"
const AWAITING := "AWAITING COUNTERSIGNATURE"
const NOT_BUILT := "THE HEAD OFFICE IS NOT YET BUILT."
## The beam wipes the UNAFFILIATED pickets on its line nearer than its target (§5): within this much of
## the target's bearing (radians; the side clusters sit 12° off their filament).
const BEAM_SPREAD := deg_to_rad(6.0)
## A holding never signed off: its last sign-off lies this far in the past.
const NEVER := -1.0e9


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
	## The bodies it flies through, source to target (lane boards; [source, target] on SYSTEM).
	var path: PackedInt32Array


## A battle as the view plays it: at which body, on which tier, when (sim s), won or lost, the
## commendations paid, and each side's drones going in and left after (the sim's result).
class Fight:
	var body: int
	var tier: int
	var at: float
	var won: bool
	var paid: int
	var ours_in: float
	var ours_out: float
	var theirs_in: float
	var theirs_out: float
	## Rivals raided our body (ours defend); else ours attacked theirs. `from`: the body the attackers
	## came from (-1: unknown), which side of the body they close in on.
	var raid := false
	var from := -1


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
## STANDING ORDERS' drawn routes (lane boards), per node: the body it forwards its staff to (-1: none,
## it holds). Set by a drag from the STANDING ORDER tab (set_standing), cleared by dragging it back (clear_standing).
var standing := PackedInt32Array()
## UNDER REVIEW: the flagged body (-1: none), until when, the next flag's time, flags so far (they pick
## the body in turn, so the sim and the game agree).
var review := -1
var review_until := 0.0
var review_next := REVIEW_EVERY
var reviews := 0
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
## The current tier has sealed and filed itself (the merger is done). Saved, so a reload never
## files it twice; tier_sealed goes out once more per load until advance turns the board.
var sealed := false
var _announced := false
## Per node: the sim time it turned UNAFFILIATED (-1: not a grievance).
var since := PackedFloat64Array()
## The announced walkout: when it walks (-1: none) and from which body; the last walkout's time; the
## next raid's time.
var walk_at := -1.0
var walk_from := -1
var last_walk := -WALK_GAP
var raid_next := RAID_EVERY
## Seconds to the next suggestion (not saved: a load waits a full SUGGESTION_EVERY).
var suggest_in := SUGGESTION_EVERY
## The body the last tape line named (-1: none) and when (_tape; Universe pulses it for a few seconds).
## Not saved.
var flagged := -1
var flagged_at := NEVER
## Per body of ours: the sim time its standing route last sent a trickle (Universe pulses the route's
## arrow). Not saved.
var standing_fired := {}
## UNIVERSE, per node: the sign-offs a holding has taken, and the sim time of its last one (NEVER).
var signoffs := PackedByteArray()
var signoff_at := PackedFloat64Array()
## THE HEAD OFFICE (UNIVERSE, once commissioned: station_on). Heading in radians as HeadOffice.set_yaw
## takes it (0: the barrel along -Z), charge 0..1, the cluster it is turning to (-1: none), the queued
## directives after it (at most QUEUE), whether the beam is on.
var station_yaw := 0.0
var station_charge := 1.0
var station_target := -1
var station_queue := PackedInt32Array()
var station_firing: bool:
	get:
		return _beam > 0.0
## Seconds of beam left; the sweep in progress (SWEEPING REFORMS), its direction (+1: the yaw grows)
## (one sign-off a sweep per holding: the countersignature wait outlasts it). Not saved.
var _beam := 0.0
var _sweeping := false
var _sweep_dir := 1.0
## The cluster the last directive went to (the beam is drawn that long while station_firing; -1:
## none yet). Not saved.
var beam_target := -1
## A MINUTE'S SILENCE was running at the last step (its end prints on the tape). Not saved.
var _quiet := false
## signoffs_needed by index for the board loaded (empty: not ranked yet). Not saved.
var _needed := PackedInt32Array()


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
	sealed = data.survey_sealed
	_announced = false
	since = data.survey_since.duplicate()
	if since.size() != owner.size():  # A save from before the grievances.
		since.resize(owner.size())
		since.fill(-1.0)
	walk_at = data.survey_walk_at
	walk_from = data.survey_walk_from
	last_walk = data.survey_last_walk
	raid_next = data.survey_raid_next
	signoffs = data.survey_signoffs.duplicate()
	signoff_at = data.survey_signoff_at.duplicate()
	if signoffs.size() != owner.size():  # A save from before THE HOLDINGS.
		signoffs.resize(owner.size())
		signoffs.fill(0)
		signoff_at.resize(owner.size())
		signoff_at.fill(NEVER)
	station_yaw = data.station_yaw
	station_charge = data.station_charge
	station_target = data.station_target
	station_queue = data.station_queue.duplicate()
	standing = data.survey_standing.duplicate()
	if standing.size() != owner.size():  # A save from before the drawn routes.
		standing.resize(owner.size())
		standing.fill(-1)
	review = data.survey_review
	review_until = data.survey_review_until
	review_next = data.survey_review_next
	reviews = data.survey_reviews
	_beam = 0.0
	_sweeping = false
	fleets.clear()
	if started():  # Not started: survey_away waits for the board to open (a chapter start's carried fleet).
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
	to.survey_sealed = sealed
	to.survey_since = since
	to.survey_walk_at = walk_at
	to.survey_walk_from = walk_from
	to.survey_last_walk = last_walk
	to.survey_raid_next = raid_next
	to.survey_signoffs = signoffs
	to.survey_signoff_at = signoff_at
	to.station_yaw = station_yaw
	to.station_charge = station_charge
	to.station_target = station_target
	to.station_queue = station_queue
	to.survey_standing = standing
	to.survey_review = review
	to.survey_review_until = review_until
	to.survey_review_next = review_next
	to.survey_reviews = reviews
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


## STANDING ORDERS run: the card is stamped and its switch on the DRONE SPECIFICATION panel is on
## (save.survey_autopilot).
static func autopilot_on(of: SaveGame) -> bool:
	return stamped(of, CARD_ORDERS) and of.survey_autopilot


## The autopilot's period: 5 s ÷ (1 + ORDERS_TEMPO · BOOST points in "orders"): 4 s at 1, 2.9 s at 3.
static func auto_period(of: SaveGame) -> float:
	return AUTO_PERIOD / (1.0 + ORDERS_TEMPO * spec_points(of, "orders"))


## The share the autopilot sends: 2 % × (1 + ORDERS_SHARE · BOOST points in "orders"): 4 % at 1, 8 % at 3.
static func auto_share(of: SaveGame) -> float:
	return AUTO_SHARE * (1.0 + ORDERS_SHARE * spec_points(of, "orders"))


## BOOST points allocated to `stat` ("speed", "replication", "conversion", "combat", "orders"; the DRONE
## SPECIFICATION panel writes save.spec) and what they multiply it by (+25% a point; "combat" adds clash
## strength instead: strength; "orders" feeds auto_period and auto_share).
static func spec_points(of: SaveGame, stat: String) -> int:
	return int(of.spec.get(stat, 0))


static func spec_mult(of: SaveGame, stat: String) -> float:
	return 1.0 + POINT * spec_points(of, stat)


## An HR chain of the SURVEY tree (SurveyTree.STEP: hazard, commend, retention) to the power of its level.
static func hr_mult(of: SaveGame, chain: String) -> float:
	return SurveyTree.mult(of, chain)


## Drones/s an owned body with authored resistance `resistance` builds (0 before SELF-REPLICATION CLAUSE).
static func build_rate(of: SaveGame, resistance: float) -> float:
	if not stamped(of, CARD_REPLICATION):
		return 0.0
	return BUILD * minf(resistance, TOP_R0) * build_mult(of) * spec_mult(of, "replication")


## Resistance one drone takes off a grey body per second.
static func conversion_rate(of: SaveGame) -> float:
	return CONVERT * conversion_mult(of) * spec_mult(of, "conversion")


## Board widths a drone flies per second.
static func flight_speed(of: SaveGame) -> float:
	return SPEED * speed_mult(of) * spec_mult(of, "speed")


## Our drones' clash strength (theirs is THEIRS): 1 + combat_point per ASSERTIVENESS point (the
## "combat" stat: fighting and tempo are separate, so CONVERSION and SPEED never add to it), × HAZARD PAY.
static func strength(of: SaveGame) -> float:
	return (1.0 + combat_point(of) * spec_points(of, "combat")) * hr_mult(of, "hazard")


## What one ASSERTIVENESS point adds to clash strength: 0.1, 0.15 after AGILE TRANSFORMATION, 0.25 after
## CROSS-FUNCTIONAL.
static func combat_point(of: SaveGame) -> float:
	if SurveyTree.level(of, "crossfunc") > 0:
		return 0.25
	return 0.15 if stamped(of, CARD_AGILE) else 0.1


## Commendations a won battle on board `on_tier` pays for `destroyed` enemy drones: one per speck, at
## most COMMEND_MAX, × COMMENDATION SCHEDULE; half for an autopilot win until FULL CREDIT. None before
## FILE THE INCIDENTS.
static func commendations_for(of: SaveGame, destroyed: float, on_tier: int, hand: bool) -> int:
	if not stamped(of, CARD_INCIDENTS):
		return 0
	var paid := floorf(minf(COMMEND_MAX, destroyed / SPECK[on_tier])) * hr_mult(of, "commend")  # minf first: UNIVERSE fleets overflow an int.
	return int(paid if hand or SurveyTree.level(of, "full_credit") > 0 else paid * 0.5)


## THE HEAD OFFICE: seconds to a full charge (SHORTER NOTICE PERIOD), radians a second it turns
## (STRATEGIC PIVOT), the countersignature wait after a sign-off (COUNTERSIGNATURE).
static func charge_time(of: SaveGame) -> float:
	return CHARGE * SurveyTree.mult(of, "notice")


static func turn_rate(of: SaveGame) -> float:
	return deg_to_rad(TURN) * SurveyTree.mult(of, "pivot")


static func countersign_wait(of: SaveGame) -> float:
	return WAIT * SurveyTree.mult(of, "countersign")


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


## UNIVERSE's holdings are resistance only, above every normal cluster's r0 (tools/survey_sim.py: drones
## never wear one down, the station signs it off).
func is_holding(i: int) -> bool:
	return r0(i) > TOP_R0


## The sign-offs holding i needs: LADDER by its rank in mass among the board's holdings (0: not one).
func signoffs_needed(i: int) -> int:
	if _needed.size() != size():  # Ranked once per board (set_board clears it): progress asks every frame.
		_needed.resize(size())
		for k in size():
			_needed[k] = _rank_needed(k)
	return _needed[i]


func _rank_needed(i: int) -> int:
	if not is_holding(i):
		return 0
	var rank := 0
	for j in size():
		rank += int(j != i and is_holding(j) and (mass(j) < mass(i) or (mass(j) == mass(i) and j < i)))
	return LADDER[mini(rank, LADDER.size() - 1)]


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
	fit_board()


## A save whose board has another size than the scene's (the 16-node GALAXY before 2026-11-28): the tier
## opens again on the new board with the whole fleet (garrisons, pickets aside) at home, the share and
## everything bought kept. A sealed tier stays sealed, so its turn still comes.
func fit_board() -> void:
	if not started() or owner.size() == size() or size() == 0:
		return
	if tier == 2 and owner.size() < size():
		_grow()
		if save != null:
			write(save)
		return
	var carried := 0.0
	for i in owner.size():
		if owner[i] != UNAFFILIATED:
			carried += drones[i]
	var was_sealed := sealed
	_start(tier, carried)
	sealed = was_sealed
	if save != null:
		write(save)


## A UNIVERSE save from before the doubled board (37 nodes, 2026-11-29): the board only grew at the end
## (tools/make_universe_board.py keeps every old index), so each old node keeps its owner, drones,
## resistance, sign-offs and routes, and the new clusters open grey and untouched.
func _grow() -> void:
	var n := size()
	for i in range(owner.size(), n):
		owner.append(GREY)
		resist.append(board_r0[i])
		drones.append(0.0)
		hand_at.append(-AUTO_IDLE)
		standing.append(-1)
		since.append(-1.0)
		signoffs.append(0)
		signoff_at.append(NEVER)


## The board as plain numbers (tests, and load_board).
func set_board(mass_of: PackedFloat64Array, r0_of: PackedFloat64Array, lanes: Array[PackedInt32Array] = [],
		titles := PackedStringArray()) -> void:
	board_mass = mass_of
	board_r0 = r0_of
	board_lanes = lanes
	board_title = titles
	_needed = PackedInt32Array()


## How far a grey body is converted (OURS 1, GREY 1 − r/r0, a grey holding its sign-offs / needed,
## UNAFFILIATED 0).
func progress(i: int) -> float:
	if owner[i] == OURS:
		return 1.0
	if owner[i] == UNAFFILIATED:
		return 0.0
	if is_holding(i):
		return float(signoffs[i]) / signoffs_needed(i) if i < signoffs.size() else 0.0
	return clampf(1.0 - resist[i] / r0(i), 0.0, 1.0)


## Converted Earths: Σ mass · progress. Partial conversion counts. A sealed tier counts whole
## (ABSORBED IN THE MERGER).
func converted() -> float:
	var total := 0.0
	for i in owner.size():
		total += mass(i) * (1.0 if sealed else progress(i))
	return total


## The share of the universe converted, in percent (save.universe_owned keeps its high-water mark).
func owned_percent() -> float:
	return 100.0 * converted() / UNIVERSE_TOTAL


## Our drones in flight to each body, by index (the board's count tags: Planet.count_text).
func arriving() -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(owner.size())
	for f in fleets:
		out[f.target] += f.count
	return out


## Our drones: garrisons plus flights.
func fleet_total() -> float:
	var total := 0.0
	for i in owner.size():
		if owner[i] != UNAFFILIATED:
			total += drones[i]
	for f in fleets:
		total += f.count
	return total


## Whether `target` can be sent to from `source` now: not the sender, and on SYSTEM (no lanes: every
## body neighbours every other) its card is stamped; on a lane board a route exists.
func reachable(source: int, target: int) -> bool:
	if save == null or source == target:
		return false
	if tier == 0:
		return lesson_allows(target) and (not SYSTEM_GATE.has(target) or stamped(save, SYSTEM_GATE[target]))
	if owner[target] == GREY and is_holding(target):  # Drones never touch a grey holding: the station signs it off.
		return false
	return not route(source, target).is_empty()


## The shortest hop path from `source` to `target` along lanes, every body between them OURS
## ([source, ..., target]; empty if there is none). SYSTEM: straight there.
func route(source: int, target: int) -> PackedInt32Array:
	if source == target:
		return PackedInt32Array()
	if tier == 0:
		return PackedInt32Array([source, target])
	var came := {source: -1}
	var edge: Array[int] = [source]
	while not edge.is_empty():
		var next: Array[int] = []
		for i in edge:
			for j in board_lanes[i]:
				if came.has(j):
					continue
				came[j] = i
				if j == target:
					var path := PackedInt32Array([j])
					while came[path[0]] >= 0:
						path.insert(0, came[path[0]])
					return path
				if owner[j] == OURS:
					next.append(j)
		edge = next
	return PackedInt32Array()


## Per node: the hops route(source, node) takes (route's size - 1; -1 for none and for the source),
## all from one BFS over the OURS interior. SYSTEM: every other body one hop.
## ponytail: one BFS per source per pass (autopilot, pickets, raids): O(sources · lanes); cache per
## owner change if the board ever grows past a few hundred nodes.
func hops_from(source: int) -> PackedInt32Array:
	var hops := PackedInt32Array()
	hops.resize(owner.size())
	hops.fill(1 if tier == 0 else -1)
	hops[source] = -1
	if tier == 0:
		return hops
	var edge: Array[int] = [source]
	var depth := 0
	var seen := {source: true}
	while not edge.is_empty():
		depth += 1
		var next: Array[int] = []
		for i in edge:
			for j in board_lanes[i]:
				if seen.has(j):
					continue
				seen[j] = true
				hops[j] = depth
				if owner[j] == OURS:
					next.append(j)
		edge = next
	return hops


## reachable(source, target) and flight_time(source, target) from `hops` (hops_from(source)).
func _reaches(source: int, target: int, hops: PackedInt32Array) -> bool:
	if source == target:
		return false
	if tier == 0:
		return lesson_allows(target) and (not SYSTEM_GATE.has(target) or stamped(save, SYSTEM_GATE[target]))
	return not (owner[target] == GREY and is_holding(target)) and hops[target] > 0


func _flight(source: int, target: int, hops: PackedInt32Array) -> float:
	if tier == 0:
		return flight_time(source, target)
	return maxi(hops[target], 1) * HOP[tier] / flight_speed(save)


## The tier seals: at least 75% of the nodes OURS, the boss OURS (on UNIVERSE every holding signed off
## instead) and no grievance older than a minute.
func can_seal() -> bool:
	if not started():
		return false
	return owner.count(OURS) >= seal_needs() and _boss_done() and old_grievances() == 0


func _boss_done() -> bool:
	if tier < 2:
		return owner[boss()] == OURS
	for i in size():
		if is_holding(i) and owner[i] != OURS:
			return false
	return true


## Open grievances (UNAFFILIATED bodies) held for over GRIEVANCE_OLD s: the seal waits for them
## (the slip's OUTSTANDING GRIEVANCES).
func old_grievances() -> int:
	var n := 0
	for i in owner.size():
		n += int(owner[i] == UNAFFILIATED and time - since[i] > GRIEVANCE_OLD)
	return n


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
	_announced = false
	hand_at.resize(n)
	hand_at.fill(-AUTO_IDLE)
	standing.resize(n)
	standing.fill(-1)
	review = -1
	review_until = 0.0
	review_next = REVIEW_EVERY
	since.resize(n)
	since.fill(-1.0)
	fleets.clear()
	auto_next = AUTO_PERIOD
	idle = 0.0
	walk_at = -1.0
	walk_from = -1
	last_walk = -WALK_GAP
	raid_next = RAID_EVERY
	signoffs.resize(n)
	signoffs.fill(0)
	signoff_at.resize(n)
	signoff_at.fill(NEVER)
	station_yaw = 0.0
	station_charge = 1.0
	station_target = -1
	station_queue = PackedInt32Array()
	_beam = 0.0
	_sweeping = false
	if save != null:
		save.drift_bank = 0.0
		save.station_commissioned = false


## The tier turn: the next tier's board (its Planets, if given) opens with the whole fleet, garrisons
## and flights, as home's garrison. The last tier never turns.
func advance(planets: Array = []) -> void:
	if tier >= TIERS.size() - 1:
		return
	var carried := fleet_total()
	if not planets.is_empty():
		load_board(planets)
	_start(tier + 1, carried)
	if save != null:
		write(save)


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


## Seconds a send from a to b takes now. SYSTEM: the straight line at the send (the bodies keep
## turning). Lane boards: HOP widths per hop along the route.
func flight_time(a: int, b: int) -> float:
	var widths := 0.0
	if tier == 0:
		widths = position(a).distance_to(position(b)) / BOARD_WIDTH[tier]
	else:
		widths = maxi(route(a, b).size() - 1, 1) * HOP[tier]
	return widths / flight_speed(save)


# ---------------------------------------------------------------- sends

## Sends from owned body `source` to `target`: floor(floor(drones) · share), never less than one (a
## drag: all of them, HAND; Shift+drag: SHARE).
## Refused (false) with under one drone (`refused` NO_STAFF), to a target not reachable (OUT_OF_SCOPE
## on SYSTEM, NO_STANDING on a lane board), or silently to itself or from a body not ours. Drone 1
## always goes with a send from where it waits. Drones parked on a grey body still converting it
## (recallable) can be called off it: all of them go, whatever the share.
func send(source: int, target: int, share := HAND, hand := true) -> bool:
	refused = ""
	if not started() or source == target or not (owner[source] == OURS or recallable(source)):
		return false
	if owner[source] != OURS:
		share = 1.0
	if not reachable(source, target):
		refused = NO_STANDING if tier > 0 else OUT_OF_SCOPE if lesson_allows(target) else MOON_FIRST
		if tier > 0 and owner[target] == GREY and is_holding(target) and not route(source, target).is_empty():
			refused = HEAD_OFFICE_ONLY  # A route, but drones never touch a grey holding.
		return false
	if drones[source] < 1.0:
		refused = NO_STAFF
		return false
	var count := send_count(source, share)
	drones[source] -= count
	var f := Fleet.new()
	f.source = source
	f.target = target
	f.count = count
	f.start_at = position(source)
	f.sent = time
	f.arrive = time + flight_time(source, target)
	f.hand = hand
	f.path = route(source, target)
	f.drone_1 = source == drone_1
	if f.drone_1:
		drone_1 = -1
	fleets.append(f)
	sent.emit(f)
	if hand:
		hand_at[source] = time
	return true


## The drones a send of `share` from body `source` takes: floor(floor(drones) · share), never under one.
func send_count(source: int, share: float) -> float:
	return maxf(1.0, floorf(floorf(drones[source]) * share))


## The first open's lesson is on (TelescopeView: the view starts close on Earth, a ghost drag runs to
## the Moon): SYSTEM, until the Moon is ours (save.survey_taught, set on that capture). Never once a body
## is converted (an older save, a chapter start further on).
func teaching() -> bool:
	return started() and tier == 0 and not save.survey_taught and save.bodies_converted == 0


## Whether body `target` takes an order now: during the lesson (teaching) only Earth and the Moon do (a send
## to the Moon, a recall or a turn home), so nothing leads away from the Moon until it is ours.
func lesson_allows(target: int) -> bool:
	return not teaching() or target == 0 or target == MOON


## During the lesson, interns are on their way to the Moon or converting it (a fleet headed there, or
## drones on it): the ghost drag and the hint rest while the view stays close for the capture. Recalled
## or turned away, the Moon waits again and they come back.
func moon_underway() -> bool:
	if tier != 0 or owner.size() <= MOON:
		return false
	if drones[MOON] >= 1.0:
		return true
	for f in fleets:
		if f.target == MOON:
			return true
	return false


## Whether grey body `i` has drones of ours on it, still converting, that a drag can call off (SYSTEM
## and GALAXY: on UNIVERSE a held mouse on a cluster is the sweep's).
func recallable(i: int) -> bool:
	return tier < 2 and owner[i] == GREY and drones[i] >= 1.0 and not is_holding(i)


## Where fleet `f` is now on the board plane (SYSTEM: on its straight line toward the target's live
## position; lane boards: on the lane hop it is flying).
func fleet_at(f: Fleet) -> Vector2:
	var t := clampf(inverse_lerp(f.sent, f.arrive, time), 0.0, 1.0) if f.arrive > f.sent else 1.0
	if tier == 0 or f.path.size() < 2:
		return f.start_at.lerp(position(f.target), t)
	var hops := f.path.size() - 1
	var k := mini(floori(t * hops), hops - 1)
	return position(f.path[k]).lerp(position(f.path[k + 1]), t * hops - k)


## SYSTEM: turns fleet `f` in flight toward `target` (any body, the one it left included) from where it
## is now; it flies the rest at the usual speed. Refused (false, `refused` OUT_OF_SCOPE) to a body whose
## card is not stamped; silently to its own target, or off SYSTEM.
## ponytail: SYSTEM only; lane boards would need a re-route from mid-lane, add it if GALAXY wants it.
func redirect(f: Fleet, target: int) -> bool:
	refused = ""
	if tier != 0 or not f in fleets or target == f.target or target < 0 or target >= owner.size():
		return false
	if not lesson_allows(target):
		refused = MOON_FIRST
		return false
	if SYSTEM_GATE.has(target) and not stamped(save, SYSTEM_GATE[target]):
		refused = OUT_OF_SCOPE
		return false
	var at := fleet_at(f)
	f.start_at = at
	f.target = target
	f.sent = time
	f.arrive = time + at.distance_to(position(target)) / BOARD_WIDTH[tier] / flight_speed(save)
	f.path = PackedInt32Array([f.source, target])
	f.hand = true
	return true


# ---------------------------------------------------------------- the step

## One tick of `dt` seconds. Nothing before the launch; the board opens at the first step after it.
func step(dt: float) -> void:
	if save == null or not save.rocket_launched or size() == 0:
		return
	if not started():
		_start(tier, save.survey_away)
		save.survey_away = 0.0
	time += dt
	if not save.survey_payload and stamped(save, CARD_DRONE):  # LAUNCH PAYLOAD: Drone 1 waits at Earth.
		save.survey_payload = true
		drones[0] += 1.0
	_land()
	_build_and_convert(dt)
	if tier >= 1 and not sealed:
		_drift(dt)
		_raid()
	if tier == 1 and not sealed:
		_review()
	_free_drone(dt)
	_suggest(dt)
	var quiet := SurveyTree.is_silent(save)
	if _quiet and not quiet:  # A MINUTE'S SILENCE ran out: the music returns.
		_tape(tr("60 SECONDS OBSERVED."))
	_quiet = quiet
	if tier == 2 and not sealed:
		_station(dt)
	if tier == 2 and not save.one_percent and owned_percent() >= 1.0:  # The ONE PERCENT boss paper.
		save.one_percent = true
		_tape(tr("ONE PERCENT OF THE UNIVERSE IS NOW CABBAGE"))
	if not sealed and can_seal():  # The tiers go up by themselves, one way: ABSORBED IN THE MERGER.
		sealed = true
		save.universe_owned = maxf(save.universe_owned, owned_percent())
		if tier == 2:  # The last tier: 100%, the end state (the finale is slice 4's).
			save.survey_done = true
			station_queue = PackedInt32Array()  # Nothing left to direct: the tags come off.
			station_target = -1
			_tape(tr("THE SURVEY IS COMPLETE"))
		else:
			_tape(tr("ABSORBED IN THE MERGER"))
	if sealed and not _announced:  # Once per load: the listener turns the board (advance).
		_announced = true
		tier_sealed.emit(tier)
	if autopilot_on(save) and time >= auto_next:
		auto_next = time + auto_period(save)
		_autopilot()
	write(save)


## Sends `line` out on the survey tape (taped). A line that names a body (`body`) flags it for the board
## (flagged: Universe pulses it and shows its name, so the player can find the place the tape names).
func _tape(line: String, body := -1) -> void:
	if body >= 0:
		flagged = body
		flagged_at = time
	taped.emit(line)


## SUGGESTION BOX: the next suggestion goes on the tape every SUGGESTION_EVERY s.
func _suggest(dt: float) -> void:
	if SurveyTree.level(save, "suggestion_box") == 0:
		return
	suggest_in -= dt
	if suggest_in > 0.0:
		return
	suggest_in = SUGGESTION_EVERY
	save.suggestions_filed += 1
	var text := tr(SUGGESTIONS[(save.suggestions_filed - 1) % SUGGESTIONS.size()])
	_tape(tr("SUGGESTION %04d: %s. FILED.") % [save.suggestions_filed, text])


func _land() -> void:
	for k in range(fleets.size() - 1, -1, -1):
		var f := fleets[k]
		if f.arrive > time:
			continue
		fleets.remove_at(k)
		if f.drone_1:
			drone_1 = f.target
		if owner[f.target] == UNAFFILIATED:
			_clash(f.target, f.count, f.hand, f.path[-2] if f.path.size() >= 2 else f.source)
		else:
			drones[f.target] += f.count  # Grey: it starts converting. Ours: it joins the garrison.


func _build_and_convert(dt: float) -> void:
	var rate := conversion_rate(save)
	for i in owner.size():
		if owner[i] == OURS:
			var built := build_rate(save, r0(i)) * dt
			drones[i] += built
			save.drones_built += built
		elif owner[i] == GREY and drones[i] > 0.0 and not is_holding(i):
			var boost := SUN_CONVERT if tier == 0 and i == boss() and stamped(save, CARD_SUN) else 1.0
			if i == review:
				boost /= REVIEW_EFFORT
			resist[i] -= working(i) * rate * boost * dt
			if resist[i] <= 0.0:  # The drones are not used up: they stay as its garrison.
				_capture(i)


func _capture(i: int) -> void:
	resist[i] = 0.0
	owner[i] = OURS
	if tier == 0:
		save.survey_taught = true  # The first open's lesson is over: the view eases out (teaching).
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


## STANDING ORDERS: each owned body idle for AUTO_IDLE s forwards its share along its drawn route
## (`standing`; to a grievance only when its send outfights it, never off a route it no longer has).
## A body with no route holds its staff; after PERFORMANCE-BASED TARGETING it takes the nearest grievance
## its send outfights, else the weakest grey body next door with headcount to spare, never one UNDER
## REVIEW (the lazy fallback: the interior holds, so routes are how the staff reach the front).
func _autopilot() -> void:
	var share := auto_share(save)
	var fallback := stamped(save, CARD_TARGETING)
	var coming := arriving()
	var held := raid_targets() if raid_soon() else PackedInt32Array()
	for i in owner.size():
		if owner[i] != OURS or drones[i] < 1.0 or time - hand_at[i] < AUTO_IDLE or held.has(i):
			continue
		var count := maxf(1.0, floorf(floorf(drones[i]) * share))
		var to := standing[i] if i < standing.size() else -1
		if to >= 0 and to != i:
			if reachable(i, to) and not route_paused(i) and send(i, to, share, false):
				standing_fired[i] = time
			continue
		if not fallback:
			continue
		var hops := hops_from(i)
		var best := -1
		for j in _next_door(i):
			if owner[j] != GREY or j == review or is_holding(j) or not _reaches(i, j, hops) \
					or headcount(save, r0(j)) - drones[j] - coming[j] < 1.0 or _crosses_rivals(i, j):
				continue
			if best < 0 or resist[j] < resist[best]:
				best = j
		if best >= 0 and send(i, best, share, false):
			coming[best] += count


## Body i's standing route waits: its target, or a body on the way, is held by rivals (standing orders
## never start a fight; the route runs again once the body is won back).
func route_paused(i: int) -> bool:
	var to := standing[i] if i < standing.size() else -1
	return to >= 0 and _crosses_rivals(i, to)


## Whether a send from i to j would meet rivals: j, or a body on its route, is UNAFFILIATED.
func _crosses_rivals(i: int, j: int) -> bool:
	if owner[j] == UNAFFILIATED:
		return true
	for k in route(i, j):
		if owner[k] == UNAFFILIATED:
			return true
	return false


## The next raid comes within RAID_WARN s (GALAXY on, the tier not sealed).
func raid_soon() -> bool:
	return tier >= 1 and not sealed and raid_next - time <= RAID_WARN


## The chance `ours` of our drones beat `theirs` rival drones in a battle (attack or raid alike), as
## _clash and _raid roll it: ours at strength, theirs at THEIRS (odds).
static func win_chance(of: SaveGame, ours: float, theirs: float) -> float:
	return odds(ours * strength(of), theirs * THEIRS)


## Fights have luck (2026-11-29): `power` wins against `against` with p = r^WIN_K / (r^WIN_K + 1),
## r = power / against. Equal forces 50 %, 1.5x 81 %, 2x 92 %, 3x 98 %: an edge is felt, a big one is
## safe, and an even fight is a coin toss. No force at all never wins; nothing to beat always does.
const WIN_K := 3.5
## The odds a "FOR 90%" send aims at (to_win).
const SURE := 0.9
## A battle won below these odds counts as an underdog win (save.underdog_wins, the RISK APPETITE memo).
const LONG_ODDS := 0.3


static func odds(power: float, against: float) -> float:
	if against <= 0.0:
		return 1.0
	if power <= 0.0:
		return 0.0
	return 1.0 / (1.0 + pow(against / power, WIN_K))  # = r^k / (r^k + 1), but never inf / inf at 1e300.


## The roll for the next battle (0..1; won below the odds): fixed by the save's fight_seed and how many
## battles it has fought, so saving and loading can never reroll a fight (a new game draws its seed,
## SaveManager._new_save; a bare SaveGame fights on seed 0).
func _roll() -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([save.fight_seed, save.battles_won + save.battles_lost])
	return rng.randf()


## What a battle's winner keeps of `side` (power `won` against `lost`): the share its power is of
## both. Even forces cost the winner half, a 3x edge a quarter.
static func kept(side: float, won: float, lost: float) -> float:
	return side * won / (won + lost) if won + lost > 0.0 else side


## The bodies next door to i: its lane neighbours (SYSTEM, no lanes: every other body).
func _next_door(i: int) -> PackedInt32Array:
	if tier > 0:
		return board_lanes[i]
	var out := PackedInt32Array()
	for j in owner.size():
		if j != i:
			out.append(j)
	return out


## Draws owned body `source`'s standing route to `target` (the STANDING ORDER tab): STANDING ORDERS forwards its
## staff there. Refused (false; `refused` NO_STANDING or HEAD_OFFICE_ONLY) off a lane board, from a body
## not ours, or to a body no route of ours reaches; a drag onto itself clears it.
func set_standing(source: int, target: int) -> bool:
	refused = ""
	if not started() or tier == 0 or source < 0 or source >= owner.size() or owner[source] != OURS \
			or target < 0 or target >= owner.size():
		return false
	if target == source:
		clear_standing(source)
		return true
	if not reachable(source, target):
		refused = HEAD_OFFICE_ONLY if owner[target] == GREY and is_holding(target) else NO_STANDING
		return false
	standing[source] = target
	return true


## Takes body `source`'s standing route off (its STANDING ORDER tab dragged back or onto empty space): false
## if it had none.
func clear_standing(source: int) -> bool:
	if source < 0 or source >= standing.size() or standing[source] < 0:
		return false
	standing[source] = -1
	save.routes_cleared += 1
	return true


## GALAXY's headcount on a grey body with authored resistance `resistance`: the drones that convert it in
## SIEGE s at the HOSTILE ONBOARDING level (spec points still speed them up). Others on site idle.
static func headcount(of: SaveGame, resistance: float) -> float:
	return resistance / (CONVERT * conversion_mult(of) * SIEGE)


## The drones converting body i now: all of them, but on GALAXY at most its headcount.
func working(i: int) -> float:
	return minf(drones[i], headcount(save, r0(i))) if tier == 1 else drones[i]


## A grey GALAXY body has a whole drone or more past its headcount on site (the OVERSTAFFED tag).
func overstaffed(i: int) -> bool:
	return tier == 1 and owner[i] == GREY and not is_holding(i) and drones[i] - headcount(save, r0(i)) >= 1.0


## A grey GALAXY body our drones are on would take over UNDERSTAFFED_ETA s to convert at this headcount
## (the UNDERSTAFFED tag: a "600" that seems never to change says why and what it needs).
const UNDERSTAFFED_ETA := 30.0


func understaffed(i: int) -> bool:
	if tier != 1 or owner[i] != GREY or is_holding(i) or drones[i] < 1.0 or overstaffed(i):
		return false
	var rate := working(i) * conversion_rate(save) / (REVIEW_EFFORT if i == review else 1.0)
	return resist[i] > rate * UNDERSTAFFED_ETA


## The grey bodies next to one of ours (not the boss, not a holding): where an UNDER REVIEW flag lands.
func frontier() -> PackedInt32Array:
	var out := PackedInt32Array()
	for j in owner.size():
		if owner[j] == GREY and j != boss() and not is_holding(j) \
				and Array(board_lanes[j]).any(func(x: int) -> bool: return owner[x] == OURS):
			out.append(j)
	return out


## Seconds body i stays UNDER REVIEW (0: not flagged).
func review_left(i: int) -> float:
	return maxf(0.0, review_until - time) if i == review and review >= 0 else 0.0


## UNDER REVIEW: a flag runs out after REVIEW_TIME s (or once its body is no longer grey); every
## REVIEW_EVERY..+REVIEW_SPREAD s the next frontier body is flagged, in turn, with one tape line.
func _review() -> void:
	if review >= 0 and (time >= review_until or owner[review] != GREY):
		review = -1
	if time < review_next:
		return
	reviews += 1
	review_next = time + REVIEW_EVERY + REVIEW_SPREAD * fposmod(reviews * 0.618034, 1.0)
	var front := frontier()
	if front.is_empty():
		return
	review = front[(reviews * 7) % front.size()]
	review_until = time + REVIEW_TIME
	_tape(tr("%s IS UNDER REVIEW. ACQUISITION EFFORT QUARTERED FOR %d S.") % [tr(title_of(review)), roundi(REVIEW_TIME)], review)


# ---------------------------------------------------------------- GALAXY: walkouts, raids, clashes

## The bank of drift grows from the second BOOST point bought (allocation does not matter). A works
## council forms on the biggest garrison we own (never home, never the top producer) and walks out
## WALK_WARN s later. The first walkout is scripted at the second point, on the smallest body we own
## with staff to walk, once there is a grey body to picket.
func _drift(dt: float) -> void:
	var fleet := fleet_total()
	if save.autonomy_bought >= DRIFT_POINTS:
		save.drift_bank += fleet * DRIFT_K * hr_mult(save, "retention") * pow(save.autonomy_bought, 1.2) * dt
	if walk_at < 0.0:
		var from := -1
		if save.autonomy_bought >= DRIFT_POINTS and save.walkouts == 0:
			if _picket(0) >= 0:
				for i in range(1, owner.size()):
					if owner[i] == OURS and drones[i] >= 1.0 and (from < 0 or r0(i) < r0(from)):
						from = i
		elif save.drift_bank > DRIFT_AT * fleet and time - last_walk >= WALK_GAP \
				and owner.count(UNAFFILIATED) < GRIEVANCES:
			var top := _top_producer()
			for i in range(1, owner.size()):  # Nobody to walk (under one drone): no council, no warning.
				if owner[i] == OURS and i != top and drones[i] >= 1.0 and (from < 0 or drones[i] > drones[from]):
					from = i
		if from >= 0:
			walk_from = from
			walk_at = time + WALK_WARN
			_tape(tr("WORKS COUNCIL FORMING AT %s") % tr(title_of(from)), from)
	if walk_at >= 0.0 and time >= walk_at:
		_walkout(fleet)


## The body we own (home aside) with the largest r0: it builds the most.
func _top_producer() -> int:
	var top := -1
	for i in range(1, owner.size()):
		if owner[i] == OURS and (top < 0 or minf(r0(i), TOP_R0) > minf(r0(top), TOP_R0)):
			top = i
	return top


## The walkers leave the announced body (the scripted first one takes 15% of the fleet, later ones the
## bank up to that) and picket the nearest grey body next to one of ours, which turns UNAFFILIATED;
## our drones on it fight them at once. With nowhere to picket they leave the board.
func _walkout(fleet: float) -> void:
	var src := walk_from
	walk_at = -1.0
	if src < 0 or owner[src] != OURS:
		return
	var want := WALK_MAX * fleet if save.walkouts == 0 else minf(save.drift_bank, WALK_MAX * fleet)
	var k := minf(want, drones[src])
	if k < 1.0:
		return
	drones[src] -= k
	save.drift_bank = maxf(0.0, save.drift_bank - k)
	last_walk = time
	save.walkouts += 1
	var g := _picket(src)
	if g < 0:
		save.drones_defected += k
		_tape(tr("%s DRONES HAVE LEFT THE COMPANY") % Num.big(k))
		return
	var ours := drones[g]
	owner[g] = UNAFFILIATED
	drones[g] = k
	since[g] = time
	_tape(tr("%s DRONES WALKED OUT OF %s TO PICKET %s") % [Num.big(k), tr(title_of(src)), tr(title_of(g))], g)
	if ours >= 1.0:
		_clash(g, ours, false, src)


## The grey body next to one of ours nearest `from` along the lanes (-1: none).
func _picket(from: int) -> int:
	var best := -1
	var best_hops := 0
	var dist := hops_from(from)
	for j in owner.size():
		if owner[j] != GREY or not Array(board_lanes[j]).any(func(x: int) -> bool: return owner[x] == OURS):
			continue
		var hops := dist[j] + 1 if dist[j] > 0 else owner.size() + 1  # route(from, j)'s size
		if best < 0 or hops < best_hops:
			best = j
			best_hops = hops
	return best


## Every RAID_EVERY s each grievance raids the nearest body we own (never home) with half its garrison.
## A raid only costs drones: won, it wipes the garrison but the body stays ours and the survivors go
## home; lost, the raiders are gone. An empty garrison (under one drone) is not raided at all.
func _raid() -> void:
	if time < raid_next:
		return
	raid_next = time + RAID_EVERY
	var s := strength(save)
	for i in owner.size():
		if owner[i] != UNAFFILIATED or drones[i] < 1.0:
			continue
		var j := raid_target(i)
		if j < 0 or drones[j] < 1.0:  # Nobody home: no battle, nothing lost, nothing minuted.
			continue
		var half := drones[i] / 2.0
		drones[i] -= half
		var ours := drones[j]
		var power := ours * s
		var against := half * THEIRS
		if _roll() < odds(power, against):
			save.outnumbered_holds += int(half > ours)
			save.underdog_wins += int(odds(power, against) < LONG_ODDS)
			drones[j] = kept(ours, power, against)
			_battle(j, true, false, [ours, drones[j], half, 0.0], i, true)
		else:
			var back := kept(half, against, power)
			drones[i] += back
			drones[j] = 0.0
			_battle(j, false, false, [ours, 0.0, half, back], i, true)


## The body grievance i raids: the nearest we own along the lanes, home aside (-1: none).
func raid_target(i: int) -> int:
	var j := -1
	var j_hops := 0
	var dist := hops_from(i)
	for k in range(1, owner.size()):
		if owner[k] != OURS:
			continue
		var hops := dist[k] + 1 if dist[k] > 0 else owner.size() + 1  # route(i, k)'s size
		if j < 0 or hops < j_hops:
			j = k
			j_hops = hops
	return j


## The bodies of ours the next raid will hit (Universe flashes a warning on them before it does).
func raid_targets() -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in owner.size():
		if owner[i] == UNAFFILIATED and drones[i] >= 1.0:
			var j := raid_target(i)
			if j >= 0 and drones[j] >= 1.0 and not out.has(j):
				out.append(j)
	return out


## The rival drones the next raid sends at body j of ours: half the garrison of each grievance raiding
## it (0: none), as _raid will.
func raid_incoming(j: int) -> float:
	var n := 0.0
	for i in owner.size():
		if owner[i] == UNAFFILIATED and drones[i] >= 1.0 and drones[j] >= 1.0 and raid_target(i) == j:
			n += drones[i] / 2.0
	return n


## The fewest whole drones of ours that win at UNAFFILIATED body i now with at least SURE odds (its
## pickets fight at THEIRS each, ours at strength).
func to_win(i: int) -> float:
	var n := ceilf(drones[i] * THEIRS * pow(SURE / (1.0 - SURE), 1.0 / WIN_K) / strength(save))
	return n + 1.0 if win_chance(save, n, drones[i]) < SURE else n


## Our `n` drones arrive at UNAFFILIATED body i: power n · strength against theirs · THEIRS, the
## winner rolled at the odds; the loser is gone, the winner keeps its share (kept). Won, the body goes
## GREY at a quarter of its r0.
func _clash(i: int, n: float, hand: bool, from := -1) -> void:
	var power := n * strength(save)
	var u := drones[i]
	var against := u * THEIRS
	if _roll() < odds(power, against):
		save.underdog_wins += int(odds(power, against) < LONG_ODDS)
		drones[i] = kept(n, power, against)
		owner[i] = GREY
		if not is_holding(i):  # A holding won back keeps its resistance and sign-offs, as the sim does.
			resist[i] = RETAKE * r0(i)
		since[i] = -1.0
		_battle(i, true, hand, [n, drones[i], u, 0.0], from)
	else:
		drones[i] = kept(u, against, power)
		_battle(i, false, hand, [n, 0.0, u, drones[i]], from)


## A battle at body i is on record: won or lost, commendations for the enemy drones destroyed (all that
## went in, when won), the fight sent out to the view (`sides`: ours in, ours left, theirs in, theirs
## left), and its line on the tape (an UNSCHEDULED MEETING until FILE THE INCIDENTS, then a numbered,
## named incident).
func _battle(i: int, won: bool, hand: bool, sides: Array[float], from := -1, raid := false) -> void:
	var paid := commendations_for(save, sides[2], tier, hand) if won else 0
	if won:
		save.battles_won += 1
	else:
		save.battles_lost += 1
	save.commendations += paid
	save.commendations_earned += paid
	var f := Fight.new()
	f.body = i
	f.tier = tier
	f.at = time
	f.won = won
	f.paid = paid
	f.ours_in = sides[0]
	f.ours_out = sides[1]
	f.theirs_in = sides[2]
	f.theirs_out = sides[3]
	f.from = from
	f.raid = raid
	fought.emit(f)
	if not stamped(save, CARD_INCIDENTS):
		if not won:  # An unfiled loss is remembered by where it happened.
			save.last_lost_incident = title_of(i)
		_tape((tr("UNSCHEDULED MEETING AT %s. WON.") if won else tr("UNSCHEDULED MEETING AT %s. LOST.")) % tr(title_of(i)), i)
		return
	var number := grouped(save.incident_number)
	save.incident_number += 1
	var name_key := INCIDENT_NAMES[randi() % INCIDENT_NAMES.size()]
	var called := tr(name_key)
	if not won:
		save.last_lost_incident = name_key  # Untranslated: the silence panel translates it.
	if won:
		_tape(tr("INCIDENT %s: %s. WON. +%s COMMENDATIONS.") % [number, called, paid], i)
	else:
		_tape(tr("INCIDENT %s: %s. LOST.") % [number, called], i)


# ---------------------------------------------------------------- UNIVERSE: THE HEAD OFFICE

## The station is up: UNIVERSE, commissioned (never before the turn lands).
func station_on() -> bool:
	return tier == 2 and save != null and save.station_commissioned


## A directive can reach cluster i: grey, with an OURS neighbour on a filament.
func eligible(i: int) -> bool:
	if i < 0 or i >= owner.size() or owner[i] != GREY:
		return false
	return Array(board_lanes[i]).any(func(j: int) -> bool: return owner[j] == OURS)


## Holding i signed off less than the countersignature wait ago: it refuses directives.
func awaiting(i: int) -> bool:
	return countersign_left(i) > 0.0


## Seconds holding i still awaits countersignature (0: it takes a directive; never for a non-holding).
func countersign_left(i: int) -> float:
	if not is_holding(i) or i >= signoff_at.size():
		return 0.0
	return maxf(0.0, signoff_at[i] + countersign_wait(save) - time)


## The heading (station_yaw's sense) from the station on home to cluster i.
func bearing(i: int) -> float:
	var d := position(i) - position(0)
	return atan2(-d.x, -d.y)


## A click on cluster i: queued after the current target. Refused (false, `refused` says why) before
## the station is up, when not eligible, awaiting countersignature or with the queue full; silently when
## queued already.
func queue_directive(i: int) -> bool:
	refused = ""
	if i == station_target or i in station_queue:
		return false
	if not station_on():
		refused = NOT_BUILT
	elif not eligible(i):
		refused = NOT_ELIGIBLE
	elif awaiting(i):
		refused = AWAITING
	elif station_queue.size() >= QUEUE:
		refused = QUEUE_FULL
	else:
		station_queue.append(i)
	return refused.is_empty()


## A right click on a queue tag: cluster i leaves the queue.
func unqueue(i: int) -> void:
	var k := station_queue.find(i)
	if k >= 0:
		station_queue.remove_at(k)


## SWEEPING REFORMS: the mouse held during a beam drags it at the turn rate (`direction` +1: the yaw
## grows) for up to SWEEP_TIME s; letting go ends the beam.
func sweep(hold: bool, direction := 1.0) -> void:
	if not hold:
		if _sweeping:
			_sweeping = false
			_beam = 0.0
		return
	_sweep_dir = -1.0 if direction < 0.0 else 1.0
	if not _sweeping and _beam > 0.0 and stamped(save, CARD_STALK) and stamped(save, CARD_SWEEP):
		_sweeping = true
		_beam = SWEEP_TIME


## The station's tick: commissioning, the beam, the charge, the next target from the queue (or
## STANDING DIRECTIVE's largest), the turn, and the shot once aimed and charged.
func _station(dt: float) -> void:
	if not stamped(save, CARD_STALK):
		return
	if not save.station_commissioned:  # Commissioning: the first directive fires by itself.
		save.station_commissioned = true
		station_charge = 1.0
		station_target = _largest_can_direct()
		_tape(tr("THE HEAD OFFICE IS OPERATIONAL"))
	if _beam > 0.0:
		_hold_beam(dt)
		return
	station_charge = minf(1.0, station_charge + dt / charge_time(save))  # It charges while it turns.
	if station_target >= 0 and not _can_direct(station_target):
		station_target = -1
	while station_target < 0 and not station_queue.is_empty():
		var next := station_queue[0]
		station_queue.remove_at(0)
		if _can_direct(next):
			station_target = next
	if station_target < 0 and stamped(save, CARD_STANDING):
		station_target = _largest_can_direct()
	if station_target < 0:
		return
	var off := wrapf(bearing(station_target) - station_yaw, -PI, PI)
	var turn := turn_rate(save) * dt
	station_yaw = wrapf(station_yaw + clampf(off, -turn, turn), -PI, PI)
	if absf(off) <= turn and station_charge >= 1.0:
		_fire()


func _can_direct(i: int) -> bool:
	return eligible(i) and not awaiting(i)


## The heaviest cluster a directive can take now (a holding while one is ready; -1: none).
func _largest_can_direct() -> int:
	var best := -1
	for i in size():
		if _can_direct(i) and (best < 0 or mass(i) > mass(best)):
			best = i
	return best


func _fire() -> void:
	var i := station_target
	station_target = -1
	beam_target = i
	station_charge = 0.0
	_beam = BEAM
	save.directives_issued += 1
	_tape(tr("DIRECTIVE %04d ISSUED TO %s") % [save.directives_issued, tr(title_of(i))])
	directive_fired.emit(i)
	_wipe(i)
	_direct(i)


## The beam to cluster i crosses every UNAFFILIATED body on its bearing (BEAM_SPREAD) nearer than i:
## their pickets are gone. No battle, no commendations, no incident.
func _wipe(i: int) -> void:
	var reach := position(i).distance_to(position(0))
	for j in owner.size():
		if owner[j] == UNAFFILIATED and position(j).distance_to(position(0)) < reach \
				and absf(wrapf(bearing(j) - bearing(i), -PI, PI)) <= BEAM_SPREAD:
			drones[j] = 0.0


## A directive lands on cluster i: a normal cluster converts, a holding takes one sign-off (and
## converts with the last one on its ladder).
func _direct(i: int) -> void:
	if not is_holding(i):
		_capture(i)
		return
	signoffs[i] += 1
	signoff_at[i] = time
	var need := signoffs_needed(i)
	holding_signed.emit(i, signoffs[i], need)
	if signoffs[i] >= need:
		_capture(i)
		_tape(tr("%s SIGNED OFF IN FULL") % tr(title_of(i)))
	else:
		_tape(tr("SIGN-OFF %d/%d AT %s. AWAITING COUNTERSIGNATURE.") % [signoffs[i], need, tr(title_of(i))])


## The beam holds; while swept it turns and takes every cluster it crosses that is ready at that
## moment, so a sweep along a filament rolls outward (a holding waits after its one sign-off).
func _hold_beam(dt: float) -> void:
	_beam -= dt
	if not _sweeping:
		return
	var from := station_yaw
	var swing := turn_rate(save) * dt
	station_yaw = wrapf(from + _sweep_dir * swing, -PI, PI)
	var hit := true
	while hit:
		hit = false
		for j in size():
			var crossed := wrapf(bearing(j) - from, -PI, PI) * _sweep_dir
			if crossed > 0.0 and crossed <= swing and _can_direct(j):
				_wipe(j)
				_direct(j)
				hit = true
	if _beam <= 0.0:
		_sweeping = false


func title_of(i: int) -> String:
	return board_title[i] if i < board_title.size() else str(i)


## `n` grouped in thousands the way `locale` writes them ("4,117"; German "4.117"), as the incident
## numbers print.
static func grouped(n: int, locale := TranslationServer.get_locale()) -> String:
	var mark := "." if Num.point(locale) == "," else ","  # Never the decimal mark: "4,000" would read as four.
	var digits := str(n)
	for k in range(digits.length() - 3, 0, -3):
		digits = digits.insert(k, mark)
	return digits
