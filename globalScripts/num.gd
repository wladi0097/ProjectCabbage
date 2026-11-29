class_name Num
## The one way every player-facing number is printed (round 2, point 1). The callers add the sign
## ($, ¶) in front. Exceptions with their own look: the coin tally machine's drums, the Findings
## counter and the chute's stock drums (until PRINT LARGER NUMBERS turns them digital: DigitalReadout). Small counts (seconds, staff, "7/24", percentages) stay plain.
## Every formatter writes the decimal mark the way `locale` does (German "12,5K", English "12.5K");
## `locale` defaults to the game's language.

## The short scale from a thousand on, each a thousand times the last (game shorthand in every language).
const SUFFIXES := "KMBTQ"


## The decimal mark in `locale`: a comma in German, a point otherwise.
static func point(locale := TranslationServer.get_locale()) -> String:
	return "," if locale.begins_with("de") else "."


## `n` as the game prints it, in every language:
## - from a thousand on, short: whole thousands "40K", millions "3M" (billions B, trillions T,
##   quadrillions Q and up, the same way); anything not whole gets one decimal, cut not rounded
##   ("12.5K", 12.345 is "12.3K", 1.040.000 is "1.0M": never more than there is, never mistaken for whole);
## - under a thousand plain ("999");
## - negatives with "-" in front ("-40K").
static func text(n: int, locale := TranslationServer.get_locale()) -> String:
	var minus := "-" if n < 0 else ""
	var digits := str(absi(n))
	for step in range(SUFFIXES.length() - 1, -1, -1):
		var zeros := 3 + step * 3
		if digits.length() > zeros:
			var whole := digits.left(-zeros)
			var rest := digits.right(zeros)
			return minus + whole + ("" if rest == "0".repeat(zeros) else point(locale) + rest[0]) + SUFFIXES[step]
	return minus + digits


## The short scale past Q, for the float counts `text` cannot hold: quintillions Qi (1e18), then Sx, Sp,
## Oc, No, Dc, Ud, Dd, Td, Qt, Qd, Sd (1e51), St (1e54), each a thousand times the last.
const BIG_SUFFIXES: Array[String] = ["Qi", "Sx", "Sp", "Oc", "No", "Dc", "Ud", "Dd", "Td", "Qt", "Qd", "Sd", "St"]


## A float count (drones, resistance: up to 1e300) in the same short scale as `text`, everywhere one
## shows (the board never jumps from "300Q" to a power of ten): under 1e18 `text` (whole drones: the
## fraction is dropped), then BIG_SUFFIXES with one decimal, cut not rounded ("45Qi", "13.4Sd"). Past
## the last suffix (1e57, only the holdings' untouchable 1e300 resistance) a power of ten ("1e300").
static func big(x: float, locale := TranslationServer.get_locale()) -> String:
	if absf(x) < 1e18:
		return text(int(x), locale)
	var e := floori(log(absf(x)) / log(10.0))
	var m := absf(x) / pow(10.0, e) * (1.0 + 1e-12)
	if m >= 10.0:
		m /= 10.0
		e += 1
	elif m < 1.0:
		m *= 10.0
		e -= 1
	var minus := "-" if x < 0.0 else ""
	@warning_ignore("integer_division")
	var group := e / 3 - 6  # 1e18 is BIG_SUFFIXES[0].
	if group < BIG_SUFFIXES.size():
		var shown := m * pow(10.0, e % 3)
		var tenths := floori(shown * 10.0)
		var cut := str(floori(shown)) + ("" if tenths % 10 == 0 else point(locale) + str(tenths % 10))
		return minus + cut + BIG_SUFFIXES[group]
	var t := floori(m * 10.0)
	return minus + str(floori(m)) + ("" if t % 10 == 0 else point(locale) + str(t % 10)) + "e" + str(e)


## `x` with up to `places` decimals, rounded, trailing zeros dropped (String.num: "2.5", "3.0").
static func dec(x: float, places: int, locale := TranslationServer.get_locale()) -> String:
	return String.num(x, places).replace(".", point(locale))


## `x` with exactly `places` decimals, rounded ("%.2f": "1.50").
static func fixed(x: float, places: int, locale := TranslationServer.get_locale()) -> String:
	return (("%." + str(places) + "f") % x).replace(".", point(locale))


## The universe owned (`pct`, in percent) for the survey tape, without the "%". Under 1%: every leading
## zero, then at most 3 significant digits, never past 30 decimals; from 1%: at most 6 decimals. Cut
## (floor), never rounded, trailing zeros dropped. Built from the exponent (a float's %f would print
## noise past 15 digits), so 1e-28 % (Earth alone, at the launch) ends on its own digit: "0.000…0001".
static func percent(pct: float, locale := TranslationServer.get_locale()) -> String:
	if pct <= 0.0:
		return "0"
	var fudge := 1.0 + 1e-12  # 1e-28 / 1e-30 lands a hair under 100: never let float noise cut a digit.
	if pct >= 1.0:
		var micro := int(floorf(pct * 1e6 * fudge))
		@warning_ignore("integer_division")
		return _trimmed(str(micro / 1000000), str(micro % 1000000).pad_zeros(6), locale)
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
		return String(TranslationServer.translate("1 IN %s")) % Survey.grouped(int(n), locale)
	var group := mini(floori(log(n) / log(10.0) / 3.0 + 1e-9), SCALE.size() + 1)
	var m := n / pow(10.0, group * 3)
	var tenths := floori(m * 10.0)
	var count := str(floori(m)) if m >= 10.0 or tenths % 10 == 0 else str(floori(m)) + point(locale) + str(tenths % 10)
	var word := SCALE[group - 2]
	var one := String(TranslationServer.translate("1 " + word))
	var named := one if count == "1" else String(TranslationServer.translate("%s " + word)) % count
	return String(TranslationServer.translate("1 IN %s")) % named
