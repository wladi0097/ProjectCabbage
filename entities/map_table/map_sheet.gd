class_name MapSheet
extends Node3D
## One paper map sheet of the map table (MapTable): a 3.2 x 1.8 m sheet that lies flat or rolls itself
## up (assets/shaders/map_sheet.gdshader). Its origin is the middle of its top edge, where the roll
## ends up; the paper runs from there along +Z, map-right is +X. The print is `Page`, a 2D SubViewport
## with the sheet's art and its lettering (Labels, translated like any other text) at the art's
## viewBox pixels (1 px = 1 mm on the desk), drawn once and again when the language changes.
## `Page/Sheet/Layers` takes more art over the base and under the lettering (a TextureRect each, e.g.
## the "owned" overlay of a country): show or hide one, then call reprint(). pixel_at() turns a point
## on the desk into the art's pixels, for clicks on the open sheet. `Things`
## holds what stands on the sheet (buildings, markers): they tuck away before it rolls up and pop back
## up once it lies flat. `Core` is the steel tube the paper is wound on (props/roll_core.tscn): it
## stays at the top edge, inside the roll while rolled (its label `Band` round the roll shows then)
## and lying there like a scroll rod on its end caps while the sheet is open; rolled, the roll also
## wears its name tag (`Core/Tag`: tag_name, "WORLD", a country's name), which is how the roll in the
## table's holder is labelled. The sheets (world_sheet.tscn, war_sheet.tscn, countries/<id>.tscn)
## are written by tools/make_map_sheets.py from reports/maps/labels.json.
## The sheets are nested (WORLD > a country > the WAR on one of its farms): a sheet asks the table
## for another one with `sheet_wanted`.

## Asks the table (MapTable) to roll out sheet `sheet` (a MapSheet.id): a country's from the world
## sheet, "war" for the war on `farm` from a country's sheet, the country's again from a war won
## (`farm`: the farm just taken).
@warning_ignore("unused_signal")
signal sheet_wanted(sheet: StringName, farm: StringName)

## The paper (m): map-right along X, top to bottom along Z.
const SIZE := Vector2(3.2, 1.8)
## The roll: its core's radius and how far apart its turns lie (m), as in the shader.
## The art's viewBox is 3200 x 1800 px: 1 px is 1 mm of paper.
const PIXELS_PER_METRE := 1000.0
const CORE := 0.03
const PITCH := 0.008
## The core's end caps' radius (m): open, the core rests on them. And how far open the roll is
## still whole enough to wear its label band.
const CAP := 0.055
const BAND_UNTIL := 0.02
## Where the hint slip for a spot of the open sheet lies when the sheet has no spot_box (hint_pixel):
## top left, in the sea.
const HINT_PIXEL := Vector2(110.0, 300.0)
## The name tag's lettering is set this big (Label3D font size), and smaller for a name longer than
## TAG_CHARS, so it stays on the card, and smaller still if it is wider than TAG_WIDTH (full-width
## CJK letters: 14 of them measured 0.98 m on the 0.62 m card).
const TAG_FONT := 140
const TAG_CHARS := 16
## The card's width in the tag label's pixels (0.6 m at pixel_size 0.0005), a hair inside its 0.62 m.
const TAG_WIDTH := 1200.0
const TAG_FACE := preload("res://assets/fonts/oswald_font.tres")

## Which sheet this is (MapTable.show_sheet), its name on the hint slip over its roll, and the name
## on its roll's tag (roll_name; "": the title; tag_name).
@export var id: StringName
@export var title := ""
@export var roll_name := ""
## Where its print stays alive, barely (map_sheet.gdshader): the sea, the rivers and the ships of the
## art (assets/textures/map_alive/<sheet>.png, tools/make_map_alive.gd). None: the print lies still.
@export var alive_mask: Texture2D

## 1 lies flat, 0 is all rolled up at the top edge.
var open := 0.0:
	set(value):
		open = value
		_paper.set_shader_parameter(&"open", value)
		_core.position.y = core_height(value)
		_band.visible = value < BAND_UNTIL
		_roll_tag.visible = value < BAND_UNTIL
## How far the free edge stands up (0..1): paper memory, until the weights pin it down.
var lift := 0.0:
	set(value):
		lift = value
		_paper.set_shader_parameter(&"lift", value)

