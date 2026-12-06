extends Control
## SPOILS: a small paper slip lying on the world sheet beside the rebel camp's marker
## (spoils_slip.tscn, under the sheet's page so it is printed and rolled with it). It shows, a row per
## reward with the tally's own signs ($, the cabbage, ¶), what recovering the camp would pay now
## (BanditCamp.payout). WorldRegister fills it, shows it while a camp stands and lays it on the first
## free spot around the marker (place).

## How far the slip's near edge lies from the marker's point (px of the art): the nearest free ring
## from GAP_FIRST out to GAP_LAST, every GAP_STEP.
const GAP_FIRST := 60.0
const GAP_STEP := 40.0
const GAP_LAST := 900.0
## The directions tried on each ring (degrees, 0 right, 90 below), in order: the sides, then between.
const SIDES: Array[float] = [0, 180, 90, 270, 30, 150, 330, 210, 60, 120, 300, 240,
		15, 165, 345, 195, 45, 135, 315, 225, 75, 105, 285, 255]
## Kept clear of the sheet's edge (its grid frame) (px).
const MARGIN := 110.0

@onready var _coins: Label = $Coins/Amount
@onready var _findings: Label = $Findings/Amount
@onready var _stock: Label = $Stock/Amount


## Prints `paid` ({coins, findings, stock}) in the player's locale. Whether any number changed.
func fill(paid: Dictionary) -> bool:
	var before := amounts()
	_coins.text = Num.text(int(paid.get("coins", 0)))
	_findings.text = Num.text(int(paid.get("findings", 0)))
	_stock.text = Num.text(int(paid.get("stock", 0)))
	return amounts() != before


## The numbers printed, top to bottom: coins, Findings, cabbages.
func amounts() -> PackedStringArray:
	return PackedStringArray([_coins.text, _findings.text, _stock.text])


## Where a slip `slip` big lies (its top left corner, px) beside the marker at `at`: the first spot
## on the rings x SIDES, nearest ring first, that stays MARGIN inside `paper` and touches none of
## `blocked`; with none free, the one on the paper overlapping them least.
static func place(at: Vector2, slip: Vector2, blocked: Array[Rect2], paper: Rect2) -> Vector2:
	var room := paper.grow(-MARGIN)
	var best := Vector2.INF
	var least := INF
	for ring in ceili((GAP_LAST - GAP_FIRST) / GAP_STEP) + 1:
		for degrees in SIDES:
			var side := Vector2.from_angle(deg_to_rad(degrees))
			var reach := absf(side.x) * slip.x / 2.0 + absf(side.y) * slip.y / 2.0  # Centre to the near edge.
			var centre := at + side * (GAP_FIRST + ring * GAP_STEP + reach)
			var box := Rect2((centre - slip / 2.0).round(), slip)
			if not room.encloses(box):
				continue
			var covered := 0.0
			for other in blocked:
				covered += box.intersection(other).get_area()
			if covered == 0.0:
				return box.position
			if covered < least:
				least = covered
				best = box.position
	return best if best != Vector2.INF else (room.position + room.size - slip).min(at.max(room.position))
