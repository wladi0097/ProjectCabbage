extends GdUnitTestSuite

const Events := preload("res://globalScripts/game_events.gd")
const MapTally := preload("res://entities/map_table/props/map_tally.gd")
const SCENE := "res://entities/map_table/props/map_tally.tscn"
const WINDOWS := ["Coins", "Cabbages", "Findings", "Farms"]

var _real_save: SaveGame


var _locale: String


func before_test() -> void:
	_real_save = SaveManager.save
	SaveManager.save = _chapter_3()
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")


func after_test() -> void:
	SaveManager.save = _real_save
	FarmTv.away = false
	TranslationServer.set_locale(_locale)


func _chapter_3() -> SaveGame:
	var save := SaveGame.new()
	save.stamped = PackedStringArray([SaveGame.DESK_CARD, "consolidation"])
	save.coin_limit = 200000  # The cash holding card: the purse is not full.
	save.coins = 84250
	save.storage_cap = 2000
	save.stock = 1250
	save.findings = 3120
	return save


func _tally() -> MapTally:
	var tally: MapTally = auto_free(load(SCENE).instantiate())
	add_child(tally)
	return tally


func _shown(tally: MapTally) -> Array:
	return WINDOWS.map(func(window: String) -> String: return (tally.get_node("Windows/" + window) as Label3D).text)


func test_the_tally_shows_coins_cabbages_research_and_farms() -> void:
	var save := SaveManager.save
	save.farms_owned = PackedStringArray(["K-1", "K-2"])
	assert_array(Array(MapTally.readout(save))).is_equal(["84.2K", "1.2K", "3.1K", "2/24"])
	assert_array(_shown(_tally())).is_equal(["84.2K", "1.2K", "3.1K", "2/24"])


func test_the_tally_prints_its_numbers_as_the_price_tags_and_the_field_line_do() -> void:
	var save := SaveManager.save
	save.coins = 5400000
	save.findings = 100000
	var texts := MapTally.readout(save)
	assert_str(texts[0]).is_equal(Num.text(5400000)).is_equal("5.4M")
	assert_str(texts[2]).is_equal("100K")
	assert_str(texts[3]).is_equal(FieldLine.count_text(0, Events.FARMS))


func test_the_tally_changes_when_a_farm_is_bought() -> void:
	var tally := _tally()
	tally.live = true
	var left: int = SaveManager.save.coins - FarmRegister.asking(SaveManager.save, &"K-2").coins
	assert_bool(FarmRegister.buy(SaveManager.save, &"K-2")).is_true()
	tally.show_save(SaveManager.save)
	tally._coins._roll.custom_step(0.05)
	tally.show_save(SaveManager.save)
	tally._coins._roll.custom_step(1.0)
	tally.show_save(SaveManager.save)
	assert_array(_shown(tally)).is_equal([Num.text(left), "1.2K", "3.1K", "1/24"])
	# What the farm cost (coins only) and the farm itself flick over; what it did not touch stays still.
	assert_array([0, 1, 2, 3].map(tally.flicking)).is_equal([true, false, false, true])


func test_a_window_that_flicks_over_comes_up_dim_and_ends_at_its_full_height_in_its_own_colour() -> void:
	var tally := _tally()
	var cabbages := tally.get_node("Windows/Cabbages") as Label3D
	var ink := cabbages.modulate
	tally.live = true
	SaveManager.save.stock = 900
	tally.show_save(SaveManager.save)
	tally._flicks[1].custom_step(0.01)
	assert_float(cabbages.scale.y).is_less(0.7)
	assert_float(cabbages.modulate.g).is_less(ink.g * 0.5)
	assert_float(cabbages.modulate.g).is_greater(cabbages.modulate.r)
	tally._flicks[1].custom_step(1.0)
	assert_float(cabbages.scale.y).is_equal_approx(1.0, 0.001)
	assert_bool(cabbages.modulate.is_equal_approx(ink)).is_true()


func test_a_number_that_ticks_all_the_time_flicks_once_and_then_changes_quietly() -> void:
	var tally := _tally()
	tally.live = true
	SaveManager.save.stock = 249
	tally.show_save(SaveManager.save)
	tally._flicks[1].custom_step(1.0)
	SaveManager.save.stock = 248
	tally.show_save(SaveManager.save)
	assert_array(_shown(tally)).contains(["248"])
	assert_bool(tally.flicking(1)).is_false()
	assert_bool(MapTally.rested(MapTally.REST)).is_true()
	assert_bool(MapTally.rested(0.5)).is_false()


func test_at_the_map_the_coins_roll_down_to_what_a_purchase_left_instead_of_jumping() -> void:
	var tally := _tally()
	tally.live = true
	SaveManager.save.coins = 24250
	tally.show_save(SaveManager.save)
	tally._coins._roll.custom_step(0.1)
	tally.show_save(SaveManager.save)
	var midway := tally._coins.value()
	assert_int(midway).is_less(84250).is_greater(24250)
	assert_str((tally.get_node("Windows/Coins") as Label3D).text).is_equal(Num.text(midway))
	tally._coins._roll.custom_step(1.0)
	tally.show_save(SaveManager.save)
	assert_str((tally.get_node("Windows/Coins") as Label3D).text).is_equal("24.2K")


func test_away_from_the_map_the_tally_follows_the_save_without_flicking() -> void:
	var tally := _tally()
	SaveManager.save.coins = 500
	tally._process(0.0)
	assert_array(_shown(tally)).is_equal(["500", "1.2K", "3.1K", "0/24"])
	assert_bool(tally.flicking(0)).is_false()


