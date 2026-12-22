class_name PaperNote
extends Control
## An upgrade card as flat 2D paper, cut from the 3D card's own texture: the form line and title in
## the green header band, then the body written on the ruled lines, one texture row per wrapped
## line, so every line of text sits on a ruling. Never takes the mouse, so the hand under it keeps going.
## The body's first line is flavour (deadpan, no rules in it): it is slanted (italic) and a touch darker, the rest upright.

const PAPER := preload("res://assets/textures/card_paper/card_paper_albedo.png")
## A war card's paper (UpgradeCard.war_card): the same, its header band orange.
const WAR_PAPER := preload("res://assets/textures/card_paper/card_paper_war_albedo.png")
## A space card's paper (UpgradeCard.space_card, checked first): the header band cold blue.
const SPACE_PAPER := preload("res://assets/textures/card_paper/card_paper_space_albedo.png")
const TITLE_FONT := preload("res://assets/fonts/oswald_font.tres")
const BODY_FONT := preload("res://assets/fonts/nunito_font.tres")
const INK := Color(0.9, 0.89, 0.84)
## The flavour line's ink: a touch darker, so it reads as an aside.
const FLAVOUR_INK := Color(0.68, 0.68, 0.64)
## Pieces of the texture (px): the header band with its rule, one ruled row with its line RULE_AT
## from the row's top (the texture rules every 80 px), a blank strip of a row for the price, and the
## foot. The right edge leaves out the card's own price box.
const HEAD := Rect2(0, 0, 870, 116)
const ROW := Rect2(0, 224, 870, 80)
## The rulings the texture holds: the rows take them in turn, so the paper's grain never repeats line by line.
const ROWS := 4
const RULE_AT := 76.0
const BLANK := Rect2(0, 386, 870, 70)
const FOOT := Rect2(0, 600, 870, 40)
## The punched stub at the left edge: its holes are HOLE apart, so it is laid down the whole sheet in one run
## (STUB from the texture's top, then STUB_ON over and over) or they would bunch where two pieces meet.
const HOLE := 28.0
const STUB := Rect2(0, 0, 42, 125)
const STUB_ON := Rect2(0, 125, 42, 17 * HOLE)
## Texture px to screen px.
const SCALE := 0.92
## Where the writing starts and ends (texture px), inside the ruling.
const TEXT_LEFT := 84.0
const TEXT_RIGHT := 840.0
## In the band (texture px from its top): the type glyph's square (KIND_ICON, its right edge at
## TEXT_RIGHT, its top KIND_TOP), the form line's and the title's baselines.
const KIND_ICON := 40.0
const KIND_TOP := 12.0
const FORM_AT := 36.0
const TITLE_AT := 98.0
const FORM_SIZE := 20
const TITLE_SIZE := 46
const BODY_SIZE := 30
## The price (in the blank strip, at the bottom right): its size, and its ruled box's padding and line.
const PRICE_SIZE := 34
const PRICE_PAD := Vector2(14, 6)
const PRICE_RULE := Color(0.5, 0.5, 0.49)
## What a card still waits for, left of the price (set_card `wait`); a survey count (`gate`) prints
## after its box and icon, each WAIT_ICON px.
const WAIT_SIZE := 28
const WAIT_ICON := 24.0
## Under the price, a strip of its own names every sign on the bill (legend): "$ COINS", "¶ FINDINGS",
## the cabbage icon "CABBAGES", the farm icon "FARMS HELD", after LEGEND_HEAD, in LEGEND_SIZE print.
const LEGEND_HEAD := "ACCEPTED TENDER:"
## A bill in many currencies (the worst: all four) prints it smaller, down to LEGEND_MIN, so the line
## stays inside the writing in every language (legend_size).
const LEGEND_SIZE := 22
const LEGEND_MIN := 14
const LEGEND_GAP := 22.0
const TENDER := {coins = "COINS", findings = "FINDINGS", stock = "CABBAGES", farms = "FARMS HELD", home_farms = "FARMS HELD"}

var _form := ""
var _title := ""
## What the card costs (UpgradeDesk.costs), printed in a row.
var _bill := {}
## The card paper's dye (UpgradeCard.paper_tint): a priority form is oxblood here too.
var _tint := Color.WHITE
## The texture the paper is cut from: PAPER, SPACE_PAPER for a space card, WAR_PAPER for a war card
## (a priority form keeps PAPER, dyed).
var _paper: Texture2D = PAPER
## The card's type glyph (UpgradeCard.KIND_ICONS), printed in the band's top right like the card's.
var _kind_icon: Texture2D
## What the card still waits for (UpgradeDesk.share_wait), left of the price; "" for none.
var _wait := ""
## Its survey count line (SurveyGate.line), {} for none: printed in place of _wait, kept once met.
var _gate := {}
## The line ending the body (set_card `note`), "" for none.
var _note := ""
var _body := TextParagraph.new()
## Characters of _body that are the flavour line.
var _flavour_len := 0
static var _italics := {}


