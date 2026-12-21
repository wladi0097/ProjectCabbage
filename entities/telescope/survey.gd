class_name Survey
extends RefCounted
## THE SURVEY (research/chapter4-survey.md §3, research/survey-interface-contract.md): the board seen
## through the telescope after the rocket launch, a Galcon board run as a pure sim. Owned bodies build
## drones, drones fly between bodies and convert grey ones. TelescopeView holds the one Survey,
## `load_from(save)` and `load_board(planets)` once, then `step(delta)` every frame, also with the view
## closed. Universe reads `angle`, `owner`, `progress` and `fleets` to draw it. Numbers come from
## tools/survey_sim.py (tuned by `pace.py check`): change them only together with the sim.
## SYSTEM (slice 1) and GALAXY (slice 2: lanes, walkouts, UNAFFILIATED raids, clashes,
## incidents, the merger and the tier turn). UNIVERSE (slice 3): THE HOLDINGS (1 to 3 shots each) and
## THE HEAD OFFICE station (turn, charge, click queue, directives).

## A body converts: its index on the board. The capture beat and the boss reports hang off it.
signal captured(index: int)
## THE HEAD OFFICE fired a directive at cluster `target` (the beam starts now, BEAM s).
signal directive_fired(target: int)
## Holding `index` took a sign-off: `signed` of the `needed` on its ladder.
signal holding_signed(index: int, signed: int, needed: int)
## The tier sealed (can_seal): it files itself, no dial. The listener loads the next tier's Planets
## and calls advance(planets). After a reload a sealed board that never turned sends it once more.
signal tier_sealed(tier: int)
## A line for the survey tape (incidents, walkouts, the merger); the view no longer shows it (user 2026-12-20: state, not news).
signal taped(line: String)
## A clash or raid was fought (Universe.fight plays it on the board; the outcome is already settled).
signal fought(fight: Fight)
## Drones went out (send): by hand, or by OVERFLOW (`fleet.hand` false).
signal sent(fleet: Fleet)
## Something on the board the view gives a sound (TelescopeView._on_noted): one of the NOTE_* names,
## `amount` its size (LANDED: the drones that landed, WALKOUT: the drones that walked; 0 for the rest).
signal noted(what: StringName, amount: float)

## noted's names. LANDED: a fleet set down on its own or a grey body (a garrison join, conversion work).
## FIRST_CAPTURE: the tier's first body converted (the Moon on SYSTEM; noted before `captured`).
const NOTE_LANDED := &"landed"
const NOTE_FIRST_CAPTURE := &"first_capture"
const NOTE_ONE_PERCENT := &"one_percent"
const NOTE_SEALED := &"sealed"
const NOTE_COMPLETE := &"complete"
const NOTE_WORKS_COUNCIL := &"works_council"
const NOTE_WALKOUT := &"walkout"
const NOTE_PICKETS_CLEARED := &"pickets_cleared"
## The three strike stages: a council calmed by clicks (CALMED), a strike the police ended (RESTORED), one
## left too long that turned hostile (ESCALATED).
const NOTE_CALMED := &"calmed"
const NOTE_RESTORED := &"restored"
const NOTE_ESCALATED := &"escalated"

const Events := preload("res://globalScripts/game_events.gd")
## SYSTEM's Moon (index): the first open's lesson sends there (teaching).
const MOON := 1
const GREY := 0
const OURS := Events.SURVEY_OURS
const UNAFFILIATED := 2  # GALAXY: a strike left too long (stage 3), hostile: it raids us and must be fought.
const STRIKING := 3  # GALAXY: a body of ours on strike (stage 2): it hires nothing and the police are on their way.

