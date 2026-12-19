class_name DepotResearch
extends RefCounted
## The depot sheet's DEVELOPMENT PROGRAMME: the war research (WarRules.RESEARCH) as the shared
## upgrade tree's rules (UpgradeTree.rules, like FarmTree and the projector), one tree for the whole
## depot, laid out as an org chart round the hub (UpgradeTree.hub_at): above it the GENERAL department
## with its four war chains spreading left and right (GENERAL: Findings, save.tree_bought), below it a row
## of department plates (DEPTS: info only, never bought) in the columns' order, each unit's research
## going down under its plate: the root, its first child on the left with the grandchild under it, the
## second child on the right half a row lower, so no two titles meet in English or German. A unit not
## hired yet shows nothing in its slot; the others keep their places. Unit research is paid in its unit's
## currency (WarRules.UNIT_CURRENCY, each node's `currency` the same), parent first (WarRules.buy_research),
## into save.unit_research. Everything fits the sheet's research
## box at the home zoom (DepotSheet.TREE_ZOOM). Positions, titles and copy are here; what a unit node
## does and costs is WarRules'.

## The departments: one per unit type the depot deals in (Depot.IN_SERVICE).
const DEPTS := [
	{id = "dept_field_associate", parent = "", at = Vector2(-1.340, 0.239), icon = "person", dept = true,
		unit = "field_associate", title = "FIELD ASSOCIATE",
		body = "The backbone of every hostile acquisition.\nField associate research, paid in coins."},
	{id = "dept_restructuring_charge", parent = "", at = Vector2(-0.670, 0.239), icon = "charge", dept = true,
		unit = "restructuring_charge", title = "RESTRUCTURING CHARGE",
		body = "Single use. Highly effective. Fully deductible.\nRestructuring charge research, paid in Findings."},
	{id = "dept_senior_asset", parent = "", at = Vector2(0.000, 0.239), icon = "armchair", dept = true,
		unit = "senior_asset", title = "SENIOR ASSET",
		body = "Expensive to keep, impossible to dismiss.\nSenior asset research, paid in coins."},
	{id = "dept_pult_crew", parent = "", at = Vector2(0.670, 0.239), icon = "catapult", dept = true,
		unit = "pult_crew", title = "CABBAGE-PULT CREW",
		body = "Produce, delivered at speed.\nCabbage-pult crew research, paid in Findings."},
	{id = "dept_courier", parent = "", at = Vector2(1.340, 0.239), icon = "express", dept = true,
		unit = "courier", title = "EXPRESS COURIER",
		body = "Always on time. Never signed for.\nExpress courier research, paid in Findings."},
]
## The GENERAL programme above the hub: a department of its own and four chains paid in Findings and
## kept in save.tree_bought, where WarRules reads them (fight time, training time, army cap, retreat
## share; they came over from the projector, ids unchanged). Paid in coins until 2026-12-19 (the user:
## the general section stays Findings; tools/pace.py ch3 bal: twice these prices put the chapter 6 min
## and the pult crews' card 16 min later). Shown with the war
## card (WAR_CARD); each chain's second step waits on the tactics form and its third on the pult crews'
## (`lock`), so a full archive at the war card buys only the first three, each later step about a
## minute or two of Findings income; EXIT INTERVIEWS waits on the withdrawal
## protocol (the RETREAT card), FIELD HEADCOUNT on the EXPAND THE FIELD WORKFORCE form (bigger_armies). Chapter 4's CIVIL UNREST card (`card`) adds two cap steps, a training
## step and the DRILL chain (every unit type's damage, WarRules.DRILL_STEP) off the fight-time chain;
## its later steps wait for the rebel camps' UNREST LEVEL (WarRules.UNREST_LEVEL).
const GENERAL := [
	{id = "dept_general", parent = "", at = Vector2(0.000, -0.289), icon = "chair", dept = true, unit = "", title = "GENERAL",
		body = "Fight time, training, headcount and retreats, paid in Findings."},
	{id = "war_time_1", parent = "dept_general", at = Vector2(-0.365, -0.512), icon = "clock", currency = "findings", price = 9000,
		title = "EXTENDED MANDATE",
		body = "The war has been granted an extension.\nEvery fight lasts 60 s, not 40 s."},
	{id = "war_time_2", lock = "tactics", parent = "war_time_1", at = Vector2(-0.662, -0.365), icon = "clock", currency = "findings", price = 25000,
		title = "OVERTIME AUTHORISED",
		body = "Overtime is unpaid. It is also compulsory.\nEvery fight lasts 90 s, not 60 s."},
	{id = "war_time_3", lock = "unit_pult", parent = "war_time_2", at = Vector2(-0.959, -0.512), icon = "clock", currency = "findings", price = 50000,
		title = "OPEN-ENDED ENGAGEMENT",
		body = "No end date was ever agreed. This was deliberate.\nEvery fight lasts 105 s, not 90 s."},
	{id = "war_training_1", parent = "dept_general", at = Vector2(-0.365, -0.212), icon = "hand", currency = "findings", price = 6000,
		title = "INDUCTION BOOKLET",
		body = "Forty pages. Nobody reads past the first.\nTraining at the personnel depot takes 25% less time."},
	{id = "war_training_2", lock = "tactics", parent = "war_training_1", at = Vector2(-0.662, -0.062), icon = "hand", currency = "findings", price = 20000,
		title = "ON-THE-JOB TRAINING",
		body = "The job is the training. The training is the job.\nTraining takes another 25% less time."},
	{id = "war_training_3", lock = "unit_pult", parent = "war_training_2", at = Vector2(-0.959, -0.212), icon = "hand", currency = "findings", price = 40000,
		title = "ACCELERATED ONBOARDING",
		body = "Hired on Monday, deployed on Monday.\nTraining takes another 25% less time."},
	{id = "war_cap_1", lock = "bigger_armies", parent = "dept_general", at = Vector2(0.365, -0.512), icon = "chair", currency = "findings", price = 60000, also = {stock = 25000},
		title = "FIELD HEADCOUNT",
		body = "The field has been found to hold more staff.\nYour staff limit rises by 2."},
	{id = "war_cap_2", lock = "tactics", parent = "war_cap_1", at = Vector2(0.662, -0.365), icon = "chair", currency = "findings", price = 120000, also = {stock = 35000},
		title = "REGIONAL DIVISION",
		body = "A division needs a regional manager. You.\nYour staff limit rises by 2 more."},
	{id = "war_cap_3", lock = "unit_pult", parent = "war_cap_2", at = Vector2(0.959, -0.512), icon = "chair", currency = "findings", price = 150000,
		title = "STANDING WORKFORCE",
		body = "They are never sent home. There is no home.\nYour staff limit rises by 2 more."},
	{id = "war_retreat_1", parent = "dept_general", at = Vector2(0.365, -0.212), icon = "belt", currency = "findings", price = 25000,
		lock = "retreat", title = "EXIT INTERVIEWS",
		body = "Leaving is a process. The process saves lives.\nA retreat brings 40% of the placed staff home,\nnot 30%."},
	{id = "war_retreat_2", parent = "war_retreat_1", at = Vector2(0.662, -0.062), icon = "belt", currency = "findings", price = 30000,
		title = "MARKED FIRE EXITS",
		body = "The exits are signposted. In green, naturally.\nA retreat brings 50% of the placed staff home,\nnot 40%."},
	{id = "war_retreat_3", parent = "war_retreat_2", at = Vector2(0.959, -0.212), icon = "belt", currency = "findings", price = 40000,
		title = "ORDERLY WITHDRAWAL",
		body = "Single file. No running. Mind the cannon.\nA retreat brings 60% of the placed staff home,\nnot 50%."},
	{id = "war_retreat_4", parent = "war_retreat_3", at = Vector2(1.256, -0.062), icon = "belt", currency = "findings", price = 50000,
		title = "STAFF SHUTTLE",
		body = "Departs every few seconds, under fire.\nA retreat brings 70% of the placed staff home,\nnot 60%."},
	{id = "war_retreat_5", parent = "war_retreat_4", at = Vector2(1.553, -0.212), icon = "belt", currency = "findings", price = 60000,
		title = "NOBODY LEFT BEHIND",
		body = "Staff are assets. Assets are recovered.\nA retreat brings 80% of the placed staff home,\nnot 70%."},
	# Chapter 4, with the CIVIL UNREST card (`card`: hidden and not for sale until it is stamped).
	# ponytail: prices provisional, not paced yet (Findings: the old coin prices / ~300, chapter 4's $ : ¶ income).
	{id = "war_cap_4", parent = "war_cap_3", at = Vector2(1.256, -0.365), icon = "chair", currency = "findings", price = 800000,
		card = "civil_unrest", title = "HIRING FREEZE",
		body = "The freeze applies to salaries, not to staff.\nYour staff limit rises by 2 more."},
	{id = "war_cap_5", parent = "war_cap_4", at = Vector2(1.553, -0.512), icon = "chair", currency = "findings", price = 2500000,
		card = "civil_unrest", title = "MANDATORY VOLUNTEERS",
		body = "Everyone volunteered. The form was pre-filled.\nYour staff limit rises by 2 more."},
	{id = "war_training_4", parent = "war_training_3", at = Vector2(-1.256, -0.062), icon = "hand", currency = "findings", price = 600000,
		card = "civil_unrest", title = "WEEKEND SEMINAR",
		body = "Attendance is optional. Absence is noted.\nTraining takes another 25% less time."},
	{id = "war_drill_1", parent = "war_time_3", at = Vector2(-1.256, -0.365), icon = "crate", currency = "findings", price = 500000,
		card = "civil_unrest", title = "MORNING DRILL",
		body = "Calisthenics at six. Coffee at never.\nAll staff hit 15% harder."},
	{id = "war_drill_2", parent = "war_drill_1", at = Vector2(-1.553, -0.512), icon = "crate", currency = "findings", price = 1300000,
		card = "civil_unrest", title = "LIVE-FIRE APPRAISAL",
		body = "The appraisal is annual. The rounds are live.\nAll staff hit another 15% harder."},
	{id = "war_drill_3", parent = "war_drill_2", at = Vector2(-1.850, -0.365), icon = "crate", currency = "findings", price = 3000000,
		card = "civil_unrest", title = "ZERO TOLERANCE",
		body = "Tolerance was reviewed and found to be zero.\nAll staff hit another 15% harder."},
	# BanditCamp.RESURVEY_NODE: the unrest clock's RESURVEY button (a new camp of the same level, the
	# clock started over, for a minute of coins each time).
	{id = "war_resurvey", parent = "war_retreat_5", at = Vector2(1.85, -0.062), icon = "lens", currency = "findings", price = 1000000,
		card = "civil_unrest", title = "REVISED SITE SURVEY",
		body = "The camp was surveyed again. It had moved.\nSwap a rebel camp for a new one of the same level, for a minute of coins: a RESURVEY button on the camp clock."},
]
## Every unit's research: a chain of five (nine with CIVIL UNREST) down its department's slot, zigzagging left and right a
## row apart (same-side nodes two rows apart, so no title meets the node above it); the root hangs
## off the department.
const ALL := [
	{id = "fa_hp_0", parent = "dept_field_associate", at = Vector2(-1.477, 0.538), icon = "hand", currency = "coins",
		title = "CARDBOARD VEST",
		body = "Corrugated. Double-walled.\nField associates take 14% more damage before they fall. Hire price +200 cabbages."},
	{id = "fa_hp_1", parent = "fa_hp_0", at = Vector2(-1.203, 0.688), icon = "hand", currency = "coins",
		title = "BODY ARMOUR",
		body = "Cardboard, laminated. Still issued.\nField associates take another 14% more damage before they fall. Hire price +200 cabbages."},
	{id = "fa_speed_1", parent = "fa_hp_1", at = Vector2(-1.477, 0.838), icon = "clock", currency = "coins",
		title = "TIME AND MOTION",
		body = "Every step has been measured. Some were cut.\nField associates walk 25% faster. Hire price +200 cabbages."},
	{id = "fa_damage_1", parent = "fa_speed_1", at = Vector2(-1.203, 0.988), icon = "crate", currency = "coins",
		title = "HEAVIER CLIPBOARDS",
		body = "The clipboard is now a weapon. It always was.\nField associates hit 30% harder. Hire price +200 cabbages."},
	{id = "fa_hp_2", parent = "fa_damage_1", at = Vector2(-1.477, 1.138), icon = "hand", currency = "coins",
		title = "HAZARD BRIEFING",
		body = "The hazards were briefed. The briefing was mandatory.\nField associates take another 16% more damage before they fall. Hire price +200 cabbages."},
	{id = "rc_hp_0", parent = "dept_restructuring_charge", at = Vector2(-0.807, 0.538), icon = "hand", currency = "findings",
		title = "BUBBLE WRAP",
		body = "Fragile. Handle as such.\nRestructuring charges take 22% more damage before they fall. Hire price +100 cabbages."},
	{id = "rc_wall_0", parent = "rc_hp_0", at = Vector2(-0.533, 0.688), icon = "pilcrow", currency = "findings",
		title = "SITE SURVEY",
		body = "The fences were measured. Then they were judged.\nRestructuring charges do 22% more damage to fences. Hire price +100 cabbages."},
	{id = "rc_hp_1", parent = "rc_wall_0", at = Vector2(-0.807, 0.838), icon = "hand", currency = "findings",
		title = "PADDED CASING",
		body = "Survives the commute. Usually.\nRestructuring charges take another 22% more damage before they fall. Hire price +100 cabbages."},
	{id = "rc_wall_1", parent = "rc_hp_1", at = Vector2(-0.533, 0.988), icon = "pilcrow", currency = "findings",
		title = "STRUCTURAL ASSESSMENT",
		body = "Every fence has a weak point. It has been found.\nRestructuring charges do another 22% more damage to fences. With SITE SURVEY too, one charge breaks a security-grade fence. Hire price +100 cabbages."},
	{id = "rc_splash_1", parent = "rc_wall_1", at = Vector2(-0.807, 1.138), icon = "megaphone", currency = "findings",
		title = "WIDER REMIT",
		body = "The restructuring now covers the adjoining departments.\nRestructuring charges blast 30% wider. Hire price +100 cabbages."},
	{id = "sa_hp_0", parent = "dept_senior_asset", at = Vector2(-0.137, 0.538), icon = "hand", currency = "coins",
		title = "EXECUTIVE LUNCH",
		body = "Three courses. Billed to the war.\nSenior assets take 14% more damage before they fall. Hire price +1K cabbages."},
	{id = "sa_hp_1", parent = "sa_hp_0", at = Vector2(0.137, 0.688), icon = "hand", currency = "coins",
		title = "EXECUTIVE PADDING",
		body = "Upholstered at company expense.\nSenior assets take another 14% more damage before they fall. Hire price +1K cabbages."},
	{id = "sa_speed_1", parent = "sa_hp_1", at = Vector2(-0.137, 0.838), icon = "clock", currency = "coins",
		title = "COMPANY CAR",
		body = "Parked in the space nearest the door.\nSenior assets walk 25% faster. Hire price +1K cabbages."},
	{id = "sa_damage_1", parent = "sa_speed_1", at = Vector2(0.137, 0.988), icon = "crate", currency = "coins",
		title = "FIRM HANDSHAKE",
		body = "Held slightly too long. On purpose.\nSenior assets hit 30% harder. Hire price +1K cabbages."},
	{id = "sa_hp_2", parent = "sa_damage_1", at = Vector2(-0.137, 1.138), icon = "hand", currency = "coins",
		title = "GOLDEN PARACHUTE",
		body = "Removal now costs more than retention.\nSenior assets take another 30% more damage before they fall. Hire price +1K cabbages."},
	{id = "pc_damage_0", parent = "dept_pult_crew", at = Vector2(0.533, 0.538), icon = "crate", currency = "findings",
		title = "FIRMER HEADS",
		body = "Picked a week early. On purpose.\nCabbage-pult crews hit 14% harder. Hire price +1K cabbages."},
	{id = "pc_damage_1", parent = "pc_damage_0", at = Vector2(0.807, 0.688), icon = "crate", currency = "findings",
		title = "HEAVIER HEADS",
		body = "Selected for density, not flavour.\nCabbage-pult crews hit another 14% harder. Hire price +1K cabbages."},
	{id = "pc_range_1", parent = "pc_damage_1", at = Vector2(0.533, 0.838), icon = "lens", currency = "findings",
		title = "LONGER ARM",
		body = "The arm was extended. The budget was not.\nCabbage-pult crews throw 25% further. Hire price +1K cabbages."},
	{id = "pc_splash_1", parent = "pc_range_1", at = Vector2(0.807, 0.988), icon = "megaphone", currency = "findings",
		title = "LOOSER LEAVES",
		body = "The leaves come off on impact. That is the point.\nCabbage-pult crews splash 30% wider. Hire price +1K cabbages."},
	{id = "pc_damage_2", parent = "pc_splash_1", at = Vector2(0.533, 1.138), icon = "crate", currency = "findings",
		title = "DENSER CABBAGE",
		body = "Grown under pressure. Like everyone here.\nCabbage-pult crews hit another 30% harder. Hire price +1K cabbages."},
	{id = "cr_speed_0", parent = "dept_courier", at = Vector2(1.203, 0.538), icon = "clock", currency = "findings",
		title = "OILED CHAIN",
		body = "Lubricated quarterly. Now monthly.\nExpress couriers ride 12% faster. Hire price +300 cabbages."},
	{id = "cr_speed_1", parent = "cr_speed_0", at = Vector2(1.477, 0.688), icon = "clock", currency = "findings",
		title = "GEARED HUB",
		body = "Three speeds. All of them fast.\nExpress couriers ride another 12% faster. Hire price +300 cabbages."},
	{id = "cr_hp_0", parent = "cr_speed_1", at = Vector2(1.203, 0.838), icon = "hand", currency = "findings",
		title = "REFLECTIVE VEST",
		body = "Seen from a distance. Avoided at the same distance.\nExpress couriers take 14% more damage before they fall. Hire price +300 cabbages."},
	{id = "cr_hp_1", parent = "cr_hp_0", at = Vector2(1.477, 0.988), icon = "hand", currency = "findings",
		title = "HELMET POLICY",
		body = "Mandatory since the incident.\nExpress couriers take another 14% more damage before they fall. Hire price +300 cabbages."},
	{id = "cr_damage_1", parent = "cr_hp_1", at = Vector2(1.203, 1.138), icon = "crate", currency = "findings",
		title = "PRIORITY POST",
		body = "Delivered with force. Signed for by no one.\nExpress couriers hit 30% harder. Hire price +300 cabbages."},
	# Chapter 4 (WarRules.RESEARCH `card`: civil_unrest): four more steps down every chain, the same
	# zigzag. They only show with that card, and the sheet then zooms out to fit them (DepotSheet.UNREST_ZOOM).
	{id = "fa_hp_3", parent = "fa_hp_2", at = Vector2(-1.203, 1.288), icon = "hand", currency = "coins",
		title = "RIOT CLIPBOARD",
		body = "Doubles as a shield. Triples as a form.\nField associates take another 15% more damage before they fall."},
	{id = "fa_damage_2", parent = "fa_hp_3", at = Vector2(-1.477, 1.438), icon = "crate", currency = "coins",
		title = "LOADED STAPLER",
		body = "Safety off. Paper optional.\nField associates hit another 15% harder."},
	{id = "fa_hp_4", parent = "fa_damage_2", at = Vector2(-1.203, 1.588), icon = "hand", currency = "coins",
		title = "HI-VIS TABARD",
		body = "Visible from orbit. Targeted from slightly closer.\nField associates take another 15% more damage before they fall."},
	{id = "fa_damage_3", parent = "fa_hp_4", at = Vector2(-1.477, 1.738), icon = "crate", currency = "coins",
		title = "FINAL WARNING",
		body = "There were no earlier warnings.\nField associates hit another 15% harder."},
	{id = "rc_hp_2", parent = "rc_splash_1", at = Vector2(-0.533, 1.288), icon = "hand", currency = "findings",
		title = "TAMPER-PROOF SEAL",
		body = "Not to be opened before the meeting.\nRestructuring charges take another 15% more damage before they fall."},
	{id = "rc_wall_2", parent = "rc_hp_2", at = Vector2(-0.807, 1.438), icon = "pilcrow", currency = "findings",
		title = "PLANNING REFUSAL",
		body = "The fence was never approved. It has now been withdrawn.\nRestructuring charges do another 15% more damage to fences."},
	{id = "rc_hp_3", parent = "rc_wall_2", at = Vector2(-0.533, 1.588), icon = "hand", currency = "findings",
		title = "STEEL BRIEFCASE",
		body = "Locked and regrettably full.\nRestructuring charges take another 15% more damage before they fall."},
	{id = "rc_splash_2", parent = "rc_hp_3", at = Vector2(-0.807, 1.738), icon = "megaphone", currency = "findings",
		title = "GROUP-WIDE REVIEW",
		body = "No department was spared. None was consulted.\nRestructuring charges blast another 15% wider."},
	{id = "sa_hp_3", parent = "sa_hp_2", at = Vector2(0.137, 1.288), icon = "hand", currency = "coins",
		title = "SECOND LUNCH",
		body = "Lunch has been extended into the afternoon.\nSenior assets take another 15% more damage before they fall."},
	{id = "sa_damage_2", parent = "sa_hp_3", at = Vector2(-0.137, 1.438), icon = "crate", currency = "coins",
		title = "PERFORMANCE REVIEW",
		body = "Conducted in person. Conducted with force.\nSenior assets hit another 15% harder."},
	{id = "sa_hp_4", parent = "sa_damage_2", at = Vector2(0.137, 1.588), icon = "hand", currency = "coins",
		title = "TENURE",
		body = "Cannot be removed. This has been tested.\nSenior assets take another 15% more damage before they fall."},
	{id = "sa_damage_3", parent = "sa_hp_4", at = Vector2(-0.137, 1.738), icon = "crate", currency = "coins",
		title = "BOARDROOM MANNER",
		body = "Every handshake now ends a career.\nSenior assets hit another 15% harder."},
	{id = "pc_damage_3", parent = "pc_damage_2", at = Vector2(0.807, 1.288), icon = "crate", currency = "findings",
		title = "WINTER CABBAGE",
		body = "Harvested frozen. Delivered frozen.\nCabbage-pult crews hit another 15% harder."},
	{id = "pc_range_2", parent = "pc_damage_3", at = Vector2(0.533, 1.438), icon = "lens", currency = "findings",
		title = "LONG-HAUL CONTRACT",
		body = "Delivery now covers the outer districts.\nCabbage-pult crews throw another 15% further."},
	{id = "pc_damage_4", parent = "pc_range_2", at = Vector2(0.807, 1.588), icon = "crate", currency = "findings",
		title = "GRADE A HEADS",
		body = "Inspected and certified, then launched.\nCabbage-pult crews hit another 15% harder."},
	{id = "pc_splash_2", parent = "pc_damage_4", at = Vector2(0.533, 1.738), icon = "megaphone", currency = "findings",
		title = "PRE-SHREDDED",
		body = "Shredded at source for even distribution.\nCabbage-pult crews splash another 15% wider."},
	{id = "cr_hp_2", parent = "cr_damage_1", at = Vector2(1.477, 1.288), icon = "hand", currency = "findings",
		title = "PADDED SATCHEL",
		body = "The bag is padded. The courier wears the bag.\nExpress couriers take another 15% more damage before they fall."},
	{id = "cr_damage_2", parent = "cr_hp_2", at = Vector2(1.203, 1.438), icon = "crate", currency = "findings",
		title = "RECORDED DELIVERY",
		body = "Signature required. Signature taken.\nExpress couriers hit another 15% harder."},
	{id = "cr_hp_3", parent = "cr_damage_2", at = Vector2(1.477, 1.588), icon = "hand", currency = "findings",
		title = "FULL-FACE HELMET",
		body = "The incident will not be repeated. Or discussed.\nExpress couriers take another 15% more damage before they fall."},
	{id = "cr_damage_3", parent = "cr_hp_3", at = Vector2(1.203, 1.738), icon = "crate", currency = "findings",
		title = "SAME-DAY FORCE",
		body = "Delivered before it was ordered.\nExpress couriers hit another 15% harder."},
]
const THEMES := []
## Everything the tree draws (UpgradeTree reads `rules.NODES`).
const NODES := GENERAL + DEPTS + ALL
## The card that opens the depot, and with it the GENERAL programme.
const WAR_CARD := "war_mode"
## Chapter 4's card that opens the `card` nodes (and the bandit camps).
const UNREST_CARD := "civil_unrest"


