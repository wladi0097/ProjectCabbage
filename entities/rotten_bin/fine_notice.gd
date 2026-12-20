class_name FineNotice
extends CanvasLayer
## The fine for selling a rotten unit: a notice of penalty drops onto the left desk and
## fades away after HOLD seconds. It never takes the mouse. A new fine
## replaces the one showing. One sound (Penalty) covers it all: the paper slap as it lands
## (IN_TIME), a thump and a low buzzer after it.

const FONT := preload("res://assets/fonts/oswald_font.tres")
const PAPER := Color(0.72, 0.73, 0.69)
const INK := Color(0.13, 0.15, 0.14)
const SIZE := Vector2(420, 220)
## Where its centre lands, as a fraction of the view (on the left desk, off the mat).
const AT := Vector2(0.15, 0.45)
const IN_TIME := 0.18
const HOLD := 5.0
const OUT_TIME := 0.8
## DEDUCT_AFTER seconds after it lands a red ink box draws round the penalty line in DEDUCT_TIME
## (the one red ink, as on the refusal slip), and the paper jolts DEDUCT_JOLT px as it is struck.
const DEDUCT_AFTER := 0.25
const DEDUCT_TIME := 0.12
const DEDUCT_JOLT := 3.0
const DEDUCT_INK := Color(0.72, 0.13, 0.1, 0.85)

var _t := HOLD + OUT_TIME
var _price := 0
var _owed := 0
## save.condense when it came in: the rotten one stood for that many cabbages.
var _condense := 1
var _short := false
## It burst on the desk (Cabbage.burst) rather than being sold.
var _burst := false

@onready var _paper: Control = $Paper


func _ready() -> void:
	_paper.size = SIZE
	_paper.pivot_offset = SIZE / 2.0
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.visible = false
	_paper.draw.connect(_draw_paper)


## Shows a fine: `taken` coins left the tally; the full fine is SaleWindow.FINE times the condense
## times the price (SaleWindow.fine_for).
## `burst`: it burst on the sales desk instead of being sold.
func show_fine(taken: int, burst := false) -> void:
	_burst = burst
	_price = SaveManager.save.sale_price
	_condense = maxi(SaveManager.save.condense, 1)
	_owed = SaleWindow.FINE * _condense * _price
	_short = taken < _owed
	_t = 0.0
	_paper.rotation = deg_to_rad(randf_range(-4.0, 2.0))
	_paper.visible = true
	$Penalty.play()


func _process(delta: float) -> void:
	if not _paper.visible:
		return
	_t += delta
	if _t >= HOLD + OUT_TIME:
		_paper.visible = false
		return
	var view := get_viewport().get_visible_rect().size
	var struck := _t - IN_TIME - DEDUCT_AFTER
	var jolt := DEDUCT_JOLT * sin(PI * clampf(struck / 0.08, 0.0, 1.0))
	_paper.position = view * AT - SIZE / 2.0 + Vector2(0.0, jolt)
	# Dropped onto the desk: from a little bigger down to size, then faded out at the end.
	var land := clampf(_t / IN_TIME, 0.0, 1.0)
	_paper.scale = Vector2.ONE * lerpf(1.25, 1.0, land * land)
	_paper.modulate.a = land * (1.0 - clampf((_t - HOLD) / OUT_TIME, 0.0, 1.0))
	_paper.queue_redraw()


## How much of the red box round the penalty line is drawn `t` seconds after the fine came in (0..1).
static func deduct_at(t: float) -> float:
	return clampf((t - IN_TIME - DEDUCT_AFTER) / DEDUCT_TIME, 0.0, 1.0)


## The notice's main line (untranslated): sold to the public, or `burst` on the desk.
static func notice_line(burst: bool) -> String:
	return "A rotten cabbage burst on the sales desk." if burst else "A rotten cabbage was offered to the public."


## The penalty line: FINE × the price, with the condense in between once it is past 1.
func penalty_line(condense: int, price: int, owed: int) -> String:
	if condense > 1:
		return tr("Penalty: %d × %d × $%s = $%s") % [SaleWindow.FINE, condense, Num.text(price), Num.text(owed)]
	return tr("Penalty: %d × $%s = $%s") % [SaleWindow.FINE, Num.text(price), Num.text(owed)]


func _draw_paper() -> void:
	var w := SIZE.x
	_paper.draw_rect(Rect2(Vector2(8, 8), SIZE), Color(0, 0, 0, 0.4))
	_paper.draw_rect(Rect2(Vector2.ZERO, SIZE), PAPER)
	_paper.draw_string(FONT, Vector2(24, 44), tr("NOTICE OF PENALTY"), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, INK)
	_paper.draw_string(FONT, Vector2(24, 44), "FORM 11-R", HORIZONTAL_ALIGNMENT_RIGHT, w - 48, 13, Color(INK, 0.6))
	_paper.draw_line(Vector2(24, 56), Vector2(w - 24, 56), INK, 2.0)
	_paper.draw_string(FONT, Vector2(24, 80), tr("RE: CABBAGE UNFIT FOR SALE"), HORIZONTAL_ALIGNMENT_LEFT, w - 48, 15, Color(INK, 0.8))
	_paper.draw_string(FONT, Vector2(24, 112), tr(notice_line(_burst)), HORIZONTAL_ALIGNMENT_LEFT, w - 48, 19, INK)
	_paper.draw_string(FONT, Vector2(24, 142), penalty_line(_condense, _price, _owed), HORIZONTAL_ALIGNMENT_LEFT, w - 48, 19, INK)
	var box := deduct_at(_t)
	if box > 0.0:
		_paper.draw_rect(Rect2(Vector2(16, 120), Vector2((w - 32) * box, 30)), DEDUCT_INK, false, 2.5)
	var line := tr("Tally insufficient. Balance set to zero.") if _short else tr("Deducted from your tally.")
	_paper.draw_string(FONT, Vector2(24, 170), line, HORIZONTAL_ALIGNMENT_LEFT, w - 48, 17, Color(INK, 0.85))
	_paper.draw_string(FONT, Vector2(24, 202), tr("Rotten cabbages are to be disposed of, not sold."), HORIZONTAL_ALIGNMENT_LEFT, w - 48, 13, Color(INK, 0.55))