## Drones/s an owned body builds per point of its r0, and resistance a drone takes off per second.
const BUILD := 0.009  # 0.006 until 2026-12-20: conversion now spends interns (INTERN_WORK), tools/survey_sim.py
const CONVERT := 0.25
## Converting costs interns (user 2026-12-20, Galcon's rule): each one wears INTERN_WORK of a grey body's
## resistance down (× the conversion upgrades: intern_work) and is used up doing it, so a body of r0 R takes
## R / intern_work interns. A fleet too small is spent and the wear stays for the next wave; what is left
## after the capture stays on as the body's staff (the spent ones are gone).
const INTERN_WORK := 8.0  # tools/survey_sim.py: 4 never finishes GALAXY, 8 a 10K SYSTEM fleet pays 2.5K for Jupiter
## Board widths a drone flies per second at base on SYSTEM (42.9 s across it; user 2026-12-20: a third of
## the old 0.07, so EXPEDITED TRANSIT, ×1.5 a step, every trip a third shorter, SurveyTree.STEP, is
## bought, not skipped). Each zoom-out tier flies at half the one before (TIER_PACE): 18 s a GALAXY lane
## hop, 36 s a UNIVERSE one (HOP).
const SPEED := 0.07 / 3.0
const TIER_PACE: Array[float] = [1.0, 0.5, 0.25]
## A drag sends the survey slider's share of the body's whole drones (save.survey_send_share, HAND
## by default), never less than one. The slider runs SEND_MIN..1 in SEND_STEP steps.
const HAND := 1.0
const SEND_MIN := 0.05
const SEND_STEP := 0.05
## A hand send costs from GALAXY on (user 2026-12-20; SYSTEM stays free, OVERFLOW always is): coins in
## step with the interns it takes (half the interns, half the price), whatever body they go to:
## SEND_PRICE[tier] for the company's whole fleet (fleet_total, never counted under SEND_FLOOR), so n
## interns cost SEND_PRICE · n / max(fleet, SEND_FLOOR) (GALAXY: a first send of ~35K interns $5M, about 50 s
## of the income there, 100 of them $14K; UNIVERSE: the whole fleet $1B, under a minute of it). Per share of
## the fleet, not a fixed price per intern: the fleets grow from thousands to 1e50 over the survey, and
## one price per intern would make the first sends free or the late ones unpayable. Paid at the release.
## Into a war zone (rivals on the target, or a raid on its way to it) Findings as well, WAR_PRICE[tier]
## the same way (GALAXY: ¶100K), never over half the Findings limit. A send the company cannot pay is
## refused (OVER_BUDGET with the bill).
const SEND_PRICE: Array[float] = [0.0, 5.0e6, 1.0e9]
const WAR_PRICE: Array[float] = [0.0, 1.0e5, 5.0e5]
const SEND_FLOOR := 35000.0  # A fleet shrunk to a handful still sends a hundred for next to nothing.
const OVER_BUDGET := "OVER BUDGET · %s"
## The cap (user 2026-12-06): an owned body holds at most CAP_SECONDS s of its own hiring (hire_cap: a
## bigger body holds more). A full body stops hiring, unless OVERFLOW runs its drawn route (`standing`):
## then it keeps a reserve (RESERVE of its cap, by the SURVEY sheet's RESERVE steps) and every
## AUTO_PERIOD s sends all it holds above that, as one fleet, and keeps hiring (user 2026-12-06: only the
## new hires past a full cap was too slow). Drones sent in, and the fleet carried over at a tier turn, may
## stand over the cap of a body with no route: only hiring stops.
## OVERFLOW never starts a fight: a route to (or through) a body rivals hold pauses (route_paused) until
## it is theirs no more, and a body a raid is about to hit (RAID_WARN) keeps its staff; paused, a full
## body stops hiring like one with no route.
const CAP_SECONDS := 90.0  # tools/survey_sim.py: 90 s costs the hand player nothing against no cap (UNIVERSE at 61.3 min either way), 60 s 2.3 min; a steered OVERFLOW finishes UNIVERSE in 22 min against 31 unsteered
const AUTO_PERIOD := 1.0
## The share of its cap a routed body keeps at home, by the SURVEY sheet's RESERVE chain level (0-5;
## user 2026-12-20: 80% at first, five steps down to 10%).
const RESERVE: Array[float] = [0.8, 0.6, 0.45, 0.3, 0.2, 0.1]
## With under one drone and nothing building for this long, one drone leaves home free.
const FREE_DRONE := 10.0
## A tier seals at this share of the board's nodes OURS (and the boss OURS), and files itself.
const FILE_SHARE := 0.75
## The sim turns orbits at this share of the authored orbit_speed.
const ORBIT_SCALE := 0.25
## Per tier: twice the largest top-level orbit distance (SYSTEM: Pluto's 47, GALAXY: ORION SPUR's 44.8,
## UNIVERSE: AUBERGINE CAPITAL's 64.1177 on the doubled board, drawn 1.3 times wider; GALAXY: PEA-SEUS K's 60.054).
## SYSTEM flights are measured in it.
const BOARD_WIDTH: Array[float] = [94.0, 120.108, 128.2354]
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
## OVERFLOW's lesson (overflow_teaching): any order but its route from home, or a camera move.
const OVERFLOW_FIRST := "OVERFLOW FIRST · PER PROCEDURE"
## In save.tooltips_seen once OVERFLOW's lesson is over (the first route drawn). The key of the old hint.
const OVERFLOW_SEEN := "DRAG OVERFLOW ONTO THE NEXT BODY."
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
## Each BOOST point in a stat (save.spec) multiplies it by 1 + POINT.
const POINT := 0.25
## Strikes come in three stages (user 2026-12-21; tools/survey_sim.py tunes them).
## 1 UNREST: from the DRIFT_POINTS-th BOOST point bought the drift bank grows by fleet · DRIFT_K · points^1.2
## per second (RETENTION SCHEME ×0.8 a step). Past DRIFT_AT of the fleet, WALK_GAP s after the last council
## and with under GRIEVANCES strikes open, a works council forms on a body of ours: its unrest meter (unrest)
## starts at UNREST_START and is full WALK_WARN s later, when up to WALK_MAX of the fleet walks out. Each
## click on the body (calm) takes CALM off the meter; emptied, the council disbands and the bank pays for it.
## A click a second only slows the meter; five a second empty it from half full in about 3.5 s.
## 2 STRIKE: the walkers stay on the body, which turns STRIKING (it hires nothing; the loyal rest fly to
## our nearest body). POLICE units fly out to it, one ship each, from our body nearest it (POLICE_HOP s a
## lane hop), and every unit on site takes one off its RESTORE units of work a second; done, it is ours
## again with the walkers back at work. Interns sent by hand may fight the walkers instead (win: ours).
## 3 HOSTILE: still on strike STRIKE_TIME s after the walkout, it turns UNAFFILIATED: fought for, raiding.
const DRIFT_K := 1.0e-3
const DRIFT_POINTS := 2
const DRIFT_AT := 0.05
const WALK_GAP := 45.0
const WALK_WARN := 15.0
const WALK_MAX := 0.15
const UNREST_START := 0.25
const CALM := 0.04
const STRIKE_TIME := 55.0
const RESTORE := 40.0
const POLICE_HOP := 10.0
## Police units by the SURVEY sheet's COMPANY POLICE level (0-3); PATROL steps fly them faster and
## MEDIATION steps make them work faster (SurveyTree.STEP).
const POLICE: Array[int] = [1, 2, 3, 4]
## At most GRIEVANCES strikes (STRIKING and UNAFFILIATED bodies) at once (user 2026-12-21): no council past
## that, and an old save holding more wars raids only from its first GRIEVANCES.
const GRIEVANCES := 2
## Strikes (walkouts, so raids too) only from STRIKE_OWNED bodies of ours on the board (user 2026-12-21: 17);
## the drift bank waits until then, so the first one never comes with a backlog.
const STRIKE_OWNED := 17
## One raid every RAID_EVERY s, the grievances taking turns (never two at once), with half the raider's
## garrison; their drones fight at THEIRS each. A body won back goes GREY at RETAKE of its r0. The seal
## waits for grievances older than GRIEVANCE_OLD s.
const RAID_EVERY := 40.0
## Rival attacks (a raid, a walkout) start at least this many seconds apart.
const RAID_GAP := 20.0
## The board warns of a raid this many seconds before it hits (long enough to send staff in or pull
## them out); OVERFLOW holds the target's hires meanwhile.
const RAID_WARN := 8.0
const THEIRS := 1.75
const RETAKE := 0.25
const GRIEVANCE_OLD := 60.0
## Battles are numbered from here.
const INCIDENT_FIRST := 4117
const INCIDENT_NAMES: Array[String] = ["Q3 ALIGNMENT", "RESTRUCTURING", "TOWN HALL", "PERFORMANCE REVIEW",
		"RIGHTSIZING", "TRUST FALL", "LISTENING SESSION", "HOSTILE TAKEOVER", "EXIT INTERVIEW", "GARDEN LEAVE",
		"MANDATORY FUN DAY", "BRING YOUR DRONE TO WORK DAY"]

## Desk cards the sim reads (UpgradeDesk.CARDS, stamped).
const CARD_DRONE := UpgradeDesk.DRONE_CARD
const CARD_REPLICATION := "replication_clause"
const CARD_ORDERS := "standing_orders"
const CARD_SUN := "rezone_sun"
const CARD_AGILE := "agile"
## THE HEAD OFFICE: one card since 2026-12-06 (STANDING DIRECTIVE and SWEEPING REFORMS are retired).
const CARD_STALK := "station_stalk"

## THE HOLDINGS, smallest (by mass) to largest (user 2026-12-06): the shots (sign-offs) each takes, the
## base charges each shot at it needs (shot_time; a normal cluster needs one), and what it hires once
## signed off, times TOP_R0 (hire_r0). 15 shots in all; tools/survey_sim.py tunes them.
const SHOTS: Array[int] = [1, 1, 1, 2, 2, 2, 3, 3]
const SHOT_CHARGE: Array[float] = [2.5, 4.0, 4.5, 5.0, 6.5, 7.0, 8.5, 10.0]
const HIRE_LADDER: Array[float] = [1.0, 1.5, 2.0, 3.0, 4.5, 6.5, 9.0, 12.0]
## THE HEAD OFFICE (§5): seconds to a base charge (SHORTER NOTICE PERIOD), degrees a second it turns
## (fixed since STRATEGIC PIVOT went: a turn never outlasted a charge), seconds the beam holds,
## directives it can queue. The tree's steps: SurveyTree.STEP.
const CHARGE := 22.0
const TURN := 12.0
const BEAM := 1.2
const QUEUE := 3
## Why a directive was refused (`refused`).
const NOT_ELIGIBLE := "NO STANDING. NOT NEXT TO A CLUSTER OF OURS."
const QUEUE_FULL := "QUEUE FULL"
const NOT_BUILT := "THE HEAD OFFICE IS NOT YET BUILT."
## The beam wipes the UNAFFILIATED pickets on its line nearer than its target (§5): within this much of
## the target's bearing (radians; the side clusters sit 12° off their filament).
const BEAM_SPREAD := deg_to_rad(6.0)
## Long ago (flagged_at before any tape line).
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
	## Drone 1 rides in it (EMPLOYEE OF THE MONTH's trail follows it).
	var drone_1: bool
	## The bodies it flies through, source to target (lane boards; [source, target] on SYSTEM).
	var path: PackedInt32Array