func test_only_the_cabbage_window_is_green_and_only_the_research_window_is_cyan() -> void:
	var tally := _tally()
	var ink := func(window: String) -> Color: return (tally.get_node("Windows/" + window) as Label3D).modulate
	assert_float(ink.call("Cabbages").g).is_greater(ink.call("Cabbages").r + 0.3)
	assert_float(ink.call("Cabbages").g).is_greater(ink.call("Cabbages").b + 0.3)
	assert_float(ink.call("Findings").b).is_greater(ink.call("Findings").r + 0.3)
	for plain: String in ["Coins", "Farms"]:
		assert_float(ink.call(plain).s).is_less(0.2)


func test_the_tally_is_hidden_until_the_map_table_is_unlocked() -> void:
	SaveManager.save = SaveGame.new()
	SaveManager.save.stamped.append(MapTable.TALLY_CARD)  # Its card alone does not show it.
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	var table: MapTable = auto_free(load("res://entities/map_table/map_table.tscn").instantiate())
	add_child(table)
	var tally := table.get_node("Tally") as MapTally
	assert_bool(tally.is_visible_in_tree()).is_false()
	SaveManager.save.stamped.append("consolidation")
	table._process(0.0)
	assert_bool(tally.is_visible_in_tree()).is_true()


func test_the_tally_flicks_only_while_the_camera_is_at_the_map() -> void:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	var table: MapTable = auto_free(load("res://entities/map_table/map_table.tscn").instantiate())
	add_child(table)
	var tally := table.get_node("Tally") as MapTally
	assert_bool(tally.live).is_false()
	table.go_to_map()
	table._pan_tween.custom_step(10.0)
	assert_bool(tally.live).is_true()
	table.back_to_desk()
	table._pan_tween.custom_step(10.0)
	assert_bool(tally.live).is_false()


func test_a_window_at_its_limit_turns_red_and_flicks_over_and_turns_back_under_it() -> void:
	var tally := _tally()
	var save := SaveManager.save
	var coins := tally.get_node("Windows/Coins") as Label3D
	var ink := coins.modulate
	tally.live = true
	save.coins = save.coin_limit
	assert_array(MapTally.at_limit(save)).is_equal([true, false, false, false])
	tally.show_save(save)
	assert_bool(tally.flicking(0)).is_true()
	tally._flicks[0].custom_step(1.0)
	assert_bool(coins.modulate.is_equal_approx(MapTally.FULL_INK)).is_true()
	assert_float(MapTally.FULL_INK.r).is_greater(MapTally.FULL_INK.g + 0.5)
	tally._coins._roll.custom_step(1.0)  # The coins roll up to the limit.
	tally.show_save(save)
	assert_str(coins.text).is_equal(Num.text(save.coin_limit))  # Still the number, no word.
	# A farm is paid for: under the limit again, at once, whenever the window last flicked.
	save.coins -= 1000
	tally.show_save(save)
	assert_bool(tally.flicking(0)).is_true()
	tally._flicks[0].custom_step(1.0)
	assert_bool(coins.modulate.is_equal_approx(ink)).is_true()


func test_only_coins_and_research_have_a_limit_on_the_tally() -> void:
	var save := SaveManager.save
	save.coins = save.coin_limit + 5  # An old save over its limit counts as full.
	save.findings = save.findings_limit
	save.stock = save.storage_cap
	save.farms_owned = PackedStringArray(["K-1"])
	assert_array(MapTally.at_limit(save)).is_equal([true, false, true, false])
	var tally := _tally()
	assert_bool((tally.get_node("Windows/Findings") as Label3D).modulate.is_equal_approx(MapTally.FULL_INK)).is_true()
	var cabbages := (tally.get_node("Windows/Cabbages") as Label3D).modulate
	assert_float(cabbages.g).is_greater(cabbages.r + 0.3)  # The cabbage window stays green.


func test_to_desk_is_the_top_one_of_three_equal_modules_built_into_the_console() -> void:
	# User: TO DESK "should be part of the whole construction and not be put on top". All three sockets
	# are there in every unlock state (blanked off until their cards), so the console always looks whole.
	var tally := _tally()
	var model := (tally.get_node("Model") as MeshInstance3D).get_aabb()
	var buttons: Array[Node3D] = [tally.get_node("Console/DeskButton"), tally.get_node("Console/FarmButton"),
			tally.get_node("Console/SpaceButton")]
	var plinths: Array[AABB] = []
	for button in buttons:
		plinths.append(button.transform * (button.get_node("Plinth") as MeshInstance3D).get_aabb())
		assert_float(button.position.x).is_equal(buttons[0].position.x)  # One column...
		assert_float(button.position.y).is_equal(buttons[0].position.y)  # ...sunk to one depth: none perched.
	for plinth in plinths:  # Inside the housing's width and length.
		assert_float(plinth.position.x).is_greater_equal(model.position.x)
		assert_float(plinth.end.x).is_less_equal(model.end.x)
		assert_float(plinth.position.z).is_greater_equal(model.position.z)
	# Top to bottom (screen-up is -Z) at one pitch, no plinth on another.
	var pitch := buttons[1].position.z - buttons[0].position.z
	assert_float(pitch).is_greater_equal(plinths[0].size.z)
	assert_float(buttons[2].position.z - buttons[1].position.z).is_equal_approx(pitch, 0.0001)
	# Above TO DESK only the console's end block, no ledge of its own.
	assert_float(plinths[0].position.z - model.position.z).is_less(0.06)
