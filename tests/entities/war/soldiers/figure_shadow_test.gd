extends GdUnitTestSuite

const DEPOT := preload("res://entities/war/depot/depot_sheet.tscn")
const DEED := preload("res://entities/map_table/farm_deed.tscn")


## Whether anything of `figure` casts a shadow.
func casts(figure: Node) -> bool:
	return figure.find_children("*", "GeometryInstance3D", true, false).any(func(part: GeometryInstance3D) -> bool:
		return part.name == &"Model" and part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func test_no_figure_on_the_depot_sheet_or_the_declaration_throws_a_shadow_over_the_numbers() -> void:
	var depot: Node3D = auto_free(DEPOT.instantiate())
	add_child(depot)
	var deed: FarmDeed = auto_free(DEED.instantiate())
	add_child(deed)
	var rows: Array[Dictionary] = [{unit = "senior_asset", name = "SENIOR ASSET", have = 2, take = 2}]
	deed.print_staff(rows)
	var shown := depot.get_node("Things").get_children().filter(func(thing: Node) -> bool: return thing.has_meta(&"unit"))
	shown.append_array(deed.get_node("Figures").get_children())
	assert_int(shown.size()).is_greater(5)
	for figure: Node3D in shown:
		assert_bool(casts(figure)).override_failure_message("%s casts a shadow" % figure.name).is_false()
		assert_int(figure.find_children("*", "FigureShadow", true, false).size()).is_equal(1)  # It still stands on the paper.


func test_a_unit_in_a_fight_keeps_its_own_shadow() -> void:
	var holder: Node3D = auto_free(FightView.figure("senior_asset"))
	assert_bool(casts(holder)).is_true()
	assert_array(holder.find_children("*", "FigureShadow", true, false)).is_empty()


func test_the_contact_shadow_stays_on_the_paper_while_the_figure_lifts_and_leans() -> void:
	var figure: Node3D = auto_free((load("res://entities/war/soldiers/senior_asset.tscn") as PackedScene).instantiate())
	add_child(figure)
	figure.scale = Vector3.ONE * 2.0
	FigureShadow.put_under(figure)
	var shadow: FigureShadow = figure.find_children("*", "FigureShadow", true, false)[0]
	for lift: float in [0.0, 0.05]:
		figure.position = Vector3(0.3, lift, 0.2)
		figure.rotation = Vector3(-0.1, 0.4, 0.0) * signf(lift)
		shadow.lie_down()
		assert_float(shadow.global_position.y).is_equal_approx(FigureShadow.OVER_PAPER, 0.0001)
		assert_float(shadow.global_basis.y.normalized().dot(Vector3.UP)).is_equal_approx(1.0, 0.0001)  # Flat.
	figure.scale = Vector3.ZERO
	shadow.lie_down()  # Folded away: no error.
