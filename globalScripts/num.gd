class_name Num
## The one way every player-facing number is printed (round 2, point 1). The callers add the sign
## ($, ¶) in front. Exceptions with their own look: the coin tally machine's drums, the Findings
## counter and the chute's stock drums (until PRINT LARGER NUMBERS turns them digital: DigitalReadout). Small counts (seconds, staff, "7/24", percentages) stay plain.
## Every formatter writes the decimal mark the way `locale` does (German "12,5K", English "12.5K");
## `locale` defaults to the game's language.

## The suffix ladder from a thousand on, each a thousand times the last, the same in every language (game
## shorthand, the user's feedback of 2026-12-06: letters, never a power of ten): K, M, B, T as players know
## them, then on up the alphabet U (1e15), V, W, X, Y, Z (1e30), then pairs (PAIR_LETTERS) AA (1e33), AB, ...
const SUFFIXES: Array[String] = ["K", "M", "B", "T", "U", "V", "W", "X", "Y", "Z"]
## The letters a pair suffix is made of past Z: the alphabet without I and O (they read as 1 and 0).
## AA..ZZ covers 24² more steps, far past a float's 1.8e308 ("DV").
const PAIR_LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ"


## The languages that write a decimal comma ("12,5K"); every other one (en zh ja ko) writes a point.
const COMMA_LOCALES: Array[String] = ["de", "ru", "uk", "pl", "cs", "tr", "fr", "es", "it", "pt"]


## The decimal mark in `locale`: a comma where the language writes one (COMMA_LOCALES), a point otherwise.
static func point(locale := TranslationServer.get_locale()) -> String:
	return "," if locale.get_slice("_", 0) in COMMA_LOCALES else "."


## `n` grouped in thousands the way `locale` writes them ("4,117"; German "4.117"): the survey's
## incident numbers, "1 IN 4,117".
static func grouped(n: int, locale := TranslationServer.get_locale()) -> String:
	var mark := "." if point(locale) == "," else ","  # Never the decimal mark: "4,000" would read as four.
	var digits := str(n)
	for k in range(digits.length() - 3, 0, -3):
		digits = digits.insert(k, mark)
	return digits


## `n` as the game prints it, in every language:
## - from a thousand on, short: whole thousands "40K", millions "3M" (billions B, trillions T,
##   then up the ladder, see SUFFIXES); anything not whole gets one decimal, cut not rounded
##   ("12.5K", 12.345 is "12.3K", 1.040.000 is "1.0M": never more than there is, never mistaken for whole);
## - under a thousand plain ("999");
## - negatives with "-" in front ("-40K").
static func text(n: int, locale := TranslationServer.get_locale()) -> String:
	var minus := "-" if n < 0 else ""
	var digits := str(absi(n))
	@warning_ignore("integer_division")
	var group := (digits.length() - 1) / 3
	if group == 0:
		return minus + digits
	var whole := digits.left(-group * 3)
	var rest := digits.right(group * 3)
	return minus + whole + ("" if rest == "0".repeat(group * 3) else point(locale) + rest[0]) + suffix(group)


## The letter(s) for a thousand to the power `group` (1: K, 5: U, 10: Z, 11: AA, 12: AB, ...).
static func suffix(group: int) -> String:
	if group <= SUFFIXES.size():
		return SUFFIXES[group - 1]
	var i := group - SUFFIXES.size() - 1
	@warning_ignore("integer_division")
	return PAIR_LETTERS[i / PAIR_LETTERS.length()] + PAIR_LETTERS[i % PAIR_LETTERS.length()]


## The font size `line` is printed at on a fixed surface `width` px wide: `most`, or smaller until
## it fits (never under `least`), so a big number shrinks instead of running off its object.
static func fit_size(font: Font, line: String, width: float, most: int, least := 8) -> int:
	var px := most
	while px > least and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	return px


## Whether `shown` printed in `face` at `px` keeps every line narrower than `room` px: as it is, or wrapped
## at `wrap_at` px (> 0) between words where the language allows, in at most `lines` lines (0: any).
## FitLabel and FitLabel3D shrink until this holds.
static func fits(face: Font, shown: String, px: int, room: float, wrap_at := -1.0, lines := 0) -> bool:
	var paragraph := TextParagraph.new()
	paragraph.add_string(shown, face, px)
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	paragraph.width = wrap_at
	if lines > 0 and paragraph.get_line_count() > lines:
		return false
	for i in paragraph.get_line_count():
		if paragraph.get_line_width(i) > room:
			return false
	return true


## English and German, the languages every layout is drawn and checked in (both csv files): HOME_TEXTS[i]
## is a language's game.csv, then its translations.csv.
const HOME_TEXTS: Array[Translation] = [preload("res://ressources/translations/game.en.translation"),
		preload("res://ressources/translations/translations.en.translation"),
		preload("res://ressources/translations/game.de.translation"),
		preload("res://ressources/translations/translations.de.translation")]
## The smallest share of its size a longer translation shrinks to (home_size): still readable.
const HOME_LEAST := 0.75


