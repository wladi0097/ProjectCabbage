class_name SurveyTree
extends Control
## THE SURVEY's upgrade tree, on the SURVEY sheet in the telescope view (survey_sheet.tscn; the tree
## takes the sheet's left two thirds, the drone panel (DroneSpec: a fact sheet, then the DRONE
## SPECIFICATION) always stands in the right third): the shared UpgradeTree with these
## rules (research/chapter4-survey.md section 7). Every repeatable survey upgrade is a chain of steps
## (`fleet_1`..`fleet_4`); the save keeps each chain's level (save.survey_tree, "fleet": 2), which is
## what the survey reads (level). Each branch shows once its paper card (`card`) is stamped, and each
## step also waits for its count (SurveyGate: `planets`, `systems` or `galaxies`, in the unit of the
## stage it is met at), never for the minutes played. Prices and steps are tools/survey_sim.py's TREE;
## each count is the tape place of its step's minute there (place_at), in that stage's unit. Positions: every chain is a
## straight ray out from its heading, steep enough that each title clears the next node, and no line
## runs under another node or label (survey_tree_test's layout tests). Round the hub, clockwise from the
## top: EMPLOYEE OF THE MONTH and RAISE THE CAP I–II (paid in commendations) straight up, ACQUISITIONS
## up-right, THE HEAD OFFICE right (NOTICE up-right, OPEN DOOR POLICY right), SUPPLY LINE straight down (ALLOTMENT YIELD, paid in cabbages), HUMAN RESOURCES
## down-left (SUGGESTION BOX, HAZARD with CROSS-FUNCTIONAL off it, COMMENDATION, RETENTION), DISPATCH
## left (TRANSIT) and FLEET up-left, mirroring ACQUISITIONS. The sheet
## opens at the largest zoom at which every node on show fits its share of the sheet between the
## heading (form tag, balance) and the hint, centred on them
## (UpgradeTree.fit), so the view zooms out as the cards land; refit when it resizes or a card shows
## more. The sheet's Paper reaches 34 px past its bottom edge, under
## the tab row (the telescope view stops the sheet 34 px short for it), so sheet and tab read as one. Zooming, not packing the positions closer, keeps the titles clear of each other.
## Beside the tree, under the DRONE SPECIFICATION panel: A MINUTE'S SILENCE (opened by its card), a
## repeatable button paid in Findings that grants commendations and silences the music for a minute.

const REPLICATION_CARD := "replication_clause"
## HUMAN RESOURCES and RAISE THE CAP open with DRONE SPECIFICATION (FILE THE INCIDENTS, which opened them, is retired).
const HR_CARD := "drone_spec"
const AGILE_CARD := "agile"
const ALLOTMENTS_CARD := "allotments"
const STALK_CARD := "station_stalk"
const SILENCE_CARD := "minute_silence"
## OVERFLOW's card opens DISPATCH's RESERVE steps.
const ORDERS_CARD := "standing_orders"
## A MINUTE'S SILENCE (tools/survey_sim.py SILENCE): the first costs ¶4M, each one after ×1.25, never
## over ¶8M; each grants 1,000 commendations and silences the music for 60 s of play.
const SILENCE_PRICE := 4000000
const SILENCE_GROWTH := 1.25
const SILENCE_MOST := 8000000
const SILENCE_COMMENDATIONS := 1000
const SILENCE_SECONDS := 60
## Px kept clear under the sheet's heading (form tag, balance) and over the tree's own hint at the
## bottom: the view fits the nodes between them.
const HEADER_AIR := 6.0
const HINT_ROOM := 28.0
## The tree's share of the sheet's width (the Side column takes the right third).
const SIDE_SHARE := 0.667
## What one step of a chain multiplies its effect by (FLEET: build, ONBOARD: conversion, TRANSIT:
## flight speed, ALLOT: ORBITAL
## ALLOTMENTS' rate per converted body, COMMEND: commendations per speck, HAZARD: clash strength,
## RETENTION: the walkout drift k, NOTICE: the Head Office's charge).
const STEP := {fleet = 1.25, onboard = 1.25, transit = 1.5, allot = 1.6,
		commend = 1.25, hazard = 1.25, retention = 0.8, notice = 0.8}

