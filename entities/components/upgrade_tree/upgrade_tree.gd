class_name UpgradeTree
extends Control
## An upgrade tree view, shared by the projector's sheet (entities/projector/) and the farm TV's CH2
## (entities/farm_tree/). Its host sets the rect, `rules` and `light`; the palette and font are set
## in the host's scene. `rules` is the script that holds the tree: its NODES and THEMES and these
## static rules on a save: node_data, is_shown, is_reachable, is_open, is_dept, locked_by, is_bought,
## price_of, can_hold, can_buy, buy, requirement, themes_shown, drawn_key (whatever else changes the
## drawing) and SEEN, the save list of its nodes seen reachable (unseen ones are marked NEW for the
## showing they turn up in: a tag on the node, and while it is panned off view a marker on the
## view's edge pointing its way).
## Round the hub sit the departments (`dept`, if any): info only, never bought, so drawn as
## label plates in the hub's green rather than circles. Each node: a circle with a glyph and its name
## above; hovered, a block with name, description and cost (coins, or `currency` "findings", "stock"
## for cabbages); held for HOLD_TIME, it is bought (`bought`; can't pay: `denied`). Like a phone map, a
## held press dragged across the tree pans it (kept in view) and the wheel zooms it; a double-click
## recentres (on a node, debug builds only: buys it free, buy_free). Edges are drawn once on Layer, around its own origin, and
## each node on its own item over them (_items); both only redrawn when they change (a purchase
## redraws the few nodes it changed, not all of them: a whole redraw is a hitch); panning just moves it, and while the view zooms or its rect resizes the picture it
## has is stretched, drawn sharp again once that has held still for SETTLE (a redraw of the whole
## tree costs several frames). Hover, hold and the popup go on Top, redrawn each frame.
## Layer is a Node2D, not a Control: a Control is culled by its own (here empty) rect, so the whole
## tree vanished once the hub was panned out of view.

signal bought(id: String, paid: int)
signal denied

const FONT := preload("res://assets/fonts/oswald_font.tres")
const HOLD_TIME := 0.6
## Zoomed right out, the whole tree with its theme headings fits.
const ZOOM_MIN := 0.27
const ZOOM_MAX := 2.5
## One wheel notch zooms by this factor, about the cursor.
const ZOOM_STEP := 1.15
const WIDEN := 1.6
## A category pill's colour block, in pill heights (a sub-heading's narrower, it has no glyph), and the
## air after it and after the title.
const BLOCK := 1.1
const BLOCK_SUB := 0.45
const PILL_AIR := 0.3
const PILL_END := 0.45
## A press that moves less than this (px) is a click (a hold), not a pan.
const CLICK_PX := 8.0
## WASD / arrows (pan_* actions), held with the mouse on the tree, move the view this many view
## heights per second.
const KEY_PAN := 1.1
## Seconds a showing must last (or the mouse touch the tree) before what it marks NEW counts as seen:
## still marked for the rest of that showing, gone the next.
const SEEN_TIME := 1.5
## Kept in a tree's SEEN list once it has been shown: an empty list is a tree never opened (or a save
## from before NEW), whose first showing counts everything reachable as seen.
const FIRST_LOOK := "-opened-"
## An off-view NEW node's edge marker sits this far (px) inside the view's border.
const EDGE_INSET := 26.0
## A node's popup: its width, the body's font size and line step (px), and the room for a line.
const POPUP_WIDTH := 430.0
const POPUP_BODY := 21
## The popup body's alpha (of the lamp): the description (the rules) at full beam, the flavour
## line dimmer, an aside (like PaperNote.FLAVOUR_INK on the desk cards).
const FLAVOUR_ALPHA := 0.6
const BODY_ALPHA := 1.0
const POPUP_STEP := 27.0
const POPUP_TEXT := POPUP_WIDTH - 32.0
## A survey count line (_draw_gate): the step it adds, its box and icon (px), where its text starts.
const GATE_STEP := 32.0
const GATE_ICON := 20.0
const GATE_TEXT := GATE_ICON * 2.0 + 14.0
## How far short of POPUP_TEXT a popup body wraps (popup_lines).
const WRAP_SLACK := 3.0
## A popup's title, on one line: TITLE_SIZE, smaller for a long name (title_size), never under
## TITLE_LEAST so it still stands over the body.
const TITLE_SIZE := 30
const TITLE_LEAST := 22
## Seconds the tree's scale must hold still (the wheel at rest, the sheet done widening) before the
## stretched picture is drawn sharp again.
const SETTLE := 0.12
## A point off every view: hovering it hovers nothing.
const OFF := Vector2(-1e9, -1e9)
## The feel of a purchase (seconds), weighty like office equipment, never bouncy: the hover glow
## easing in and out; a hold let go early draining back; the stamp's rim settling and its one ring
## spreading; the ink line running out to each upgrade a purchase opens, and that upgrade lighting up
## as it arrives; a refused hold's shake (SHAKE_PX, a few beats, dying out).
const HOVER_IN := 0.1
const HOVER_OUT := 0.14
const SPRING_BACK := 0.15
const STAMP_TIME := 0.16
const STAMP_RING := 0.35
const FLOW_TIME := 0.45
## An upgrade becoming buyable eases from its old look to the new (the state itself is immediate):
## opened (out of reach or locked before), its ring draws itself round in UNLOCK_SWEEP and the glow
## swells once and settles over UNLOCK_TIME; only newly affordable, a shorter AFFORD_TIME ease with
## one faint ring, that ring at most once per AFFORD_COOLDOWN a node (passive income crosses prices often).
const UNLOCK_TIME := 0.4
const UNLOCK_SWEEP := 0.25
const AFFORD_TIME := 0.25
const AFFORD_COOLDOWN := 8.0
const SHAKE_TIME := 0.2
const SHAKE_PX := 4.0
## A hold ticks a counter notch at each quarter, each tick a little higher, never past NOTCH_PITCH_MAX.
const NOTCHES := 4
const NOTCH_PITCH_STEP := 0.06
const NOTCH_PITCH_MAX := 1.15

@export var font: Font = FONT
## The face of a popup's ¶ cost figure, when it differs from `font` (CH2's terminal font: the
## Findings counter's Oswald Bold, so ¶ reads as the same currency everywhere); null: `font`.
@export var price_font: Font
## Lines, rims and text; the contrast colour (a bought node's glyph, the popup's text); the ground
## the tree is drawn on; the hub's green; a refused hold; what a node waits for.
@export var ink := Color(0.13, 0.15, 0.14)
@export var beam := Color(0.78, 0.84, 0.84)
@export var ground := Color(0.36, 0.39, 0.36)
@export var accent := Color(0.42, 0.72, 0.24)
@export var refused := Color(0.55, 0.12, 0.1)
@export var warn := Color(0.85, 0.35, 0.3)
@export var glow := Color(0.846, 0.888, 0.888, 0.25)
## A category pill's body, the same for every category (its family colour is the block and the rim).
@export var paper := Color(0.62, 0.65, 0.62)
## The projector lamp's slow shimmer on the nodes (pulse).
@export var shimmer := false
## The hover popup drawn this many times its size, about the node (a host seen from afar: the
## depot sheet on the map table).
@export var popup_scale := 1.0
## Where the hub sits in the view, as a fraction of its size (the depot's org chart: at the top).
@export var hub_at := Vector2(0.5, 0.5)
## Each node not yet bought carries its price as a tag on its right (price_tag; the SURVEY sheet).
@export var show_prices := false
## The NEW tags (and their edge markers) and the hint drawn this many times their size: a host seen from afar (the
## depot sheet, the farm TV) keeps them readable on screen.
@export var tag_scale := 1.0
## The tree prints its own hint in its bottom right corner; off for a host that prints hint() itself.
@export var draws_hint := true
## A tree that settles far out (the farm tree in chapter 4): with nodes under FAR_RADIUS px, only what can be
## bought next prints its name (_place_names), the rest are discs until zoomed in on or hovered. What can be
## bought next keeps FAR_TITLE px on the way in, until its title has grown past that by itself.
@export var far_names := false
const FAR_RADIUS := 13.0
const FAR_TITLE := 15
## The sizes such a name is tried at until one fits; if none does it stays a disc.
const FAR_SIZES: Array[int] = [FAR_TITLE, 13, 11]
## The faintest such a name is drawn (one that can't be paid yet).
const FAR_ALPHA := 0.6
## How far (px) a name stays off the sides of a disc not its own.
const FAR_AIR := 14.0
## Where such a name may stand by its disc, best first: (0, -1) over it, (0, 1) under, (±1, 0) beside; a part of x
## slides it that far along.
const FAR_SPOTS: Array[Vector2] = [Vector2(0, -1), Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0),
		Vector2(0.3, -1), Vector2(-0.3, -1), Vector2(0.3, 1), Vector2(-0.3, 1),
		Vector2(0.6, -1), Vector2(-0.6, -1), Vector2(0.6, 1), Vector2(-0.6, 1),
		Vector2(0.9, -1), Vector2(-0.9, -1), Vector2(0.9, 1), Vector2(-0.9, 1)]
## The faintest a price tag is drawn (a greyed node's own ink can go to 0.16).
const TAG_ALPHA := 0.5
## A nuclear node's halo (is_nuclear): a soft green rim round its circle, NUCLEAR_RINGS rings each
## NUCLEAR_RING of the radius wide, fading out. Its colour is the scene's (`nuclear_glow`, alpha the
## strength), so each host tunes it to its own palette.
@export var nuclear_glow := Color(0.45, 0.9, 0.3, 0.7)
const NUCLEAR_RINGS := 6
const NUCLEAR_RING := 0.12
## The desk cards whose runs are nuclear (chapter 4: the projector's and the farm tree's).
const NUCLEAR_CARDS := ["nuclear_research", "isotope_seed", "inaction"]

## The tree's script (see above), set by the host.
var rules: Variant
## How far the wheel zooms out (the host lowers it when its tree outgrows ZOOM_MIN: the projector's wide sheet).
var zoom_min := ZOOM_MIN
## The zoom the view starts at and a double-click returns to (the host changes it with home()).
var zoom_home := 1.0
## The pan the view starts at (with zoom_home).
var pan_home := Vector2.ZERO
## How lit the tree is, 0..1: it fades with it, and only takes hovers and holds above 0.9.
var light := 1.0

var _hovered := ""
## The THEMES heading under the mouse (index), or -1: its popup shows the category.
var _hovered_theme := -1
var _holding := ""
var _hold := 0.0
var _denied := 0.0
## The tree's pan (px) and zoom; a press pans once it moves past CLICK_PX.
var _pan := Vector2.ZERO
var _zoom := 1.0
var _panning := false
var _panned := false
var _pan_press := Vector2.ZERO
var _pan_start := Vector2.ZERO
## The mouse is on the tree: only then do the pan keys move it.
var _mouse_in := false
## The process frame of the last mouse event the tree heard (has_mouse).
var _heard := -1
var _layer_key := []
## The wheel scale (px per unit, zoomed) the layer's picture was drawn at (zero: not drawn yet), the
## scale last frame, and the seconds it has held still.
var _drawn_unit := Vector2.ZERO
var _last_unit := Vector2.ZERO
var _still := 0.0
## Nodes marked NEW this showing (unseen when it began, or turned up during it from elsewhere: what
## a purchase here opens is seen at once, _purchased), until it ends.
var _fresh: Array[String] = []
## The tree is on show (lit, visible, its viewport drawing), for how long (s), and the mouse has
## touched it (a hover, a pan, the wheel): then what is NEW counts as seen.
var _showing := false
var _shown_for := 0.0
var _touched := false
## THEMES that have a node showing (headings drawn), by index, and the ids showing (is_shown),
## both worked out when the layer is.
var _themes_shown: Array[bool] = []
var _shown := {}
## The hover glow (0..1) and the node it is on (kept while it fades out).
var _glow := 0.0
var _glow_id := ""
## The hold gauge as drawn (drains back after an early let-go), the node it is on, the notches passed.
var _gauge := 0.0
var _gauge_id := ""
var _notch := 0
## The node just bought and the seconds since (its stamp), -1: none.
var _stamp_id := ""
var _stamp_t := -1.0
## Upgrades a purchase just opened, waiting for their ink line (id -> it was locked rather than out of
## reach before, so it is drawn as it was until the line arrives), and the seconds the lines have run.
var _flows := {}
var _flow_t := 0.0
## Each node's canvas item on Layer (made on the first draw, one per NODES entry) and what it last drew
## (node_key): only an item whose key changed is drawn again.
var _items := {}
var _item_keys := {}
## The item under the nodes with the theme headings and the hub, and what it last drew.
var _headings: Node2D
var _headings_key := []
## Each upgrade's look as the layer last drew it (_look), to tell what just became buyable.
var _looks := {}
## The names _place_names placed: id -> [box about the node's centre, type size].
var _names := {}
## Upgrades easing into a buyable look (drawn on Top, left off the layer meanwhile): id -> [the look
## they had, seconds in, it was opened rather than only afforded, it rings].
var _lights := {}
## Seconds the tree has run (_animate), and when each upgrade last rang as affordable.
var _clock := 0.0
var _afford_at := {}
## Seconds of a refused hold's shake left.
var _shake := 0.0
static var _plate_style: StyleBoxFlat

@onready var _layer: Node2D = $Layer
@onready var _top: Control = $Top
## A faint relay tick as the mouse comes onto a node; a ratchet winding up while one is held to buy.
@onready var _hover_tick: AudioStreamPlayer = $HoverTick
@onready var _wind: AudioStreamPlayer = $HoldWind
## A counter notch at each quarter of a hold; a relay as the ink line reaches an upgrade it opened.
@onready var _notch_tick: AudioStreamPlayer = $HoldNotch
@onready var _reveal_relay: AudioStreamPlayer = $Reveal
## A key going down as a hold on a node it can pay for starts; the approval stamp as the hold buys it.
## The tree's own, so every host sounds a purchase the same (hosts play no buy sound of their own).
@onready var _press: AudioStreamPlayer = $Press
@onready var _approved: AudioStreamPlayer = $Approved
## The bus the tree's own tick and wind play on: its table's (tools/assign_buses.py sets it per scene).
@export var sound_bus: StringName = &"SfxDesk"


func _ready() -> void:
	for player: AudioStreamPlayer in [_hover_tick, _wind, _notch_tick, _reveal_relay, _press, _approved]:
		player.bus = sound_bus
	_layer.draw.connect(_draw_layer)
	_top.draw.connect(_draw_top)


