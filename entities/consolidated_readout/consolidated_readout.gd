class_name ConsolidatedReadout
extends Node3D
## The CONSOLIDATED READOUT (research/chapter4-survey.md §9a, DESK RATIONALISATION phase 1): at the
## rocket launch it drops in where the Findings counter stood, behind the coin tally machine (its
## Retirement child conducts; the tally machine stays, Coins deposit into it). Four green lines on
## smoked glass, in the digital readout's ink: $ (coins), ¶ (Findings), cabbages (stock) and the
## universe SHARE in the 30-decimal tape form (Num.percent; the seven-segment ink has no V). From its left side runs the survey tape
## (§8): save.survey_tape, the last TAPE_KEEP lines; the newest TAPE_SHOWN are printed on the paper,
## the newest at the slot. It prints a line for every whole decimal place the share gains
## (save.survey_tape_place), with the view closed too; the survey adds its incident lines through
## tape(). A new line feeds the paper out by one line with a tick.

## Lines kept in the save, and printed on the paper.
const TAPE_KEEP := 40
const TAPE_SHOWN := 5
## The paper feeds out one line (m along the tape) over FEED_TIME s.
const FEED := 0.021
const FEED_TIME := 0.18

@onready var _coins: Label3D = $Lines/Coins
@onready var _findings: Label3D = $Lines/Findings
@onready var _stock: Label3D = $Lines/Stock
@onready var _universe: Label3D = $Lines/Universe
@onready var _paper: Label3D = $Tape/Print
@onready var _print_rest := _paper.position
@onready var _paper_sheet: MeshInstance3D = $Tape/Paper
## The paper's own surface (Tape/Paper/Body): it slopes from the slot down to the desk, so what
## lands on it rolls or slides off. Only while the readout is in.
@onready var _paper_shape: CollisionShape3D = $Tape/Paper/Body/Shape

## The desk's coins: once the readout is in, none lands on the patch of desk under the tape paper.
@export var coin_pile: CoinPile


## Appends `line` to the survey tape, keeping its last TAPE_KEEP lines.
static func tape(save: SaveGame, line: String) -> void:
	save.survey_tape.append(line)
	if save.survey_tape.size() > TAPE_KEEP:
		save.survey_tape = save.survey_tape.slice(-TAPE_KEEP)


## The tape's line for whole place `place`: the share at that place, every leading zero printed.
static func place_line(place: int) -> String:
	return Num.percent(pow(10.0, place - 28)) + "%"


## Prints a line for each whole decimal place the universe share has gained since the last one printed.
static func print_places(save: SaveGame) -> void:
	var place := floori(Survey.tape_places(save.universe_owned) + 1e-9)
	while save.survey_tape_place < place:
		save.survey_tape_place += 1
		tape(save, place_line(save.survey_tape_place))


## The four green lines for `save`: $, ¶, cabbages, the universe SHARE.
static func lines(save: SaveGame) -> PackedStringArray:
	return PackedStringArray(["$" + Num.text(save.coins), "¶" + Num.text(save.findings),
			Num.text(save.stock) + " " + TranslationServer.translate("CABBAGES"),
			TranslationServer.translate("SHARE") + " " + Num.percent(save.universe_owned) + "%"])


## What the paper shows: the newest TAPE_SHOWN lines, newest first (at the slot).
static func paper_text(lines_kept: PackedStringArray) -> String:
	var shown := lines_kept.slice(-TAPE_SHOWN)
	shown.reverse()
	return "\n".join(shown)


func _ready() -> void:
	_paper.text = paper_text(SaveManager.save.survey_tape)
	_show_lines()
	visibility_changed.connect(_claim_desk)
	_claim_desk.call_deferred()  # After Retirement's own deferred hide or settle.


## The paper only stops things while the readout is in, and then keeps the coins off it.
func _claim_desk() -> void:
	_paper_shape.disabled = not visible
	if visible and coin_pile != null:
		coin_pile.keep_clear.append(paper_cells())


## The coin grid cells the tape paper covers.
func paper_cells() -> Rect2i:
	var box := _paper_sheet.global_transform * _paper_sheet.get_aabb()
	return CoinPile.cells_in(box.position, box.end)


func _process(_delta: float) -> void:
	var save := SaveManager.save
	if save.rocket_launched:
		print_places(save)
	var text := paper_text(save.survey_tape)
	if _paper.text != text:
		_paper.text = text
		_feed()
	if visible:
		_show_lines()


func _show_lines() -> void:
	var text := lines(SaveManager.save)
	for k in 4:
		var label: Label3D = [_coins, _findings, _stock, _universe][k]
		if label.text != text[k]:
			label.text = text[k]


## The paper slides out one line from the slot, with the printer's tick.
func _feed() -> void:
	if not visible:
		return
	_paper.position = _print_rest - Vector3(0, 0, FEED)
	create_tween().tween_property(_paper, "position", _print_rest, FEED_TIME)
	$Tape/Tick.cue($Tape.global_position)
