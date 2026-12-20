class_name SaleWindow
extends Area3D
## The window gap, from the sill outward. A cabbage that reaches it is bought with the chance
## PriceSlate.demand gives for the chalked price: it is let go and sucked out into the street, and
## after a beat the street throws the price in coins back in (for a mini unit, save.mini_value of
## it: minis are no stock). Otherwise it is pulled out all the
## same, and after AWAY_TIME the street throws it back onto the mat. Checked every physics tick, so
## one pushed out by another or left in the gap is judged too; and one off the mat (fallen, or
## hidden under the feeder ramp) for STRAY_TIME is thrown back in, so no cabbage is ever lost.

## `coins`: what the street throws back for it, every boost included.
signal sold(cabbage: Cabbage, coins: int)
signal refused(cabbage: Cabbage)
## A refused cabbage is thrown back in through the window (AWAY_TIME after `refused`).
signal thrown_back(cabbage: Cabbage)
## A rotten unit went out (or `burst` on the desk, Cabbage.burst): `fine` coins were taken from the
## tally (all of it if it was short).
signal fined(cabbage: Cabbage, fine: int, burst: bool)

const Feeder := preload("res://worlds/components/cabbage_feeder.gd")
const Slate := preload("res://entities/price_slate/price_slate.gd")
const GAP_X := Vector2(-0.4, 1.8)
## Once the QA bay fills the gap's left third, the window only sells right of this x.
const SPLIT_X := 0.33
const THROW_DELAY := 0.45
const SUCK_TIME := 0.35
## A condensed cabbage lands in the crate outside as two thuds, this far apart (s), and lower.
const SECOND_THUD := 0.11
## How far past the wall a sold cabbage is pulled (out of sight behind the crates).
const SUCK_TO_Z := -1.9
const GAP_MID_Y := 0.92
## Selling a rotten unit costs this many times the chalked price.
const FINE := 10
## Secret: the street takes a mini this many times as often as a full cabbage at the same price
## (clamped to a sure sale). Never shown on the slate's needle or anywhere else.
const MINI_ACCEPTANCE := 1.35
## The projector node that lets the golden lamp's Golden Age pay golden units too (boosts_for).
const GOLD_AGE := "gold_age"

## A refused cabbage stays out for AWAY_TIME (seconds, min..max), then is thrown from just outside
## the window (x follows it) to somewhere in REFUSE_TO, taking REFUSE_TIME. It passes the window wall
## for its first CLEAR_TIME.
const AWAY_TIME := Vector2(0.6, 1.2)
const REFUSE_FROM := Vector2(0.92, -1.1)
const REFUSE_TO := AABB(Vector3(0.0, 0.9, -0.2), Vector3(1.2, 0.0, 0.6))
const REFUSE_TIME := 0.7
const CLEAR_TIME := 0.25
## Past OUTSIDE_Z a cabbage is out of the window. Where it may be (x, z): over the mat, minus HIDDEN;
## anywhere else for STRAY_TIME it is thrown back in. MAT reaches past the PlayArea's LeftBar
## (x -0.564) and ScreenBottom (z 1.22), so one resting against a bar stays. HIDDEN is only the strip
## under the feeder ramp's lip, where under a quarter of a cabbage shows from the camera at
## 1920x1080 (measured on a grid, plus ~0.01 margin); one lying under the press stays visible and
## grabbable, so it is left alone.
const OUTSIDE_Z := -0.95
const MAT := Rect2(-0.6, -0.6, 2.45, 1.85)
const HIDDEN: Array[Rect2] = [Rect2(1.61, 0.11, 0.24, 0.32), Rect2(1.59, 0.43, 0.26, 0.17)]
const STRAY_TIME := 1.5
## Every unit pulled out draws the room's air after it: the Draft attractor at the gap pulls the
## dust motes at up to DRAFT strength and lets go over DRAFT_TIME (draft_at). A refused one thrown
## back in pushes them the other way (REFUSE_DRAFT).
const DRAFT := 1.5
const DRAFT_TIME := SUCK_TIME + 0.2
const REFUSE_DRAFT := -0.8
## A sale landing in the street crates dips them CRATE_DIP (m) in DIP_DOWN s, back in DIP_UP s, once
## per thud (dip_times).
const CRATE_DIP := 0.012
const DIP_DOWN := 0.05
const DIP_UP := 0.18

@export var coins: CoinPile
## Where thrown-back coins start, hidden below the sill outside (x follows the sold cabbage).
@export var throw_from := Vector3(0.0, 0.42, -1.12)
## The street crates outside (the room's), which take each sale's landing.
@export var crates: Node3D

## Running tally of sales owed: each cabbage adds its chance, and a sale happens each time it
## reaches a whole one. Exact odds without unlucky streaks, and a new price counts at once.
var _owed := randf()
var _gap_x := GAP_X
## Every sale multiplier running now, by who set it (the golden lamp, the catch combo): each
## effect sets and erases its own entry, payout() multiplies them all into the price.
var boosts := {}
var _bubble: RefusalBubble
var _drafting: Tween
var _dipping: Tween
var _crates_y := 0.0