## The size text `key` prints at in the current language in `face` where the layout gave it the room it
## takes in English or German at `px` (a tree's titles, a map's lettering): `px`, or smaller until the
## translation is no wider than the wider of those two, never under HOME_LEAST of `px`.
static func home_size(key: String, px: int, face: Font) -> int:
	var room := face.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	for i in range(0, HOME_TEXTS.size(), 2):
		var shown := String(HOME_TEXTS[i].get_message(key))
		if shown == "":
			shown = String(HOME_TEXTS[i + 1].get_message(key))
		if shown != "":
			room = maxf(room, face.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	return fit_size(face, TranslationServer.translate(key), room + 0.5, px, ceili(px * HOME_LEAST))


## Translated `line` in capitals the way `locale` writes them (String.to_upper does not know Turkish:
## there i is İ and ı is I).
static func upper(line: String, locale := TranslationServer.get_locale()) -> String:
	return TextServerManager.get_primary_interface().string_to_upper(line, locale)


## Translated `line` with each word capitalised the way `locale` does it ("BANDİT KAMPI" is "Bandit Kampı").
static func title(line: String, locale := TranslationServer.get_locale()) -> String:
	return TextServerManager.get_primary_interface().string_to_title(line, locale)


## A float count (THE SURVEY's drones and resistance, up to 1e300) on the same ladder as `text` (whole
## drones: the fraction is dropped): at most 999.9 and a suffix ("45V", "1.3AN"), never a power of ten
## (the user's feedback of 2026-12-06); the later letter is the bigger count.
static func big(x: float, locale := TranslationServer.get_locale()) -> String:
	if absf(x) < 1e15:
		return text(int(x), locale)
	var a := minf(absf(x), 1.7e308)  # Never inf: its log has no group.
	var group := floori(log(a) / log(1000.0))
	var m := a / pow(1000.0, group) * (1.0 + 1e-12)
	if m >= 1000.0:
		m /= 1000.0
		group += 1
	elif m < 1.0:
		m *= 1000.0
		group -= 1
	var whole := floori(m)
	var exact := absf(m - whole) <= 1e-9 * m
	var minus := "-" if x < 0.0 else ""
	return minus + str(whole) + ("" if exact else point(locale) + str(floori(m * 10.0) % 10)) + suffix(group)


## `x` with up to `places` decimals, rounded, trailing zeros dropped (String.num: "2.5", "3.0").
static func dec(x: float, places: int, locale := TranslationServer.get_locale()) -> String:
	return String.num(x, places).replace(".", point(locale))


## `x` with exactly `places` decimals, rounded ("%.2f": "1.50").
static func fixed(x: float, places: int, locale := TranslationServer.get_locale()) -> String:
	return (("%." + str(places) + "f") % x).replace(".", point(locale))


## The universe owned (`pct`, in percent) for the survey tape, without the "%". Under 1%: every leading
## zero, then at most 3 significant digits, never past 30 decimals; from 1%: at most 2 decimals. Cut
## (floor), never rounded, trailing zeros dropped. Built from the exponent (a float's %f would print
## noise past 15 digits), so 1e-28 % (Earth alone, at the launch) ends on its own digit: "0.000…0001".
static func percent(pct: float, locale := TranslationServer.get_locale()) -> String:
	if pct <= 0.0:
		return "0"
	var fudge := 1.0 + 1e-12  # 1e-28 / 1e-30 lands a hair under 100: never let float noise cut a digit.
	if pct >= 1.0:
		var cents := int(floorf(pct * 100.0 * fudge))
		@warning_ignore("integer_division")
		return _trimmed(str(cents / 100), str(cents % 100).pad_zeros(2), locale)
	var top := floori(log(pct) / log(10.0))
	var sig := int(floorf(pct / pow(10.0, top - 2) * fudge))
	if sig >= 1000:
		@warning_ignore("integer_division")
		sig /= 10
		top += 1
	elif sig < 100:  # log10 landed a hair high.
		top -= 1
		sig = int(floorf(pct / pow(10.0, top - 2) * fudge))
	var decimals := ("0".repeat(-top - 1) + str(sig)).left(30) if top < 0 else ""
	return _trimmed("0", decimals, locale)


## `whole` and its `decimals` with the trailing zeros (and a bare point) dropped.
static func _trimmed(whole: String, decimals: String, locale: String) -> String:
	while decimals.ends_with("0"):
		decimals = decimals.left(-1)
	return whole if decimals.is_empty() else whole + point(locale) + decimals


## The short scale's names past a million, each a thousand times the last (Num.share; game.csv gives
## each in German's long scale: BILLION is MILLIARDE, TRILLION is BILLION, and so on).
const SCALE: Array[String] = ["MILLION", "BILLION", "TRILLION", "QUADRILLION", "QUINTILLION", "SEXTILLION",
		"SEPTILLION", "OCTILLION", "NONILLION", "DECILLION"]


## A universe share `pct` (%) the way anyone reads it at a glance, everywhere a share is shown (the
## slip, the cards, the tree): from 1% the percent ("25.1 %"); under it "1 IN" how many, cut to two
## or three digits and named ("1 IN 4,000", "1 IN 52 SEXTILLION"; German "1 VON 52 TRILLIARDEN").
## Earth alone at the launch (1e-28 %) is "1 IN 1 NONILLION". Never shows a smaller share than `pct`:
## the count is cut, not rounded.
static func share(pct: float, locale := TranslationServer.get_locale()) -> String:
	if pct <= 0.0:
		return "0 %"
	if pct >= 1.0:
		return percent(pct, locale) + " %"
	var n := 100.0 / pct * (1.0 + 1e-9)  # 1e-28 % is a hair under one nonillion in floats.
	if n < 1e6:
		return String(TranslationServer.translate("1 IN %s")) % grouped(int(n), locale)
	var group := mini(floori(log(n) / log(10.0) / 3.0 + 1e-9), SCALE.size() + 1)
	var m := n / pow(10.0, group * 3)
	var tenths := floori(m * 10.0)
	var count := str(floori(m)) if m >= 10.0 or tenths % 10 == 0 else str(floori(m)) + point(locale) + str(tenths % 10)
	var word := SCALE[group - 2]
	var one := String(TranslationServer.translate("1 " + word))
	var named := one if count == "1" else String(TranslationServer.translate("%s " + word)) % count
	return String(TranslationServer.translate("1 IN %s")) % named
