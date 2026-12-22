extends GdUnitTestSuite

const GameLocales := preload("res://tests/game_locales.gd")

const TREE := preload("res://entities/components/upgrade_tree/upgrade_tree.tscn")

var _real_save: SaveGame
var _demo: Variant


func before_test() -> void:
	_real_save = SaveManager.save
	_demo = ProjectSettings.get_setting("game/demo", false)
	ProjectSettings.set_setting("game/demo", false)


func after_test() -> void:
	SaveManager.save = _real_save
	ProjectSettings.set_setting("game/demo", _demo)


## A lit tree on `rules`, laid out, with SaveManager.save = `save`.
func _tree(rules: Variant, save: SaveGame) -> UpgradeTree:
	SaveManager.save = save
	var tree: UpgradeTree = auto_free(TREE.instantiate())
	tree.rules = rules
	add_child(tree)
	tree.size = Vector2(1200, 700)
	tree._process(0.0)
	return tree


## A press on node `id`, then the mouse held still for `seconds`.
func _hold(tree: UpgradeTree, id: String, seconds: float) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = tree._wheel()[0] + tree.rules.node_data(id).at * tree._wheel()[1]
	tree._gui_input(press)
	tree._process(seconds)


func test_the_projector_tree_still_buys_with_coins() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	save.coins = 100
	var tree := _tree(Projector, save)
	var paid := []
	tree.bought.connect(func(id: String, price: int) -> void: paid.append([id, price]))
	_hold(tree, "slogan_1", UpgradeTree.HOLD_TIME + 0.05)
	assert_bool(save.tree_bought.has("slogan_1")).is_true()
	assert_int(save.coins).is_equal(100 - Projector.price_of("slogan_1", save))
	assert_array(paid).is_equal([["slogan_1", Projector.price_of("slogan_1", save)]])


func test_a_purchase_redraws_only_the_node_it_bought_not_the_whole_tree() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	save.coins = 1000000000  # Rich: nothing else turns affordable or out of reach with the purchase.
	var tree := _tree(Projector, save)
	var drawn: Dictionary = tree._item_keys.duplicate(true)
	assert_int(tree._items.size()).is_equal(Projector.NODES.size())
	_hold(tree, "slogan_1", UpgradeTree.HOLD_TIME + 0.05)
	assert_bool(save.tree_bought.has("slogan_1")).is_true()
	var redrawn := []
	for id: String in drawn:
		if tree._item_keys[id] != drawn[id]:
			redrawn.append(id)
	# A whole redraw of the tree is a hitch on every purchase.
	assert_array(redrawn).is_equal(["slogan_1"])


func test_the_trees_titles_follow_a_change_of_language() -> void:
	var was := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var tree := _tree(Projector, SaveGame.new())
	var drawn := tree._layer_key
	tree._process(0.0)
	assert_array(tree._layer_key).is_equal(drawn)  # Nothing changed: not drawn again.
	TranslationServer.set_locale("de")
	tree._process(0.0)
	assert_array(tree._layer_key).is_not_equal(drawn)  # Drawn again, in German.
	TranslationServer.set_locale(was)


func test_a_short_hold_buys_nothing() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	save.coins = 100
	var tree := _tree(Projector, save)
	_hold(tree, "slogan_1", UpgradeTree.HOLD_TIME * 0.5)
	assert_bool(save.tree_bought.has("slogan_1")).is_false()
	assert_int(save.coins).is_equal(100)


func test_holding_a_node_the_save_cannot_pay_for_is_refused() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	var tree := _tree(Projector, save)
	var refusals := [0]
	tree.denied.connect(func() -> void: refusals[0] += 1)
	_hold(tree, "slogan_1", UpgradeTree.HOLD_TIME + 0.05)
	assert_bool(save.tree_bought.has("slogan_1")).is_false()
	assert_int(refusals[0]).is_equal(1)


func test_the_farm_tree_buys_a_findings_node_with_findings() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["farm_terminal", "seasonal_workforce"])
	save.farm_bought = PackedStringArray(["hand_2"])
	save.coins = 100000
	save.findings = 1000
	var tree := _tree(FarmTree, save)
	_hold(tree, "hand_route", UpgradeTree.HOLD_TIME + 0.05)
	assert_int(save.farm_hand_route).is_equal(1)
	assert_int(save.findings).is_equal(1000 - FarmTree.price_of("hand_route", save))
	assert_int(save.coins).is_equal(100000)


## A save that has opened the projector once (nothing new), then bought slogan_1: slogan_2 is new.
func _slogan_save() -> SaveGame:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	UpgradeTree.first_look(Projector, save)
	save.tree_bought.append("slogan_1")
	return save


func test_a_newly_available_node_shows_a_new_tag_on_the_next_open() -> void:
	var tree := _tree(Projector, _slogan_save())
	assert_array(tree.new_tags()).is_equal(["slogan_2"])


func test_a_padlocked_node_is_neither_new_nor_seen_until_its_lock_lifts_then_it_shows_new() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "junior_associate"])
	UpgradeTree.first_look(Projector, save)
	save.tree_bought = PackedStringArray(["hire_associate_2", "hire_associate_3", "hire_associate_4", "pack_1"])
	assert_str(Projector.locked_by("hire_associate_5", save)).is_equal("performance_review")
	var tree := _tree(Projector, save)
	tree._process(UpgradeTree.SEEN_TIME * 2.0)
	assert_array(tree.new_tags()).not_contains(["hire_associate_5"])
	assert_bool(save.tree_seen.has("hire_associate_5")).override_failure_message("seen behind its padlock").is_false()
	save.stamped.append("performance_review")
	tree._process(0.016)
	assert_array(tree.new_tags()).contains(["hire_associate_5"])


func test_a_new_node_counts_as_seen_after_a_moment_on_show_and_has_no_tag_on_the_next_open() -> void:
	var save := _slogan_save()
	var tree := _tree(Projector, save)
	tree._process(UpgradeTree.SEEN_TIME / 2.0)
	assert_bool(save.tree_seen.has("slogan_2")).is_false()
	tree._process(UpgradeTree.SEEN_TIME)
	assert_bool(save.tree_seen.has("slogan_2")).is_true()
	assert_array(tree.new_tags()).is_equal(["slogan_2"])  # Still marked for the rest of this showing.
	tree.close()
	tree.light = 0.0
	tree._process(0.016)
	tree.light = 1.0
	tree._process(0.016)
	assert_array(tree.new_tags()).is_empty()
	assert_array(tree.edge_marks()).is_empty()


func test_a_glance_too_short_to_read_leaves_the_node_new_for_next_time() -> void:
	var save := _slogan_save()
	var tree := _tree(Projector, save)
	tree._process(0.3)
	tree.light = 0.0
	tree._process(0.016)
	tree.light = 1.0
	tree._process(0.016)
	assert_array(tree.new_tags()).is_equal(["slogan_2"])


func test_a_node_that_turns_up_while_the_view_is_open_is_new_at_once() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	var tree := _tree(Projector, save)
	assert_array(tree.new_tags()).is_empty()
	save.tree_bought.append("slogan_1")
	tree._process(0.016)
	assert_array(tree.new_tags()).has_size(1)


func test_a_node_revealed_by_your_own_purchase_is_not_new() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	save.coins = 100
	var tree := _tree(Projector, save)
	_hold(tree, "slogan_1", UpgradeTree.HOLD_TIME + 0.05)
	assert_bool(save.tree_bought.has("slogan_1")).is_true()
	tree._process(UpgradeTree.FLOW_TIME + 0.1)  # The ink line has reached slogan_2.
	assert_array(tree.new_tags()).is_empty()
	assert_bool(save.tree_seen.has("slogan_2")).is_true()
	tree.close()
	tree._process(0.016)
	assert_array(tree.new_tags()).is_empty()


func test_buying_a_new_node_clears_its_new_tag() -> void:
	var save := _slogan_save()
	save.coins = 1000000
	var tree := _tree(Projector, save)
	assert_array(tree.new_tags()).is_equal(["slogan_2"])
	var at: Vector2 = tree._wheel()[0] + Projector.node_data("slogan_2").at * tree._wheel()[1]
	tree._pan += tree.size / 2.0 - at  # Centred, to hold it.
	_hold(tree, "slogan_2", UpgradeTree.HOLD_TIME + 0.05)
	assert_bool(save.tree_bought.has("slogan_2")).is_true()
	assert_array(tree.new_tags()).not_contains(["slogan_2"])
	assert_bool(save.tree_seen.has("slogan_2")).is_true()
	tree._pan += Vector2(tree.size.x * 4.0, 0.0)  # Far off screen: no edge marker for it either.
	assert_array(tree.edge_marks().map(func(mark: Array) -> String: return mark[0])).not_contains(["slogan_2"])


