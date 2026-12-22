class_name UpgradeCard
extends StaticBody3D
## One requisition form, showing its heading and price. Hovered, it emits `hover_changed` and the
## UpgradeDesk decides whether it lifts (`lift`) and shows its full text on screen (only in the tray).
## The hand pinches it by its near left corner; held, the card hangs from that pinch. Let go, it emits
## `dropped` and the UpgradeDesk decides where it goes. Every move is a short paper arc with a
## flutter, so cards never teleport. Cabbages pass through it (its own collision layer).
## A stage-changing card (an UpgradeDesk.CARDS entry with `priority`: the family farm, a chapter's last card) is a
## priority form: the same stock dyed oxblood (PRIORITY_TINT), so it stands out in the tray.

signal dropped(card: UpgradeCard)
## Hovered or not; `instant` when it was picked up, so its text goes at once instead of fading.
signal hover_changed(card: UpgradeCard, on: bool, instant: bool)

const SIZE := Vector2(0.36, 0.2)
const LAYER := 8
const MATERIAL := preload("res://assets/materials/card_paper.tres")
## A `crooked` card's heading is typed this far off square (radians, about 2 degrees).
const CROOKED := 0.035
## The priority form's dye, multiplied into the card paper (above 1 to lift the dark stock).
const PRIORITY_TINT := Color(1.3, 0.86, 0.8)
const DRAG_HEIGHT := 0.9
## Hovered in the tray, the paper lifts this far off the stack over HOVER_TIME.
const HOVER_LIFT := 0.035
const HOVER_TIME := 0.14
## A nudge (nudge) lifts the paper NUDGE_LIFT and slides it NUDGE_SLIDE (m) over NUDGE_OUT s, rocks it
## this many radians each way, NUDGE_STEP s a swing, and brings it back the same way.
const NUDGE_LIFT := 0.07
const NUDGE_SLIDE := 0.05
const NUDGE_OUT := 0.2
const NUDGE_ROCK := 0.12
const NUDGE_STEP := 0.08
## Held, the card rises to DRAG_HEIGHT at this rate (per second); sideways it moves 1:1 with the hand.
const HOLD_RISE := 20.0
## A move takes FLY_TIME and arcs ARC high; dealt cards come from off-screen left, slower and higher.
const FLY_TIME := 0.3
const ARC := 0.12
## Onto the press (press_to): PRESS_TIME long, falling for its first PRESS_FALL, then hopping
## PRESS_HOP high (under the head even with the lever a little down), rocking PRESS_ROCK of a flutter.
const PRESS_TIME := 0.34
const PRESS_FALL := 0.4
const PRESS_HOP := 0.03
const PRESS_ROCK := 0.25
const DEAL_FROM := Vector3(-1.75, 0.95, 0.6)
const DEAL_TIME := 0.55
const DEAL_ARC := 0.15
## Flutter: the paper rocks this many radians on the way, settling as it lands.
const FLUTTER := 0.35
const BLINK_TIME := 0.12
const SHAKE := 0.012
## Off-white print on dark carbon stock.
const INK := Color(0.9, 0.89, 0.84)
const DENIED_RED := Color(0.9, 0.12, 0.08)
## A card short of its universe share (show_share_wait) prints its prices in this faded ink, and the
## share it needs bottom left (Look/ShareWait).
const WAIT_INK := Color(0.9, 0.89, 0.84, 0.4)
## The share line (Look/ShareWait) wraps from WAIT_LEFT to WAIT_GAP before the prices on its line
## (wait_box), WAIT_HEIGHT high, in WAIT_SIZE print or smaller to fit: big enough to read from the
## chair. A card that can wait (gated) keeps its heading in WIDE_HEADING_BOX, above the line's two rows.
const WAIT_LEFT := -0.158
const WAIT_GAP := 0.008
const WAIT_HEIGHT := 0.068
const WAIT_SIZE := 84
## A wait line is printed bold (its outline); a `note` is a price like the others (the farm's fee) and is not.
const WAIT_OUTLINE := 8
## A survey count line (SurveyGate.line) starts at WAIT_LEFT with its box (ticked once met) and the
## icon of what it counts (Look/WaitBox, Look/WaitIcon), each WAIT_ICON high; its text starts
## WAIT_ICON_ROOM further right.
const WAIT_ICON := 0.021
const WAIT_ICON_ROOM := WAIT_ICON * 2.0 + 0.006
## A card dealt ahead of the forms it waits for (`waits`, stacked) has prices across its whole width,
## so while it waits its "APPROVE FIRST" line stands on its own above them (stack_layout), from
## WAIT_LEFT to the wide box's right edge, sharing STACK_TOP..STACK_BOTTOM (under the form band, over
## the box) with the heading: one row in WAIT_SIZE print or smaller, never under ONE_ROW_MIN, else two
## rows in TWO_ROW_SIZE print or smaller; the heading takes what is left, STACK_GAP above it.
const STACK_TOP := -0.068
const STACK_BOTTOM := 0.046
const STACK_GAP := 0.003
const STACK_WIDTH := WIDE_RIGHT - WIDE_PAD - WAIT_LEFT
const ONE_ROW_MIN := 72
const TWO_ROW_SIZE := 64
const TITLE_FONT := preload("res://assets/fonts/oswald_font.tres")
## Fine pixels and big font sizes keep the text crisp.
const PIXEL := 0.0003
## The corner the hand pinches, in the card's look space (near left, a little in from the edges).
const PINCH_AT := Vector3(-0.165, 0.0, 0.085)
## The price sits in the ruled box at the bottom right (the texture's box: x 0.096-0.168, z 0.047-0.088),
## in PRICE_SIZE print, smaller when it would not fit PRICE_WIDTH. A card in several currencies
## (UpgradeDesk.costs) prints the others left of the box on its line (Look/Also: "$15K + ¶2K +"),
## ending ALSO_GAP before it, in ALSO_SIZE print or smaller to fit ALSO_WIDTH. Farms it needs stand
## first on that line as their count and the FARM_ICON (Look/Farms, Look/FarmIcon): "5 [farm] + $2.5M +".
const PRICE_AT := Vector3(0.1316, 0.002, 0.0672)
const PRICE_WIDTH := 0.064
const PRICE_SIZE := 110
const ALSO_GAP := 0.006
const ALSO_WIDTH := 0.22
const ALSO_SIZE := 90
## On paper a bill's prices stand in a row, this many font sizes apart.
const BILL_GAP := 0.6
## A price paid in cabbages (currency "stock") has ICON before its number: ICON_EM of the font size
## high (about the digits' height), ICON_GAP of that from the digits.
const ICON := preload("res://assets/sprites/icons/cabbage_icon.svg")
const ICON_EM := 0.9
const ICON_GAP := 0.12
## Farms a card needs (UpgradeDesk.costs "farms", "home_farms") print as their count with FARM_ICON
## after it, the same gap: no word, in any language. FARM_EM of the font size high, taller than the
## digits: a barn has more to show than a cabbage, and in the tray the line is only some 10 px high.
const FARM_ICON := preload("res://assets/sprites/icons/farm_icon.svg")
const FARM_EM := 1.25
const FARM_SIGNS: Array[String] = ["farms", "home_farms"]
## The heading wraps in HEADING_BOX (width, height in metres) under the form line, printed in
## HEADING_SIZE or smaller (fit_size, never under MIN_SIZE). The form line keeps to one line in FORM_BOX,
## centred a little left of the card's middle (Look/Form) to keep clear of the type glyph in the band's
## right corner (Look/KindIcon).
const HEADING_BOX := Vector2(0.33, 0.11)
const HEADING_SIZE := 150
const FORM_BOX := Vector2(0.29, 0.03)
const FORM_SIZE := 60
const MIN_SIZE := 40
## A card with more than two price items (wide: farms count as one) is printed on WIDE_MATERIAL, whose
## box runs the card's writing width (the texture's box: x WIDE_LEFT-WIDE_RIGHT, the same z as the
## small one; tools/make_card_paper_wide.py). Every price stands in it in one print, right to left
## from WIDE_PAD inside its right edge: "2 [farm] + $120K + [cabbage] 2.5K", in WIDE_SIZE or smaller
## to fit (wide_size). Its heading keeps above the box: WIDE_HEADING_BOX, raised WIDE_HEADING_UP.
const WIDE_MATERIAL := preload("res://assets/materials/card_paper_wide.tres")
const WIDE_LEFT := -0.1581
const WIDE_RIGHT := 0.1675
const WIDE_PAD := 0.008
const WIDE_SIZE := 100
const WIDE_HEADING_BOX := Vector2(0.33, 0.095)
const WIDE_HEADING_UP := 0.0075
## The war line's cards (war_card: WAR_CARD and every card after it) print on the same papers with a
## muted rust-orange header band instead of the green (tools/make_card_paper_war.py).
const WAR_CARD := "war_mode"
const WAR_MATERIAL := preload("res://assets/materials/card_paper_war.tres")
const WAR_WIDE_MATERIAL := preload("res://assets/materials/card_paper_wide_war.tres")
## The space cards (space_card: SPACE_CARD and every card after it, the rocket parts and the survey)
## print with a muted cold grey-blue header band instead (tools/make_card_paper_space.py). Checked
## before war_card: every chapter 4 card also counts as a war card (the stars card needs WAR_CARD).
const SPACE_CARD := "rocket_engine"
const SPACE_MATERIAL := preload("res://assets/materials/card_paper_space.tres")
const SPACE_WIDE_MATERIAL := preload("res://assets/materials/card_paper_wide_space.tres")
## A card's type (kind_of), the one rule for both its header band (paper_of, PaperNote) and the glyph
## printed in the band's top right corner (Look/KindIcon): plain desk forms, research directives
## (`research`), the war line, the space line and priority forms (`priority`).
enum Kind {OFFICE, RESEARCH, WAR, SPACE, PRIORITY}
const KIND_ICONS := {
	Kind.OFFICE: preload("res://assets/sprites/icons/card_office_icon.svg"),
	Kind.RESEARCH: preload("res://assets/sprites/icons/card_research_icon.svg"),
	Kind.WAR: preload("res://assets/sprites/icons/card_war_icon.svg"),
	Kind.SPACE: preload("res://assets/sprites/icons/card_space_icon.svg"),
	Kind.PRIORITY: preload("res://assets/sprites/icons/card_priority_icon.svg"),
}
## A card's own `kind` (kind_of), as written in CARDS.
const KIND_NAMES := {"office": Kind.OFFICE, "research": Kind.RESEARCH, "war": Kind.WAR, "space": Kind.SPACE}

