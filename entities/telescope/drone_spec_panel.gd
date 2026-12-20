class_name DroneSpec
extends PanelContainer
## The drone panel on the SURVEY sheet (survey_sheet.tscn, its right third), always on show. Before its
## desk card (drone_spec) is stamped it is FORM SV-2 · DRONE FACT SHEET: what the drones do now (drones
## in service, travel time, replication and conversion against standard issue, bodies per minute,
## commendations on hand, OVERFLOW) and which tree branch moves each figure. With the card it becomes the DRONE
## SPECIFICATION (research/chapter4-survey.md section 7): the facts stay on top and the configurator
## joins under them. BOOST points are bought with Findings (point n costs ¶200K + (n − 1)·¶250K) up
## to the cap (8, +4 per RAISE THE CAP step on the SURVEY tree) and assigned to four stats, SPEED /
## REPLICATION / CONVERSION / ASSERTIVENESS, with free +/- (taking a point back costs nothing). Each row
## says in a line what it does and shows its real effect (bonus_text). The pips are the grey of the
## OVERFLOW switch (no research cyan on this sheet). The readout row shows what the points do: BODIES
## PER MINUTE in SYSTEM and GALAXY, the clash strength in UNIVERSE.
## Once OVERFLOW is stamped, its switch suspends or reinstates it (save.survey_autopilot,
## Survey.autopilot_on).
## Save (names kept from AUTONOMY, its old title): save.autonomy_bought and save.spec ({speed,
## replication, conversion, combat}; points an old save put in the retired "orders" stat are unassigned
## again: assigned never counts them).

signal point_bought(n: int)

const CARD := "drone_spec"
const STATS: Array[String] = ["speed", "replication", "conversion", "combat"]
## Each stat's name on the panel (its one-line description is in the scene, Head/Desc).
const STAT_TITLES := {speed = "SPEED", replication = "REPLICATION", conversion = "CONVERSION", combat = "ASSERTIVENESS"}
## A preview line of the hover slip: a figure before → after.
const PREVIEW_LINE := "%s %s → %s"
## The BOOST cap, and what each RAISE THE CAP step (survey tree chain raise_cap) adds.
const CAP := 8
const CAP_STEP := 4
## Point n costs PRICE + (n − 1)·PRICE_STEP Findings (tools/survey_sim.py BOOST).
const PRICE := 200000
const PRICE_STEP := 250000
## The BODIES PER MINUTE estimate: one capture takes sqrt(2·STEP_RATIO / (conversion·build)) (each
## target about STEP_RATIO[tier] times the last: ×6 on SYSTEM, ×10 on GALAXY, section 3's self-pacing)
## plus a flight over a typical GALAXY hop (Survey.HOP). The stat multipliers and the clash strength are
## the sim's (Survey.spec_mult, strength).
const STEP_RATIO: Array[float] = [6.0, 10.0]
const UNIVERSE_TIER := 2
## An empty pip (an outline) and a filled one: the grey of the OVERFLOW switch (SegOn).
const PIP_INK := Color(0.62, 0.68, 0.72, 0.45)
const PIP_FILL := Color(0.7, 0.76, 0.8)
const ACTIVE := Color(0.42, 0.72, 0.24)

@onready var _form: Label = %Form
@onready var _flavour: Label = %Flavour
@onready var _key: Label = %Key
@onready var _config: Control = %Config
@onready var _drones: Label = %Drones
@onready var _travel_title: Label = %TravelTitle
@onready var _travel: Label = %Travel
@onready var _replication: Label = %Replication
@onready var _conversion: Label = %Conversion
@onready var _orders: Label = %Orders
## The commendations on hand, as the sheet's ON HAND line counts them.
@onready var _commendations: Label = %Commendations
@onready var _autopilot: Control = %Autopilot
@onready var _in_force: Button = %InForce
@onready var _suspended: Button = %Suspended
## A point moved (BOOST + / -) and OVERFLOW switched: their clicks (the telescope's clear bus).
@onready var _tick: AudioStreamPlayer = $Tick
@onready var _switch: AudioStreamPlayer = $Switch
@onready var _bought: AudioStreamPlayer = $Bought
@onready var _points: Label = %Points
@onready var _free: Label = %Free
@onready var _buy: Button = %Buy
@onready var _readout_title: Label = %ReadoutTitle
@onready var _readout: Label = %Readout


