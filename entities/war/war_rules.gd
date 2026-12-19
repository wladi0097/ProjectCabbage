class_name WarRules
## The war's rules on the save (research/war-contract.md): which unit types are hired, the army cap,
## buying and training figures, the fight's time limit, retreat and mid-round placing, and each
## unit's stats with its depot research applied. Pure static logic; WarFight runs the fight itself.

## Unit ids, in depot column order (research/war-units.md: the final roster).
const UNITS: Array[String] = UpgradeDesk.ARMY_UNITS
## The desk card (save.stamped) that hires each unit type. Every one also needs `war_mode`.
const UNIT_CARD := {
	field_associate = "war_mode",
	restructuring_charge = "unit_charge",
	senior_asset = "unit_senior",
	pult_crew = "unit_pult",
	courier = "unit_courier",
}
## Cabbages from stock per figure (field_associate paced in tools/pace.py ch3, war pass 2026-11-14:
## the figures lost in a war are its harvest drive; the others set in the balance pass 2026-11-15 so
## each is clearly cheaper than associates on the defences it counters: research/war-balance.md).
## The price with none of the unit's research. The senior asset's and the pult crew's set by the user
## 2026-12-19 (a full store mid chapter 3 had nothing to go into); the associate's stays where the war's
## opening is paced (doubled, chapter 3 ran 10 min longer: the store is short there).
const UNIT_PRICE := {field_associate = 1000, restructuring_charge = 500, senior_asset = 5000, pult_crew = 4000, courier = 1500}
## The price with the unit's whole chapter-3 chain (RESEARCH without a `card`) bought (the user: senior
## asset 10K, pult crew 9K; the rest twice UNIT_PRICE). Each step of that chain adds an equal share
## (hire_step), shown on its node; chapter 4's CIVIL UNREST steps add nothing. A figure is paid for when
## it is hired: research bought later never bills the ones already hired.
const UNIT_PRICE_FULL := {field_associate = 2000, restructuring_charge = 1000, senior_asset = 10000, pult_crew = 9000, courier = 3000}
## Seconds one figure trains before it joins save.army (WAR_TRAINING cuts it).
const UNIT_TRAINING := {field_associate = 15.0, restructuring_charge = 10.0, senior_asset = 45.0, pult_crew = 30.0, courier = 25.0}
## Army places one figure takes under the cap (default 1).
const UNIT_SPACE := {senior_asset = 2, pult_crew = 2}
## Base stats, in WarFight's cell units: hp, damage per hit, seconds between hits (interval),
## speed (cells/s), range (cells from the unit to the target's edge), splash (radius in cells, 0:
## single target), wall_mult (damage times this against walls), hops (crosses fences without
## breaking them, WarFight.HOP s a cell) and the target rule: "defence" (nearest defence, then the
## farmhouse), "wall" (the first standing fence on its straight path to the nearest defence, blows
## up on contact; no fence on that path: blows up at the defence).
const BASE_STATS := {
	field_associate = {hp = 150.0, damage = 25.0, interval = 1.0, speed = 1.2, range = 0.8, splash = 0.0, wall_mult = 1.0, hops = false, target = "defence"},
	restructuring_charge = {hp = 60.0, damage = 30.0, interval = 1.0, speed = 1.2, range = 0.6, splash = 1.2, wall_mult = 20.0, hops = false, target = "wall"},
	senior_asset = {hp = 860.0, damage = 18.0, interval = 1.0, speed = 0.9, range = 0.8, splash = 0.0, wall_mult = 1.0, hops = false, target = "defence"},
	pult_crew = {hp = 110.0, damage = 30.0, interval = 1.5, speed = 1.0, range = 3.0, splash = 1.0, wall_mult = 1.0, hops = false, target = "defence"},
	courier = {hp = 110.0, damage = 40.0, interval = 1.2, speed = 2.0, range = 0.8, splash = 0.0, wall_mult = 1.0, hops = true, target = "defence"},
}
## Depot research, one chain of five per unit, bought top down: each node multiplies one stat by
## `step` (+12% to +30%), costs `price` in its unit's currency (UNIT_CURRENCY), and needs its `parent`
## bought first ("": none). Priced so a unit's card leaves the player able to buy only the first one
## to three of its chain, each later step a few minutes of that currency's income at the wars it helps
## with (tools/pace.py ch3 bal, user 2026-12-18: before, a player bought almost the whole tree at once).
## The big old steps were split in two (SPLITS): the old id is now the second half, the new id the
## first, and the two multiply to the old step, so an old save's research is worth what it was.
## The save number each unit type's research is paid in (UpgradeDesk.pay): the staff in coins, the
## charges, the pult crews and the couriers in Findings. (The charges were paid in cabbages until
## 2026-12-18: every step emptied the store, and with it the sales, for minutes at ~95 min.) The
## Findings chains are priced together so the stars card's ¶400K is not starved at the chapter's end
## (tools/pace.py ch3 bal).
const UNIT_CURRENCY := {field_associate = "coins", restructuring_charge = "findings", senior_asset = "coins",
		pult_crew = "findings", courier = "findings"}