static func node_data(id: String) -> Dictionary:
	if _by_id.is_empty():
		for node: Dictionary in NODES:
			_by_id[node.id] = node
	return _by_id.get(id, {})


## NODES by id, built on the first lookup (a tree redraw looks nodes up thousands of times).
static var _by_id := {}


## Whether node `id` is the GENERAL department or one of its chains (paid in Findings, in tree_bought).
static func is_general(id: String) -> bool:
	return id == "dept_general" or id.begins_with("war_")


## The desk card node `id` waits for before it even shows (its `card`: chapter 4's CIVIL UNREST), or "".
static func card_of(id: String) -> String:
	return node_data(id).get("card", WarRules.research_node(id).get("card", ""))


## Shown once the war card is stamped (GENERAL) or its unit type is hired, and its `card` if it has one.
static func is_shown(id: String, save: SaveGame) -> bool:
	if node_data(id).is_empty():
		return false
	var card := card_of(id)
	if card != "" and not save.stamped.has(card):
		return false
	if is_general(id):
		return save.stamped.has(WAR_CARD)
	var unit := unit_of(id)
	return unit != "" and WarRules.unit_unlocked(save, unit)


## The unit type node `id` (a department or a research node) belongs to ("": none, or GENERAL).
static func unit_of(id: String) -> String:
	if is_dept(id):
		return node_data(id).unit
	return WarRules.research_node(id).get("unit", "") if not node_data(id).is_empty() else ""


