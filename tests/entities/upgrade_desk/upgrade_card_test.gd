extends GdUnitTestSuite

const GameLocales := preload("res://tests/game_locales.gd")

var _locale: String


func before_test() -> void:
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")


func after_test() -> void:
	TranslationServer.set_locale(_locale)


func test_a_price_shows_its_currency_sign() -> void:
	assert_str(UpgradeCard.price_text(10, "findings")).is_equal("¶10")
	assert_str(UpgradeCard.price_text(130, "coins")).is_equal("$130")


func test_card_prices_print_their_numbers_like_every_other_number() -> void:
	assert_str(UpgradeCard.price_text(1000000, "coins")).is_equal("$1M")
	assert_str(UpgradeCard.price_text(13000, "stock")).is_equal("13K")
	assert_str(UpgradeCard.price_text(4000, "findings")).is_equal("¶4K")
	assert_str(UpgradeCard.price_text(999, "coins")).is_equal("$999")
	assert_str(UpgradeCard.price_text(13500, "stock")).is_equal("13.5K")


func test_no_card_body_writes_a_thousand_with_a_comma_since_the_price_uses_dots() -> void:
	var comma := RegEx.create_from_string("\\d,\\d{3}")
	for card: Dictionary in UpgradeDesk.CARDS:
		assert_object(comma.search(card.body)).override_failure_message(card.id).is_null()


func test_no_card_body_states_the_farms_it_needs_since_its_price_line_shows_them() -> void:
	var needs := RegEx.create_from_string("(?i)(needs|braucht|erfordert) (\\d+|every|all|jeden|alle) .*(farm|hof|höfe)")
	for locale in ["en", "de"]:
		TranslationServer.set_locale(locale)
		for card: Dictionary in UpgradeDesk.CARDS:
			var body := TranslationServer.translate(card.body)
			assert_object(needs.search(body)).override_failure_message("%s: %s" % [locale, card.id]).is_null()
			var farms := UpgradeCard.farms_of(UpgradeDesk.costs(card))
			if farms > 0:
				var count := RegEx.create_from_string("\\b%d (farm|Hof|Höfe)" % farms)
				assert_object(count.search(body)).override_failure_message("%s: %s" % [locale, card.id]).is_null()


func test_a_price_paid_in_cabbages_is_the_number_with_the_cabbage_icon_before_it() -> void:
	var card: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("seasonal_workforce")))
	var coins: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("projector")))
	var price := card.get_node("Look/Price") as Label3D
	var icon := card.get_node("Look/PriceIcon") as Sprite3D

	assert_str(price.text).is_equal("110")
	assert_bool(icon.visible).is_true()
	assert_float(icon.position.x).is_less(price.position.x)
	assert_bool((coins.get_node("Look/PriceIcon") as Sprite3D).visible).is_false()
	# The icon takes room: the cabbage price is wider than its bare number.
	assert_float(UpgradeCard.price_width("60", "stock", 100)).is_greater(UpgradeCard.price_width("60", "coins", 100))


func test_every_card_price_fits_its_box_and_short_ones_keep_the_full_size() -> void:
	for card: Dictionary in UpgradeDesk.CARDS:
		var paid_in: String = card.get("currency", "coins")
		var shown := UpgradeCard.price_text(card.price, paid_in)
		var width := UpgradeCard.price_width(shown, paid_in, UpgradeCard.price_size(shown, paid_in))
		assert_float(width).override_failure_message(shown).is_less_equal(UpgradeCard.PRICE_WIDTH)
	assert_int(UpgradeCard.price_size("$6")).is_equal(UpgradeCard.PRICE_SIZE)
	assert_int(UpgradeCard.price_size("¶3000")).is_less(UpgradeCard.PRICE_SIZE)


func test_a_card_that_only_counts_farms_prints_their_count_and_the_farm_icon_in_the_box_and_nothing_else() -> void:
	var card: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("home_review")))
	var price := card.get_node("Look/Price") as Label3D
	var icon := card.get_node("Look/PriceIcon") as Sprite3D

	assert_str(price.text).is_equal(str(UpgradeDesk.Events.HOME_SELLERS))
	assert_bool(icon.visible).is_true()
	assert_object(icon.texture).is_same(UpgradeCard.FARM_ICON)
	assert_float(icon.position.x).is_greater(price.position.x)  # "5 [farm]": the barn after the count.
	for path in ["Look/Also", "Look/Farms", "Look/FarmIcon"]:  # No "$0", no second count.
		assert_bool((card.get_node(path) as Node3D).visible).override_failure_message(path).is_false()


func test_research_directives_print_their_own_form_line() -> void:
	assert_str(UpgradeCard.form_of(UpgradeDesk.card_data("research_inspection"))).is_equal("FORM 7-R  RESEARCH DIRECTIVE")
	assert_str(UpgradeCard.form_of(UpgradeDesk.card_data("projector"))).is_equal("FORM 7-B  REQUISITION")


func test_a_card_is_paid_from_the_currency_it_names_or_coins_by_default() -> void:
	var coins: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("projector")))
	var findings: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("street_posters")))

	assert_str(coins.currency).is_equal("coins")
	assert_int(coins.price).is_equal(75)
	assert_str(findings.currency).is_equal("findings")
	assert_str(findings.id).is_equal("street_posters")


func test_cabbages_pass_through_a_card_on_its_own_layer() -> void:
	var card: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("radio")))

	assert_int(card.collision_layer).is_equal(UpgradeCard.LAYER)
	assert_int(card.collision_mask).is_equal(0)