## A battle as the view plays it: at which body, on which tier, when (sim s), won or lost, the
## and each side's drones going in and left after (the sim's result).
class Fight:
	var body: int
	var tier: int
	var at: float
	var won: bool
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
## them).
var owner := PackedByteArray()
var resist := PackedFloat64Array()
var drones := PackedFloat64Array()
## OVERFLOW's drawn routes (lane boards), per node: the body a full body sends its hires to (-1: none,
## it stops hiring when full). Set by a drag from the OVERFLOW tab (set_standing), cleared by dragging it back (clear_standing).
var standing := PackedInt32Array()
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
## Per node: the sim time it went on strike (STRIKING) or turned UNAFFILIATED (-1: neither). A STRIKING
## body's `resist` is the police work its strike still takes (RESTORE to 0).
var since := PackedFloat64Array()
## Police in flight (Fleet: count units, out to a STRIKING body or home again) and police units at work
## on each body. Not saved: on load every unit is free and flies out again.
var police: Array[Fleet] = []
var police_on := PackedFloat64Array()
## The announced walkout: when it walks (-1: none) and from which body; the last walkout's time; the
## next raid's time.
var walk_at := -1.0
var walk_from := -1
var last_walk := -WALK_GAP
var raid_next := RAID_EVERY
## Whose turn it is among the raiders (raider), and when the last raid was fought. Not saved.
## ponytail: lost on load, so one gap after a load may run short; save them if that ever shows.
var raid_turn := 0
## STRIKE_OWNED, for this board (the tests' 16-body lane board lowers it).
var strike_owned := STRIKE_OWNED
var last_raid := NEVER
## The body the last tape line named (-1: none) and when (_tape; Universe pulses it for a few seconds).
## Not saved.
var flagged := -1
var flagged_at := NEVER
## Per body of ours: the sim time its OVERFLOW route last sent (Universe pulses the route's arrow). Not saved.
var standing_fired := {}
## UNIVERSE, per node: the shots (sign-offs) a holding has taken.
var signoffs := PackedByteArray()
## THE HEAD OFFICE (UNIVERSE, once commissioned: station_on). Heading in radians as HeadOffice.set_yaw
## takes it (0: the barrel along -Z), seconds charged (up to the target's shot_time; charge_fraction),
## the cluster it is turning to (-1: none; a holding stays the target until signed off in full), the
## queued directives after it (at most QUEUE), whether the beam is on.
var station_yaw := 0.0
var station_charge := 0.0
var station_target := -1
var station_queue := PackedInt32Array()
var station_firing: bool:
	get:
		return _beam > 0.0
## Seconds of beam left. Not saved.
var _beam := 0.0
## The cluster the last directive went to (the beam is drawn that long while station_firing; -1:
## none yet). Not saved.
var beam_target := -1
## holding_rank by index for the board loaded (empty: not ranked yet). Not saved.
var _rank := PackedInt32Array()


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
	last_raid = NEVER
	signoffs = data.survey_signoffs.duplicate()
	if signoffs.size() != owner.size():  # A save from before THE HOLDINGS.
		signoffs.resize(owner.size())
		signoffs.fill(0)
	station_yaw = data.station_yaw
	station_charge = data.station_charge
	station_target = data.station_target
	station_queue = data.station_queue.duplicate()
	standing = data.survey_standing.duplicate()
	if standing.size() != owner.size():  # A save from before the drawn routes.
		standing.resize(owner.size())
		standing.fill(-1)
	_beam = 0.0
	fleets.clear()
	police.clear()
	police_on = PackedFloat64Array()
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
	to.survey_auto_next = auto_next
	to.survey_idle = idle
	to.survey_sealed = sealed
	to.survey_since = since
	to.survey_walk_at = walk_at
	to.survey_walk_from = walk_from
	to.survey_last_walk = last_walk
	to.survey_raid_next = raid_next
	to.survey_signoffs = signoffs
	to.station_yaw = station_yaw
	to.station_charge = station_charge
	to.station_target = station_target
	to.station_queue = station_queue
	to.survey_standing = standing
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


## OVERFLOW runs: the card is stamped and its switch on the DRONE SPECIFICATION panel is on
## (save.survey_autopilot).
static func autopilot_on(of: SaveGame) -> bool:
	return stamped(of, CARD_ORDERS) and of.survey_autopilot


## BOOST points allocated to `stat` ("speed", "replication", "conversion", "combat"; the DRONE
## SPECIFICATION panel writes save.spec) and what they multiply it by (+25% a point; "combat" adds clash
## strength instead: strength). Points an old save put in the retired "orders" stat count as unassigned.
static func spec_points(of: SaveGame, stat: String) -> int:
	return int(of.spec.get(stat, 0))


static func spec_mult(of: SaveGame, stat: String) -> float:
	return 1.0 + POINT * spec_points(of, stat)


## An HR chain of the SURVEY tree (SurveyTree.STEP: hazard, retention) to the power of its level.
static func hr_mult(of: SaveGame, chain: String) -> float:
	return SurveyTree.mult(of, chain)


## Drones/s an owned body hiring as resistance `resistance` builds (0 before SELF-REPLICATION CLAUSE;
## hire_r0 gives a body's).
static func build_rate(of: SaveGame, resistance: float) -> float:
	if not stamped(of, CARD_REPLICATION):
		return 0.0
	return BUILD * resistance * build_mult(of) * spec_mult(of, "replication")


## Interns under this on a grey body are all spent (the last of them never lingers as a fraction).
const SPENT := 0.01


## Resistance one intern wears off a grey body before it is used up (INTERN_WORK × the conversion upgrades).
static func intern_work(of: SaveGame) -> float:
	return INTERN_WORK * conversion_mult(of) * spec_mult(of, "conversion")


## Resistance one drone takes off a grey body per second.
static func conversion_rate(of: SaveGame) -> float:
	return CONVERT * conversion_mult(of) * spec_mult(of, "conversion")


## Board widths a drone flies per second on board `tier` (TIER_PACE: half again each tier out).
static func flight_speed(of: SaveGame, on_tier := 0) -> float:
	return SPEED * TIER_PACE[clampi(on_tier, 0, TIER_PACE.size() - 1)] * speed_mult(of) * spec_mult(of, "speed")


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


## THE HEAD OFFICE: seconds to a base charge (SHORTER NOTICE PERIOD), radians a second it turns.
static func charge_time(of: SaveGame) -> float:
	return CHARGE * SurveyTree.mult(of, "notice")


static func turn_rate(_of: SaveGame) -> float:
	return deg_to_rad(TURN)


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


## Holding i's rank in mass among the board's holdings, 0 the smallest (-1: not a holding).
func holding_rank(i: int) -> int:
	if _rank.size() != size():  # Ranked once per board (set_board clears it): progress asks every frame.
		_rank.resize(size())
		for k in size():
			_rank[k] = _rank_of(k)
	return _rank[i]


func _rank_of(i: int) -> int:
	if not is_holding(i):
		return -1
	var rank := 0
	for j in size():
		rank += int(j != i and is_holding(j) and (mass(j) < mass(i) or (mass(j) == mass(i) and j < i)))
	return mini(rank, SHOTS.size() - 1)


## The shots holding i takes: SHOTS by its rank (0: not a holding).
func signoffs_needed(i: int) -> int:
	var rank := holding_rank(i)
	return SHOTS[rank] if rank >= 0 else 0


## Seconds THE HEAD OFFICE charges a shot at cluster i: a base charge, times SHOT_CHARGE for a holding.
func shot_time(i: int) -> float:
	var rank := holding_rank(i) if i >= 0 else -1
	return charge_time(save) * (SHOT_CHARGE[rank] if rank >= 0 else 1.0)


## The charge as a share of the shot at the current target (of a base charge with none), 0..1.
func charge_fraction() -> float:
	return clampf(station_charge / shot_time(station_target), 0.0, 1.0)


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
	if tier == 2 and started():
		_end_strikes()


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
	if tier == 1 and owner.size() == GALAXY_48.size() and size() == GALAXY_48[-1] + 1:
		_trim_galaxy()
		if save != null:
			write(save)
		return
	var carried := 0.0
	for i in owner.size():
		if not rival(i):
			carried += drones[i]
	var was_sealed := sealed
	_start(tier, carried)
	sealed = was_sealed
	if save != null:
		write(save)


