class_name Manager
extends Node3D
## The manager drops by (desk card "managerial_oversight"): every few minutes his shadow falls in
## through the window across the top of the mat, he raps on the glass, and a speech bubble at the
## top edge asks for a unit quota in save.manager_time seconds, with a countdown and the units moved
## since. The quota is what was sold in the last QUOTA_WINDOW seconds, scaled to the time given and
## raised by save.manager_raise, but never more than can reach the street in the time (capped: at most
## MARGIN of deliverable, what the chute can drop and the stock, packs and farm can supply; with
## nothing to deliver he doesn't come in yet). Met: the street throws a bonus of quota × price × manager_reward
## coins in through the window. While a war is on (LateGame.at_war) he is on hold (bubble hidden): no clock, no
## quota, no verdict, sales meanwhile don't count; he resumes as he was. Missed: a performance concern memo; after EASE_AFTER misses in a row
## the next quotas ask EASE of it until one is met (save.quota_misses_row). Nuclear steps on the
## projector: OUT OF OFFICE stops his clock while the camera is off the desk (clock_runs); the gifts
## (GIFTS) let a click on his note hand him stored cabbages for more time, once a visit (give). Nothing about a
## visit is saved; quitting mid-quota just ends it.

enum Phase { AWAY, ARRIVING, QUOTA, VERDICT, LEAVING }

const CARD := "managerial_oversight"
## Seconds before the first visit: just after the card is stamped CARD_VISIT, after a load
## FIRST_VISIT; then between visits (min..max).
const CARD_VISIT := 5.0
const FIRST_VISIT := 60.0
const VISIT_EVERY := Vector2(150.0, 240.0)
## Sales are sampled every SAMPLE_EVERY seconds; the quota looks back QUOTA_WINDOW seconds.
const SAMPLE_EVERY := 5.0
const QUOTA_WINDOW := 300.0
## The pace is never read off less than MIN_SPAN seconds: the first visit, CARD_VISIT after the
## stamp, would otherwise scale a single 5 s sample into a random quota.
const MIN_SPAN := 30.0
const MIN_QUOTA := 3
## After EASE_AFTER quotas missed in a row, head office asks EASE of the quota until one is met
## (flat, it doesn't compound), and the bubble says the target was revised.
const EASE_AFTER := 2
const EASE := 0.8
## A quota asks for at most this share of what can be delivered in its time. That count already
## assumes a quick flick of every cabbage the moment it is there and average restock luck, so a
## tenth is left for a fumble, a refusal or a slow chute.
const MARGIN := 0.9
## Seconds from a cabbage landing to its sale for a quick player (the average is about 1.9).
const QUICK_FLICK := 1.0
const Feeder := preload("res://worlds/components/cabbage_feeder.gd")
const ARRIVE_TIME := 1.4
const LEAVE_TIME := 1.2
const VERDICT_TIME := 3.0
## The last TICK_FROM seconds of a quota tick once a second.
const TICK_FROM := 5
## The shadow: where it rests (world), how far back toward the street it starts, how dark it gets.
const SHADOW_REST := Vector3(1.05, 0.9, -0.32)
const SHADOW_BACK := 1.4
const SHADOW_ALPHA := 0.95
## Where the bonus coins come up from, hidden below the sill outside (the sale window's throw_from).
const COINS_FROM := Vector3(1.05, 0.42, -1.12)

const ASKS := ["I'll need %d cabbages in the next %d seconds.", "Head office wants %d cabbages. You have %d seconds.",
		"%d cabbages. %d seconds. I'll wait.", "Let's see %d cabbages before %d seconds are up."]
## OUT OF OFFICE (projector): his clock stops while the camera is off the desk (clock_runs).
const AWAY_NODE := "manager_away"
## The gifts (projector, dearest first): bought, a click on his note during a quota hands him that
## share of the stored cabbages for that many seconds more, once a visit (gift_for).
const GIFTS := [["manager_gift_3", 0.17, 30.0], ["manager_gift_2", 0.15, 20.0], ["manager_gift_1", 0.10, 10.0]]
const PRAISE := ["Acceptable.", "That will do.", "Noted. Carry on."]
const SCORN := ["I see.", "Disappointing.", "We'll talk."]

@export var coins: CoinPile
## The milestone memo layer (entities/milestone/), which also posts the performance concern.
@export var memo: Node

var phase := Phase.AWAY
var quota := 0
var sold_at := 0
var left := 0.0
var line := ""
var met := false
## This visit's quota was eased after misses in a row (the bubble says so).
var revised := false
var bonus := 0
## A war is on (LateGame.at_war): everything waits, and the bubble hides.
var on_hold := false
## A war paused this visit's quota under way: once it resumes, the bubble says it was on hold.
var was_on_hold := false
## Seconds this visit's gift added to the deadline (0: none given yet).
var extra := 0.0
var _sold_seen := 0
var _wait := FIRST_VISIT
var _t := 0.0
var _sample_clock := 0.0
var _samples := PackedInt32Array()
var _ticked := 0

