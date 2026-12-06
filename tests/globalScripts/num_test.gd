extends GdUnitTestSuite
## The tests without a locale are the English rules (the machine running them may be German).

var _locale: String


func before_test() -> void:
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")


func after_test() -> void:
	TranslationServer.set_locale(_locale)


func test_the_default_locale_is_the_games_language() -> void:
	assert_str(Num.text(12500)).is_equal("12.5K")
	TranslationServer.set_locale("de")
	assert_str(Num.text(12500)).is_equal("12,5K")


func test_whole_millions_read_as_m() -> void:
	assert_str(Num.text(3000000)).is_equal("3M")
	assert_str(Num.text(16000000)).is_equal("16M")


func test_a_million_that_is_not_whole_shows_one_decimal_cut_not_rounded() -> void:
	assert_str(Num.text(1500000)).is_equal("1.5M")
	assert_str(Num.text(1234567)).is_equal("1.2M")
	assert_str(Num.text(1999999)).is_equal("1.9M")
	assert_str(Num.text(1040000)).is_equal("1.0M")


func test_whole_thousands_read_as_k() -> void:
	assert_str(Num.text(1000)).is_equal("1K")
	assert_str(Num.text(40000)).is_equal("40K")
	assert_str(Num.text(500000)).is_equal("500K")


func test_thousands_that_are_not_whole_read_as_k_with_one_decimal_cut_not_rounded() -> void:
	assert_str(Num.text(12500)).is_equal("12.5K")
	assert_str(Num.text(12345)).is_equal("12.3K")
	assert_str(Num.text(1500)).is_equal("1.5K")
	assert_str(Num.text(1040)).is_equal("1.0K")
	assert_str(Num.text(999999)).is_equal("999.9K")


func test_numbers_under_a_thousand_stay_plain() -> void:
	assert_str(Num.text(999)).is_equal("999")
	assert_str(Num.text(0)).is_equal("0")


func test_the_sign_goes_in_front() -> void:
	assert_str(Num.text(-40000)).is_equal("-40K")
	assert_str(Num.text(-1234)).is_equal("-1.2K")
	assert_str(Num.text(-1500000)).is_equal("-1.5M")


func test_billions_trillions_and_quadrillions_read_as_b_t_u_like_millions() -> void:
	assert_str(Num.text(3000000000)).is_equal("3B")
	assert_str(Num.text(16000000000)).is_equal("16B")
	assert_str(Num.text(4500000000)).is_equal("4.5B")
	assert_str(Num.text(1999999999)).is_equal("1.9B")
	assert_str(Num.text(12000000000000)).is_equal("12T")
	assert_str(Num.text(3100000000000000)).is_equal("3.1U")
	assert_str(Num.text(-4500000000)).is_equal("-4.5B")


func test_just_under_a_billion_still_reads_in_millions() -> void:
	assert_str(Num.text(999999999)).is_equal("999.9M")


func test_past_a_thousand_quadrillion_the_next_letter_takes_over() -> void:
	assert_str(Num.text(9223372036854775807)).is_equal("9.2V")


func test_under_one_percent_the_tape_keeps_every_leading_zero_and_three_digits_cut_not_rounded() -> void:
	assert_str(Num.percent(3.3e-23)).is_equal("0." + "0".repeat(22) + "33")
	assert_str(Num.percent(3.2199e-20)).is_equal("0." + "0".repeat(19) + "321")
	assert_str(Num.percent(0.123999)).is_equal("0.123")
	assert_str(Num.percent(0.5)).is_equal("0.5")
	assert_str(Num.percent(0.0)).is_equal("0")


func test_the_tape_never_prints_past_thirty_decimals() -> void:
	assert_str(Num.percent(1.234e-29)).is_equal("0." + "0".repeat(28) + "12")  # The third digit would be the 31st.
	assert_str(Num.percent(4e-31)).is_equal("0")


func test_from_one_percent_the_tape_shows_at_most_two_decimals_cut_not_rounded() -> void:
	assert_str(Num.percent(1.0)).is_equal("1")
	assert_str(Num.percent(25.1)).is_equal("25.1")
	assert_str(Num.percent(12.3456789)).is_equal("12.34")
	assert_str(Num.percent(99.99999999)).is_equal("99.99")
	assert_str(Num.percent(100.0)).is_equal("100")


