extends GdUnitTestSuite


func test_an_upgrade_body_opens_with_its_flavour_line_and_then_the_real_description() -> void:
	assert_array(PaperNote.flavour_split("Morale is a deliverable.\nA radio on the desk.")) \
			.is_equal(PackedStringArray(["Morale is a deliverable.", "A radio on the desk."]))
	assert_array(PaperNote.flavour_split("Seed packs cost half.")).is_equal(PackedStringArray(["", "Seed packs cost half."]))


func test_flavour_is_slanted_like_italics() -> void:
	var slanted := PaperNote.italic(PaperNote.BODY_FONT) as FontVariation
	assert_float(slanted.variation_transform.x.y).is_greater(0.0)
	assert_object(PaperNote.italic(PaperNote.BODY_FONT)).is_same(slanted)


func test_the_flavour_line_is_written_in_a_darker_ink_than_the_description() -> void:
	assert_object(PaperNote.line_ink(0, 20)).is_equal(PaperNote.FLAVOUR_INK)
	assert_object(PaperNote.line_ink(20, 20)).is_equal(PaperNote.INK)
	assert_float(PaperNote.FLAVOUR_INK.get_luminance()).is_less(PaperNote.INK.get_luminance())


func test_the_paper_of_a_card_in_several_currencies_prints_every_price_in_a_row() -> void:
	var bill := UpgradeDesk.costs(UpgradeDesk.card_data("consolidation"))
	var each := 0.0
	for paid_in: String in bill:
		each += UpgradeCard.price_width(UpgradeCard.price_text(bill[paid_in], paid_in), paid_in, 34, 1.0)
	assert_float(UpgradeCard.bill_row_width(bill, 34)).is_greater(each)  # Every price, with gaps between.
	var paper: PaperNote = auto_free(preload("res://ui/elements/paper_note.tscn").instantiate())
	paper.set_card(UpgradeDesk.card_data("consolidation"))
	assert_dict(paper._bill).is_equal(bill)
	# The row fits the writing's width.
	assert_float(UpgradeCard.bill_row_width(bill, PaperNote.PRICE_SIZE)).is_less((PaperNote.TEXT_RIGHT - PaperNote.TEXT_LEFT) * PaperNote.SCALE)


func test_a_war_card_note_is_cut_from_the_orange_header_paper_and_a_plain_card_from_the_green() -> void:
	var paper: PaperNote = auto_free(preload("res://ui/elements/paper_note.tscn").instantiate())
	paper.set_card(UpgradeDesk.card_data("tactics"))
	assert_object(paper._paper).is_same(PaperNote.WAR_PAPER)
	paper.set_card(UpgradeDesk.card_data("projector"))
	assert_object(paper._paper).is_same(PaperNote.PAPER)
	paper.set_card(UpgradeDesk.card_data("stars"))  # The oxblood form stays on the plain stock.
	assert_object(paper._paper).is_same(PaperNote.PAPER)


func test_a_space_card_note_is_cut_from_the_blue_header_paper() -> void:
	var paper: PaperNote = auto_free(preload("res://ui/elements/paper_note.tscn").instantiate())
	paper.set_card(UpgradeDesk.card_data("rocket_fins"))  # A war card too: blue wins.
	assert_object(paper._paper).is_same(PaperNote.SPACE_PAPER)
	paper.set_card(UpgradeDesk.card_data("rezone_sun"))
	assert_object(paper._paper).is_same(PaperNote.SPACE_PAPER)
	paper.set_card({id = "space_priority", price = 1000, priority = true, title = "X", body = "Y", needs = ["telescope"]})
	assert_object(paper._paper).is_same(PaperNote.PAPER)


func test_a_card_note_names_what_every_currency_sign_on_its_bill_means() -> void:
	var legend := PaperNote.legend({coins = 190000000, findings = 3700000, stock = 150000})
	assert_array(legend).is_equal([["coins", "$", "COINS"], ["findings", "¶", "FINDINGS"], ["stock", "", "CABBAGES"]])
	assert_array(PaperNote.legend({farms = 5, home_farms = 8, coins = 1})).is_equal([["farms", "", "FARMS HELD"], ["coins", "$", "COINS"]])
	var german := {}
	var table := FileAccess.open("res://ressources/translations/game.csv", FileAccess.READ)
	while not table.eof_reached():
		var row := table.get_csv_line()
		if row.size() >= 3 and not row[2].is_empty():
			german[row[0]] = row[2]
	for word: String in [PaperNote.LEGEND_HEAD] + PaperNote.TENDER.values():
		assert_bool(german.has(word)).override_failure_message("no German for " + word).is_true()
	# The legend's strip makes the note taller than the reminder slip with no bill.
	var paper: PaperNote = auto_free(preload("res://ui/elements/paper_note.tscn").instantiate())
	paper.set_card({id = "x", price = 0, title = "X", body = "Y"})
	var bare := paper.custom_minimum_size.y
	paper.set_card({id = "x", price = 10, title = "X", body = "Y"})
	assert_float(paper.custom_minimum_size.y).is_greater(bare)