func test_every_card_title_and_form_line_fits_its_card_in_every_language() -> void:
	for locale in GameLocales.all():
		TranslationServer.set_locale(locale)
		for card: Dictionary in UpgradeDesk.CARDS:
			var lines: Array[Array] = [[card.title, UpgradeCard.HEADING_SIZE, UpgradeCard.HEADING_BOX],
					[UpgradeCard.form_of(card), UpgradeCard.FORM_SIZE, UpgradeCard.FORM_BOX]]
			for line in lines:
				var shown := TranslationServer.translate(line[0])
				var size := UpgradeCard.fit_size(shown, line[1], line[2])
				assert_bool(UpgradeCard.fits(shown, size, line[2])).override_failure_message("%s: %s" % [locale, shown]).is_true()
				assert_int(size).override_failure_message("%s: %s" % [locale, shown]).is_greater(UpgradeCard.MIN_SIZE)


func test_a_short_title_keeps_the_full_size_and_a_long_word_prints_smaller() -> void:
	assert_int(UpgradeCard.fit_size("PRICE SLATE", UpgradeCard.HEADING_SIZE, UpgradeCard.HEADING_BOX)).is_equal(UpgradeCard.HEADING_SIZE)
	assert_int(UpgradeCard.fit_size("FORSCHUNG: VERBRAUCHERSTIMMUNG", UpgradeCard.HEADING_SIZE, UpgradeCard.HEADING_BOX)).is_less(UpgradeCard.HEADING_SIZE)
	assert_int(UpgradeCard.fit_size("X".repeat(200), UpgradeCard.HEADING_SIZE, UpgradeCard.HEADING_BOX)).is_equal(UpgradeCard.MIN_SIZE)


func test_a_stage_changing_card_is_an_oxblood_priority_form_and_the_rest_plain_stock() -> void:
	for id: String in ["family_farm", "consolidation", "stars"]:  # Only what changes the chapter: the farm, and each chapter's last card.
		var card := UpgradeDesk.card_data(id)
		assert_object(UpgradeCard.paper_tint(card)).override_failure_message(id).is_equal(UpgradeCard.PRIORITY_TINT)
		assert_str(UpgradeCard.form_of(card)).override_failure_message(id).is_equal("FORM 0-P  PRIORITY ACQUISITION")
	# The finale's papers (the memo chain, FINAL DIRECTIVE, the gun card) are priority forms too.
	var finale := ["memo_1", "memo_2", "memo_3", "memo_4", "memo_5", "final_directive", "cabbage_gun"]
	for card: Dictionary in UpgradeDesk.CARDS:
		if card.id not in ["family_farm", "consolidation", "stars"] + finale:
			assert_object(UpgradeCard.paper_tint(card)).override_failure_message(card.id).is_equal(Color.WHITE)
	for id: String in finale:
		assert_object(UpgradeCard.paper_tint(UpgradeDesk.card_data(id))).override_failure_message(id).is_equal(UpgradeCard.PRIORITY_TINT)


func test_the_card_print_is_lit_by_the_lamp_like_the_paper_it_is_on() -> void:
	var card := auto_free(preload("res://entities/upgrade_desk/upgrade_card.tscn").instantiate()) as Node
	for path in ["Look/Form", "Look/Heading", "Look/Price"]:
		assert_bool((card.get_node(path) as Label3D).shaded).override_failure_message(path).is_true()


func test_a_card_in_several_currencies_prints_its_units_in_the_box_and_the_other_prices_left_of_it() -> void:
	var card: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("consolidation")))
	var price := card.get_node("Look/Price") as Label3D
	var also := card.get_node("Look/Also") as Label3D

	assert_str(price.text).is_equal("1.9K")
	assert_bool((card.get_node("Look/PriceIcon") as Sprite3D).visible).is_true()
	assert_bool(also.visible).is_true()
	assert_str(also.text).is_equal("$20K + ¶4K +")
	assert_float(also.position.x).is_less(price.position.x)
	var width := UpgradeCard.also_width(also.text, also.font_size)
	assert_float(also.position.x - width).override_failure_message("in the box").is_greater_equal(UpgradeCard.WIDE_LEFT)


func test_units_stand_in_the_box_with_their_icon_even_on_a_card_priced_in_coins() -> void:
	var bill := UpgradeDesk.costs(UpgradeDesk.card_data("bribery"))
	assert_str(UpgradeCard.boxed_in(bill, "coins")).is_equal("stock")
	assert_str(UpgradeCard.also_text(bill, "stock")).is_equal("+ $350K +")
	assert_str(UpgradeCard.boxed_in({coins = 75}, "coins")).is_equal("coins")
	assert_str(UpgradeCard.boxed_in({farms = 1, coins = 30000}, "coins")).is_equal("coins")


func test_a_card_with_more_than_two_price_items_is_printed_on_the_wide_paper() -> void:
	assert_bool(UpgradeCard.wide({coins = 75})).is_false()
	assert_bool(UpgradeCard.wide({farms = 1, coins = 30000})).is_false()  # Farms count as one item.
	assert_bool(UpgradeCard.wide({farms = 2, coins = 120000, stock = 2500})).is_true()
	for id: String in ["projector", "condense", "bribery", "structured_farm"]:
		var data := UpgradeDesk.card_data(id)
		var card: UpgradeCard = auto_free(UpgradeCard.create(data))
		var paper := (card.get_node("Look/Paper") as MeshInstance3D).material_override as StandardMaterial3D
		var is_wide := UpgradeDesk.costs(data).size() > 2
		assert_object(paper.albedo_texture).override_failure_message(id).is_same(
				(UpgradeCard.WIDE_MATERIAL if is_wide else UpgradeCard.MATERIAL).albedo_texture)