## What stands on the sheet, from map-left to map-right (the order of the pop-up wave), and each
## one's size when standing.
var _standing: Array[Node3D] = []
var _stand_scale: Array[Vector3] = []
## What the sheet's own tweens move on it right now (a hover's lift, a refusal's shake), by spot.
var _moving: Dictionary[StringName, Tween] = {}

@onready var _page: SubViewport = $Page
@onready var _paper: ShaderMaterial = $Paper.material_override
@onready var _core: Node3D = $Core
@onready var _band: Node3D = $Core/Band
@onready var _roll_tag: Node3D = $Core/Tag
@onready var _roll_tag_text: Label3D = $Core/Tag/Name


func _ready() -> void:
	_paper.set_shader_parameter(&"sheet_tex", _page.get_texture())
	_paper.set_shader_parameter(&"alive_mask", alive_mask)
	_paper.set_shader_parameter(&"alive_phase", alive_mask)
	open = open  # The paper, the core and the roll's tag as `open` has them (rolled up), before anyone sets it.
	lift = lift
	for child in $Things.get_children():
		_standing.append(child as Node3D)
	_standing.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.x < b.position.x)
	for thing in _standing:
		_stand_scale.append(thing.scale)
		thing.hide()
	_print_tag()
	_fit_lettering()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_fit_lettering()
		reprint()  # The lettering changed.
		_print_tag()


## Prints the page onto the paper again: after a layer or a label changed.
func reprint() -> void:
	_page.render_target_update_mode = SubViewport.UPDATE_ONCE


## The art's pixel (0..3200, 0..1800: its viewBox) under world point `point` on the lying sheet;
## outside that range the point is off the paper (on_paper).
func pixel_at(point: Vector3) -> Vector2:
	var local := global_transform.affine_inverse() * point
	return Vector2(local.x + SIZE.x / 2.0, local.z) * PIXELS_PER_METRE


## Where art pixel `pixel` lies in the world, on the lying sheet: pixel_at the other way round.
func point_at(pixel: Vector2) -> Vector3:
	return global_transform * Vector3(pixel.x / PIXELS_PER_METRE - SIZE.x / 2.0, 0.0, pixel.y / PIXELS_PER_METRE)


static func on_paper(pixel: Vector2) -> bool:
	return Rect2(Vector2.ZERO, SIZE * PIXELS_PER_METRE).has_point(pixel)


## The sheet's name on the hint slip over its roll.
func hint_title() -> String:
	return tr(title)


## The name on its roll's tag, in capitals: `roll_name`, or its title.
func tag_name() -> String:
	return Num.upper(tr(roll_name if roll_name != "" else title))


## Relabels the roll's tag (roll_name): ARCHIVED: EARTH on the world sheet (MapTable.archived).
func retag(roll: String) -> void:
	roll_name = roll
	_print_tag()


func _print_tag() -> void:
	_roll_tag_text.text = tag_name()
	_roll_tag_text.font_size = tag_size(_roll_tag_text.text)


## The tag lettering's font size for `shown`: TAG_FONT, smaller for a name longer than TAG_CHARS,
## and never wider than TAG_WIDTH as measured.
static func tag_size(shown: String) -> int:
	var letters := maxi(shown.length(), 1)
	var by_letters := roundi(TAG_FONT * minf(TAG_CHARS, letters) / letters)
	return mini(by_letters, Num.fit_size(TAG_FACE, shown, TAG_WIDTH, TAG_FONT))


## The map's printed lettering (the L<n> labels tools/make_map_sheets.py lays on the art: places, the
## title block) keeps its drawn size in English and German; a longer translation shrinks into the room
## the art left it (lettering_size).
func _fit_lettering() -> void:
	for label in get_node("Page/Sheet").get_children():
		if label is Label and is_lettering(label):
			label.add_theme_font_size_override(&"font_size", lettering_size(label))


static var _lettering_name := RegEx.create_from_string("^L\\d+$")


## Whether `label` is translated map lettering (an L<n> label) that lettering_size fits.
static func is_lettering(label: Label) -> bool:
	return _lettering_name.search(String(label.name)) != null and label.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED


## The size map lettering `label` prints at in the current language: its drawn size, smaller for a
## translation wider than its English or German (Num.home_size); a farm's name tag only for a name
## wider than the tag (NAME_TAG_ROOM), never under Num.HOME_LEAST of it either way.
static func lettering_size(label: Label) -> int:
	var drawn: int = label.get_meta(&"drawn_size", label.get_theme_font_size(&"font_size"))
	label.set_meta(&"drawn_size", drawn)
	if is_name_tag(label):
		return Num.fit_size(label.get_theme_font(&"font"), TranslationServer.translate(label.text), NAME_TAG_ROOM, drawn, ceili(drawn * Num.HOME_LEAST))
	return Num.home_size(label.text, drawn, label.get_theme_font(&"font"))