const RESEARCH: Array[Dictionary] = [
	{id = "fa_hp_0", unit = "field_associate", stat = "hp", step = 1.1402, price = 120000, parent = ""},
	{id = "fa_hp_1", unit = "field_associate", stat = "hp", step = 1.1402, price = 250000, parent = "fa_hp_0"},
	{id = "fa_speed_1", unit = "field_associate", stat = "speed", step = 1.25, price = 400000, parent = "fa_hp_1"},
	{id = "fa_damage_1", unit = "field_associate", stat = "damage", step = 1.3, price = 600000, parent = "fa_speed_1"},
	{id = "fa_hp_2", unit = "field_associate", stat = "hp", step = 1.16, price = 900000, parent = "fa_damage_1"},
	{id = "rc_hp_0", unit = "restructuring_charge", stat = "hp", step = 1.2248, price = 30000, parent = ""},
	{id = "rc_wall_0", unit = "restructuring_charge", stat = "wall_mult", step = 1.2248, price = 50000, parent = "rc_hp_0"},
	{id = "rc_hp_1", unit = "restructuring_charge", stat = "hp", step = 1.2248, price = 75000, parent = "rc_wall_0"},
	{id = "rc_wall_1", unit = "restructuring_charge", stat = "wall_mult", step = 1.2248, price = 110000, parent = "rc_hp_1"},
	{id = "rc_splash_1", unit = "restructuring_charge", stat = "splash", step = 1.3, price = 150000, parent = "rc_wall_1"},
	{id = "sa_hp_0", unit = "senior_asset", stat = "hp", step = 1.1402, price = 300000, parent = ""},
	{id = "sa_hp_1", unit = "senior_asset", stat = "hp", step = 1.1402, price = 500000, parent = "sa_hp_0"},
	{id = "sa_speed_1", unit = "senior_asset", stat = "speed", step = 1.25, price = 800000, parent = "sa_hp_1"},
	{id = "sa_damage_1", unit = "senior_asset", stat = "damage", step = 1.3, price = 1200000, parent = "sa_speed_1"},
	{id = "sa_hp_2", unit = "senior_asset", stat = "hp", step = 1.3, price = 1600000, parent = "sa_damage_1"},
	{id = "pc_damage_0", unit = "pult_crew", stat = "damage", step = 1.1402, price = 80000, parent = ""},
	{id = "pc_damage_1", unit = "pult_crew", stat = "damage", step = 1.1402, price = 120000, parent = "pc_damage_0"},
	{id = "pc_range_1", unit = "pult_crew", stat = "range", step = 1.25, price = 170000, parent = "pc_damage_1"},
	{id = "pc_splash_1", unit = "pult_crew", stat = "splash", step = 1.3, price = 200000, parent = "pc_range_1"},
	{id = "pc_damage_2", unit = "pult_crew", stat = "damage", step = 1.3, price = 250000, parent = "pc_splash_1"},
	{id = "cr_speed_0", unit = "courier", stat = "speed", step = 1.1181, price = 40000, parent = ""},
	{id = "cr_speed_1", unit = "courier", stat = "speed", step = 1.1181, price = 60000, parent = "cr_speed_0"},
	{id = "cr_hp_0", unit = "courier", stat = "hp", step = 1.1402, price = 90000, parent = "cr_speed_1"},
	{id = "cr_hp_1", unit = "courier", stat = "hp", step = 1.1402, price = 120000, parent = "cr_hp_0"},
	{id = "cr_damage_1", unit = "courier", stat = "damage", step = 1.3, price = 160000, parent = "cr_hp_1"},
	# Chapter 4, with the CIVIL UNREST card (`card`: hidden and not for sale until it is stamped): four
	# more steps on every chain, +15% each, for the bandit camps (entities/map_table/bandit_camp.gd).
	# The third step waits for UNREST LEVEL 3, the fourth for 5 (UNREST_LEVEL).
	# ponytail: prices provisional, not paced yet.
	{id = "fa_hp_3", unit = "field_associate", stat = "hp", step = 1.15, price = 100000000, parent = "fa_hp_2", card = "civil_unrest"},
	{id = "fa_damage_2", unit = "field_associate", stat = "damage", step = 1.15, price = 250000000, parent = "fa_hp_3", card = "civil_unrest"},
	{id = "fa_hp_4", unit = "field_associate", stat = "hp", step = 1.15, price = 500000000, parent = "fa_damage_2", card = "civil_unrest"},
	{id = "fa_damage_3", unit = "field_associate", stat = "damage", step = 1.15, price = 1000000000, parent = "fa_hp_4", card = "civil_unrest"},
	{id = "rc_hp_2", unit = "restructuring_charge", stat = "hp", step = 1.15, price = 200000, parent = "rc_splash_1", card = "civil_unrest"},
	{id = "rc_wall_2", unit = "restructuring_charge", stat = "wall_mult", step = 1.15, price = 300000, parent = "rc_hp_2", card = "civil_unrest"},
	{id = "rc_hp_3", unit = "restructuring_charge", stat = "hp", step = 1.15, price = 500000, parent = "rc_wall_2", card = "civil_unrest"},
	{id = "rc_splash_2", unit = "restructuring_charge", stat = "splash", step = 1.15, price = 800000, parent = "rc_hp_3", card = "civil_unrest"},
	{id = "sa_hp_3", unit = "senior_asset", stat = "hp", step = 1.15, price = 150000000, parent = "sa_hp_2", card = "civil_unrest"},
	{id = "sa_damage_2", unit = "senior_asset", stat = "damage", step = 1.15, price = 350000000, parent = "sa_hp_3", card = "civil_unrest"},
	{id = "sa_hp_4", unit = "senior_asset", stat = "hp", step = 1.15, price = 700000000, parent = "sa_damage_2", card = "civil_unrest"},
	{id = "sa_damage_3", unit = "senior_asset", stat = "damage", step = 1.15, price = 1400000000, parent = "sa_hp_4", card = "civil_unrest"},
	{id = "pc_damage_3", unit = "pult_crew", stat = "damage", step = 1.15, price = 1000000, parent = "pc_damage_2", card = "civil_unrest"},
	{id = "pc_range_2", unit = "pult_crew", stat = "range", step = 1.15, price = 2000000, parent = "pc_damage_3", card = "civil_unrest"},
	{id = "pc_damage_4", unit = "pult_crew", stat = "damage", step = 1.15, price = 3000000, parent = "pc_range_2", card = "civil_unrest"},
	{id = "pc_splash_2", unit = "pult_crew", stat = "splash", step = 1.15, price = 4500000, parent = "pc_damage_4", card = "civil_unrest"},
	{id = "cr_hp_2", unit = "courier", stat = "hp", step = 1.15, price = 1200000, parent = "cr_damage_1", card = "civil_unrest"},
	{id = "cr_damage_2", unit = "courier", stat = "damage", step = 1.15, price = 2400000, parent = "cr_hp_2", card = "civil_unrest"},
	{id = "cr_hp_3", unit = "courier", stat = "hp", step = 1.15, price = 3600000, parent = "cr_damage_2", card = "civil_unrest"},
	{id = "cr_damage_3", unit = "courier", stat = "damage", step = 1.15, price = 5000000, parent = "cr_hp_3", card = "civil_unrest"},
]
## Chapter 4's later CIVIL UNREST steps, research and depot GENERAL alike: the rebel camps' UNREST
## LEVEL each waits for (unrest_reached), so a full archive or purse at the card buys only the first
## two of each chain and the rest come with the camps recovered. Kept here, not on the nodes, so the
## node lines keep the fields tools/pace.py reads.
const UNREST_LEVEL := {fa_hp_4 = 3, fa_damage_3 = 5, rc_hp_3 = 3, rc_splash_2 = 5, sa_hp_4 = 3, sa_damage_3 = 5,
		pc_damage_4 = 3, pc_splash_2 = 5, cr_hp_3 = 3, cr_damage_3 = 5, war_cap_5 = 3, war_drill_2 = 3, war_drill_3 = 5,
		war_resurvey = 2}