var id := ""
var price := 0
## The SaveGame field it is paid from: "coins" ($), "findings" (¶) or "stock" (units).
var currency := "coins"
## Everything it costs, {currency: amount} (UpgradeDesk.costs): price in currency, plus a card's `also`.
var costs := {}

var _held := false
## Held: where the pinch sits relative to the mouse (flat), fixed at the grab so neither jumps.
var _grip := Vector3.ZERO
@onready var _look: Node3D = $Look
@onready var _heading: Label3D = $Look/Heading
@onready var _price: Label3D = $Look/Price
@onready var _price_icon: Sprite3D = $Look/PriceIcon
@onready var _interactable: Interactable = $Interactable
@onready var _share_wait: Label3D = $Look/ShareWait
@onready var _wait_box: Sprite3D = $Look/WaitBox
@onready var _wait_icon: Sprite3D = $Look/WaitIcon
@onready var _prices: Array[Node3D] = [$Look/Price, $Look/PriceIcon, $Look/Also, $Look/Farms, $Look/FarmIcon]
var _lifting: Tween
var _flying: Tween
var _blinking: Tween
## What show_share_wait was last given (a blink puts it back).
var _wait_line := ""
var _wait_gate := {}
var _wait_note := ""
## Whether the wait line has its own row above the prices (stacked), and the heading as translated.
var _stacked := false
var _title := ""
## Each paper (MATERIAL, WIDE_MATERIAL) dyed PRIORITY_TINT, built once: {paper: dyed}.
static var _priority_materials := {}