func _process(delta: float) -> void:
	var save: SaveGame = SaveManager.save
	_denied = maxf(_denied - delta, 0.0)
	_animate(delta)
	if _holding != "" and light > 0.9:
		if rules.can_buy(_holding, save):
			_hold += delta / HOLD_TIME
			_gauge = minf(_hold, 1.0)
			_gauge_id = _holding
			var notch := mini(int(_hold * NOTCHES), NOTCHES - 1)
			if notch > _notch:
				_notch = notch
				_notch_tick.pitch_scale = notch_pitch(notch)
				_notch_tick.play()
			if _hold >= 1.0:
				var id := _holding
				var paid: int = rules.price_of(id, save)
				var before := _states(save)
				rules.buy(id, save)
				_holding = ""
				_hold = 0.0
				_purchased(id, before, save)
				bought.emit(id, paid)
		elif _denied == 0.0:
			_denied = 0.5
			_shake = SHAKE_TIME
			denied.emit()
	# The wind-up runs only while a hold that can pay is filling; let go early, it stops.
	var winding: bool = _holding != "" and light > 0.9 and rules.can_buy(_holding, save)
	if winding and not _wind.playing:
		_wind.play()
	elif not winding and _wind.playing:
		_wind.stop()
	_showing_now(light > 0.0 and is_visible_in_tree() and page_on_show(get_viewport() as SubViewport), delta, save)
	if not is_visible_in_tree():
		return
	var keys := Input.get_vector("pan_left", "pan_right", "pan_up", "pan_down")
	if _mouse_in and light > 0.9 and keys != Vector2.ZERO:
		# D looks further right: the tree slides left, kept in view like a drag.
		_pan = _clamp_pan(_pan - keys * size.y * KEY_PAN * delta)
	var wheel := _wheel()
	var unit: Vector2 = wheel[1]
	_layer.position = wheel[0]
	_layer.modulate.a = light * (pulse(Time.get_ticks_msec() / 1000.0) if shimmer else 1.0)
	_top.size = size
	_still = _still + delta if unit == _last_unit else 0.0
	_last_unit = unit
	var key: Array = [save.get_instance_id(), TranslationServer.get_locale()] + rules.drawn_key(save)
	if far_names:
		key.append(new_tags())  # The names stand clear of them.
	# What the tree shows changed, or nothing sharp is drawn yet: drawn now. Only its scale changed
	# (zoom, the rect): the picture is stretched (below) until the scale has held still.
	if key != _layer_key or _drawn_unit.x <= 0.0 or _drawn_unit.y <= 0.0 or (unit != _drawn_unit and _still >= SETTLE):
		_layer_key = key
		_drawn_unit = unit
		_themes_shown = rules.themes_shown(save)
		_shown.clear()
		for node: Dictionary in rules.NODES:
			if rules.is_shown(node.id, save):
				_shown[node.id] = true
		if _showing:
			for id: String in unseen(rules, save):
				if not _fresh.has(id):
					_fresh.append(id)
		_light_up(save)
		_place_names(unit, wheel[2])
		_layer.queue_redraw()
		_queue_nodes(save, unit)
	_layer.scale = stretch(_drawn_unit, unit)
	_top.queue_redraw()


## The showing starts (`on`, it was off: first_look, and what is unseen is marked NEW) or ends (NEW
## dropped); while on, once SEEN_TIME has passed or the mouse touched the tree, NEW counts as seen.
func _showing_now(on: bool, delta: float, save: SaveGame) -> void:
	if on and not _showing:
		first_look(rules, save)
		_fresh = unseen(rules, save)
		_shown_for = 0.0
		_touched = false
	elif not on and _showing:
		_fresh.clear()
	_showing = on
	if not on:
		return
	_shown_for += delta
	if _shown_for >= SEEN_TIME or _touched:
		mark_seen(rules, _fresh, save)


## Whether page `vp` (the SubViewport the tree is drawn in; null: straight on screen) is on show: it
## draws and its host is visible. A hidden depot sheet still prints its page once (reprint), and
## counting that as a showing took the first look before the player ever opened it.
static func page_on_show(vp: SubViewport) -> bool:
	if vp == null:
		return true
	var host := vp.get_parent()
	var host_shown := not (host is Node3D and not (host as Node3D).is_visible_in_tree()) \
			and not (host is CanvasItem and not (host as CanvasItem).is_visible_in_tree())
	return vp.render_target_update_mode != SubViewport.UPDATE_DISABLED and host_shown


## The nodes of tree `tree` showing, reachable, not padlocked and not bought in `save` that are not in
## its SEEN list, in NODES order (a padlocked node is new, and seen, only once its lock lifts).
static func unseen(tree: Variant, save: SaveGame) -> Array[String]:
	var seen: PackedStringArray = save.get(tree.SEEN)
	var out: Array[String] = []
	for node: Dictionary in tree.NODES:
		if not seen.has(node.id) and tree.is_shown(node.id, save) and tree.is_reachable(node.id, save) \
				and tree.locked_by(node.id, save) == "" and not tree.is_bought(node.id, save):
			out.append(node.id)
	return out


## Tree `tree` comes on show in `save`: shown before (its SEEN list holds anything), nothing happens;
## never (a new tree, or a save from before NEW), everything reachable counts as seen already, so a
## first look doesn't light up all over.
static func first_look(tree: Variant, save: SaveGame) -> void:
	if (save.get(tree.SEEN) as PackedStringArray).is_empty():
		mark_seen(tree, [FIRST_LOOK] + unseen(tree, save), save)


## `ids` join tree `tree`'s SEEN list in `save` (those not in it yet).
static func mark_seen(tree: Variant, ids: Array, save: SaveGame) -> void:
	var seen: PackedStringArray = save.get(tree.SEEN)
	var grew := false
	for id: String in ids:
		if not seen.has(id):
			seen.append(id)
			grew = true
	if grew:
		save.set(tree.SEEN, seen)


## The nodes drawn with a NEW tag now (marked NEW, its ink line from a purchase already arrived).
func new_tags() -> Array[String]:
	return _fresh.filter(func(id: String) -> bool: return not _flows.has(id))


## A NEW node panned or zoomed wholly out of view gets a marker on the view's edge: [id, where
## (EDGE_INSET inside the border, on the line from the view's middle to the node), the way to the node
## (unit)]. One still partly on view carries its own tag instead (kept inside the view).
func edge_marks() -> Array:
	var wheel := _wheel()
	var view := Rect2(Vector2.ZERO, size)
	var out := []
	for id in new_tags():
		var at: Vector2 = wheel[0] + rules.node_data(id).at * wheel[1]
		if not _body(id, at, wheel[2]).intersects(view):
			out.append([id, edge_point(view, at, EDGE_INSET), (size / 2.0).direction_to(at)])
	return out


## Node `id`'s body at `at` (radius `r`): its circle's square, or a department's plate.
func _body(id: String, at: Vector2, r: float) -> Rect2:
	return _plate(id, at, r) if rules.is_dept(id) else Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0)


## How far a marker `spot` slides along the view's edge (in `step`s, each way in turn, up to
## `tries` each way) to clear every rect in `blocked` while staying inside `view`: ZERO if it is
## already clear, or if nowhere along the edge is.
static func clear_slide(spot: Rect2, step: Vector2, blocked: Array, view: Rect2, tries: int = 12) -> Vector2:
	for i in tries * 2 + 1:
		var shift := step * ceilf(i / 2.0) *(1.0 if i % 2 == 1 else -1.0)
		var moved := Rect2(spot.position + shift, spot.size)
		if not view.encloses(moved):
			continue
		if blocked.all(func(rect: Rect2) -> bool: return not rect.intersects(moved)):
			return shift
	return Vector2.ZERO


## Where point `at` off rect `view` is marked: on the line from the view's middle toward it, `inset`
## px inside the border. `at` itself when it lies within that inset border (on view: no marker).
static func edge_point(view: Rect2, at: Vector2, inset: float) -> Vector2:
	var inner := view.grow(-inset)
	if inner.has_point(at):
		return at
	var middle := view.get_center()
	var d := at - middle
	var half := inner.size / 2.0
	var t := minf(half.x / absf(d.x) if d.x != 0.0 else INF, half.y / absf(d.y) if d.y != 0.0 else INF)
	return middle + d * t


## Moves the purchase feel on by `delta` s: the hover glow, a let-go gauge draining, the stamp, the
## ink lines (their end reveals what they open: drawn as it is now), the light-ups, the shake.
func _animate(delta: float) -> void:
	if _hovered != "":
		if _glow_id != _hovered:
			_glow = 0.0
			_glow_id = _hovered
		_glow = minf(_glow + delta / HOVER_IN, 1.0)
	else:
		_glow = maxf(_glow - delta / HOVER_OUT, 0.0)
	if _holding == "":
		_gauge = maxf(_gauge - delta / SPRING_BACK, 0.0)
		_notch = 0
	if _stamp_t >= 0.0:
		_stamp_t = -1.0 if _stamp_t + delta > STAMP_RING else _stamp_t + delta
	_shake = maxf(_shake - delta, 0.0)
	_clock += delta
	for id: String in _lights.keys():
		_lights[id][1] += delta
		if _lights[id][1] >= (UNLOCK_TIME if _lights[id][2] else AFFORD_TIME):
			_lights.erase(id)
			_layer_key = []  # Settled: back on the layer, in its new look.
	if not _flows.is_empty():
		_flow_t += delta
		if _flow_t >= FLOW_TIME:
			_land_flows()


## The ink lines arrive: what they opened is drawn open now (and lights up, _light_up), with a relay.
func _land_flows() -> void:
	_flows.clear()
	_layer_key = []
	_reveal_relay.play()


## An upgrade's look in `save` as drawn: 0 out of reach, 1 locked, 2 open but not paid for, 3 open
## and paid for, 4 bought.
func _look(node: Dictionary, save: SaveGame) -> int:
	if rules.is_bought(node.id, save):
		return 4
	var state := _state(node.id, save)
	if state < 2:
		return state
	return 3 if can_pay(node, rules.price_of(node.id, save), save) else 2


## How an upgrade going from look `from` to `to` (_look) lights up: 1 opened (it was out of reach or
## locked), 2 only afforded now, 0 not at all (it got no more buyable, or was bought).
static func light_kind(from: int, to: int) -> int:
	if from <= 1 and (to == 2 or to == 3):
		return 1
	return 2 if from == 2 and to == 3 else 0


## How far an ease into a new look `seconds` in (of `time`) has come: 0 the old look .. exactly 1
## the new, cubic out (weighty, no overshoot).
static func light_blend(seconds: float, time: float) -> float:
	var t := clampf(seconds / time, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)


## The layer is about to be drawn again: each upgrade that has become buyable since it last was
## starts easing into its new look (light_kind; an affordable ring at most once per AFFORD_COOLDOWN).
func _light_up(save: SaveGame) -> void:
	var looks := {}
	for node: Dictionary in rules.NODES:
		if not _shown.has(node.id) or rules.is_dept(node.id):
			continue
		var look := _look(node, save)
		looks[node.id] = look
		var kind := light_kind(_looks.get(node.id, 4), look)
		if kind == 0:
			continue
		var rings: bool = kind == 1 or _clock - _afford_at.get(node.id, -AFFORD_COOLDOWN) >= AFFORD_COOLDOWN
		if kind == 2 and rings:
			_afford_at[node.id] = _clock
		_lights[node.id] = [_looks[node.id], 0.0, kind == 1, rings]
	_looks = looks


## Each upgrade showing (departments aside) in `save` and how open it is (_state: 0 out of reach, 1
## locked, 2 open to buy or bought), to tell what a purchase opens.
func _states(save: SaveGame) -> Dictionary:
	var out := {}
	for node: Dictionary in rules.NODES:
		if not rules.is_dept(node.id) and rules.is_shown(node.id, save):
			out[node.id] = state_of(rules, node.id, save)
	return out


## How open node `id` of tree `tree` is in `save`: 0 out of reach, 1 locked, 2 open (bought counts).
static func state_of(tree: Variant, id: String, save: SaveGame) -> int:
	if tree.is_bought(id, save):
		return 2  # Bought stays open, its line solid, even if a card or farm it needed is gone from the save.
	if not tree.is_reachable(id, save):
		return 0
	return 1 if tree.locked_by(id, save) != "" else 2


## state_of as drawn: an upgrade still waiting for its ink line is drawn as it was before the purchase.
func _state(id: String, save: SaveGame) -> int:
	if _flows.has(id):
		return 1 if _flows[id] else 0
	return state_of(rules, id, save)


## Node `id` was just bought (`before`: _states before it): its stamp starts, and an ink line runs out
## to each upgrade that purchase opened, which shows as it was until the line arrives.
func _purchased(id: String, before: Dictionary, save: SaveGame) -> void:
	# What this purchase opens right under it (its children, or anything on view) the player watched
	# open: seen at once, never marked NEW. What it unlocks off view elsewhere (an `after`) stays NEW.
	var wheel := _wheel()
	var view := Rect2(Vector2.ZERO, size)
	mark_seen(rules, unseen(rules, save).filter(func(n: String) -> bool:
		return not _fresh.has(n) and (rules.node_data(n).parent == id
				or _body(n, wheel[0] + rules.node_data(n).at * wheel[1], wheel[2]).intersects(view))), save)
	# The node bought loses its NEW tag (and edge marker) at once, and counts as seen.
	_fresh.erase(id)
	mark_seen(rules, [id], save)
	if not _flows.is_empty():
		_land_flows()  # A second purchase before the last lines arrived: those land at once.
	_approved.play()
	_gauge = 0.0
	_stamp_id = id
	_stamp_t = 0.0
	_flows = opened(before, _states(save))
	_flow_t = 0.0


## The upgrades open in `after` that were not in `before` (both _states), each mapped to whether it
## was locked (rather than out of reach or hidden) before.
static func opened(before: Dictionary, after: Dictionary) -> Dictionary:
	var out := {}
	for id: String in after:
		if after[id] == 2 and before.get(id, 0) != 2:
			out[id] = before.get(id, 0) == 1
	return out


## The pitch of a hold's notch tick `notch` (1 at the first quarter): a little higher each, capped.
static func notch_pitch(notch: int) -> float:
	return minf(1.0 + notch * NOTCH_PITCH_STEP, NOTCH_PITCH_MAX)