func test_a_priority_form_on_wide_paper_is_the_wide_paper_dyed_oxblood() -> void:
	var data := UpgradeDesk.card_data("consolidation")
	assert_bool(UpgradeCard.wide(UpgradeDesk.costs(data))).is_true()
	var paper := UpgradeCard.paper_of(data)
	assert_object(paper.albedo_texture).is_same(UpgradeCard.WIDE_MATERIAL.albedo_texture)
	assert_object(paper.albedo_color).is_equal(UpgradeCard.PRIORITY_TINT)
	assert_object(UpgradeCard.paper_of(UpgradeDesk.card_data("projector"))).is_same(UpgradeCard.MATERIAL)


func test_on_wide_paper_every_price_stands_in_the_box_right_to_left_with_its_sign() -> void:
	var wide_cards := 0
	for each: Dictionary in UpgradeDesk.CARDS:
		var bill := UpgradeDesk.costs(each)
		if not UpgradeCard.wide(bill):
			continue
		wide_cards += 1
		var size := UpgradeCard.wide_size(bill)
		assert_int(size).override_failure_message(each.id).is_greater(UpgradeCard.MIN_SIZE)
		assert_float(UpgradeCard.wide_width(bill, size)).override_failure_message(each.id).is_less_equal(
				UpgradeCard.WIDE_RIGHT - UpgradeCard.WIDE_LEFT - UpgradeCard.WIDE_PAD * 2.0)
		var card: UpgradeCard = auto_free(UpgradeCard.create(each))
		var also := card.get_node("Look/Also") as Label3D
		var price := card.get_node("Look/Price") as Label3D
		# Every currency signed: $ and ¶ in print, units and farms by their icons.
		var line := also.text + " " + price.text
		if bill.has("coins"):
			assert_bool(line.contains("$")).override_failure_message(each.id).is_true()
		if bill.has("findings"):
			assert_bool(line.contains("¶")).override_failure_message(each.id).is_true()
		assert_bool((card.get_node("Look/PriceIcon") as Sprite3D).visible).override_failure_message(each.id).is_equal(bill.has("stock"))
		assert_bool((card.get_node("Look/FarmIcon") as Sprite3D).visible).override_failure_message(each.id).is_equal(UpgradeCard.farms_of(bill) > 0)
		# Right to left from the box's right edge, the leftmost print still in the box.
		var text := UpgradeCard.TITLE_FONT.get_string_size(price.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * UpgradeCard.PIXEL
		assert_float(price.position.x + text * 0.5).override_failure_message(each.id).is_equal_approx(UpgradeCard.WIDE_RIGHT - UpgradeCard.WIDE_PAD, 0.0005)
		assert_float(also.position.x).override_failure_message(each.id).is_less(price.position.x)
		var leftmost := also.position.x - UpgradeCard.also_width(also.text, size, UpgradeCard.farms_of(bill))
		assert_float(leftmost).override_failure_message(each.id).is_greater_equal(UpgradeCard.WIDE_LEFT + UpgradeCard.WIDE_PAD - 0.0005)
	assert_int(wide_cards).is_greater(3)


func test_on_wide_paper_the_heading_fits_above_the_box_in_every_language() -> void:
	var box_top := 0.047  # The wide box's top edge on the texture.
	for locale in GameLocales.all():
		TranslationServer.set_locale(locale)
		for each: Dictionary in UpgradeDesk.CARDS:
			if not UpgradeCard.wide(UpgradeDesk.costs(each)):
				continue
			var shown := TranslationServer.translate(each.title)
			var size := UpgradeCard.fit_size(shown, UpgradeCard.HEADING_SIZE, UpgradeCard.WIDE_HEADING_BOX)
			assert_int(size).override_failure_message("%s: %s" % [locale, shown]).is_greater(UpgradeCard.MIN_SIZE)
			var card: UpgradeCard = auto_free(UpgradeCard.create(each))
			var heading := card.get_node("Look/Heading") as Label3D
			assert_float(heading.position.z + UpgradeCard.WIDE_HEADING_BOX.y * 0.5).override_failure_message(each.id).is_less(box_top)


func test_a_card_in_one_currency_prints_nothing_beside_its_price_box() -> void:
	for each: Dictionary in UpgradeDesk.CARDS:
		if UpgradeDesk.costs(each).size() == 1:
			assert_str(UpgradeCard.also_text(UpgradeDesk.costs(each), each.get("currency", "coins"))).override_failure_message(each.id).is_empty()
	var card: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("projector")))
	assert_bool((card.get_node("Look/Also") as Label3D).visible).is_false()


func test_farms_a_card_needs_are_printed_left_of_its_price_box_as_their_count_and_the_farm_icon_in_any_language() -> void:
	for locale in GameLocales.all():
		TranslationServer.set_locale(locale)
		assert_str(UpgradeCard.price_text(24, "farms")).is_equal("24")
		assert_str(UpgradeCard.price_text(1, "farms")).is_equal("1")
		assert_str(UpgradeCard.price_text(8, "home_farms")).is_equal("8")  # Home farms print as farms.
		var card: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("negotiation")))
		var also := card.get_node("Look/Also") as Label3D
		var count := card.get_node("Look/Farms") as Label3D
		var icon := card.get_node("Look/FarmIcon") as Sprite3D
		assert_bool(count.visible).is_true()
		assert_bool(icon.visible).is_true()
		assert_str(count.text).is_equal("1")
		assert_object(icon.texture).is_same(UpgradeCard.FARM_ICON)
		assert_str(also.text).is_equal("+")  # "1 [farm] +" and the price in its box: no word for farms.
		assert_str((card.get_node("Look/Price") as Label3D).text).is_equal(UpgradeCard.price_text(UpgradeDesk.card_data("negotiation").price, "coins"))
		# Left to right: the count, the icon, the plus, the price box.
		assert_float(count.position.x).is_less(icon.position.x)
		assert_float(icon.position.x).is_less(also.position.x)
		assert_float(also.position.x).is_less(UpgradeCard.PRICE_AT.x - UpgradeCard.PRICE_WIDTH * 0.5)