## The world scene's draft (a bare window, as in the rule tests, has none).
@onready var _draft := get_node_or_null(^"Draft") as GPUParticlesAttractorSphere3D


func _ready() -> void:
	add_to_group(&"sale_window")
	var layer := CanvasLayer.new()
	add_child(layer)
	_bubble = RefusalBubble.new()
	layer.add_child(_bubble)
	if crates != null:
		_crates_y = crates.position.y


## The draft's strength `t` seconds after a unit went out at `peak`: up and down again over DRAFT_TIME.
static func draft_at(t: float, peak: float) -> float:
	return peak * sin(PI * clampf(t / DRAFT_TIME, 0.0, 1.0))


## When (s after it goes out) the street crates dip for a unit holding `units`: one per thud.
static func dip_times(units: int) -> Array[float]:
	var times: Array[float] = [SUCK_TIME]
	if thuds(units) > 1:
		times.append(SUCK_TIME + SECOND_THUD)
	return times


## The motes over the mat lean toward (or, `peak` below 0, away from) the gap at `x` for a moment.
func _pull_draft(x: float, peak: float) -> void:
	if _draft == null:
		return
	if _drafting != null:
		_drafting.kill()
	_draft.global_position.x = x
	_drafting = create_tween()
	_drafting.tween_method(func(t: float) -> void: _draft.strength = draft_at(t, peak), 0.0, DRAFT_TIME, DRAFT_TIME)