## The view goes dark: hover and hold drop, and this showing ends (what it marked NEW is not next time).
func close() -> void:
	_showing = false
	_fresh.clear()
	_flows.clear()
	_lights.clear()
	_looks.clear()
	_stamp_t = -1.0
	_gauge = 0.0
	_glow = 0.0
	_shake = 0.0
	_layer_key = []
	_drawn_unit = Vector2.ZERO
	_hovered = ""
	_hovered_theme = -1
	_holding = ""


## How far a picture drawn at wheel scale `drawn` is stretched to show at scale `now` (1, 1: sharp).
static func stretch(drawn: Vector2, now: Vector2) -> Vector2:
	return now / drawn if drawn.x > 0.0 and drawn.y > 0.0 else Vector2.ONE


## The lamp's slow, gentle shimmer (about 0.95..1): two slow waves, never a per-frame flicker.
static func pulse(time: float) -> float:
	return 1.0 - 0.03 * (0.5 + 0.5 * sin(time * 1.3)) - 0.02 * (0.5 + 0.5 * sin(time * 3.1 + 1.0))


## The save number node `node` is paid in: "coins" unless it says "findings" or "stock" (cabbages).
static func currency_of(node: Dictionary) -> String:
	return node.get("currency", "coins")


## Every currency node `node` costs at `price`, {currency: amount}: its own first, then its `also`
## (a second cost, as on a desk card: {stock = 25000}).
static func bill(node: Dictionary, price: int) -> Dictionary:
	var all := {currency_of(node): price}
	all.merge(node.get("also", {}))
	return all


## The save holds every currency of node `node`'s bill at `price`. Cabbages `out` of the store (on the
## mat, in a hand; UpgradeDesk.units_out) can't pay, as on the desk; by default the ones out now.
static func can_pay(node: Dictionary, price: int, save: SaveGame, out := units_out_now()) -> bool:
	return UpgradeDesk.affords(save, bill(node, price), out)


## The cabbages out of the store right now (UpgradeDesk.units_out over the scene's cabbages).
static func units_out_now() -> Vector2i:
	var tree := Engine.get_main_loop() as SceneTree
	return UpgradeDesk.units_out(tree.get_nodes_in_group(&"cabbages")) if tree != null else Vector2i.ZERO


## A node's price tag beside it (show_prices), and the same short form for a balance.
const PRICE_TAG := {coins = "$%s", findings = "¶%s", stock = "%s CABBAGES"}


## `amount` of currency `currency` ("coins", "findings", "stock") in its short form
## (PRICE_TAG): "$500K", "¶1".
static func price_tag(currency: String, amount: int) -> String:
	return TranslationServer.translate(PRICE_TAG.get(currency, PRICE_TAG.coins)) % Num.text(amount)


## A popup's cost line for node `node` at `price`, in its currency, then its `also` ("COST ¶500 + 300").
## The cabbage figure is bare: the popup draws the cabbage icon before it (UpgradeCard.icon_of).
static func cost_text(node: Dictionary, price: int) -> String:
	var parts := cost_parts(node, price)
	return "".join(parts.map(func(part: Array) -> String: return part[1]))


## Node `node`'s cost line at `price` cut into [currency, text]: the COST word ("" as currency; the
## desk's translated "COST $%s" without its figure), then each currency's figure, "$5K", "¶200K", "5K"
## (cabbages: the icon is their sign) with " + " between.
static func cost_parts(node: Dictionary, price: int) -> Array:
	var word := TranslationServer.translate("COST $%s").split("$%s")[0].strip_edges()
	return [["", word + " "]] + node_tag(node, price)


## Node `node`'s price tag beside it at `price` (show_prices) as [currency, text] pieces (cost_parts
## without the COST word): "¶60K", " + ", "25K" (drawn behind the cabbage icon).
static func node_tag(node: Dictionary, price: int) -> Array:
	var parts := []
	var all := bill(node, price)
	for currency: String in all:
		if not parts.is_empty():
			parts.append(["", " + "])
		parts.append([currency, UpgradeCard.price_text(all[currency], currency if currency in ["stock", "findings"] else "coins")])
	return parts


## Takes node `node`'s `price` from the save in its currency (cabbages come off the stock, plain ones
## first, as on the desk: UpgradeDesk.pay).
static func pay(node: Dictionary, price: int, save: SaveGame, out := units_out_now()) -> void:
	var all := bill(node, price)
	for currency: String in all:
		UpgradeDesk.pay(save, currency, all[currency], out)


## Node `id` (`node`) bought at `paid`: one log line of kind `kind` per currency of its bill, as a desk
## card (SaveGame.LOG_COLUMNS: one price each).
static func log_bought(kind: String, id: String, node: Dictionary, paid: int) -> void:
	var all := bill(node, paid)
	for currency: String in all:
		SaveManager.log_event(kind, id, all[currency], currency)


## Debug builds only (`debug`; a double-click on a node): node `id` of tree `tree` bought free through
## the tree's own buy, its price handed over first so every effect is a normal purchase's. Still
## refused when out of reach or locked (stamp its card free on the desk first). Whether it was bought.
static func buy_free(tree: Script, id: String, save: SaveGame, debug: bool) -> bool:
	if not debug or not tree.can_hold(id, save):
		return false
	var all := bill(tree.node_data(id), tree.price_of(id, save))
	for currency: String in all:
		save.set(currency, save.get(currency) + all[currency])
	if tree.buy(id, save):
		return true
	for currency: String in all:
		save.set(currency, save.get(currency) - all[currency])
	return false


## What node `node` does to the save: multiplies each save number in `mul`, raises each in `add`.
static func apply_effect(node: Dictionary, save: SaveGame) -> void:
	for stat: String in node.get("mul", {}):
		var value: Variant = save.get(stat) * node.mul[stat]
		save.set(stat, roundi(value) if save.get(stat) is int else value)
	for stat: String in node.get("add", {}):
		save.set(stat, save.get(stat) + node.add[stat])
	if node.get("mul", {}).has("dispense_interval"):
		save.chute_rate = 0.0  # A faster chute: its panel's slider jumps to the new top.


## Whether the mouse is on this tree: inside it, shown, and it heard mouse event `frame` (the window's
## latest, Hand.tree_under_mouse): a host that stopped passing it the mouse (the camera gone from the
## map table or the TV) no longer counts, nor does a tree gone dark or on a page put away.
func has_mouse(frame: int) -> bool:
	return _mouse_in and is_visible_in_tree() and _heard >= frame and light > 0.0 \
			and page_on_show(get_viewport() as SubViewport)


## The host of page `page` stops passing it the mouse (the mouse left it, or the camera left): the
## page hears the mouse go, and every tree on it lets go at once (no mouse move needed to bring the
## desk hand back; a SubViewport's own exit doesn't reach its controls).
static func mouse_left(page: SubViewport) -> void:
	page.notification(NOTIFICATION_VP_MOUSE_EXIT)
	for tree: UpgradeTree in page.get_tree().get_nodes_in_group(&"upgrade_trees"):
		if tree._mouse_in and tree.get_viewport() == page:
			tree.notification(NOTIFICATION_MOUSE_EXIT)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_heard = Engine.get_process_frames()
		# What hears the mouse has it. On a page (depot, TV) whose host let go (mouse_left) the page
		# still thinks the mouse is on the tree and sends no second MOUSE_ENTER on the way back.
		_mouse_in = true
	var button := event as InputEventMouseButton
	var save: SaveGame = SaveManager.save
	var lit := light > 0.9
	_touched = _touched or lit
	if button != null and button.pressed and lit and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom_at(button.position, ZOOM_STEP if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP)
		_hover(button.position)
		accept_event()
	elif button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed and lit:
			# A press on a node starts buying it; moved past CLICK_PX it pans instead.
			_panning = true
			_panned = false
			_pan_press = button.position
			_pan_start = _pan
			_hover(button.position)
			# Only a node that can be held reacts (bought or out of reach: no denied blink and sound).
			_holding = _hovered if rules.can_hold(_hovered, save) else ""
			if _holding != "" and rules.can_buy(_holding, save):
				_press.play()
			_hold = 0.0
			_notch = 0
			var before := _states(save) if button.double_click and _hovered != "" else {}
			if button.double_click and _hovered == "":
				_recentre()
			elif button.double_click and buy_free(rules, _hovered, save, OS.is_debug_build()):
				print("debug: bought %s free" % _hovered)
				_holding = ""
				_purchased(_hovered, before, save)
				bought.emit(_hovered, 0)
		elif not button.pressed:
			_panning = false
			_panned = false
			_holding = ""
			_hold = 0.0
			_hover(button.position if lit else OFF)
		accept_event()
	elif event is InputEventMouseMotion:
		var at := (event as InputEventMouseMotion).position
		if _panning and (_panned or at.distance_to(_pan_press) > CLICK_PX):
			_panned = true
			_pan = _clamp_pan(_pan_start + at - _pan_press)
		_hover(at if lit and not _panned else OFF)
		if _holding != "" and _hovered != _holding:
			_holding = ""
			_hold = 0.0
		mouse_default_cursor_shape = CURSOR_DRAG if _panned else CURSOR_POINTING_HAND if rules.can_hold(_hovered, save) \
				else CURSOR_ARROW


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER:
		_mouse_in = true
	elif what == NOTIFICATION_MOUSE_EXIT:
		_mouse_in = false
		_hover(OFF)
		_holding = ""


# --- Layout ---

## The wheel's centre, its scale (px per unit, x and y) and the node radius, panned and zoomed.
## On a wide view it spreads sideways, at most to WIDEN times its height scale.
func _wheel() -> Array:
	var uy := size.y / 2.0 / 1.25
	var unit := Vector2(minf(size.x / 2.0 / 1.05, uy * WIDEN), uy)
	return [size * hub_at + Vector2(0.0, uy * 0.06) + _pan, unit * _zoom, _radius(unit) * _zoom]


func _radius(unit: Vector2) -> float:
	return clampf(unit.y * 0.1, 20.0, 42.0)


## Zooms by `factor` keeping the tree point under `point` where it is.
func _zoom_at(point: Vector2, factor: float) -> void:
	var wheel := _wheel()
	var under: Vector2 = (point - wheel[0]) / wheel[1]
	var base_unit: Vector2 = wheel[1] / _zoom
	var middle: Vector2 = wheel[0] - _pan
	var old := _zoom
	_zoom = clampf(_zoom * factor, zoom_min, ZOOM_MAX)
	var pan := point - under * base_unit * _zoom - middle
	# Zooming into empty space that would push the whole tree out is refused.
	if _keeps_tree(pan):
		_pan = pan
	else:
		_zoom = old


## `pan` if a node (or the hub) stays well inside the view with it, else the closest move along one
## axis that does, else the current pan: the tree can't be lost off the view.
func _clamp_pan(pan: Vector2) -> Vector2:
	for option: Vector2 in [pan, Vector2(pan.x, _pan.y), Vector2(_pan.x, pan.y)]:
		if _keeps_tree(option):
			return option
	return _pan


func _keeps_tree(pan: Vector2) -> bool:
	var wheel := _wheel()
	var centre: Vector2 = wheel[0] - _pan + pan
	var inside := Rect2(Vector2.ZERO, size).grow(-wheel[2] * 1.5)
	if inside.has_point(centre):
		return true
	for node: Dictionary in rules.NODES:
		if inside.has_point(centre + node.at * wheel[1]):
			return true
	return false


## The view that fits nodes `ids` and the hub: [the largest zoom up to `most` (not under zoom_min) at
## which each of them and its title (about six radii wide, two and a half over it, one and a half under)
## sit inside the view, the pan
## that centres them]. `top` and `bottom` px of the view are kept clear (the host's heading over the
## tree, the hint under it).
func fit(ids: Array, most := 1.0, top := 0.0, bottom := 0.0) -> Array:
	var wheel := _wheel()
	var unit: Vector2 = wheel[1] / _zoom
	var r: float = wheel[2] / _zoom
	var box := Rect2()
	for id: String in ids:
		box = box.expand(rules.node_data(id).at)
	# Price tags (show_prices) reach about one and a half radii further right than a title's half.
	var tags := 1.5 if show_prices else 0.0
	var span := box.size * unit + Vector2(6.0 + tags, 4.0) * r
	var room := size - Vector2(0.0, top + bottom)
	var zoom := clampf(minf(minf(room.x / span.x, room.y / span.y), most), zoom_min, most)
	# The titles stand over their nodes (two and a half radii) and the rims under them (one, and half
	# for air): the middle sits half a radius above the box's (and half the tags' reach right of it).
	var middle: Vector2 = wheel[0] - _pan + (box.get_center() * unit + Vector2(tags * 0.5 * r, -0.5 * r)) * zoom
	return [zoom, size / 2.0 + Vector2(0.0, (top - bottom) / 2.0) - middle]


## Eases the view back to the start: pan pan_home, zoom zoom_home.
func _recentre() -> void:
	home(zoom_home, 0.25, pan_home)


## The view's start becomes zoom `zoom` (zoom_home) and pan `pan` (pan_home), and the view goes there
## over `time` s (0: at once).
func home(zoom: float, time: float, pan := Vector2.ZERO) -> void:
	zoom_home = zoom
	pan_home = pan
	if time <= 0.0:
		_pan = pan
		_zoom = zoom
		_drawn_unit = Vector2.ZERO  # A jump, not a motion: drawn sharp at once.
		return
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "_pan", pan, time)
	tween.tween_property(self, "_zoom", zoom, time)


## What is under `point`: a node (_hovered), else a theme heading (_hovered_theme). OFF: nothing.
func _hover(point: Vector2) -> void:
	var before := _hovered
	_hovered = _node_at(point)
	if ticks_on_hover(before, _hovered):
		_hover_tick.play()
	_hovered_theme = _theme_at(point) if _hovered == "" else -1


## Whether moving the hover from node `before` to `now` ticks: only coming onto a new node.
static func ticks_on_hover(before: String, now: String) -> bool:
	return now != "" and now != before


## The index of the THEMES heading showing under `point`, or -1.
func _theme_at(point: Vector2) -> int:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		return -1
	var wheel := _wheel()
	for i in rules.THEMES.size():
		if i < _themes_shown.size() and _themes_shown[i] \
				and theme_plate(rules.THEMES[i], wheel[1], wheel[2], font).grow(4.0).has_point(point - wheel[0]):
			return i
	return -1


func _node_at(point: Vector2) -> String:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		return ""
	var wheel := _wheel()
	var r: float = wheel[2]
	for node: Dictionary in rules.NODES:
		if not _shown.has(node.id):
			continue
		var at: Vector2 = wheel[0] + node.at * wheel[1]
		if _plate(node.id, at, r).grow(4.0).has_point(point) if rules.is_dept(node.id) else point.distance_to(at) < r * 1.2:
			return node.id
	return ""


