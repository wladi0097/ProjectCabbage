class_name FitLabel3D
extends Label3D
## A word on a 3D plate (a stencil, a stamp, a brass plate) that stays on its plate in every language:
## printed at the scene's font_size (the English and German look), smaller only when the shown text is
## wider than `box` metres or, wrapped, takes more than `lines` lines, never under READABLE of that
## (still readable from the camera). It refits when its text or the language changes. The 2D twin: FitLabel.

## The smallest share of its scene size a fitted word may shrink to and still read from the camera.
const READABLE := 0.6

## The plate's width (m) the text must stay inside.
@export var box := 0.1
## The most lines a wrapped (autowrap) text may take.
@export var lines := 1

var _most := 0
var _text := ""


func _ready() -> void:
	refit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refit()


func _process(_delta: float) -> void:
	if text != _text:
		refit()


## The scene's font size: what every text that fits is printed at.
func design_size() -> int:
	if _most == 0:
		_most = font_size
	return _most


## Sets font_size for the text as it shows now (translated unless auto-translate is off, capitals if uppercase).
func refit() -> void:
	_text = text
	var shown := atr(text)
	font_size = size_for(Num.upper(shown) if uppercase else shown)


## The font size `shown` (the text as printed) gets: design_size, or smaller until it fits, never under READABLE of it.
func size_for(shown: String) -> int:
	var face := font if font != null else ThemeDB.get_project_theme().get_font(&"font", &"Label3D")
	var px := design_size()
	var least := ceili(design_size() * READABLE)
	while px > least and not _fits(face, shown, px):
		px -= 1
	return px


func _fits(face: Font, shown: String, px: int) -> bool:
	var paragraph := TextParagraph.new()
	paragraph.add_string(shown, face, px)
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	var wrapped := autowrap_mode != TextServer.AUTOWRAP_OFF
	paragraph.width = width if wrapped else -1.0
	if wrapped and paragraph.get_line_count() > lines:
		return false
	for i in paragraph.get_line_count():
		if paragraph.get_line_width(i) * pixel_size > box:
			return false
	return true
