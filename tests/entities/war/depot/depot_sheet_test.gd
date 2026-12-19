extends GdUnitTestSuite

const GameLocales := preload("res://tests/game_locales.gd")
const SCENE := preload("res://entities/war/depot/depot_sheet.tscn")
const HandScript := preload("res://globalScripts/hand.gd")
## The stat plates under each figure: HP, damage, speed, staff places.
const PLATES: Array[String] = ["Hp", "Damage", "Speed", "Staff"]

var _real_save: SaveGame
var _locale: String


func before_test() -> void:
	_real_save = SaveManager.save
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["consolidation", "war_mode"])
	save.storage_cap = 100000
	save.stock = 50000
	save.findings = 100000
	SaveManager.save = save


func after_test() -> void:
	SaveManager.save = _real_save
	TranslationServer.set_locale(_locale)


func _sheet() -> DepotSheet:
	var sheet: DepotSheet = auto_free(SCENE.instantiate())
	add_child(sheet)
	sheet.open = 1.0
	for i in sheet.thing_count():
		sheet.raise_thing(1.0, i)
	return sheet


## The art pixel in the middle of `unit`'s HIRE AND TRAIN button.
func _hire(sheet: DepotSheet, unit := "field_associate") -> Vector2:
	return sheet._art_rect(sheet._columns[unit].get_node("Hire")).get_center()


func test_a_click_on_hire_and_train_buys_one_figure_and_starts_its_training() -> void:
	var sheet := _sheet()
	var stock := SaveManager.save.stock
	var spot := sheet.spot_at(_hire(sheet))
	assert_str(spot).is_equal(&"buy:field_associate")
	sheet.press(spot)
	assert_int(SaveManager.save.stock).is_equal(stock - WarRules.unit_cabbage_price("field_associate"))
	assert_int(SaveManager.save.army_training.size()).is_equal(1)
	assert_bool((sheet.get_node("Hire") as SoundCue).playing).is_true()
	assert_bool((sheet.get_node("Things/trainee_field_associate") as Node3D).visible).is_true()  # It lands grey.
	assert_bool((sheet.get_node("Land") as SoundCue).playing).is_true()


func test_a_refused_hire_at_the_army_cap_buys_nothing_and_says_why() -> void:
	SaveManager.save.army = {field_associate = WarRules.army_cap(SaveManager.save)}
	var sheet := _sheet()
	var stock := SaveManager.save.stock
	assert_str((sheet._columns["field_associate"].get_node("Note") as Label).text).is_equal("STAFF AT CAPACITY")
	sheet.press(sheet.spot_at(_hire(sheet)))
	assert_int(SaveManager.save.stock).is_equal(stock)
	assert_bool(SaveManager.save.army_training.is_empty()).is_true()
	assert_bool((sheet.get_node("Jam") as SoundCue).playing).is_true()
	assert_str((sheet.get_node("Page/Sheet/StaffBlock/Staff") as Label).text).is_equal("%d / %d" % [WarRules.army_cap(SaveManager.save), WarRules.army_cap(SaveManager.save)])


func test_the_grey_trainees_bar_fills_with_its_training_says_the_seconds_left_and_counts_the_rest_of_the_queue() -> void:
	var sheet := _sheet()
	for i in 3:
		sheet.requisition("field_associate")
	var save := SaveManager.save
	save.army_training[0].left = WarRules.training_seconds(save, "field_associate") / 2.0
	sheet._process(0.0)
	var column: Control = sheet._columns["field_associate"]
	var line := column.get_node("Line") as Control
	var fill := line.get_node("Fill") as Control
	assert_float(fill.size.x).is_equal_approx((line.size.x - 2.0 * fill.position.x) / 2.0, 0.5)  # Half the track.
	assert_float(line.size.y).is_greater_equal(24.0)  # A bar, readable from the map camera.
	assert_float(line.size.x).is_greater_equal(80.0)
	var trainee := column.get_node("Trainee") as Control
	assert_float(line.position.y).is_greater(trainee.position.y)  # Right under the trainee's feet...
	assert_float(absf(line.position.x + line.size.x / 2.0 - trainee.position.x)).is_less(20.0)  # ...and centred on it.
	var left := column.get_node("Left") as Label
	assert_bool(left.visible).is_true()
	assert_str(left.text).is_equal("%d s" % ceili(WarRules.training_seconds(save, "field_associate") / 2.0))
	assert_bool((column.get_node("More") as Label).visible).is_true()
	assert_str((column.get_node("More") as Label).text).is_equal("+2")


func test_a_finished_trainee_jumps_into_the_big_figure_and_the_ready_count_goes_up() -> void:
	var sheet := _sheet()
	sheet.requisition("field_associate")
	WarRules.tick_training(SaveManager.save, WarRules.training_seconds(SaveManager.save, "field_associate") + 0.1)
	sheet._process(0.0)
	assert_bool((sheet.get_node("Things/jumper_field_associate") as Node3D).visible).is_true()  # Mid-jump.
	assert_bool((sheet.get_node("Hop") as SoundCue).playing).is_true()
	assert_bool((sheet.get_node("Things/trainee_field_associate") as Node3D).visible).is_false()  # Nobody else queued.
	assert_str((sheet._columns["field_associate"].get_node("Ready") as Label).text).is_equal("1×")


func test_a_hidden_depot_sheet_stops_re_rendering_its_page() -> void:
	var sheet := _sheet()
	sheet._process(0.0)
	var page := sheet.get_node("Page") as SubViewport
	assert_int(page.render_target_update_mode).is_equal(SubViewport.UPDATE_ALWAYS)
	sheet.hide()
	sheet._process(0.0)
	assert_int(page.render_target_update_mode).is_equal(SubViewport.UPDATE_DISABLED)


func test_figures_that_finished_training_while_the_depot_was_closed_show_in_the_count_without_a_jump() -> void:
	var sheet := _sheet()
	sheet.requisition("field_associate")
	sheet.hide()
	WarRules.tick_training(SaveManager.save, WarRules.training_seconds(SaveManager.save, "field_associate") + 0.1)
	sheet._process(0.0)
	sheet.show()
	sheet._process(0.0)
	assert_bool((sheet.get_node("Things/jumper_field_associate") as Node3D).visible).is_false()
	assert_bool((sheet.get_node("Hop") as SoundCue).playing).is_false()
	assert_str((sheet._columns["field_associate"].get_node("Ready") as Label).text).is_equal("1×")