func test_the_farm_icon_is_a_little_taller_than_the_print_beside_it_and_lit_and_inked_like_it() -> void:
	var card: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("condense")))
	var also := card.get_node("Look/Also") as Label3D
	var count := card.get_node("Look/Farms") as Label3D
	var icon := card.get_node("Look/FarmIcon") as Sprite3D
	assert_str(count.text).is_equal("1")
	assert_int(count.font_size).is_equal(also.font_size)
	assert_float(icon.pixel_size * icon.texture.get_height()).is_equal_approx(also.font_size * UpgradeCard.PIXEL * UpgradeCard.FARM_EM, 0.0001)
	assert_float(UpgradeCard.FARM_EM).is_greater(UpgradeCard.ICON_EM)
	# Still on its line: under the heading's box, above the paper's edge.
	assert_float(icon.position.z - icon.pixel_size * icon.texture.get_height() * 0.5).is_greater_equal(UpgradeCard.HEADING_BOX.y * 0.5 - 0.01)
	assert_float(icon.position.z + icon.pixel_size * icon.texture.get_height() * 0.5).is_less(UpgradeCard.SIZE.y * 0.5)
	assert_bool(icon.shaded).is_true()
	assert_bool(count.shaded).is_true()
	assert_object(icon.modulate).is_equal(UpgradeCard.INK)
	assert_object(count.modulate).is_equal(UpgradeCard.INK)


func test_a_card_that_needs_no_farm_shows_no_farm_icon() -> void:
	for id: String in ["projector", "consolidation", "offsite_storage"]:
		var card: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data(id)))
		assert_bool((card.get_node("Look/FarmIcon") as Sprite3D).visible).override_failure_message(id).is_false()
		assert_bool((card.get_node("Look/Farms") as Label3D).visible).override_failure_message(id).is_false()


func test_every_card_that_needs_farms_prints_them_and_its_other_prices_on_the_card_left_of_the_box() -> void:
	var with_farms := 0
	for each: Dictionary in UpgradeDesk.CARDS:
		var bill := UpgradeDesk.costs(each)
		var farms := UpgradeCard.farms_of(bill)
		assert_int(farms).override_failure_message(each.id).is_equal(int(each.get("farms", each.get("home_farms", 0))))
		if farms == 0 or bill.size() == 1:
			continue  # Farms alone stand in the price box: test_a_card_that_only_counts_farms_prints_their_count_and_the_farm_icon_in_the_box_and_nothing_else.
		with_farms += 1
		var shown := UpgradeCard.also_text(bill, UpgradeCard.boxed_in(bill, each.get("currency", "coins")))
		assert_bool(shown.begins_with("+")).override_failure_message(each.id).is_true()
		if UpgradeCard.wide(bill):
			continue  # The wide box's row: test_on_wide_paper_every_price_stands_in_the_box_right_to_left_with_its_sign.
		var size := UpgradeCard.also_size(shown, farms)
		assert_int(size).override_failure_message(each.id).is_greater(UpgradeCard.MIN_SIZE)
		assert_float(UpgradeCard.also_width(shown, size, farms)).override_failure_message(each.id).is_less_equal(UpgradeCard.ALSO_WIDTH)
		# The count's left edge is still on the paper.
		var left := UpgradeCard.PRICE_AT.x - UpgradeCard.PRICE_WIDTH * 0.5 - UpgradeCard.ALSO_GAP - UpgradeCard.also_width(shown, size, farms)
		assert_float(left).override_failure_message(each.id).is_greater(-UpgradeCard.SIZE.x * 0.5)
	assert_int(with_farms).is_greater(5)
	# The farms and a second price share the line: sea lanes prints "13 [farm] + $3.000.000 + ¶200.000".
	assert_str(UpgradeCard.also_text(UpgradeDesk.costs(UpgradeDesk.card_data("sea_lanes")), "findings")).is_equal("+ $3M +")


func test_on_paper_a_farm_count_is_drawn_with_the_farm_icon_after_it_and_cabbages_with_theirs_before() -> void:
	assert_object(UpgradeCard.icon_of("farms")).is_same(UpgradeCard.FARM_ICON)
	assert_object(UpgradeCard.icon_of("home_farms")).is_same(UpgradeCard.FARM_ICON)
	assert_object(UpgradeCard.icon_of("stock")).is_same(UpgradeCard.ICON)
	assert_object(UpgradeCard.icon_of("coins")).is_null()
	assert_object(UpgradeCard.icon_of("findings")).is_null()
	assert_bool(UpgradeCard.icon_follows("farms")).is_true()
	assert_bool(UpgradeCard.icon_follows("stock")).is_false()
	# The icon takes room in a row of prices (the note's bill, the press's card).
	assert_float(UpgradeCard.price_width("5", "farms", 100)).is_greater(UpgradeCard.price_width("5", "coins", 100))
	assert_float(UpgradeCard.bill_row_width({farms = 5, stock = 13000}, 34)).is_greater(UpgradeCard.bill_row_width({stock = 13000}, 34))