## Prices (user 2026-12-20): a drain, never money (the manual intern sends cost money from the second
## stage on). FLEET, NOTICE and the allotments take cabbages; ONBOARD, TRANSIT, RESERVE, HAZARD,
## COMMEND, CROSSFUNC and RETENTION Findings (TRANSIT cabbages too). Each step doubles, so a full
## store or archive covers two or three in a row.
const NODES := [
	{id = "employee_month", parent = "", at = Vector2(0.0, -0.4), icon = "chair", price = 1, currency = "findings",
		card = REPLICATION_CARD, planets = 4, title = "EMPLOYEE OF THE MONTH",
		body = "Recognised for showing up. Once.\nDrone 1 wears a name tag and leaves a brighter trail."},
	# FLEET (up-left): build ×1.25 a step.
	{id = "fleet_1", parent = "", at = Vector2(-0.7, -0.68), icon = "puck", price = 60000, currency = "stock",
		card = REPLICATION_CARD, planets = 7, title = "FLEET EXPANSION I",
		body = "The clause has been read aloud at every site.\nEvery body we own builds 25% more drones."},
	{id = "fleet_2", parent = "fleet_1", at = Vector2(-0.81, -1.0), icon = "puck", price = 120000, currency = "stock",
		card = REPLICATION_CARD, planets = 12, title = "FLEET EXPANSION II",
		body = "Headcount targets were raised. The drones were not consulted.\nEvery body we own builds another 25% more drones."},
	{id = "fleet_3", parent = "fleet_2", at = Vector2(-0.92, -1.32), icon = "puck", price = 250000, currency = "stock",
		card = REPLICATION_CARD, systems = 18, title = "FLEET EXPANSION III",
		body = "Each site now runs a second line, and a second form for it.\nEvery body we own builds another 25% more drones."},
	{id = "fleet_4", parent = "fleet_3", at = Vector2(-1.03, -1.64), icon = "puck", price = 500000, currency = "stock",
		card = REPLICATION_CARD, systems = 9500, title = "FLEET EXPANSION IV",
		body = "Growth is no longer a goal. It is a reporting requirement.\nEvery body we own builds another 25% more drones."},
	# V (user 2026-12-06): back for the late GALAXY, where CENTRAL FILING needs the headcount.
	{id = "fleet_5", parent = "fleet_4", at = Vector2(-1.14, -1.96), icon = "puck", price = 1000000, currency = "stock",
		card = REPLICATION_CARD, systems = 12000, title = "FLEET EXPANSION V",
		body = "Headcount is now measured per square light-year.\nEvery body we own builds another 25% more drones."},
	# ACQUISITIONS (up-right): conversion ×1.25 a step.
	{id = "onboard_1", parent = "", at = Vector2(0.7, -0.68), icon = "hand", price = 250000, currency = "findings",
		card = REPLICATION_CARD, planets = 8, title = "HOSTILE ONBOARDING I",
		body = "Resistance is now met with a welcome pack.\nDrones convert grey bodies 25% faster."},
	{id = "onboard_2", parent = "onboard_1", at = Vector2(0.81, -1.0), icon = "hand", price = 500000, currency = "findings",
		card = REPLICATION_CARD, planets = 13, title = "HOSTILE ONBOARDING II",
		body = "The welcome pack is now mandatory.\nDrones convert grey bodies another 25% faster."},
	{id = "onboard_3", parent = "onboard_2", at = Vector2(0.92, -1.32), icon = "hand", price = 1000000, currency = "findings",
		card = REPLICATION_CARD, systems = 95, title = "HOSTILE ONBOARDING III",
		body = "Orientation is one session. Attendance is assumed.\nDrones convert grey bodies another 25% faster."},
	{id = "onboard_4", parent = "onboard_3", at = Vector2(1.03, -1.64), icon = "hand", price = 2000000, currency = "findings",
		card = REPLICATION_CARD, systems = 340000, title = "HOSTILE ONBOARDING IV",
		body = "Objections are logged, filed and lost, in that order.\nDrones convert grey bodies another 25% faster."},
	{id = "onboard_5", parent = "onboard_4", at = Vector2(1.14, -1.96), icon = "hand", price = 4000000, currency = "findings",
		card = REPLICATION_CARD, systems = 30000000, title = "HOSTILE ONBOARDING V",
		body = "Consent is implied by proximity.\nDrones convert grey bodies another 25% faster."},
	# DISPATCH (left): TRANSIT, flight speed ×1.5 a step. It opens
	# with the clause, not OVERFLOW: SYSTEM is played by hand, and faster drones help the hand.
	{id = "transit_1", parent = "", at = Vector2(-0.99, -0.36), icon = "belt", price = 200000, currency = "findings", also = {stock = 30000},
		card = REPLICATION_CARD, planets = 9, title = "EXPEDITED TRANSIT I",
		body = "Travel claims are now approved in advance.\nDrones fly 50% faster. Every trip takes a third less time."},
	{id = "transit_2", parent = "transit_1", at = Vector2(-1.22, -0.68), icon = "belt", price = 400000, currency = "findings", also = {stock = 60000},
		card = REPLICATION_CARD, systems = 2, title = "EXPEDITED TRANSIT II",
		body = "Rest stops have been reclassified as distractions.\nDrones fly another 50% faster. Every trip takes a third less time."},
	{id = "transit_3", parent = "transit_2", at = Vector2(-1.45, -1.0), icon = "belt", price = 800000, currency = "findings", also = {stock = 120000},
		card = REPLICATION_CARD, systems = 8, title = "EXPEDITED TRANSIT III",
		body = "Routes are planned by the shortest available form.\nDrones fly another 50% faster. Every trip takes a third less time."},
	{id = "transit_4", parent = "transit_3", at = Vector2(-1.68, -1.32), icon = "belt", price = 1600000, currency = "findings", also = {stock = 250000},
		card = REPLICATION_CARD, systems = 670000000, title = "EXPEDITED TRANSIT IV",
		body = "The speed of light is under review.\nDrones fly another 50% faster. Every trip takes a third less time."},
	# RESERVE (off EXPEDITED TRANSIT I, with OVERFLOW): a routed body keeps 80% of its cap at home, and
	# each step lowers it: 60, 45, 30, 20, 10% (Survey.RESERVE; user 2026-12-20, flipped from 25 -> 10 -> 0%).
	# Findings, then cabbages too, each about twice the last (a full store covers two or three in a row).
	{id = "reserve_1", parent = "transit_1", at = Vector2(-1.5, -0.02), icon = "belt", price = 400000, currency = "findings",
		card = ORDERS_CARD, systems = 1200, title = "LEAN STAFFING I",
		body = "A body with an overflow route keeps 60% of its cap at home, not 80%."},
	{id = "reserve_2", parent = "reserve_1", at = Vector2(-1.85, 0.24), icon = "belt", price = 800000, currency = "findings",
		card = ORDERS_CARD, systems = 340000, title = "LEAN STAFFING II",
		body = "A body with an overflow route keeps 45% of its cap at home, not 60%."},
	{id = "reserve_3", parent = "reserve_2", at = Vector2(-1.85, 0.56), icon = "belt", price = 1600000, currency = "findings", also = {stock = 200000},
		card = ORDERS_CARD, systems = 1500000000, title = "LEAN STAFFING III",
		body = "A body with an overflow route keeps 30% of its cap at home, not 45%."},
	{id = "reserve_4", parent = "reserve_3", at = Vector2(-1.85, 0.88), icon = "belt", price = 3200000, currency = "findings", also = {stock = 400000},
		card = ORDERS_CARD, galaxies = 300000000, title = "LEAN STAFFING IV",
		body = "A body with an overflow route keeps 20% of its cap at home, not 30%."},
	{id = "reserve_5", parent = "reserve_4", at = Vector2(-1.85, 1.2), icon = "belt", price = 6400000, currency = "findings", also = {stock = 800000},
		card = ORDERS_CARD, galaxies = 30000000000, title = "LEAN STAFFING V",
		body = "A body with an overflow route keeps 10% of its cap at home, not 20%."},
	# RAISE THE CAP I–II: straight up above EMPLOYEE OF THE MONTH, paid in commendations (cap 8 → 12 → 16).
	{id = "raise_cap_1", parent = "employee_month", at = Vector2(0.0, -0.72), icon = "desk", price = 1000,
		currency = "commendations", card = HR_CARD, galaxies = 330000000000, title = "RAISE THE CAP I",
		body = "Exemplary conduct has been converted into headroom.\nThe drone specification takes 12 BOOST points, not 8."},
	{id = "raise_cap_2", parent = "raise_cap_1", at = Vector2(0.0, -1.04), icon = "desk", price = 1500,
		currency = "commendations", card = HR_CARD, galaxies = 740000000000, title = "RAISE THE CAP II",
		body = "The ceiling has been moved. Nobody saw who moved it.\nThe drone specification takes 16 BOOST points, not 12."},
	# HUMAN RESOURCES (down-left): COMMENDATION, HAZARD. Their second steps and FULL CREDIT opened on
	# UNIVERSE, where battles no longer happen (user 2026-12-06): cut. A save that bought them keeps their effect.
	{id = "commend_1", parent = "", at = Vector2(-0.84, 1.06), icon = "lens", price = 900000, currency = "findings",
		card = HR_CARD, systems = 4000, title = "COMMENDATION SCHEDULE I",
		body = "Won battles pay 25% more commendations."},
	{id = "hazard_1", parent = "", at = Vector2(-1.02, 0.7), icon = "megaphone", price = 800000, currency = "findings",
		card = HR_CARD, systems = 17000, title = "HAZARD PAY I",
		body = "Danger has been recognised as a line item.\nOur drones fight 25% harder."},
	# RETENTION ×2, CROSS-FUNCTIONAL (off HAZARD I).
	{id = "retention_1", parent = "", at = Vector2(-0.44, 0.94), icon = "chair", price = 600000, currency = "findings",
		card = HR_CARD, systems = 5300, title = "RETENTION SCHEME I",
		body = "Walkouts brew 20% slower."},
	{id = "retention_2", parent = "retention_1", at = Vector2(-0.44, 1.27), icon = "chair", price = 900000, currency = "findings",
		card = HR_CARD, systems = 53000000, title = "RETENTION SCHEME II",
		body = "Walkouts brew another 20% slower."},
	{id = "crossfunc", parent = "hazard_1", at = Vector2(-1.38, 0.34), icon = "belt", price = 3000000, currency = "findings",
		card = AGILE_CARD, systems = 1200000, title = "CROSS-FUNCTIONAL",
		body = "Each ASSERTIVENESS point adds 0.25 clash strength, not 0.15."},
	# SUGGESTION BOX (fun).
	{id = "suggestion_box", parent = "", at = Vector2(-1.0, 0.02), icon = "crate", price = 1, currency = "findings",
		card = HR_CARD, systems = 1200, title = "SUGGESTION BOX",
		body = "Every suggestion will be read, logged and filed.\nThe survey tape prints the drones' suggestions."},
	# SUPPLY LINE (straight down, toward the farm): ALLOTMENT YIELD, paid in cabbages,
	# ORBITAL ALLOTMENTS' rate per place ×1.6 a step (3 → 4.8 → 7.7 → 12.3%).
	{id = "allot_1", parent = "", at = Vector2(0.0, 0.78), icon = "sprout", price = 500000, currency = "stock",
		card = ALLOTMENTS_CARD, galaxies = 890000000000, title = "ALLOTMENT YIELD I",
		body = "The farm grows 1.6% more cabbages per converted body, not 1%."},
	{id = "allot_2", parent = "allot_1", at = Vector2(0.0, 1.11), icon = "sprout", price = 900000, currency = "stock",
		card = ALLOTMENTS_CARD, galaxies = 1450000000000, title = "ALLOTMENT YIELD II",
		body = "The farm grows 2.6% more cabbages per converted body, not 1.6%."},
	{id = "allot_3", parent = "allot_2", at = Vector2(0.0, 1.44), icon = "sprout", price = 1600000, currency = "stock",
		card = ALLOTMENTS_CARD, galaxies = 1750000000000, title = "ALLOTMENT YIELD III",
		body = "The farm grows 4.1% more cabbages per converted body, not 2.6%."},
	# THE HEAD OFFICE (right, four rays off its heading): SHORTER NOTICE PERIOD up-right,
	# charge ×0.8 a step (22 → 9.0 s).
	{id = "notice_1", parent = "", at = Vector2(0.99, -0.36), icon = "clock", price = 1500000, currency = "stock",
		card = STALK_CARD, systems = 2400000000, title = "SHORTER NOTICE PERIOD I",
		body = "The Head Office charges its directive in 17.6 s, not 22 s."},
	{id = "notice_2", parent = "notice_1", at = Vector2(1.22, -0.68), icon = "clock", price = 3000000, currency = "stock",
		card = STALK_CARD, galaxies = 30000000, title = "SHORTER NOTICE PERIOD II",
		body = "The Head Office charges its directive in 14.1 s, not 17.6 s."},
	{id = "notice_3", parent = "notice_2", at = Vector2(1.45, -1.0), icon = "clock", price = 4500000, currency = "stock",
		card = STALK_CARD, galaxies = 2000000000, title = "SHORTER NOTICE PERIOD III",
		body = "The Head Office charges its directive in 11.3 s, not 14.1 s."},
	# (NOTICE IV cut 2026-11-28: bought after 68 it saved under 0.2 min of UNIVERSE.)
	# OPEN DOOR POLICY (right, fun). COUNTERSIGNATURE I–II went with the countersignature wait (user
	# 2026-12-06): a save that bought them keeps a level nothing reads.
	{id = "open_door", parent = "", at = Vector2(1.17, -0.03), icon = "desk", price = 1, currency = "findings",
		card = STALK_CARD, systems = 4500000000, title = "OPEN DOOR POLICY",
		body = "When idle, the Head Office keeps its outer leaves a crack open, showing lit desks."},
]
## Each branch's heading: [title, spot, its first nodes, its category's description, no family colour
## (null: the tree's accent), the pill's glyph] (UpgradeTree.THEMES, theme_icon).
const THEMES := [
	["FLEET", Vector2(-0.42, -0.36), ["fleet_1"],
		"Staff are produced on site.\nEvery body we own builds more drones.", null, "fleet"],
	["ACQUISITIONS", Vector2(0.42, -0.36), ["onboard_1"],
		"Every body is a prospect.\nDrones convert grey bodies faster.", null, "stamp"],
	["DISPATCH", Vector2(-0.6, -0.04), ["transit_1"],
		"Movement is a line item.\nDrones fly faster.", null, "belt"],
	["HUMAN RESOURCES", Vector2(-0.62, 0.38), ["commend_1", "hazard_1", "retention_1", "suggestion_box"],
		"Every incident is minuted.\nWon battles pay more, drones fight harder, and fewer walk out.", null, "person"],
	["SUPPLY LINE", Vector2(0.0, 0.42), ["allot_1"],
		"Every converted acre is a company allotment.\nThe farm grows more cabbages for every body converted.", null, "sack"],
	["THE HEAD OFFICE", Vector2(0.55, 0.12), ["notice_1", "open_door"],
		"All departments report to the Head Office.\nIt charges sooner.", null, "office"],
]