## The room a farm's name prints in on its name tag (px): the tag's 230 px, a hair inside.
const NAME_TAG_ROOM := 224.0


## Whether `label` is a farm's name tag: the lettering right before the site's price tag (Price_<site>).
static func is_name_tag(label: Label) -> bool:
	var parent := label.get_parent()
	var next := label.get_index() + 1
	return parent != null and next < parent.get_child_count() and String(parent.get_child(next).name).begins_with("Price_")


## What can be pointed at on the open sheet at art pixel `pixel` (a farm site's id), or nothing.
## A sheet with such spots (FarmRegister) says here what they are, hint() what the hint slip reads
## for one, hover() lifts one (or none) and press() is a click on one.
func spot_at(_pixel: Vector2) -> StringName:
	return &""


func hint(_spot: StringName) -> String:
	return ""


## Where the hint slip for a spot lies when the sheet has no spot_box for it: its top left corner on
## this art pixel, on a part of the sheet where it covers no spot (HINT_PIXEL unless the sheet knows better).
func hint_pixel() -> Vector2:
	return HINT_PIXEL


## What spot `spot` covers of the art (px): its token and its tags. The hint slip lies right beside
## it (MapTable.beside). An empty Rect2: the slip lies at hint_pixel instead.
func spot_box(_spot: StringName) -> Rect2:
	return Rect2()


## What `tag` (a Label on the page, its lettering centred in it) covers with its lettering (px).
static func lettering(tag: Label) -> Rect2:
	var text := tag.get_minimum_size()
	return Rect2(tag.position + (tag.size - text) / 2.0, text)


func hover(_spot: StringName) -> void:
	pass


func press(_spot: StringName) -> void:
	pass


## Whether art pixel `pixel` is on a paper lying open on the sheet (a deed, a declaration of war, the
## negotiation letter): a click there is the paper's (MapTable), never one on the bare sheet that puts it away.
func on_laid_paper(_pixel: Vector2) -> bool:
	return false


## The mouse moved over the open sheet, to art pixel `pixel` ((-1, -1): off it): what is dragged
## follows (FarmRegister: a bundle onto the negotiation letter).
func drag(_pixel: Vector2) -> void:
	pass


## The corners (world) of a paper on the sheet the camera should glide in on to be read (MapTable:
## the negotiation letter); empty for none.
func focus() -> PackedVector3Array:
	return PackedVector3Array()


## The left button came up with the mouse on `spot` (&"": on nothing): what is dragged is let go.
func release(_spot: StringName) -> void:
	pass


## Whether something plays out on the sheet that must not be rolled up under (a purchase, an offer).
func busy() -> bool:
	return false


func thing_count() -> int:
	return _standing.size()


## Stands thing `i` up by `k`: 0 tucked away (hidden) .. 1 standing; beyond 1 it overshoots.
func raise_thing(k: float, i: int) -> void:
	_standing[i].visible = k > 0.001
	_standing[i].scale = _stand_scale[i] * maxf(k, 0.001)


## The sheet is about to roll up (MapTable._swap): whatever its own tweens move lands at once, so
## no hover's lift outlasts the things tucking away and stands one up again on the roll.
func finish_moves() -> void:
	for tween: Tween in _moving.values():
		if tween.is_valid():
			tween.custom_step(60.0)
	_moving.clear()


## Whether thing `i` stands on the sheet (not tucked away).
func thing_up(i: int) -> bool:
	return _standing[i].visible


## How high the core's axis lies over the sheet's top edge (m) with `open_now` of the sheet lying
## flat: in the roll's middle, and never lower than its end caps let it.
static func core_height(open_now: float) -> float:
	return maxf(roll_radius(open_now), CAP)


## The roll's outer radius (m) with `open_now` (0..1) of the sheet lying flat: it grows as it takes
## up paper, from the bare core to roll_radius(0.0).
static func roll_radius(open_now: float) -> float:
	return sqrt(CORE * CORE + PITCH / PI * SIZE.y * (1.0 - clampf(open_now, 0.0, 1.0)))