func test_the_war_line_from_hostile_acquisitions_on_is_war_cards_and_everything_before_is_not() -> void:
	for id: String in ["war_mode", "world_map", "no_taxes", "sea_lanes", "route_planning", "unit_charge",
			"bigger_armies", "tactics", "unit_senior", "unit_pult", "retreat", "unit_courier", "stars"]:
		assert_bool(UpgradeCard.war_card(UpgradeDesk.card_data(id))).override_failure_message(id).is_true()
	for id: String in ["price_slate", "family_farm", "consolidation", "condense", "bribery", "home_review", "coin_merge"]:
		assert_bool(UpgradeCard.war_card(UpgradeDesk.card_data(id))).override_failure_message(id).is_false()
	assert_bool(UpgradeCard.war_card(UpgradeDesk.NOTICE)).is_false()


func test_war_cards_carry_the_orange_header_and_other_cards_the_green_one() -> void:
	for card: Dictionary in UpgradeDesk.CARDS:
		var paper := UpgradeCard.paper_of(card)
		var is_wide := UpgradeCard.wide(UpgradeDesk.costs(card))
		if card.get("priority", false):
			continue  # The oxblood form, below.
		if UpgradeCard.kind_of(card) == UpgradeCard.Kind.SPACE:
			continue  # The blue header, test_the_rockets_first_part_and_every_card_after_it_print_with_the_blue_header.
		var expected: StandardMaterial3D
		if UpgradeCard.kind_of(card) == UpgradeCard.Kind.WAR:
			expected = UpgradeCard.WAR_WIDE_MATERIAL if is_wide else UpgradeCard.WAR_MATERIAL
		else:
			expected = UpgradeCard.WIDE_MATERIAL if is_wide else UpgradeCard.MATERIAL
		assert_object(paper).override_failure_message(card.id).is_same(expected)
	# The war's last card is a chapter change: it stays the oxblood form on plain stock.
	var stars := UpgradeCard.paper_of(UpgradeDesk.card_data("stars"))
	assert_object(stars.albedo_color).is_equal(UpgradeCard.PRIORITY_TINT)
	assert_object(stars.albedo_texture).is_not_same(UpgradeCard.WAR_MATERIAL.albedo_texture)
	assert_object(stars.albedo_texture).is_not_same(UpgradeCard.WAR_WIDE_MATERIAL.albedo_texture)


func test_the_orange_header_is_as_muted_as_the_green_one_and_the_dark_body_is_unchanged() -> void:
	var green := UpgradeCard.MATERIAL.albedo_texture.get_image()
	var orange := UpgradeCard.WAR_MATERIAL.albedo_texture.get_image()
	green.decompress()
	orange.decompress()
	var head_green := green.get_pixel(600, 50)
	var head_orange := orange.get_pixel(600, 50)
	assert_float(head_orange.h).is_between(0.04, 0.11)  # Orange, not red or yellow.
	assert_float(head_orange.s).is_less(0.5)  # Muted, never a bright safety orange.
	assert_float(absf(head_orange.v - head_green.v)).is_less(0.15)
	for at: Vector2i in [Vector2i(600, 300), Vector2i(1000, 600)]:
		# Same source pixels; the VRAM compression may round a step apart (editor vs headless import).
		var a := orange.get_pixelv(at)
		var b := green.get_pixelv(at)
		assert_float(Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()).override_failure_message(str(at)).is_less(0.03)


func test_cards_that_need_the_war_card_only_for_their_timing_but_do_office_work_are_office_cards() -> void:
	for id: String in ["no_taxes", "ops_review_1", "ops_review_2", "annexed_grid", "print_numbers", "critical_mass",
			"nuclear_research", "isotope_seed", "enrichment_cascade",
			"pressure_vessel"]:
		var data := UpgradeDesk.card_data(id)
		assert_bool(UpgradeCard.war_card(data)).override_failure_message(id).is_true()  # Still on the war line by `needs`.
		assert_int(UpgradeCard.kind_of(data)).override_failure_message(id).is_equal(UpgradeCard.Kind.OFFICE)
		var card: UpgradeCard = auto_free(UpgradeCard.create(data))
		assert_object((card.get_node("Look/KindIcon") as Sprite3D).texture).override_failure_message(id).is_same(
				UpgradeCard.KIND_ICONS[UpgradeCard.Kind.OFFICE])
		assert_bool(UpgradeCard.paper_of(data) in [UpgradeCard.MATERIAL, UpgradeCard.WIDE_MATERIAL]) \
				.override_failure_message(id).is_true()


func test_the_war_units_tactics_maps_and_rebel_camps_are_still_war_cards() -> void:
	for id: String in ["war_mode", "world_map", "sea_lanes", "route_planning", "unit_charge", "bigger_armies", "tactics",
			"unit_senior", "unit_pult", "retreat", "unit_courier", "civil_unrest"]:
		var data := UpgradeDesk.card_data(id)
		assert_int(UpgradeCard.kind_of(data)).override_failure_message(id).is_equal(UpgradeCard.Kind.WAR)
		var expected := UpgradeCard.WAR_WIDE_MATERIAL if UpgradeCard.wide(UpgradeDesk.costs(data)) else UpgradeCard.WAR_MATERIAL
		assert_object(UpgradeCard.paper_of(data)).override_failure_message(id).is_same(expected)


func test_a_card_names_only_a_known_type_of_its_own() -> void:
	for card: Dictionary in UpgradeDesk.CARDS:
		if card.has("kind"):
			assert_bool(UpgradeCard.KIND_NAMES.has(card.kind)).override_failure_message(card.id).is_true()


