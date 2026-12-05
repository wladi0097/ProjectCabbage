class_name FitLabel3D
extends Label3D
## A word on a 3D plate (a stencil, a stamp, a brass plate) that stays on its plate in every language:
## printed at the scene's font_size (the English and German look), smaller only when the shown text is
## wider than `box` metres or, wrapped, takes more than `lines` lines, never under READABLE of that
## (still readable from the camera). A text without a space (one word, or Chinese and Japanese, which
## write none) is never broken inside: it stays on one line and shrinks, and wraps only if even
## READABLE is too wide. It refits when its text or the language changes. The 2D twin: FitLabel.

## The smallest share of its scene size a fitted word may shrink to and still read from the camera.
const READABLE := 0.6

## The plate's width (m) the text must stay inside.
@export var box := 0.1
## The most lines a wrapped (autowrap) text may take.
@export var lines := 1

var _most := 0
var _wrap := -1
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


## The scene's wrapping (autowrap_mode), which refit turns off for a text without a space.
func design_wrap() -> TextServer.AutowrapMode:
	if _wrap < 0:
		_wrap = autowrap_mode
	return _wrap as TextServer.AutowrapMode


## Sets font_size (and whether it wraps) for the text as it shows now (translated unless auto-translate
## is off, capitals if uppercase).
func refit() -> void:
	_text = text
	var shown := atr(text)
	if uppercase:
		shown = Num.upper(shown)
	autowrap_mode = design_wrap()
	if autowrap_mode != TextServer.AUTOWRAP_OFF and not " " in shown.strip_edges():
		autowrap_mode = TextServer.AUTOWRAP_OFF
		if not Num.fits(_face(), shown, ceili(design_size() * READABLE), box / pixel_size):
			autowrap_mode = design_wrap()
	font_size = size_for(shown)


## The font size `shown` (the text as printed) gets: design_size, or smaller until it fits, never under READABLE of it.
func size_for(shown: String) -> int:
	var face := _face()
	var wrapped := autowrap_mode != TextServer.AUTOWRAP_OFF
	var px := design_size()
	var least := ceili(design_size() * READABLE)
	while px > least and not Num.fits(face, shown, px, box / pixel_size, width if wrapped else -1.0, lines if wrapped else 0):
		px -= 1
	return px


func _face() -> Font:
	return font if font != null else ThemeDB.get_project_theme().get_font(&"font", &"Label3D")