## A card for `card` (an UpgradeDesk.CARDS entry), its print fitted to the paper.
static func create(card: Dictionary) -> UpgradeCard:
	var made := (load("res://entities/upgrade_desk/upgrade_card.tscn") as PackedScene).instantiate() as UpgradeCard
	made._fill(card)
	return made


func _fill(card: Dictionary) -> void:
	id = card.id
	price = card.get("price", 0)
	currency = card.get("currency", "coins")
	costs = UpgradeDesk.costs(card)
	var is_wide := wide(costs)
	($Look/Paper as MeshInstance3D).material_override = paper_of(card)
	($Look/KindIcon as Sprite3D).texture = KIND_ICONS[kind_of(card)]
	var form := $Look/Form as Label3D
	form.text = form_of(card)
	form.font_size = fit_size(tr(form.text), FORM_SIZE, FORM_BOX)
	# Long titles (German ones above all) print smaller so they stay between the form line and the price box.
	var heading := $Look/Heading as Label3D
	_stacked = stacked(card)
	var raised := is_wide or gated(card)
	var heading_box := WIDE_HEADING_BOX if raised else HEADING_BOX
	_title = tr(card.title)
	heading.text = heading_text(_title, heading_box)
	heading.font_size = fit_size(heading.text, HEADING_SIZE, heading_box)
	if raised:
		heading.position.z -= WIDE_HEADING_UP
	if card.get("crooked", false):  # Typed slightly crooked (the former staff's memos).
		heading.rotate_y(CROOKED)
		form.rotate_y(-CROOKED * 0.6)
	var boxed := boxed_in(costs, currency)
	var shown := price_text(costs.get(boxed, price), boxed)
	var label := $Look/Price as Label3D
	label.text = shown
	var size := wide_size(costs) if is_wide else price_size(shown, boxed)
	label.font_size = size
	# The icon and the number sit centred in the price box together (on wide paper: at its right).
	var icon := $Look/PriceIcon as Sprite3D
	icon.visible = shows_icon(boxed)
	var em := size * PIXEL
	var text := TITLE_FONT.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * PIXEL
	var width := price_width(shown, boxed, size)
	var left := WIDE_RIGHT - WIDE_PAD - width if is_wide else PRICE_AT.x - width * 0.5
	var side := em * icon_em(boxed)
	if icon.visible:
		icon.texture = icon_of(boxed)
		icon.pixel_size = side / icon.texture.get_height()
	# The cabbage icon before the number; a bill of farms alone boxes their count, the farm icon after it.
	var follows := icon_follows(boxed)
	label.position.x = left + text * 0.5 if follows else left + width - text * 0.5
	icon.position = Vector3(left + width - side * 0.5 if follows else left + side * 0.5, PRICE_AT.y, PRICE_AT.z)
	# Left of the box (on wide paper: of the price), right to left: the other prices, then the farm
	# icon and the farms' count.
	var also := $Look/Also as Label3D
	var farms := farms_of(costs)
	also.text = also_text(costs, boxed)
	also.visible = also.text != ""
	also.font_size = size if is_wide else also_size(also.text, farms)
	also.position.x = (left if is_wide else PRICE_AT.x - PRICE_WIDTH * 0.5) - ALSO_GAP
	var count := $Look/Farms as Label3D
	var farm_icon := $Look/FarmIcon as Sprite3D
	count.visible = farms > 0 and boxed not in FARM_SIGNS
	farm_icon.visible = count.visible
	var barn := also.font_size * PIXEL * FARM_EM
	var icon_right := also.position.x - TITLE_FONT.get_string_size(also.text + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, also.font_size).x * PIXEL
	farm_icon.pixel_size = barn / FARM_ICON.get_height()
	farm_icon.position = Vector3(icon_right - barn * 0.5, PRICE_AT.y, PRICE_AT.z)
	count.text = str(farms)
	count.font_size = also.font_size
	count.position.x = icon_right - barn * (1.0 + ICON_GAP)