func test_a_purchase_marks_new_what_it_unlocks_far_off_screen_but_not_its_own_children() -> void:
	var save := SaveGame.new()
	var cards := PackedStringArray([SaveGame.DESK_CARD])
	for node: Dictionary in Projector.NODES:
		for card: String in node.get("needs", []) + [node.get("research", ""), node.get("lock", "")]:
			if card != "" and not cards.has(card):
				cards.append(card)
	save.stamped = cards
	for start: String in ["storage_4", "conveyor_4", "mat_6"]:
		var id := start
		while id != "":
			if not save.tree_bought.has(id):
				save.tree_bought.append(id)
			id = Projector.node_data(id).parent
	save.coins = 100000
	var tree := _tree(Projector, save)
	tree._process(UpgradeTree.SEEN_TIME + 0.1)  # Everything showing so far is seen.
	var at: Vector2 = tree._wheel()[0] + Projector.node_data("coin_limit_1").at * tree._wheel()[1]
	tree._pan += tree.size / 2.0 - at  # On the treasury: the mat off screen.
	tree._process(0.016)
	assert_bool(Projector.can_buy("coin_limit_1", save)).is_true()
	_hold(tree, "coin_limit_1", UpgradeTree.HOLD_TIME + 0.05)
	assert_bool(save.tree_bought.has("coin_limit_1")).is_true()
	tree._process(UpgradeTree.FLOW_TIME + 0.1)
	assert_bool(save.tree_seen.has("coin_limit_2")).override_failure_message("its own child").is_true()
	assert_bool(tree.new_tags().has("coin_limit_2")).is_false()
	assert_bool(tree.new_tags().has("mat_7")).is_true()
	var marked := tree.edge_marks().map(func(mark: Array) -> String: return mark[0])
	assert_bool(marked.has("mat_7")).is_true()


func test_a_node_unlocked_from_elsewhere_while_you_were_away_is_new_on_the_next_open() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	var tree := _tree(Projector, save)
	tree.light = 0.0  # Looked away.
	tree._process(0.016)
	save.tree_bought.append("slogan_1")  # Bought elsewhere (its desk card).
	tree._process(0.016)
	tree.light = 1.0
	tree._process(0.016)
	assert_array(tree.new_tags()).is_equal(["slogan_2"])


func test_a_rolled_up_depot_sheet_takes_no_first_look_so_its_real_first_open_shows_no_tags() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["consolidation", "war_mode"])
	save.findings = 100000
	SaveManager.save = save
	var sheet: DepotSheet = auto_free(preload("res://entities/war/depot/depot_sheet.tscn").instantiate())
	sheet.visible = false  # As on the map table: rolled up, its page printed once (reprint).
	add_child(sheet)
	var tree: UpgradeTree = sheet.get_node("Page/Sheet/Tree")
	tree._process(UpgradeTree.SEEN_TIME * 2.0)
	assert_array(save.depot_tree_seen).override_failure_message("seen while rolled up").is_empty()
	sheet.show()
	sheet._process(0.016)
	tree._process(0.016)
	assert_bool(save.depot_tree_seen.has(UpgradeTree.FIRST_LOOK)).is_true()
	assert_array(UpgradeTree.unseen(DepotResearch, save)).is_empty()
	assert_array(tree.new_tags()).is_empty()


func test_an_off_screen_new_node_shows_an_edge_marker_pointing_its_way() -> void:
	var tree := _tree(Projector, _slogan_save())
	var at: Vector2 = tree._wheel()[0] + Projector.node_data("slogan_2").at * tree._wheel()[1]
	tree._pan += tree.size / 2.0 - at  # Centred: its tag alone.
	assert_array(tree.edge_marks()).is_empty()
	tree._pan += Vector2(tree.size.x * 2.0, 0.0)  # Panned far right: the node is off the right edge.
	var marks := tree.edge_marks()
	assert_int(marks.size()).is_equal(1)
	assert_str(marks[0][0]).is_equal("slogan_2")
	assert_float(marks[0][1].x).is_equal_approx(tree.size.x - UpgradeTree.EDGE_INSET, 0.5)
	assert_float(marks[0][2].x).is_greater(0.9)


func test_an_old_save_opens_every_tree_with_nothing_marked_new() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	save.tree_bought = PackedStringArray(["slogan_1"])
	save.findings = 1000
	for rules: Variant in [Projector, FarmTree, SurveyTree, DepotResearch]:
		var tree := _tree(rules, save)
		assert_array(tree.new_tags()).override_failure_message(str(rules.SEEN)).is_empty()
		assert_array(UpgradeTree.unseen(rules, save)).override_failure_message(str(rules.SEEN)).is_empty()


func test_a_node_is_paid_in_coins_unless_it_says_findings() -> void:
	assert_str(UpgradeTree.currency_of({})).is_equal("coins")
	assert_str(UpgradeTree.currency_of({currency = "findings"})).is_equal("findings")


func test_an_effect_multiplies_and_adds_the_save_numbers_it_names_keeping_whole_numbers_whole() -> void:
	var save := SaveGame.new()
	var speed := save.farm_hand_speed
	UpgradeTree.apply_effect({mul = {farm_hand_speed = 1.5}, add = {farm_hands = 2}}, save)
	assert_float(save.farm_hand_speed).is_equal_approx(speed * 1.5, 0.0001)
	assert_int(save.farm_hands).is_equal(2)


func test_on_the_projector_and_farm_tree_the_description_shines_brighter_than_the_flavour_line() -> void:
	assert_float(UpgradeTree.BODY_ALPHA).is_greater(UpgradeTree.FLAVOUR_ALPHA)
	assert_float(UpgradeTree.BODY_ALPHA).is_equal(1.0)


func test_a_form_in_the_tray_is_to_be_approved_on_the_desk() -> void:
	var save := SaveGame.new()
	save.tray_unlocked = true
	var dealt: String = UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save)[0]
	save.offered = PackedStringArray([dealt])
	assert_array(UpgradeTree.form_lock(dealt, save)).is_equal(["LOCKED", UpgradeDesk.card_data(dealt).title, UpgradeTree.FORM_ON_DESK])


## Every form stamped but THE FAMILY FARM (waiting for the boss's warning) and more than a tray of others.
func _full_tray_save() -> SaveGame:
	var save := SaveGame.new()
	save.tray_unlocked = true
	for card: Dictionary in UpgradeDesk.CARDS:
		if card.id not in ["family_farm", "golden_lamp", "mat_allowance", "stats_ledger", "spoilage_memo", "lab_priority"]:
			save.stamped.append(card.id)
	return save


func test_a_locked_node_only_says_its_form_is_on_the_desk_when_that_form_is_really_in_the_tray() -> void:
	var save := _full_tray_save()
	# A full tray, dealt before the boss warned.
	save.offered = PackedStringArray(UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save))
	assert_int(save.offered.size()).is_equal(UpgradeDesk.OFFERED)
	save.supply_warning = true
	# The queue now puts THE FAMILY FARM first, but it waits for a free slot...
	var queue := UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save)
	assert_str(queue[0]).is_equal("family_farm")
	assert_str(UpgradeTree.form_lock("family_farm", save)[2]).is_equal(UpgradeTree.FORM_NOT_YET)
	# ...while the form it pushed out of the queue's first three is still in the tray.
	var pushed_out: String = save.offered[-1]
	assert_bool(queue.has(pushed_out)).is_false()
	assert_str(UpgradeTree.form_lock(pushed_out, save)[2]).is_equal(UpgradeTree.FORM_ON_DESK)


