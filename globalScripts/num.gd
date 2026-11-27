class_name Num
## The one way every player-facing number is printed (round 2, point 1). The callers add the sign
## ($, ¶) in front. Exceptions with their own look: the coin tally machine's drums, the Findings
## counter and the chute's stock drums (until PRINT LARGER NUMBERS turns them digital: DigitalReadout). Small counts (seconds, staff, "7/24", percentages) stay plain.

## The short scale from a thousand on, each a thousand times the last (game shorthand in every language).
const SUFFIXES := "KMBTQ"


## `n` as the game prints it, in every language:
## - from a thousand on, short: whole thousands "40K", millions "3M" (billions B, trillions T,
##   quadrillions Q and up, the same way); anything not whole gets one decimal, cut not rounded
##   ("12.5K", 12.345 is "12.3K", 1.040.000 is "1.0M": never more than there is, never mistaken for whole);
## - under a thousand plain ("999");
## - negatives with "-" in front ("-40K").
static func text(n: int) -> String:
	var minus := "-" if n < 0 else ""
	var digits := str(absi(n))
	for step in range(SUFFIXES.length() - 1, -1, -1):
		var zeros := 3 + step * 3
		if digits.length() > zeros:
			var whole := digits.left(-zeros)
			var rest := digits.right(zeros)
			return minus + whole + ("" if rest == "0".repeat(zeros) else "." + rest[0]) + SUFFIXES[step]
	return minus + digits


## A float count past what `text` holds (drones, resistance: up to 1e300): `text`'s short scale under
## 1e18 (whole drones: the fraction is dropped), then one decimal of the power of ten, cut not
## rounded ("1.3e52", "1e300").
static func big(x: float) -> String:
	if absf(x) < 1e18:
		return text(int(x))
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
	return ("-" if x < 0.0 else "") + whole + ("" if tenths % 10 == 0 else "." + str(tenths % 10)) + "e" + str(e)


## The universe owned (`pct`, in percent) for the survey tape, without the "%": 30 decimals under 1%,
## 6 from 1%, cut not rounded. Built from the exponent (a float's %f would print noise past 15 digits),
## so 1e-28 % (Earth alone, at the launch) ends on its own digit: "0.000…0001" and two zeros.
static func percent(pct: float) -> String:
	var decimals := 30 if pct < 1.0 else 6
	if pct <= 0.0:
		return "0." + "0".repeat(decimals)
	var top := floori(log(pct) / log(10.0))
	var digits := str(roundi(pct / pow(10.0, top - 14)))  # The 15 digits a float holds, from 10^top down.
	top += digits.length() - 15
	var out := ""
	for e in range(maxi(top, 0), -decimals - 1, -1):
		var k := top - e
		out += digits[k] if k >= 0 and k < digits.length() else "0"
		if e == 0:
			out += "."
	return out
