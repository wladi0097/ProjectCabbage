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