@export var approve_sound: AudioStream
@export var denied_sound: AudioStream

@onready var _tree: UpgradeTree = $Tree
@onready var _sfx: AudioStreamPlayer = $Sfx
@onready var _spec: DroneSpec = $Side/Spec
@onready var _silence: Control = $Side/Silence
@onready var _observe: Button = %Observe
@onready var _staff: Label = %Staff
@onready var _balance: Label = %Balance

## Nodes on show when the view was last fitted (a card that shows more refits it).
var _fitted := -1
## The ON HAND cash: rolls while the sheet is watched.
var _coins := RollingNumber.new()


func _ready() -> void:
	_tree.rules = SurveyTree
	_tree.resized.connect(_refit.bind(0.0))
	_refit(0.0)
	_tree.bought.connect(_approved)
	_tree.denied.connect(_play.bind(denied_sound))
	_spec.point_bought.connect(_play.bind(approve_sound).unbind(1))
	_observe.pressed.connect(_on_observe)


func _process(_delta: float) -> void:
	var save: SaveGame = SaveManager.save
	if shown_ids(save).size() != _fitted:
		_refit(0.4)
	var tv := get_viewport() as SubViewport
	_coins.follow(save.coins, self, is_visible_in_tree() and (tv == null or tv.render_target_update_mode != SubViewport.UPDATE_DISABLED))
	_balance.text = balance_text(save, _coins.value())
	_silence.visible = save.stamped.has(SILENCE_CARD)
	if _silence.visible:
		var left := save.silence_until - save.play_seconds
		_observe.text = tr("SILENCE IN PROGRESS · %d S") % left if left > 0 \
				else tr("OBSERVE A MINUTE'S SILENCE · ¶%s") % Num.text(silence_price(save))
		_observe.disabled = not can_observe(save)
		_staff.text = dedication(save)
		_staff.visible = _staff.text != ""