func _ready() -> void:
	_buy.pressed.connect(_on_buy)
	_buy.gui_input.connect(_on_buy_input)
	_in_force.toggled.connect(func(on: bool) -> void:
		set_autopilot(SaveManager.save, on)
		_switch.play())
	for stat in STATS:
		var row := _row(stat)
		(row.get_node("Bar/Minus") as Button).pressed.connect(func() -> void:
			if lower(SaveManager.save, stat):
				_tick.play())
		(row.get_node("Bar/Plus") as Button).pressed.connect(func() -> void:
			if raise(SaveManager.save, stat):
				_tick.play())
		var pips := row.get_node("Bar/Pips") as Control
		pips.draw.connect(_draw_pips.bind(pips, stat))


func _process(_delta: float) -> void:
	var save: SaveGame = SaveManager.save
	_facts(save)
	var open := is_open(save)
	_config.visible = open
	_flavour.visible = not open
	_key.visible = not open
	_form.text = tr("FORM SV-2 · DRONE SPECIFICATION") if open else tr("FORM SV-2 · DRONE FACT SHEET")
	if open:
		_refresh(save)


func _row(stat: String) -> Node:
	return get_node("Rows/Config/" + stat.capitalize())


## The fact rows and the OVERFLOW switch: always on show.
func _facts(save: SaveGame) -> void:
	_drones.text = Num.big(drones_total(save))
	_travel_title.text = tr("TRAVEL, ACROSS THE CHART") if save.survey_tier == 0 else tr("TRAVEL, PER LANE HOP")
	_travel.text = tr("%s S") % Num.fixed(travel_seconds(save), 1)
	_replication.text = "x" + Num.fixed(replication_mult(save), 2)
	_conversion.text = "x" + Num.fixed(conversion_mult(save), 2)
	_orders.text = orders_text(save)
	_commendations.text = Num.text(save.commendations)
	_autopilot.visible = Survey.stamped(save, Survey.CARD_ORDERS)
	_in_force.set_pressed_no_signal(save.survey_autopilot)
	_suspended.set_pressed_no_signal(not save.survey_autopilot)
	if save.survey_tier >= UNIVERSE_TIER:
		_readout_title.text = tr("CLASH STRENGTH")
		_readout.text = "x" + Num.fixed(Survey.strength(save), 2)
	else:
		_readout_title.text = tr("BODIES PER MINUTE (EST.)")
		_readout.text = Num.fixed(bodies_per_minute(save), 2)


func _on_buy() -> void:
	var save: SaveGame = SaveManager.save
	var price := price_of(bought(save) + 1)
	if buy_point(save):
		SaveManager.log_event("survey", "autonomy_%d" % bought(save), price, "findings")
		_bought.play()
		point_bought.emit(bought(save))


## A click on BUY while it is greyed out (too few Findings, or at the cap): the shared refusal.
func _on_buy_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if _buy.disabled and click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		UiFeel.refuse(_buy)


func _refresh(save: SaveGame) -> void:
	var have := bought(save)
	var most := cap(save)
	_points.text = "%d / %d" % [have, most]
	_free.text = tr("%d UNASSIGNED") % (have - assigned(save))
	if have >= most:
		_buy.text = tr("AT CAP · RAISE THE CAP ON THE CHART")
	else:
		_buy.text = tr("BUY POINT %d · ¶%s") % [have + 1, Num.text(price_of(have + 1))]
	_buy.disabled = not can_buy_point(save)
	for stat in STATS:
		var row := _row(stat)
		var n := points_in(save, stat)
		var bonus := row.get_node("Head/Bonus") as Label
		bonus.text = bonus_text(save, stat)
		if n > 0:
			bonus.add_theme_color_override("font_color", ACTIVE)
		else:
			bonus.remove_theme_color_override("font_color")
		(row.get_node("Bar/Minus") as Button).disabled = n == 0
		(row.get_node("Bar/Plus") as Button).disabled = assigned(save) >= have
		(row.get_node("Bar/Pips") as Control).queue_redraw()


## One pip per point the cap allows: filled grey where a point sits in `stat`, an empty frame where one
## could.
func _draw_pips(pips: Control, stat: String) -> void:
	var save: SaveGame = SaveManager.save
	var most := cap(save)
	var n := points_in(save, stat)
	var cell := pip_cell(pips.size.x, save)
	var box := Vector2(cell * 0.7, pips.size.y * 0.7)
	for i in most:
		var rect := Rect2(Vector2(i * cell + cell * 0.15, pips.size.y * 0.15), box)
		if i < n:
			pips.draw_rect(rect, PIP_FILL)
		else:
			pips.draw_rect(rect, PIP_INK, false, 1.5)