@onready var _shadow: Decal = $Shadow
@onready var _bubble: ManagerBubble = $Bubble/Speech


func _ready() -> void:
	_shadow.visible = false
	_bubble.manager = self
	_wait = first_wait(SaveManager.save.stamped.has(CARD))

func _process(delta: float) -> void:
	var save := SaveManager.save
	if not visits(save):
		if phase != Phase.AWAY:  # The ending has begun: he is simply gone, quota and all.
			phase = Phase.AWAY
			_shadow.visible = false
			$Bubble.visible = false
		return
	# While a war is on he waits where he is: no clock, no new quota, no verdict, and what is sold in
	# the meantime doesn't count toward a quota under way (sold_at moves with it).
	var held := LateGame.at_war
	if on_hold and not held and phase == Phase.QUOTA:
		_bubble.pop()  # Back from the war: the bubble comes up again.
	on_hold = held
	if on_hold and phase in [Phase.ARRIVING, Phase.QUOTA]:
		was_on_hold = true
	if on_hold:
		sold_at += save.sold - _sold_seen
	_sold_seen = save.sold
	if on_hold:
		return
	# Sampling starts once the card is stamped, so sales from before it don't raise the first quota.
	if _samples.is_empty():
		_samples.append(save.sold)
	_sample_clock += delta
	if _sample_clock >= SAMPLE_EVERY:
		_sample_clock -= SAMPLE_EVERY
		_samples.append(save.sold)
		if _samples.size() > QUOTA_WINDOW / SAMPLE_EVERY + 1:
			_samples.remove_at(0)
	if phase != Phase.QUOTA or clock_runs(save, _off_table()):
		_t += delta
	match phase:
		Phase.AWAY:
			_wait -= delta
			if _wait <= 0.0:
				_arrive(save)
		Phase.ARRIVING:
			_pose_shadow(ease(minf(_t / ARRIVE_TIME, 1.0), -2.0))
			if _t >= ARRIVE_TIME:
				_t = 0.0
				phase = Phase.QUOTA
				_bubble.pop()
		Phase.QUOTA:
			_pose_shadow(1.0)
			left = maxf(deadline(save) - _t, 0.0)
			if save.sold - sold_at >= quota:
				_verdict(save, true)
			elif left <= 0.0:
				_verdict(save, false)
			elif ceili(left) <= TICK_FROM and ceili(left) != _ticked:
				_ticked = ceili(left)
				$Tick.play()
		Phase.VERDICT:
			_pose_shadow(1.0)
			if _t >= VERDICT_TIME:
				_t = 0.0
				phase = Phase.LEAVING
		Phase.LEAVING:
			_pose_shadow(1.0 - ease(minf(_t / LEAVE_TIME, 1.0), 2.0))
			if _t >= LEAVE_TIME:
				_shadow.visible = false
				phase = Phase.AWAY
				_wait = randf_range(VISIT_EVERY.x, VISIT_EVERY.y)


## The seconds this quota gives: save.manager_time and what a gift added.
func deadline(save: SaveGame) -> float:
	return save.manager_time + extra


## Whether his quota clock runs: always, except while the camera is `off_table` once OUT OF OFFICE is bought.
static func clock_runs(save: SaveGame, off_table: bool) -> bool:
	return not (off_table and save.tree_bought.has(AWAY_NODE))


## The camera is off the desk: at the farm TV or the map table (LateGame.away), or looking through the
## telescope (the memo layer holds it).
func _off_table() -> bool:
	var scope: Variant = memo.get("telescope") if memo != null else null
	return LateGame.away or (is_instance_valid(scope) and scope.is_looking())


## The dearest gift bought, [node, share, seconds], or [] for none.
static func gift_for(save: SaveGame) -> Array:
	for gift: Array in GIFTS:
		if save.tree_bought.has(gift[0]):
			return gift
	return []


## The cabbages a gift of `share` takes from `stored` (the store, not the ones out): at least one.
static func gift_size(stored: int, share: float) -> int:
	return maxi(ceili(stored * share), 1)


## A gift can be handed over now: one is bought, a quota is running (no war), none given this visit,
## and the store has a cabbage to give (`stored`).
func can_gift(save: SaveGame, stored: int) -> bool:
	return phase == Phase.QUOTA and not on_hold and extra == 0.0 and not gift_for(save).is_empty() and stored > 0