## The hover slip for what the mouse is over on the sheet (the DRONE SPECIFICATION panel's previews).
func hover_tip() -> String:
	return _spec.hover_tip()


## The view's start: every node on show fits between the heading and the hint, centred (zoomed out as
## cards land), eased over `time` s.
func _refit(time: float) -> void:
	var ids := shown_ids(SaveManager.save)
	_fitted = ids.size()
	var view := _tree.fit(ids, 1.0, _balance.get_rect().end.y + HEADER_AIR, HINT_ROOM)
	_tree.home(view[0], time, view[1])


func _on_observe() -> void:
	var save: SaveGame = SaveManager.save
	var price := silence_price(save)
	if observe_silence(save):
		SaveManager.log_event("survey", "silence_%d" % save.silences, price, "findings")
		_play(approve_sound)


func _approved(id: String, paid: int) -> void:
	UpgradeTree.log_bought("survey", id, node_data(id), paid)  # The tree stamps it.


func _play(stream: AudioStream) -> void:
	if stream != null:
		_sfx.stream = stream
		_sfx.play()


## The share of the universe (%) at which the tape reaches `place`.
static func place_pct(place: float) -> float:
	return pow(10.0, place - 28.0)



## How many steps of chain `chain` ("fleet") the save has bought.
static func level(save: SaveGame, chain: String) -> int:
	return int(save.survey_tree.get(chain, 0))