## The split steps (2026-11-16): new first half -> the old id, now the second half. migrate_research
## files the first half for a save that bought the old id before the split.
const SPLITS := {fa_hp_0 = "fa_hp_1", rc_hp_0 = "rc_hp_1", rc_wall_0 = "rc_wall_1", sa_hp_0 = "sa_hp_1",
		pc_damage_0 = "pc_damage_1", cr_speed_0 = "cr_speed_1", cr_hp_0 = "cr_hp_1"}

const BASE_CAP := 3
## Army cap added by the BIGGER ARMIES card, and by each depot GENERAL war_cap_1..5 node.
const CARD_CAP := 2
const NODE_CAP := 2
## The fight's time limit: BASE_FIGHT, then FIGHT_STEPS[n - 1] with n depot GENERAL war_time_1..3 nodes.
const BASE_FIGHT := 40.0
const FIGHT_STEPS := [60.0, 90.0, 105.0]
## Training time kept by each depot GENERAL war_training_1..4 node (0.75: 25% shorter each).
const NODE_TRAINING := 0.75
## Damage of every unit type times this per depot GENERAL war_drill_1..3 node (chapter 4).
const DRILL_STEP := 1.15
## Retreat share with the RETREAT card, added per war_retreat_1..5 node, and its top.
const BASE_RETREAT := 0.3
const NODE_RETREAT := 0.1
const MAX_RETREAT := 0.8