## One pip's cell in a row `width` wide: the row holds exactly the cap's pips.
static func pip_cell(width: float, save: SaveGame) -> float:
	return width / float(cap(save))


## Whether the configurator shows (the fact sheet always does): its card is stamped.
static func is_open(save: SaveGame) -> bool:
	return save.stamped.has(CARD)


## BOOST points bought so far.
static func bought(save: SaveGame) -> int:
	return save.autonomy_bought


## Points assigned to `stat` (STATS).
static func points_in(save: SaveGame, stat: String) -> int:
	return Survey.spec_points(save, stat)


## Points assigned to any stat.
static func assigned(save: SaveGame) -> int:
	var total := 0
	for stat in STATS:
		total += points_in(save, stat)
	return total


## The most BOOST points the specification takes: 8, then 12 and 16 with RAISE THE CAP I–II.
static func cap(save: SaveGame) -> int:
	return CAP + CAP_STEP * SurveyTree.level(save, "raise_cap")


## Findings point `n` (1 for the first) costs.
static func price_of(n: int) -> int:
	return PRICE + (n - 1) * PRICE_STEP


static func can_buy_point(save: SaveGame) -> bool:
	var next := bought(save) + 1
	return is_open(save) and next <= cap(save) and save.findings >= price_of(next)


## Pays for the next BOOST point in Findings; false (nothing changes) at the cap or short of it.
static func buy_point(save: SaveGame) -> bool:
	if not can_buy_point(save):
		return false
	var next := bought(save) + 1
	UpgradeDesk.pay(save, "findings", price_of(next))
	save.autonomy_bought = next
	return true


## Puts an unassigned point into `stat`; false if every bought point is already assigned.
static func raise(save: SaveGame, stat: String) -> bool:
	if assigned(save) >= bought(save):
		return false
	_set_points(save, stat, points_in(save, stat) + 1)
	return true


## Takes a point back out of `stat`, free; false if it has none.
static func lower(save: SaveGame, stat: String) -> bool:
	if points_in(save, stat) <= 0:
		return false
	_set_points(save, stat, points_in(save, stat) - 1)
	return true


static func _set_points(save: SaveGame, stat: String, n: int) -> void:
	var spec := save.spec.duplicate()
	spec[stat] = n
	save.spec = spec


## The hover slip for the control under the mouse (the telescope view shows it while the sheet is open):
## a stat's + or − the before → after of what that point would change (preview), an OVERFLOW switch its state before → after (orders_preview); else "".
func hover_tip() -> String:
	var under := get_viewport().gui_get_hovered_control()
	if under == null or not is_visible_in_tree() or not is_ancestor_of(under):
		return ""
	var save: SaveGame = SaveManager.save
	if under == _in_force or under == _suspended:
		return orders_preview(save, under == _in_force)
	for stat in STATS:
		var row := _row(stat)
		if under == row.get_node("Bar/Plus"):
			return preview(save, stat, 1)
		if under == row.get_node("Bar/Minus"):
			return preview(save, stat, -1)
	return ""


## What moving one point into (`step` 1) or out of (−1) `stat` would do, one line per figure it moves
## (the stat's bonus, then what it drives), each before → after: worked out by the real rules on the save
## with the point moved and the old spec put straight back. "" when the move isn't allowed (raise, lower).
static func preview(save: SaveGame, stat: String, step: int) -> String:
	var n := points_in(save, stat)
	if (step > 0 and assigned(save) >= bought(save)) or (step < 0 and n <= 0):
		return ""
	var before := figures(save, stat)
	var spec := save.spec
	_set_points(save, stat, n + step)
	var after := figures(save, stat)
	save.spec = spec
	var lines: Array[String] = []
	for i in before.size():
		lines.append(PREVIEW_LINE % [TranslationServer.translate(before[i][0]), before[i][1], after[i][1]])
	return "\n".join(lines)