## What chain `chain`'s bought steps multiply its effect by (STEP per step; 1 with none).
static func mult(save: SaveGame, chain: String) -> float:
	return pow(STEP.get(chain, 1.0), level(save, chain))


## Node `id`'s chain and step: "fleet_2" is ["fleet", 2], a single node like "employee_month" its own
## chain at step 1.
static func chain_step(id: String) -> Array:
	var cut := id.rfind("_")
	if cut > 0 and id.substr(cut + 1).is_valid_int():
		return [id.left(cut), int(id.substr(cut + 1))]
	return [id, 1]


static func node_data(id: String) -> Dictionary:
	if _by_id.is_empty():
		for node: Dictionary in NODES:
			_by_id[node.id] = node
	return _by_id.get(id, {})


## NODES by id, built on the first lookup (a tree redraw looks nodes up thousands of times).
static var _by_id := {}


## The ids of the nodes on show in `save` (is_shown), in NODES order.
static func shown_ids(save: SaveGame) -> Array:
	return NODES.map(func(node: Dictionary) -> String: return node.id).filter(func(id: String) -> bool: return is_shown(id, save))


## The sheet's corner: what the player holds of each currency a node on show is paid in, in a fixed
## order (cash, Findings, commendations, cabbages): "ON HAND: $1.2M · ¶150K FINDINGS" (the ¶ named: this
## sheet is often where a player first meets it). `coins` is the cash figure to print (rolling), the
## save's own by default.
static func balance_text(save: SaveGame, coins: Variant = null) -> String:
	var used := {}
	for id: String in shown_ids(save):
		used[UpgradeTree.currency_of(node_data(id))] = true
	var parts: Array[String] = []
	for currency: String in ["coins", "findings", "commendations", "stock"]:
		if used.has(currency):
			var held: int = coins if currency == "coins" and coins != null else save.get(currency)
			var tag := UpgradeTree.price_tag(currency, held)
			parts.append(tag + " " + TranslationServer.translate("FINDINGS") if currency == "findings" else tag)
	return TranslationServer.translate("ON HAND: %s") % " · ".join(parts) if not parts.is_empty() else ""