static func unit_unlocked(save: SaveGame, unit: String) -> bool:
	return UNIT_CARD.has(unit) and save.stamped.has("war_mode") and save.stamped.has(UNIT_CARD[unit])


static func army_cap(save: SaveGame) -> int:
	return BASE_CAP + CARD_CAP * int(save.stamped.has("bigger_armies")) + NODE_CAP * _nodes(save, "war_cap_", 5)


## Army places one figure of `unit` takes (UNIT_SPACE).
static func unit_space(unit: String) -> int:
	return int(UNIT_SPACE.get(unit, 1))


## The places of figures ready plus figures in training: what the cap counts.
static func army_size(save: SaveGame) -> int:
	var size := 0
	for entry: Dictionary in save.army_training:
		size += unit_space(entry.unit)
	for unit: String in save.army:
		size += int(save.army[unit]) * unit_space(unit)
	return size


## Whether one more figure of `unit` fits under the army cap.
static func fits(save: SaveGame, unit: String) -> bool:
	return army_size(save) + unit_space(unit) <= army_cap(save)


static func fight_seconds(save: SaveGame) -> float:
	var n := _nodes(save, "war_time_", 3)
	return BASE_FIGHT if n == 0 else float(FIGHT_STEPS[n - 1])


static func training_seconds(save: SaveGame, unit: String) -> float:
	return float(UNIT_TRAINING[unit]) * pow(NODE_TRAINING, _nodes(save, "war_training_", 4))


## One figure of `unit`'s cabbages with depot nodes `research` (save.unit_research) bought: UNIT_PRICE
## plus hire_step for each step of its chapter-3 chain bought.
static func unit_cabbage_price(unit: String, research := PackedStringArray()) -> int:
	var price: int = UNIT_PRICE[unit]
	for node in RESEARCH:
		if node.unit == unit and not node.has("card") and research.has(node.id):
			price += hire_step(unit)
	return price


## What one step of `unit`'s chapter-3 chain adds to its hire price (a clean 100: the chain is five steps).
static func hire_step(unit: String) -> int:
	@warning_ignore("integer_division")
	return (int(UNIT_PRICE_FULL[unit]) - int(UNIT_PRICE[unit])) / CHAIN


## Steps in each unit's chapter-3 research chain.
const CHAIN := 5


## The share of placed, living units a retreat brings home: 0 without the RETREAT card.
static func retreat_share(save: SaveGame) -> float:
	if not save.stamped.has("retreat"):
		return 0.0
	return minf(BASE_RETREAT + NODE_RETREAT * _nodes(save, "war_retreat_", 5), MAX_RETREAT)


static func can_place_mid_round(save: SaveGame) -> bool:
	return save.stamped.has("tactics")


## `unit`'s stats (BASE_STATS keys) with every research node bought for it and the GENERAL drill
## (war_drill_n, every unit type) applied.
static func unit_stats(save: SaveGame, unit: String) -> Dictionary:
	var stats: Dictionary = BASE_STATS[unit].duplicate()
	for node in RESEARCH:
		if node.unit == unit and save.unit_research.has(node.id):
			stats[node.stat] = float(stats[node.stat]) * float(node.step)
	stats.damage = float(stats.damage) * pow(DRILL_STEP, _nodes(save, "war_drill_", 3))
	return stats


