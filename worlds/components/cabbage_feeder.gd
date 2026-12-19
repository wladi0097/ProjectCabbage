extends Node3D
## The metal ramp in the bottom-right corner. This node sits at the ramp's lip. While there is
## stock left that isn't on the mat yet, and the mat holds fewer than the save's desk_capacity,
## it rolls the next cabbage down the ramp every dispense_interval and flings it off the lip
## onto the bottom half of the mat; after a sale the next one waits restock_wait first. The drum bar
## on its front rail rolls to the stock. Once rotten units are in (rotten_comes), one in
## ROTTEN_EVERY comes down rotten. Rotten units don't take up desk_capacity (the player may leave
## them on the mat, they must not stall the chute); while MAX_ROTTEN lie on the mat the chute
## sends fresh ones only, so they never pile up. Once the research_cabbage card is stamped, a fresh
## unit comes down a research unit with the save's research_chance (still stock, sold as usual).
## When that share grows (the card stamped, a sampling quota bought) a research unit comes down at
## once, even onto a full mat. While the chute lever is pulled (save.chute_blocked, card
## chute_control, entities/chute_lever/) nothing comes down: stock just piles up. Golden units in
## stock (save.golden_stock, from golden farm squares) come down gold, mixed in at their share of
## the stock not on the mat yet, by the cabbages each takes (is_golden). Once the desk card condense is stamped a plain cabbage
## comes down condensed: one cabbage holding save.condense from stock (Cabbage.units), research and
## golden ones their own numbers after their projector chains (condensed); the last one in stock comes down single.
## The chute panel (desk card chute_panel, entities/chute_panel/) may set it slower than the conveyors
## allow (save.chute_rate, release_gap) and estimates the research and rotten ones among the stock (expected_kinds).

const CABBAGE := preload("res://entities/cabbage/cabbage.tscn")
const Events := preload("res://globalScripts/game_events.gd")
const PLAY_AREA_LAYER := 2
const ROLL_TIME := 0.4
## A toss off the lip takes this long (s). Its apex is g·t²/8 over the lip-to-landing line: at 0.7 about
## 0.77 m over the desk, ~0.5 m over the hand's hover plane (Hand.HOVER_HEIGHT), so a catch meets the hand.
const FLIGHT_TIME := 0.7
## Until then a tossed cabbage ignores the screen-edge walls (the ramp starts off-screen).
const ENTER_TIME := 0.3
## Number drums on the stock counter (Drum0 = ones): it shows up to 10^DRUMS - 1 (999,999) with
## leading zeros. The storage cap must stay below that, or the count wraps.
const DRUMS := 6
## The drums lie along the chute's front wall and turn around its direction.
const DRUM_AXIS := Vector3(0.9062, 0.4122, 0.0943)
## Drum roll speed, as on the tally machine: units per second plus this much per unit to go.
const ROLL_RATE := 8.0
const CATCH_UP := 4.0
const ROTTEN_EVERY := 8
const MAX_ROTTEN := 2
## The slowest release rate the chute panel offers (cabbages a minute).
const MIN_RATE := 6.0

## Where the ramp starts, off-screen, relative to the lip.
@export var ramp_top := Vector3(0.65, 0.3, 0.12)
@export var landing_area := AABB(Vector3(0.2, 0.85, 0.3), Vector3(0.8, 0.0, 0.45))

var _on_desk: Array[Cabbage] = []
var _rotten_on_desk := 0
var _golden_on_desk := 0
## Cabbages from stock on the mat, counted by what each holds (Cabbage.units); _golden_on_desk too.
var _units_on_desk := 0
var _cooldown := 0.0
var _shown := 0.0
var _drums := PackedInt32Array()
## The research share last seen (research_share); a rise owes the mat a research unit now.
var _research_share := research_share(SaveManager.save)
var _research_due := false

@onready var _skeleton: Skeleton3D = $Model/Armature/Skeleton3D
## The green readout over the drums once PRINT LARGER NUMBERS is stamped (DigitalReadout); on the
## model, so shot in the ending it goes with the chute.
@onready var _readout: DigitalReadout = $Model/Readout