## Who the silence is held for: FOR THE STAFF OF the last incident lost (save.last_lost_incident; ""
## before any).
static func dedication(save: SaveGame) -> String:
	if save.last_lost_incident == "":
		return ""
	return TranslationServer.translate("FOR THE STAFF OF %s") % TranslationServer.translate(save.last_lost_incident)


## Findings the next A MINUTE'S SILENCE costs: ¶4M, ×1.25 for each one observed, at most ¶8M.
static func silence_price(save: SaveGame) -> int:
	return mini(SILENCE_MOST, roundi(SILENCE_PRICE * pow(SILENCE_GROWTH, save.silences)))


## Whether the music is silenced now (a silence observed under SILENCE_SECONDS of play ago).
static func is_silent(save: SaveGame) -> bool:
	return save.silence_until > save.play_seconds


## The silence button takes a press: its card is stamped, no silence is running, the Findings cover it.
static func can_observe(save: SaveGame) -> bool:
	return save.stamped.has(SILENCE_CARD) and not is_silent(save) and save.findings >= silence_price(save)


## Observes A MINUTE'S SILENCE: pays its Findings, grants SILENCE_COMMENDATIONS and silences the music
## until SILENCE_SECONDS of play from now; false (nothing changes) if it can't.
static func observe_silence(save: SaveGame) -> bool:
	if not can_observe(save):
		return false
	UpgradeDesk.pay(save, "findings", silence_price(save))
	save.commendations += SILENCE_COMMENDATIONS
	save.silences += 1
	save.silence_until = save.play_seconds + SILENCE_SECONDS
	return true