# --- Drawing ---

## The tree's edges on _layer, around its origin (the hub; the headings, the hub and the nodes are its
## items, _queue_nodes). Drawn at full strength; the light (and the shimmer) dim the layer (modulate). Only
## redrawn when _layer_key changes.
func _draw_layer() -> void:
	var save: SaveGame = SaveManager.save
	var wheel := _wheel()
	var unit: Vector2 = wheel[1]
	var r: float = wheel[2]
	# Whatever asked for this redraw (Godot draws again whenever the tree is shown): this is the scale
	# of the picture now.
	_drawn_unit = unit
	_layer.scale = Vector2.ONE
	var faint := PackedVector2Array()
	var locked := PackedVector2Array()
	for node: Dictionary in rules.NODES:
		if not _shown.has(node.id):
			continue
		var state := _state(node.id, save)
		for segment: Array in _edge_path(node, unit, r):
			if state == 0:
				_dashes(faint, segment[0], segment[1], 7.0)
			elif state == 1:
				_dashes(locked, segment[0], segment[1], 9.0)
			else:
				_layer.draw_line(segment[0], segment[1], Color(ink, 0.6), 3.0, true)
	if not faint.is_empty():
		_layer.draw_multiline(faint, Color(ink, 0.15), 2.0)
	if not locked.is_empty():
		_layer.draw_multiline(locked, Color(ink, 0.35), 3.0)


## The headings and the hub on `canvas` (the first item over the edges, _headings).
func _draw_headings(canvas: CanvasItem) -> void:
	var wheel := _wheel()
	var unit: Vector2 = wheel[1]
	var r: float = wheel[2]
	# Each theme's heading at the start of its branch: a paper pill (info only, never held; hovered, it
	# shows its category's popup) with its family colour as the block on its left and the rim.
	for i in rules.THEMES.size():
		if i >= _themes_shown.size() or not _themes_shown[i]:
			continue
		var box := theme_plate(rules.THEMES[i], unit, r, font)
		var icon := theme_icon(rules.THEMES[i])
		_draw_pill(canvas, box, rules.THEMES[i][0], theme_tint(rules.THEMES[i], pill_accent()), icon, _plate_font(r), BLOCK if icon else BLOCK_SUB)
	# A mixed branch's sub-headings, each in its part's colour, showing with its first node: a narrow
	# colour block and no glyph.
	for sub: Array in subheadings(rules):
		if not _shown.has(sub[1]):
			continue
		_draw_pill(canvas, sub_plate(rules, sub, unit, r, font), sub[0], sub[3], "", _plate_font(r), BLOCK_SUB)
	# The hub: a cabbage cross-section, the one green thing on the tree.
	canvas.draw_circle(Vector2.ZERO, r * 1.1, accent)
	canvas.draw_circle(Vector2.ZERO, r * 1.1, ink, false, 3.0, true)
	for i in 3:
		canvas.draw_arc(Vector2(r * 0.15, 0), r * (0.3 + i * 0.25), PI * 0.6, PI * 1.9, 16, Color(0.9, 1.0, 0.8, 0.8), 2.0, true)


## The headings (when they or the scale changed) and each node whose look changed (node_key at wheel
## scale `unit`) are drawn again on their own items.
func _queue_nodes(save: SaveGame, unit: Vector2) -> void:
	if _items.is_empty():
		_headings = Node2D.new()
		_layer.add_child(_headings)
		_headings.draw.connect(_draw_headings.bind(_headings))
		for node: Dictionary in rules.NODES:
			var item := Node2D.new()
			_layer.add_child(item)
			item.draw.connect(_draw_item.bind(node, item))
			_items[node.id] = item
	var headings: Array = [unit, TranslationServer.get_locale(), _themes_shown,
			subheadings(rules).map(func(sub: Array) -> bool: return _shown.has(sub[1]))]
	if headings != _headings_key:
		_headings_key = headings
		_headings.queue_redraw()
	for node: Dictionary in rules.NODES:
		var key := node_key(node, save, unit)
		if _item_keys.get(node.id) != key:
			_item_keys[node.id] = key
			(_items[node.id] as CanvasItem).queue_redraw()


## What node `node`'s item shows at wheel scale `unit`: it changes exactly when its drawing does.
func node_key(node: Dictionary, save: SaveGame, unit: Vector2) -> Array:
	if not _shown.has(node.id):
		return []
	var key: Array = [unit, TranslationServer.get_locale()]
	if node.get("dept", false):
		return key + [rules.is_open(node.id, save), rules.is_reachable(node.id, save)]
	# Its look as _light_up just worked it out.
	return key + [_lights.has(node.id), _looks.get(node.id, -1), rules.price_of(node.id, save) if show_prices else 0, _names.get(node.id)]


## Gives each upgrade that can be bought next the first of FAR_SPOTS clear of every disc, pill, NEW tag and other
## name, and of the lines if it can (`far_names`, while a title at node radius `r` is under FAR_TITLE).
func _place_names(unit: Vector2, r: float) -> void:
	_names.clear()
	if not far_names or title_font(r) >= FAR_TITLE:
		return
	var next := []
	var lines := []
	var blocked: Array[Rect2] = [Rect2(Vector2.ZERO, Vector2.ZERO).grow(r * 1.1)]
	for i in rules.THEMES.size():
		if _themes_shown[i]:
			blocked.append(theme_plate(rules.THEMES[i], unit, r, font).grow(2.0))
	for id: String in new_tags():
		blocked.append(Rect2(rules.node_data(id).at * unit + Vector2(r * 0.8, r * 0.35), new_tag_size(_tag_font(r))))
	for id: String in _shown:
		var node: Dictionary = rules.node_data(id)
		blocked.append(_keep_out(id, unit, r))
		lines.append_array(_edge_path(node, unit, r))
		if _looks.get(id, -1) in [2, 3]:
			next.append(node)
		elif r >= FAR_RADIUS and not rules.is_dept(id):
			var small := _name_box(node.title, Num.home_size(node.title, title_font(r), font))
			blocked.append(Rect2(node.at * unit + Vector2(-small.x / 2.0, -r - 8.0 - small.y * 0.8), small))
	# A name the ones before it left no room for goes first in the next try; the try naming the most counts.
	for attempt in 3:
		var names := {}
		var taken := blocked.duplicate()
		for node: Dictionary in next:
			for px in FAR_SIZES:
				var spot := _free_spot(node.at * unit, r, _name_box(node.title, px), taken, lines, _keep_out(node.id, unit, r))
				if spot.has_area():
					taken.append(spot.grow(2.0))
					names[node.id] = [Rect2(spot.position - node.at * unit, spot.size), px]
					break
		if names.size() > _names.size():
			_names = names
		if names.size() == next.size():
			break
		var left := next.filter(func(node: Dictionary) -> bool: return not names.has(node.id))
		next = left + next.filter(func(node: Dictionary) -> bool: return names.has(node.id))


## The first of FAR_SPOTS by a disc at `at` (radius `r`) where a name of size `dims` touches nothing `blocked`
## (but `own`, the disc's own room) and runs over the fewest `lines`; no area if none is free.
static func _free_spot(at: Vector2, r: float, dims: Vector2, blocked: Array[Rect2], lines: Array, own: Rect2) -> Rect2:
	var best := Rect2()
	var least := INF
	for spot in FAR_SPOTS:
		var middle := spot * (dims / 2.0 + (Vector2(0.0, r + 5.0) if spot.y != 0.0 else Vector2(r + 7.0, 0.0)))
		var box := Rect2(at + middle - dims / 2.0, dims)
		if blocked.any(func(other: Rect2) -> bool: return other != own and other.intersects(box)):
			continue
		var crossed := lines.filter(func(line: Array) -> bool: return _crosses(line, box)).size()
		if crossed < least:
			least = crossed
			best = box
	return best


## The room other names leave node `id`: wide of it at its sides, where they would read as its own.
func _keep_out(id: String, unit: Vector2, r: float) -> Rect2:
	return _body(id, rules.node_data(id).at * unit, r).grow_individual(FAR_AIR, 2.0, FAR_AIR, 2.0)


## The room title `title` takes at `px`: its baseline lies 0.8 of the way down.
func _name_box(title: String, px: int) -> Vector2:
	return Vector2(font.get_string_size(tr(title), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, px * 1.1)


## Whether `line` ([from, to]) runs through `box`: then it crosses one of its diagonals.
static func _crosses(line: Array, box: Rect2) -> bool:
	return Geometry2D.segment_intersects_segment(line[0], line[1], box.position, box.end) != null \
			or Geometry2D.segment_intersects_segment(line[0], line[1], Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y)) != null


func _draw_item(node: Dictionary, item: CanvasItem) -> void:
	if _shown.has(node.id):
		var wheel := _wheel()
		_draw_node(item, node, node.at * wheel[1], wheel[2], SaveManager.save)


## Node `node`'s edge from its parent (or the hub) as [start, end] segments around the hub, at wheel
## scale `unit` and node radius `r`: drawn solid when open, dashed when locked, faint dashes when out of
## reach (_draw_layer), and run along by a purchase's ink line (_draw_flows).
func _edge_path(node: Dictionary, unit: Vector2, r: float) -> Array:
	var out := []
	# Edge to edge: the line stops at both circles instead of running into them (under a
	# department's opaque plate it simply runs on to its centre).
	var from: Vector2 = Vector2.ZERO if node.parent == "" else rules.node_data(node.parent).at * unit
	var from_r := r * 1.1 if node.parent == "" else _size(node.parent, r)
	# A branch's first node hangs off its heading, and the heading off the parent: the heading is
	# part of the branch (its opaque plate hides where the lines meet under it).
	var branch := theme_of(rules.THEMES, node.id)
	if branch >= 0:
		var spot: Vector2 = rules.THEMES[branch][1] * unit
		_segment(out, from, spot, from_r, 0.0, r)
		from = spot
		from_r = 0.0
	_segment(out, from, node.at * unit, from_r, _size(node.id, r), r)
	return out


## One edge segment rim to rim (`from_r`, `to_r`) added to `into`, none when the circles nearly touch.
static func _segment(into: Array, from: Vector2, to: Vector2, from_r: float, to_r: float, r: float) -> void:
	if from.distance_to(to) <= from_r + to_r + r * 0.5:
		return
	var dir := from.direction_to(to)
	into.append([from + dir * from_r, to - dir * to_r])


## The first `part` (0..1) of `segments` (_edge_path) by length: the segments it covers, the last cut
## short where the ink has got to.
static func path_part(segments: Array, part: float) -> Array:
	var total := 0.0
	for segment: Array in segments:
		total += (segment[0] as Vector2).distance_to(segment[1])
	var left := total * clampf(part, 0.0, 1.0)
	var out := []
	for segment: Array in segments:
		var length := (segment[0] as Vector2).distance_to(segment[1])
		if left <= 0.0:
			break
		out.append([segment[0], (segment[0] as Vector2).move_toward(segment[1], left)])
		left -= length
	return out


## A THEMES entry's family colour (its optional 5th field; null for none), else `fallback` (the tree's accent).
static func theme_tint(heading: Array, fallback: Color) -> Color:
	return heading[4] if heading.size() > 4 and heading[4] != null else fallback


## A THEMES entry's glyph (its optional 6th field, a _draw_icon name), or "" for a heading with none.
static func theme_icon(heading: Array) -> String:
	return heading[5] if heading.size() > 5 else ""


## Tree `tree`'s sub-headings ([title, root, fraction, colour]: Projector.SUBHEADINGS), or none: pills
## naming and colouring the parts of a branch that gives more than one thing.
static func subheadings(tree: Script) -> Array:
	return tree.get_script_constant_map().get("SUBHEADINGS", [])


## A sub-heading's spot (as a node's `at`): `fraction` of the way from its heading to its root.
static func sub_spot(tree: Script, sub: Array) -> Vector2:
	var heading: Array = tree.THEMES[theme_of(tree.THEMES, sub[1])]
	return (heading[1] as Vector2).lerp(tree.node_data(sub[1]).at, sub[2])


## A sub-heading's plate at wheel scale `unit` and node radius `r` (a heading's, on its spot).
static func sub_plate(tree: Script, sub: Array, unit: Vector2, r: float, face: Font = FONT) -> Rect2:
	return theme_plate([sub[0], sub_spot(tree, sub)], unit, r, face, BLOCK_SUB)


## The index of the heading in `themes` whose first nodes include `id`, or -1.
static func theme_of(themes: Array, id: String) -> int:
	for i in themes.size():
		if id in themes[i][2]:
			return i
	return -1


## How far (degrees) the branch bends at `heading` ([title, spot, roots]) of tree `tree`: 0 when it
## sits straight between its first nodes' parent (or the hub) and their middle.
static func heading_bend(tree: Script, heading: Array) -> float:
	var parent: String = tree.node_data(heading[2][0]).parent
	var from: Vector2 = Vector2.ZERO if parent == "" else tree.node_data(parent).at
	var toward := Vector2.ZERO
	for id: String in heading[2]:
		toward += tree.node_data(id).at / heading[2].size()
	return 180.0 - rad_to_deg(absf((from - heading[1]).angle_to(toward - heading[1])))


## Dash segments from `from` to `to` (`dash` long, same gap) added to a multiline batch.
static func _dashes(into: PackedVector2Array, from: Vector2, to: Vector2, dash: float) -> void:
	var length := from.distance_to(to)
	var dir := from.direction_to(to)
	var at := 0.0
	while at < length:
		into.append(from + dir * at)
		into.append(from + dir * minf(at + dash, length))
		at += dash * 2.0