## Hired, fitting under the army cap, and the cabbages in the store (`out`: UpgradeDesk.units_out, cabbages
## out of the chute can't pay).
static func can_buy(save: SaveGame, unit: String, out := Vector2i.ZERO) -> bool:
	return unit_unlocked(save, unit) and fits(save, unit) \
			and UpgradeDesk.spendable(save, "stock", out) >= unit_cabbage_price(unit, save.unit_research)


## Pays one figure's cabbages and queues its training; false (nothing changes) if it can't be bought.
static func buy(save: SaveGame, unit: String, out := Vector2i.ZERO) -> bool:
	if not can_buy(save, unit, out):
		return false
	UpgradeDesk.pay(save, "stock", unit_cabbage_price(unit, save.unit_research), out)
	var seconds := training_seconds(save, unit)
	save.army_training.append({unit = unit, left = seconds, total = seconds})  # total: the bar stays true if a training node is bought mid-way.
	return true


## Whether `save` has a figure of `unit` to dismiss: one ready, or one in training.
static func can_dismiss(save: SaveGame, unit: String) -> bool:
	return int(save.army.get(unit, 0)) > 0 or save.army_training.any(func(entry: Dictionary) -> bool: return entry.unit == unit)


## Dismisses one figure of `unit` (the depot's trash circle): a ready one first, else the newest of its
## trainees (it never started, or the front trains on). Nothing is paid back: the cabbages went into
## the requisition. False (nothing changes) if there is none.
static func dismiss(save: SaveGame, unit: String) -> bool:
	var ready := int(save.army.get(unit, 0))
	if ready > 0:
		save.army[unit] = ready - 1
		return true
	for i in range(save.army_training.size() - 1, -1, -1):
		if save.army_training[i].unit == unit:
			save.army_training.remove_at(i)
			return true
	return false


## Trains the queue's front figure for `delta` seconds; time left over goes on to the next one.
## Finished figures join save.army.
static func tick_training(save: SaveGame, delta: float) -> void:
	while delta > 0.0 and not save.army_training.is_empty():
		var front: Dictionary = save.army_training[0]
		var used := minf(delta, float(front.left))
		front.left = float(front.left) - used
		delta -= used
		if front.left <= 0.0:
			save.army_training.pop_front()
			save.army[front.unit] = int(save.army.get(front.unit, 0)) + 1


static func research_node(id: String) -> Dictionary:
	for node in RESEARCH:
		if node.id == id:
			return node
	return {}


## The currency research node `id` is paid in: its unit's (UNIT_CURRENCY).
static func research_currency(id: String) -> String:
	return UNIT_CURRENCY[research_node(id).unit]


## Not bought yet, its parent bought, its unit hired, its `card` (if any) stamped, its UNREST_LEVEL
## reached (unrest_reached) and its price there in its currency.
static func can_buy_research(save: SaveGame, id: String) -> bool:
	var node := research_node(id)
	return not node.is_empty() and not save.unit_research.has(id) \
			and (node.parent == "" or save.unit_research.has(node.parent)) \
			and (node.get("card", "") == "" or save.stamped.has(node.card)) \
			and unrest_reached(save, int(UNREST_LEVEL.get(id, 0))) \
			and unit_unlocked(save, node.unit) and UpgradeDesk.spendable(save, research_currency(id)) >= int(node.price)


## Whether the rebel camps' UNREST LEVEL (BanditCamp.level) is `level` or more: chapter 4's later
## CIVIL UNREST steps wait for it (UNREST_LEVEL).
static func unrest_reached(save: SaveGame, level: int) -> bool:
	return BanditCamp.level(save) >= level


## A save that bought a split step's old id before the split gets its new first half filed, so its
## research is worth what it was (UpgradeDesk.migrate; idempotent: a new save buys the first half first).
static func migrate_research(save: SaveGame) -> void:
	for first: String in SPLITS:
		if save.unit_research.has(SPLITS[first]) and not save.unit_research.has(first):
			save.unit_research.append(first)


static func buy_research(save: SaveGame, id: String) -> bool:
	if not can_buy_research(save, id):
		return false
	UpgradeDesk.pay(save, research_currency(id), int(research_node(id).price))
	save.unit_research.append(id)
	return true


## How many of the depot GENERAL nodes (save.tree_bought) `prefix`1..`count` are bought.
static func _nodes(save: SaveGame, prefix: String, count: int) -> int:
	var bought := 0
	for i in range(1, count + 1):
		bought += int(save.tree_bought.has(prefix + str(i)))
	return bought