func test_a_loaded_save_shows_its_trainee_in_place_without_a_landing() -> void:
	WarRules.buy(SaveManager.save, "field_associate")
	var sheet := _sheet()
	var trainee := sheet.get_node("Things/trainee_field_associate") as Node3D
	assert_bool(trainee.visible).is_true()
	assert_bool(sheet._landing.has("field_associate")).is_false()
	var column: Control = sheet._columns["field_associate"]
	var at: Vector2 = column.position + (column.get_node("Trainee") as Control).position
	assert_vector(sheet.pixel_at(trainee.global_position)).is_equal_approx(at, Vector2.ONE * 0.5)


## Moves the map table's mouse (as it hands it on) onto research node `node_id` of the selected
## unit's tree, or off the tree (`node_id` "").
func _mouse_on_node(sheet: DepotSheet, node_id: String) -> void:
	var tree := sheet.get_node("Page/Sheet/Tree") as UpgradeTree
	var wheel: Array = tree._wheel()
	var at: Vector2 = sheet._art_rect(tree).position + wheel[0] + DepotResearch.node_data(node_id).at * wheel[1] if node_id != "" else Vector2(3000, 100)
	sheet.take_mouse(InputEventMouseMotion.new(), at)
	# The page's GUI takes pushed input on its next frame: what the tree then sees, set directly.
	tree._process(0.0)  # Lays the tree out (which nodes show).
	tree._hover(at - sheet._art_rect(tree).position if node_id != "" else UpgradeTree.OFF)


func test_hovering_a_research_node_shows_the_trees_own_popup_and_no_hint_slip() -> void:
	var sheet := _sheet()
	var tree := sheet.get_node("Page/Sheet/Tree") as UpgradeTree
	assert_float(tree.popup_scale).is_greater(1.0)  # Read from the map camera.
	_mouse_on_node(sheet, "fa_hp_1")
	assert_str(tree._hovered).is_equal("fa_hp_1")  # The tree draws its popup beside it.
	assert_bool(sheet.has_method(&"hovered_spot")).is_false()  # The map's slip says nothing about it.
	assert_str(sheet.hint(&"research:fa_hp_1")).is_empty()
	_mouse_on_node(sheet, "")
	assert_str(tree._hovered).is_equal("")