## Shown once its branch's paper card is stamped (a whole branch shows with its card).
static func is_shown(id: String, save: SaveGame) -> bool:
	var node := node_data(id)
	return not node.is_empty() and save.stamped.has(node.card)


## Whether the survey holds node `id`'s count (SurveyGate.met).
static func gate_met(id: String, save: SaveGame) -> bool:
	return SurveyGate.met(node_data(id), save)


static func is_reachable(id: String, save: SaveGame) -> bool:
	var node := node_data(id)
	return is_shown(id, save) and (node.parent == "" or is_bought(node.parent, save))


static func is_open(id: String, save: SaveGame) -> bool:
	return is_bought(id, save)


static func is_dept(_id: String) -> bool:
	return false


## "count" while node `id` waits for its count (drawn locked: a padlock and a dashed edge).
static func locked_by(id: String, save: SaveGame) -> String:
	return "count" if not is_bought(id, save) and not gate_met(id, save) else ""


static func is_bought(id: String, save: SaveGame) -> bool:
	var at := chain_step(id)
	return level(save, at[0]) >= at[1]


static func price_of(id: String, _save: SaveGame) -> int:
	return node_data(id).get("price", 0)


static func can_hold(id: String, save: SaveGame) -> bool:
	return is_reachable(id, save) and not is_bought(id, save) and locked_by(id, save) == ""


static func can_buy(id: String, save: SaveGame) -> bool:
	return can_hold(id, save) and UpgradeTree.can_pay(node_data(id), price_of(id, save), save)


## Pays for node `id` in its currency and raises its chain's level; false (nothing changes) if it
## can't be bought.
static func buy(id: String, save: SaveGame) -> bool:
	if not can_buy(id, save):
		return false
	UpgradeTree.pay(node_data(id), price_of(id, save), save)
	var at := chain_step(id)
	save.survey_tree[at[0]] = at[1]
	return true


## What node `id` waits for, for its popup: its card (a form lock) or its parent. Its count has a line
## of its own (UpgradeTree draws SurveyGate.line), ticked once met.
static func requirement(id: String, save: SaveGame) -> Array:
	if is_bought(id, save):
		return []
	var node := node_data(id)
	if not save.stamped.has(node.card):
		return UpgradeTree.form_lock(node.card, save)
	if node.parent != "" and not is_bought(node.parent, save):
		return ["REQUIRES:", node_data(node.parent).title]
	return []


## The save list of this tree's nodes seen reachable (UpgradeTree.unseen marks the rest NEW).
const SEEN := &"survey_tree_seen"


static func themes_shown(save: SaveGame) -> Array[bool]:
	var out: Array[bool] = []
	for heading: Array in THEMES:
		out.append(heading[2].any(func(id: String) -> bool: return is_shown(id, save)))
	return out


## Besides zoom and size, what changes the drawing: cards, levels, steps whose counts are met, what
## the budget covers.
static func drawn_key(save: SaveGame) -> Array:
	var steps := 0
	var reached := 0
	var covered := 0
	for node: Dictionary in NODES:
		steps += int(is_bought(node.id, save))
		reached += int(gate_met(node.id, save))
		covered += int(save.get(UpgradeTree.currency_of(node)) >= node.price)
	return [save.stamped.size(), steps, reached, covered]