## The 48-node GALAXY's index on today's 38-node board (-1: one of the 10 filler bodies trimmed 2026-12-20,
## tools/make_galaxy_board.py map).
const GALAXY_48: Array[int] = [0, 1, 2, 3, 4, 5, 6, -1, 7, -1, 8, 9, -1, 10, 11, 12, -1, 13, -1, -1, 14, 15, 16, 17,
		18, 19, 20, 21, 22, 23, -1, 24, -1, 25, 26, 27, 28, 29, 30, -1, 31, 32, 33, 34, -1, 35, 36, 37]


## A GALAXY save from the 48-node board: every body left keeps its owner, drones, resistance, grievance
## clock and route (a route to a trimmed body is dropped); interns on a trimmed body go home, pickets on
## one walk off, and a walkout announced from one is called off.
func _trim_galaxy() -> void:
	var was_owner := owner
	var was_resist := resist
	var was_drones := drones
	var was_standing := standing
	var was_since := since
	var n := size()
	owner = PackedByteArray()
	owner.resize(n)
	resist = board_r0.duplicate()
	drones = PackedFloat64Array()
	drones.resize(n)
	standing = PackedInt32Array()
	standing.resize(n)
	since = PackedFloat64Array()
	since.resize(n)
	signoffs = PackedByteArray()
	signoffs.resize(n)  # UNIVERSE's: none on GALAXY.
	for old in GALAXY_48.size():
		var k := GALAXY_48[old]
		if k < 0:
			if was_owner[old] != UNAFFILIATED and was_owner[old] != STRIKING:
				drones[0] += was_drones[old]
			continue
		owner[k] = was_owner[old]
		resist[k] = was_resist[old]
		drones[k] += was_drones[old]
		since[k] = was_since[old]
		var to := was_standing[old]
		standing[k] = GALAXY_48[to] if to >= 0 else -1
	walk_from = GALAXY_48[walk_from] if walk_from >= 0 else -1
	if walk_from < 0:
		walk_at = -1.0


## A UNIVERSE save from before the doubled board (37 nodes, 2026-11-29): the board only grew at the end
## (tools/make_universe_board.py keeps every old index), so each old node keeps its owner, drones,
## resistance, sign-offs and routes, and the new clusters open grey and untouched.
func _grow() -> void:
	var n := size()
	for i in range(owner.size(), n):
		owner.append(GREY)
		resist.append(board_r0[i])
		drones.append(0.0)
		standing.append(-1)
		since.append(-1.0)
		signoffs.append(0)


## The board as plain numbers (tests, and load_board).
func set_board(mass_of: PackedFloat64Array, r0_of: PackedFloat64Array, lanes: Array[PackedInt32Array] = [],
		titles := PackedStringArray()) -> void:
	board_mass = mass_of
	board_r0 = r0_of
	board_lanes = lanes
	board_title = titles
	_rank = PackedInt32Array()


## How far a grey body is converted (OURS 1, GREY 1 − r/r0, a grey holding its sign-offs / needed,
## UNAFFILIATED 0, STRIKING the share of its strike the police have ended).
func progress(i: int) -> float:
	if owner[i] == OURS:
		return 1.0
	if owner[i] == UNAFFILIATED:
		return 0.0
	if owner[i] == STRIKING:
		return clampf(1.0 - resist[i] / RESTORE, 0.0, 1.0)
	if is_holding(i):
		return float(signoffs[i]) / signoffs_needed(i) if i < signoffs.size() else 0.0
	return clampf(1.0 - resist[i] / r0(i), 0.0, 1.0)


## Converted Earths: Σ mass · progress. Partial conversion counts. A sealed tier counts whole
## (ABSORBED IN THE MERGER).
func converted() -> float:
	var total := 0.0
	for i in owner.size():
		total += mass(i) * (1.0 if sealed or owner[i] == STRIKING else progress(i))  # On strike: still ours on paper.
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


## Body i is held against us: walkers on strike (STRIKING) or hostile (UNAFFILIATED).
func rival(i: int) -> bool:
	return owner[i] == UNAFFILIATED or owner[i] == STRIKING


## Our drones: garrisons plus flights (walkers on strike are not ours).
func fleet_total() -> float:
	var total := 0.0
	for i in owner.size():
		if not rival(i):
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
## ponytail: one BFS per source per pass (pickets, raids): O(sources · lanes); cache per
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
	standing.resize(n)
	standing.fill(-1)
	since.resize(n)
	since.fill(-1.0)
	fleets.clear()
	police.clear()
	police_on = PackedFloat64Array()
	auto_next = AUTO_PERIOD
	idle = 0.0
	walk_at = -1.0
	walk_from = -1
	last_walk = -WALK_GAP
	raid_next = RAID_EVERY
	last_raid = NEVER
	signoffs.resize(n)
	signoffs.fill(0)
	station_yaw = 0.0
	station_charge = 0.0
	station_target = -1
	station_queue = PackedInt32Array()
	_beam = 0.0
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
	return widths / flight_speed(save, tier)


# ---------------------------------------------------------------- sends

## Sends from owned body `source` to `target`: floor(floor(drones) · share), never less than one (a
## drag: the slider's, HAND by default).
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
	if overflow_teaching():
		refused = OVERFLOW_FIRST
		return false
	if not reachable(source, target):
		refused = NO_STANDING if tier > 0 else OUT_OF_SCOPE if lesson_allows(target) else MOON_FIRST
		if tier > 0 and owner[target] == GREY and is_holding(target) and not route(source, target).is_empty():
			refused = HEAD_OFFICE_ONLY  # A route, but drones never touch a grey holding.
		return false
	if drones[source] < 1.0:
		refused = NO_STAFF
		return false
	var count := send_count(source, share)
	if hand:
		var bill := send_price(target, count, source)
		if not affords(bill):
			refused = TranslationServer.translate(OVER_BUDGET) % bill_text(bill)
			return false
		save.coins -= int(bill.coins)
		save.findings -= int(bill.findings)
	_dispatch(source, target, count, hand)
	return true


## What a hand send of `count` interns from `source` onto `target` costs: {coins, findings} (SEND_PRICE,
## WAR_PRICE for the whole fleet: in step with `count`; the target only decides whether Findings are due),
## × HOP_MARKUP for every lane hop past the first on the path it flies (hop_markup; user 2026-12-21: no
## moving interns across half the board on the cheap). `source` -1: one hop.
func send_price(target: int, count: float, source := -1) -> Dictionary:
	var at := clampi(tier, 0, SEND_PRICE.size() - 1)
	var on := target >= 0 and target < owner.size()
	var full := count / maxf(SEND_FLOOR, fleet_total()) * hop_markup(source, target) if on else 0.0
	var war := on and (rival(target) or raid_incoming(target) > 0.0)
	var findings := minf(WAR_PRICE[at] * full, save.findings_limit * 0.5) if war else 0.0
	return {coins = ceilf(SEND_PRICE[at] * full), findings = ceilf(findings)}


## Each lane hop past the first makes a hand send this much dearer.
const HOP_MARKUP := 1.2


## HOP_MARKUP^(hops - 1) for a send from `source` to `target` along the path it flies (route); 1 on SYSTEM
## (no lanes), with no source, or with no route.
func hop_markup(source: int, target: int) -> float:
	if tier == 0 or source < 0 or source == target:
		return 1.0
	return pow(HOP_MARKUP, maxi(route(source, target).size() - 2, 0))


## Whether the company holds `bill` ({coins, findings}).
func affords(bill: Dictionary) -> bool:
	return save.coins >= int(bill.coins) and save.findings >= int(bill.findings)


