class_name SuggestionBoxPanel
extends PanelContainer
## FORM SV-4 · SUGGESTION BOX, on the SURVEY sheet under the drone panel (survey_sheet.tscn, Side).
## Shown once the SUGGESTION BOX step is bought: the latest suggestions the survey tape filed
## (Survey.SUGGESTIONS, numbered from save.suggestions_filed), newest on top. No saved data of its own.

## Rows on show (Rows/List/Row1..Row5 in the scene).
const SHOWN := 5
## Seconds the newest line stays bright after it is filed.
const FRESH := 4.0
const INK := Color(0.7, 0.76, 0.8)
const BRIGHT := Color(0.9, 0.94, 0.96)

@onready var _empty: Label = %Empty
@onready var _list: Control = %List

var _seen := -1
var _fresh := 0.0


func _process(delta: float) -> void:
	var save: SaveGame = SaveManager.save
	visible = is_bought(save)
	if not visible:
		return
	var filed := save.suggestions_filed
	if _seen >= 0 and filed > _seen:
		_fresh = FRESH
	_seen = filed
	_fresh = maxf(_fresh - delta, 0.0)
	_empty.visible = filed == 0
	var texts := latest(save, SHOWN)
	for i in SHOWN:
		var row := _list.get_child(i) as Label
		row.visible = i < texts.size()
		if row.visible:
			row.text = tr("NO. %04d  %s · FILED") % [filed - i, tr(texts[i])]
			row.add_theme_color_override("font_color", BRIGHT if i == 0 and _fresh > 0.0 else INK)


## Whether the SUGGESTION BOX step is bought.
static func is_bought(save: SaveGame) -> bool:
	return SurveyTree.level(save, "suggestion_box") > 0


## The text of suggestion number `n` (from 1): they cycle through Survey.SUGGESTIONS.
static func suggestion(n: int) -> String:
	return Survey.SUGGESTIONS[(n - 1) % Survey.SUGGESTIONS.size()]


## The latest `count` suggestions filed, newest first.
static func latest(save: SaveGame, count: int) -> Array[String]:
	var out: Array[String] = []
	for n in range(save.suggestions_filed, maxi(save.suggestions_filed - count, 0), -1):
		out.append(suggestion(n))
	return out
