class_name SurveyTree
extends Control
## THE SURVEY's upgrade tree, on the SURVEY sheet in the telescope view (survey_sheet.tscn; the tree
## takes the sheet's left two thirds, the drone panel (DroneSpec: a fact sheet, then the DRONE
## SPECIFICATION) always stands in the right third): the shared UpgradeTree with these
## rules (research/chapter4-survey.md section 7). Every repeatable survey upgrade is a chain of steps
## (`fleet_1`..`fleet_4`); the save keeps each chain's level (save.survey_tree, "fleet": 2), which is
## what the survey reads (level). Each branch shows once its paper card (`card`) is stamped, and each
## step also waits for its tape place (`place`: log10 of the converted Earths), read from the share of
## the universe owned (save.universe_owned, %), never from the minutes played. Prices, places and
## steps are tools/survey_sim.py's TREE (place_at of each step's minute). Positions only follow the
## tree plan's motifs: FLEET buds off up-left like dividing cells (each step at alternating ±60°),
## ACQUISITIONS crawls up-right like a leaf vein (a midrib, steps forking off either side), DISPATCH
## is a clock face on the right (TRANSIT out along the minute hand, ROUTINE DISPATCH at 9 and 12,
## DELEGATED AUTHORITY at 6 and 3), HUMAN RESOURCES is tally marks on the left (a gate of four:
## COMMENDATION ×2, HAZARD ×2; a second gate: RETENTION ×2, CROSS-FUNCTIONAL, FULL CREDIT; SUGGESTION
## BOX a square at the end), and RAISE THE CAP I–II hang above the root plate as two rivets, paid in
## commendations. SUPPLY LINE is a taproot down toward the farm (ALLOTMENT YIELD, paid in cabbages), and
## THE HEAD OFFICE, bottom right and biggest, a cabbage-leaf spiral round its heading (NOTICE on the
## inner arm, PIVOT on the outer, COUNTERSIGNATURE and OPEN DOOR POLICY at the cut stalk). The sheet
## opens at the largest zoom at which every node on show fits its share of the sheet, centred on them
## (UpgradeTree.fit), so the view zooms out as the cards land; refit when it resizes or a card shows
## more. The sheet's Paper reaches 34 px past its bottom edge, under
## the tab row (the telescope view stops the sheet 34 px short for it), so sheet and tab read as one. Zooming, not packing the positions closer, keeps the titles clear of each other.
## Beside the tree, under the DRONE SPECIFICATION panel: A MINUTE'S SILENCE (opened by its card), a
## repeatable button paid in Findings that grants commendations and silences the music for a minute.

const REPLICATION_CARD := "replication_clause"
const ORDERS_CARD := "standing_orders"
const INCIDENTS_CARD := "file_incidents"
const AGILE_CARD := "agile"
const ALLOTMENTS_CARD := "allotments"
const STALK_CARD := "station_stalk"
const SILENCE_CARD := "minute_silence"
## A MINUTE'S SILENCE (tools/survey_sim.py SILENCE): the first costs ¶4M, each one after ×1.25, never
## over ¶8M; each grants 1,000 commendations and silences the music for 60 s of play.
const SILENCE_PRICE := 4000000
const SILENCE_GROWTH := 1.25
const SILENCE_MOST := 8000000
const SILENCE_COMMENDATIONS := 1000
const SILENCE_SECONDS := 60
## The tree's share of the sheet's width (the Side column takes the right third).
const SIDE_SHARE := 0.667
## What one step of a chain multiplies its effect by (FLEET: build, ONBOARD: conversion, TRANSIT:
## flight speed, DISPATCH: the standing orders' period, DELEGATE: their share, ALLOT: ORBITAL
## ALLOTMENTS' rate per place, COMMEND: commendations per speck, HAZARD: clash strength, RETENTION:
## the walkout drift k, NOTICE: the Head Office's charge, PIVOT: its turn rate, COUNTERSIGN: a
## holding's wait after a sign-off).
const STEP := {fleet = 1.25, onboard = 1.25, transit = 1.5, dispatch = 0.8, delegate = 2.0, allot = 1.6,
		commend = 1.25, hazard = 1.25, retention = 0.8, notice = 0.8, pivot = 1.25, countersign = 0.75}