## The map table's mouse moving to art pixel `at` on the sheet: the window hears it, then the sheet.
func _map_mouse(sheet: DepotSheet, at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	get_window().window_input.emit(motion)
	sheet.take_mouse(motion, at)


func test_over_the_depot_sheets_tree_the_desk_hand_steps_aside_for_the_system_cursor_every_time() -> void:
	var sheet := _sheet()
	var tree := sheet.get_node("Page/Sheet/Tree") as UpgradeTree
	var on_tree: Vector2 = sheet._art_rect(tree).get_center()
	for visit in 3:  # Onto the tree, off it (the columns), and back: each time again.
		_map_mouse(sheet, on_tree)
		assert_object(Hand.tree_under_mouse()).is_same(tree)
		assert_bool(HandScript.shows_hand(true, Hand.tree_under_mouse())).is_false()
		_map_mouse(sheet, _hire(sheet))
		assert_object(Hand.tree_under_mouse()).is_null()


func test_short_of_cabbages_the_requisition_box_says_so() -> void:
	SaveManager.save.stock = 0
	var sheet := _sheet()
	assert_str((sheet._columns["field_associate"].get_node("Note") as Label).text).is_equal("NOT ENOUGH CABBAGES")


func test_the_sheet_shows_only_hired_unit_types_the_depot_deals_in() -> void:
	SaveManager.save.stamped.append("unit_senior")
	var sheet := _sheet()
	assert_array(sheet._columns.keys()).is_equal(Depot.IN_SERVICE)
	for unit: String in Depot.IN_SERVICE:
		var hired := unit in ["field_associate", "senior_asset"]
		assert_bool(sheet._columns[unit].visible).override_failure_message(unit).is_equal(hired)
		assert_bool((sheet.get_node("Things/" + unit) as Node3D).visible).override_failure_message(unit).is_equal(hired)
	# Hired ones fill the slots from the left, in depot order.
	assert_float(sheet._columns["senior_asset"].position.x).is_equal(DepotSheet.COLUMN_LEFT + DepotSheet.COLUMN_WIDTH + DepotSheet.COLUMN_GAP)


func test_with_every_unit_hired_the_columns_stay_full_size_across_the_top_above_the_research() -> void:
	SaveManager.save.stamped.append_array(["unit_charge", "unit_senior", "unit_pult", "unit_courier"])
	var sheet := _sheet()
	var head := (sheet.get_node("Page/Sheet/ResearchHead") as Control).position
	for unit: String in Depot.IN_SERVICE:
		var column: Control = sheet._columns[unit]
		assert_vector(column.scale).override_failure_message(unit).is_equal(Vector2.ONE)
		assert_float(column.size.x).is_equal(DepotSheet.COLUMN_WIDTH)
		assert_float(column.position.y + column.size.y).override_failure_message(unit).is_less(head.y)
	var last: Control = sheet._columns["courier"]
	assert_float(last.position.x + last.size.x).is_less_equal(MapSheet.SIZE.x * MapSheet.PIXELS_PER_METRE - DepotSheet.COLUMN_LEFT)
	var figure := sheet.get_node("Things/courier") as Node3D
	assert_vector(sheet.pixel_at(figure.global_position)).is_equal_approx(sheet._stage("courier"), Vector2.ONE * 0.5)
	for unit: String in Depot.IN_SERVICE:  # Big ones are printed smaller: none spills onto its HIRE AND TRAIN button.
		var model := sheet.get_node("Things/%s/Model" % unit) as VisualInstance3D
		var box := ((sheet.get_node("Things") as Node3D).global_transform.affine_inverse() * model.global_transform) * model.get_aabb()
		assert_float(maxf(box.size.x, box.size.z)).override_failure_message(unit).is_less_equal(DepotSheet.FIGURE_FOOT + 0.001)


func test_the_research_area_spans_the_sheet_below_the_columns_left_of_the_title_block() -> void:
	var sheet := _sheet()
	var tree := sheet.get_node("Page/Sheet/Tree") as Control
	var title := (sheet.get_node("Page/Sheet/Title") as Control).position
	assert_float(tree.position.x).is_equal(DepotSheet.COLUMN_LEFT)
	assert_float(tree.position.x + tree.size.x).is_less_equal(title.x)
	assert_float(tree.size.x).is_greater(MapSheet.SIZE.x * MapSheet.PIXELS_PER_METRE * 0.6)


func test_the_general_programme_holds_the_four_war_chains_off_its_department_paid_in_findings() -> void:
	var chains := {war_time_ = 3, war_training_ = 4, war_cap_ = 5, war_retreat_ = 5}  # With chapter 4's steps.
	for prefix: String in chains:
		var parent := "dept_general"
		var price := 0
		for step in range(1, int(chains[prefix]) + 1):
			var node := DepotResearch.node_data("%s%d" % [prefix, step])
			assert_str(node.parent).override_failure_message(node.id).is_equal(parent)
			assert_int(node.price).override_failure_message(node.id).is_greater(price)
			assert_str(UpgradeTree.currency_of(node)).override_failure_message(node.id).is_equal("findings")
			parent = node.id
			price = node.price
		assert_dict(DepotResearch.node_data("%s%d" % [prefix, int(chains[prefix]) + 1])).is_empty()
	var general: Vector2 = DepotResearch.node_data("dept_general").at
	assert_float(general.y).is_less(0.0)  # Above the hub...
	for unit: String in Depot.IN_SERVICE:  # ...the units' plates below it.
		assert_float(DepotResearch.node_data(DepotResearch.dept_of(unit)).at.y).is_greater(0.0)
	for node: Dictionary in DepotResearch.NODES:
		if DepotResearch.is_general(node.id):
			assert_float(node.at.y).override_failure_message(node.id).is_less(0.1)


func test_the_general_programme_shows_with_the_war_card_and_exit_interviews_need_the_withdrawal_protocol() -> void:
	var save := SaveManager.save
	save.findings = 100000000
	assert_bool(DepotResearch.is_shown("war_time_1", save)).is_true()
	save.stamped.erase("war_mode")
	assert_bool(DepotResearch.is_shown("war_time_1", save)).is_false()
	assert_bool(DepotResearch.is_shown("dept_general", save)).is_false()
	save.stamped.append("war_mode")
	assert_str(DepotResearch.locked_by("war_retreat_1", save)).is_equal("retreat")
	assert_str(DepotResearch.requirement("war_retreat_1", save)[0]).is_equal("LOCKED")
	assert_bool(DepotResearch.buy("war_retreat_1", save)).is_false()
	save.stamped.append("retreat")
	assert_bool(DepotResearch.buy("war_retreat_1", save)).is_true()


func test_buying_a_general_node_pays_findings_into_tree_bought_and_war_rules_feel_it() -> void:
	var save := SaveManager.save
	save.coins = 100000000
	save.findings = 100000000
	save.stock = 100000  # FIELD HEADCOUNT takes cabbages too.
	save.stamped.append("bigger_armies")  # FIELD HEADCOUNT waits for it.
	var cap := WarRules.army_cap(save)
	var fight := WarRules.fight_seconds(save)
	var sheet := _sheet()
	var tree := sheet.get_node("Page/Sheet/Tree") as UpgradeTree
	tree._holding = "war_cap_1"
	tree._process(UpgradeTree.HOLD_TIME + 0.01)
	assert_bool(save.tree_bought.has("war_cap_1")).is_true()
	assert_int(save.findings).is_equal(100000000 - DepotResearch.price_of("war_cap_1", save))
	assert_int(save.stock).is_equal(100000 - 25000)
	assert_int(save.coins).is_equal(100000000)  # The GENERAL programme never takes coins.
	assert_int(WarRules.army_cap(save)).is_equal(cap + WarRules.NODE_CAP)
	assert_bool(DepotResearch.buy("war_time_1", save)).is_true()
	assert_float(WarRules.fight_seconds(save)).is_greater(fight)
	assert_bool(save.unit_research.is_empty()).is_true()  # Kept apart from the unit research.
	assert_bool(DepotResearch.is_bought("war_cap_1", save)).is_true()


func test_every_general_node_has_english_and_german_text_and_never_says_units() -> void:
	var german := {}
	var table := FileAccess.open("res://ressources/translations/game.csv", FileAccess.READ)
	while not table.eof_reached():
		var row := table.get_csv_line()
		if row.size() >= 3 and not row[2].is_empty():
			german[row[0]] = true
	for node: Dictionary in DepotResearch.NODES:
		if DepotResearch.is_dept(node.id) or DepotResearch.is_general(node.id):
			for text: String in [node.title, node.body]:
				assert_bool(german.has(text)).override_failure_message("%s: no German for %s" % [node.id, text]).is_true()
				assert_bool(text.to_lower().contains("unit")).override_failure_message("%s says units" % node.id).is_false()


func test_one_research_tree_holds_a_department_with_its_branch_for_every_hired_unit_and_nothing_for_the_rest() -> void:
	SaveManager.save.stamped.append_array(["unit_senior", "unit_courier"])
	var sheet := _sheet()
	var tree := sheet.get_node("Page/Sheet/Tree") as UpgradeTree
	tree._process(0.0)  # Works out what shows.
	var hired := ["field_associate", "senior_asset", "courier"]
	for unit: String in Depot.IN_SERVICE:
		var dept := DepotResearch.dept_of(unit)
		assert_bool(DepotResearch.is_dept(dept)).override_failure_message(unit).is_true()
		assert_bool(tree._shown.has(dept)).override_failure_message(unit).is_equal(unit in hired)
		for node: Dictionary in WarRules.RESEARCH:
			if node.unit == unit:
				# Chapter 4's steps wait for the CIVIL UNREST card.
				assert_bool(tree._shown.has(node.id)).override_failure_message(node.id).is_equal(unit in hired and not node.has("card"))
	assert_bool(DepotResearch.can_hold("dept_field_associate", SaveManager.save)).is_false()  # Info only.


func test_each_units_research_hangs_off_its_own_department() -> void:
	assert_int(DepotResearch.ALL.size()).is_equal(WarRules.RESEARCH.size())
	for node: Dictionary in DepotResearch.ALL:
		var rule := WarRules.research_node(node.id)
		var parent: String = rule.parent if rule.parent != "" else DepotResearch.dept_of(rule.unit)
		assert_str(node.parent).override_failure_message(node.id).is_equal(parent)
	assert_int(DepotResearch.DEPTS.size()).is_equal(Depot.IN_SERVICE.size())
	# A root is reachable as soon as its unit is hired; it never asks for its department.
	assert_bool(DepotResearch.is_reachable("fa_hp_0", SaveManager.save)).is_true()
	assert_array(DepotResearch.requirement("fa_hp_0", SaveManager.save)).is_empty()
	assert_bool(DepotResearch.is_reachable("sa_hp_0", SaveManager.save)).is_false()  # Not hired.


func test_the_research_is_an_org_chart_hub_on_top_plates_in_a_row_in_column_order_and_each_units_nodes_below_its_plate() -> void:
	var plates: Array[Vector2] = []
	for unit: String in Depot.IN_SERVICE:  # The columns' order, left to right.
		plates.append(DepotResearch.node_data(DepotResearch.dept_of(unit)).at)
	for i in plates.size():
		assert_float(plates[i].y).is_greater(0.0)  # Below the hub (the root, at 0, 0).
		assert_float(plates[i].y).is_equal(plates[0].y)  # One row.
		if i > 0:
			assert_float(plates[i].x).is_greater(plates[i - 1].x)
	var half := (plates[1].x - plates[0].x) / 2.0
	for node: Dictionary in DepotResearch.ALL:
		var plate: Vector2 = DepotResearch.node_data(DepotResearch.dept_of(DepotResearch.unit_of(node.id))).at
		assert_float(node.at.y).override_failure_message(node.id).is_greater(plate.y)
		assert_float(absf(node.at.x - plate.x)).override_failure_message(node.id).is_less(half)  # In its own slot.
		var parent: Dictionary = DepotResearch.node_data(node.parent)
		assert_float(node.at.y).override_failure_message(node.id).is_greater(parent.at.y)  # Going down.


func test_every_node_plate_and_title_fits_the_research_box_at_home_without_meeting_another_in_english_and_german() -> void:
	_assert_fits(24)  # Readable from the map camera at 720p.


func test_with_civil_unrest_the_deeper_tree_still_fits_its_box_at_home_without_titles_meeting() -> void:
	SaveManager.save.stamped.append("civil_unrest")
	_assert_fits(18)  # Zoomed out for the four extra rows (DepotSheet.UNREST_ZOOM).


## Every shown node, plate and title lies in the research box at the home zoom and meets no other,
## in English and German, with every unit hired; titles print at least `title_min` px.
func _assert_fits(title_min: int) -> void:
	SaveManager.save.stamped.append_array(["unit_charge", "unit_senior", "unit_pult", "unit_courier"])
	var sheet := _sheet()
	var tree := sheet.get_node("Page/Sheet/Tree") as UpgradeTree
	var wheel: Array = tree._wheel()
	var r: float = wheel[2]
	var title_size := UpgradeTree.title_font(r)  # As UpgradeTree._draw_node prints a node's title (before Num.home_size).
	var hits: Array[String] = []  # One assert at the end: one per pair of boxes costs seconds.
	for locale: String in GameLocales.all():
		TranslationServer.set_locale(locale)
		var boxes: Array[Rect2] = [Rect2(wheel[0] - Vector2.ONE * r * 1.1, Vector2.ONE * r * 2.2)]  # The hub.
		var ids: Array[String] = ["hub"]
		for node: Dictionary in DepotResearch.NODES:
			if not DepotResearch.is_shown(node.id, SaveManager.save):
				continue
			var at: Vector2 = wheel[0] + node.at * wheel[1]
			var own: Array[Rect2] = []
			if node.get("dept", false):
				own.append(UpgradeTree.plate(node.title, at, r))
			else:
				own.append(Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2.0))
				var shown := Num.home_size(node.title, title_size, UpgradeTree.FONT)  # A longer translation shrinks (never under Num.HOME_LEAST).
				var wide := UpgradeTree.FONT.get_string_size(tr(node.title), HORIZONTAL_ALIGNMENT_LEFT, -1, shown).x
				own.append(Rect2(at.x - wide / 2.0, at.y - r - 8.0 - shown * 0.95, wide, shown * 0.95))
			for box in own:
				if not Rect2(Vector2.ZERO, tree.size).encloses(box):
					hits.append("%s %s leaves the box" % [locale, node.id])
				for i in boxes.size():
					if boxes[i].grow(r * 0.2).intersects(box):
						hits.append("%s %s meets %s" % [locale, node.id, ids[i]])
			for box in own:
				boxes.append(box)
				ids.append(node.id)
	assert_array(hits).override_failure_message("\n".join(hits)).is_empty()
	assert_int(title_size).is_greater_equal(title_min)


