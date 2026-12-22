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
	paper.set_card(UpgradeDesk.card_data("no_taxes"))  # Needs the war card, does office work.
	assert_object(paper._paper).is_same(PaperNote.PAPER)
	assert_object(paper._kind_icon).is_same(UpgradeCard.KIND_ICONS[UpgradeCard.Kind.OFFICE])


func test_a_space_card_note_is_cut_from_the_blue_header_paper() -> void:
	var paper: PaperNote = auto_free(preload("res://ui/elements/paper_note.tscn").instantiate())
	paper.set_card(UpgradeDesk.card_data("rocket_fins"))  # A war card too: blue wins.
	assert_object(paper._paper).is_same(PaperNote.SPACE_PAPER)
	paper.set_card(UpgradeDesk.card_data("rezone_sun"))
	assert_object(paper._paper).is_same(PaperNote.SPACE_PAPER)
	paper.set_card({id = "space_priority", price = 1000, priority = true, title = "X", body = "Y", needs = ["rocket_engine"]})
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


## Every upgrade body of every tree and the desk, as written in the code.
static func _all_bodies() -> Array:
	var out := []
	for list: Array in [UpgradeDesk.CARDS, Projector.NODES, FarmTree.NODES, SurveyTree.NODES,
			DepotResearch.DEPTS, DepotResearch.GENERAL, DepotResearch.ALL]:
		for entry: Dictionary in list:
			out.append(entry.body)
	return out


func test_no_upgrade_shows_one_of_its_effects_as_the_grey_flavour_line() -> void:
	var locale := TranslationServer.get_locale()
	for lang: String in ["en", "de"]:
		TranslationServer.set_locale(lang)
		var effects := {}  # Every line any body states as an effect, in this language.
		for body: String in _all_bodies():
			for line in PaperNote.flavour_split(TranslationServer.translate(body))[1].split("\n"):
				effects[line] = true
		for body: String in _all_bodies():
			var parts := PaperNote.flavour_split(TranslationServer.translate(body))
			var why := "%s: %s" % [lang, parts[0]]
			assert_str(parts[1].strip_edges()).override_failure_message("%s: no effect" % body).is_not_empty()
			if parts[0] != "":
				# An aside, never a number the upgrade changes: those belong in the effect lines.
				assert_bool(parts[0].contains("%") or parts[0].contains("×")).override_failure_message(why).is_false()
				assert_bool(effects.has(parts[0])).override_failure_message(why).is_false()
	TranslationServer.set_locale(locale)


func test_the_payment_line_fits_the_card_in_every_language_for_every_card() -> void:
	var locale := TranslationServer.get_locale()
	var width := (PaperNote.TEXT_RIGHT - PaperNote.TEXT_LEFT) * PaperNote.SCALE
	var worst := {coins = 1, findings = 1, stock = 1, farms = 1}  # All four currencies (tactics).
	var bills: Array = [worst]
	for card: Dictionary in UpgradeDesk.CARDS:
		bills.append(UpgradeDesk.costs(card))
	for lang: String in TranslationServer.get_loaded_locales():
		TranslationServer.set_locale(lang)
		for bill: Dictionary in bills:
			var size := PaperNote.legend_size(bill)
			var why := "%s %s: %d px at %d" % [lang, bill.keys(), PaperNote.legend_width(bill, size), size]
			assert_float(PaperNote.legend_width(bill, size)).override_failure_message(why).is_less_equal(width)
			assert_int(size).override_failure_message(why).is_greater_equal(16)  # Still readable.
	TranslationServer.set_locale(locale)
	# A short bill keeps the full print.
	assert_int(PaperNote.legend_size({coins = 1})).is_equal(PaperNote.LEGEND_SIZE)


func test_the_papers_punched_holes_and_rulings_line_up_with_the_texture() -> void:
	# The stub repeats after whole holes, and starts where the first piece of it ends.
	assert_float(fmod(PaperNote.STUB_ON.size.y, PaperNote.HOLE)).is_equal(0.0)
	assert_float(PaperNote.STUB_ON.position.y).is_equal(PaperNote.STUB.end.y)
	# Every row the body takes in turn is on the texture, clear of the foot, with its ruled line where the text sits.
	var texture := PaperNote.PAPER.get_image()
	texture.decompress()
	assert_float(PaperNote.ROW.position.y + PaperNote.ROW.size.y * PaperNote.ROWS).is_less_equal(PaperNote.FOOT.position.y)
	for row in PaperNote.ROWS:
		var line := int(PaperNote.ROW.position.y + PaperNote.ROW.size.y * row + PaperNote.RULE_AT)
		assert_float(texture.get_pixel(400, line).v).override_failure_message("row %d" % row).is_greater(texture.get_pixel(400, line - 6).v)