func test_the_desk_keeps_the_forms_in_its_tray_in_the_save_for_the_locked_nodes_to_read() -> void:
	var save := _full_tray_save()
	SaveManager.save = save
	var desk: UpgradeDesk = auto_free(preload("res://entities/upgrade_desk/upgrade_desk.tscn").instantiate())
	add_child(desk)
	desk.set_process(false)
	var tray := func() -> Array: return desk._offered.map(func(card: UpgradeCard) -> String: return card.id)
	assert_array(Array(save.offered)).is_equal(tray.call())
	save.supply_warning = true
	desk._deal()  # A full tray: THE FAMILY FARM waits for a slot.
	assert_str(UpgradeTree.form_lock("family_farm", save)[2]).is_equal(UpgradeTree.FORM_NOT_YET)
	desk._stamp_free(desk._offered[0])  # A slot comes free and the form is dealt into it.
	assert_array(Array(save.offered)).is_equal(tray.call())
	assert_str(UpgradeTree.form_lock("family_farm", save)[2]).is_equal(UpgradeTree.FORM_ON_DESK)

func test_a_form_not_dealt_yet_is_named_but_said_not_to_have_reached_the_desk() -> void:
	var save := SaveGame.new()
	save.tray_unlocked = true
	var last: Dictionary = UpgradeDesk.CARDS[-1]
	assert_array(UpgradeTree.form_lock(last.id, save)).is_equal(["LOCKED", last.title, UpgradeTree.FORM_NOT_YET])
	save.tray_unlocked = false  # No tray on the desk yet: nothing is on it.
	var first: String = UpgradeDesk.next_cards(save.stamped, UpgradeDesk.OFFERED, save)[0]
	assert_str(UpgradeTree.form_lock(first, save)[2]).is_equal(UpgradeTree.FORM_NOT_YET)


func test_the_form_lock_sentence_fits_the_popup_for_every_form_in_every_language() -> void:
	var locale := TranslationServer.get_locale()
	for lang: String in GameLocales.all():
		TranslationServer.set_locale(lang)
		for card: Dictionary in UpgradeDesk.CARDS:
			for sentence: String in [UpgradeTree.FORM_ON_DESK, UpgradeTree.FORM_NOT_YET]:
				var text := TranslationServer.translate(sentence) % TranslationServer.translate(card.title)
				assert_str(TranslationServer.translate(sentence)).override_failure_message("%s untranslated" % lang).contains("%s")
				if lang == "de":
					assert_str(TranslationServer.translate(sentence)).is_not_equal(sentence)
				for face: Font in [UpgradeTree.FONT, FARM_FONT]:  # The projector's face and CH 2's.
					var lines := UpgradeTree.popup_lines(text, face)
					assert_int(lines.size()).override_failure_message("%s %s: %s" % [lang, card.id, text]).is_less_equal(4)
					for line: String in lines:
						assert_float(face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, UpgradeTree.POPUP_BODY).x).override_failure_message("%s %s: %s" % [lang, card.id, line]).is_less_equal(UpgradeTree.POPUP_TEXT)
	TranslationServer.set_locale(locale)


func _theme(tree: Script, title: String) -> int:
	for i in tree.THEMES.size():
		if tree.THEMES[i][0] == title:
			return i
	return -1


func _rich(cards: Array, coins: int) -> SaveGame:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(cards)
	save.coins = coins
	return save


func test_hovering_a_category_names_the_cheapest_upgrade_you_can_afford_in_it() -> void:
	var save := _rich(["projector", "managerial_oversight"], 900)
	var management := UpgradeTree.theme_members(Projector, _theme(Projector, "MANAGEMENT"))
	assert_dict(UpgradeTree.next_pick(Projector, management, save)).is_equal({id = "manager_time", state = "buy"})
	save.tree_bought = PackedStringArray(["manager_time"])
	assert_dict(UpgradeTree.next_pick(Projector, management, save)).is_equal({id = "manager_reward_1", state = "buy"})


func test_with_nothing_affordable_a_category_names_its_cheapest_upgrade_and_its_price_in_red() -> void:
	var save := _rich(["projector", "managerial_oversight"], 100)
	save.tree_bought = PackedStringArray(["manager_time"])
	var management := UpgradeTree.theme_members(Projector, _theme(Projector, "MANAGEMENT"))
	var pick := UpgradeTree.next_pick(Projector, management, save)
	assert_dict(pick).is_equal({id = "manager_reward_1", state = "short"})
	var cost: Array = _tree(Projector, save)._pick_rows(pick, save)[-1]
	assert_bool(cost[3]).is_true()  # The cost row...
	assert_bool(cost[2]).is_true()  # ...drawn in the warning red.


func test_a_category_whose_upgrades_all_wait_behind_unapproved_forms_says_more_comes_later() -> void:
	var save := _rich(["projector"], 1000000)
	var management := UpgradeTree.theme_members(Projector, _theme(Projector, "MANAGEMENT"))
	for id: String in management:
		assert_bool(Projector.is_shown(id, save)).override_failure_message(id).is_false()
	assert_dict(UpgradeTree.next_pick(Projector, management, save)).is_equal({state = "later"})


func test_a_finished_category_says_everything_in_it_is_approved() -> void:
	var save := _rich(["projector", "managerial_oversight"], 0)
	var management := UpgradeTree.theme_members(Projector, _theme(Projector, "MANAGEMENT"))
	save.tree_bought = PackedStringArray(management)
	assert_dict(UpgradeTree.next_pick(Projector, management, save)).is_equal({state = "done"})


func test_a_category_never_points_at_an_upgrade_behind_an_unapproved_form_as_buyable() -> void:
	var save := _rich(["projector", "junior_associate", "auto_procurement"], 1000000)
	save.tree_bought = PackedStringArray(["auto_reserve_1", "auto_smart_1"])
	var chain := UpgradeTree.theme_members(Projector, _theme(Projector, "SUPPLY CHAIN"))
	assert_dict(UpgradeTree.next_pick(Projector, chain, save)).is_equal({id = "conveyor_1", state = "locked"})
	assert_int(Projector.requirement("conveyor_1", save).size()).is_equal(3)  # Its popup line: the form to approve.
	# Whatever the save, a pick offered as payable or merely too dear is one a hold could buy.
	for tree: Script in [Projector, FarmTree]:
		for cards: Array in [[], ["projector", "junior_associate", "farm_terminal"], UpgradeDesk.CARDS.map(func(c: Dictionary) -> String: return c.id)]:
			var other := _rich(["projector", "farm_terminal"] + cards, 1000000)
			other.findings = 1000000
			for i in tree.THEMES.size():
				var pick := UpgradeTree.next_pick(tree, UpgradeTree.theme_members(tree, i), other)
				if pick.get("state", "") in ["buy", "short"]:
					assert_bool(tree.can_hold(pick.id, other)).override_failure_message("%s: %s" % [tree.THEMES[i][0], pick.id]).is_true()


func test_a_category_holds_its_branch_up_to_where_the_next_heading_starts() -> void:
	var research := UpgradeTree.theme_members(Projector, _theme(Projector, "RESEARCH"))
	assert_bool(research.has("research_mult_1") and research.has("research_chance_3")).is_true()
	assert_bool(research.has("lab_hand_2")).is_false()
	var lab := UpgradeTree.dept_members(Projector, "dept_qa")
	assert_bool(lab.has("research_mult_1") and lab.has("lab_hand_3") and lab.has("qa_slot_5")).is_true()
	assert_bool(lab.has("dept_qa")).is_false()
	for tree: Script in [Projector, FarmTree]:
		var seen := {}
		for i in tree.THEMES.size():
			for id: String in UpgradeTree.theme_members(tree, i):
				assert_bool(seen.has(id)).override_failure_message("%s in two categories" % id).is_false()
				seen[id] = true


func test_the_farm_tree_categories_point_at_upgrades_paid_in_findings() -> void:
	var save := _rich(["farm_terminal"], 0)
	save.findings = FarmTree.price_of("fertiliser", save)
	var soil := UpgradeTree.theme_members(FarmTree, _theme(FarmTree, "SOIL"))
	assert_dict(UpgradeTree.next_pick(FarmTree, soil, save)).is_equal({id = "fertiliser", state = "buy"})
	save.findings -= 1
	assert_dict(UpgradeTree.next_pick(FarmTree, soil, save)).is_equal({id = "fertiliser", state = "short"})


## The farm tree's popups draw in CH 2's terminal face (farm_tree.tscn), not Oswald.
const FARM_FONT := preload("res://assets/fonts/terminal_font.tres")