func _ready() -> void:
	for k in DRUMS:
		_drums.append(_skeleton.find_bone("Drum%d" % k))
	_shown = SaveManager.save.stock
	_pose_drums()


func _process(delta: float) -> void:
	var target := float(SaveManager.save.stock)
	_readout.show_value(floori(_shown))
	if _shown != target:
		var before := floori(_shown)
		_shown = move_toward(_shown, target, (ROLL_RATE + absf(target - _shown) * CATCH_UP) * delta)
		if floori(_shown) != before:
			$Tick.cue($Tick.global_position)
		_pose_drums()


func _pose_drums() -> void:
	var positions := TallyMachine.drum_positions(_shown, DRUMS)
	for k in DRUMS:
		_skeleton.set_bone_pose_rotation(_drums[k], Quaternion(DRUM_AXIS.normalized(), deg_to_rad(positions[k] * 36.0)))


func _physics_process(delta: float) -> void:
	var save := SaveManager.save
	var gone := false
	_rotten_on_desk = 0
	_golden_on_desk = 0
	_units_on_desk = 0
	for i in range(_on_desk.size() - 1, -1, -1):
		var cabbage := _on_desk[i]
		if not is_instance_valid(cabbage) or cabbage.sold:
			_on_desk.remove_at(i)
			gone = true
			continue
		_units_on_desk += cabbage.units
		if cabbage.rotten:
			_rotten_on_desk += 1
		elif cabbage.golden:
			_golden_on_desk += cabbage.units
	_cooldown -= delta
	if gone:
		_cooldown = maxf(_cooldown, restock_wait(save.restock_delay, randf()))
	var share := research_share(save)
	if share > _research_share:
		_research_due = true
		_cooldown = 0.0
	_research_share = share
	# A research unit owed comes down even onto a full mat (one over desk_capacity).
	var capacity := mat_room(save) + (1 if _research_due else 0)
	clock(save, delta, _on_desk.size() - _rotten_on_desk >= mat_room(save))
	if _cooldown > 0.0 or not should_dispense(_on_desk.size() - _rotten_on_desk, _units_on_desk, capacity, save.stock, chute_shut(save)):
		return
	_cooldown = release_gap(save)
	_roll()


## The fastest the chute releases (cabbages a minute): one every save.dispense_interval (the conveyors).
static func top_rate(save: SaveGame) -> float:
	return 60.0 / save.dispense_interval


## The release rate the chute runs at (cabbages a minute): the panel's save.chute_rate, or top_rate
## when that is 0 or not below it.
static func rate_of(save: SaveGame) -> float:
	return top_rate(save) if save.chute_rate <= 0.0 else minf(save.chute_rate, top_rate(save))


## The panel's slider set to `rate`: within MIN_RATE..top_rate; within half a cabbage of the top it is
## the top itself (0), so the next conveyor speeds it up.
static func set_rate(save: SaveGame, rate: float) -> void:
	save.chute_rate = 0.0 if rate >= top_rate(save) - 0.5 else maxf(rate, MIN_RATE)


## The wait between two cabbages off the chute (seconds): save.dispense_interval, longer at a slower rate_of.
static func release_gap(save: SaveGame) -> float:
	return maxf(save.dispense_interval, 60.0 / rate_of(save))


## Whether nothing comes down the chute: the lever's blocker is on, or the ending (the gun card
## stamped, GameEvents.chapter_5) has begun, for good: a reload mid-ending keeps it shut.
static func chute_shut(save: SaveGame) -> bool:
	return save.chute_blocked or Events.chapter_5(save)


## How many fresh cabbages the chute keeps on the mat: save.desk_capacity, never more than Projector.MAT_MAX.
static func mat_room(save: SaveGame) -> int:
	return mini(save.desk_capacity, Projector.MAT_MAX)


## The playtest clocks, `delta` seconds on: no stock at all, the mat `full` of fresh units, the chute shut.
static func clock(save: SaveGame, delta: float, full: bool) -> void:
	if save.stock <= 0:
		save.empty_seconds += delta
	if full:
		save.mat_full_seconds += delta
	if save.chute_blocked:
		save.chute_shut_seconds += delta


## The wait after a sale: `roll` (0..1) spreads it over 0.5..1.5 of the save's mean `delay`.
static func restock_wait(delay: float, roll: float) -> float:
	return delay * (0.5 + roll)