## What the company is short of `bill`: {coins, findings}, 0 where it holds enough.
func missing(bill: Dictionary) -> Dictionary:
	return {coins = maxf(0.0, bill.coins - save.coins), findings = maxf(0.0, bill.findings - save.findings)}


## The largest slider share (SEND_MIN..`share` in SEND_STEP steps) whose send from `source` onto `target`
## the company can pay; 0.0 if not even SEND_MIN.
func affordable_share(source: int, target: int, share: float) -> float:
	var steps := roundi(share / SEND_STEP)
	for k in range(steps, roundi(SEND_MIN / SEND_STEP) - 1, -1):
		if affords(send_price(target, send_count(source, k * SEND_STEP), source)):
			return k * SEND_STEP
	return 0.0


## A send's bill as the board prints it: "$5M", "$5M + ¶100K", "" when free.
static func bill_text(bill: Dictionary) -> String:
	var parts: Array[String] = []
	if bill.coins > 0.0:
		parts.append("$" + Num.big(bill.coins))
	if bill.findings > 0.0:
		parts.append("¶" + Num.big(bill.findings))
	return " + ".join(parts)


## Puts `count` drones from `source` in flight to `target` (send has checked the order).
func _dispatch(source: int, target: int, count: float, hand: bool) -> void:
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


## OVERFLOW's lesson is on (TelescopeView: the view sits close on home, the board answers only its steps):
## GALAXY, OVERFLOW stamped, until the first route is drawn (OVERFLOW_SEEN). A
## save already routing is marked seen without it; no reachable neighbour of home, no lesson yet.
func overflow_teaching() -> bool:
	if not started() or tier != 1 or sealed or not stamped(save, CARD_ORDERS) 			or save.tooltips_seen.has(OVERFLOW_SEEN):
		return false
	if standing.count(-1) < standing.size():
		save.tooltips_seen.append(OVERFLOW_SEEN)
		return false
	return overflow_target() >= 0


## The body OVERFLOW's lesson routes home onto: home's nearest lane neighbour a route reaches; -1 if none.
func overflow_target() -> int:
	var best := -1
	var best_d := INF
	for j in board_lanes[0] if board_lanes.size() > 0 else PackedInt32Array():
		var d := position(0).distance_to(position(j))
		if reachable(0, j) and d < best_d:
			best = j
			best_d = d
	return best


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
	f.arrive = time + at.distance_to(position(target)) / BOARD_WIDTH[tier] / flight_speed(save, tier)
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
	if tier == 1 and not sealed and overflow_teaching():  # OVERFLOW's lesson: raids and walkouts wait.
		raid_next += dt
		if walk_at >= 0.0:
			walk_at += dt
	elif tier == 1 and not sealed:  # Raids and walkouts end at GALAXY: on UNIVERSE interns only push the frontier.
		_drift(dt)
		_police(dt)
		_raid()
	_free_drone(dt)
	if tier == 2 and not sealed:
		_station(dt)
	if tier == 2 and not save.one_percent and owned_percent() >= 1.0:  # The ONE PERCENT boss paper.
		save.one_percent = true
		_tape(tr("ONE PERCENT OF THE UNIVERSE IS NOW CABBAGE"))
		noted.emit(NOTE_ONE_PERCENT, 0.0)
	if not sealed and can_seal():  # The tiers go up by themselves, one way: ABSORBED IN THE MERGER.
		sealed = true
		save.universe_owned = maxf(save.universe_owned, owned_percent())
		if tier == 2:  # The last tier: 100%, the end state (the finale is slice 4's).
			save.survey_done = true
			station_queue = PackedInt32Array()  # Nothing left to direct: the tags come off.
			station_target = -1
			_tape(tr("THE SURVEY IS COMPLETE"))
			noted.emit(NOTE_COMPLETE, 0.0)
		else:
			_tape(tr("ABSORBED IN THE MERGER"))
			noted.emit(NOTE_SEALED, 0.0)
	if sealed and not _announced:  # Once per load: the listener turns the board (advance).
		_announced = true
		tier_sealed.emit(tier)
	if autopilot_on(save) and time >= auto_next:
		auto_next = time + AUTO_PERIOD
		_autopilot()
	write(save)


## Sends `line` out on the survey tape (taped). A line that names a body (`body`) flags it for the board
## (flagged: Universe pulses it and shows its name, so the player can find the place the tape names).
func _tape(line: String, body := -1) -> void:
	if body >= 0:
		flagged = body
		flagged_at = time
	taped.emit(line)


func _land() -> void:
	for k in range(fleets.size() - 1, -1, -1):
		var f := fleets[k]
		if f.arrive > time:
			continue
		fleets.remove_at(k)
		if rival(f.target) and not f.hand:  # OVERFLOW never starts a fight: struck or picketed while it flew, it flies back.
			var back := f.source if owner[f.source] == OURS else 0
			f.path = route(f.target, back)
			f.start_at = position(f.target)
			f.sent = time
			f.arrive = time + flight_time(f.target, back)
			f.source = f.target
			f.target = back
			fleets.append(f)
			continue
		if f.drone_1:
			drone_1 = f.target
		if rival(f.target):
			_clash(f.target, f.count, f.hand, f.path[-2] if f.path.size() >= 2 else f.source)
		else:
			drones[f.target] += f.count  # Grey: it starts converting. Ours: it joins the garrison.
			noted.emit(NOTE_LANDED, f.count)


## Interns are wearing a grey body down somewhere on the board right now (the view's converting loop).
func converting() -> bool:
	for i in owner.size():
		if owner[i] == GREY and drones[i] > 0.0 and not is_holding(i):
			return true
	return false


func _build_and_convert(dt: float) -> void:
	var rate := conversion_rate(save)
	for i in owner.size():
		if owner[i] == OURS:
			var built := hire_rate(i) * dt
			if not overflows(i):  # Full: hiring stops at the cap (never takes away what stands over it).
				built = minf(built, maxf(hire_cap(i) - drones[i], 0.0))
			drones[i] += built
			save.drones_built += built
		elif owner[i] == GREY and drones[i] > 0.0 and not is_holding(i):
			var boost := SUN_CONVERT if tier == 0 and i == boss() and stamped(save, CARD_SUN) else 1.0
			var worn := minf(working(i) * rate * boost * dt, resist[i])
			resist[i] -= worn
			drones[i] = maxf(0.0, drones[i] - worn / intern_work(save))  # The interns who did it are used up.
			if drones[i] < SPENT:
				drones[i] = 0.0
			if resist[i] <= 0.0:  # The ones left over stay on as its staff.
				_capture(i)


func _capture(i: int) -> void:
	resist[i] = 0.0
	if owner.count(OURS) == 1:  # Only home so far: the tier's first.
		noted.emit(NOTE_FIRST_CAPTURE, 0.0)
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


## OVERFLOW: every AUTO_PERIOD s each body with a live route sends the whole interns it holds above its
## reserve along it, as one fleet.
func _autopilot() -> void:
	var held := raid_targets() if raid_soon() else PackedInt32Array()
	for i in owner.size():
		if held.has(i) or not overflows(i):
			continue
		var count := floorf(drones[i] - reserve(i))
		if count >= 1.0:
			_dispatch(i, standing[i], count, false)
			standing_fired[i] = time


## The share of its cap a routed body keeps (RESERVE by the SURVEY sheet's RESERVE level).
static func reserve_share(of: SaveGame) -> float:
	return RESERVE[mini(SurveyTree.level(of, "reserve"), RESERVE.size() - 1)]


## The interns body i keeps home while its OVERFLOW route runs.
func reserve(i: int) -> float:
	return reserve_share(save) * hire_cap(i)


