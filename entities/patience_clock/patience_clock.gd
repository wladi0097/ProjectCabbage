class_name PatienceClock
extends Node3D
## INACTION IS ALSO A DECISION (desk card CARD, chapter 4): a bureau timer on the desk's left, there
## once the card is stamped (it drops in). It counts save.hands_off, the seconds since the player last
## grabbed a cabbage (Cabbage zeroes it): a grey wedge sweeps the dial with the hand, and the readout
## counts down to save.patience_wait. From then on every sale (SaleWindow) and every Findings token
## (QaBay) pays factor() (their `boosts`, key BOOST_KEY), the wedge and the lamp on the crown turn the
## nuclear green and the readout shows the bonus, until a cabbage is touched again. The lamp eases on
## and off, never blinks. No hover, no click: the hand passes over it.

const CARD := "inaction"
const BOOST_KEY := "patience"
## How fast the lamp and the wedge's green ease in and out (per second).
const EASE := 4.0
const LAMP_ON := 3.0
## The readout's pixel size at four characters ("1:20"); longer ones ("+150%") shrink to stay on the dial.
const READOUT_PIXEL := 0.00048
const READOUT_LONG := 0.00034

var _rest := Vector3.ZERO
var _glow := 0.0

@onready var _dial: MeshInstance3D = $Tilt/Dial
@onready var _hand: Node3D = $Tilt/Hand
@onready var _readout: Label3D = $Tilt/Readout
@onready var _lamp: MeshInstance3D = $Tilt/Lamp


func _ready() -> void:
	_rest = position
	visible = SaveManager.save.stamped.has(CARD)
	_show(SaveManager.save, 0.0)


func _process(delta: float) -> void:
	var save := SaveManager.save
	if not visible:
		if save.stamped.has(CARD):
			visible = true
			DropIn.fall(self, _rest, func() -> void:
				DeskDust.puff(self, global_position)
				$Thud.play())
		return
	save.hands_off += delta
	_boost(&"sale_window", save)
	_boost(&"qa_bay", save)
	_show(save, delta)


## Whether the hands-off bonus is on in `save`: the card stamped and no cabbage touched for patience_wait s.
static func active(save: SaveGame) -> bool:
	return save.stamped.has(CARD) and save.hands_off >= save.patience_wait


## What every sale and Findings token is multiplied by now: 1 + patience_bonus while active, else 1.
static func factor(save: SaveGame) -> float:
	return 1.0 + save.patience_bonus if active(save) else 1.0


## How far round the dial the wait has run (0..1).
static func progress(save: SaveGame) -> float:
	return clampf(save.hands_off / maxf(save.patience_wait, 0.001), 0.0, 1.0)


## The dial's readout: the time left to wait ("1:20"), or the bonus while it is on ("+15%").
static func readout(save: SaveGame) -> String:
	if active(save):
		return "+%d%%" % roundi(save.patience_bonus * 100.0)
	var left := ceili(save.patience_wait - save.hands_off)
	return "%d:%02d" % [floori(left / 60.0), left % 60]


func _boost(group: StringName, save: SaveGame) -> void:
	var target := get_tree().get_first_node_in_group(group)
	if target == null:
		return
	if active(save):
		target.boosts[BOOST_KEY] = factor(save)
	else:
		target.boosts.erase(BOOST_KEY)


func _show(save: SaveGame, delta: float) -> void:
	var on := active(save)
	_glow = move_toward(_glow, 1.0 if on else 0.0, EASE * delta) if delta > 0.0 else (1.0 if on else 0.0)
	var dial := _dial.material_override as ShaderMaterial
	dial.set_shader_parameter(&"progress", progress(save))
	dial.set_shader_parameter(&"active", _glow)
	_hand.rotation.z = -TAU * progress(save)
	_readout.text = readout(save)
	_readout.pixel_size = READOUT_PIXEL if _readout.text.length() <= 4 else READOUT_LONG
	(_lamp.material_override as StandardMaterial3D).emission_energy_multiplier = LAMP_ON * _glow