## The figures `stat` drives in `save`, as [title, value] pairs: its bonus, then travel time (SPEED), the
## multiplier and bodies a minute (REPLICATION, CONVERSION) or the clash strength (ASSERTIVENESS).
static func figures(save: SaveGame, stat: String) -> Array:
	var out := [[STAT_TITLES[stat], bonus_text(save, stat)]]
	match stat:
		"speed":
			out.append(["TRAVEL, ACROSS THE CHART" if save.survey_tier == 0 else "TRAVEL, PER LANE HOP",
					TranslationServer.translate("%s S") % Num.fixed(travel_seconds(save), 1)])
		"replication":
			out.append(["BODIES PER MINUTE (EST.)", Num.fixed(bodies_per_minute(save), 2)])
		"conversion":
			out.append(["BODIES PER MINUTE (EST.)", Num.fixed(bodies_per_minute(save), 2)])
		"combat":
			out.append(["CLASH STRENGTH", "x" + Num.fixed(Survey.strength(save), 2)])
	return out


## What turning the OVERFLOW switch to `on` would do: OVERFLOW before → after (orders_text); "" when it
## is already there.
static func orders_preview(save: SaveGame, on: bool) -> String:
	if save.survey_autopilot == on:
		return ""
	var before := orders_text(save)
	save.survey_autopilot = on
	var after := orders_text(save)
	save.survey_autopilot = not on
	return PREVIEW_LINE % [TranslationServer.translate("OVERFLOW"), before, after]


## A stat's row figure, its real effect now: +25% a point for SPEED / REPLICATION / CONVERSION, the
## clash strength ASSERTIVENESS adds (Survey.combat_point a point: +10%, +15% with AGILE, +25% with
## CROSS-FUNCTIONAL).
static func bonus_text(save: SaveGame, stat: String) -> String:
	var n := points_in(save, stat)
	if stat == "combat":
		return "+%d%%" % roundi(100.0 * Survey.combat_point(save) * n)
	return "+%d%%" % roundi(100.0 * Survey.POINT * n)


## Bodies a minute the survey takes at this spec and these tree steps (an estimate, see STEP_RATIO).
## The rates are the sim's (Survey), build counted as if SELF-REPLICATION CLAUSE were stamped.
static func bodies_per_minute(save: SaveGame) -> float:
	var build := Survey.BUILD * Survey.build_mult(save) * Survey.spec_mult(save, "replication")
	var flight := Survey.HOP[1] / Survey.flight_speed(save, save.survey_tier)
	var ratio: float = STEP_RATIO[mini(save.survey_tier, STEP_RATIO.size() - 1)]
	return 60.0 / (sqrt(2.0 * ratio / (Survey.conversion_rate(save) * build)) + flight)


## Our drones on the board: every garrison not UNAFFILIATED, plus those in flight (save.survey_away).
static func drones_total(save: SaveGame) -> float:
	var total := save.survey_away
	for i in save.survey_drones.size():
		if i >= save.survey_owner.size() or save.survey_owner[i] != Survey.UNAFFILIATED:
			total += save.survey_drones[i]
	return total


## Seconds a drone takes across the SYSTEM chart, or per lane hop on GALAXY and UNIVERSE.
static func travel_seconds(save: SaveGame) -> float:
	var widths := 1.0 if save.survey_tier == 0 else Survey.HOP[mini(save.survey_tier, Survey.HOP.size() - 1)]
	return widths / Survey.flight_speed(save, save.survey_tier)


## Drones built and grey bodies converted against standard issue: the tree steps times the points.
static func replication_mult(save: SaveGame) -> float:
	return Survey.build_mult(save) * Survey.spec_mult(save, "replication")


static func conversion_mult(save: SaveGame) -> float:
	return Survey.conversion_mult(save) * Survey.spec_mult(save, "conversion")


## The OVERFLOW row: NOT ISSUED before the card, SUSPENDED with the switch off, else the routes drawn
## and the reserve a routed body keeps (ROUTES: 3 · RESERVE 25%).
static func orders_text(save: SaveGame) -> String:
	if not Survey.stamped(save, Survey.CARD_ORDERS):
		return TranslationServer.translate("NOT ISSUED")
	if not save.survey_autopilot:
		return TranslationServer.translate("SUSPENDED")
	var routes := 0
	for i in save.survey_standing.size():
		routes += int(save.survey_standing[i] >= 0 and i < save.survey_owner.size() and save.survey_owner[i] == Survey.OURS)
	return TranslationServer.translate("ROUTES: %d") % routes + " · " 			+ TranslationServer.translate("RESERVE %d%%") % roundi(Survey.reserve_share(save) * 100.0)


## The OVERFLOW switch: off, full bodies stop hiring and send nothing (Survey.autopilot_on).
static func set_autopilot(save: SaveGame, on: bool) -> void:
	save.survey_autopilot = on