func test_civil_unrest_nodes_stay_hidden_and_unbuyable_until_the_card_is_stamped() -> void:
	var save := SaveManager.save
	save.stamped.append_array(["unit_charge", "unit_senior", "unit_pult", "unit_courier"])
	save.coins = 2000000000
	save.findings = 100000000
	save.tree_bought = PackedStringArray(["war_cap_1", "war_cap_2", "war_cap_3", "war_time_1", "war_time_2", "war_time_3"])
	save.unit_research = PackedStringArray(["fa_hp_0", "fa_hp_1", "fa_speed_1", "fa_damage_1", "fa_hp_2"])
	var gated := 0
	for node: Dictionary in DepotResearch.NODES:
		if DepotResearch.card_of(node.id) != "":
			assert_str(DepotResearch.card_of(node.id)).is_equal("civil_unrest")
			assert_bool(DepotResearch.is_shown(node.id, save)).override_failure_message(node.id).is_false()
			assert_bool(DepotResearch.can_buy(node.id, save)).override_failure_message(node.id).is_false()
			gated += 1
	assert_int(gated).is_equal(27)  # Four per unit, two cap, one training, three drill, the resurvey.
	assert_bool(DepotResearch.buy("war_cap_4", save)).is_false()
	assert_bool(DepotResearch.buy("fa_hp_3", save)).is_false()
	assert_bool(DepotResearch.is_shown("war_cap_3", save)).is_true()  # Chapter 3's tree as it was.
	save.stamped.append("civil_unrest")
	for node: Dictionary in DepotResearch.NODES:
		if DepotResearch.card_of(node.id) != "":
			assert_bool(DepotResearch.is_shown(node.id, save)).override_failure_message(node.id).is_true()
	assert_bool(DepotResearch.buy("war_cap_4", save)).is_true()
	assert_bool(DepotResearch.buy("war_drill_1", save)).is_true()
	assert_bool(DepotResearch.buy("fa_hp_3", save)).is_true()
	assert_int(WarRules.army_cap(save)).is_equal(WarRules.BASE_CAP + 4 * WarRules.NODE_CAP)


func test_the_drill_chain_hangs_off_the_fight_time_chain_paid_in_findings_each_dearer() -> void:
	var parent := "war_time_3"
	var price := 0
	for step in range(1, 4):
		var node := DepotResearch.node_data("war_drill_%d" % step)
		assert_str(node.parent).is_equal(parent)
		assert_int(node.price).is_greater(price)
		assert_str(UpgradeTree.currency_of(node)).is_equal("findings")
		parent = node.id
		price = node.price
	assert_dict(DepotResearch.node_data("war_drill_4")).is_empty()