## Whether body i sends what stands above its reserve on (OVERFLOW on, its route drawn, reachable and not paused, no
## raid about to hit it); false: a full body stops hiring.
func overflows(i: int) -> bool:
	if save == null or not autopilot_on(save) or i >= standing.size() or owner[i] != OURS:
		return false
	var to := standing[i]
	return to >= 0 and to != i and reachable(i, to) and not route_paused(i) \
			and not (raid_soon() and raid_targets().has(i))


## The resistance owned body i hires as: its r0; a signed-off holding hires as the largest normal cluster
## times HIRE_LADDER by its rank (x1 to x12: a bigger holding hires more, never from its 1e300).
func hire_r0(i: int) -> float:
	if is_holding(i):
		return TOP_R0 * HIRE_LADDER[holding_rank(i)]
	return r0(i)


## Drones/s owned body i hires now (the slip's HIRES line).
func hire_rate(i: int) -> float:
	return build_rate(save, hire_r0(i))


## The most interns body i hires up to: CAP_SECONDS s of its own hiring (0 before the clause: nothing is hired).
func hire_cap(i: int) -> float:
	return CAP_SECONDS * hire_rate(i)


## Whether body i is hiring now, as the board and the hover card show it (Planet.HIRE_*): none (not ours,
## or nothing hired yet), hiring, or FULL (at its cap with no OVERFLOW route to send the rest: hiring stops).
func hiring_state(i: int) -> int:
	if owner[i] != OURS or hire_rate(i) <= 0.0:
		return Planet.HIRE_NONE
	return Planet.HIRE_FULL if not overflows(i) and drones[i] >= hire_cap(i) else Planet.HIRE_ON


## Body i of ours stands at its cap (the full tick on its ring): at it with no route, or routed and
## holding at least its reserve (the rest goes out along the route).
func at_cap(i: int) -> bool:
	if owner[i] != OURS or hire_rate(i) <= 0.0:
		return false
	return drones[i] >= (reserve(i) if overflows(i) else hire_cap(i)) - 1.0


## An old save mid-UNIVERSE (raids and walkouts end at GALAXY, 2026-12-06): its pickets go home, so no
## grievance holds the seal; a body they held goes back to grey at RETAKE of its r0 (a holding keeps its
## sign-offs).
func _end_strikes() -> void:
	if owner.has(UNAFFILIATED):
		noted.emit(NOTE_PICKETS_CLEARED, 0.0)
	for i in owner.size():
		if owner[i] == STRIKING:  # Back to work: the walkers rejoin.
			owner[i] = OURS
			resist[i] = 0.0
			since[i] = -1.0
		if owner[i] != UNAFFILIATED:
			continue
		owner[i] = GREY
		drones[i] = 0.0
		since[i] = -1.0
		if not is_holding(i):
			resist[i] = RETAKE * r0(i)
	walk_at = -1.0
	walk_from = -1


## Body i's standing route waits: its target, or a body on the way, is held by rivals (OVERFLOW
## never starts a fight; the route runs again once the body is won back).
func route_paused(i: int) -> bool:
	var to := standing[i] if i < standing.size() else -1
	return to >= 0 and _crosses_rivals(i, to)


## Whether a send from i to j would meet rivals: j, or a body on its route, is UNAFFILIATED.
func _crosses_rivals(i: int, j: int) -> bool:
	if rival(j):
		return true
	for k in route(i, j):
		if rival(k):
			return true
	return false


## The next raid comes within RAID_WARN s (GALAXY only, the tier not sealed) and someone will fly it (raider):
## with no grievance to raid from, no warning, no tick, no held route.
func raid_soon() -> bool:
	return tier == 1 and not sealed and raid_next - time <= RAID_WARN and raider() >= 0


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


## Draws owned body `source`'s standing route to `target` (the OVERFLOW tab): a full body sends its hires
## there. Refused (false; `refused` NO_STANDING or HEAD_OFFICE_ONLY) off a lane board, from a body not ours, or to a body no route of ours reaches; during OVERFLOW's lesson anything but home onto its target (OVERFLOW_FIRST). A drag onto itself clears it. The first route drawn ends the lesson.
func set_standing(source: int, target: int) -> bool:
	refused = ""
	if not started() or tier == 0 or source < 0 or source >= owner.size() or owner[source] != OURS \
			or target < 0 or target >= owner.size():
		return false
	if target == source:
		clear_standing(source)
		return true
	if overflow_teaching() and (source != 0 or target != overflow_target()):
		refused = OVERFLOW_FIRST
		return false
	if not reachable(source, target):
		refused = HEAD_OFFICE_ONLY if owner[target] == GREY and is_holding(target) else NO_STANDING
		return false
	standing[source] = target
	if not save.tooltips_seen.has(OVERFLOW_SEEN):  # The first route drawn ends OVERFLOW's lesson.
		save.tooltips_seen.append(OVERFLOW_SEEN)
	return true


## Takes body `source`'s standing route off (its OVERFLOW tab dragged back or onto empty space): false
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


## The grey "needs" number over grey body i: the interns its conversion takes in all (r0 / intern_work;
## its ring and `spent` count toward it). -1 for none: ours, rivals', holdings; on a lane board a body
## not one lane from ours, on SYSTEM one nobody works on yet.
func needs(i: int) -> float:
	if owner[i] != GREY or is_holding(i):
		return -1.0
	if (tier > 0 and not eligible(i)) or (tier == 0 and progress(i) <= 0.0 and drones[i] < 1.0):
		return -1.0
	return r0(i) / intern_work(save)


## The interns already spent on grey body i (its ring: spent / needs is its progress).
func spent(i: int) -> float:
	return progress(i) * r0(i) / intern_work(save) if owner[i] == GREY and not is_holding(i) else 0.0


## The drones converting body i now: all of them, but on GALAXY at most its headcount.
func working(i: int) -> float:
	return minf(drones[i], headcount(save, r0(i))) if tier == 1 else drones[i]


## A grey GALAXY body has a whole drone or more past its headcount on site (the OVERSTAFFED tag).
func overstaffed(i: int) -> bool:
	return tier == 1 and owner[i] == GREY and not is_holding(i) and drones[i] - headcount(save, r0(i)) >= 1.0


# ---------------------------------------------------------------- GALAXY: walkouts, raids, clashes

## The bank of drift grows from the second BOOST point bought (allocation does not matter). A works
## council forms on the biggest garrison we own (never home, never the top producer) and walks out when its
## unrest meter fills. The first council is scripted at the second point, on the smallest body we own with
## staff to walk; calmed, the next one waits for the bank like any other.
func _drift(dt: float) -> void:
	if walk_at < 0.0 and owner.count(OURS) < strike_owned:  # Too small to strike yet: the bank waits too.
		return
	save.strikes_open = true
	var fleet := fleet_total()
	if save.autonomy_bought >= DRIFT_POINTS:
		save.drift_bank += fleet * DRIFT_K * hr_mult(save, "retention") * pow(save.autonomy_bought, 1.2) * dt
	if walk_at < 0.0 and _walk_clear():
		var from := -1
		if save.autonomy_bought >= DRIFT_POINTS and save.walkouts == 0 and last_walk < 0.0:
			for i in range(1, owner.size()):
				if owner[i] == OURS and drones[i] >= 1.0 and (from < 0 or r0(i) < r0(from)):
					from = i
		elif save.drift_bank > DRIFT_AT * fleet and time - last_walk >= WALK_GAP \
				and owner.count(UNAFFILIATED) + owner.count(STRIKING) < GRIEVANCES:
			var top := _top_producer()
			for i in range(1, owner.size()):  # Nobody to walk (under one drone): no council, no warning.
				if owner[i] == OURS and i != top and drones[i] >= 1.0 and (from < 0 or drones[i] > drones[from]):
					from = i
		if from >= 0:
			walk_from = from
			walk_at = time + WALK_WARN
			raid_next = maxf(raid_next, walk_at + RAID_GAP)
			_tape(tr("WORKS COUNCIL FORMING AT %s") % tr(title_of(from)), from)
			noted.emit(NOTE_WORKS_COUNCIL, 0.0)
	if walk_at >= 0.0 and time >= walk_at:
		_walkout(fleet)


