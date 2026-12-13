class_name ShortfallTag
extends PanelContainer
## One red-inked tag by the press after a refused stamp (UpgradeDesk._show_shortfalls): one thing the
## form is still short of, printed like its price on the card ("−$8", "−[cabbage] 60", "−2 [farm]",
## UpgradeCard.price_text and icon_of), or the gate it still waits for. Pops in after a delay (POP s,
## from FROM of its size), holds HOLD s and fades out over FADE s. Never takes the mouse.

const POP := 0.12
const FROM := 0.9
const HOLD := 1.4
const FADE := 0.3

@onready var _minus: Label = $Row/Minus
@onready var _before: TextureRect = $Row/Before
@onready var _amount: Label = $Row/Amount
@onready var _after: TextureRect = $Row/After
var _tween: Tween


func _ready() -> void:
	resized.connect(func() -> void: pivot_offset = size * 0.5)


## Shows `short` (an UpgradeDesk.shortfalls entry) `delay` s from now.
func say(short: Dictionary, delay := 0.0) -> void:
	var paid_in: String = short.paid_in
	var counted := short.has("amount")
	var icon := UpgradeCard.icon_of(paid_in)
	_minus.visible = counted
	_amount.text = UpgradeCard.price_text(short.amount, paid_in) if counted else str(short.text)
	_before.texture = icon
	_after.texture = icon
	_before.visible = icon != null and not UpgradeCard.icon_follows(paid_in)
	_after.visible = icon != null and UpgradeCard.icon_follows(paid_in)
	if _tween != null:
		_tween.kill()
	visible = true
	modulate.a = 0.0
	scale = Vector2.ONE * FROM
	_tween = create_tween()
	_tween.tween_interval(delay)
	_tween.tween_property(self, "modulate:a", 1.0, POP).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(self, "scale", Vector2.ONE, POP).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(HOLD)
	_tween.tween_property(self, "modulate:a", 0.0, FADE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(hide)


## Gone at once (a new refusal or a stamp replaces it).
func clear() -> void:
	if _tween != null:
		_tween.kill()
	hide()


## What it prints: the amount or gate text, and the icon shown (null for none).
func printed() -> Dictionary:
	var icon: Texture2D = _before.texture if _before.visible else _after.texture if _after.visible else null
	return {text = (_minus.text if _minus.visible else "") + _amount.text, icon = icon}