## What moves per frame, on _top: the hint, the hovered node's ring, the hold arc and the popup.
## Steady: the shimmer doesn't reach it.
func _draw_top() -> void:
	var save: SaveGame = SaveManager.save
	var wheel := _wheel()
	var r: float = wheel[2]
	var area := Rect2(Vector2.ZERO, size)
	if draws_hint:
		_top.draw_string(font, area.end - Vector2(area.size.x, 12.0), tr(hint()), HORIZONTAL_ALIGNMENT_RIGHT, area.size.x - 14.0, roundi(15.0 * tag_scale), Color(ink, light * 0.55))
	# A refused hold shakes its ring and the popup sideways a few beats, dying out (shake_offset).
	var shake := Vector2(shake_offset(SHAKE_TIME - _shake), 0.0) if _shake > 0.0 else Vector2.ZERO
	if _holding != "" and _denied > 0.0:
		var at: Vector2 = wheel[0] + rules.node_data(_holding).at * wheel[1] + shake
		_top.draw_arc(at, r + 4.0, 0.0, TAU, 32, Color(refused, light), 4.0, true)
	elif _gauge > 0.0 and _gauge_id != "":
		_draw_gauge(wheel[0] + rules.node_data(_gauge_id).at * wheel[1], r)
	_draw_purchase(wheel, r)
	# NEW: a stamped tag on each node marked NEW, and one on the view's edge for each panned off it
	# (slid along the edge clear of the node bodies and of the markers before it).
	var tag_size := _tag_font(r)
	var box_size := new_tag_size(tag_size)
	var margin := Vector2.ONE * 4.0
	var marks := edge_marks()
	var off_view := marks.map(func(mark: Array) -> String: return mark[0])
	for id in new_tags():
		if off_view.has(id):
			continue
		var at: Vector2 = wheel[0] + rules.node_data(id).at * wheel[1]
		var corner := _plate(id, at, r).end - Vector2(0.0, r * 0.3) if rules.is_dept(id) else at + Vector2(r * 0.8, r * 0.35)
		_draw_new_tag(Rect2(corner.clamp(margin, size - box_size - margin), box_size), tag_size)
	var blocked := []
	for id: String in _shown:
		blocked.append(_body(id, wheel[0] + rules.node_data(id).at * wheel[1], r).grow(3.0))
	var arrow := 11.0 * tag_scale
	for mark: Array in marks:
		var dir: Vector2 = mark[2]
		var at: Vector2 = mark[1]
		var box := Rect2(at - dir * (box_size.length() * 0.5 + arrow * 0.5) - box_size / 2.0, box_size)
		box.position = box.position.clamp(margin, size - box_size - margin)
		var spot := box.merge(Rect2(at - Vector2.ONE * arrow, Vector2.ONE * arrow * 2.0))
		# Along the edge it sits on: up and down a side, across the top or bottom.
		var on_side := absf(at.x - EDGE_INSET) < 1.0 or absf(at.x - (size.x - EDGE_INSET)) < 1.0
		var shift := clear_slide(spot, Vector2(0.0, spot.size.y + 4.0) if on_side else Vector2(spot.size.x + 4.0, 0.0),
				blocked, Rect2(Vector2.ZERO, size).grow(-2.0))
		at += shift
		box.position += shift
		blocked.append(spot.grow(2.0))
		blocked[-1].position += shift
		var side := dir.orthogonal() * arrow * 0.75
		_top.draw_colored_polygon(PackedVector2Array([at + dir * arrow, at - dir * arrow * 0.35 + side, at - dir * arrow * 0.35 - side]),
				Color(ink, light * 0.9))
		_draw_new_tag(box, tag_size)
	# The hover glow eases in and out (on the node the mouse just left too); the popup shows at once.
	if _glow > 0.0 and _glow_id != "" and _shown.has(_glow_id):
		var eased := 1.0 - (1.0 - _glow) * (1.0 - _glow)
		var lit := Color(glow, glow.a * light * eased)
		var glow_at: Vector2 = wheel[0] + rules.node_data(_glow_id).at * wheel[1]
		if rules.is_dept(_glow_id):
			_draw_plate(_top, _plate(_glow_id, glow_at, r), lit, Color.TRANSPARENT, 0.0)
		else:
			_top.draw_circle(glow_at, r, lit)
			# A thin rim lifts off the node, like a key under a fingertip.
			_top.draw_arc(glow_at, r + 2.0 + 2.0 * eased, 0.0, TAU, 40, Color(ink, light * 0.35 * eased), 2.0, true)
	if _hovered != "":
		var at: Vector2 = wheel[0] + rules.node_data(_hovered).at * wheel[1]
		var reach := r
		if rules.is_dept(_hovered):
			reach = _plate(_hovered, at, r).size.x / 2.0
		# popup_scale: drawn bigger about the node, kept inside the view all the same.
		at += shake
		_top.draw_set_transform(at * (1.0 - popup_scale), 0.0, Vector2.ONE * popup_scale)
		_draw_popup(rules.node_data(_hovered), at, reach / popup_scale, save, light,
				Rect2(at + (area.position - at) / popup_scale, area.size / popup_scale))
		_top.draw_set_transform(Vector2.ZERO)
	elif _hovered_theme >= 0:
		var heading: Array = rules.THEMES[_hovered_theme]
		var box := theme_plate(heading, wheel[1], r, font)
		box.position += wheel[0]
		_draw_plate(_top, box, Color(glow, glow.a * light), Color.TRANSPARENT, 0.0)
		_draw_category(heading[0], heading[3], theme_members(rules, _hovered_theme), box.get_center(), box.size.x / 2.0,
				save, light, area)


## What the mouse does here now (untranslated): how to move the view, or how to get it back once moved.
func hint() -> String:
	var at_home := _pan.is_equal_approx(pan_home) and is_equal_approx(_zoom, zoom_home)
	return "DRAG TO MOVE   |   WHEEL TO ZOOM" if at_home else "DOUBLE-CLICK TO RECENTRE"


## A NEW tag's type size for node radius `r`.
func _tag_font(r: float) -> int:
	return int(clampf(r * 0.6, 17.0, 24.0) * tag_scale)