func test_the_rockets_first_part_and_every_card_after_it_print_with_the_blue_header() -> void:
	for id: String in ["rocket_engine", "rocket_nose", "survey_drone", "replication_clause", "rezone_sun"]:
		var card := UpgradeDesk.card_data(id)
		assert_bool(UpgradeCard.space_card(card)).override_failure_message(id).is_true()
		var expected := UpgradeCard.SPACE_WIDE_MATERIAL if UpgradeCard.wide(UpgradeDesk.costs(card)) else UpgradeCard.SPACE_MATERIAL
		assert_object(UpgradeCard.paper_of(card)).override_failure_message(id).is_same(expected)
	# The nuclear cards and the war line before the rocket are not space cards.
	for id: String in ["nuclear_research", "tactics", "civil_unrest"]:
		assert_bool(UpgradeCard.space_card(UpgradeDesk.card_data(id))).override_failure_message(id).is_false()
	assert_bool(UpgradeCard.space_card(UpgradeDesk.NOTICE)).is_false()


func test_a_priority_space_form_stays_the_dyed_stock() -> void:
	var form := {id = "space_priority", price = 1000, priority = true, title = "X", needs = ["rezone_sun"]}
	assert_bool(UpgradeCard.space_card(form)).is_true()
	var paper := UpgradeCard.paper_of(form)
	assert_object(paper.albedo_color).is_equal(UpgradeCard.PRIORITY_TINT)
	assert_object(paper.albedo_texture).is_same(UpgradeCard.MATERIAL.albedo_texture)


func test_each_card_type_prints_its_own_glyph_in_the_header_corner() -> void:
	var samples := {
		price_slate = UpgradeCard.Kind.OFFICE, research_inspection = UpgradeCard.Kind.RESEARCH,
		tactics = UpgradeCard.Kind.WAR, rocket_engine = UpgradeCard.Kind.SPACE, family_farm = UpgradeCard.Kind.PRIORITY,
	}
	var seen := {}
	for id: String in samples:
		var data := UpgradeDesk.card_data(id)
		assert_int(UpgradeCard.kind_of(data)).override_failure_message(id).is_equal(samples[id])
		var card: UpgradeCard = auto_free(UpgradeCard.create(data))
		var glyph := (card.get_node("Look/KindIcon") as Sprite3D).texture
		assert_object(glyph).override_failure_message(id).is_same(UpgradeCard.KIND_ICONS[samples[id]])
		seen[glyph] = true
	assert_int(seen.size()).is_equal(UpgradeCard.Kind.size())  # Five types, five different glyphs.
	assert_int(UpgradeCard.kind_of(UpgradeDesk.NOTICE)).is_equal(UpgradeCard.Kind.OFFICE)


func test_a_cards_glyph_and_its_header_band_always_agree() -> void:
	var headers := {
		UpgradeCard.Kind.OFFICE: [UpgradeCard.MATERIAL, UpgradeCard.WIDE_MATERIAL],
		UpgradeCard.Kind.RESEARCH: [UpgradeCard.MATERIAL, UpgradeCard.WIDE_MATERIAL],
		UpgradeCard.Kind.WAR: [UpgradeCard.WAR_MATERIAL, UpgradeCard.WAR_WIDE_MATERIAL],
		UpgradeCard.Kind.SPACE: [UpgradeCard.SPACE_MATERIAL, UpgradeCard.SPACE_WIDE_MATERIAL],
	}
	for data: Dictionary in UpgradeDesk.CARDS:
		var card: UpgradeCard = auto_free(UpgradeCard.create(data))
		var glyph := (card.get_node("Look/KindIcon") as Sprite3D).texture
		var kind: UpgradeCard.Kind = UpgradeCard.KIND_ICONS.find_key(glyph)
		var paper := (card.get_node("Look/Paper") as MeshInstance3D).material_override as StandardMaterial3D
		if kind == UpgradeCard.Kind.PRIORITY:
			assert_object(paper.albedo_color).override_failure_message(data.id).is_equal(UpgradeCard.PRIORITY_TINT)
		else:
			assert_bool(paper in headers[kind]).override_failure_message(data.id).is_true()


func test_a_priority_form_prints_the_priority_glyph_whatever_line_it_is_on() -> void:
	for id: String in ["family_farm", "consolidation", "stars", "memo_1", "cabbage_gun"]:
		var card: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data(id)))
		assert_object((card.get_node("Look/KindIcon") as Sprite3D).texture).override_failure_message(id).is_same(
				UpgradeCard.KIND_ICONS[UpgradeCard.Kind.PRIORITY])
	var space_form := {id = "space_priority", price = 1000, priority = true, title = "X", needs = ["rezone_sun"]}
	assert_int(UpgradeCard.kind_of(space_form)).is_equal(UpgradeCard.Kind.PRIORITY)


func test_the_form_line_never_runs_into_the_type_glyph_in_any_language() -> void:
	var card: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("price_slate")))
	var glyph := card.get_node("Look/KindIcon") as Sprite3D
	var glyph_left := glyph.position.x - glyph.texture.get_width() * glyph.pixel_size * 0.5
	var form_x := (card.get_node("Look/Form") as Node3D).position.x
	var forms := ["FORM 7-B  REQUISITION", "FORM 7-R  RESEARCH DIRECTIVE", "FORM 0-P  PRIORITY ACQUISITION",
			"UNAFFILIATED STAFF ASSOCIATION", "BOARD CORRESPONDENCE", "MEMO 0-0  STANDING NOTICE"]
	for locale in GameLocales.all():
		TranslationServer.set_locale(locale)
		for form: String in forms:
			var shown := TranslationServer.translate(form)
			var size := UpgradeCard.fit_size(shown, UpgradeCard.FORM_SIZE, UpgradeCard.FORM_BOX)
			var half := UpgradeCard.TITLE_FONT.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * UpgradeCard.PIXEL * 0.5
			assert_float(form_x + half).override_failure_message("%s: %s" % [locale, shown]).is_less(glyph_left)
		assert_float(form_x - UpgradeCard.FORM_BOX.x * 0.5).is_greater(-UpgradeCard.SIZE.x * 0.5)
	# The glyph sits inside the header band (the texture's top 112 of 640 px) and on the paper.
	var side := glyph.texture.get_height() * glyph.pixel_size
	assert_float(glyph.position.z - side * 0.5).is_greater(-UpgradeCard.SIZE.y * 0.5)
	assert_float(glyph.position.z + side * 0.5).is_less(-UpgradeCard.SIZE.y * 0.5 + UpgradeCard.SIZE.y * 112.0 / 640.0)
	assert_float(glyph.position.x + glyph.texture.get_width() * glyph.pixel_size * 0.5).is_less(UpgradeCard.SIZE.x * 0.5)