func test_every_category_popup_fits_in_every_language() -> void:
	var locale := TranslationServer.get_locale()
	var measure := func(text: String, font_size: int, face: Font) -> float:
		return face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var size := func(text: String, font_size: int) -> float:  # Lines both trees draw: the wider face.
		return maxf(measure.call(text, font_size, UpgradeTree.FONT), measure.call(text, font_size, FARM_FONT))
	for lang: String in GameLocales.all():
		TranslationServer.set_locale(lang)
		for tree: Script in [Projector, FarmTree]:
			var face: Font = (FARM_FONT as Font) if tree == FarmTree else (UpgradeTree.FONT as Font)  # Each tree in the face it draws with.
			for heading: Array in tree.THEMES:
				var shown := TranslationServer.translate(heading[3])
				if lang == "de":
					assert_str(shown).override_failure_message("%s untranslated" % heading[0]).is_not_equal(heading[3])
				var lines := UpgradeTree.popup_lines(shown, face)
				assert_int(lines.size()).override_failure_message("%s %s" % [lang, heading[0]]).is_less_equal(4)
				for line: String in lines:
					assert_float(measure.call(line, UpgradeTree.POPUP_BODY, face)).override_failure_message("%s: %s" % [lang, line]).is_less_equal(UpgradeTree.POPUP_TEXT)
				var named := TranslationServer.translate(heading[0])  # Its popup's title, shrunk for a long name (title_size).
				assert_float(measure.call(named, UpgradeTree.title_size(named, face), face)) \
						.override_failure_message("%s: %s" % [lang, heading[0]]).is_less_equal(UpgradeTree.POPUP_TEXT)
			for node: Dictionary in tree.NODES:  # Its own popup heads it at 30 or smaller (title_size; a category's pick: 24 at most), on one line.
				var named := TranslationServer.translate(node.title)
				assert_float(measure.call(named, UpgradeTree.title_size(named, face), face)) \
						.override_failure_message("%s: %s" % [lang, node.title]).is_less_equal(UpgradeTree.POPUP_TEXT)
		for state: String in UpgradeTree.PICK_HEADING:
			var line := TranslationServer.translate(UpgradeTree.PICK_HEADING[state])
			assert_float(size.call(line, 21)).override_failure_message("%s: %s" % [lang, line]).is_less_equal(UpgradeTree.POPUP_TEXT)
			if lang == "de":
				assert_str(line).is_not_equal(UpgradeTree.PICK_HEADING[state])
		for dry: String in [UpgradeTree.PICK_DONE, UpgradeTree.PICK_LATER]:
			assert_int(UpgradeTree.popup_lines(TranslationServer.translate(dry), FARM_FONT).size()).is_less_equal(2)
			if lang == "de":
				assert_str(TranslationServer.translate(dry)).is_not_equal(dry)
	TranslationServer.set_locale(locale)


func test_a_popup_title_keeps_its_size_unless_it_is_too_long_for_one_line_then_shrinks_but_stays_over_the_body() -> void:
	var face := UpgradeTree.FONT
	assert_int(UpgradeTree.title_size("STREET POSTERS", face)).is_equal(UpgradeTree.TITLE_SIZE)
	var long := "Ð”ÐžÐ“ÐžÐ’ÐžÐ  ÐÐ ÐžÐŸÐ¢ÐžÐ’Ð£Ð® Ð—ÐÐšÐ£ÐŸÐšÐ£ Ð¡Ð•ÐœÐ¯Ð"
	assert_float(face.get_string_size(long, HORIZONTAL_ALIGNMENT_LEFT, -1, UpgradeTree.TITLE_SIZE).x).is_greater(UpgradeTree.POPUP_TEXT)
	var px := UpgradeTree.title_size(long, face)
	assert_int(px).is_less(UpgradeTree.TITLE_SIZE)
	assert_bool(px == UpgradeTree.TITLE_LEAST or face.get_string_size(long, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= UpgradeTree.POPUP_TEXT).is_true()
	assert_int(UpgradeTree.title_size("X".repeat(80), face)).is_equal(UpgradeTree.TITLE_LEAST)
	assert_int(UpgradeTree.TITLE_LEAST).is_greater(UpgradeTree.POPUP_BODY)


func test_a_wrapped_popup_line_drawn_on_its_own_never_runs_past_the_popup() -> void:
	# Shaped again by itself, a line can come out a pixel wider than inside its paragraph (Japanese has no
	# spaces, so its lines fill to the last pixel).
	var text := "ãƒ‡ã‚¹ã‚¯ã®ç”³è«‹æ›¸ã€Œç ”ç©¶å®¤ã®è¨­ç½®ã€ã‚’æ‰¿èªã—ã¦ãã ã•ã„ã€‚"
	for face: Font in [UpgradeTree.FONT, FARM_FONT]:
		for line in UpgradeTree.popup_lines(text, face):
			assert_float(face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, UpgradeTree.POPUP_BODY).x).override_failure_message(line).is_less_equal(UpgradeTree.POPUP_TEXT)


## A wide save's projector tree whose rect then grows a little each frame, as the sheet does while it widens.
func _widening(frames: int) -> UpgradeTree:
	var tree := _tree(Projector, SaveGame.new())
	for i in frames:
		tree.size += Vector2(20.0, 4.0)
		tree._process(0.016)
	return tree


func test_while_its_sheet_widens_the_tree_stretches_the_picture_it_has_instead_of_drawing_it_again() -> void:
	var tree := _tree(Projector, SaveGame.new())
	var drawn := tree._drawn_unit
	assert_vector(drawn).is_equal(tree._wheel()[1])  # Laid out: drawn sharp, not stretched.
	assert_vector((tree.get_node("Layer") as Node2D).scale).is_equal(Vector2.ONE)
	for i in 30:  # Half a second of widening.
		tree.size += Vector2(20.0, 4.0)
		tree._process(0.016)
		assert_vector(tree._drawn_unit).is_equal(drawn)  # The same picture ...
		# ... stretched so every node sits where the wider sheet puts it.
		assert_vector((tree.get_node("Layer") as Node2D).scale * drawn).is_equal_approx(tree._wheel()[1], Vector2.ONE * 0.001)


func test_the_tree_is_drawn_sharp_at_the_size_its_sheet_ends_on_once_it_has_held_still() -> void:
	var tree := _widening(30)
	var stretched := tree._drawn_unit
	tree._process(UpgradeTree.SETTLE * 0.5)  # Only just stopped: still the stretched picture.
	assert_vector(tree._drawn_unit).is_equal(stretched)
	tree._process(UpgradeTree.SETTLE)
	assert_vector(tree._drawn_unit).is_equal(tree._wheel()[1])
	assert_vector((tree.get_node("Layer") as Node2D).scale).is_equal(Vector2.ONE)
	var sharp := tree._drawn_unit
	tree._process(1.0)  # And it stays as drawn: nothing moves, nothing is drawn again.
	assert_vector(tree._drawn_unit).is_equal(sharp)


func test_wheel_zoom_stretches_the_picture_and_draws_it_sharp_when_the_wheel_rests() -> void:
	var tree := _tree(Projector, SaveGame.new())
	var drawn := tree._drawn_unit
	for i in 4:
		tree._zoom_at(tree.size / 2.0, UpgradeTree.ZOOM_STEP)
		tree._process(0.05)
	assert_vector(tree._drawn_unit).is_equal(drawn)
	assert_float((tree.get_node("Layer") as Node2D).scale.x).is_equal_approx(pow(UpgradeTree.ZOOM_STEP, 4), 0.001)
	tree._process(0.05)
	tree._process(UpgradeTree.SETTLE)
	assert_vector(tree._drawn_unit).is_equal(drawn * tree._zoom)
	assert_vector((tree.get_node("Layer") as Node2D).scale).is_equal(Vector2.ONE)


func test_a_change_in_what_the_tree_shows_is_drawn_at_once_even_while_it_is_stretched() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	var tree := _tree(Projector, save)
	tree.size += Vector2(20.0, 4.0)
	tree._process(0.016)
	assert_vector(tree._drawn_unit).is_not_equal(tree._wheel()[1])
	save.tree_bought.append("slogan_1")  # Bought mid-motion.
	tree.size += Vector2(20.0, 4.0)
	tree._process(0.016)
	assert_vector(tree._drawn_unit).is_equal(tree._wheel()[1])


