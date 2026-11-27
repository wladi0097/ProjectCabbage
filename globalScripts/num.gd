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


## A float count past what `text` holds (drones, resistance: up to 1e300): `text`'s short scale under
## 1e18 (whole drones: the fraction is dropped), then one decimal of the power of ten, cut not
## rounded ("1.3e52", "1e300").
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
	var tenths := floori(m * 10.0)
	var whole := str(floori(m))
	return ("-" if x < 0.0 else "") + whole + ("" if tenths % 10 == 0 else point(locale) + str(tenths % 10)) + "e" + str(e)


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
