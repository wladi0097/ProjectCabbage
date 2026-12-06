extends GdUnitTestSuite

const WorldRegister := preload("res://entities/map_table/world_register.gd")
const SpoilsSlip := preload("res://entities/map_table/spoils_slip.gd")

var _real_save: SaveGame
var _locale: String


func before_test() -> void:
	_real_save = SaveManager.save
	SaveManager.save = _camp_save()
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")


func after_test() -> void:
	SaveManager.save = _real_save
	TranslationServer.set_locale(_locale)


## Chapter 4 with the camps out and a camp standing, five minutes of output sampled.
func _camp_save() -> SaveGame:
	var save := SaveGame.new()
	save.created = 1234
	save.coin_limit = 2000000000
	save.findings_limit = 20000000
	save.storage_cap = 5000000
	save.stamped = PackedStringArray([SaveGame.DESK_CARD, BanditCamp.CARD])
	_earn(save, 5, 600000, 9000, 1200)
	BanditCamp.spawn(save)
	return save


func _earn(save: SaveGame, minutes: int, coins: int, findings: int, cabbages: int) -> void:
	for m in minutes:
		for s in 60:
			save.coins_earned += floori(coins / 60.0)
			save.findings_earned += floori(findings / 60.0)
			save.tractor_harvested += floori(cabbages / 60.0)
			BanditCamp.sample(save, 1.0)


func _sheet() -> WorldRegister:
	var sheet: WorldRegister = auto_free(load("res://entities/map_table/world_sheet.tscn").instantiate())
	add_child(sheet)
	sheet.open = 1.0
	return sheet


func _slip(sheet: WorldRegister) -> SpoilsSlip:
	return sheet.get_node("Page/Sheet/Spoils") as SpoilsSlip


func _printed(paid: Dictionary) -> PackedStringArray:
	return PackedStringArray([Num.text(paid.coins), Num.text(paid.findings), Num.text(paid.stock)])


func test_a_standing_rebel_camp_shows_a_slip_with_what_taking_it_pays() -> void:
	var sheet := _sheet()
	sheet.show_spoils()
	var slip := _slip(sheet)
	assert_bool(slip.visible).is_true()
	assert_array(Array(slip.amounts())).is_equal(Array(_printed(BanditCamp.payout(SaveManager.save))))
	assert_str(slip.amounts()[0]).is_not_equal("0")


func test_with_no_camp_standing_there_is_no_slip() -> void:
	var sheet := _sheet()
	BanditCamp.win(SaveManager.save)
	sheet.show_spoils()
	assert_bool(_slip(sheet).visible).is_false()


func test_the_slip_shows_exactly_what_a_win_pays_even_against_the_limits() -> void:
	var save := SaveManager.save
	for limited: bool in [false, true]:
		if limited:  # Nearly full: the reward is cut to what still fits.
			save.coins = save.coin_limit - 1000
			save.findings = save.findings_limit - 10
			save.stock = save.storage_cap - 5
		var shown := BanditCamp.payout(save)
		var paid := BanditCamp.win(save.duplicate(true))
		assert_dict(shown).is_equal(paid)


func test_the_slip_follows_the_reward_as_the_output_changes() -> void:
	var sheet := _sheet()
	sheet.show_spoils()
	var earlier := _slip(sheet).amounts()
	_earn(SaveManager.save, 5, 6000000, 90000, 12000)
	sheet.show_spoils()
	assert_array(Array(_slip(sheet).amounts())).is_not_equal(Array(earlier))
	assert_array(Array(_slip(sheet).amounts())).is_equal(Array(_printed(BanditCamp.payout(SaveManager.save))))


func test_the_slip_never_covers_farm_tags_names_the_clock_the_title_block_or_its_pin() -> void:
	var sheet := _sheet()
	var save := SaveManager.save
	var paper := Rect2(Vector2.ZERO, MapSheet.SIZE * MapSheet.PIXELS_PER_METRE)
	for i in 120:
		BanditCamp.spawn(save)
		sheet.show_spoils()
		var slip := _slip(sheet)
		var box := Rect2(slip.position, slip.size)
		assert_bool(paper.grow(-SpoilsSlip.MARGIN).encloses(box)).override_failure_message("camp %d: slip off the paper" % save.bandit_camp).is_true()
		for other in sheet.spoils_blocked(save.bandit_camp):
			assert_bool(box.intersects(other)).override_failure_message("camp %d: slip %s covers %s" % [save.bandit_camp, box, other]).is_false()


func test_a_slip_lies_on_the_first_free_side_and_else_where_it_covers_least() -> void:
	var paper := Rect2(0, 0, 3200, 1800)
	var slip := Vector2(300, 300)
	var at := Vector2(1600, 900)
	assert_vector(SpoilsSlip.place(at, slip, [], paper)).is_equal(at + Vector2(60, -150))  # Right of the pin.
	var right: Array[Rect2] = [Rect2(1650, 700, 400, 400)]
	assert_vector(SpoilsSlip.place(at, slip, right, paper)).is_equal(at + Vector2(-360, -150))  # Then left.
	var all: Array[Rect2] = [Rect2(0, 0, 3200, 1800)]
	var forced := SpoilsSlip.place(at, slip, all, paper)
	assert_bool(paper.grow(-SpoilsSlip.MARGIN).encloses(Rect2(forced, slip))).is_true()  # Nowhere free: still on the paper.


func test_the_slip_text_fits_in_every_language() -> void:
	var slip: SpoilsSlip = auto_free(load("res://entities/map_table/spoils_slip.tscn").instantiate())
	add_child(slip)
	var widest := Num.text(987654321098)
	for locale in TranslationServer.get_loaded_locales():
		TranslationServer.set_locale(locale)
		for path: String in ["Title", "Line"]:
			var label := slip.get_node(path) as FitLabel
			var shown := TranslationServer.translate(label.text)
			var px := ceili(label.design_size() * FitLabel.READABLE)
			assert_bool(Num.fits(label.get_theme_font(&"font"), shown, px, label.size.x)).override_failure_message("%s: %s does not fit" % [locale, shown]).is_true()
		var amount := slip.get_node("Coins/Amount") as Label
		assert_bool(Num.fits(amount.get_theme_font(&"font"), Num.text(987654321098, locale), amount.get_theme_font_size(&"font_size"), amount.size.x)).override_failure_message("%s: %s does not fit" % [locale, widest]).is_true()
