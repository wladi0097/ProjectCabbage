extends GdUnitTestSuite

const SHEET := preload("res://entities/telescope/survey_sheet.tscn")
## The most Findings the save can ever hold (the projector's DECAY ARCHIVE tops out at ¶10M).
const FINDINGS_LIMIT_TOP := 10000000


## A SaveGame with the spec's save numbers. ponytail: drop this class and use SaveGame.new() once
## autonomy_bought and spec are in ressources/save/save_game.gd (builder A, slice 2).
class SpecSave extends SaveGame:
	var autonomy_bought := 0
	var spec := {speed = 0, replication = 0, conversion = 0}


var _real_save: SaveGame


func before_test() -> void:
	_real_save = SaveManager.save


func after_test() -> void:
	SaveManager.save = _real_save


## A save with the DRONE SPECIFICATION card stamped and `findings` to spend.
func _save(findings := 100000000) -> SaveGame:
	var save := SpecSave.new()
	save.stamped = PackedStringArray([DroneSpec.CARD])
	save.findings = findings
	save.findings_limit = findings
	return save


func test_every_autonomy_point_costs_less_than_the_findings_limit() -> void:
	assert_int(DroneSpec.price_of(1)).is_equal(200000)
	assert_int(DroneSpec.price_of(2)).is_equal(450000)
	var most := DroneSpec.CAP + 2 * DroneSpec.CAP_STEP
	assert_int(most).is_equal(16)
	assert_int(DroneSpec.price_of(most)).is_equal(3950000)
	for n in range(1, most + 1):
		assert_int(DroneSpec.price_of(n)).is_less(FINDINGS_LIMIT_TOP)


func test_buying_a_point_pays_its_findings() -> void:
	var save := _save(500000)
	assert_bool(DroneSpec.buy_point(save)).is_true()
	assert_int(DroneSpec.bought(save)).is_equal(1)
	assert_int(save.findings).is_equal(300000)
	assert_bool(DroneSpec.buy_point(save)).is_false()  # Point 2 costs ¶450K.
	assert_int(DroneSpec.bought(save)).is_equal(1)


func test_autonomy_points_cannot_exceed_the_cap() -> void:
	var save := _save()
	for i in 20:
		DroneSpec.buy_point(save)
	assert_int(DroneSpec.bought(save)).is_equal(8)
	assert_bool(DroneSpec.can_buy_point(save)).is_false()
	for stat in DroneSpec.STATS:
		while DroneSpec.raise(save, stat):
			pass
	assert_int(DroneSpec.assigned(save)).is_equal(8)  # Every point placed, none conjured.


func test_reallocating_a_point_is_free() -> void:
	var save := _save()
	DroneSpec.buy_point(save)
	DroneSpec.buy_point(save)
	var findings := save.findings
	assert_bool(DroneSpec.raise(save, "speed")).is_true()
	assert_bool(DroneSpec.raise(save, "speed")).is_true()
	assert_bool(DroneSpec.raise(save, "conversion")).is_false()  # Both points are placed.
	assert_bool(DroneSpec.lower(save, "speed")).is_true()
	assert_bool(DroneSpec.raise(save, "conversion")).is_true()
	assert_int(DroneSpec.points_in(save, "speed")).is_equal(1)
	assert_int(DroneSpec.points_in(save, "conversion")).is_equal(1)
	assert_bool(DroneSpec.lower(save, "replication")).is_false()  # Nothing to take back.
	assert_int(save.findings).is_equal(findings)
	assert_int(DroneSpec.bought(save)).is_equal(2)


func test_each_point_in_a_stat_adds_a_quarter_and_shows_in_bodies_per_minute() -> void:
	var save := _save()
	var base := DroneSpec.bodies_per_minute(save)
	DroneSpec.buy_point(save)
	DroneSpec.raise(save, "replication")
	assert_float(DroneSpec.mult(save, "replication")).is_equal_approx(1.25, 0.0001)
	assert_float(DroneSpec.bodies_per_minute(save)).is_greater(base)


func test_in_the_universe_conversion_points_raise_the_clash_strength_and_speed_only_after_agile() -> void:
	var save := _save()
	for i in 2:
		DroneSpec.buy_point(save)
	DroneSpec.raise(save, "conversion")
	DroneSpec.raise(save, "speed")
	assert_float(DroneSpec.clash_strength(save)).is_equal_approx(1.1, 0.0001)
	save.stamped.append(SurveyTree.AGILE_CARD)
	assert_float(DroneSpec.clash_strength(save)).is_equal_approx(1.2, 0.0001)
	save.survey_tree = {crossfunc = 1, hazard = 1}
	assert_float(DroneSpec.clash_strength(save)).is_equal_approx(1.35 * 1.25, 0.0001)


func test_the_spec_panel_shows_only_after_the_drone_specification_card() -> void:
	var save := _save()
	save.stamped = PackedStringArray()
	SaveManager.save = save
	var sheet: Node = auto_free(SHEET.instantiate())
	add_child(sheet)
	var panel := sheet.get_node("Spec") as DroneSpec
	panel._process(0.0)
	assert_bool(panel.visible).is_false()
	assert_bool(DroneSpec.buy_point(save)).is_false()  # Nothing to buy without the card.
	save.stamped.append(DroneSpec.CARD)
	panel._process(0.0)
	assert_bool(panel.visible).is_true()
	assert_str((panel.get_node("%Points") as Label).text).is_equal("0 / 8")


func test_the_spec_panel_sits_in_the_sheets_free_right_third() -> void:
	var sheet: Node = auto_free(SHEET.instantiate())
	var panel := sheet.get_node("Spec") as Control
	var tree := sheet.get_node("Tree") as Control
	assert_float(panel.anchor_left).is_greater_equal(tree.anchor_right)