## The department of `unit`'s branch.
static func dept_of(unit: String) -> String:
	return "dept_" + unit


## Reachable: shown, and its parent open (its department, or bought).
static func is_reachable(id: String, save: SaveGame) -> bool:
	var node := node_data(id)
	return is_shown(id, save) and (node.parent == "" or is_open(node.parent, save))


## Its children may show: a shown department, or a bought node.
static func is_open(id: String, save: SaveGame) -> bool:
	return is_shown(id, save) if is_dept(id) else is_bought(id, save)


static func is_dept(id: String) -> bool:
	return node_data(id).get("dept", false)


## The card node `id` still waits for although reachable (its `lock`: a chain's later steps the war
## line's forms, EXIT INTERVIEWS the RETREAT card), or "".
static func locked_by(id: String, save: SaveGame) -> String:
	var lock: String = node_data(id).get("lock", "")
	return lock if lock != "" and not save.stamped.has(lock) and not is_bought(id, save) else ""


## GENERAL nodes are kept in tree_bought (WarRules reads them there), unit research in unit_research.
static func is_bought(id: String, save: SaveGame) -> bool:
	return save.tree_bought.has(id) if is_general(id) else save.unit_research.has(id)


## A GENERAL node's `price` (in its `currency`: Findings), unit research's in its unit's currency (WarRules).
static func price_of(id: String, _save: SaveGame) -> int:
	if is_general(id):
		return int(node_data(id).get("price", 0))
	return int(WarRules.research_node(id).get("price", 0))