func test_the_sheet_zooms_out_to_its_unrest_view_once_civil_unrest_is_stamped() -> void:
	var sheet := _sheet()
	var tree := sheet.get_node("Page/Sheet/Tree") as UpgradeTree
	assert_float(tree.zoom_home).is_equal(DepotSheet.TREE_ZOOM)
	SaveManager.save.stamped.append("civil_unrest")
	sheet.refresh()
	assert_float(tree.zoom_home).is_equal(DepotSheet.UNREST_ZOOM)
	assert_vector(tree.hub_at).is_equal(DepotSheet.UNREST_HUB)


func test_a_unit_with_research_it_can_buy_carries_a_mark_on_its_column() -> void:
	SaveManager.save.stamped.append("unit_senior")
	SaveManager.save.coins = DepotResearch.price_of("fa_hp_0", SaveManager.save)  # Field associate research is paid in coins.
	SaveManager.save.unit_research.append_array(["sa_hp_0", "sa_hp_1", "sa_damage_1", "sa_speed_1", "sa_hp_2"])
	var sheet := _sheet()
	assert_bool(DepotSheet.has_news(SaveManager.save, "field_associate")).is_true()
	assert_bool(sheet._columns["field_associate"].get_node("News").visible).is_true()
	assert_bool(sheet._columns["senior_asset"].get_node("News").visible).is_false()  # All approved.
	SaveManager.save.coins = 0
	sheet._process(0.0)
	assert_bool(sheet._columns["field_associate"].get_node("News").visible).is_false()


func test_every_column_word_fits_its_box_in_every_language_and_short_ones_keep_the_full_size() -> void:
	SaveManager.save.stamped.append_array(["unit_charge", "unit_senior", "unit_pult", "unit_courier"])
	SaveManager.save.army = {field_associate = WarRules.army_cap(SaveManager.save)}  # The longest note.
	var sheet := _sheet()
	assert_int((sheet._columns["courier"].get_node("Name") as Label).get_theme_font_size(&"font_size")).is_equal(54)
	for locale: String in GameLocales.all():
		TranslationServer.set_locale(locale)
		sheet.refresh()
		for unit: String in Depot.IN_SERVICE:
			for path: String in ["Name", "Hire/Word", "Note"]:
				var label := sheet._columns[unit].get_node(path) as Label
				var size := label.get_theme_font_size(&"font_size")
				assert_bool(DepotSheet.fits(label, size)).override_failure_message("%s %s %s" % [locale, unit, path]).is_true()
				assert_int(size).override_failure_message("%s %s %s" % [locale, unit, path]).is_greater(DepotSheet.MIN_FIT)
			for plate: String in PLATES:  # Icon and number stay inside their plate.
				var row := sheet._columns[unit].get_node(plate + "/Row") as Control
				assert_float(row.get_combined_minimum_size().x).override_failure_message("%s %s %s" % [locale, unit, plate]) \
						.is_less_equal((sheet._columns[unit].get_node(plate) as Control).size.x - 16.0)
			# A long name must not stretch its box into the next column (it did in German: the label grew).
			var title := sheet._columns[unit].get_node("Name") as Label
			assert_float(title.size.x).override_failure_message("%s %s" % [locale, unit]).is_equal(DepotSheet.COLUMN_WIDTH)


func test_a_senior_asset_is_refused_when_only_one_place_is_left() -> void:
	SaveManager.save.stamped.append("unit_senior")
	SaveManager.save.army = {field_associate = 2}
	assert_str(DepotSheet.refusal(SaveManager.save, "senior_asset")).is_equal("STAFF AT CAPACITY")
	assert_str(DepotSheet.refusal(SaveManager.save, "field_associate")).is_equal("")


func test_the_columns_figure_stands_on_its_stage_and_the_plates_print_its_stats() -> void:
	SaveManager.save.unit_research.append("fa_hp_1")
	var sheet := _sheet()
	var column: Control = sheet._columns["field_associate"]
	var figure := sheet.get_node("Things/field_associate") as Node3D
	var stage: Vector2 = column.position + (column.get_node("Stage") as Control).position
	assert_vector(sheet.pixel_at(figure.global_position)).is_equal_approx(stage, Vector2.ONE * 0.5)
	var stats := WarRules.unit_stats(SaveManager.save, "field_associate")
	assert_str((column.get_node("Hp/Row/Text") as Label).text).is_equal(str(roundi(stats.hp)))


func test_every_unit_shows_its_hp_damage_speed_and_staff_places_as_an_icon_and_a_number() -> void:
	SaveManager.save.stamped.append_array(["unit_charge", "unit_senior", "unit_pult", "unit_courier"])
	var sheet := _sheet()
	for unit: String in Depot.IN_SERVICE:
		var stats := WarRules.unit_stats(SaveManager.save, unit)
		var shown := {Hp = str(roundi(stats.hp)), Damage = str(roundi(stats.damage)), Speed = Num.dec(stats.speed, 1),
				Staff = str(WarRules.unit_space(unit))}
		for plate: String in PLATES:
			var icon := sheet._columns[unit].get_node(plate + "/Row/Icon") as TextureRect
			assert_object(icon.texture).override_failure_message("%s %s" % [unit, plate]).is_not_null()
			assert_str((sheet._columns[unit].get_node(plate + "/Row/Text") as Label).text) \
					.override_failure_message("%s %s" % [unit, plate]).is_equal(shown[plate])


func test_the_staff_plate_counts_the_places_a_unit_takes_under_the_cap() -> void:
	SaveManager.save.stamped.append_array(["unit_charge", "unit_senior", "unit_pult", "unit_courier"])
	var sheet := _sheet()
	assert_str((sheet._columns["field_associate"].get_node("Staff/Row/Text") as Label).text).is_equal("1")
	assert_str((sheet._columns["senior_asset"].get_node("Staff/Row/Text") as Label).text).is_equal("2")
	assert_str((sheet._columns["pult_crew"].get_node("Staff/Row/Text") as Label).text).is_equal("2")


