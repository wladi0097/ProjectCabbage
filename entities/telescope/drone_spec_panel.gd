class_name DroneSpec
extends PanelContainer
## The DRONE SPECIFICATION panel on the SURVEY sheet (survey_sheet.tscn, its right third), shown once
## its desk card (drone_spec) is stamped (research/chapter4-survey.md section 7). AUTONOMY points are
## bought with Findings (point n costs ¶200K + (n − 1)·¶250K) up to the cap (8, +4 per RAISE THE CAP
## step on the SURVEY tree) and assigned to three stats, SPEED / REPLICATION / CONVERSION, with free
## +/- (taking a point back costs nothing). Each point in a stat is +25%. The readout under the stats
## shows what the points do: BODIES PER MINUTE in SYSTEM and GALAXY, the clash strength in UNIVERSE,
## where the points feed battles, not the tape. Save: save.autonomy_bought and save.spec
## ({speed, replication, conversion}), read through get() until both are in SaveGame.

signal point_bought(n: int)

const CARD := "drone_spec"
const STATS: Array[String] = ["speed", "replication", "conversion"]
## The AUTONOMY cap, and what each RAISE THE CAP step (survey tree chain raise_cap) adds.
const CAP := 8
const CAP_STEP := 4
## Point n costs PRICE + (n − 1)·PRICE_STEP Findings (tools/survey_sim.py AUTONOMY).
const PRICE := 200000
const PRICE_STEP := 250000
## Each point in a stat multiplies it by 1 + POINT (Survey's stat multiplier, section 3).
const POINT := 0.25
## The BODIES PER MINUTE estimate: one capture takes sqrt(2·STEP_RATIO / (conversion·build)) (each
## target ×3–10 the last, section 3's self-pacing) plus a flight over a typical hop (GALAXY lanes
## average 0.12 board widths).
const STEP_RATIO := 6.0
const HOP := 0.12
## Clash strength (section 3): +0.1 per CONVERSION point, +0.1 per SPEED point after AGILE
## TRANSFORMATION (0.25 after CROSS-FUNCTIONAL), times HAZARD PAY.
const CLASH_CONVERSION := 0.1
const CLASH_SPEED := 0.1
const CLASH_SPEED_CROSS := 0.25
const UNIVERSE_TIER := 2
const PIP_INK := Color(0.62, 0.68, 0.72, 0.45)
## Research cyan: the spec pips are the one place on the survey sheet it is allowed.
const PIP_CYAN := Color(0.35, 0.85, 0.95)
const ACTIVE := Color(0.42, 0.72, 0.24)

@onready var _points: Label = %Points
@onready var _free: Label = %Free
@onready var _buy: Button = %Buy
@onready var _readout_title: Label = %ReadoutTitle
@onready var _readout: Label = %Readout


func _ready() -> void:
	_buy.pressed.connect(_on_buy)
	for stat in STATS:
		var row := _row(stat)
		(row.get_node("Bar/Minus") as Button).pressed.connect(func() -> void: lower(SaveManager.save, stat))
		(row.get_node("Bar/Plus") as Button).pressed.connect(func() -> void: raise(SaveManager.save, stat))
		var pips := row.get_node("Bar/Pips") as Control
		pips.draw.connect(_draw_pips.bind(pips, stat))


func _process(_delta: float) -> void:
	var save: SaveGame = SaveManager.save
	visible = is_open(save)
	if visible:
		_refresh(save)


func _row(stat: String) -> Node:
	return get_node("Rows/" + stat.capitalize())


func _on_buy() -> void:
	var save: SaveGame = SaveManager.save
	var price := price_of(bought(save) + 1)
	if buy_point(save):
		SaveManager.log_event("survey", "autonomy_%d" % bought(save), price, "findings")
		point_bought.emit(bought(save))