## The UNREST LEVEL node `id` waits for (WarRules.UNREST_LEVEL: chapter 4's later CIVIL UNREST steps), or 0.
static func unrest_of(id: String) -> int:
	return int(WarRules.UNREST_LEVEL.get(id, 0))


static func can_hold(id: String, save: SaveGame) -> bool:
	return not is_dept(id) and is_reachable(id, save) and not is_bought(id, save) and locked_by(id, save) == "" \
			and WarRules.unrest_reached(save, unrest_of(id))


static func can_buy(id: String, save: SaveGame) -> bool:
	if is_dept(id) or node_data(id).is_empty():
		return false
	if is_general(id):
		return can_hold(id, save) and UpgradeTree.can_pay(node_data(id), price_of(id, save), save)
	return WarRules.can_buy_research(save, id)


static func buy(id: String, save: SaveGame) -> bool:
	if not can_buy(id, save):
		return false
	if not is_general(id):
		return WarRules.buy_research(save, id)
	UpgradeTree.pay(node_data(id), price_of(id, save), save)
	save.tree_bought.append(id)
	return true


## What node `id` waits for, as [heading, name] (or a form lock) for its popup, or [] if nothing.
static func requirement(id: String, save: SaveGame) -> Array:
	var node := node_data(id)
	if not is_bought(id, save) and node.parent != "" and not is_dept(node.parent) and not is_bought(node.parent, save):
		return ["REQUIRES:", node_data(node.parent).title]
	var lock := locked_by(id, save)
	if lock != "":
		return UpgradeTree.form_lock(lock, save)
	if not is_bought(id, save) and not WarRules.unrest_reached(save, unrest_of(id)):
		return ["REQUIRES:", TranslationServer.translate(BanditCamp.LEVEL_TEXT) % unrest_of(id)]
	return []


## The save list of this tree's nodes seen reachable (UpgradeTree.unseen marks the rest NEW).
const SEEN := &"depot_tree_seen"


static func themes_shown(_save: SaveGame) -> Array[bool]:
	return []


## Besides zoom and size, what changes the drawing: cards, nodes bought, what the Findings and coins
## cover.
static func drawn_key(save: SaveGame) -> Array:
	var covered := 0
	for node: Dictionary in NODES:
		if not is_dept(node.id):
			covered += int(UpgradeTree.can_pay(node, price_of(node.id, save), save))
	return [save.stamped.size(), save.unit_research.size(), save.tree_bought.size(), covered]