func test_research_is_bought_on_the_shared_upgrade_tree_by_holding_parent_first_in_its_units_currency() -> void:
	SaveManager.save.coins = 1000000
	var sheet := _sheet()
	var tree := sheet.get_node("Page/Sheet/Tree") as UpgradeTree
	assert_object(tree.rules).is_same(DepotResearch)
	var coins := SaveManager.save.coins
	assert_bool(DepotResearch.can_hold("fa_hp_1", SaveManager.save)).is_false()  # Its parent first.
	tree._holding = "fa_hp_0"
	tree._process(UpgradeTree.HOLD_TIME + 0.01)
	assert_bool(SaveManager.save.unit_research.has("fa_hp_0")).is_true()
	assert_int(SaveManager.save.coins).is_equal(coins - DepotResearch.price_of("fa_hp_0", SaveManager.save))
	assert_bool((tree.get_node("Approved") as AudioStreamPlayer).playing).is_true()
	assert_bool(DepotResearch.can_hold("fa_hp_1", SaveManager.save)).is_true()


func test_short_of_its_currency_a_research_node_cannot_be_bought() -> void:
	SaveManager.save.coins = DepotResearch.price_of("fa_hp_0", SaveManager.save) - 1
	SaveManager.save.findings = 1000000000
	assert_bool(DepotResearch.buy("fa_hp_0", SaveManager.save)).is_false()
	assert_bool(SaveManager.save.unit_research.is_empty()).is_true()


func test_the_column_starts_top_left_and_the_title_block_bottom_right_carries_the_form_and_headcount() -> void:
	var sheet := _sheet()
	var column := sheet._columns["field_associate"]
	assert_float(column.position.x).is_equal(DepotSheet.COLUMN_LEFT)
	assert_float(DepotSheet.COLUMN_LEFT).is_less(200.0)  # A paper margin, not a gap.
	assert_float(column.position.y).is_less(200.0)  # Nothing above the column.
	for part: String in ["Title", "FormLine", "StaffBlock", "StaffNote"]:
		var label := sheet.get_node("Page/Sheet/" + part) as Control
		assert_bool(Rect2(2490, 840, 600, 880).encloses(Rect2(label.position, label.size))).override_failure_message(part).is_true()


func test_the_title_block_stands_beside_the_programme_as_tall_as_it() -> void:
	var sheet := _sheet()
	var head := sheet.get_node("Page/Sheet/ResearchHead") as Control
	var tree := sheet.get_node("Page/Sheet/Tree") as Control
	var title := sheet.get_node("Page/Sheet/Title") as Control
	var note := sheet.get_node("Page/Sheet/StaffNote") as Control
	assert_float(title.position.y).is_equal_approx(head.position.y, 30.0)  # Tops level...
	assert_float(note.position.y + note.size.y).is_equal_approx(tree.position.y + tree.size.y, 30.0)  # ...bottoms level.
	assert_float(tree.position.x + tree.size.x).is_less(title.position.x)  # Side by side.
	for locale: String in GameLocales.all():
		TranslationServer.set_locale(locale)
		SaveManager.save.army = {field_associate = 10}
		sheet.refresh()
		for part: String in ["StaffWord", "Staff"]:
			var staff := sheet.get_node("Page/Sheet/StaffBlock/" + part) as Label
			assert_bool(DepotSheet.fits(staff, staff.get_theme_font_size(&"font_size"))).override_failure_message(locale + " " + part).is_true()


func test_the_staff_block_shows_the_staff_pictogram_the_word_and_the_count_as_three_centred_lines_in_every_language() -> void:
	SaveManager.save.army = {field_associate = 2}
	var sheet := _sheet()
	var block := sheet.get_node("Page/Sheet/StaffBlock") as Control
	var icon := block.get_node("StaffIcon") as TextureRect
	var word := block.get_node("StaffWord") as Label
	var count := block.get_node("Staff") as Label
	await get_tree().process_frame  # The block lays its lines out.
	assert_str(count.text).is_equal("2 / %d" % WarRules.army_cap(SaveManager.save))
	assert_str(word.text).is_equal("STAFF")
	assert_str(icon.texture.resource_path).is_equal("res://assets/sprites/icons/staff_icon.svg")  # The staff pictogram...
	assert_that(icon.modulate).is_equal(word.get_theme_color(&"font_color"))  # ...in the word's ink.
	assert_float(icon.position.y).is_less(word.position.y)  # Glyph, then word, then count...
	assert_float(word.position.y).is_less(count.position.y)
	var middle := block.size.x / 2.0
	for line: Control in [icon, word, count]:  # ...each centred in the block.
		assert_float(line.position.x + line.size.x / 2.0).is_equal_approx(middle, 1.0)
	for label: Label in [word, count]:
		assert_int(label.horizontal_alignment).is_equal(HORIZONTAL_ALIGNMENT_CENTER)
	var note := sheet.get_node("Page/Sheet/StaffNote") as Label
	assert_int(note.horizontal_alignment).is_equal(HORIZONTAL_ALIGNMENT_CENTER)
	assert_float(block.position.y + block.size.y).is_less_equal(note.position.y)  # The footnote under it.
	for locale: String in GameLocales.all():
		TranslationServer.set_locale(locale)
		sheet.refresh()
		assert_bool(DepotSheet.fits(word, word.get_theme_font_size(&"font_size"))).override_failure_message(locale).is_true()


func test_hovering_the_figure_lifts_it_and_leaving_settles_it_back() -> void:
	var sheet := _sheet()
	var figure := sheet.get_node("Things/field_associate") as Node3D
	var spot := sheet.spot_at(sheet._stage("field_associate"))
	assert_str(spot).is_equal(&"figure:field_associate")
	sheet.hover(spot)
	sheet._turning["field_associate"].custom_step(10.0)
	assert_float(figure.position.y).is_equal_approx(DepotSheet.FIGURE_LIFT, 0.0001)
	sheet.hover(&"")
	sheet._turning["field_associate"].custom_step(10.0)
	assert_float(figure.position.y).is_equal_approx(0.0, 0.0001)
	assert_vector(figure.rotation).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.0001)


func test_the_ready_figures_are_counted_big_right_under_the_figure() -> void:
	SaveManager.save.army = {field_associate = 3}
	var sheet := _sheet()
	var count := sheet._columns["field_associate"].get_node("Ready") as Label
	assert_str(count.text).is_equal("3×")
	var stage := (sheet._columns["field_associate"].get_node("Stage") as Control).position
	assert_float(count.position.y).is_greater(stage.y)  # Below the figure's foot...
	assert_float(count.position.x + count.size.x / 2.0).is_equal_approx(stage.x, 1.0)  # ...and centred under it.


func test_the_price_under_the_button_is_the_cabbage_icon_and_the_number() -> void:
	var sheet := _sheet()
	var price := sheet._columns["field_associate"].get_node("Price")
	assert_object((price.get_node("Icon") as TextureRect).texture).is_equal(load("res://assets/sprites/icons/cabbage_icon.svg"))
	assert_str((price.get_node("Amount") as Label).text).is_equal(Num.text(WarRules.unit_cabbage_price("field_associate")))