const NODES := [
	{id = "employee_month", parent = "", at = Vector2(0.0, -0.42), icon = "chair", price = 1, currency = "findings",
		card = REPLICATION_CARD, place = 0.06, title = "EMPLOYEE OF THE MONTH",
		body = "Recognised for showing up. Once.\nDrone 1 wears a name tag and leaves a brighter trail."},
	# FLEET (cell division, up-left): build ×1.25 a step.
	{id = "fleet_1", parent = "", at = Vector2(-0.635, -0.615), icon = "puck", price = 500000,
		card = REPLICATION_CARD, place = 0.08, title = "FLEET EXPANSION I",
		body = "The clause has been read aloud at every site.\nEvery body we own builds 25% more drones."},
	{id = "fleet_2", parent = "fleet_1", at = Vector2(-0.526, -1.020), icon = "puck", price = 1000000,
		card = REPLICATION_CARD, place = 2.50, title = "FLEET EXPANSION II",
		body = "Headcount targets were raised. The drones were not consulted.\nEvery body we own builds another 25% more drones."},
	{id = "fleet_3", parent = "fleet_2", at = Vector2(-0.932, -0.912), icon = "puck", price = 2000000,
		card = REPLICATION_CARD, place = 6.78, title = "FLEET EXPANSION III",
		body = "Each site now runs a second line, and a second form for it.\nEvery body we own builds another 25% more drones."},
	{id = "fleet_4", parent = "fleet_3", at = Vector2(-0.823, -1.317), icon = "puck", price = 4000000,
		card = REPLICATION_CARD, place = 9.50, title = "FLEET EXPANSION IV",
		body = "Growth is no longer a goal. It is a reporting requirement.\nEvery body we own builds another 25% more drones."},
	# ACQUISITIONS (leaf vein, up-right): conversion ×1.25 a step.
	{id = "onboard_1", parent = "", at = Vector2(0.783, -0.523), icon = "hand", price = 500000,
		card = REPLICATION_CARD, place = 0.29, title = "HOSTILE ONBOARDING I",
		body = "Resistance is now met with a welcome pack.\nDrones convert grey bodies 25% faster."},
	{id = "onboard_2", parent = "onboard_1", at = Vector2(0.825, -1.046), icon = "hand", price = 1000000,
		card = REPLICATION_CARD, place = 4.50, title = "HOSTILE ONBOARDING II",
		body = "The welcome pack is now mandatory.\nDrones convert grey bodies another 25% faster."},
	{id = "onboard_3", parent = "onboard_2", at = Vector2(1.349, -1.088), icon = "hand", price = 2000000,
		card = REPLICATION_CARD, place = 7.50, title = "HOSTILE ONBOARDING III",
		body = "Orientation is one session. Attendance is assumed.\nDrones convert grey bodies another 25% faster."},
	{id = "onboard_4", parent = "onboard_3", at = Vector2(1.391, -1.612), icon = "hand", price = 4000000,
		card = REPLICATION_CARD, place = 11.05, title = "HOSTILE ONBOARDING IV",
		body = "Objections are logged, filed and lost, in that order.\nDrones convert grey bodies another 25% faster."},
	# DISPATCH (clock face, right): TRANSIT along the minute hand, flight speed ×1.5 a step. It opens
	# with the clause, not STANDING ORDERS: SYSTEM is played by hand, and faster drones help the hand.
	{id = "transit_1", parent = "", at = Vector2(1.462, 0.238), icon = "belt", price = 500000,
		card = REPLICATION_CARD, place = 0.70, title = "EXPEDITED TRANSIT I",
		body = "Travel claims are now approved in advance.\nDrones fly 50% faster. Every trip takes a third less time."},
	{id = "transit_2", parent = "transit_1", at = Vector2(1.745, -0.045), icon = "belt", price = 1000000,
		card = REPLICATION_CARD, place = 5.70, title = "EXPEDITED TRANSIT II",
		body = "Rest stops have been reclassified as distractions.\nDrones fly another 50% faster. Every trip takes a third less time."},
	{id = "transit_3", parent = "transit_2", at = Vector2(2.028, -0.328), icon = "belt", price = 2000000,
		card = REPLICATION_CARD, place = 6.44, title = "EXPEDITED TRANSIT III",
		body = "Routes are planned by the shortest available form.\nDrones fly another 50% faster. Every trip takes a third less time."},
	{id = "transit_4", parent = "transit_3", at = Vector2(2.311, -0.611), icon = "belt", price = 4000000,
		card = REPLICATION_CARD, place = 14.35, title = "EXPEDITED TRANSIT IV",
		body = "The speed of light is under review.\nDrones fly another 50% faster. Every trip takes a third less time."},
	# ROUTINE DISPATCH at 9 and 12: the standing orders' period ×0.8 a step (5 → 4 → 3.2 s).
	{id = "dispatch_1", parent = "", at = Vector2(0.750, 0.450), icon = "clock", price = 750000,
		card = ORDERS_CARD, place = 1.42, title = "ROUTINE DISPATCH I",
		body = "Initiative is now scheduled.\nStanding orders go out every 4 s, not every 5 s."},
	{id = "dispatch_2", parent = "dispatch_1", at = Vector2(1.250, -0.050), icon = "clock", price = 2250000,
		card = ORDERS_CARD, place = 6.55, title = "ROUTINE DISPATCH II",
		body = "The schedule was tightened. Initiative is now compulsory.\nStanding orders go out every 3.2 s, not every 4 s."},
	# DELEGATED AUTHORITY at 6 and 3: the standing orders' share ×2 a step (2 → 4 → 8%).
	{id = "delegate_1", parent = "", at = Vector2(1.250, 0.950), icon = "megaphone", price = 1000000,
		card = ORDERS_CARD, place = 5.50, title = "DELEGATED AUTHORITY I",
		body = "Authority has been delegated. Accountability has not.\nA standing order sends 4% of a body's drones, not 2%."},
	{id = "delegate_2", parent = "delegate_1", at = Vector2(1.750, 0.450), icon = "megaphone", price = 3000000,
		card = ORDERS_CARD, place = 8.75, title = "DELEGATED AUTHORITY II",
		body = "Sign-off now happens at the lowest level available.\nA standing order sends 8% of a body's drones, not 4%."},
	# RAISE THE CAP I–II: two rivets above the root plate, paid in commendations (cap 8 → 12 → 16).
	{id = "raise_cap_1", parent = "employee_month", at = Vector2(0.0, -0.72), icon = "desk", price = 1000,
		currency = "commendations", card = INCIDENTS_CARD, place = 29.22, title = "RAISE THE CAP I",
		body = "Exemplary conduct has been converted into headroom.\nThe drone specification takes 12 AUTONOMY points, not 8."},
	{id = "raise_cap_2", parent = "raise_cap_1", at = Vector2(0.0, -1.02), icon = "desk", price = 1500,
		currency = "commendations", card = INCIDENTS_CARD, place = 29.57, title = "RAISE THE CAP II",
		body = "The ceiling has been moved. Nobody saw who moved it.\nThe drone specification takes 16 AUTONOMY points, not 12."},
	# HUMAN RESOURCES (tally marks, left). First gate: COMMENDATION ×2, HAZARD ×2.
	{id = "commend_1", parent = "", at = Vector2(-0.55, 0.15), icon = "lens", price = 8000000,
		card = INCIDENTS_CARD, place = 9.12, title = "COMMENDATION SCHEDULE I",
		body = "Valour is now paid by the speck, on a schedule.\nWon battles pay 25% more commendations."},
	{id = "commend_2", parent = "commend_1", at = Vector2(-0.79, 0.45), icon = "lens", price = 750000000,
		card = INCIDENTS_CARD, place = 29.57, title = "COMMENDATION SCHEDULE II",
		body = "The schedule has a second page. It is also commendations.\nWon battles pay another 25% more commendations."},
	{id = "hazard_1", parent = "", at = Vector2(-1.03, 0.15), icon = "megaphone", price = 10000000,
		card = INCIDENTS_CARD, place = 9.75, title = "HAZARD PAY I",
		body = "Danger has been recognised as a line item.\nOur drones fight 25% harder."},
	{id = "hazard_2", parent = "hazard_1", at = Vector2(-1.27, 0.45), icon = "megaphone", price = 825000000,
		card = INCIDENTS_CARD, place = 29.67, title = "HAZARD PAY II",
		body = "The line item has been doubled and then reviewed.\nOur drones fight another 25% harder."},
	# Second gate: RETENTION ×2, CROSS-FUNCTIONAL, FULL CREDIT.
	{id = "retention_1", parent = "", at = Vector2(-0.55, 0.80), icon = "chair", price = 150000, currency = "findings",
		card = INCIDENTS_CARD, place = 9.25, title = "RETENTION SCHEME I",
		body = "Leaving now requires a form. The form requires a manager.\nWalkouts brew 20% slower."},
	{id = "retention_2", parent = "retention_1", at = Vector2(-0.79, 1.10), icon = "chair", price = 225000,
		currency = "findings", card = INCIDENTS_CARD, place = 13.25, title = "RETENTION SCHEME II",
		body = "The manager is on leave until further notice.\nWalkouts brew another 20% slower."},
	{id = "crossfunc", parent = "hazard_1", at = Vector2(-1.03, 0.80), icon = "belt", price = 10000000,
		card = AGILE_CARD, place = 11.60, title = "CROSS-FUNCTIONAL",
		body = "Assertiveness now also counts as teamwork. The course had a second module.\nEach ASSERTIVENESS point adds 0.25 clash strength, not 0.15."},
	{id = "full_credit", parent = "commend_2", at = Vector2(-1.27, 1.10), icon = "lens", price = 975000000,
		card = INCIDENTS_CARD, place = 29.78, title = "FULL CREDIT",
		body = "Standing orders are now eligible for recognition.\nBattles won by the autopilot pay full commendations, not half."},
	# SUGGESTION BOX: the square at the end (fun).
	{id = "suggestion_box", parent = "", at = Vector2(-0.67, 1.42), icon = "crate", price = 1, currency = "findings",
		card = INCIDENTS_CARD, place = 8.62, title = "SUGGESTION BOX",
		body = "Every suggestion will be read, logged and filed.\nThe survey tape prints the drones' suggestions."},
	# SUPPLY LINE (a taproot down toward the farm): ALLOTMENT YIELD as three root hairs, paid in cabbages,
	# ORBITAL ALLOTMENTS' rate per place ×1.6 a step (3 → 4.8 → 7.7 → 12.3%).
	{id = "allot_1", parent = "", at = Vector2(0.25, 1.12), icon = "sprout", price = 400000, currency = "stock",
		card = ALLOTMENTS_CARD, place = 29.65, title = "ALLOTMENT YIELD I",
		body = "Allotment holders have been asked to dig with more conviction.\nThe farm grows 4.8% more cabbages per decimal place of the universe share, not 3%."},
	{id = "allot_2", parent = "allot_1", at = Vector2(0.0, 1.42), icon = "sprout", price = 800000, currency = "stock",
		card = ALLOTMENTS_CARD, place = 29.72, title = "ALLOTMENT YIELD II",
		body = "Quarterly yields are now reported monthly.\nThe farm grows 7.7% more cabbages per decimal place of the universe share, not 4.8%."},
	{id = "allot_3", parent = "allot_2", at = Vector2(0.22, 1.75), icon = "sprout", price = 1200000, currency = "stock",
		card = ALLOTMENTS_CARD, place = 29.78, title = "ALLOTMENT YIELD III",
		body = "The soil of several galaxies has been rezoned as topsoil.\nThe farm grows 12.3% more cabbages per decimal place of the universe share, not 7.7%."},
	# THE HEAD OFFICE (a cabbage-leaf spiral round its heading, bottom right): SHORTER NOTICE PERIOD on
	# the inner arm, charge ×0.8 a step (22 → 9.0 s).
	{id = "notice_1", parent = "", at = Vector2(1.75, 1.55), icon = "clock", price = 20000000,
		card = STALK_CARD, place = 14.90, title = "SHORTER NOTICE PERIOD I",
		body = "The notice period has been shortened. Nobody was given notice.\nThe Head Office charges its directive in 17.6 s, not 22 s."},
	{id = "notice_2", parent = "notice_1", at = Vector2(2.05, 1.85), icon = "clock", price = 50000000,
		card = STALK_CARD, place = 25.17, title = "SHORTER NOTICE PERIOD II",
		body = "Grievances must now be raised before they occur.\nThe Head Office charges its directive in 14.1 s, not 17.6 s."},
	{id = "notice_3", parent = "notice_2", at = Vector2(1.95, 2.15), icon = "clock", price = 60000000,
		card = STALK_CARD, place = 27.00, title = "SHORTER NOTICE PERIOD III",
		body = "Consultation has been replaced by an announcement.\nThe Head Office charges its directive in 11.3 s, not 14.1 s."},
	# (NOTICE IV cut 2026-11-28: bought after 68 it saved under 0.2 min of UNIVERSE.)
	# STRATEGIC PIVOT on the outer arm: turn ×1.25 a step (4 → 12.2°/s).
	{id = "pivot_1", parent = "", at = Vector2(1.15, 1.25), icon = "megaphone", price = 10000000,
		card = STALK_CARD, place = 17.83, title = "STRATEGIC PIVOT I",
		body = "The company now faces a new direction. It is the old direction, sooner.\nThe Head Office turns at 5°/s, not 4°/s."},
	{id = "pivot_2", parent = "pivot_1", at = Vector2(1.85, 1.25), icon = "megaphone", price = 25000000,
		card = STALK_CARD, place = 28.58, title = "STRATEGIC PIVOT II",
		body = "Strategy is now reviewed every quarter, and every quarter turn.\nThe Head Office turns at 6.25°/s, not 5°/s."},
	{id = "pivot_3", parent = "pivot_2", at = Vector2(2.30, 1.55), icon = "megaphone", price = 550000000,
		card = STALK_CARD, place = 29.22, title = "STRATEGIC PIVOT III",
		body = "The roadmap has been rotated to landscape.\nThe Head Office turns at 7.8°/s, not 6.25°/s."},
	{id = "pivot_4", parent = "pivot_3", at = Vector2(2.30, 2.45), icon = "megaphone", price = 800000000,
		card = STALK_CARD, place = 29.40, title = "STRATEGIC PIVOT IV",
		body = "Every pivot is now a pivot toward growth.\nThe Head Office turns at 9.8°/s, not 7.8°/s."},
	{id = "pivot_5", parent = "pivot_4", at = Vector2(1.40, 2.75), icon = "megaphone", price = 1100000000,
		card = STALK_CARD, place = 29.48, title = "STRATEGIC PIVOT V",
		body = "The board has asked to be faced at all times.\nThe Head Office turns at 12.2°/s, not 9.8°/s."},
	# At the cut stalk: COUNTERSIGNATURE, a holding's wait after a sign-off ×0.75 a step (20 → 15 → 11 s),
	# and OPEN DOOR POLICY (fun).
	{id = "countersign_1", parent = "", at = Vector2(1.05, 2.15), icon = "hand", price = 1200000000,
		card = STALK_CARD, place = 29.52, title = "COUNTERSIGNATURE I",
		body = "A second signature is now accepted from the first signatory.\nA holding waits 15 s after a sign-off, not 20 s."},
	{id = "countersign_2", parent = "countersign_1", at = Vector2(1.05, 2.45), icon = "hand", price = 1600000000,
		card = STALK_CARD, place = 29.91, title = "COUNTERSIGNATURE II",
		body = "Signatures now arrive pre-signed.\nA holding waits 11 s after a sign-off, not 15 s."},
	{id = "open_door", parent = "", at = Vector2(0.85, 1.85), icon = "desk", price = 1,
		card = STALK_CARD, place = 15.18, title = "OPEN DOOR POLICY",
		body = "The door is open. Nobody comes in.\nWhen idle, the Head Office keeps its outer leaves a crack open, showing lit desks."},
]
## Each branch's heading: [title, spot, its first nodes, its category's description]
## (UpgradeTree.THEMES). DISPATCH's heading is the clock's hub.
const THEMES := [
	["FLEET", Vector2(-0.38, -0.36), ["fleet_1"],
		"Staff are produced on site.\nEvery body we own builds more drones."],
	["ACQUISITIONS", Vector2(0.38, -0.36), ["onboard_1"],
		"Every body is a prospect.\nDrones convert grey bodies faster."],
	["DISPATCH", Vector2(1.25, 0.45), ["transit_1", "dispatch_1", "delegate_1"],
		"Movement is a line item.\nDrones fly faster, and standing orders go out sooner and send more."],
	["HUMAN RESOURCES", Vector2(-0.30, 0.42), ["commend_1", "hazard_1", "retention_1", "suggestion_box"],
		"Every incident is minuted.\nWon battles pay more, drones fight harder, and fewer walk out."],
	["SUPPLY LINE", Vector2(0.15, 0.80), ["allot_1"],
		"Every converted acre is a company allotment.\nThe farm grows more cabbages per decimal place of the universe share."],
	["THE HEAD OFFICE", Vector2(1.40, 1.85), ["notice_1", "pivot_1", "countersign_1", "open_door"],
		"All departments report to the Head Office.\nIt charges sooner, turns faster, and holdings wait less for a countersignature."],
]
const TAPE_WAIT := "WAITS FOR THE SURVEY TAPE AT:"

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
	_balance.text = balance_text(save)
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