func test_earth_is_the_last_digit_on_the_first_line() -> void:
	# At the launch only Earth is ours: 1 of 1e30 Earths, 1e-28 %: 0.0000000000000000000000000001%.
	assert_str(Num.percent(100.0 * 1.0 / 1e30)).is_equal("0." + "0".repeat(27) + "1")


func test_survey_counts_climb_the_letter_ladder_cut_not_rounded() -> void:
	assert_str(Num.big(150000.0)).is_equal("150K")
	assert_str(Num.big(2.7)).is_equal("2")
	assert_str(Num.big(9.99e14)).is_equal("999T")
	assert_str(Num.big(1e15)).is_equal("1U")
	assert_str(Num.big(3e17)).is_equal("300U")
	assert_str(Num.big(4.5e19)).is_equal("45V")
	assert_str(Num.big(1.69e20)).is_equal("169V")
	assert_str(Num.big(1.234e21)).is_equal("1.2W")
	assert_str(Num.big(1.04e30)).is_equal("1.0Z")  # Not whole: never mistaken for 1Z.
	assert_str(Num.big(1e33)).is_equal("1AA")
	assert_str(Num.big(1.34217728e52)).is_equal("13.4AG")
	assert_str(Num.big(-2.5e21)).is_equal("-2.5W")
	assert_str(Num.big(1e300)).is_equal("1DT")


func test_the_ladder_runs_k_m_b_t_then_on_up_the_alphabet_then_pairs() -> void:
	var ladder: Array[String] = []
	for group in range(1, 14):
		ladder.append(Num.suffix(group))
	assert_array(ladder).is_equal(["K", "M", "B", "T", "U", "V", "W", "X", "Y", "Z", "AA", "AB", "AC"])


func test_suffixes_are_unique_and_never_hold_an_i_or_an_o() -> void:
	var seen := {}
	for group in range(1, 110):
		var s := Num.suffix(group)
		assert_bool(seen.has(s)).override_failure_message(s).is_false()
		seen[s] = true
		assert_bool(s.contains("I") or s.contains("O")).override_failure_message(s).is_false()


func test_a_later_suffix_always_means_a_bigger_count() -> void:
	# From T on (K, M, B, T are the familiar four): same length alphabetical, a pair after every single letter.
	for group in range(4, 109):
		var a := Num.suffix(group)
		var b := Num.suffix(group + 1)
		assert_bool(b.length() > a.length() or (b.length() == a.length() and b > a)).override_failure_message(a + " " + b).is_true()


func test_no_number_the_game_shows_is_written_as_a_power_of_ten() -> void:
	var x := 1.0
	while x < 1.7e308:
		for shown in [Num.big(x), Num.big(-x), Num.big(x, "de")]:
			for mark in ["×", "10^", "e+", "E+", "e-", "inf", "nan"]:
				assert_str(shown).override_failure_message(shown).not_contains(mark)
		x *= 7.3
	assert_str(Num.big(INF)).is_equal("170DV")  # A float's top, never "inf".


func test_every_magnitude_up_to_a_floats_top_gets_a_letter_and_a_mantissa_under_a_thousand() -> void:
	var x := 1000.0
	while x < 1.7e308:
		var shown := Num.big(x)
		var mantissa := shown.rstrip("ABCDEFGHJKLMNPQRSTUVWXYZ")
		assert_str(shown).override_failure_message(shown).is_not_equal(mantissa)
		assert_bool(mantissa.is_valid_float() and float(mantissa) >= 1.0 and float(mantissa) < 1000.0).override_failure_message(shown).is_true()
		assert_int(shown.length() - mantissa.length()).override_failure_message(shown).is_less_equal(2)
		x *= 3.7