## The shortest steady gap between cabbages off the chute (seconds) for a mat of `capacity` whose
## cabbages are sold `flick` s after they land: every sale waits restock_wait (on average), then the
## roll and the flight; and the chute never rolls faster than `interval` nor than that wait (a sale
## sooner starts the wait again). The manager's quota cap reads it (entities/manager/).
static func best_gap(interval: float, delay: float, capacity: int, flick: float) -> float:
	var wait := restock_wait(delay, 0.5)
	return maxf(maxf(interval, wait), (wait + ROLL_TIME + FLIGHT_TIME + flick) / maxi(capacity, 1))


## Whether the next unit comes down rotten: `rotten` already lie on the mat, `roll` is 0..1.
static func is_rotten(unlocked: bool, roll: float, rotten := 0) -> bool:
	return unlocked and rotten < MAX_ROTTEN and roll < 1.0 / ROTTEN_EVERY


## Whether rotten units come down the chute at all: once they are in (save.rotten_unlocked) and
## until the desk card BAD CABBAGES ARE DISCONTINUED (UpgradeDesk.NO_ROT_CARD) is stamped.
static func rotten_comes(save: SaveGame) -> bool:
	return save.rotten_unlocked and not save.stamped.has(UpgradeDesk.NO_ROT_CARD)


## Whether the next (fresh) unit is a research unit: the card is `stamped`, `roll` is 0..1.
static func is_research(stamped: bool, roll: float, chance: float) -> bool:
	return stamped and roll < chance


## Whether the next unit is golden: `golden` of the `stock` units are golden, `golden_out` and `out`
## of them already on the mat; `roll` is 0..1; a golden one holds `gold_holds`, any other `plain_holds`
## (condensed). Each cabbage still in stock is equally likely to leave next (golden_share).
static func is_golden(golden: int, golden_out: int, stock: int, out: int, roll: float, gold_holds := 1, plain_holds := 1) -> bool:
	var left := stock - out
	return left > 0 and golden > golden_out and roll < golden_share(golden - golden_out, left, gold_holds, plain_holds)


## The share of releases that come down golden: `golden` of the `stock` cabbages are golden, a golden
## release takes `gold_holds` of them, any other `plain_holds`. Weighed by releases so the cabbages they
## take leave the store golden at its golden share: counted per cabbage, a golden one holding fewer
## than a plain one (the BULLION chain lags CONDENSE) left gold piling up in the store.
# ponytail: research releases counted as plain ones (research_condense ignored); its chain runs level with condense.
static func golden_share(golden: int, stock: int, gold_holds := 1, plain_holds := 1) -> float:
	var gold := maxf(golden, 0.0) / maxi(gold_holds, 1)
	var rest := maxf(stock - golden, 0.0) / maxi(plain_holds, 1)
	return gold / (gold + rest) if gold + rest > 0.0 else 0.0


## The share of units that come down research units: research_chance once the card is stamped, else 0.
static func research_share(save: SaveGame) -> float:
	return save.research_chance if save.stamped.has("research_cabbage") else 0.0


## How many of the stock are expected to come down research and rotten ({research, rotten}, rounded),
## by the chances _roll uses: each release rotten 1 in ROTTEN_EVERY (rotten_comes), else golden at the
## golden share of the stock, else research at research_share. A release takes what its kind holds
## (condensed) off the stock, so the stock lasts stock / (cabbages a release takes) releases.
# ponytail: ignores the MAX_ROTTEN cap, owed research units and the single last cabbage; an estimate.
static func expected_kinds(save: SaveGame) -> Dictionary:
	if save.stock <= 0:
		return {research = 0, rotten = 0}
	var rot := 1.0 / ROTTEN_EVERY if rotten_comes(save) else 0.0
	var gold := (1.0 - rot) * golden_share(save.golden_stock, save.stock, save.golden_condense, save.condense)
	var research := (1.0 - rot - gold) * research_share(save)
	var plain := 1.0 - rot - gold - research
	var per_release := rot + gold * maxi(save.golden_condense, 1) \
			+ research * maxi(save.research_condense, 1) + plain * maxi(save.condense, 1)
	var releases := save.stock / per_release
	return {research = roundi(releases * research), rotten = roundi(releases * rot)}