## The view's start: every node on show fits, centred (zoomed out as cards land), eased over `time` s.
func _refit(time: float) -> void:
	var ids := shown_ids(SaveManager.save)
	_fitted = ids.size()
	var view := _tree.fit(ids)
	_tree.home(view[0], time, view[1])


func _on_observe() -> void:
	var save: SaveGame = SaveManager.save
	var price := silence_price(save)
	if observe_silence(save):
		SaveManager.log_event("survey", "silence_%d" % save.silences, price, "findings")
		_play(approve_sound)


func _approved(id: String, paid: int) -> void:
	SaveManager.log_event("survey", id, paid, UpgradeTree.currency_of(node_data(id)))
	_play(approve_sound)


func _play(stream: AudioStream) -> void:
	if stream != null:
		_sfx.stream = stream
		_sfx.play()


## The share of the universe (%) at which the tape reaches `place`.
static func place_pct(place: float) -> float:
	return pow(10.0, place - 28.0)


## The tape at `place` as the popup writes it, the share in plain words (Num.share: "1 IN 52
## SEXTILLION", from 1 % the percent).
static func tape_text(place: float) -> String:
	return Num.share(place_pct(place))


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
	for node: Dictionary in NODES:
		if node.id == id:
			return node
	return {}


## The ids of the nodes on show in `save` (is_shown), in NODES order.
static func shown_ids(save: SaveGame) -> Array:
	return NODES.map(func(node: Dictionary) -> String: return node.id).filter(func(id: String) -> bool: return is_shown(id, save))