func test_a_survey_count_is_never_wider_than_the_power_of_ten_it_replaced() -> void:
	# Every board, slip and readout was laid out to fit "-8.8×10³⁰⁸" (the widest the old way could print);
	# the widest ladder count (four digits, a pair) fits that room in the survey's face, in every language.
	var face := preload("res://assets/fonts/tip_font.tres") as Font
	var room := face.get_string_size("-8.8×10³⁰⁸", HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	for widest in ["-888.8WW", "-888.8DV", "-888,8MW"]:
		assert_float(face.get_string_size(widest, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x).override_failure_message(widest).is_less_equal(room)

func test_german_writes_a_decimal_comma_in_the_short_scale() -> void:
	assert_str(Num.text(333000, "de")).is_equal("333K")
	assert_str(Num.text(12500, "de")).is_equal("12,5K")
	assert_str(Num.text(1040000, "de_DE")).is_equal("1,0M")
	assert_str(Num.text(-4500000000, "de")).is_equal("-4,5B")
	assert_str(Num.text(999, "de")).is_equal("999")


func test_english_keeps_the_decimal_point_in_the_short_scale() -> void:
	assert_str(Num.text(12500, "en")).is_equal("12.5K")
	assert_str(Num.text(1040000, "en_US")).is_equal("1.0M")


func test_every_language_that_writes_a_decimal_comma_gets_one_and_the_rest_a_point() -> void:
	for locale: String in ["de", "ru", "uk", "pl", "cs", "tr", "fr", "es", "it", "pt", "pt_BR", "fr_CA"]:
		assert_str(Num.point(locale)).override_failure_message(locale).is_equal(",")
		assert_str(Num.text(12500, locale)).override_failure_message(locale).is_equal("12,5K")
	for locale: String in ["en", "en_GB", "zh", "zh_CN", "ja", "ko"]:
		assert_str(Num.point(locale)).override_failure_message(locale).is_equal(".")
		assert_str(Num.text(12500, locale)).override_failure_message(locale).is_equal("12.5K")

func test_german_writes_a_decimal_comma_in_big_numbers() -> void:
	assert_str(Num.big(1.34217728e52, "de")).is_equal("13,4AG")
	assert_str(Num.big(2.5e5, "de")).is_equal("250K")
	assert_str(Num.big(1.5e3, "de")).is_equal("1,5K")
	assert_str(Num.big(1.34217728e52, "en")).is_equal("13.4AG")


func test_german_writes_a_decimal_comma_on_the_survey_tape() -> void:
	assert_str(Num.percent(1e-28, "de")).is_equal("0," + "0".repeat(27) + "1")
	assert_str(Num.percent(12.3456789, "de")).is_equal("12,34")
	assert_str(Num.percent(100.0, "de")).is_equal("100")
	assert_str(Num.percent(1e-28, "en")).is_equal("0." + "0".repeat(27) + "1")


func test_decimals_round_and_drop_trailing_zeros_with_the_locale_mark() -> void:
	assert_str(Num.dec(1.25, 2, "en")).is_equal("1.25")
	assert_str(Num.dec(1.25, 2, "de")).is_equal("1,25")
	assert_str(Num.dec(3.0, 2, "de")).is_equal("3,0")
	assert_str(Num.dec(2.46, 1, "de")).is_equal("2,5")


func test_fixed_decimals_keep_every_place_with_the_locale_mark() -> void:
	assert_str(Num.fixed(1.5, 2, "en")).is_equal("1.50")
	assert_str(Num.fixed(1.5, 2, "de")).is_equal("1,50")
	assert_str(Num.fixed(99.99999, 6, "de")).is_equal("99,999990")


func test_a_universe_share_under_one_percent_reads_as_one_in_a_named_number() -> void:
	assert_str(Num.share(1e-28, "en")).is_equal("1 IN 1 NONILLION")  # Earth alone, at the launch.
	assert_str(Num.share(1.0e-22, "en")).is_equal("1 IN 1 SEPTILLION")
	assert_str(Num.share(1.93e-21, "en")).is_equal("1 IN 51 SEXTILLION")  # Cut, never rounded down to a bigger share.
	assert_str(Num.share(3.1e-11, "en")).is_equal("1 IN 3.2 TRILLION")
	assert_str(Num.share(0.025, "en")).is_equal("1 IN 4,000")
	assert_str(Num.share(0.5, "en")).is_equal("1 IN 200")


func test_a_universe_share_from_one_percent_reads_as_a_plain_percent() -> void:
	assert_str(Num.share(25.1, "en")).is_equal("25.1 %")
	assert_str(Num.share(100.0, "en")).is_equal("100 %")


func test_a_universe_share_reads_in_german_on_the_long_scale() -> void:
	TranslationServer.set_locale("de")
	assert_str(Num.share(1e-28, "de")).is_equal("1 VON 1 QUINTILLION")
	assert_str(Num.share(1.93e-21, "de")).is_equal("1 VON 51 TRILLIARDEN")
	assert_str(Num.share(3.1e-11, "de")).is_equal("1 VON 3,2 BILLIONEN")
	assert_str(Num.share(0.025, "de")).is_equal("1 VON 4.000")
	TranslationServer.set_locale("en")


func test_a_number_too_wide_for_its_surface_shrinks_until_it_fits_and_a_short_one_keeps_its_size() -> void:
	var font: Font = preload("res://assets/fonts/Oswald.ttf")
	var wide := Num.fit_size(font, "$25.3K", 100.0, 96)
	assert_int(wide).is_less(96)
	assert_float(font.get_string_size("$25.3K", HORIZONTAL_ALIGNMENT_LEFT, -1, wide).x).is_less_equal(100.0)
	assert_int(Num.fit_size(font, "$2", 100.0, 96)).is_equal(96)
	assert_int(Num.fit_size(font, "$25.3K", 1.0, 96, 12)).is_equal(12)


func test_capitals_follow_the_language_so_a_turkish_i_keeps_its_dot() -> void:
	assert_str(Num.upper("istanbul ılık", "tr")).is_equal("İSTANBUL ILIK")
	assert_str(Num.upper("istanbul", "en")).is_equal("ISTANBUL")
	assert_str(Num.upper("straße", "de")).is_equal("STRASSE")
	assert_str(Num.upper("東京", "ja")).is_equal("東京")


func test_a_title_capitalises_each_word_the_way_its_language_does() -> void:
	assert_str(Num.title("REBEL CAMP", "en")).is_equal("Rebel Camp")
	assert_str(Num.title("İSYANCI KAMPI", "tr")).is_equal("İsyancı Kampı")


func test_text_no_wider_than_in_english_or_german_keeps_its_size() -> void:
	var face: Font = preload("res://assets/fonts/oswald_font.tres")
	var was := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	assert_int(Num.home_size("LEDGER", 40, face)).is_equal(40)
	TranslationServer.set_locale("de")
	assert_int(Num.home_size("LEDGER", 40, face)).is_equal(40)
	TranslationServer.set_locale(was)


func test_a_translation_wider_than_english_and_german_shrinks_to_their_width_but_never_under_three_quarters() -> void:
	var face: Font = preload("res://assets/fonts/oswald_font.tres")
	var was := TranslationServer.get_locale()
	# A made-up row whose Russian runs far wider than its key, so no real translation has to stay long.
	var key := "TEST PLATE"
	var extra := Translation.new()
	extra.locale = "ru"
	extra.add_message(key, "ИСПЫТАТЕЛЬНАЯ ТАБЛИЧКА")
	TranslationServer.add_translation(extra)
	TranslationServer.set_locale("ru")
	var shown := TranslationServer.translate(key)
	var room := 0.0
	for home: String in [key, String(Num.HOME_TEXTS[2].get_message(key))]:
		room = maxf(room, face.get_string_size(home, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x)
	var px := Num.home_size(key, 40, face)
	assert_float(face.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x).is_greater(room + 0.5)
	assert_int(px).is_less(40)
	assert_bool(px == ceili(40 * Num.HOME_LEAST) or face.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room + 0.5).is_true()
	assert_int(Num.home_size("NO SUCH KEY " + "X".repeat(5), 40, face)).is_equal(40)  # Untranslated: as wide as itself.
	TranslationServer.remove_translation(extra)
	TranslationServer.set_locale(was)
	assert_float(Num.HOME_LEAST).is_greater_equal(0.75)