## A works council may form now: its walkout lands RAID_GAP s or more after the last raid, and no raid
## is announced (the next one is pushed back past the walkout instead).
func _walk_clear() -> bool:
	return time + WALK_WARN - last_raid >= RAID_GAP and not raid_soon()


## The unrest meter of the works council forming (0..1; 0 with none): UNREST_START when it forms, full when
## it walks out (walk_at).
func unrest() -> float:
	if walk_at < 0.0:
		return 0.0
	return clampf(1.0 - (1.0 - UNREST_START) * (walk_at - time) / WALK_WARN, 0.0, 1.0)


## A click on body i: if a works council is forming there, it calms by CALM (its walkout moves back); emptied,
## the council disbands, the bank pays what would have walked and the next council waits WALK_GAP s. False
## if there was nothing to calm.
func calm(i: int) -> bool:
	if tier != 1 or sealed or walk_at < 0.0 or i != walk_from:
		return false
	walk_at += CALM * WALK_WARN / (1.0 - UNREST_START)
	if unrest() > 0.0:
		return true
	save.drift_bank = maxf(0.0, save.drift_bank - WALK_MAX * fleet_total())
	walk_at = -1.0
	walk_from = -1
	last_walk = time
	_tape(tr("THE WORKS COUNCIL AT %s HAS BEEN DISBANDED") % tr(title_of(i)), i)
	noted.emit(NOTE_CALMED, 0.0)
	return true


## The body we own (home aside) with the largest r0: it builds the most.
func _top_producer() -> int:
	var top := -1
	for i in range(1, owner.size()):
		if owner[i] == OURS and (top < 0 or hire_r0(i) > hire_r0(top)):
			top = i
	return top


## The walkers (the scripted first council takes 15% of the fleet, later ones the bank up to that) stay
## on the announced body, which goes on strike (STRIKING); the rest of its staff fly to our nearest body.
func _walkout(fleet: float) -> void:
	var src := walk_from
	walk_at = -1.0
	if src < 0 or owner[src] != OURS:
		return
	var want := WALK_MAX * fleet if save.walkouts == 0 else minf(save.drift_bank, WALK_MAX * fleet)
	var k := minf(want, drones[src])
	if k < 1.0:
		return
	save.drift_bank = maxf(0.0, save.drift_bank - k)
	last_walk = time
	save.walkouts += 1
	var loyal := floorf(drones[src] - k)
	var to := _nearest_ours(src)
	owner[src] = STRIKING
	since[src] = time
	resist[src] = RESTORE
	if loyal >= 1.0 and to >= 0:
		_dispatch(src, to, loyal, false)
	noted.emit(NOTE_WALKOUT, k)
	_tape(tr("%s DRONES ON STRIKE AT %s") % [Num.big(k), tr(title_of(src))], src)


## Our body nearest body i along the lanes, i itself aside (-1: none).
func _nearest_ours(i: int) -> int:
	var best := -1
	var dist := hops_from(i)
	for j in owner.size():
		if j != i and owner[j] == OURS and dist[j] > 0 and (best < 0 or dist[j] < dist[best]):
			best = j
	return best


## Police units the company has (POLICE by the COMPANY POLICE level), lane hops a second they fly (PATROL),
## and units of strike work each takes off a second on site (MEDIATION).
static func police_units(of: SaveGame) -> int:
	return POLICE[mini(SurveyTree.level(of, "police"), POLICE.size() - 1)]


static func police_speed(of: SaveGame) -> float:
	return SurveyTree.mult(of, "patrol") / POLICE_HOP


static func police_work(of: SaveGame) -> float:
	return SurveyTree.mult(of, "mediation")


## Police units not out (at work, flying out or flying home).
func police_free() -> int:
	var busy := 0.0
	for u in police_on:
		busy += u
	for f in police:
		busy += f.count
	return police_units(save) - roundi(busy)


## The police tick: units land (on a strike: to work; home: free again), every strike is worked off (ended:
## ours again) or, STRIKE_TIME s on, turns hostile; free units fly out, one at a time, to the strike with
## the fewest on it.
func _police(dt: float) -> void:
	if police_on.size() != owner.size():
		police_on.resize(owner.size())
		police_on.fill(0.0)
	for k in range(police.size() - 1, -1, -1):
		var f := police[k]
		if f.arrive > time:
			continue
		police.remove_at(k)
		if owner[f.target] == STRIKING:
			police_on[f.target] += f.count
	for i in owner.size():
		if owner[i] != STRIKING:
			continue
		resist[i] -= police_on[i] * police_work(save) * dt
		if resist[i] <= 0.0:
			_restore(i)
		elif time - since[i] >= STRIKE_TIME:
			_escalate(i)
	for n in police_free():
		var to := _police_target()
		var base := _nearest_ours(to) if to >= 0 else -1
		if base < 0:
			break
		_police_fly(base, to, 1.0)


## The strike the next free police unit goes to: the fewest units on it or on their way, then the oldest (-1: none).
func _police_target() -> int:
	var coming := PackedFloat64Array()
	coming.resize(owner.size())
	for f in police:
		coming[f.target] += f.count
	var best := -1
	for i in owner.size():
		if owner[i] != STRIKING:
			continue
		var n := police_on[i] + coming[i]
		var best_n := police_on[best] + coming[best] if best >= 0 else INF
		if n < best_n or (n == best_n and since[i] < since[best]):
			best = i
	return best


## `count` police units take off from body `from` to body `to` (lane hops at police_speed).
func _police_fly(from: int, to: int, count: float) -> void:
	var f := Fleet.new()
	f.source = from
	f.target = to
	f.count = count
	f.start_at = position(from)
	f.sent = time
	f.path = route(from, to)
	f.arrive = time + maxi(f.path.size() - 1, 1) / police_speed(save)
	f.hand = true
	police.append(f)


## The police on strike body i fly home to our nearest body.
func _police_home(i: int) -> void:
	var n := police_on[i] if i < police_on.size() else 0.0
	if n <= 0.0:
		return
	police_on[i] = 0.0
	var home := _nearest_ours(i)
	if home >= 0:
		_police_fly(i, home, n)


## Strike body i is over: ours again, the walkers back at work.
func _restore(i: int) -> void:
	owner[i] = OURS
	resist[i] = 0.0
	since[i] = -1.0
	_police_home(i)
	_tape(tr("THE STRIKE AT %s IS OVER") % tr(title_of(i)), i)
	noted.emit(NOTE_RESTORED, 0.0)


## Strike body i has run STRIKE_TIME s: it turns hostile (UNAFFILIATED), its walkers its pickets.
func _escalate(i: int) -> void:
	owner[i] = UNAFFILIATED
	since[i] = time
	resist[i] = r0(i)
	_police_home(i)
	_tape(tr("THE STRIKE AT %s HAS TURNED HOSTILE") % tr(title_of(i)), i)
	noted.emit(NOTE_ESCALATED, 0.0)


## Every RAID_EVERY s one grievance (raider) raids the nearest body we own (never home) with half its
## garrison. A raid only costs drones: won, it wipes the garrison but the body stays ours and the
## survivors go home; lost, the raiders are gone. An empty garrison (under one drone) is not raided at all.
func _raid() -> void:
	if time < raid_next:
		return
	raid_next = time + RAID_EVERY
	var i := raider()
	if i < 0:  # Nobody to raid or nobody home: no battle, nothing lost, nothing minuted.
		return
	raid_turn += 1
	last_raid = time
	var j := raid_target(i)
	var half := drones[i] / 2.0
	drones[i] -= half
	var ours := drones[j]
	var power := ours * strength(save)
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