## A NEW tag's box for type size `font_size`: the word and a little air round it.
func new_tag_size(font_size: int) -> Vector2:
	return Vector2(font.get_string_size(tr("NEW"), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + font_size * 0.9, font_size * 1.4)


## A NEW tag in `box`, a rubber stamp: solid ink, a hairline of the contrast colour inside its rim and
## the word knocked out in it (like a bought node's glyph).
func _draw_new_tag(box: Rect2, font_size: int) -> void:
	_top.draw_rect(box, Color(ink, light * 0.92))
	_top.draw_rect(box.grow(-maxf(font_size * 0.12, 2.0)), Color(beam, light * 0.7), false, maxf(font_size * 0.06, 1.0))
	_top.draw_string(font, Vector2(box.position.x, box.get_center().y + font_size * 0.36), tr("NEW"), HORIZONTAL_ALIGNMENT_CENTER,
			box.size.x, font_size, Color(beam, light))


## A hold filling node at `at` (radius `r`): ink soaks up from the bottom of the circle like a stamp
## pad, a ring winds round it with a notch at each quarter, and the whole sits a hair pressed in.
## Let go early, it all drains back (SPRING_BACK).
func _draw_gauge(at: Vector2, r: float) -> void:
	var pressed := r * (1.0 - 0.03 * minf(_gauge * 4.0, 1.0)) - 1.5
	var soak := soak_polygon(at, pressed, _gauge)
	if soak.size() >= 3:
		_top.draw_colored_polygon(soak, Color(ink, light * 0.5))
	_top.draw_arc(at, r + 6.0, -PI / 2.0, -PI / 2.0 + TAU * _gauge, 40, Color(ink, light), 5.0, true)
	for i in range(1, NOTCHES):
		var dir := Vector2.from_angle(-PI / 2.0 + TAU * i / NOTCHES)
		_top.draw_line(at + dir * (r + 2.0), at + dir * (r + 11.0), Color(ink, light * (0.9 if _gauge * NOTCHES >= i else 0.3)), 2.0, true)


## The part of a circle (`at`, `radius`) under its water line at `level` (0 empty .. 1 full), as a
## polygon; empty under a sliver.
static func soak_polygon(at: Vector2, radius: float, level: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if level < 0.02:
		return out
	# The water line sits `level` of the way up; theta is the half-angle of the arc under it, from straight down.
	var theta := acos(clampf(1.0 - 2.0 * level, -1.0, 1.0))
	for i in 25:
		out.append(at + Vector2.from_angle(PI / 2.0 - theta + 2.0 * theta * i / 24.0) * radius)
	return out


## A refused hold's sideways shake `time` s in: SHAKE_PX, two and a half beats, dying out by SHAKE_TIME.
static func shake_offset(time: float) -> float:
	var left := clampf(1.0 - time / SHAKE_TIME, 0.0, 1.0)
	return SHAKE_PX * left * sin(TAU * 2.5 * time / SHAKE_TIME)


## A purchase: the stamp on the bought node (its rim pressed in and settling, one ink ring spreading),
## the ink lines running out to what it opened (a bead at each head), and each upgrade lighting up as
## its line arrives.
func _draw_purchase(wheel: Array, r: float) -> void:
	var unit: Vector2 = wheel[1]
	if _stamp_t >= 0.0 and _shown.has(_stamp_id):
		var at: Vector2 = wheel[0] + rules.node_data(_stamp_id).at * unit
		var settle := minf(_stamp_t / STAMP_TIME, 1.0)
		var rim: float = Tween.interpolate_value(r * 0.94, r * 0.06, settle, 1.0, Tween.TRANS_BACK, Tween.EASE_OUT)
		_top.draw_arc(at, rim, 0.0, TAU, 40, Color(ink, light * (1.0 - settle * 0.6)), 5.0, true)
		var spread := _stamp_t / STAMP_RING
		var ease_out := 1.0 - pow(1.0 - spread, 3.0)
		_top.draw_arc(at, r * (1.05 + 0.4 * ease_out), 0.0, TAU, 40, Color(ink, light * 0.6 * (1.0 - spread)), 3.0, true)
	if not _flows.is_empty():
		var t := _flow_t / FLOW_TIME
		var part := 1.0 - pow(1.0 - t, 3.0)
		for id: String in _flows:
			var run := path_part(_edge_path(rules.node_data(id), unit, r), part)
			for segment: Array in run:
				_top.draw_line(wheel[0] + segment[0], wheel[0] + segment[1], Color(ink, light * 0.85), 3.5, true)
			if not run.is_empty():
				_top.draw_circle(wheel[0] + run[-1][1], 4.5, Color(ink, light))
	# Becoming buyable: the old look fades under the new one (both drawn here until it settles).
	var save: SaveGame = SaveManager.save
	for id: String in _lights:
		if not _shown.has(id):
			continue
		var node := rules.node_data(id) as Dictionary
		var at: Vector2 = wheel[0] + node.at * unit
		var seconds: float = _lights[id][1]
		var unlocked: bool = _lights[id][2]
		var time := UNLOCK_TIME if unlocked else AFFORD_TIME
		var blend := light_blend(seconds, time)
		var t := minf(seconds / time, 1.0)
		if unlocked:
			# One soft swell of the glow that settles, and the ring drawing itself round from the top.
			_top.draw_circle(at, r, Color(glow, glow.a * light * 1.4 * sin(PI * t)))
			var sweep := light_blend(seconds, UNLOCK_SWEEP)
			_top.draw_arc(at, r + 4.0, -PI / 2.0, -PI / 2.0 + TAU * sweep, 40, Color(ink, light * 0.8 * (1.0 - t)), 3.0, true)
		elif _lights[id][3]:
			_top.draw_arc(at, r * (1.0 + 0.15 * blend), 0.0, TAU, 40, Color(ink, light * 0.3 * (1.0 - t)), 2.0, true)
		_draw_upgrade(_top, node, at, r, save, _lights[id][0], light * (1.0 - blend))
		_draw_upgrade(_top, node, at, r, save, _look(node, save), light * blend)


## Where an edge stops short of node `id`: its circle's rim, or (under a department's plate) nowhere.
func _size(id: String, r: float) -> float:
	return 0.0 if rules.is_dept(id) else r


func _draw_node(canvas: CanvasItem, node: Dictionary, at: Vector2, r: float, save: SaveGame) -> void:
	if node.get("dept", false):
		_draw_dept(canvas, node, at, r, save)
		return
	if not _lights.has(node.id):  # Easing into a new look: drawn on Top until it settles.
		_draw_upgrade(canvas, node, at, r, save, _look(node, save), 1.0)


## Upgrade `node` on `canvas` at `at` (radius `r`) in look `look` (_look), at `fade` of its strength.
func _draw_upgrade(canvas: CanvasItem, node: Dictionary, at: Vector2, r: float, save: SaveGame, look: int, fade: float) -> void:
	var is_bought := look == 4
	var reachable := look > 0
	var locked := look == 1
	var alpha: float = [0.16, 0.3, 0.35, 1.0, 1.0][look]
	var line := Color(ink, alpha * fade)
	if is_nuclear(rules, node.id):
		_draw_halo(canvas, at, r, fade * (1.0 if reachable else 0.5))
	if is_bought:
		canvas.draw_circle(at, r, line)
	if locked or not reachable:
		# A broken rim: on the plan, not yet approved (a padlock when research holds it).
		var rim := PackedVector2Array()
		for i in 12:
			for j in 3:
				rim.append(at + Vector2.from_angle(TAU * (i + 0.2 * j) / 12.0) * r)
				rim.append(at + Vector2.from_angle(TAU * (i + 0.2 * (j + 1)) / 12.0) * r)
		canvas.draw_multiline(rim, line, 3.0)
	else:
		canvas.draw_circle(at, r, line, false, 3.0, true)
	_draw_icon("padlock" if locked else node.icon, at, r * 0.55, Color(beam, alpha * fade) if is_bought else line, canvas)
	# Bought shows as the filled disc (the popup says APPROVED): a word under it would run into
	# the next node's title in the vertical chains.
	if _names.has(node.id) and (look == 2 or look == 3):
		var box: Rect2 = _names[node.id][0]
		canvas.draw_rect(Rect2(at + box.position, box.size).grow(2.0), Color(ground, fade))  # A line under it breaks for it.
		canvas.draw_string(font, at + box.position + Vector2(0.0, box.size.y * 0.8), tr(node.title), HORIZONTAL_ALIGNMENT_LEFT, -1,
				_names[node.id][1], Color(ink, maxf(alpha, FAR_ALPHA) * fade))
	elif not far_names or r >= FAR_RADIUS:
		var font_size := Num.home_size(node.title, title_font(r), font)
		canvas.draw_string(font, at + Vector2(-200.0, -r - 8.0), tr(node.title), HORIZONTAL_ALIGNMENT_CENTER, 400.0, font_size, line)
	# The price on its right at the node's middle, in the node's ink: greyed with it while it can't be
	# paid or waits, but never past reading (TAG_ALPHA).
	if show_prices and not is_bought:
		var tag_size := int(clampf(r * 0.55, 9.0, 30.0))
		var tag_at := at + Vector2(r + 6.0, tag_size * 0.36)
		for part: Array in node_tag(node, rules.price_of(node.id, save)):
			tag_at.x += _draw_cost(tag_at, part, Color(ink, maxf(alpha, TAG_ALPHA) * fade), tag_size, canvas)


## The faint green halo of a nuclear node (is_nuclear) at `at`, radius `r`, at `strength` of nuclear_glow.
func _draw_halo(canvas: CanvasItem, at: Vector2, r: float, strength: float) -> void:
	var width := r * NUCLEAR_RING
	for i in NUCLEAR_RINGS:
		var fall := 1.0 - float(i) / NUCLEAR_RINGS
		canvas.draw_arc(at, r + width * (i + 0.5), 0.0, TAU, 40, Color(nuclear_glow, nuclear_glow.a * strength * fall * fall), width, true)


## Whether node `id` of `tree` came with a nuclear card: the first node of its run (itself or the
## nearest ancestor naming `needs`) needs one of NUCLEAR_CARDS. A step added at the end of such a run
## is nuclear too; a run of its own needs the card on its first node.
static func is_nuclear(tree: Variant, id: String) -> bool:
	var node: Dictionary = tree.node_data(id)
	while not node.is_empty() and not node.has("needs") and node.parent != "":
		node = tree.node_data(node.parent)
	return node.get("needs", []).any(func(card: String) -> bool: return NUCLEAR_CARDS.has(card))


## A department: info only, so a pill like a category's with its glyph and name, never
## a circle (circles are bought). Closed (its cards or research missing) it is faded, a padlock for research.
func _draw_dept(canvas: CanvasItem, node: Dictionary, at: Vector2, r: float, save: SaveGame) -> void:
	var open: bool = rules.is_open(node.id, save)
	var locked: bool = rules.is_reachable(node.id, save) and not open
	var alpha := 1.0 if open else 0.45 if locked else 0.3
	# A category pill in its family colour (`tint`, else the muted accent), rimmed like every other pill.
	_draw_pill(canvas, _plate(node.id, at, r), node.title, node.get("tint", pill_accent()), "padlock" if locked else node.icon,
			_plate_font(r), BLOCK, alpha)


## A node title's type size for node radius `r` (before Num.home_size shrinks a long translation).
static func title_font(r: float) -> int:
	return int(clampf(r * 0.6, 9.0, 34.0))


## A department plate's type size for node radius `r`: down to a node title's smallest when zoomed far
## out, so the pills shrink with the wheel instead of piling over it.
static func _plate_font(r: float) -> int:
	return int(clampf(r * 0.7, 9.0, 32.0))


## A pill's family colour where its tree has none (the dark screens): the hub's green, muted to about
## a third of its saturation, so the hub stays the one bright green thing.
func pill_accent() -> Color:
	return Color.from_hsv(accent.h, accent.s * 0.35, accent.v * 0.75)


func _plate(id: String, at: Vector2, r: float) -> Rect2:
	return plate(rules.node_data(id).get("title", ""), at, r, font)


## A department's plate around `at`, sized to its translated `title` after its colour block (BLOCK).
static func plate(title: String, at: Vector2, r: float, face: Font = FONT) -> Rect2:
	var height := _plate_font(r) * 2.0
	var font_size := Num.home_size(title, _plate_font(r), face)
	var dims := Vector2(face.get_string_size(TranslationServer.translate(title), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + height * (BLOCK + PILL_AIR + PILL_END), height)
	return Rect2(at - dims / 2.0, dims)


## A theme's heading plate (`heading`: [title, spot, roots]) at wheel scale `unit` (px per unit) and
## node radius `r`, sized to its translated title after its colour block (`block` heights wide: BLOCK
## round its glyph; a sub-heading's, or a heading's with no glyph, BLOCK_SUB).
static func theme_plate(heading: Array, unit: Vector2, r: float, face: Font = FONT, block := BLOCK) -> Rect2:
	var height := _plate_font(r) * 2.0
	var font_size := Num.home_size(heading[0], _plate_font(r), face)
	var pad := height * (minf(block, BLOCK if theme_icon(heading) else BLOCK_SUB) + PILL_AIR + PILL_END)
	var dims := Vector2(face.get_string_size(TranslationServer.translate(heading[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + pad, height)
	return Rect2(heading[1] * unit - dims / 2.0, dims)


## A node's popup while desk card `card` (a form) locks it: ["LOCKED", the form's title, the
## sentence to fill with it]. The sentence tells the player to approve it while it is in the tray
## (save.offered, what the desk really holds), else that it has not reached the desk yet (the tree
## names undealt cards, as it always has).
static func form_lock(card: String, save: SaveGame) -> Array:
	var on_desk := save.tray_unlocked and save.offered.has(card)
	return ["LOCKED", UpgradeDesk.card_data(card).get("title", card), FORM_ON_DESK if on_desk else FORM_NOT_YET]


const FORM_ON_DESK := "Approve the form %s on your desk."
const FORM_NOT_YET := "Needs the form %s, which has not reached your desk yet."

## A category's popup (a THEMES heading or a department), under its description: the heading over
## the node it points at, or one line when nothing is left to point at (next_pick).
const PICK_HEADING := {buy = "CHEAPEST AFFORDABLE:", short = "CHEAPEST, NOT AFFORDABLE YET:", locked = "CHEAPEST, STILL LOCKED:"}
const PICK_DONE := "Every upgrade here is approved. Nothing further to requisition."
const PICK_LATER := "Nothing else here is on file yet."


## The nodes of THEMES heading `index` of tree `tree`: its first nodes and everything under them,
## up to where another heading's branch starts (the tree's own grouping), in NODES order.
static func theme_members(tree: Script, index: int) -> Array[String]:
	var stop := {}
	for i in tree.THEMES.size():
		if i != index:
			for id: String in tree.THEMES[i][2]:
				stop[id] = true
	return _under(tree, tree.THEMES[index][2], stop)


## The nodes under department `id`, every heading's branch included, in NODES order.
static func dept_members(tree: Script, id: String) -> Array[String]:
	return _under(tree, [id], {}).filter(func(member: String) -> bool: return member != id)


static func _under(tree: Script, roots: Array, stop: Dictionary) -> Array[String]:
	var inside := {}
	for id: String in roots:
		inside[id] = true
	var out: Array[String] = []
	for node: Dictionary in tree.NODES:  # Parents come before their children in NODES.
		if not inside.has(node.id) and inside.has(node.parent) and not stop.has(node.id):
			inside[node.id] = true
		if inside.has(node.id):
			out.append(node.id)
	return out


## What a category of `ids` (tree `tree`) points the player at in `save`, among its nodes showing and
## not bought: {id, state "buy"} the cheapest it can buy now (reachable, not locked, paid for); else
## {id, "short"} the cheapest open one it can't pay yet; else {id, "locked"} the cheapest of the rest
## (its popup line is requirement: a form to approve, a parent first). Nothing showing left:
## {state "done"} when every node is bought, else {state "later"} (the rest hidden behind cards).
static func next_pick(tree: Script, ids: Array, save: SaveGame) -> Dictionary:
	var left := ids.filter(func(id: String) -> bool: return not tree.is_dept(id) and not tree.is_bought(id, save))
	if left.is_empty():
		return {state = "done"}
	var shown := left.filter(func(id: String) -> bool: return tree.is_shown(id, save))
	if shown.is_empty():
		return {state = "later"}
	var open := shown.filter(func(id: String) -> bool: return tree.is_reachable(id, save) and tree.locked_by(id, save) == "")
	var paid := open.filter(func(id: String) -> bool:
		return can_pay(tree.node_data(id), tree.price_of(id, save), save))
	for pool: Array in [[paid, "buy"], [open, "short"], [shown, "locked"]]:
		if not pool[0].is_empty():
			var best: String = pool[0][0]
			for id: String in pool[0]:
				if tree.price_of(id, save) < tree.price_of(best, save):
					best = id
			return {id = best, state = pool[1]}
	return {state = "later"}


## The size a popup prints its title `shown` (translated) at in `face`: TITLE_SIZE, or smaller until it fits
## POPUP_TEXT on one line, never under TITLE_LEAST.
static func title_size(shown: String, face: Font = FONT) -> int:
	return Num.fit_size(face, shown, POPUP_TEXT, TITLE_SIZE, TITLE_LEAST)


## A popup body `text` (already translated) word-wrapped to POPUP_TEXT at POPUP_BODY: its own line
## breaks kept, a word too long for a line left on one of its own.
static func popup_lines(text: String, face: Font = FONT) -> PackedStringArray:
	# The text server breaks where the language allows: between words, or inside a run too wide for a line (CJK has no spaces).
	var out := PackedStringArray()
	for paragraph in text.split("\n"):
		var lines := TextParagraph.new()
		lines.add_string(paragraph, face, POPUP_BODY)
		lines.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		# A hair short of POPUP_TEXT: a line drawn on its own is shaped again and can come out a pixel
		# wider than it measured inside its paragraph (seen in Japanese and Italian).
		lines.width = POPUP_TEXT - WRAP_SLACK
		for i in maxi(lines.get_line_count(), 1):
			var at := lines.get_line_range(i)
			out.append(paragraph.substr(at.x, at.y - at.x).strip_edges())
	return out


## How many of popup_lines(`text`) are its flavour line (wrapped): 0 when it has no line break.
static func flavour_lines(text: String, face: Font = FONT) -> int:
	var flavour := PaperNote.flavour_split(text)[0]
	return 0 if flavour == "" else popup_lines(flavour, face).size()


## A category pill `box` titled `title` (type `type_base` before a long title shrinks): paper, rimmed in `colour`, a block of
## `colour` `block` heights wide on its left with glyph `icon` (if any) centred in it, the title in ink after it.
## `fade` < 1 sinks it toward the ground (opaque, so edges under it stay hidden); `rim` px of rim,
## `darken` of it darker than the block.
func _draw_pill(canvas: CanvasItem, box: Rect2, title: String, colour: Color, icon: String, type_base: int, block: float,
		fade := 1.0, rim := 2.0, darken := 0.0) -> void:
	var h := box.size.y
	var tint := ground.lerp(colour, fade)
	var line := Color(ink, fade)
	_draw_plate(canvas, box, ground.lerp(paper, fade), tint.darkened(darken), rim)
	var left := Rect2(box.position, Vector2(h * block, h))
	_draw_plate(canvas, left, tint, tint, rim)
	if not icon.is_empty():
		_draw_icon(icon, left.get_center(), h * 0.3, line, canvas)
	var type_size := Num.home_size(title, type_base, font)
	canvas.draw_string(font, Vector2(left.end.x + h * PILL_AIR, box.get_center().y + type_size * 0.36), tr(title),
			HORIZONTAL_ALIGNMENT_LEFT, -1, type_size, line)


## A square-cornered box on `canvas` (user 2026-12-22, every tree): `fill` inside, a `border` rim `width` wide.
static func _draw_plate(canvas: CanvasItem, box: Rect2, fill: Color, border: Color, width: float) -> void:
	# One stylebox, re-set per plate: draw() records its polygons at once, so reuse is safe.
	if _plate_style == null:
		_plate_style = StyleBoxFlat.new()
	var style := _plate_style
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(int(width))
	style.draw(canvas.get_canvas_item(), box)


## Simple line glyphs, centred on `at`, about `s` from the centre to the edge.
func _draw_icon(icon: String, at: Vector2, s: float, color: Color, canvas: CanvasItem = null) -> void:
	var c: CanvasItem = canvas if canvas else _layer
	match icon:
		"megaphone":
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-s * 0.6, -s * 0.3), at + Vector2(s * 0.7, -s * 0.8),
					at + Vector2(s * 0.7, s * 0.8), at + Vector2(-s * 0.6, s * 0.3)]), color)
			c.draw_rect(Rect2(at + Vector2(-s, -s * 0.3), Vector2(s * 0.4, s * 0.6)), color)
		"crate":
			var box := Rect2(at - Vector2(s, s) * 0.8, Vector2(s, s) * 1.6)
			c.draw_rect(box, color, false, 2.5)
			c.draw_line(box.position, box.end, color, 2.0)
			c.draw_line(Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y), color, 2.0)
		"clock":
			c.draw_arc(at, s * 0.85, 0.0, TAU, 24, color, 2.5, true)
			c.draw_line(at, at + Vector2(0, -s * 0.6), color, 2.5)
			c.draw_line(at, at + Vector2(s * 0.45, 0), color, 2.5)
		"lens":
			c.draw_arc(at + Vector2(-s * 0.2, -s * 0.2), s * 0.55, 0.0, TAU, 20, color, 2.5, true)
			c.draw_line(at + Vector2(s * 0.2, s * 0.2), at + Vector2(s * 0.85, s * 0.85), color, 4.0)
		"hand":
			# A mitten-like office hand: palm, four fingers, a thumb.
			c.draw_rect(Rect2(at + Vector2(-s * 0.5, -s * 0.15), Vector2(s, s * 0.85)), color)
			for i in 4:
				var tall := s * (0.55 if i in [0, 3] else 0.7)
				c.draw_rect(Rect2(at + Vector2(-s * 0.5 + i * s * 0.26, -s * 0.15 - tall), Vector2(s * 0.2, tall)), color)
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-s * 0.5, s * 0.05), at + Vector2(-s * 0.95, -s * 0.3),
					at + Vector2(-s * 0.8, -s * 0.45), at + Vector2(-s * 0.5, -s * 0.2)]), color)
		"belt":
			# A conveyor side on: a long belt over three rollers, a box riding on it.
			c.draw_line(at + Vector2(-s, s * 0.05), at + Vector2(s, s * 0.05), color, 2.5)
			c.draw_line(at + Vector2(-s, s * 0.65), at + Vector2(s, s * 0.65), color, 2.5)
			for x: float in [-0.7, 0.0, 0.7]:
				c.draw_circle(at + Vector2(s * x, s * 0.35), s * 0.16, color)
			c.draw_rect(Rect2(at + Vector2(-s * 0.4, -s * 0.75), Vector2(s * 0.8, s * 0.65)), color, false, 2.5)
		"padlock":
			c.draw_arc(at + Vector2(0, -s * 0.15), s * 0.42, PI, TAU, 12, color, 3.0, true)
			for x: float in [-0.42, 0.42]:
				c.draw_line(at + Vector2(s * x, -s * 0.15), at + Vector2(s * x, s * 0.1), color, 3.0)
			c.draw_rect(Rect2(at + Vector2(-s * 0.7, s * 0.05), Vector2(s * 1.4, s * 0.85)), color)
			c.draw_circle(at + Vector2(0, s * 0.4), s * 0.13, Color(ground, color.a))
		"pilcrow":
			c.draw_string(font, at + Vector2(-s, s * 0.6), "¶+", HORIZONTAL_ALIGNMENT_CENTER, s * 2.0, int(s * 1.5), color)
		"desk":
			# An office desk side on: the top, a pedestal of two drawers, a leg.
			c.draw_rect(Rect2(at + Vector2(-s, -s * 0.55), Vector2(s * 2.0, s * 0.3)), color)
			c.draw_rect(Rect2(at + Vector2(-s * 0.85, -s * 0.25), Vector2(s * 0.75, s * 1.1)), color, false, 2.5)
			c.draw_line(at + Vector2(-s * 0.85, s * 0.3), at + Vector2(-s * 0.1, s * 0.3), color, 2.0)
			c.draw_line(at + Vector2(s * 0.8, -s * 0.25), at + Vector2(s * 0.8, s * 0.85), color, 3.0)
		"puck":
			# The coin unit: a disc with its lamp, and a coin beside it.
			c.draw_arc(at + Vector2(-s * 0.15, 0), s * 0.7, 0.0, TAU, 20, color, 2.5, true)
			c.draw_circle(at + Vector2(-s * 0.15, -s * 0.4), s * 0.14, color)
			c.draw_circle(at + Vector2(s * 0.75, s * 0.55), s * 0.22, color)
		"chair":
			# An office swivel chair side on: back, seat, one post, a base on casters.
			c.draw_colored_polygon(_glyph(at, s, [-0.6, -0.95, -0.25, -0.95, -0.2, 0.0, -0.55, 0.0]), color)
			c.draw_rect(Rect2(at + Vector2(-s * 0.6, -s * 0.05), Vector2(s * 1.25, s * 0.28)), color)
			c.draw_line(at + Vector2(0, s * 0.2), at + Vector2(0, s * 0.65), color, 3.0)
			c.draw_line(at + Vector2(-s * 0.6, s * 0.7), at + Vector2(s * 0.6, s * 0.7), color, 2.5)
			for x: float in [-0.6, 0.6]:
				c.draw_circle(at + Vector2(s * x, s * 0.85), s * 0.13, color)
		"tractor":
			# Side on: a cab over a body, a big rear wheel and a small front one.
			c.draw_rect(Rect2(at + Vector2(-s * 0.55, -s * 0.85), Vector2(s * 0.5, s * 0.55)), color, false, 2.5)
			c.draw_rect(Rect2(at + Vector2(-s * 0.7, -s * 0.3), Vector2(s * 1.5, s * 0.4)), color)
			c.draw_arc(at + Vector2(-s * 0.35, s * 0.4), s * 0.42, 0.0, TAU, 18, color, 2.5, true)
			c.draw_circle(at + Vector2(s * 0.55, s * 0.5), s * 0.25, color)
		"sprout":
			# A stem with two leaves out of a line of soil.
			c.draw_line(at + Vector2(-s * 0.8, s * 0.7), at + Vector2(s * 0.8, s * 0.7), color, 2.5)
			c.draw_line(at + Vector2(0, s * 0.7), at + Vector2(0, -s * 0.2), color, 2.5)
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s * 0.1), at + Vector2(-s * 0.75, -s * 0.55),
					at + Vector2(-s * 0.3, -s * 0.05)]), color)
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s * 0.2), at + Vector2(s * 0.7, -s * 0.85),
					at + Vector2(s * 0.35, -s * 0.15)]), color)
		"cart":
			# A trolley: handle, basket, two wheels.
			c.draw_polyline(_glyph(at, s, [-1.0, -0.7, -0.7, -0.7, -0.45, 0.3, 0.75, 0.3, 0.9, -0.4, -0.6, -0.4]), color, 2.5, true)
			for x: float in [-0.3, 0.55]:
				c.draw_circle(at + Vector2(s * x, s * 0.7), s * 0.2, color)
		"ingot":
			# Three gold bars, two under one.
			for bar: Array in [[-0.95, 0.75, -0.05, 0.1], [0.05, 0.75, 0.95, 0.1], [-0.45, -0.05, 0.45, -0.7]]:
				c.draw_colored_polygon(_glyph(at, s, [bar[0], bar[1], bar[2], bar[1], bar[2] - 0.15, bar[3], bar[0] + 0.15, bar[3]]), color)
		"coin":
			c.draw_arc(at, s * 0.85, 0.0, TAU, 24, color, 2.5, true)
			c.draw_string(font, at + Vector2(-s, s * 0.45), "$", HORIZONTAL_ALIGNMENT_CENTER, s * 2.0, int(s * 1.3), color)
		"carton":
			# A taped carton: a lid seam and the tape over it.
			c.draw_rect(Rect2(at + Vector2(-s * 0.85, -s * 0.7), Vector2(s * 1.7, s * 1.4)), color, false, 2.5)
			c.draw_line(at + Vector2(-s * 0.85, -s * 0.25), at + Vector2(s * 0.85, -s * 0.25), color, 2.0)
			c.draw_rect(Rect2(at + Vector2(-s * 0.18, -s * 0.7), Vector2(s * 0.36, s * 0.75)), color)
		"safe":
			# A safe door: its dial and the handle.
			c.draw_rect(Rect2(at - Vector2(s, s) * 0.85, Vector2(s, s) * 1.7), color, false, 2.5)
			c.draw_arc(at + Vector2(-s * 0.12, 0), s * 0.55, 0.0, TAU, 18, color, 3.0, true)
			c.draw_circle(at + Vector2(-s * 0.12, 0), s * 0.16, color)
			c.draw_line(at + Vector2(s * 0.62, -s * 0.45), at + Vector2(s * 0.62, s * 0.45), color, 3.5)
		"shears":
			# Shears: two blades crossed at a pivot over two finger rings.
			# Strokes thin with the glyph so the rings stay open on a small pill.
			var w := clampf(s * 0.22, 1.5, 3.0)
			for side: float in [-1.0, 1.0]:
				c.draw_line(at + Vector2(side * s * 0.4, s * 0.38), at + Vector2(-side * s * 0.45, -s * 0.95), color, w)
				c.draw_arc(at + Vector2(side * s * 0.52, s * 0.66), s * 0.3, 0.0, TAU, 12, color, w * 0.8, true)
		"cabinet":
			# A filing cabinet: three drawers, a pull on each.
			c.draw_rect(Rect2(at + Vector2(-s * 0.7, -s * 0.9), Vector2(s * 1.4, s * 1.8)), color, false, 2.5)
			for y: float in [-0.3, 0.3]:
				c.draw_line(at + Vector2(-s * 0.7, s * y), at + Vector2(s * 0.7, s * y), color, 2.0)
			for y: float in [-0.6, 0.0, 0.6]:
				c.draw_line(at + Vector2(-s * 0.25, s * y), at + Vector2(s * 0.25, s * y), color, 2.5)
		"tie":
			c.draw_colored_polygon(_glyph(at, s, [-0.3, -0.95, 0.3, -0.95, 0.15, -0.55, -0.15, -0.55]), color)
			c.draw_colored_polygon(_glyph(at, s, [-0.15, -0.45, 0.15, -0.45, 0.42, 0.6, 0.0, 0.95, -0.42, 0.6]), color)
		"briefcase":
			c.draw_rect(Rect2(at + Vector2(-s * 0.3, -s * 0.75), Vector2(s * 0.6, s * 0.4)), color, false, 2.5)
			c.draw_rect(Rect2(at + Vector2(-s * 0.95, -s * 0.4), Vector2(s * 1.9, s * 1.2)), color)
		"person":
			# Head and shoulders, as on a staff pass.
			c.draw_circle(at + Vector2(0, -s * 0.5), s * 0.35, color)
			c.draw_colored_polygon(_glyph(at, s, [-0.75, 0.9, -0.65, 0.2, -0.3, 0.0, 0.3, 0.0, 0.65, 0.2, 0.75, 0.9]), color)
		"people":
			for x: float in [-0.5, 0.5]:
				_draw_icon("person", at + Vector2(s * x, s * 0.2), s * 0.7, color, c)
		"flask":
			c.draw_polyline(_glyph(at, s, [-0.2, -0.9, -0.2, -0.3, -0.75, 0.8, 0.75, 0.8, 0.2, -0.3, 0.2, -0.9]), color, 2.5, true)
			c.draw_line(at + Vector2(-s * 0.4, -s * 0.9), at + Vector2(s * 0.4, -s * 0.9), color, 2.5)
			c.draw_colored_polygon(_glyph(at, s, [-0.55, 0.35, 0.55, 0.35, 0.75, 0.8, -0.75, 0.8]), color)
		"press":
			# Compressed: a big arrow down from above and up from below onto one flat slab.
			c.draw_rect(Rect2(at + Vector2(-s * 0.95, -s * 0.15), Vector2(s * 1.9, s * 0.3)), color)
			for side: float in [-1.0, 1.0]:
				c.draw_line(at + Vector2(0, side * s), at + Vector2(0, side * s * 0.7), color, 3.5)
				c.draw_colored_polygon(_glyph(at, s, [0.0, side * 0.24, -0.6, side * 0.75, 0.6, side * 0.75]), color)
		"trefoil":
			# The radiation mark: three solid blades round a dot.
			c.draw_circle(at, s * 0.16, color)
			for k in 3:
				var blade := PackedVector2Array()
				var mid := -PI / 2.0 + k * TAU / 3.0
				for step in 7:
					blade.append(at + Vector2.from_angle(mid - PI / 6.0 + step * PI / 18.0) * s * 0.95)
				for step in 7:
					blade.append(at + Vector2.from_angle(mid + PI / 6.0 - step * PI / 18.0) * s * 0.3)
				c.draw_colored_polygon(blade, color)
		"bulb":
			# A bulb: solid glass, its neck, a screw cap of two bands.
			c.draw_circle(at + Vector2(0, -s * 0.3), s * 0.62, color)
			c.draw_rect(Rect2(at + Vector2(-s * 0.26, s * 0.1), Vector2(s * 0.52, s * 0.25)), color)
			for band in 2:
				c.draw_rect(Rect2(at + Vector2(-s * 0.3, s * (0.36 + band * 0.27)), Vector2(s * 0.6, s * 0.18)), color)
		"snowflake":
			for k in 6:
				var arm := Vector2.UP.rotated(k * TAU / 6.0)
				c.draw_line(at, at + arm * s * 0.95, color, 2.5)
				for tick: float in [-0.7, 0.7]:
					c.draw_line(at + arm * s * 0.55, at + (arm * 0.55 + arm.rotated(tick) * 0.3) * s, color, 2.0)
		"chart":
			c.draw_polyline(_glyph(at, s, [-0.9, -0.95, -0.9, 0.85, 0.95, 0.85]), color, 2.5)
			for bar in 3:
				var tall := 0.45 + bar * 0.4
				c.draw_rect(Rect2(at + Vector2(s * (-0.6 + bar * 0.5), s * (0.7 - tall)), Vector2(s * 0.3, s * tall)), color)
		"office":
			# A block of the Head Office: windows in a grid.
			c.draw_rect(Rect2(at + Vector2(-s * 0.65, -s * 0.95), Vector2(s * 1.3, s * 1.9)), color, false, 2.5)
			for row in 3:
				for col in 2:
					c.draw_rect(Rect2(at + Vector2(s * (-0.4 + col * 0.5), s * (-0.7 + row * 0.5)), Vector2(s * 0.3, s * 0.3)), color)
		"tag":
			# A price tag on its string: a punched label, cut to a point.
			c.draw_polyline(_glyph(at, s, [-0.95, -0.5, 0.3, -0.5, 0.95, 0.0, 0.3, 0.5, -0.95, 0.5, -0.95, -0.5]), color, 2.5, true)
			c.draw_circle(at + Vector2(s * 0.35, 0), s * 0.15, color)
			c.draw_line(at + Vector2(-s * 0.7, 0), at + Vector2(-s * 0.05, 0), color, 2.0)
		"lab_hand":
			# A lab hand: the hand, and the test tube it is handing over.
			_draw_icon("hand", at + Vector2(-s * 0.3, s * 0.1), s * 0.8, color, c)
			for x: float in [0.55, 0.95]:
				c.draw_line(at + Vector2(s * x, -s * 0.85), at + Vector2(s * x, s * 0.55), color, 2.0)
			c.draw_line(at + Vector2(s * 0.45, -s * 0.85), at + Vector2(s * 1.05, -s * 0.85), color, 2.0)
			c.draw_rect(Rect2(at + Vector2(s * 0.55, s * 0.05), Vector2(s * 0.4, s * 0.5)), color)
			c.draw_circle(at + Vector2(s * 0.75, s * 0.55), s * 0.2, color)
		"fleet":
			# A fleet: three arrowheads flying in echelon, up and to the right.
			for k in 3:
				var spot := Vector2(-0.5 + k * 0.5, 0.45 - k * 0.45)
				c.draw_colored_polygon(_glyph(at + spot * s, s, [0.45, -0.45, 0.3, 0.52, 0.0, 0.0, -0.52, -0.3]), color)
		"stamp":
			# A rubber stamp: the knob, its neck, the block, and the line it leaves.
			c.draw_circle(at + Vector2(0, -s * 0.68), s * 0.28, color)
			c.draw_rect(Rect2(at + Vector2(-s * 0.14, -s * 0.5), Vector2(s * 0.28, s * 0.45)), color)
			c.draw_rect(Rect2(at + Vector2(-s * 0.75, -s * 0.1), Vector2(s * 1.5, s * 0.5)), color)
			c.draw_line(at + Vector2(-s * 0.9, s * 0.8), at + Vector2(s * 0.9, s * 0.8), color, 2.5)
		"charge":
			# A demolition charge: three round-topped sticks side by side, a fuse curling off the middle one.
			for x: float in [-0.6, 0.0, 0.6]:
				c.draw_rect(Rect2(at + Vector2(s * (x - 0.22), -s * 0.15), Vector2(s * 0.44, s * 1.05)), color)
				c.draw_circle(at + Vector2(s * x, -s * 0.15), s * 0.22, color)
			c.draw_polyline(_glyph(at, s, [0.0, -0.4, 0.15, -0.8, 0.5, -0.95, 0.7, -0.7]), color, 2.0)
		"sack":
			# A seed sack, tied at the neck.
			c.draw_colored_polygon(_glyph(at, s, [-0.65, 0.9, 0.65, 0.9, 0.8, 0.2, 0.35, -0.45, -0.35, -0.45, -0.8, 0.2]), color)
			c.draw_colored_polygon(_glyph(at, s, [-0.25, -0.6, -0.5, -0.95, 0.5, -0.95, 0.25, -0.6]), color)
		"mini":
			# A mini cabbage: a small head stood beside a full one on the same line.
			c.draw_circle(at + Vector2(-s * 0.35, s * 0.05), s * 0.62, color)
			c.draw_circle(at + Vector2(s * 0.62, s * 0.37), s * 0.3, color)
			c.draw_line(at + Vector2(-s, s * 0.8), at + Vector2(s, s * 0.8), color, 2.5)
		"cog":
			# A machine's gear: eight teeth round a ring.
			for k in 8:
				var dir := Vector2.UP.rotated(k * TAU / 8.0)
				c.draw_line(at + dir * s * 0.5, at + dir * s * 0.95, color, s * 0.38)
			c.draw_arc(at, s * 0.44, 0.0, TAU, 20, color, s * 0.36, true)
		"microscope":
			# A lab microscope side on: the tube aslant, its arm, the stage and the foot.
			c.draw_line(at + Vector2(-s * 0.5, -s * 0.95), at + Vector2(-s * 0.05, s * 0.05), color, s * 0.38)
			c.draw_polyline(_glyph(at, s, [-0.15, -0.45, 0.45, -0.2, 0.45, 0.75]), color, 3.0)
			c.draw_line(at + Vector2(-s * 0.55, s * 0.3), at + Vector2(s * 0.45, s * 0.3), color, 2.5)
			c.draw_rect(Rect2(at + Vector2(-s * 0.8, s * 0.72), Vector2(s * 1.6, s * 0.25)), color)
		"catapult":
			# A siege catapult side on: wheeled base, an A-frame, the arm up with a cabbage in its cup.
			c.draw_line(at + Vector2(-s * 0.9, s * 0.55), at + Vector2(s * 0.9, s * 0.55), color, 3.0)
			for x: float in [-0.55, 0.55]:
				c.draw_circle(at + Vector2(s * x, s * 0.75), s * 0.2, color)
			c.draw_polyline(_glyph(at, s, [-0.5, 0.55, -0.05, -0.05, 0.4, 0.55]), color, 2.5)
			c.draw_line(at + Vector2(-s * 0.75, s * 0.35), at + Vector2(s * 0.55, -s * 0.55), color, 3.0)
			c.draw_circle(at + Vector2(s * 0.68, -s * 0.72), s * 0.26, color)
		"express":
			# Express post: an envelope with speed lines trailing it.
			c.draw_rect(Rect2(at + Vector2(-s * 0.45, -s * 0.55), Vector2(s * 1.4, s * 1.1)), color, false, 2.5)
			c.draw_polyline(_glyph(at, s, [-0.45, -0.55, 0.25, 0.05, 0.95, -0.55]), color, 2.5)
			for y: float in [-0.3, 0.0, 0.3]:
				c.draw_line(at + Vector2(-s, s * y), at + Vector2(-s * (0.65 if y == 0.0 else 0.75), s * y), color, 2.5)
		"armchair":
			# An executive armchair, front on: a tall back, two rolled arms, the seat cushion, short legs.
			c.draw_rect(Rect2(at + Vector2(-s * 0.5, -s * 0.9), Vector2(s * 1.0, s * 0.95)), color)
			for x: float in [-0.8, 0.8]:
				c.draw_rect(Rect2(at + Vector2(s * (x - 0.17), -s * 0.2), Vector2(s * 0.34, s * 0.9)), color)
				c.draw_circle(at + Vector2(s * x, -s * 0.2), s * 0.2, color)
				c.draw_line(at + Vector2(s * x, s * 0.7), at + Vector2(s * x, s * 0.95), color, 2.5)
			c.draw_rect(Rect2(at + Vector2(-s * 0.6, s * 0.2), Vector2(s * 1.2, s * 0.5)), color)