func test_a_view_that_jumps_to_its_zoom_is_drawn_sharp_at_once() -> void:
	var tree := _tree(FarmTree, SaveGame.new())
	tree.home(FarmTree.ZOOM_WIDE, 0.0)  # The farm tree already opened up: no easing.
	tree._process(0.016)
	assert_vector(tree._drawn_unit).is_equal(tree._wheel()[1])
	assert_vector((tree.get_node("Layer") as Node2D).scale).is_equal(Vector2.ONE)


func test_an_edge_marker_sits_inside_the_border_on_the_way_to_its_node() -> void:
	var view := Rect2(0, 0, 1000, 600)
	var mark := UpgradeTree.edge_point(view, Vector2(3000, 300), 20.0)
	assert_vector(mark).is_equal_approx(Vector2(980, 300), Vector2.ONE * 0.01)
	var corner := UpgradeTree.edge_point(view, Vector2(-500, -900), 20.0)
	assert_bool(view.grow(-19.9).has_point(corner)).is_true()
	assert_float((corner - view.get_center()).normalized().dot(Vector2(-1000, -1200).normalized())).is_equal_approx(1.0, 0.001)


func test_a_new_node_still_partly_on_view_carries_its_own_tag_instead_of_an_edge_marker() -> void:
	var tree := _tree(Projector, _slogan_save())
	var at: Vector2 = tree._wheel()[0] + Projector.node_data("slogan_2").at * tree._wheel()[1]
	tree._pan += Vector2(tree.size.x + tree._wheel()[2] * 0.5 - at.x, tree.size.y / 2.0 - at.y)  # Half off the right edge.
	assert_array(tree.edge_marks()).is_empty()


func test_an_edge_marker_slides_along_the_edge_until_it_clears_the_node_plates() -> void:
	var view := Rect2(0, 0, 1000, 600)
	var plate := Rect2(900, 280, 100, 40)
	var spot := Rect2(940, 290, 50, 20)
	var shift := UpgradeTree.clear_slide(spot, Vector2(0, 24), [plate], view)
	assert_float(shift.x).is_equal(0.0)
	assert_bool(plate.intersects(Rect2(spot.position + shift, spot.size))).is_false()
	assert_float(absf(shift.y)).is_less_equal(48.0)  # The nearest clear spot, not a far one.
	assert_vector(UpgradeTree.clear_slide(spot, Vector2(0, 24), [], view)).is_equal(Vector2.ZERO)


func test_a_node_on_view_needs_no_edge_marker() -> void:
	var at := Vector2(500, 300)
	assert_vector(UpgradeTree.edge_point(Rect2(0, 0, 1000, 600), at, 20.0)).is_equal(at)


## Tree `tree` with the mouse on it (or off it), action `action` held for `seconds`, in `steps` frames.
func _keys(tree: UpgradeTree, action: String, seconds: float, steps: int = 1, mouse_in: bool = true) -> void:
	tree.notification(Control.NOTIFICATION_MOUSE_ENTER if mouse_in else Control.NOTIFICATION_MOUSE_EXIT)
	Input.action_press(action)
	for i in steps:
		tree._process(seconds / steps)
	Input.action_release(action)


func test_holding_d_with_the_mouse_on_the_tree_pans_it_right() -> void:
	var tree := _tree(Projector, SaveGame.new())
	_keys(tree, "pan_right", 0.2)
	assert_float(tree._pan.x).is_less(0.0)
	assert_float(tree._pan.y).is_equal(0.0)


func test_w_a_s_d_and_the_arrows_are_the_pan_keys() -> void:
	for pair: Array in [["pan_up", KEY_W, KEY_UP], ["pan_left", KEY_A, KEY_LEFT], ["pan_down", KEY_S, KEY_DOWN],
			["pan_right", KEY_D, KEY_RIGHT]]:
		var keys: Array[Key] = []
		for event: InputEvent in InputMap.action_get_events(pair[0]):
			keys.append((event as InputEventKey).physical_keycode)
		assert_array(keys).contains_exactly_in_any_order([pair[1], pair[2]])


func test_wasd_does_nothing_when_the_mouse_is_off_the_tree() -> void:
	var tree := _tree(Projector, SaveGame.new())
	_keys(tree, "pan_right", 0.2, 1, false)
	assert_vector(tree._pan).is_equal(Vector2.ZERO)


func test_key_panning_goes_as_far_whatever_the_frame_rate() -> void:
	var slow := _tree(Projector, SaveGame.new())
	_keys(slow, "pan_down", 0.2, 2)
	var fast := _tree(Projector, SaveGame.new())
	_keys(fast, "pan_down", 0.2, 12)
	assert_float(slow._pan.y).is_less(0.0)
	assert_float(fast._pan.y).is_equal_approx(slow._pan.y, 0.01)


func test_holding_a_pan_key_never_loses_the_tree_off_the_view() -> void:
	var tree := _tree(Projector, SaveGame.new())
	_keys(tree, "pan_left", 30.0, 300)
	assert_bool(tree._keeps_tree(tree._pan)).is_true()
	assert_float(tree._pan.x).is_greater(0.0)


## A tree paid in the newer currencies: one node in cabbages, one in Findings and cabbages.
class OtherCurrencies:
	const THEMES := []
	const NODES := [
		{id = "crate_node", parent = "", at = Vector2(-0.5, 0.0), icon = "crate", price = 400, currency = "stock",
			title = "CRATE", body = "In cabbages."},
		{id = "pair_node", parent = "", at = Vector2(0.0, 0.5), icon = "chair", price = 500, currency = "findings", also = {stock = 300},
			title = "PAIR", body = "In Findings and cabbages."},
	]

	static func node_data(id: String) -> Dictionary:
		for node: Dictionary in NODES:
			if node.id == id:
				return node
		return {}

	static func is_shown(id: String, _save: SaveGame) -> bool:
		return not node_data(id).is_empty()

	static func is_reachable(id: String, save: SaveGame) -> bool:
		return is_shown(id, save)

	static func is_open(id: String, save: SaveGame) -> bool:
		return is_bought(id, save)

	static func is_dept(_id: String) -> bool:
		return false

	static func locked_by(_id: String, _save: SaveGame) -> String:
		return ""

	static func is_bought(id: String, save: SaveGame) -> bool:
		return save.survey_tree.has(id)

	static func price_of(id: String, _save: SaveGame) -> int:
		return node_data(id).price

	static func can_hold(id: String, save: SaveGame) -> bool:
		return is_shown(id, save) and not is_bought(id, save)

	static func can_buy(id: String, save: SaveGame) -> bool:
		return can_hold(id, save) and UpgradeTree.can_pay(node_data(id), price_of(id, save), save)

	static func buy(id: String, save: SaveGame) -> bool:
		if not can_buy(id, save):
			return false
		UpgradeTree.pay(node_data(id), price_of(id, save), save)
		save.survey_tree[id] = 1
		return true

	static func requirement(_id: String, _save: SaveGame) -> Array:
		return []

	const SEEN := &"survey_tree_seen"

	static func themes_shown(_save: SaveGame) -> Array[bool]:
		return []

	static func drawn_key(save: SaveGame) -> Array:
		return [save.survey_tree.size()]


func test_a_node_priced_in_cabbages_is_paid_from_the_stock() -> void:
	var save := SaveGame.new()
	save.stock = 1000
	save.golden_stock = 900
	save.coins = 5000
	var tree := _tree(OtherCurrencies, save)
	_hold(tree, "crate_node", UpgradeTree.HOLD_TIME + 0.05)
	assert_bool(save.survey_tree.has("crate_node")).is_true()
	assert_int(save.stock).is_equal(600)
	assert_int(save.golden_stock).is_equal(600)  # Too few plain ones: golden ones pay the rest.
	assert_int(save.coins).is_equal(5000)
	assert_str(_in_english(UpgradeTree.cost_text.bind(OtherCurrencies.node_data("crate_node"), 400))).is_equal("COST 400")


func test_a_node_with_a_second_cost_cannot_be_bought_while_either_is_short() -> void:
	var save := SaveGame.new()
	save.findings = 500
	save.stock = 299
	assert_bool(OtherCurrencies.can_buy("pair_node", save)).is_false()  # Cabbages short.
	save.findings = 499
	save.stock = 300
	assert_bool(OtherCurrencies.can_buy("pair_node", save)).is_false()  # Findings short.
	assert_int(_tree(OtherCurrencies, save)._look(OtherCurrencies.node_data("pair_node"), save)).is_equal(2)  # Greyed.
	save.findings = 500
	assert_bool(OtherCurrencies.can_buy("pair_node", save)).is_true()