func test_the_price_under_the_button_and_its_hint_rise_with_the_units_research() -> void:
	SaveManager.save.stamped.append("unit_senior")
	SaveManager.save.unit_research = PackedStringArray(["sa_hp_0", "sa_hp_1"])
	var sheet := _sheet()
	sheet.refresh()
	assert_str((sheet._columns["senior_asset"].get_node("Price/Amount") as Label).text).is_equal("7K")
	assert_str(sheet.hint(StringName(DepotSheet.BUY + "senior_asset"))).contains(": 7K cabbages,")


func test_hiring_after_research_takes_the_raised_price_from_the_store() -> void:
	SaveManager.save.unit_research = PackedStringArray(["fa_hp_0"])
	var sheet := _sheet()
	assert_bool(sheet.requisition("field_associate")).is_true()
	assert_int(SaveManager.save.stock).is_equal(50000 - 1200)


func test_a_trainee_waiting_behind_another_units_shows_no_seconds_and_an_empty_bar() -> void:
	SaveManager.save.stamped.append("unit_senior")
	var sheet := _sheet()
	sheet.requisition("field_associate")
	sheet.requisition("senior_asset")
	sheet._process(0.0)
	var column: Control = sheet._columns["senior_asset"]
	assert_int(DepotSheet.seconds_left(SaveManager.save, "senior_asset")).is_equal(-1)
	assert_bool((column.get_node("Left") as Label).visible).is_false()
	assert_float((column.get_node("Line/Fill") as Control).size.x).is_equal(0.0)
	assert_float(DepotSheet.bar_fill(94.0, 5.0, 2.0)).is_equal(84.0)  # Never past the track.


func test_hovering_the_plus_mark_on_a_column_says_development_is_available() -> void:
	SaveManager.save.coins = 1000000  # CARDBOARD VEST is covered (field associate research is paid in coins).
	var sheet := _sheet()
	var news := sheet._columns["field_associate"].get_node("News") as Control
	assert_bool(news.visible).is_true()
	var spot := sheet.spot_at(sheet._art_rect(news).get_center())
	assert_str(spot).is_equal(&"news:field_associate")
	assert_str(sheet.hint(spot)).is_equal("You can pay for at least one upgrade below.")
	assert_bool(sheet.spot_box(spot).is_equal_approx(sheet._art_rect(news))).is_true()  # The slip lies beside the mark.


func test_the_hire_hint_lies_beside_its_own_columns_button_and_trainee_bar() -> void:
	SaveManager.save.stamped.append_array(["unit_charge", "unit_senior", "unit_pult", "unit_courier"])
	var sheet := _sheet()
	for unit: String in Depot.IN_SERVICE:
		var box := sheet.spot_box(StringName("buy:" + unit))
		var column: Control = sheet._columns[unit]
		for part: String in ["Hire", "Line", "Note"]:
			assert_bool(box.encloses(sheet._art_rect(column.get_node(part)))).override_failure_message(unit + " " + part).is_true()


func test_hovering_the_grey_trainee_says_when_it_is_ready_and_how_many_wait_behind_it() -> void:
	var sheet := _sheet()
	for i in 3:
		sheet.requisition("field_associate")
	var save := SaveManager.save
	save.army_training[0].left = 7.0
	sheet._process(0.0)
	var column: Control = sheet._columns["field_associate"]
	var at: Vector2 = column.position + (column.get_node("Trainee") as Control).position + Vector2(0.0, -40.0)
	var spot := sheet.spot_at(at)
	assert_str(spot).is_equal(&"trainee:field_associate")
	assert_str(sheet.hint(spot)).is_equal("IN TRAINING. Available for deployment in 7 s. 2 more awaiting induction.")
	assert_bool(sheet.spot_box(spot).encloses(sheet._art_rect(column.get_node("Line")))).is_true()  # The slip clears the bar.
	save.army_training.clear()
	assert_str(sheet.spot_at(at)).is_not_equal(&"trainee:field_associate")  # Nobody training: nothing to hover.



func test_a_unit_hired_while_the_sheet_lies_open_shows_its_figure_with_its_column() -> void:
	var sheet := _sheet()
	assert_bool((sheet.get_node("Things/senior_asset") as Node3D).visible).is_false()
	SaveManager.save.stamped.append("unit_senior")
	sheet.refresh()
	assert_bool(sheet._columns["senior_asset"].visible).is_true()
	assert_bool((sheet.get_node("Things/senior_asset") as Node3D).visible).is_true()


func test_a_training_node_bought_mid_training_keeps_the_trainees_bar_where_it_was() -> void:
	var save := SaveManager.save
	assert_bool(WarRules.buy(save, "field_associate")).is_true()
	save.army_training[0].left = WarRules.training_seconds(save, "field_associate") / 2.0
	save.tree_bought.append("war_training_1")
	assert_array(DepotSheet.training_of(save, "field_associate")).is_equal([0.5])


## The art pixel in the middle of `unit`'s trash circle.
func _bin(sheet: DepotSheet, unit := "field_associate") -> Vector2:
	return sheet._art_rect(sheet._columns[unit].get_node("Dismiss")).get_center()


func test_holding_the_trash_circle_dismisses_one_figure_and_letting_go_early_dismisses_nobody() -> void:
	SaveManager.save.army = {field_associate = 2}
	var sheet := _sheet()
	var spot := sheet.spot_at(_bin(sheet))
	assert_str(spot).is_equal(&"dismiss:field_associate")
	assert_str(sheet.hint(spot)).contains("Hold to dismiss one field associate")
	sheet.hover(spot)
	sheet.press(spot)
	sheet._process(UpgradeTree.HOLD_TIME * 0.5)
	assert_float((sheet._columns["field_associate"].get_node("Dismiss/Fill") as Control).scale.x).is_equal_approx(0.5, 0.01)
	sheet.release(spot)
	sheet._process(UpgradeTree.HOLD_TIME)
	assert_int(int(SaveManager.save.army.field_associate)).is_equal(2)
	sheet.press(spot)
	sheet._process(UpgradeTree.HOLD_TIME + 0.01)
	assert_int(int(SaveManager.save.army.field_associate)).is_equal(1)
	assert_bool((sheet.get_node("Dismiss") as SoundCue).playing).is_true()
	assert_str((sheet._columns["field_associate"].get_node("Ready") as Label).text).is_equal("1×")