## The cabbages in the store now (UpgradeDesk.spendable: the ones out on the mat or in a hand can't be given).
static func stored_now(save: SaveGame) -> int:
	return UpgradeDesk.spendable(save, "stock", UpgradeTree.units_out_now())


## The player clicked his note: the gift goes from the store (UpgradeDesk.pay, as a card is paid) and
## the deadline grows by its seconds. False when none can be given.
func give(save: SaveGame) -> bool:
	var stored := stored_now(save)
	if not can_gift(save, stored):
		return false
	var gift := gift_for(save)
	var size := gift_size(stored, gift[1])
	UpgradeDesk.pay(save, "stock", size, UpgradeTree.units_out_now())
	extra = gift[2]
	SaveManager.log_event("manager_gift", gift[0], size, "stock")
	$Approve.play()
	_bubble.pop()
	return true


## Whether he comes to the window at all: once his card is stamped, until the ending (the gun card).
static func visits(save: SaveGame) -> bool:
	return save.stamped.has(CARD) and not Feeder.Events.chapter_5(save)


## Units sold in the last stretch of `samples` (save.sold every SAMPLE_EVERY s, oldest first, the
## last one `since` seconds ago), scaled to `time` seconds and raised by `raise`; never below MIN_QUOTA. The stretch counts
## as at least MIN_SPAN seconds.
static func quota_for(samples: PackedInt32Array, sold: int, time: float, raise: float, since := 0.0) -> int:
	var span := maxf((samples.size() - 1) * SAMPLE_EVERY + since, MIN_SPAN)
	var recent := sold - samples[0] if not samples.is_empty() else 0
	return maxi(MIN_QUOTA, ceili(recent / span * time * raise))


## The quota `asked` held to what `can` arrive (deliverable): at most MARGIN of it, in whole cabbages
## off the chute that each hold `whole` (save.condense: a condensed one can't be sold in part, so the
## cap never asks for a sliver of one more), and the MIN_QUOTA floor only as far as that many can.
static func capped(asked: int, can: int, whole := 1) -> int:
	return maxi(mini(asked, floori(can * MARGIN / whole) * whole), mini(MIN_QUOTA, can))


## The most full cabbages that can reach the street in a quota (the walk-in included) with `on_mat`
## cabbages already out on the mat (fresh ones, a condensed one as what it holds): the chute at its
## best gap with a quick flick, each drop holding drop_holds, no more than the supply has, less the
## rotten share. The price, the chute lever and buying packs are the player's to fix inside
## the time, so the refusals, a shut chute and coins left unspent don't lower it.
static func deliverable(save: SaveGame, on_mat: int) -> int:
	var gap := Feeder.best_gap(save.dispense_interval, save.restock_delay, save.desk_capacity, QUICK_FLICK)
	var drops := (save.manager_time + ARRIVE_TIME - QUICK_FLICK) / gap
	var fresh := 1.0 - 1.0 / Feeder.ROTTEN_EVERY if Feeder.rotten_comes(save) else 1.0
	return on_mat + floori(minf(drops * drop_holds(save), maxf(supply(save) - on_mat, 0.0)) * fresh)


## The cabbages a fresh drop off the chute holds on average (CabbageFeeder.condensed): golden ones
## (Feeder.golden_share of the drops) save.golden_condense, research ones (research_share of the rest)
## save.research_condense, plain ones save.condense. Their chains lag the plain one, so counting
## every drop as save.condense asked for more than the chute brings once condensing starts.
static func drop_holds(save: SaveGame) -> float:
	var golden := Feeder.golden_share(save.golden_stock, save.stock, save.golden_condense, save.condense)
	var research := (1.0 - golden) * Feeder.research_share(save)
	return golden * maxi(save.golden_condense, 1) + research * maxi(save.research_condense, 1) \
			+ (1.0 - golden - research) * maxi(save.condense, 1)


## What the fresh `cabbages` out (not sold, mini or rotten) will count toward a quota: a condensed
## one as what it holds, the way the sale window counts it.
static func mat_units(cabbages: Array) -> int:
	var units := 0
	for c: Cabbage in cabbages:
		if not c.sold and not c.mini and not c.rotten:
			units += c.units
	return units


## Full cabbages there are to sell in a quota: the stock (the mat's included), the farm's harvests in
## the time, and the packs the tally can pay for (with what the stock will bring): all of them once a
## pack pays for itself. No packs once the supply console is gone (SupplyConsole.retired).
static func supply(save: SaveGame) -> float:
	var cost := SupplyConsole.pack_cost(save)
	var money := save.coins + save.stock * save.sale_price
	var packs := 0.0
	if save.buy_unlocked and not SupplyConsole.retired(save) and money >= cost:
		packs = INF if cost <= save.pack_size * save.sale_price else floorf(float(money) / cost)
	return save.stock + harvests(save, save.manager_time + ARRIVE_TIME) + packs * save.pack_size