## Shows card `card` (an UpgradeDesk.CARDS entry); `wait` (UpgradeDesk.share_wait) stands left of
## its price, which then prints faded like the card's (UpgradeCard.WAIT_INK). A survey count (`gate`:
## SurveyGate.line) stands there instead, after its box (ticked once met) and icon. `bill` replaces
## the printed price (UpgradeDesk.costs) when given: the family farm's with today's fee. `note`, when given,
## ends the body on a line of its own (UpgradeDesk.fee_note: the farm's fee explained).
func set_card(card: Dictionary, wait := "", gate := {}, bill := {}, note := "") -> void:
	_wait = wait
	_gate = gate
	_note = note
	_form = tr(UpgradeCard.form_of(card))
	_tint = UpgradeCard.paper_tint(card)
	var kind := UpgradeCard.kind_of(card)
	_paper = {UpgradeCard.Kind.SPACE: SPACE_PAPER, UpgradeCard.Kind.WAR: WAR_PAPER}.get(kind, PAPER)
	_kind_icon = UpgradeCard.KIND_ICONS[kind]
	_title = tr(card.title)
	_bill = bill if not bill.is_empty() else UpgradeDesk.costs(card)
	_body.clear()
	_body.width = (TEXT_RIGHT - TEXT_LEFT) * SCALE
	var parts := flavour_split(tr(card.body))
	_flavour_len = parts[0].length()
	if parts[0] != "":
		_body.add_string(parts[0] + ("\n" if parts[1] != "" else ""), italic(BODY_FONT), BODY_SIZE)
	_body.add_string(parts[1], BODY_FONT, BODY_SIZE)
	if note != "":
		_body.add_string("\n" + note, BODY_FONT, BODY_SIZE)
	var strips := 1 if _bill.is_empty() else 2  # The price, and the legend under it.
	custom_minimum_size = Vector2(HEAD.size.x, HEAD.size.y + ROW.size.y * _body.get_line_count() + BLANK.size.y * strips + FOOT.size.y) * SCALE
	queue_redraw()


## What each sign on `bill` (UpgradeDesk.costs) means, in its order: [[currency, sign, name]],
## the sign "$" or "¶" ("" where the price prints an icon: UpgradeCard.icon_of), the name untranslated.
static func legend(bill: Dictionary) -> Array:
	var out := []
	for paid_in: String in bill:
		var mark := UpgradeCard.price_text(0, paid_in).trim_suffix("0")
		if not out.any(func(item: Array) -> bool: return item[2] == TENDER[paid_in]):
			out.append([paid_in, mark, TENDER[paid_in]])
	return out


## The print size the legend of `bill` gets: LEGEND_SIZE, stepped down until the line fits the writing's width.
static func legend_size(bill: Dictionary) -> int:
	var print_size := LEGEND_SIZE
	while print_size > LEGEND_MIN and legend_width(bill, print_size) > (TEXT_RIGHT - TEXT_LEFT) * SCALE:
		print_size -= 1
	return print_size