## Flat x, y pairs (in units of `s`) as points round `at`, for a glyph's outline.
static func _glyph(at: Vector2, s: float, xy: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		out.append(at + Vector2(xy[i], xy[i + 1]) * s)
	return out


func _draw_popup(node: Dictionary, at: Vector2, r: float, save: SaveGame, lit: float, area: Rect2) -> void:
	var needs: Array = rules.requirement(node.id, save)
	if node.get("dept", false) and needs.is_empty():
		_draw_category(node.title, node.body, dept_members(rules, node.id), at, r, save, lit, area)
		return
	var width := POPUP_WIDTH
	var lines := popup_lines(tr(node.body), font)
	# A form lock (form_lock) says what to do in a wrapped sentence under its heading.
	var form := popup_lines(tr(needs[2]) % tr(needs[1]), font) if needs.size() > 2 else PackedStringArray()
	# A survey step's count (SurveyGate) on a line of its own under the body, ticked once met.
	var gate := gate_line(node, save)
	var height := 100.0 + lines.size() * POPUP_STEP + (32.0 if not needs.is_empty() else 0.0) \
			+ maxf(0.0, form.size() - 1) * POPUP_STEP + (GATE_STEP if not gate.is_empty() else 0.0)
	var pos := at + Vector2(r + 14.0, -height / 2.0)
	if pos.x + width > area.end.x:
		pos.x = at.x - r - 14.0 - width
	pos.x = clampf(pos.x, area.position.x + 6.0, area.end.x - width - 6.0)
	pos.y = clampf(pos.y, area.position.y + 6.0, area.end.y - height - 6.0)
	var box := Rect2(pos, Vector2(width, height))
	_top.draw_rect(box, Color(ink, lit * 0.92))
	var text := Color(beam, lit)
	_top.draw_string(font, pos + Vector2(16, 38), tr(node.title), HORIZONTAL_ALIGNMENT_LEFT, width - 32.0, title_size(tr(node.title), font), text)
	# The flavour line (the body's first, PaperNote.flavour_split) in italics and dimmer, the
	# description upright at full beam, so the rules read first.
	var flavour := flavour_lines(tr(node.body), font)
	for i in lines.size():
		_top.draw_string(PaperNote.italic(font) if i < flavour else font, pos + Vector2(16, 70 + i * POPUP_STEP), lines[i], HORIZONTAL_ALIGNMENT_LEFT, POPUP_TEXT, POPUP_BODY, Color(text, lit * (FLAVOUR_ALPHA if i < flavour else BODY_ALPHA)))
	if not gate.is_empty():
		_draw_gate(pos + Vector2(16, 70 + (lines.size() - 1) * POPUP_STEP + 41.0), gate, lit)
	if not needs.is_empty():
		# What it waits for, on one line, its name under it.
		var red := Color(warn, lit)
		var below := maxf(0.0, form.size() - 1) * POPUP_STEP
		_top.draw_string(font, pos + Vector2(16, height - 48 - below), tr(needs[0]), HORIZONTAL_ALIGNMENT_LEFT, width - 32.0, 21, red)
		if form.is_empty():
			_top.draw_string(font, pos + Vector2(16, height - 16), tr(needs[1]), HORIZONTAL_ALIGNMENT_LEFT, width - 32.0, 24, red)
		for i in form.size():
			_top.draw_string(font, pos + Vector2(16, height - 16 - below + i * POPUP_STEP), form[i], HORIZONTAL_ALIGNMENT_LEFT, POPUP_TEXT, POPUP_BODY, red)
		return
	var is_bought: bool = rules.is_bought(node.id, save)
	var price: int = rules.price_of(node.id, save)
	# Refused: the price flashes a brighter red ink, fading with the shake. Each currency short is
	# red on its own, so a two-currency bill says which it lacks.
	var flash := warn.lightened(0.45 * _shake / SHAKE_TIME)
	var parts := [["", tr("APPROVED")]] if is_bought else cost_parts(node, price)
	var x := 16.0
	for part: Array in parts:
		var short: bool = not is_bought and part[0] != "" and save.get(part[0]) < bill(node, price)[part[0]]
		x += _draw_cost(pos + Vector2(x, height - 16), part, Color(flash, lit) if short else text)


## Node `node`'s count line while it is not bought (SurveyGate.line through LateGame: {text, icon, met}); {} for a
## node without one (every tree but the survey's) or once bought.
func gate_line(node: Dictionary, save: SaveGame) -> Dictionary:
	return {} if rules.is_bought(node.id, save) else LateGame.gate_line(node, save)


## A count line from `at` (its baseline): the box (ticked once met) and the icon of what it counts,
## GATE_ICON px each, then its text; at full beam once met, in the warning ink until then.
func _draw_gate(at: Vector2, gate: Dictionary, lit: float) -> void:
	var color := Color(beam, lit) if gate.met else Color(warn, lit)
	var top := at.y - POPUP_BODY * 0.37 - GATE_ICON * 0.5
	_top.draw_texture_rect(LateGame.gate_box(gate.met), Rect2(Vector2(at.x, top), Vector2.ONE * GATE_ICON), false, color)
	_top.draw_texture_rect(gate.icon, Rect2(Vector2(at.x + GATE_ICON + 6.0, top), Vector2.ONE * GATE_ICON), false, color)
	_top.draw_string(font, at + Vector2(GATE_TEXT, 0.0), gate.text, HORIZONTAL_ALIGNMENT_LEFT, POPUP_TEXT - GATE_TEXT, POPUP_BODY, color)


## One piece [currency, text] of a popup's cost line at `at` (its baseline): the ¶ figure in price_font
## (the Findings counter's face), cabbages behind their icon (as on a desk card), the rest in `font`.
## Its width.
func _draw_cost(at: Vector2, part: Array, color: Color, type_size := 24, canvas: CanvasItem = null) -> float:
	if canvas == null:
		canvas = _top
	var cost: String = part[1]
	var icon := UpgradeCard.icon_of(part[0]) if part[0] == "stock" else null
	if icon != null:
		var side := type_size * UpgradeCard.icon_em("stock")
		canvas.draw_texture_rect(icon, Rect2(at + Vector2(0, -type_size * 0.37 - side * 0.5), Vector2.ONE * side), false, color)
		var gap := side * (1.0 + UpgradeCard.ICON_GAP)
		canvas.draw_string(font, at + Vector2(gap, 0), cost, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size, color)
		return gap + font.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size).x
	if price_font != null and part[0] == "findings":
		var big := roundi(type_size * 26.0 / 24.0)
		canvas.draw_string(price_font, at, cost, HORIZONTAL_ALIGNMENT_LEFT, -1, big, color)
		return price_font.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	canvas.draw_string(font, at, cost, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size, color)
	return font.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size).x