## How many cabbages from stock the next cabbage down the chute holds, one number per kind (the
## projector's CONDENSATION chains): save.condense for a plain one (1 before the desk card condense,
## 2 with it), save.research_condense for a research one and save.golden_condense for a golden one
## (1 until their first node); a rotten one always 1. Never more than `left`, the cabbages of its
## kind (golden, or not) still in stock and not on the mat: the last one is single.
static func condensed(save: SaveGame, rotten: bool, golden: bool, research: bool, left: int) -> int:
	if rotten:
		return 1
	var holds := save.golden_condense if golden else save.research_condense if research else save.condense
	return clampi(holds, 1, maxi(left, 1))


## Room on the mat for `fresh` units (rotten ones don't count), and stock that isn't on it yet
## (`on_desk` counts the stock there, a condensed cabbage as what it holds); never while the chute is `blocked`.
static func should_dispense(fresh: int, on_desk: int, capacity: int, stock: int, blocked := false) -> bool:
	return not blocked and fresh < capacity and on_desk < stock


func _roll() -> void:
	var cabbage := CABBAGE.instantiate() as Cabbage
	var save := SaveManager.save
	cabbage.rotten = not _research_due and is_rotten(rotten_comes(save), randf(), _rotten_on_desk)
	var owed := _research_due
	cabbage.golden = not owed and not cabbage.rotten and is_golden(save.golden_stock, _golden_on_desk,
			save.stock, _units_on_desk, randf(), save.golden_condense, save.condense)
	cabbage.research = owed or not cabbage.golden and (not cabbage.rotten and is_research(save.stamped.has("research_cabbage"), randf(), save.research_chance))
	_research_due = false
	var golden_left := save.golden_stock - _golden_on_desk
	cabbage.units = condensed(save, cabbage.rotten, cabbage.golden, cabbage.research,
			golden_left if cabbage.golden else save.stock - _units_on_desk - golden_left)
	get_parent().add_child(cabbage)
	_on_desk.append(cabbage)
	var interactable := cabbage.get_node("Interactable") as Interactable
	interactable.enabled = false
	cabbage.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	cabbage.freeze = true
	cabbage.global_position = global_position + ramp_top
	var roll := create_tween().set_parallel()
	roll.tween_property(cabbage, "global_position", global_position, ROLL_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	roll.tween_property(cabbage, "rotation", cabbage.rotation + Vector3(0, 0, TAU), ROLL_TIME)
	roll.chain().tween_callback(_fling.bind(cabbage, interactable, not owed))
	$Roll.pitch_scale = Cabbage.heavy_pitch(cabbage.units)  # A condensed cabbage rumbles lower.
	$Roll.cue($Roll.global_position)


## `catchable`: false for a research unit owed by a purchase (the player was busy paying for it), so
## it lands without counting as a miss. Untyped `body`/`part`: the cabbage may be freed during the roll,
## and a freed object passed into a typed parameter is a script error.
func _fling(body: Variant, part: Variant, catchable := true) -> void:
	if not is_instance_valid(body):
		return
	var cabbage := body as Cabbage
	var interactable := part as Interactable
	interactable.enabled = true
	cabbage.in_flight = catchable
	cabbage.collision_mask &= ~PLAY_AREA_LAYER
	cabbage.freeze = false
	var target := landing_area.position + Vector3(randf(), 0.0, randf()) * landing_area.size
	cabbage.linear_velocity = ballistic_velocity(global_position, target, FLIGHT_TIME)
	cabbage.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	# The cabbage's own tween: freed with it (sold, reload), it never runs. A tree timer's lambda
	# would still run, with the freed capture, an engine error.
	cabbage.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS) \
			.tween_callback(func() -> void: cabbage.collision_mask |= PLAY_AREA_LAYER).set_delay(ENTER_TIME)


## The launch velocity that lands a body thrown from `from` on `to` after `time` under the project's gravity.
static func ballistic_velocity(from: Vector3, to: Vector3, time: float) -> Vector3:
	var gravity := Vector3.DOWN * float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	return (to - from) / time - 0.5 * gravity * time