func test_the_trash_circle_darkens_and_swells_under_the_mouse_and_stays_where_it_is() -> void:
	SaveManager.save.army = {field_associate = 1}
	var sheet := _sheet()
	var bin := sheet._columns["field_associate"].get_node("Dismiss") as Control
	var middle := _bin(sheet)
	sheet.hover(sheet.spot_at(middle))
	assert_object(bin.self_modulate).is_equal(DepotSheet.DISMISS_INK)
	await get_tree().create_timer(DepotSheet.FIGURE_TIME + 0.1).timeout
	assert_float(bin.scale.x).is_equal_approx(DepotSheet.DISMISS_HOVER, 0.01)
	assert_vector(_bin(sheet)).is_equal_approx(middle, Vector2.ONE * 0.5)  # Its hit circle does not drift as it swells.
	assert_str(sheet.spot_at(middle)).is_equal(&"dismiss:field_associate")
	sheet.hover(&"")
	assert_object(bin.self_modulate).is_equal(Color.WHITE)
	await get_tree().create_timer(DepotSheet.FIGURE_TIME + 0.1).timeout
	assert_float(bin.scale.x).is_equal_approx(1.0, 0.01)


func test_sliding_off_the_trash_circle_mid_hold_dismisses_nobody() -> void:
	SaveManager.save.army = {field_associate = 1}
	var sheet := _sheet()
	var spot := sheet.spot_at(_bin(sheet))
	sheet.hover(spot)
	sheet.press(spot)
	sheet._process(UpgradeTree.HOLD_TIME * 0.5)
	sheet.hover(&"")
	sheet._process(UpgradeTree.HOLD_TIME)
	assert_int(int(SaveManager.save.army.field_associate)).is_equal(1)


func test_the_trash_circle_is_faint_and_dismisses_nobody_while_there_is_nobody_to_dismiss() -> void:
	var sheet := _sheet()
	var spot := sheet.spot_at(_bin(sheet))
	assert_float((sheet._columns["field_associate"].get_node("Dismiss") as Control).modulate.a).is_equal_approx(DepotSheet.DISMISS_FAINT, 0.001)
	assert_str(sheet.hint(spot)).is_equal("Nobody to dismiss.")
	sheet.press(spot)
	assert_bool((sheet.get_node("Jam") as SoundCue).playing).is_true()
	assert_str(sheet._holding).is_empty()
	SaveManager.save.army = {field_associate = 1}
	sheet.refresh()
	assert_float((sheet._columns["field_associate"].get_node("Dismiss") as Control).modulate.a).is_equal(1.0)


func test_hovering_a_unit_shows_its_personnel_file_as_a_plain_hint_slip_beside_its_column() -> void:
	var sheet := _sheet()
	var plate := sheet._art_rect(sheet._columns["field_associate"].get_node("Hp")).get_center()
	var spot := sheet.spot_at(plate)
	assert_str(spot).is_equal(&"figure:field_associate")  # The column counts, not just the figure.
	assert_str(sheet.hint(spot)).starts_with("FIELD ASSOCIATE. ").contains(DepotSheet.FILES["field_associate"][0])
	assert_bool(sheet.spot_box(spot).has_point(plate)).is_true()  # The slip lies beside the column.
	assert_object(sheet.get_node_or_null("Note")).is_null()  # No paper card over the screen.


func test_every_personnel_file_has_english_and_german_text_and_never_says_units() -> void:
	var german := {}
	var table := FileAccess.open("res://ressources/translations/game.csv", FileAccess.READ)
	while not table.eof_reached():
		var row := table.get_csv_line()
		if row.size() >= 3 and not row[2].is_empty():
			german[row[0]] = true
	for unit in Depot.IN_SERVICE:
		var said: Array = DepotSheet.FILES[unit]
		for text: String in said + [DepotSheet.NAMES[unit]]:
			assert_bool(german.has(text)).override_failure_message("%s: no German for %s" % [unit, text]).is_true()
			assert_bool(text.to_lower().contains("units")).override_failure_message("%s says units" % unit).is_false()


func test_every_personnel_file_is_two_short_sentences_in_english_and_german() -> void:
	var german := {}
	var table := FileAccess.open("res://ressources/translations/game.csv", FileAccess.READ)
	while not table.eof_reached():
		var row := table.get_csv_line()
		if row.size() >= 3:
			german[row[0]] = row[2]
	for unit in Depot.IN_SERVICE:
		var said: Array = DepotSheet.FILES[unit]
		assert_int(said.size()).is_equal(2)  # What it is, what it is best for.
		for language in ["en", "de"]:
			var lines: Array = said if language == "en" else said.map(func(s: String) -> String: return german.get(s, ""))
			var text := " ".join(lines)
			assert_int(text.length()).override_failure_message("%s (%s) runs %d chars" % [unit, language, text.length()]).is_less_equal(160)
			for line: String in lines:
				assert_bool(line.ends_with(".") and not line.trim_suffix(".").contains(". ")) \
						.override_failure_message("%s (%s): not one sentence: %s" % [unit, language, line]).is_true()


func test_a_second_refusal_mid_blink_leaves_no_button_or_note_red() -> void:
	SaveManager.save.stamped.append("unit_courier")
	SaveManager.save.army = {field_associate = WarRules.army_cap(SaveManager.save)}
	var sheet := _sheet()
	var ink := (sheet._columns["field_associate"].get_node("Note") as Label).get_theme_color(&"font_color")
	sheet.requisition("field_associate")
	sheet._blinking.custom_step(0.01)  # On red.
	assert_that((sheet._columns["field_associate"].get_node("Hire") as Control).modulate).is_not_equal(Color.WHITE)
	sheet.requisition("field_associate")  # A double click.
	sheet._blinking.custom_step(0.01)
	sheet.requisition("courier")  # Then the next column.
	sheet._blinking.custom_step(10.0)
	for unit: String in ["field_associate", "courier"]:
		assert_that((sheet._columns[unit].get_node("Hire") as Control).modulate).is_equal(Color.WHITE)
		assert_that((sheet._columns[unit].get_node("Note") as Label).get_theme_color(&"font_color")).is_equal(ink)


func test_a_depot_put_away_mid_blink_opens_again_with_no_red_button() -> void:
	SaveManager.save.army = {field_associate = WarRules.army_cap(SaveManager.save)}
	var sheet := _sheet()
	sheet.requisition("field_associate")
	sheet._blinking.custom_step(0.01)
	sheet.hide()
	sheet.show()
	assert_that((sheet._columns["field_associate"].get_node("Hire") as Control).modulate).is_equal(Color.WHITE)