## The lines under a category's description for next_pick `pick`, each [text, size, warn?, cost?]:
## its heading, the node's name, then its cost or what locks it; or one dry line.
func _pick_rows(pick: Dictionary, save: SaveGame) -> Array:
	if not pick.has("id"):
		var dry := []
		for line in popup_lines(tr(PICK_DONE if pick.state == "done" else PICK_LATER), font):
			dry.append([line, POPUP_BODY, false, false])
		return dry
	var node: Dictionary = rules.node_data(pick.id)
	var rows := [[tr(PICK_HEADING[pick.state]), 21, false, false], [tr(node.title), mini(24, title_size(tr(node.title), font)), false, false]]
	var gate := gate_line(node, save)
	if not gate.is_empty():  # Its count: a row of its own (a fifth item), drawn by _draw_gate.
		rows.append([gate.text, POPUP_BODY, not gate.met, false, gate])
	if pick.state != "locked":
		rows.append([cost_parts(node, rules.price_of(pick.id, save)), 24, pick.state == "short", true])
		return rows
	var needs: Array = rules.requirement(pick.id, save)
	if needs.is_empty():
		return rows
	var why: String = tr(needs[2]) % tr(needs[1]) if needs.size() > 2 else tr(needs[0]) + " " + tr(needs[1])
	for line in popup_lines(why, font):
		rows.append([line, POPUP_BODY, true, false])
	return rows


## A category's popup (a THEMES heading or an open department) beside `at`: its name, its
## description (`body`, a flavour line first), and the node next_pick points at among `ids`.
func _draw_category(title: String, body: String, ids: Array, at: Vector2, r: float, save: SaveGame, lit: float,
		area: Rect2) -> void:
	var lines := popup_lines(tr(body), font)
	var rows := _pick_rows(next_pick(rules, ids, save), save)
	# Like a node's popup: the first row sits where its cost would, each further row one step lower.
	var height := 100.0 + lines.size() * POPUP_STEP
	for row: Array in rows.slice(0, -1):
		height += POPUP_STEP if row[1] == POPUP_BODY else 32.0
	var pos := at + Vector2(r + 14.0, -height / 2.0)
	if pos.x + POPUP_WIDTH > area.end.x:
		pos.x = at.x - r - 14.0 - POPUP_WIDTH
	pos.x = clampf(pos.x, area.position.x + 6.0, area.end.x - POPUP_WIDTH - 6.0)
	pos.y = clampf(pos.y, area.position.y + 6.0, area.end.y - height - 6.0)
	_top.draw_rect(Rect2(pos, Vector2(POPUP_WIDTH, height)), Color(ink, lit * 0.92))
	var text := Color(beam, lit)
	_top.draw_string(font, pos + Vector2(16, 38), tr(title), HORIZONTAL_ALIGNMENT_LEFT, POPUP_TEXT, title_size(tr(title), font), text)
	var flavour := flavour_lines(tr(body), font)
	for i in lines.size():
		_top.draw_string(PaperNote.italic(font) if i < flavour else font, pos + Vector2(16, 70 + i * POPUP_STEP), lines[i],
				HORIZONTAL_ALIGNMENT_LEFT, POPUP_TEXT, POPUP_BODY, Color(text, lit * (FLAVOUR_ALPHA if i < flavour else BODY_ALPHA)))
	var y := 70.0 + (lines.size() - 1) * POPUP_STEP + 41.0
	for row: Array in rows:
		var color := Color(warn, lit) if row[2] else text
		if row.size() > 4:
			_draw_gate(pos + Vector2(16, y), row[4], lit)
		elif row[3]:
			var x := 16.0
			for part: Array in row[0]:
				x += _draw_cost(pos + Vector2(x, y), part, color)
		else:
			_top.draw_string(font, pos + Vector2(16, y), row[0], HORIZONTAL_ALIGNMENT_LEFT, POPUP_TEXT, row[1], color)
		y += POPUP_STEP if row[1] == POPUP_BODY else 32.0