## Cabbages the farm can bring in within `time` s, pulled by hand: every planted square once it is
## ripe, and again each grow time after with a seed per replant, each square at its own yield (a farm
## square gives more, FarmScreen.harvest_yield); the seeds go to the squares that give most.
static func harvests(save: SaveGame, time: float) -> int:
	var farm: Variant = LateGame.rules(LateGame.FARM_SCREEN)  # FarmScreen; none in the demo.
	if not save.stamped.has("family_farm") or farm == null:
		return 0
	var ripe: float = farm.grow_time(save)
	var units := 0
	var replants: Array[int] = []  # What each further harvest would give, one entry per seed it takes.
	for i in save.farm_growth.size():
		var grown := save.farm_growth[i]
		var crop: int = farm.harvest_yield(save, true, i)
		var again := 0
		if grown >= 0.0 and ripe - grown <= time:
			units += crop
			again = floori((time - maxf(ripe - grown, 0.0)) / ripe)
		elif grown == farm.EMPTY:
			again = floori(time / ripe)
		for n in again:
			replants.append(crop)
	replants.sort()
	var seeds := mini(replants.size(), save.farm_seeds + save.farm_seeds_carried)
	for more in replants.slice(replants.size() - seeds):
		units += more
	return units


## The quota `q` after `misses_row` quotas missed in a row: EASE of it from EASE_AFTER on (never
## below one cabbage; nothing stays nothing).
static func eased(q: int, misses_row: int) -> int:
	return maxi(roundi(q * EASE), mini(q, 1)) if misses_row >= EASE_AFTER else q


## Seconds to the first visit: FIRST_VISIT when the card was `stamped` before the load, else CARD_VISIT
## (the wait only runs once the card is stamped, so he comes just after it).
static func first_wait(stamped: bool) -> float:
	return FIRST_VISIT if stamped else CARD_VISIT


## The coins thrown in for a met quota of `units` at `price` each.
static func bonus_for(units: int, price: int, reward: float) -> int:
	return maxi(1, ceili(units * price * reward))


func _arrive(save: SaveGame) -> void:
	quota = capped(quota_for(_samples, save.sold, save.manager_time, save.manager_raise, _sample_clock),
			deliverable(save, mat_units(get_tree().get_nodes_in_group(&"cabbages"))), maxi(save.condense, 1))
	revised = save.quota_misses_row >= EASE_AFTER
	was_on_hold = false
	quota = eased(quota, save.quota_misses_row)
	if quota <= 0:
		_wait = SAMPLE_EVERY  # Nothing to deliver (no stock, no pack he can pay for): he looks in again later.
		return
	sold_at = save.sold
	extra = 0.0
	left = save.manager_time
	line = tr(ASKS.pick_random()) % [quota, roundi(save.manager_time)]
	_ticked = 0
	_t = 0.0
	phase = Phase.ARRIVING
	_shadow.visible = true
	_pose_shadow(0.0)
	$Knock.play()


func _verdict(save: SaveGame, success: bool) -> void:
	met = success
	_t = 0.0
	phase = Phase.VERDICT
	var moved := save.sold - sold_at
	if success:
		bonus = bonus_for(quota, save.sale_price, save.manager_reward)
		line = tr(PRAISE.pick_random()) + tr(" Bonus: $%s.") % Num.text(bonus)
		save.quotas_met += 1
		save.quota_misses_row = 0
		SaveManager.log_event("quota_met", "", bonus)
		coins.throw_in(COINS_FROM, bonus)  # In the same frame as the praise below, never after it.
		$Approve.play()
	else:
		line = tr(SCORN.pick_random())
		save.quotas_missed += 1
		save.quota_misses_row += 1
		SaveManager.log_event("quota_missed", "", quota)
		memo.post({re = "PERFORMANCE CONCERN", note = tr("A quota of %d cabbages was set. %d were moved.") % [quota, moved],
				bonus = "Nothing. This memo is the consequence."})
		$Rap.play()
	_bubble.pop()


## `shown` 0 (still out in the street) .. 1 (fully in across the mat), with a slow weight shift.
func _pose_shadow(shown: float) -> void:
	var time := Time.get_ticks_msec() / 1000.0
	_shadow.position = SHADOW_REST + Vector3(0.02 * sin(time * 0.6), 0.0, -SHADOW_BACK * (1.0 - shown))
	_shadow.rotation.y = 0.04 * sin(time * 0.45)
	_shadow.modulate.a = SHADOW_ALPHA * shown