func _refresh(save: SaveGame) -> void:
	var have := bought(save)
	var most := cap(save)
	_points.text = "%d / %d" % [have, most]
	_free.text = tr("%d UNASSIGNED") % (have - assigned(save))
	if have >= most:
		_buy.text = tr("AT CAP · RAISE THE CAP ON THE TREE")
	else:
		_buy.text = tr("REQUISITION POINT %d · ¶%s") % [have + 1, Num.text(price_of(have + 1))]
	_buy.disabled = not can_buy_point(save)
	for stat in STATS:
		var row := _row(stat)
		var n := points_in(save, stat)
		var bonus := row.get_node("Head/Bonus") as Label
		bonus.text = "+%d%%" % roundi(100.0 * POINT * n)
		if n > 0:
			bonus.add_theme_color_override("font_color", ACTIVE)
		else:
			bonus.remove_theme_color_override("font_color")
		(row.get_node("Bar/Minus") as Button).disabled = n == 0
		(row.get_node("Bar/Plus") as Button).disabled = assigned(save) >= have
		(row.get_node("Bar/Pips") as Control).queue_redraw()
	if save.survey_tier >= UNIVERSE_TIER:
		_readout_title.text = tr("CLASH STRENGTH")
		_readout.text = "×%.2f" % clash_strength(save)
	else:
		_readout_title.text = tr("BODIES PER MINUTE (EST.)")
		_readout.text = "%.2f" % bodies_per_minute(save)


## One pip per point the cap allows: research cyan where a point sits in `stat`, an empty frame
## where one could.
func _draw_pips(pips: Control, stat: String) -> void:
	var save: SaveGame = SaveManager.save
	var most := cap(save)
	var n := points_in(save, stat)
	var cell := pips.size.x / float(CAP + CAP_STEP * 2)
	var box := Vector2(cell * 0.7, pips.size.y * 0.7)
	for i in most:
		var rect := Rect2(Vector2(i * cell + cell * 0.15, pips.size.y * 0.15), box)
		if i < n:
			pips.draw_rect(rect, PIP_CYAN)
		else:
			pips.draw_rect(rect, PIP_INK, false, 1.5)


## Whether the panel shows: its card is stamped.
static func is_open(save: SaveGame) -> bool:
	return save.stamped.has(CARD)


## AUTONOMY points bought so far.
static func bought(save: SaveGame) -> int:
	var value: Variant = save.get("autonomy_bought")
	return int(value) if value != null else 0


static func _spec(save: SaveGame) -> Dictionary:
	var value: Variant = save.get("spec")
	return value if value is Dictionary else {}


## Points assigned to `stat` ("speed", "replication", "conversion").
static func points_in(save: SaveGame, stat: String) -> int:
	return int(_spec(save).get(stat, 0))


## Points assigned to any stat.
static func assigned(save: SaveGame) -> int:
	var total := 0
	for stat in STATS:
		total += points_in(save, stat)
	return total


## The most AUTONOMY points the specification takes: 8, then 12 and 16 with RAISE THE CAP I–II.
static func cap(save: SaveGame) -> int:
	return CAP + CAP_STEP * SurveyTree.level(save, "raise_cap")


## Findings point `n` (1 for the first) costs.
static func price_of(n: int) -> int:
	return PRICE + (n - 1) * PRICE_STEP


static func can_buy_point(save: SaveGame) -> bool:
	var next := bought(save) + 1
	return is_open(save) and next <= cap(save) and save.findings >= price_of(next)


## Pays for the next AUTONOMY point in Findings; false (nothing changes) at the cap or short of it.
static func buy_point(save: SaveGame) -> bool:
	if not can_buy_point(save):
		return false
	var next := bought(save) + 1
	UpgradeDesk.pay(save, "findings", price_of(next))
	save.set("autonomy_bought", next)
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
	var spec := _spec(save).duplicate()
	spec[stat] = n
	save.set("spec", spec)


## What `stat`'s points multiply it by: +25% a point.
static func mult(save: SaveGame, stat: String) -> float:
	return 1.0 + POINT * points_in(save, stat)


## Bodies a minute the survey takes at this spec and these tree steps (an estimate, see STEP_RATIO).
static func bodies_per_minute(save: SaveGame) -> float:
	var conversion := Survey.CONVERT * Survey.conversion_mult(save) * mult(save, "conversion")
	var build := Survey.BUILD * Survey.build_mult(save) * mult(save, "replication")
	var flight := HOP / (Survey.SPEED * Survey.speed_mult(save) * mult(save, "speed"))
	return 60.0 / (sqrt(2.0 * STEP_RATIO / (conversion * build)) + flight)


## Our drones' clash strength s (section 3). Hook for UNIVERSE's readout: if the survey rules get
## their own, this should read it.
static func clash_strength(save: SaveGame) -> float:
	var s := 1.0 + CLASH_CONVERSION * points_in(save, "conversion")
	if save.stamped.has(SurveyTree.AGILE_CARD):
		var per := CLASH_SPEED_CROSS if SurveyTree.is_bought("crossfunc", save) else CLASH_SPEED
		s += per * points_in(save, "speed")
	return s * SurveyTree.mult(save, "hazard")