## The sheet's corner: what the player holds of each currency a node on show is paid in, in a fixed
## order (cash, Findings, commendations, cabbages): "ON HAND: $1.2M · ¶150K FINDINGS" (the ¶ named: this
## sheet is often where a player first meets it).
static func balance_text(save: SaveGame) -> String:
	var used := {}
	for id: String in shown_ids(save):
		used[UpgradeTree.currency_of(node_data(id))] = true
	var parts: Array[String] = []
	for currency: String in ["coins", "findings", "commendations", "stock"]:
		if used.has(currency):
			var tag := UpgradeTree.price_tag(currency, save.get(currency))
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


## Whether the tape has reached node `id`'s place.
static func tape_reached(id: String, save: SaveGame) -> bool:
	return save.universe_owned >= place_pct(node_data(id).place) * (1.0 - 1e-9)


static func is_reachable(id: String, save: SaveGame) -> bool:
	var node := node_data(id)
	return is_shown(id, save) and (node.parent == "" or is_bought(node.parent, save))


static func is_open(id: String, save: SaveGame) -> bool:
	return is_bought(id, save)


static func is_dept(_id: String) -> bool:
	return false


## "tape" while node `id` waits for its tape place (drawn locked: a padlock and a dashed edge).
static func locked_by(id: String, save: SaveGame) -> String:
	return "tape" if not is_bought(id, save) and not tape_reached(id, save) else ""