## Whether `bill` (UpgradeDesk.costs) has more than two price items (farms count as one): it prints on
## the wide paper, every price in the full-width box.
static func wide(bill: Dictionary) -> bool:
	return bill.size() > 2


## The currency whose price stands in the box (on wide paper: rightmost): `bill`'s last
## (UpgradeDesk.costs orders coins, Findings, units), so units, whose icon has no room on the line
## beside it, are always the box's. A bill of farms alone (nothing spent) boxes the farms; an empty
## one `paid_in` (the card's currency).
static func boxed_in(bill: Dictionary, paid_in: String) -> String:
	var keys := bill.keys().filter(func(each: String) -> bool: return each not in FARM_SIGNS)
	if keys.is_empty():
		return bill.keys().front() if not bill.is_empty() else paid_in
	return keys.back()


## How wide `bill`'s whole row prints on wide paper at font size `size` (m): the farms, the other
## prices (also_text) and the boxed price.
static func wide_width(bill: Dictionary, size: int) -> float:
	var boxed := boxed_in(bill, "coins")
	var shown := also_text(bill, boxed)
	var also := also_width(shown, size, farms_of(bill)) + ALSO_GAP if shown != "" else 0.0
	return also + price_width(price_text(bill[boxed], boxed), boxed, size)


## The font size that fits `bill`'s row into the wide box: WIDE_SIZE, or smaller.
static func wide_size(bill: Dictionary) -> int:
	var size := WIDE_SIZE
	while size > MIN_SIZE and wide_width(bill, size) > WIDE_RIGHT - WIDE_LEFT - WIDE_PAD * 2.0:
		size -= 2
	return size


## What a card costs besides `price` in `paid_in`, as printed left of its price box: "$15K + ¶2K +"
## (`bill`: UpgradeDesk.costs; "" for a card in one currency). Never units: they are always the box's
## (boxed_in).
## Farms the card needs are not in it: their count and icon stand before it, and it starts with
## their "+" ("+ $2.5M +", or "+" alone; nothing for farms alone, which stand in the box).
static func also_text(bill: Dictionary, paid_in: String) -> String:
	var parts := PackedStringArray()
	if farms_of(bill) > 0 and bill.size() > 1:  # Farms alone stand in the box (boxed_in): no "+".
		parts.append("+")
	for other: String in bill:
		if other != paid_in and other not in FARM_SIGNS:
			parts.append(price_text(bill[other], other) + " +")
	return " ".join(parts)


## The farms `bill` (UpgradeDesk.costs) needs owned (its "farms" or "home_farms"; 0 for none).
static func farms_of(bill: Dictionary) -> int:
	return bill.get("farms", bill.get("home_farms", 0))