func test_a_former_staff_memo_is_typed_slightly_crooked_and_a_plain_form_square() -> void:
	var memo: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("memo_1")))
	var plain: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("memo_5")))
	var turn := func(card: UpgradeCard) -> float:
		return (card.get_node("Look/Heading") as Node3D).transform.basis.x.signed_angle_to(Vector3.RIGHT, Vector3.UP)
	assert_float(absf(turn.call(memo))).is_between(0.02, 0.06)
	assert_float(absf(turn.call(plain))).is_less(0.001)
	assert_str((memo.get_node("Look/Form") as Label3D).text).is_equal("UNAFFILIATED STAFF ASSOCIATION")


func test_a_long_name_and_subline_title_breaks_after_its_colon_never_leaving_a_word_alone() -> void:
	var split := UpgradeCard.heading_text("FINAL DIRECTIVE: HOME MARKET", UpgradeCard.HEADING_BOX)
	assert_str(split).is_equal("FINAL DIRECTIVE:\nHOME MARKET")
	assert_bool(UpgradeCard.fits(split, UpgradeCard.fit_size(split, UpgradeCard.HEADING_SIZE, UpgradeCard.HEADING_BOX), UpgradeCard.HEADING_BOX)).is_true()
	assert_str(UpgradeCard.heading_text("RE: HQ", UpgradeCard.HEADING_BOX)).is_equal("RE: HQ")  # Fits on one line: untouched.
	assert_str(UpgradeCard.heading_text("NUCLEAR FAMILY", UpgradeCard.HEADING_BOX)).is_equal("NUCLEAR FAMILY")


## `save` on the SYSTEM board with its first `ours` bodies ours (Earth first).
func _bodies(ours: int) -> SaveGame:
	var board := PackedByteArray()
	board.resize(13)
	for i in ours:
		board[i] = Survey.OURS
	var save := SaveGame.new()
	save.survey_owner = board
	return save


func test_an_unmet_count_prints_an_empty_box_and_fades_the_price_and_a_met_one_a_ticked_box() -> void:
	var data := UpgradeDesk.card_data("replication_clause")
	var card: UpgradeCard = auto_free(UpgradeCard.create(data))
	add_child(card)
	var wait := card.get_node("Look/ShareWait") as Label3D
	var box := card.get_node("Look/WaitBox") as Sprite3D
	var icon := card.get_node("Look/WaitIcon") as Sprite3D
	var price := card.get_node("Look/Price") as Label3D
	var short := _bodies(1)
	card.show_share_wait(UpgradeDesk.share_wait(data, short), SurveyGate.line(data, short))
	assert_str(wait.text).is_equal("1/2")  # The planet icon names the unit: no word beside it.
	assert_bool(box.visible and icon.visible).is_true()
	assert_object(box.texture).is_same(SurveyGate.BOX_OFF)
	assert_object(icon.texture).is_same(SurveyGate.ICON.planets)
	assert_that(price.modulate).is_equal(UpgradeCard.WAIT_INK)
	var met := _bodies(2)
	card.show_share_wait(UpgradeDesk.share_wait(data, met), SurveyGate.line(data, met))
	assert_bool(wait.visible).is_true()  # Kept once met, ticked.
	assert_str(wait.text).is_equal("2/2")
	assert_object(box.texture).is_same(SurveyGate.BOX_ON)
	assert_that(price.modulate).is_equal(UpgradeCard.INK)
	card.show_share_wait("")  # No count at all (the rocket's wait over): nothing printed.
	assert_bool(wait.visible or box.visible or icon.visible).is_false()


func test_the_line_a_waiting_card_prints_is_big_enough_to_read_and_stays_beside_the_price_box() -> void:
	var card: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("launch_authorisation")))
	add_child(card)
	var wait := card.get_node("Look/ShareWait") as Label3D
	var price := card.get_node("Look/Price") as Label3D
	for line: String in ["NEEDS THE ROCKET BUILT ON THE PAD", "BENÖTIGT DIE FERTIGE RAKETE AUF DER STARTRAMPE"]:
		card.show_share_wait(line)
		assert_int(wait.font_size).override_failure_message(line).is_greater_equal(56)  # Was 50: unreadable.
		var box := Vector2(wait.width * UpgradeCard.PIXEL, UpgradeCard.WAIT_HEIGHT)
		assert_bool(UpgradeCard.fits(line, wait.font_size, box)).override_failure_message(line).is_true()
		# It ends before the price box.
		assert_float(UpgradeCard.WAIT_LEFT + box.x).is_less(price.position.x - UpgradeCard.PRICE_WIDTH * 0.5)