func test_buying_a_node_with_a_second_cost_takes_both_and_its_tag_shows_both() -> void:
	var save := SaveGame.new()
	save.findings = 800
	save.stock = 1000
	assert_bool(OtherCurrencies.buy("pair_node", save)).is_true()
	assert_int(save.findings).is_equal(300)
	assert_int(save.stock).is_equal(700)
	var node := OtherCurrencies.node_data("pair_node")
	assert_str(_in_english(func() -> String: return "".join(UpgradeTree.node_tag(node, 500).map(func(p: Array) -> String: return p[1])))).is_equal("¶500 + 300")
	assert_str(_in_english(UpgradeTree.cost_text.bind(node, 500))).is_equal("COST ¶500 + 300")


func test_a_tree_popup_shows_its_costs_with_currency_icons_not_words() -> void:
	var node := OtherCurrencies.node_data("pair_node")
	var parts := UpgradeTree.cost_parts(node, 500)
	var text := "".join(parts.map(func(part: Array) -> String: return part[1]))
	for word in ["FINDINGS", "CABBAGES", "COINS"]:
		assert_bool(text.contains(word)).is_false()
	assert_bool(parts.any(func(part: Array) -> bool: return part[0] == "stock" and part[1] == "300")).is_true()  # Bare figure: the cabbage icon is its sign.
	assert_object(UpgradeCard.icon_of("stock")).is_not_null()


func test_a_node_price_tag_shows_currency_icons_not_words() -> void:
	var node := OtherCurrencies.node_data("pair_node")
	var parts := UpgradeTree.node_tag(node, 500)
	var text := "".join(parts.map(func(part: Array) -> String: return part[1]))
	for word in ["FINDINGS", "CABBAGES", "COINS", "COST"]:
		assert_bool(text.contains(word)).is_false()
	assert_bool(parts.any(func(part: Array) -> bool: return part[0] == "stock" and part[1] == "300")).is_true()
	assert_str(UpgradeTree.node_tag({currency = "coins"}, 1200000)[0][1]).is_equal("$" + Num.text(1200000))


func test_a_debug_double_click_hands_over_both_costs_of_a_two_currency_node() -> void:
	var save := SaveGame.new()
	var stock := save.stock
	assert_bool(UpgradeTree.buy_free(OtherCurrencies, "pair_node", save, true)).is_true()
	assert_bool(save.survey_tree.has("pair_node")).is_true()
	assert_int(save.findings).is_equal(0)
	assert_int(save.stock).is_equal(stock)


## What `text` returns with the game in English (the locale put back after).
func _in_english(text: Callable) -> String:
	var was := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var out: String = text.call()
	TranslationServer.set_locale(was)
	return out


func test_a_debug_double_click_buys_a_project_for_free_with_its_real_effect() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	assert_bool(UpgradeTree.buy_free(Projector, "slogan_1", save, true)).is_true()
	assert_array(Array(save.tree_bought)).contains(["slogan_1"])
	assert_float(save.marketing).is_equal_approx(1.25, 0.0001)
	assert_int(save.coins).is_equal(0)


func test_a_debug_double_click_buys_a_farm_upgrade_for_free() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["farm_terminal", "seasonal_workforce"])
	save.farm_hands = 1
	assert_bool(UpgradeTree.buy_free(FarmTree, "hand_2", save, true)).is_true()
	assert_int(save.farm_hands).is_equal(2)
	assert_int(save.findings).is_equal(0)


func test_a_debug_double_click_buys_a_depot_node_and_a_survey_step_for_free() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray([DepotResearch.WAR_CARD])
	assert_bool(UpgradeTree.buy_free(DepotResearch, "war_time_1", save, true)).is_true()
	assert_bool(DepotResearch.is_bought("war_time_1", save)).is_true()
	save.stamped = PackedStringArray([SurveyTree.REPLICATION_CARD])
	save.universe_owned = SurveyTree.place_pct(80.0)
	assert_bool(UpgradeTree.buy_free(SurveyTree, "transit_1", save, true)).is_true()
	assert_dict(save.survey_tree).is_equal({transit = 1})
	assert_int(save.coins).is_equal(0)


func test_release_builds_ignore_the_debug_double_click() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	assert_bool(UpgradeTree.buy_free(Projector, "slogan_1", save, false)).is_false()
	assert_bool(save.tree_bought.is_empty()).is_true()


func test_a_debug_double_click_still_leaves_a_locked_node_alone_and_costs_nothing() -> void:
	var save := SaveGame.new()  # No projector card: nothing on the sheet is reachable.
	assert_bool(UpgradeTree.buy_free(Projector, "slogan_1", save, true)).is_false()
	assert_bool(save.tree_bought.is_empty()).is_true()
	assert_int(save.coins).is_equal(0)


func test_a_double_click_on_a_node_buys_it_free_and_says_so_like_a_bought_hold() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	var tree := _tree(Projector, save)
	var paid := []
	tree.bought.connect(func(id: String, price: int) -> void: paid.append([id, price]))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.double_click = true
	click.position = tree._wheel()[0] + Projector.node_data("slogan_1").at * tree._wheel()[1]
	tree._gui_input(click)
	assert_array(paid).is_equal([["slogan_1", 0]])
	assert_array(Array(save.tree_bought)).contains(["slogan_1"])


func test_a_relay_ticks_only_when_the_mouse_comes_onto_a_new_node() -> void:
	assert_bool(UpgradeTree.ticks_on_hover("", "slogan_1")).is_true()
	assert_bool(UpgradeTree.ticks_on_hover("slogan_1", "slogan_2")).is_true()
	assert_bool(UpgradeTree.ticks_on_hover("slogan_1", "slogan_1")).is_false()  # Still on it: no machine gun.
	assert_bool(UpgradeTree.ticks_on_hover("slogan_1", "")).is_false()  # Leaving a node is silent.


func test_holding_a_node_winds_up_and_letting_go_early_stops_the_wind() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	save.coins = 100
	var tree := _tree(Projector, save)
	var wind: AudioStreamPlayer = tree.get_node("HoldWind")
	_hold(tree, "slogan_1", UpgradeTree.HOLD_TIME * 0.3)
	assert_bool(wind.playing).override_failure_message("winding while held").is_true()
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	tree._gui_input(release)
	tree._process(0.0)
	assert_bool(wind.playing).override_failure_message("stopped on release").is_false()


func test_pressing_a_node_the_save_can_pay_for_clicks_a_key_down() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	save.coins = 100
	var tree := _tree(Projector, save)
	_hold(tree, "slogan_1", 0.0)
	assert_bool((tree.get_node("Press") as AudioStreamPlayer).playing).is_true()


func test_pressing_a_node_the_save_cannot_pay_for_clicks_no_key() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	var tree := _tree(Projector, save)
	_hold(tree, "slogan_1", 0.0)
	assert_bool((tree.get_node("Press") as AudioStreamPlayer).playing).is_false()


func test_a_hold_ticks_a_notch_as_each_quarter_fills() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	save.coins = 100
	var tree := _tree(Projector, save)
	_hold(tree, "slogan_1", UpgradeTree.HOLD_TIME * 0.3)
	assert_bool((tree.get_node("HoldNotch") as AudioStreamPlayer).playing).is_true()


func test_a_hold_that_buys_the_node_plays_the_approval_stamp() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	save.coins = 100
	var tree := _tree(Projector, save)
	var stamp: AudioStreamPlayer = tree.get_node("Approved")
	_hold(tree, "slogan_1", UpgradeTree.HOLD_TIME * 0.5)
	assert_bool(stamp.playing).override_failure_message("not before it is bought").is_false()
	tree._process(UpgradeTree.HOLD_TIME)
	assert_bool(save.tree_bought.has("slogan_1")).is_true()
	assert_bool(stamp.playing).is_true()


func test_every_tree_sound_plays_on_the_bus_its_host_names() -> void:
	var tree: UpgradeTree = auto_free(TREE.instantiate())
	tree.rules = Projector
	tree.sound_bus = &"SfxFarm"
	add_child(tree)
	for player: String in ["HoverTick", "HoldWind", "HoldNotch", "Reveal", "Press", "Approved"]:
		assert_str(str((tree.get_node(player) as AudioStreamPlayer).bus)).override_failure_message(player).is_equal("SfxFarm")