## How wide the line left of the price box prints at font size `size` (m): `shown` (also_text) and,
## with `farms`, their count, the farm icon and a space before it.
static func also_width(shown: String, size: int, farms := 0) -> float:
	if farms > 0:
		return (TITLE_FONT.get_string_size(shown + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * PIXEL
				+ price_width(str(farms), "farms", size))
	return TITLE_FONT.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * PIXEL


## The font size that fits `shown` (also_text) and the `farms` before it into ALSO_WIDTH: ALSO_SIZE, or smaller.
static func also_size(shown: String, farms := 0) -> int:
	var size := ALSO_SIZE
	while size > MIN_SIZE and also_width(shown, size, farms) > ALSO_WIDTH:
		size -= 2
	return size


func _ready() -> void:
	_interactable.hovered.connect(func() -> void: hover_changed.emit(self, true, false))
	_interactable.unhovered.connect(func() -> void: hover_changed.emit(self, false, false))
	_interactable.grabbed.connect(func() -> void:
		_held = true
		var pinch := position + _pinch_offset() - Hand.point_on_height(DRAG_HEIGHT)
		_grip = Vector3(pinch.x, 0.0, pinch.z)
		hover_changed.emit(self, false, true)
		_cue(&"Pickup"))
	_interactable.released.connect(func() -> void:
		_held = false
		dropped.emit(self))


func _process(delta: float) -> void:
	if _held:
		# The pinch stays where the hand took it.
		var corner := _pinch_offset()
		var moved := Hand.point_on_height(DRAG_HEIGHT) + _grip - Vector3(corner.x, 0.0, corner.z)
		moved.y = lerpf(position.y, DRAG_HEIGHT, 1.0 - exp(-HOLD_RISE * delta))
		# A little sway against the drag direction, like paper in the air.
		var sway := (moved - position) / maxf(delta, 0.001) * 0.1
		position = moved
		_look.rotation = Vector3(clampf(sway.z, -0.3, 0.3), 0.0, clampf(-sway.x, -0.3, 0.3))
	# The hand's pinch follows the corner wherever the lift or the sway puts it.
	_interactable.carry_offset = basis * (_look.transform * PINCH_AT)


## The pinched corner from the card's origin with the lift, but not the sway.
func _pinch_offset() -> Vector3:
	return basis * (_look.position + PINCH_AT)


## Hovered in the tray: lifts a little off the stack to mark it, or settles back. Only the lift
## overshoots (TRANS_BACK): settling back with it would dip the paper below its rest, into the tray.
func lift(on: bool) -> void:
	if _lifting != null:
		_lifting.kill()
	_look.rotation.z = 0.0  # A nudge cut mid-rock or mid-slide.
	_look.position = Vector3(0.0, _look.position.y, 0.0)
	_lifting = create_tween().set_trans(Tween.TRANS_BACK if on else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lifting.tween_property(_look, "position:y", HOVER_LIFT if on else 0.0, HOVER_TIME)
	if on:
		_cue(&"Hover")


## Asks to be picked up (UpgradeDesk's first-stamp hint): lifts NUDGE_LIFT and slides NUDGE_SLIDE
## toward `toward` (a direction in the parent's space: the pad), rocks NUDGE_ROCK either way like paper
## pushed by a finger, and settles back, all `strength` times as far (a form turned affordable: half).
## Silent; hovering or a grab cuts it (lift).
func nudge(toward := Vector3.ZERO, strength := 1.0) -> void:
	if _lifting != null:
		_lifting.kill()
	var slide := basis.inverse() * Vector3(toward.x, 0.0, toward.z).normalized() * NUDGE_SLIDE * strength
	_lifting = create_tween().set_trans(Tween.TRANS_SINE)
	nudge_steps(_lifting, _look, slide, strength)


## The nudge's moves on `tween` for paper `look` (at rest at its parent's origin): up and `slide`, the
## rock, back down. Shared with the war sheet's NEW STRUCTURE ON SITE slip (WarSlip.wiggle).
static func nudge_steps(tween: Tween, look: Node3D, slide := Vector3.ZERO, strength := 1.0) -> void:
	tween.tween_property(look, "position", Vector3(slide.x, NUDGE_LIFT * strength, slide.z), NUDGE_OUT)
	for z in [NUDGE_ROCK, -NUDGE_ROCK, NUDGE_ROCK * 0.5, 0.0]:
		tween.tween_property(look, "rotation:z", z * strength, NUDGE_STEP)
	tween.tween_property(look, "position", Vector3.ZERO, NUDGE_OUT)


## Arcs from where it is to `to` (turned `yaw`), out of reach on the way; `grabbable` says whether
## the hand may take it once there.
func fly_to(to: Vector3, grabbable := true, yaw := 0.0, time := FLY_TIME, arc := ARC) -> Tween:
	_interactable.enabled = false
	if _flying != null:
		_flying.kill()
	var start := position
	var start_yaw := rotation.y
	_flying = create_tween()
	_flying.tween_method(func(p: float) -> void:
		var eased := ease(p, -1.8)
		position = start.lerp(to, eased) + Vector3.UP * arc * sin(PI * p)
		rotation.y = lerp_angle(start_yaw, yaw, eased)
		_look.rotation = Vector3(flutter_at(p) * 0.6, 0.0, flutter_at(p)), 0.0, 1.0, time)
	_flying.tween_callback(func() -> void:
		_look.rotation = Vector3.ZERO
		_interactable.enabled = grabbable
		_cue(&"Land"))
	return _flying


## Let go over the approval press: it drops straight down under the head, then makes a little hop
## onto the pad (press_path), rocking only a little, so it never rises into the head. Turns to `yaw`.
func press_to(to: Vector3, yaw: float) -> Tween:
	_interactable.enabled = false
	if _flying != null:
		_flying.kill()
	var start := position
	var start_yaw := rotation.y
	_flying = create_tween()
	_flying.tween_method(func(p: float) -> void:
		position = press_path(start, to, p)
		rotation.y = lerp_angle(start_yaw, yaw, ease(p, -1.8))
		_look.rotation = Vector3(flutter_at(p) * 0.15, 0.0, flutter_at(p) * PRESS_ROCK), 0.0, 1.0, PRESS_TIME)
	_flying.tween_callback(func() -> void:
		_look.rotation = Vector3.ZERO
		_interactable.enabled = true
		_cue(&"Land"))
	return _flying


## Where a card let go at `start` is `p` of the way onto the press pad `to`: across the desk easing
## out all along; down at a fall's growing pace for the first PRESS_FALL of it to just above the pad,
## then a PRESS_HOP-high hop onto it.
static func press_path(start: Vector3, to: Vector3, p: float) -> Vector3:
	var out := start.lerp(to, 1.0 - pow(1.0 - p, 3.0))
	if p < PRESS_FALL:
		out.y = lerpf(start.y, to.y, pow(p / PRESS_FALL, 2.0))
	else:
		out.y = to.y + PRESS_HOP * sin(PI * (p - PRESS_FALL) / (1.0 - PRESS_FALL))
	return out


## Dealt into the tray: sails in from off-screen left.
func deal_to(to: Vector3) -> Tween:
	position = DEAL_FROM + Vector3(0, 0, to.z - 0.6)
	rotation.y = PI * 0.5
	return fly_to(to, true, 0.0, DEAL_TIME, DEAL_ARC)


## Pushed onto the spike file: lifts over the spike, then drops down onto it.
func spike_to(to: Vector3, yaw: float) -> Tween:
	var tween := fly_to(to + Vector3.UP * 0.2, false, yaw)
	tween.tween_property(self, "position", to, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_cue.bind(&"Impale"))
	return tween


## The paper's rock `p` of the way through a move: swinging, gone by the landing.
static func flutter_at(p: float) -> float:
	return FLUTTER * sin(p * TAU * 1.5) * (1.0 - p)


## Stamped: the paper gives under the head and the card is done (no more pinching).
func stamp(animate := true) -> void:
	_interactable.enabled = false
	# Never picked up again: no hand pinch or drag to keep up with.
	set_process(false)
	if not animate:
		return
	var squash := create_tween()
	squash.tween_property(_look, "scale", Vector3(1.04, 1.0, 1.04), 0.04)
	squash.tween_property(_look, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Too poor: the card shudders and its heading and prices flash red twice.
func blink() -> void:
	if _blinking != null:
		_blinking.kill()
	_blinking = create_tween()
	var labels: Array[Node3D] = [_heading, _price, _price_icon, $Look/Also, $Look/Farms, $Look/FarmIcon]
	for colour: Color in [DENIED_RED, INK, DENIED_RED, INK]:
		_blinking.tween_callback(func() -> void:
			for label in labels:
				label.set(&"modulate", colour))
		_blinking.tween_interval(BLINK_TIME)
	_blinking.tween_callback(func() -> void: show_share_wait(_wait_line, _wait_gate, _wait_note))
	var shake := create_tween()
	for x in [SHAKE, -SHAKE, SHAKE * 0.5, 0.0]:
		shake.tween_property(_look, "position:x", x, 0.04)


## Waiting (`line`: UpgradeDesk.share_wait), the card prints `line` bottom left and fades its prices
## (WAIT_INK); "" clears both. A survey count (`gate`: SurveyGate.line) prints instead, after its box and
## icon, and stays once met, its box ticked and its prices back in INK. With neither, `note`
## (UpgradeDesk.fee_line) prints there in INK, the prices unfaded.
func show_share_wait(line: String, gate := {}, note := "") -> void:
	_wait_line = line
	_wait_gate = gate
	_wait_note = note
	var counted := not gate.is_empty()
	var shown: String = gate.text if counted else line if line != "" else note
	var left := WAIT_LEFT + (WAIT_ICON_ROOM if counted else 0.0)
	_share_wait.position.x = left
	if _stacked and not counted:
		var lay := stack_layout(shown, _title)
		_heading.text = lay.heading
		_heading.font_size = lay.heading_size
		_heading.position.z = lay.heading_z
		_share_wait.position.z = lay.wait_z
		_share_wait.width = STACK_WIDTH / PIXEL
		_share_wait.font_size = lay.wait_size
	else:
		var box := wait_box(_prices_left(), left)
		_share_wait.position.z = PRICE_AT.z
		_share_wait.width = box.x / PIXEL
		_share_wait.font_size = fit_size(shown, WAIT_SIZE, box)
	_share_wait.text = shown
	_share_wait.outline_size = 0 if shown == note else WAIT_OUTLINE
	_share_wait.visible = shown != ""
	_wait_box.visible = counted
	_wait_icon.visible = counted
	if counted:
		_wait_box.texture = LateGame.gate_box(gate.met)
		_wait_icon.texture = gate.icon
	for price_part in _prices:
		price_part.set(&"modulate", WAIT_INK if line != "" else INK)


## Plays the desk's sound `sound` (a SoundCue on the UpgradeDesk) at the card.
## Whether `card` (a CARDS entry) can lie in the tray short of what it needs (UpgradeDesk.share_wait):
## a survey count (SurveyGate), the rocket built (`assembled`) or forms to approve first (`waits`).
static func gated(card: Dictionary) -> bool:
	return LateGame.gate_unit(card) != "" or card.has("assembled") or card.has("waits")


## How a stacked card prints wait line `line` ("": none) under heading `title` (translated): {wait_size,
## wait_height, wait_z, heading (as printed), heading_box, heading_size, heading_z}. With no line the
## heading stands as on any wide card (WIDE_HEADING_BOX, raised WIDE_HEADING_UP).
static func stack_layout(line: String, title: String) -> Dictionary:
	if line == "":
		var shown := heading_text(title, WIDE_HEADING_BOX)
		return {wait_size = WAIT_SIZE, wait_height = 0.0, wait_z = PRICE_AT.z, heading = shown, heading_box = WIDE_HEADING_BOX,
				heading_size = fit_size(shown, HEADING_SIZE, WIDE_HEADING_BOX), heading_z = -0.005 - WIDE_HEADING_UP}
	var size := fit_size(line, WAIT_SIZE, Vector2(STACK_WIDTH, _line_height(WAIT_SIZE)))
	if size < ONE_ROW_MIN:
		size = fit_size(line, TWO_ROW_SIZE, Vector2(STACK_WIDTH, _line_height(TWO_ROW_SIZE) * 2.0))
	var high := TITLE_FONT.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, STACK_WIDTH / PIXEL, size).y * PIXEL
	var box := Vector2(WIDE_HEADING_BOX.x, STACK_BOTTOM - STACK_TOP - high - STACK_GAP)
	var heading := heading_text(title, box)
	return {wait_size = size, wait_height = high, wait_z = STACK_BOTTOM - high * 0.5, heading = heading, heading_box = box,
			heading_size = fit_size(heading, HEADING_SIZE, box), heading_z = STACK_TOP + box.y * 0.5}


## One line's height in `size` print (m).
static func _line_height(size: int) -> float:
	return TITLE_FONT.get_multiline_string_size("A", HORIZONTAL_ALIGNMENT_LEFT, -1, size).y * PIXEL


## Whether `card` (a CARDS entry) prints its wait line on a row of its own above the prices: one
## dealt ahead of the forms it `waits` for (always on wide paper, where the prices fill the line).
static func stacked(card: Dictionary) -> bool:
	return card.has("waits")


## The box (metres) the share line wraps in from x `left` when the prices on its line start at x `prices_left`.
static func wait_box(prices_left: float, left := WAIT_LEFT) -> Vector2:
	return Vector2(prices_left - WAIT_GAP - left, WAIT_HEIGHT)


## Where the leftmost price print on the bottom line starts (x, metres in look space).
func _prices_left() -> float:
	var left := PRICE_AT.x - PRICE_WIDTH * 0.5
	for part: Node3D in _prices:
		if not part.visible:
			continue
		if part is Label3D:
			var label := part as Label3D
			var w := TITLE_FONT.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x * PIXEL
			left = minf(left, label.position.x - (w if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else w * 0.5))
		elif part is Sprite3D:
			var icon := part as Sprite3D
			left = minf(left, icon.position.x - icon.texture.get_width() * icon.pixel_size * 0.5)
	return left


func _cue(sound: StringName) -> void:
	var cue := get_parent().get_node_or_null(NodePath(sound)) as SoundCue
	if cue != null:
		cue.cue(global_position)


## "$130", "¶10" or "60" (paid from stock: the cabbage ICON is its sign, see shows_icon): the price
## with its currency's sign, as on the tally machine's plates. "24" for farms that must be owned
## (UpgradeDesk.costs "farms", "home_farms"): the FARM_ICON after it is their sign, see icon_of.
## The number is set by Num.text ("$1M", "¶4K", "13.5K").
static func price_text(amount: int, paid_in: String) -> String:
	var shown := Num.text(amount)
	if paid_in == "stock" or paid_in in FARM_SIGNS:
		return shown
	return ("¶" if paid_in == "findings" else "$") + shown


## A price in `paid_in` is printed with an icon (icon_of) for its sign: cabbages and farms.
static func shows_icon(paid_in: String) -> bool:
	return icon_of(paid_in) != null


## The icon that is the sign of a price in `paid_in`: the cabbage ICON before the number of a price
## paid in cabbages, the FARM_ICON after the count of farms needed (icon_follows); null for coins and Findings.
static func icon_of(paid_in: String) -> Texture2D:
	if paid_in == "stock":
		return ICON
	return FARM_ICON if paid_in in FARM_SIGNS else null


## How high `paid_in`'s icon prints, in font sizes.
static func icon_em(paid_in: String) -> float:
	return FARM_EM if paid_in in FARM_SIGNS else ICON_EM


## Whether `paid_in`'s icon stands after its number ("5 [farm]") instead of before it ("[cabbage] 60").
static func icon_follows(paid_in: String) -> bool:
	return paid_in in FARM_SIGNS


## How wide price text `shown` in `paid_in` prints in TITLE_FONT at font size `size` (ICON
## included), times `unit` (PIXEL on the card, 1 in 2D).
static func price_width(shown: String, paid_in: String, size: int, unit := PIXEL) -> float:
	var icon := size * icon_em(paid_in) * (1.0 + ICON_GAP) if shows_icon(paid_in) else 0.0
	return (TITLE_FONT.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + icon) * unit


## The font size that fits price text `shown` in `paid_in` into the price box: PRICE_SIZE, or smaller.
static func price_size(shown: String, paid_in := "coins") -> int:
	var size := PRICE_SIZE
	while size > 40 and price_width(shown, paid_in, size) > PRICE_WIDTH:
		size -= 2
	return size


## How wide `bill` prints in a row on paper (draw_bill) at font size `size` (px).
static func bill_row_width(bill: Dictionary, size: int) -> float:
	var width := size * BILL_GAP * (bill.size() - 1)
	for paid_in: String in bill:
		width += price_width(price_text(bill[paid_in], paid_in), paid_in, size, 1.0)
	return width


## Draws every price of `bill` in a row on `item`, the last ending at `right` (baseline), BILL_GAP apart.
static func draw_bill(item: CanvasItem, font: Font, right: Vector2, bill: Dictionary, size: int, ink: Color) -> void:
	var keys := bill.keys()
	keys.reverse()
	for paid_in: String in keys:
		var shown := price_text(bill[paid_in], paid_in)
		draw_price(item, font, right, shown, paid_in, size, ink)
		right.x -= price_width(shown, paid_in, size, 1.0) + size * BILL_GAP


## Draws price text `shown` in `paid_in` on `item` in `font` at `size`, ending at `right` (its
## baseline), its icon (icon_of) before it or, for farms, after it, all inked `ink`.
static func draw_price(item: CanvasItem, font: Font, right: Vector2, shown: String, paid_in: String, size: int, ink: Color) -> void:
	var text := font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var side := size * icon_em(paid_in) if shows_icon(paid_in) else 0.0
	var after := side * (1.0 + ICON_GAP) if icon_follows(paid_in) else 0.0  # Room the icon takes right of the number.
	item.draw_string(font, Vector2(right.x - after - text, right.y), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
	if shows_icon(paid_in):
		# Centred on the digits' height (about 0.7 of the font size above the baseline).
		var x := right.x - side if icon_follows(paid_in) else right.x - text - side * ICON_GAP - side
		item.draw_texture_rect(icon_of(paid_in), Rect2(Vector2(x, right.y - size * 0.37 - side * 0.5), Vector2(side, side)), false, ink)


## The biggest font size from `size` down (in steps of 4, not under MIN_SIZE) at which `shown`,
## word-wrapped to `box`.x, fits `box` (metres). No word is broken: one too long shrinks the print.
static func fit_size(shown: String, size: int, box: Vector2) -> int:
	while size > MIN_SIZE and not fits(shown, size, box):
		size = maxi(size - 4, MIN_SIZE)
	return size


## A title as printed in `box`: one that will not sit on one line at HEADING_SIZE and has a "NAME: SUBLINE"
## colon breaks after it ("FINAL DIRECTIVE:" over "HOME MARKET"), so its words never wrap one off alone.
static func heading_text(shown: String, box: Vector2) -> String:
	var one_line := TITLE_FONT.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, HEADING_SIZE).x * PIXEL <= box.x
	return shown if one_line or not shown.contains(": ") else shown.replace(": ", ":\n")


static func fits(shown: String, size: int, box: Vector2) -> bool:
	var drawn := TITLE_FONT.get_multiline_string_size(shown, HORIZONTAL_ALIGNMENT_CENTER, box.x / PIXEL, size) * PIXEL
	return drawn.x <= box.x and drawn.y <= box.y


## The form line printed across the top of card `card` (a CARDS entry).
static func form_of(card: Dictionary) -> String:
	if card.has("form"):  # A paper that is no form (the reminder slip's NOTICE) names its own line.
		return card.form
	if card.get("priority", false):
		return "FORM 0-P  PRIORITY ACQUISITION"
	return "FORM 7-R  RESEARCH DIRECTIVE" if card.get("research", false) else "FORM 7-B  REQUISITION"


## What card `card`'s paper is dyed with: PRIORITY_TINT for a stage-changing card (`priority`: the
## family farm, a chapter's last card), else white (the plain stock).
static func paper_tint(card: Dictionary) -> Color:
	return PRIORITY_TINT if kind_of(card) == Kind.PRIORITY else Color.WHITE


## Card `card`'s type (a CARDS entry): a priority form first (whatever line it is on), then its own
## `kind` where the line it hangs on says wrong (KIND_NAMES: a card that needs the war card only for its
## timing but does office work, the taxes, the nuclear hour), then space (before war: every chapter 4
## card also counts as a war card), war, research, else a plain office form. Shown type only:
## war_card / space_card stay the lines by `needs`.
static func kind_of(card: Dictionary) -> Kind:
	if card.get("priority", false):
		return Kind.PRIORITY
	if card.has("kind"):
		return KIND_NAMES[card.kind]
	if space_card(card):
		return Kind.SPACE
	if war_card(card):
		return Kind.WAR
	return Kind.RESEARCH if card.get("research", false) else Kind.OFFICE


## Whether `card` (a CARDS entry) belongs to the war: AUTHORISE HOSTILE ACQUISITIONS (WAR_CARD) and
## every card that needs it, directly or through another (the war line: units, tactics, world map...).
## What the war's orange header follows (kind_of), unless the card names its own `kind`.
static func war_card(card: Dictionary) -> bool:
	if card.get("id", "") == WAR_CARD:
		return true
	for need: String in card.get("needs", []):
		if war_card(UpgradeDesk.card_data(need)):
			return true
	return false


## Whether `card` (a CARDS entry) belongs to space: the rocket's first part (SPACE_CARD) and every card that
## needs it, directly or through another. What the blue header follows (kind_of), unless the card names its own `kind`.
static func space_card(card: Dictionary) -> bool:
	if card.get("id", "") == SPACE_CARD:
		return true
	for need: String in card.get("needs", []):
		if space_card(UpgradeDesk.card_data(need)):
			return true
	return false


## The paper card `card` is printed on: WIDE_MATERIAL for more than two price items (wide), else
## MATERIAL; by its type (kind_of): their SPACE_ papers (blue header) for space, WAR_ papers (orange
## header) for war, the plain stock dyed PRIORITY_TINT (paper_tint) for a priority form.
static func paper_of(card: Dictionary) -> StandardMaterial3D:
	var is_wide := wide(UpgradeDesk.costs(card))
	var paper: StandardMaterial3D = WIDE_MATERIAL if is_wide else MATERIAL
	match kind_of(card):
		Kind.SPACE:
			return SPACE_WIDE_MATERIAL if is_wide else SPACE_MATERIAL
		Kind.WAR:
			return WAR_WIDE_MATERIAL if is_wide else WAR_MATERIAL
		Kind.OFFICE, Kind.RESEARCH:
			return paper
	if not _priority_materials.has(paper):
		var dyed := paper.duplicate() as StandardMaterial3D
		dyed.albedo_color = PRIORITY_TINT
		_priority_materials[paper] = dyed
	return _priority_materials[paper]