## The street crates take a sold unit holding `units`: a short dip per thud.
func _dip_crates(units: int) -> void:
	if crates == null:
		return
	if _dipping != null:
		_dipping.kill()
	crates.position.y = _crates_y
	_dipping = create_tween()
	var at := 0.0
	for time in dip_times(units):
		_dipping.tween_interval(time - at)
		_dipping.tween_property(crates, "position:y", _crates_y - CRATE_DIP, DIP_DOWN)
		_dipping.tween_property(crates, "position:y", _crates_y, DIP_UP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		at = time + DIP_DOWN + DIP_UP


## Coins for one sale at `price` (a mini's is a share of the chalked price) with every factor in
## `boosts`; never below 1.
static func payout(price: float, factors: Dictionary) -> int:
	var total := float(price)
	for factor: float in factors.values():
		total *= factor
	return maxi(1, roundi(total))


## What a unit's price is multiplied by: save.golden_sale for a golden one, else 1.
static func golden_factor(is_golden: bool, save: SaveGame) -> float:
	return save.golden_sale if is_golden else 1.0


## The boosts a unit's sale gets out of `factors`: all of them, except that the golden lamp's Golden
## Age ("lamp") skips a golden unit until the projector node GOLD_AGE is bought.
static func boosts_for(is_golden: bool, factors: Dictionary, save: SaveGame) -> Dictionary:
	if not is_golden or save.tree_bought.has(GOLD_AGE):
		return factors
	var out := factors.duplicate()
	out.erase("lamp")
	return out


## What a unit's price is multiplied by for managerial work: save.own_sale if the player threw it
## themself (Cabbage.by_player), else 1. It multiplies with the golden factor and every boost.
static func own_factor(by_player: bool, save: SaveGame) -> float:
	return save.own_sale if by_player else 1.0


## The chance the street buys a unit when a full cabbage sells with `chance` (a mini: MINI_ACCEPTANCE more).
static func acceptance_for(chance: float, is_mini: bool) -> float:
	return minf(1.0, chance * MINI_ACCEPTANCE) if is_mini else chance


## Coins taken for selling a rotten unit at `price`, out of `available`: FINE times the price times
## `condense` (save.condense: a rotten one stakes what a condensed one holds, Cabbage.shown_count), at most all.
static func fine_for(price: int, available: int, condense := 1) -> int:
	return mini(FINE * maxi(condense, 1) * price, available)


## The gap's x span a sale can go out through (narrower once the QA bay is in).
func sell_span() -> Vector2:
	return _gap_x


## The QA bay is in: the sale zone shrinks to the gap's right two thirds.
func split() -> void:
	_gap_x.x = SPLIT_X
	var zone: CollisionShape3D = $Zone
	var box := zone.shape.duplicate() as BoxShape3D
	var right := zone.position.x + box.size.x / 2.0
	box.size.x = right - SPLIT_X
	zone.shape = box
	zone.position.x = (right + SPLIT_X) / 2.0


## Each rescue is printed to the verbose log (--verbose) with where the cabbage was.
func _physics_process(delta: float) -> void:
	for cabbage: Cabbage in get_tree().get_nodes_in_group(&"cabbages"):
		if cabbage.sold or cabbage.away or cabbage.freeze:
			continue
		var at := cabbage.global_position
		var inside := overlaps_body(cabbage)
		if inside or at.z < OUTSIDE_Z:
			if not inside:
				print_verbose("SaleWindow: cabbage past the window at %s, judged" % at)
			_judge(cabbage)
			continue
		var held := Hand.held != null and Hand.held.get_parent() == cabbage
		cabbage.stray_time = cabbage.stray_time + delta if not held and is_stray(at) else 0.0
		if cabbage.stray_time > STRAY_TIME:
			print_verbose("SaleWindow: cabbage strayed to %s, thrown back in" % at)
			cabbage.stray_time = 0.0
			cabbage.send_away(at, 0.01)
			_send_back(cabbage, 0.0)


## Off the mat at `at`, or hidden under the feeder ramp.
static func is_stray(at: Vector3) -> bool:
	var flat := Vector2(at.x, at.z)
	return not MAT.has_point(flat) or HIDDEN.any(func(r: Rect2) -> bool: return r.has_point(flat))


## How many crate thuds a cabbage holding `units` makes going out: a condensed one sounds as more
## than one sale.
static func thuds(units: int) -> int:
	return 2 if units > 1 else 1


func _judge(cabbage: Cabbage) -> void:
	var save := SaveManager.save
	var price := save.sale_price
	var x := clampf(cabbage.global_position.x, _gap_x.x, _gap_x.y)
	var out := Vector3(x, GAP_MID_Y, SUCK_TO_Z)
	_pull_draft(x, DRAFT)
	$Suck.pitch_scale = Cabbage.heavy_pitch(cabbage.units)
	$Suck.cue(cabbage.global_position)
	if thuds(cabbage.units) > 1:
		get_tree().create_timer(SECOND_THUD).timeout.connect($Suck.cue.bind(cabbage.global_position))
	if cabbage.rotten:
		# Inspected at the window and confiscated: no refusal, no coins, a fine.
		cabbage.suck_out(out, SUCK_TIME)
		fine(cabbage)
		return
	if not _buys(acceptance_for(Slate.acceptance(save), cabbage.mini)):
		save.refusals += 1
		cabbage.send_away(out, SUCK_TIME)
		refused.emit(cabbage)
		_bubble.say(price, out)
		_send_back(cabbage, SUCK_TIME + randf_range(AWAY_TIME.x, AWAY_TIME.y), true)
		return
	cabbage.suck_out(out, SUCK_TIME)
	var paid: int
	if cabbage.mini:
		# Free units: no stock, no units sold, a share of the price.
		save.minis_sold += 1
		paid = payout(price * save.mini_value * own_factor(cabbage.by_player(), save), boosts)
	else:
		cabbage.leave_stock(save)  # A grown mini (growing station) is a full unit but no stock.
		# A condensed cabbage (Cabbage.units) is that many sales in one: counted and paid as each.
		save.sold += cabbage.units
		save.golden_sold += cabbage.units * int(cabbage.golden)
		paid = payout(price * cabbage.units * golden_factor(cabbage.golden, save) * own_factor(cabbage.by_player(), save), boosts_for(cabbage.golden, boosts, save))
		save.grown_sold += int(cabbage.grown)
		if cabbage.golden:
			cabbage.ring_golden_sale()
	paid = int(save.hand_capped(&"coins", paid, cabbage.by_player()))
	_dip_crates(cabbage.units)
	count_seller(save, cabbage.lobbed, cabbage.units)
	sold.emit(cabbage, paid)
	coins.throw_in_after(THROW_DELAY, Vector3(x, throw_from.y, throw_from.z), paid)


## A rotten `cabbage` is fined, sold at the window or `burst` on the desk: it leaves the stock and
## fine_for the chalked price (times save.condense) comes off the tally.
func fine(cabbage: Cabbage, burst := false) -> void:
	var save := SaveManager.save
	cabbage.leave_stock(save)
	var taken := fine_for(save.sale_price, save.coins, save.condense)
	save.coins -= taken
	save.fines += 1
	fined.emit(cabbage, taken, burst)


## A sale goes to whoever threw it last: a hired hand (`lobbed`) or the player; a condensed
## cabbage counts as the `units` it holds.
static func count_seller(save: SaveGame, lobbed: bool, units := 1) -> void:
	if lobbed:
		save.hand_sold += units
	else:
		save.player_sold += units


## After `wait` seconds the street throws `cabbage` back in through the window (`refused`: emits thrown_back).
func _send_back(cabbage: Cabbage, wait: float, refused_unit := false) -> void:
	# The cabbage's own tween: a cabbage freed while away takes it along (a tree timer's lambda would
	# still run, with the freed capture, an engine error).
	cabbage.create_tween().tween_callback(func() -> void:
		var x := clampf(cabbage.global_position.x, _gap_x.x, _gap_x.y)
		var from := Vector3(x, REFUSE_FROM.x, REFUSE_FROM.y)
		var to := REFUSE_TO.position + REFUSE_TO.size * Vector3(randf(), 0.0, randf())
		cabbage.throw_in(from, Feeder.ballistic_velocity(from, to, REFUSE_TIME), CLEAR_TIME, REFUSE_TIME)
		$Refuse.cue(from)
		_pull_draft(x, REFUSE_DRAFT)
		if refused_unit:
			cabbage.mark_returned()
			thrown_back.emit(cabbage)).set_delay(wait)


func _buys(chance: float) -> bool:
	_owed += chance
	if _owed < 1.0:
		return false
	_owed -= 1.0
	return true