func test_every_tree_host_sets_the_tree_sounds_to_its_own_tables_bus() -> void:
	var hosts := {"res://entities/projector/projector.tscn": &"SfxDesk",
			"res://entities/farm_tree/farm_tree.tscn": &"SfxFarm",
			"res://entities/telescope/survey_sheet.tscn": &"SfxSpace",
			"res://entities/war/depot/depot_sheet.tscn": &"SfxMap"}
	for path: String in hosts:
		var state := (load(path) as PackedScene).get_state()
		var bus: Variant = null
		for i in state.get_node_count():
			if state.get_node_name(i) == &"Tree":
				for k in state.get_node_property_count(i):
					if state.get_node_property_name(i, k) == &"sound_bus":
						bus = state.get_node_property_value(i, k)
		assert_str(str(bus)).override_failure_message(path).is_equal(str(hosts[path]))


func test_a_node_the_save_cannot_pay_for_does_not_wind_up() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	var tree := _tree(Projector, save)
	_hold(tree, "slogan_1", UpgradeTree.HOLD_TIME * 0.3)
	assert_bool((tree.get_node("HoldWind") as AudioStreamPlayer).playing).is_false()


func _release(tree: UpgradeTree) -> void:
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	tree._gui_input(release)


func test_letting_go_of_a_hold_early_buys_nothing_and_the_gauge_drains_back_to_rest() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	save.coins = 100
	var tree := _tree(Projector, save)
	_hold(tree, "slogan_1", UpgradeTree.HOLD_TIME * 0.5)
	assert_float(tree._gauge).override_failure_message("filling while held").is_greater(0.4)
	_release(tree)
	tree._process(UpgradeTree.SPRING_BACK * 0.25)  # A full gauge drains in SPRING_BACK, this half one in half that.
	assert_float(tree._gauge).override_failure_message("drains, not snaps").is_between(0.1, 0.4)
	tree._process(UpgradeTree.SPRING_BACK)
	assert_float(tree._gauge).is_equal(0.0)
	assert_bool(save.tree_bought.has("slogan_1")).is_false()
	assert_int(save.coins).is_equal(100)


func test_a_purchase_opens_the_next_upgrades_at_once_and_draws_them_open_once_the_ink_line_arrives() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	save.coins = 1000
	var tree := _tree(Projector, save)
	_hold(tree, "slogan_1", UpgradeTree.HOLD_TIME + 0.05)
	# The rules have it open straight away; only the drawing waits for the line.
	assert_bool(Projector.can_hold("slogan_2", save)).is_true()
	assert_bool(tree._flows.has("slogan_2")).is_true()
	assert_int(tree._state("slogan_2", save)).override_failure_message("drawn as it was while the line runs").is_equal(0)
	assert_bool(tree._flows.has("slogan_1")).override_failure_message("the bought node is stamped, not revealed").is_false()
	tree._process(UpgradeTree.FLOW_TIME)
	assert_bool(tree._flows.is_empty()).is_true()
	assert_bool(tree._lights.has("slogan_2")).override_failure_message("lights up as the line lands").is_true()
	assert_int(tree._state("slogan_2", save)).is_equal(2)


func test_an_upgrade_opened_by_a_purchase_eases_from_its_old_look_and_ends_exactly_in_the_new_one() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	save.coins = 1000
	var tree := _tree(Projector, save)
	_hold(tree, "slogan_1", UpgradeTree.HOLD_TIME + 0.05)
	tree._process(UpgradeTree.FLOW_TIME)
	var lit: Array = tree._lights["slogan_2"]
	assert_int(lit[0]).override_failure_message("eases from the look it had").is_equal(0)
	assert_bool(lit[2]).override_failure_message("opened, not only afforded").is_true()
	# The state is immediate: buyable while it still eases in.
	assert_bool(Projector.can_buy("slogan_2", save)).is_true()
	assert_float(UpgradeTree.light_blend(0.0, UpgradeTree.UNLOCK_TIME)).is_equal(0.0)
	var last := 0.0
	for i in range(1, 11):
		var blend := UpgradeTree.light_blend(UpgradeTree.UNLOCK_TIME * i / 10.0, UpgradeTree.UNLOCK_TIME)
		assert_float(blend).override_failure_message("never overshoots or goes back").is_between(last, 1.0)
		last = blend
	assert_float(last).is_equal(1.0)
	tree._process(UpgradeTree.UNLOCK_TIME)
	assert_bool(tree._lights.is_empty()).override_failure_message("settled, back on the layer").is_true()
	assert_int(tree._look(Projector.node_data("slogan_2"), save)).is_equal(3)


func test_only_a_change_that_makes_an_upgrade_buyable_lights_it_up() -> void:
	assert_int(UpgradeTree.light_kind(0, 3)).is_equal(1)
	assert_int(UpgradeTree.light_kind(1, 2)).is_equal(1)
	assert_int(UpgradeTree.light_kind(2, 3)).is_equal(2)
	for change: Array in [[3, 4], [3, 2], [2, 1], [3, 3], [4, 3]]:
		assert_int(UpgradeTree.light_kind(change[0], change[1])).is_equal(0)


func test_an_upgrade_becoming_affordable_eases_in_but_rings_at_most_once_per_cooldown() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	var price := Projector.price_of("slogan_1", save)
	var tree := _tree(Projector, save)
	assert_bool(tree._lights.has("slogan_1")).is_false()
	save.coins = price
	tree._process(0.0)
	# Affordable at once: the look only follows.
	assert_bool(Projector.can_buy("slogan_1", save)).is_true()
	assert_array(tree._lights["slogan_1"]).is_equal([2, 0.0, false, true])
	tree._process(UpgradeTree.AFFORD_TIME)
	assert_bool(tree._lights.is_empty()).is_true()
	# Income dips under the price and crosses it again: eased in, no second ring.
	save.coins = price - 1
	tree._process(0.0)
	save.coins = price
	tree._process(0.0)
	assert_bool(tree._lights["slogan_1"][3]).override_failure_message("no ring within the cooldown").is_false()
	tree._process(UpgradeTree.AFFORD_COOLDOWN)
	save.coins = price - 1
	tree._process(0.0)
	save.coins = price
	tree._process(0.0)
	assert_bool(tree._lights["slogan_1"][3]).override_failure_message("rings again once it has passed").is_true()


func test_a_purchase_charges_exactly_the_price_once_whatever_the_animation_does() -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["projector", "street_posters"])
	save.coins = 1000
	var tree := _tree(Projector, save)
	var price := Projector.price_of("slogan_1", save)
	_hold(tree, "slogan_1", UpgradeTree.HOLD_TIME + 0.05)
	for i in 10:
		tree._process(0.1)
	assert_int(save.coins).is_equal(1000 - price)


func test_an_upgrade_opened_from_locked_keeps_its_locked_look_until_the_line_arrives() -> void:
	var opened := UpgradeTree.opened({a = 2, b = 1, c = 0, d = 2}, {a = 2, b = 2, c = 2, d = 2, e = 2, f = 1})
	assert_dict(opened).is_equal({b = true, c = false, e = false})


func test_the_hold_notches_tick_higher_each_quarter_but_never_past_the_cap() -> void:
	assert_float(UpgradeTree.notch_pitch(2)).is_greater(UpgradeTree.notch_pitch(1))
	for notch in 50:
		assert_float(UpgradeTree.notch_pitch(notch)).is_less_equal(UpgradeTree.NOTCH_PITCH_MAX)


func test_a_refused_hold_shakes_a_few_pixels_and_comes_to_rest() -> void:
	for i in 21:
		assert_float(absf(UpgradeTree.shake_offset(UpgradeTree.SHAKE_TIME * i / 20.0))).is_less_equal(UpgradeTree.SHAKE_PX)
	assert_float(UpgradeTree.shake_offset(UpgradeTree.SHAKE_TIME)).is_equal_approx(0.0, 0.001)


func test_the_hold_gauge_soaks_up_from_the_bottom_of_the_node() -> void:
	assert_bool(UpgradeTree.soak_polygon(Vector2.ZERO, 10.0, 0.0).is_empty()).is_true()
	var half := UpgradeTree.soak_polygon(Vector2.ZERO, 10.0, 0.5)
	for point in half:
		assert_float(point.y).is_greater_equal(-0.01)  # Below the middle (y down): the lower half.
	var full := UpgradeTree.soak_polygon(Vector2.ZERO, 10.0, 1.0)
	var top := 0.0
	for point in full:
		top = minf(top, point.y)
	assert_float(top).is_equal_approx(-10.0, 0.5)