## How wide the legend of `bill` prints at `size` (as _draw_legend lays it out), in today's language.
static func legend_width(bill: Dictionary, print_size: int) -> float:
	var head := TranslationServer.translate(LEGEND_HEAD)
	var width := TITLE_FONT.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, print_size).x + LEGEND_GAP * 0.6
	for item: Array in legend(bill):
		width += UpgradeCard.price_width(item[1], item[0], print_size, 1.0) + print_size * 0.3
		width += TITLE_FONT.get_string_size(TranslationServer.translate(item[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, print_size).x + LEGEND_GAP
	return width - LEGEND_GAP  # No gap after the last name.


## An upgrade body split into its flavour line (the first, before a line break) and the
## description; a body without a line break is all description.
static func flavour_split(body: String) -> PackedStringArray:
	var at := body.find("\n")
	return PackedStringArray(["", body]) if at < 0 else PackedStringArray([body.left(at), body.substr(at + 1)])


## The ink of a body line starting at character `start`, the flavour line `flavour_len` long.
static func line_ink(start: int, flavour_len: int) -> Color:
	return FLAVOUR_INK if start < flavour_len else INK


## `font` slanted like italic (one FontVariation per font, shared).
static func italic(font: Font) -> Font:
	if not _italics.has(font):
		var slanted := FontVariation.new()
		slanted.base_font = font
		slanted.variation_transform = Transform2D(Vector2(1.0, 0.2), Vector2(0.0, 1.0), Vector2.ZERO)
		_italics[font] = slanted
	return _italics[font]


func _draw() -> void:
	var x := TEXT_LEFT * SCALE
	var y := _piece(HEAD, 0.0)
	draw_string(TITLE_FONT, Vector2(x, FORM_AT * SCALE), _form, HORIZONTAL_ALIGNMENT_LEFT, -1, FORM_SIZE, Color(INK, 0.7))
	if _kind_icon != null:
		draw_texture_rect(_kind_icon, Rect2(Vector2(TEXT_RIGHT - KIND_ICON, KIND_TOP) * SCALE, Vector2.ONE * KIND_ICON * SCALE), false, Color(INK, 0.8))
	# A long title steps down until it fits the band's width.
	var font_size := TITLE_SIZE
	while font_size > 24 and TITLE_FONT.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > _body.width:
		font_size -= 2
	draw_string(TITLE_FONT, Vector2(x, TITLE_AT * SCALE), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
	for line in _body.get_line_count():
		# The baseline sits just above the row's ruled line.
		var baseline := y + (RULE_AT - 6.0) * SCALE
		y = _piece(Rect2(ROW.position + Vector2(0.0, ROW.size.y * (line % ROWS)), ROW.size), y)
		_body.draw_line(get_canvas_item(), Vector2(x, baseline - _body.get_line_ascent(line)), line, line_ink(_body.get_line_range(line).x, _flavour_len))
	var strip := y
	y = _piece(BLANK, y)
	if _bill.is_empty():
		_draw_stub(_piece(FOOT, y))
		return  # Nothing to pay (the reminder slip's NOTICE): no price box.
	var legend_strip := y
	y = _piece(BLANK, y)
	_draw_stub(_piece(FOOT, y))
	_draw_legend(Vector2(x, legend_strip + BLANK.size.y * SCALE * 0.5 + TITLE_FONT.get_ascent(LEGEND_SIZE) * 0.4))
	# The price in a ruled box like the card's, right-aligned to the writing.
	var text := Vector2(UpgradeCard.bill_row_width(_bill, PRICE_SIZE), TITLE_FONT.get_height(PRICE_SIZE))
	var box := Rect2(Vector2.ZERO, text + PRICE_PAD * 2.0)
	box.position = Vector2(TEXT_RIGHT * SCALE - box.size.x, strip + (BLANK.size.y * SCALE - box.size.y) * 0.5)
	draw_rect(box, PRICE_RULE, false, 2.0)
	var price_line := box.position.y + PRICE_PAD.y + TITLE_FONT.get_ascent(PRICE_SIZE)
	UpgradeCard.draw_bill(self, TITLE_FONT, Vector2(box.end.x - PRICE_PAD.x, price_line), _bill, PRICE_SIZE,
			UpgradeCard.WAIT_INK if _wait != "" else INK)
	if not _gate.is_empty():
		var top := price_line - WAIT_SIZE * 0.37 - WAIT_ICON * 0.5
		draw_texture_rect(LateGame.gate_box(_gate.met), Rect2(Vector2(x, top), Vector2.ONE * WAIT_ICON), false, INK)
		draw_texture_rect(_gate.icon, Rect2(Vector2(x + WAIT_ICON + 6.0, top), Vector2.ONE * WAIT_ICON), false, INK)
		var after := WAIT_ICON * 2.0 + 16.0
		draw_string(TITLE_FONT, Vector2(x + after, price_line), _gate.text, HORIZONTAL_ALIGNMENT_LEFT, box.position.x - x - after - PRICE_PAD.x, WAIT_SIZE, INK)
	elif _wait != "":
		draw_string(TITLE_FONT, Vector2(x, price_line), _wait, HORIZONTAL_ALIGNMENT_LEFT, box.position.x - x - PRICE_PAD.x, WAIT_SIZE, INK)


## The legend (legend) of the bill in one line from `at` (its baseline), in a quieter ink.
func _draw_legend(at: Vector2) -> void:
	var ink := Color(INK, 0.75)
	var print_size := legend_size(_bill)
	var head := tr(LEGEND_HEAD)
	draw_string(TITLE_FONT, at, head, HORIZONTAL_ALIGNMENT_LEFT, -1, print_size, ink)
	at.x += TITLE_FONT.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, print_size).x + LEGEND_GAP * 0.6
	for item: Array in legend(_bill):
		var sign_width := UpgradeCard.price_width(item[1], item[0], print_size, 1.0)
		UpgradeCard.draw_price(self, TITLE_FONT, at + Vector2(sign_width, 0.0), item[1], item[0], print_size, INK)
		at.x += sign_width + print_size * 0.3
		var word := tr(item[2])
		draw_string(TITLE_FONT, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, print_size, ink)
		at.x += TITLE_FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, print_size).x + LEGEND_GAP


## The punched stub down the left edge of a paper `high` px high, over the pieces.
func _draw_stub(high: float) -> void:
	var y := _piece(STUB, 0.0)
	while y < high:
		var left := minf(STUB_ON.size.y, (high - y) / SCALE)
		y = _piece(Rect2(STUB_ON.position, Vector2(STUB_ON.size.x, left)), y)
		if left < STUB_ON.size.y:
			return


## Draws texture piece `region` across the paper's width at height `y`; returns where it ends.
func _piece(region: Rect2, y: float) -> float:
	draw_texture_rect_region(_paper, Rect2(Vector2(0.0, y), region.size * SCALE), region, _tint)
	return y + region.size.y * SCALE