static func is_bought(id: String, save: SaveGame) -> bool:
	var at := chain_step(id)
	return level(save, at[0]) >= at[1]


static func price_of(id: String, _save: SaveGame) -> int:
	return node_data(id).get("price", 0)


static func can_hold(id: String, save: SaveGame) -> bool:
	return is_reachable(id, save) and not is_bought(id, save) and locked_by(id, save) == ""


static func can_buy(id: String, save: SaveGame) -> bool:
	return can_hold(id, save) and save.get(UpgradeTree.currency_of(node_data(id))) >= price_of(id, save)


## Pays for node `id` in its currency and raises its chain's level; false (nothing changes) if it
## can't be bought.
static func buy(id: String, save: SaveGame) -> bool:
	if not can_buy(id, save):
		return false
	UpgradeTree.pay(node_data(id), price_of(id, save), save)
	var at := chain_step(id)
	save.survey_tree[at[0]] = at[1]
	return true


## What node `id` waits for, for its popup: its card (a form lock), its parent, or the tape's place.
static func requirement(id: String, save: SaveGame) -> Array:
	if is_bought(id, save):
		return []
	var node := node_data(id)
	if not save.stamped.has(node.card):
		return UpgradeTree.form_lock(node.card, save)
	if node.parent != "" and not is_bought(node.parent, save):
		return ["REQUIRES:", node_data(node.parent).title]
	if not tape_reached(id, save):
		return [TAPE_WAIT, tape_text(node.place)]
	return []


## Nothing is marked NEW on the survey tree. ponytail: needs a survey_seen save list to add.
static func fresh(_save: SaveGame) -> Array[String]:
	return []


static func themes_shown(save: SaveGame) -> Array[bool]:
	var out: Array[bool] = []
	for heading: Array in THEMES:
		out.append(heading[2].any(func(id: String) -> bool: return is_shown(id, save)))
	return out


## Besides zoom and size, what changes the drawing: cards, levels, steps the tape has reached, what
## the budget covers.
static func drawn_key(save: SaveGame) -> Array:
	var steps := 0
	var reached := 0
	var covered := 0
	for node: Dictionary in NODES:
		steps += int(is_bought(node.id, save))
		reached += int(tape_reached(node.id, save))
		covered += int(save.get(UpgradeTree.currency_of(node)) >= node.price)
	return [save.stamped.size(), steps, reached, covered]