func test_the_ink_line_runs_along_the_edge_by_length() -> void:
	var path := [[Vector2.ZERO, Vector2(10, 0)], [Vector2(10, 0), Vector2(10, 30)]]
	assert_array(UpgradeTree.path_part(path, 0.0)).is_empty()
	var half := UpgradeTree.path_part(path, 0.5)
	assert_int(half.size()).is_equal(2)
	assert_vector(half[1][1]).is_equal_approx(Vector2(10, 10), Vector2.ONE * 0.01)
	assert_vector(UpgradeTree.path_part(path, 1.0)[-1][1]).is_equal_approx(Vector2(10, 30), Vector2.ONE * 0.01)


func test_a_heading_pill_takes_its_themes_colour_else_the_trees_accent() -> void:
	var tree := _tree(Projector, SaveGame.new())
	var archive: Array = Projector.THEMES[UpgradeTree.theme_of(Projector.THEMES, "archive_1")]
	assert_that(UpgradeTree.theme_tint(archive, tree.accent)).is_equal(Projector.LAB)
	assert_that(UpgradeTree.theme_tint(["PLAIN", Vector2.ZERO, []], tree.accent)).is_equal(tree.accent)


func test_trees_without_family_colours_keep_the_single_accent_and_no_sub_headings() -> void:
	for rules: Script in [FarmTree, SurveyTree, DepotResearch, OtherCurrencies]:
		assert_array(UpgradeTree.subheadings(rules)).override_failure_message(str(rules)).is_empty()
		for heading: Array in rules.THEMES:
			assert_that(UpgradeTree.theme_tint(heading, Color.MAGENTA)).override_failure_message(heading[0]).is_equal(Color.MAGENTA)


## The headings with no glyph, by tree: no one picture says what they hold.
const ICONLESS := {}


func test_every_category_heading_but_the_listed_ones_carries_a_glyph_the_tree_draws() -> void:
	var drawn: String = (UpgradeTree as Script).source_code
	for rules: Script in [Projector, FarmTree, SurveyTree]:
		var tree_name := rules.get_global_name()
		for heading: Array in rules.THEMES:
			var icon := UpgradeTree.theme_icon(heading)
			var said := "%s %s" % [tree_name, heading[0]]
			if heading[0] in ICONLESS.get(tree_name, []):
				assert_str(icon).override_failure_message(said).is_empty()
			else:
				assert_str(icon).override_failure_message(said).is_not_empty()
				assert_bool(drawn.contains('\t\t"%s":' % icon)).override_failure_message("%s: no glyph %s" % [said, icon]).is_true()


func test_a_pill_with_a_glyph_has_the_wide_colour_block_and_sub_headings_the_narrow_one() -> void:
	var unit := Vector2(480.0, 300.0)
	var treasury: Array = Projector.THEMES[UpgradeTree.theme_of(Projector.THEMES, "coin_limit_1")]
	var with_glyph := UpgradeTree.theme_plate(treasury, unit, 30.0)
	var without := UpgradeTree.theme_plate(treasury.slice(0, 5), unit, 30.0)
	assert_float(with_glyph.size.x - without.size.x).is_equal_approx(with_glyph.size.y * (UpgradeTree.BLOCK - UpgradeTree.BLOCK_SUB), 0.01)
	for sub: Array in Projector.SUBHEADINGS:
		assert_int(sub.size()).override_failure_message(sub[0]).is_equal(4)  # No glyph field.
		var bare := UpgradeTree.theme_plate([sub[0], UpgradeTree.sub_spot(Projector, sub)], unit, 30.0)
		assert_that(UpgradeTree.sub_plate(Projector, sub, unit, 30.0)).override_failure_message(sub[0]).is_equal(bare)

func test_zoomed_far_out_a_category_pill_shrinks_to_a_node_titles_smallest_type() -> void:
	var far := UpgradeTree.plate("MARKETING", Vector2.ZERO, 5.0)
	assert_float(far.size.y).is_equal(UpgradeTree.title_font(5.0) * 2.0)
	assert_float(UpgradeTree.plate("MARKETING", Vector2.ZERO, 30.0).size.y).is_greater(far.size.y)


func test_cabbages_out_on_the_mat_cannot_pay_a_tree_node_that_also_costs_cabbages() -> void:
	var save := SaveGame.new()
	var node := DepotResearch.node_data("war_cap_1")  # ¶60K + 25K cabbages.
	save.findings = 60000
	save.stock = 25010
	assert_bool(UpgradeTree.can_pay(node, 60000, save, Vector2i.ZERO)).is_true()
	assert_bool(UpgradeTree.can_pay(node, 60000, save, Vector2i(32, 0))).is_false()  # 32 on the mat: 24,978 in store.


func test_cabbages_paid_on_a_tree_leave_no_more_golden_ones_in_the_store_than_cabbages_there() -> void:
	var save := SaveGame.new()
	var node := DepotResearch.node_data("war_cap_1")
	save.findings = 60000
	save.stock = 25040
	save.golden_stock = 20
	UpgradeTree.pay(node, 60000, save, Vector2i(30, 0))  # 30 plain ones out on the mat: 10 left in store.
	assert_int(save.stock).is_equal(40)
	assert_int(save.golden_stock).is_equal(10)


func test_a_tree_node_bought_in_two_currencies_logs_a_line_for_each() -> void:
	SaveManager.save = SaveGame.new()
	UpgradeTree.log_bought("staff_research", "war_cap_1", DepotResearch.node_data("war_cap_1"), 60000)
	var lines := SaveManager.save.playtest_log
	assert_int(lines.size()).is_equal(2)
	assert_array(lines.map(func(e: Dictionary) -> Array: return [e.currency, e.price])) \
			.contains_exactly_in_any_order([["findings", 60000], ["stock", 25000]])


## A nuclear node's halo is the cabbage green and strong enough to read at a glance (user 2026-12-20:
## the first, faint one went unnoticed), on the projector's sheet and the farm TV alike.
func test_the_nuclear_halo_is_a_clearly_visible_cabbage_green_on_every_sheet() -> void:
	var trees: Array[UpgradeTree] = [auto_free(TREE.instantiate())]
	for path: String in ["res://entities/projector/projector.tscn", "res://entities/farm_tree/farm_tree.tscn"]:
		var host: Node = auto_free(load(path).instantiate())
		trees.append(host.find_child("Tree", true, false) as UpgradeTree)
	for tree: UpgradeTree in trees:
		var glow := tree.nuclear_glow
		assert_float(glow.g).is_greater(maxf(glow.r, glow.b) + 0.3)
		assert_float(glow.a).is_greater_equal(0.5)
	assert_float(UpgradeTree.NUCLEAR_RING * UpgradeTree.NUCLEAR_RINGS).is_greater_equal(0.5)


## User 2026-12-22: square tags everywhere, like the forms.
func test_category_tags_have_square_corners() -> void:
	_tree(Projector, SaveGame.new())
	UpgradeTree._plate_style = null
	await await_idle_frame()
	await await_idle_frame()
	assert_object(UpgradeTree._plate_style).is_not_null()  # Drawn.
	for corner: Corner in [CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_LEFT, CORNER_BOTTOM_RIGHT]:
		assert_int(UpgradeTree._plate_style.get_corner_radius(corner)).is_equal(0)


## Names are only left out far away on the farm tree in chapter 4 (FarmTree); every other tree prints them all.
func test_the_projector_the_depot_and_the_survey_print_every_name_however_far_out() -> void:
	for path: String in ["res://entities/projector/projector.tscn", "res://entities/war/depot/depot_sheet.tscn", "res://entities/telescope/survey_sheet.tscn"]:
		var host: Node = auto_free(load(path).instantiate())
		var trees := host.find_children("*", "UpgradeTree", true, false)
		assert_array(trees).override_failure_message(path).is_not_empty()
		for tree: UpgradeTree in trees:
			assert_bool(tree.far_names).override_failure_message(path).is_false()
	var far := _tree(Projector, SaveGame.new())
	far.home(UpgradeTree.ZOOM_MIN, 0.0)
	far._process(0.0)
	assert_dict(far._names).is_empty()
