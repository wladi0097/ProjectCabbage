class_name FitLabel
extends Label
## A printed line that stays inside its box in every language: set at the font size its theme gives it
## (the English and German look), smaller only when the shown text is wider than the label (wrapped:
## when a word is wider than the label or it takes more than `lines` lines), never under READABLE of that. It
## refits when its text, its width or the language changes. The 3D twin: FitLabel3D.

## The smallest share of its design size it may shrink to and still read at 720p.
const READABLE := 0.75
## The most lines a wrapped (autowrap) text may take; 0: as many as it needs.
@export var lines := 0

var _most := 0
var _fitted := ""
var _width := -1.0


func _ready() -> void:
	refit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refit()
	elif what == NOTIFICATION_RESIZED and is_node_ready() and size.x != _width:
		refit()


func _process(_delta: float) -> void:
	if text != _fitted:
		refit()


## The size its theme gives it: what every text that fits is printed at.
func design_size() -> int:
	if _most == 0:
		_most = get_theme_font_size(&"font_size")
	return _most


## Sets the font size for the text as it shows now (translated unless auto-translate is off).
func refit() -> void:
	_fitted = text
	_width = size.x
	var shown := atr(text) if auto_translate_mode != AUTO_TRANSLATE_MODE_DISABLED else text
	var px := size_for(Num.upper(shown) if uppercase else shown)
	if px == get_theme_font_size(&"font_size"):
		return
	add_theme_font_size_override(&"font_size", px)
	# A page printed once (a paper's SubViewport) prints again with the new size.
	var page := get_viewport() as SubViewport if is_inside_tree() else null
	if page != null and page.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		page.render_target_update_mode = SubViewport.UPDATE_ONCE


## The font size `shown` (the text as printed) gets: design_size, or smaller until it fits, never under READABLE of it.
func size_for(shown: String) -> int:
	var face := get_theme_font(&"font")
	var px := design_size()
	var least := ceili(design_size() * READABLE)
	while size.x > 0.0 and px > least and not _fits(face, shown, px):
		px -= 1
	return px


func _fits(face: Font, shown: String, px: int) -> bool:
	var paragraph := TextParagraph.new()
	paragraph.add_string(shown, face, px)
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	var wrapped := autowrap_mode != TextServer.AUTOWRAP_OFF
	paragraph.width = size.x if wrapped else -1.0
	if wrapped and lines > 0 and paragraph.get_line_count() > lines:
		return false
	for i in paragraph.get_line_count():
		if paragraph.get_line_width(i) >= size.x:  # Strictly inside, never touching the edge.
			return false
	return true