func test_every_survey_count_line_fits_its_card_in_every_language_beside_its_box_icon_and_prices() -> void:
	var save := SaveGame.new()
	save.universe_owned = 100.0  # Every count met: the widest text, need over need.
	for locale: String in GameLocales.all():
		TranslationServer.set_locale(locale)
		for data: Dictionary in UpgradeDesk.CARDS:
			if SurveyGate.unit_of(data) == "":
				continue
			var card: UpgradeCard = auto_free(UpgradeCard.create(data))
			add_child(card)
			var gate := SurveyGate.line(data, save)
			card.show_share_wait("", gate)
			var wait := card.get_node("Look/ShareWait") as Label3D
			var where := "%s %s" % [data.id, locale]
			assert_int(wait.font_size).override_failure_message(where).is_greater_equal(56)
			var room := Vector2(wait.width * UpgradeCard.PIXEL, UpgradeCard.WAIT_HEIGHT)
			assert_bool(UpgradeCard.fits(gate.text, wait.font_size, room)).override_failure_message(where).is_true()
			assert_float(wait.position.x - (card.get_node("Look/WaitIcon") as Sprite3D).position.x).override_failure_message(where).is_greater(UpgradeCard.WAIT_ICON * 0.5)
			assert_float(wait.position.x + room.x).override_failure_message(where).is_less(card._prices_left())

func test_a_card_dealt_ahead_prints_what_to_approve_first_on_its_own_row_readable_in_every_language() -> void:
	var stacked := 0
	for locale: String in GameLocales.all():
		TranslationServer.set_locale(locale)
		for data: Dictionary in UpgradeDesk.CARDS:
			if not UpgradeCard.stacked(data):
				continue
			stacked += 1
			var card: UpgradeCard = auto_free(UpgradeCard.create(data))
			add_child(card)
			var wait := card.get_node("Look/ShareWait") as Label3D
			var heading := card.get_node("Look/Heading") as Label3D
			# Every form it can wait for first, with the most still missing behind it (the longest "+N").
			var waits: Array = data.waits
			for first: String in waits:
				var line := TranslationServer.translate(UpgradeDesk.WAITS_FOR) % TranslationServer.translate(UpgradeDesk.card_data(first).title) + " +%d" % (waits.size() - 1)
				card.show_share_wait(line)
				var lay := UpgradeCard.stack_layout(line, TranslationServer.translate(data.title))
				var where := "%s %s: %s (%d, heading %d)" % [data.id, locale, line, wait.font_size, heading.font_size]
				assert_int(wait.font_size).override_failure_message(where).is_greater_equal(60)  # Was 40 beside the prices: unreadable.
				assert_bool(UpgradeCard.fits(line, wait.font_size, Vector2(UpgradeCard.STACK_WIDTH, lay.wait_height + 1e-6))).override_failure_message(where).is_true()
				assert_float(wait.position.x + UpgradeCard.STACK_WIDTH).override_failure_message(where).is_less_equal(UpgradeCard.WIDE_RIGHT)
				# Over the price box, under the heading, which keeps under the form line and stays the bigger print.
				assert_float(wait.position.z + lay.wait_height * 0.5).override_failure_message(where).is_less_equal(UpgradeCard.STACK_BOTTOM + 1e-6)
				assert_float(heading.position.z + lay.heading_box.y * 0.5).override_failure_message(where).is_less_equal(wait.position.z - lay.wait_height * 0.5)
				assert_float(heading.position.z - lay.heading_box.y * 0.5).override_failure_message(where).is_greater_equal(UpgradeCard.STACK_TOP - 1e-6)
				assert_bool(UpgradeCard.fits(heading.text, heading.font_size, lay.heading_box)).override_failure_message(where).is_true()
				assert_int(heading.font_size).override_failure_message(where).is_greater_equal(wait.font_size)
			# Once nothing is missing the heading stands as on any wide card again.
			card.show_share_wait("")
			assert_bool(wait.visible).is_false()
			assert_float(heading.position.z).is_equal_approx(-0.005 - UpgradeCard.WIDE_HEADING_UP, 1e-6)
	TranslationServer.set_locale("en")
	assert_int(stacked).is_greater_equal(2 * GameLocales.all().size())


func test_a_card_dropped_onto_the_press_falls_under_the_head_and_its_hop_never_rises_into_it() -> void:
	var pad := UpgradeDesk.PAD
	# The head can be cranked down a little (under CLEAR) when a card is let go; the card may rock.
	var head := UpgradeDesk.HEAD_BOTTOM - UpgradeDesk.HEAD_DROP * UpgradeDesk.CLEAR
	var rock := UpgradeCard.FLUTTER * UpgradeCard.PRESS_ROCK * UpgradeCard.SIZE.x * 0.5
	for offset: Vector3 in [Vector3.ZERO, Vector3(0.15, 0.0, 0.1), Vector3(-0.12, 0.0, -0.15)]:
		# Let go at the hand's carry height (press space: the press stands on the desk at 0.75).
		var start := pad + offset + Vector3.UP * (UpgradeCard.DRAG_HEIGHT - 0.75 - pad.y)
		var last := start.y
		for i in 101:
			var p := i / 100.0
			var y := UpgradeCard.press_path(start, pad, p).y
			if p <= UpgradeCard.PRESS_FALL:
				assert_float(y).is_less_equal(last + 0.0001)  # Falling, never rising.
			else:
				assert_float(y + rock).is_less(head)
			last = y
		assert_vector(UpgradeCard.press_path(start, pad, 1.0)).is_equal_approx(pad, Vector3.ONE * 0.0001)


func test_a_fee_prints_in_the_prices_weight_and_a_wait_line_bold() -> void:
	var card: UpgradeCard = auto_free(UpgradeCard.create(UpgradeDesk.card_data("family_farm")))
	add_child(card)
	var line := card.get_node("Look/ShareWait") as Label3D
	card.show_share_wait("", {}, "¶50% +")
	assert_int(line.outline_size).is_equal((card.get_node("Look/Price") as Label3D).outline_size)
	card.show_share_wait("APPROVE FIRST")
	assert_int(line.outline_size).is_equal(UpgradeCard.WAIT_OUTLINE)