## The grievance the next raid comes from (-1: none). Raiders take turns, one raid at a time: the first
## GRIEVANCES UNAFFILIATED bodies with staff (an old save's extra ones wait) that have a garrison of
## ours to hit.
func raider() -> int:
	var turn := PackedInt32Array()
	var open := 0
	for i in owner.size():
		if owner[i] != UNAFFILIATED or drones[i] < 1.0:
			continue
		open += 1
		if open > GRIEVANCES:
			break
		var j := raid_target(i)
		if j >= 0 and drones[j] >= 1.0:
			turn.append(i)
	return -1 if turn.is_empty() else turn[raid_turn % turn.size()]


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
	var i := raider()
	return PackedInt32Array() if i < 0 else PackedInt32Array([raid_target(i)])


## The rival drones the next raid sends at body j of ours: half the raider's garrison (0: not j), as
## _raid will.
func raid_incoming(j: int) -> float:
	var i := raider()
	return drones[i] / 2.0 if i >= 0 and raid_target(i) == j else 0.0


## The fewest whole drones of ours that win at rival body i now with at least SURE odds (its
## pickets fight at THEIRS each, ours at strength).
func to_win(i: int) -> float:
	return sure_count(save, drones[i])


## The drones of ours that beat `theirs` at SURE odds: an attack's to_win, or the garrison that holds a
## raid of `theirs` raiders (the raid card's NEEDED).
static func sure_count(of: SaveGame, theirs: float) -> float:
	var n := ceilf(theirs * THEIRS * pow(SURE / (1.0 - SURE), 1.0 / WIN_K) / strength(of))
	return n + 1.0 if win_chance(of, n, theirs) < SURE else n


## Our `n` drones arrive at rival body i: power n · strength against theirs · THEIRS, the winner rolled
## at the odds; the loser is gone, the winner keeps its share (kept). Won, a body on strike is ours again
## (the winners its staff); a hostile one goes GREY at a quarter of its r0.
func _clash(i: int, n: float, hand: bool, from := -1) -> void:
	var power := n * strength(save)
	var u := drones[i]
	var against := u * THEIRS
	if _roll() < odds(power, against):
		save.underdog_wins += int(odds(power, against) < LONG_ODDS)
		drones[i] = kept(n, power, against)
		if owner[i] == STRIKING:
			_restore(i)
			_battle(i, true, hand, [n, drones[i], u, 0.0], from)
			return
		owner[i] = GREY
		if not is_holding(i):  # A holding won back keeps its resistance and sign-offs, as the sim does.
			resist[i] = RETAKE * r0(i)
		since[i] = -1.0
		_battle(i, true, hand, [n, drones[i], u, 0.0], from)
	else:
		drones[i] = kept(u, against, power)
		_battle(i, false, hand, [n, 0.0, u, drones[i]], from)


## A battle at body i is on record: won or lost, the fight sent out to the view (`sides`: ours in, ours left, theirs in, theirs
## left), and its line on the tape (a numbered, named incident).
func _battle(i: int, won: bool, _hand: bool, sides: Array[float], from := -1, raid := false) -> void:
	if won:
		save.battles_won += 1
	else:
		save.battles_lost += 1
	var f := Fight.new()
	f.body = i
	f.tier = tier
	f.at = time
	f.won = won
	f.ours_in = sides[0]
	f.ours_out = sides[1]
	f.theirs_in = sides[2]
	f.theirs_out = sides[3]
	f.from = from
	f.raid = raid
	fought.emit(f)
	var number := grouped(save.incident_number)
	save.incident_number += 1
	var called := tr(INCIDENT_NAMES[randi() % INCIDENT_NAMES.size()])
	if won:
		_tape(tr("INCIDENT %s: %s. WON.") % [number, called], i)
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


## The heading (station_yaw's sense) from the station on home to cluster i.
func bearing(i: int) -> float:
	var d := position(i) - position(0)
	return atan2(-d.x, -d.y)


## A click on cluster i: queued after the current target. Refused (false, `refused` says why) before
## the station is up, when not eligible or with the queue full; silently when queued already.
func queue_directive(i: int) -> bool:
	refused = ""
	if i == station_target or i in station_queue:
		return false
	if not station_on():
		refused = NOT_BUILT
	elif not eligible(i):
		refused = NOT_ELIGIBLE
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


## The station's tick: commissioning (the first shot goes to the largest cluster in reach, charged),
## the beam, the charge, the next target from the click queue, the turn, and the shot once aimed and
## charged for its target (shot_time). It charges while it turns; idle it holds one base charge.
func _station(dt: float) -> void:
	if not stamped(save, CARD_STALK):
		return
	if not save.station_commissioned:
		save.station_commissioned = true
		station_target = _largest_eligible()
		station_charge = shot_time(station_target)
		_tape(tr("THE HEAD OFFICE IS OPERATIONAL"))
	if _beam > 0.0:
		_beam -= dt
		return
	if station_target >= 0 and not eligible(station_target):
		station_target = -1
	while station_target < 0 and not station_queue.is_empty():
		var next := station_queue[0]
		station_queue.remove_at(0)
		if eligible(next):
			station_target = next
	station_charge = minf(shot_time(station_target), station_charge + dt)
	if station_target < 0:
		return
	var off := wrapf(bearing(station_target) - station_yaw, -PI, PI)
	var turn := turn_rate(save) * dt
	station_yaw = wrapf(station_yaw + clampf(off, -turn, turn), -PI, PI)
	if absf(off) <= turn and station_charge >= shot_time(station_target):
		_fire()


## The heaviest cluster a directive can take now (-1: none).
func _largest_eligible() -> int:
	var best := -1
	for i in size():
		if eligible(i) and (best < 0 or mass(i) > mass(best)):
			best = i
	return best


## The shot at station_target: it stays the target while a holding still needs shots.
func _fire() -> void:
	var i := station_target
	beam_target = i
	station_charge = 0.0
	_beam = BEAM
	save.directives_issued += 1
	_tape(tr("DIRECTIVE %04d ISSUED TO %s") % [save.directives_issued, tr(title_of(i))])
	directive_fired.emit(i)
	_wipe(i)
	_direct(i)
	if owner[i] == OURS:
		station_target = -1


## The beam to cluster i crosses every UNAFFILIATED body on its bearing (BEAM_SPREAD) nearer than i:
## their pickets are gone. No battle, no incident.
func _wipe(i: int) -> void:
	var reach := position(i).distance_to(position(0))
	for j in owner.size():
		if owner[j] == UNAFFILIATED and position(j).distance_to(position(0)) < reach \
				and absf(wrapf(bearing(j) - bearing(i), -PI, PI)) <= BEAM_SPREAD:
			drones[j] = 0.0


## A directive lands on cluster i: a normal cluster converts, a holding takes one shot (and converts
## with its last).
func _direct(i: int) -> void:
	if not is_holding(i):
		_capture(i)
		return
	signoffs[i] += 1
	var need := signoffs_needed(i)
	holding_signed.emit(i, signoffs[i], need)
	if signoffs[i] >= need:
		_capture(i)
		_tape(tr("%s SIGNED OFF IN FULL") % tr(title_of(i)))
	else:
		_tape(tr("SIGN-OFF %d/%d AT %s.") % [signoffs[i], need, tr(title_of(i))])


func title_of(i: int) -> String:
	return board_title[i] if i < board_title.size() else str(i)


## `n` grouped in thousands the way `locale` writes them, as the incident numbers print (Num.grouped).
static func grouped(n: int, locale := TranslationServer.get_locale()) -> String:
	return Num.grouped(n, locale)
