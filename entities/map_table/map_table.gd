class_name MapTable
extends Node3D
## Chapter 3's map table, on the desk's right wing (out of the desk view): one paper map sheet
## (MapSheet) lies open under four drafting weights (props/: the weights, the holder, the button).
## THE SHEETS ARE NESTED: WORLD > a COUNTRY > the WAR on one of its farms.
## - Every country has its own sheet (FarmRegister, entities/map_table/countries/<id>.tscn). The home
##   country's is the first and at the start the only one. A country's sheet is loaded when it is
##   opened and freed when it is left (one alive at a time: each is a 3200 x 1800 texture and page).
## - The world sheet (`Sheets/World`, WorldRegister) comes with its desk card (WORLD_CARD): a click
##   on a country there rolls that country's sheet out.
## - The war sheet (`Sheets/War`, WarSheet: the fight) rolls out when a declaration of war is stamped on a
##   farm of the open country sheet, and rolls away when the war is won or left.
## A sheet asks for another one with MapSheet.sheet_wanted; show_sheet(id) does the same from code.
## THE HOLDER across the top (`Holder`, props/chart_holder: one saddle) carries the rolled-up PARENT
## of the open sheet (parent_id), labelled by the tag on its roll: WORLD while a country lies open
## (once the world card is stamped), the country while a war sheet does. A click on that roll goes
## back up one level: the open sheet rolls up and leaves, the parent unrolls. At the top level (the
## home country before the world card, the world sheet after it) the holder is empty. Whenever the
## holder lacks the open sheet's parent (the world card just stamped, back from a war), its roll
## drops into the saddle the next time the camera is at the map (ARRIVE_*, the `Arrive` cue as it
## lands); a loaded save has it there already. The sheet that lay open last lies open again when
## the camera comes back, and after a reload (save.map_sheet; a war is not kept: its country).
## Left of the sheet, below the buttons, lies the tally (props/map_tally: `Tally`): the
## company's coins, cabbages, Findings and farms in four windows. It is a desk card's doing
## (TALLY_CARD): not on the table until that is stamped, then it drops into its place the next time
## the camera is at the map (as a sheet's roll does, with the `TallyArrive` cue); a loaded save has it.
## The buttons stand top to bottom in FarmTv.VIEW_ORDER, as on every view switcher: TO DESK, TO FARM, TO SPACE
## (with the tally all three are modules of its console deck, TO DESK the top one under its end block).
## TO SPACE (`SpaceButton`, the same button, below TO FARM) is there once the telescope is (Telescope.bought: its card, nothing to buy). A click on it
## (to_space) goes to the telescope's view in the farm TV's dip to dark, the camera home at the desk
## behind it (Telescope.look, as a click on the telescope; its TO DESK leaves to the desk).
## Below TO DESK stands TO FARM (`FarmButton`, the same button), once the shortcut card is stamped
## (SHORTCUT_CARD). Once the tally has landed the buttons sit on its console instead (`Tally/Console`,
## on_console: the loose plinths blink off at its thud); there TO FARM's and TO SPACE's sockets are
## blanked off (no cap, a bare plate) until their cards. The click plates are the buttons' own (`Plate`), of whichever set stands.
## to_farm(): to_farm() hands the camera to the farm TV (`farm_tv`, FarmTv.go_to_tv) in a dip
## to dark (FarmTv.dip: no flight across the room); arrive() is the way back (the TV's TO MAP half).
## go_to_map() glides the camera over the sheet like the farm TV's pan (FarmTv.view_at) and
## back_to_desk() (the TO DESK button, Esc) glides it home (FarmTv.away: the one "camera is off the desk"
## flag both share). THE DESK HAND is the cursor here too: the table picks for itself (pick: nothing here
## has a body) and lends the Hand what the mouse is on (Hand.lend, touch_for): a button (TO DESK, TO FARM,
## TO SPACE, RESURVEY, each with its own Interactable and the desk buttons' feel) gets the pointing tap
## and is pressed in, a handle (the roll in the holder, the depot's shutter) the reaching hand
## (`Touch/Reach`), the letter's crate and offer the reaching hand too (`Touch/Carry`: a bundle carried is
## held closed over the near rim of its cabbage, the bundle in front of the fingers, hold_point), a box on a deed or letter and a
## spot on the map (a farm site, a country, the camp) the tap (`Touch/Press`: the fingertip on it, the
## glove trailing below, so small sites and their tags stay in view), the clock's face the open hand
## (`Touch/Look`), bare paper the idle pointing hand. Only while a sheet's own glove stands in for
## it (the war sheet's: Hand.stand_in) is the hand hidden (`Cursor`). A click on a
## spot of the open sheet, or on nothing at all, is the sheet's business (a country sheet's farm
## sites and their deeds, the world sheet's countries, the war sheet's field). The corner has
## its own cold work light (`Lights`), faded in with the pan so the desk view keeps its look.
## Right of the sheet stands the PERSONNEL DEPOT (`Depot`, entities/war/depot) once the war card is
## stamped: it drops in the first time the camera is at the map after that (Depot.drop), lifts and
## rattles its shutter when the mouse is on it, and a click on it (open_depot) swaps the open sheet
## for the depot sheet (`Sheets/Depot`, DepotSheet), the sheet it replaced rolled up in the holder
## (the way back). Figures in training train every frame,
## wherever the camera is (WarRules.tick_training in _process).
## Sounds (cues in the scene): ViewIn as the light comes up, ViewOut as it starts to dim on the way
## home, Swap for a whole swap (one file, its hits on the steps below), Hover on anything the mouse
## takes hold of; the TO DESK button and the farm sites sound for themselves.
## Everything is hidden and does nothing until chapter 3 opens (GameEvents.chapter_3). Sits at the
## world origin; the layout is in map_table.tscn.
##
## The swap, in seconds from the request (assets/audio/effects/map_swap.wav puts a hit on each
## step: change both together):
## WEIGHTS_OFF_AT the weights hop off the corners, the things on the sheet tuck away and the free
## edge curls up (a roll in the holder that is not the new sheet leaves now); ROLL_UP_AT the sheet
## rolls itself up towards the holder; FETCH_AT the new roll leaves the holder (or comes in from
## above); STOW_AT the old roll hops into the holder (or leaves); LAND_AT the new roll lands with a little
## bounce; UNROLL_AT it unrolls across the desk, its edge still curled; WEIGHTS_ON_AT the weights
## drop onto its corners and pin the edge; USABLE_AT it lies open and takes the mouse; POP_AT
## what stands on it pops up in a wave.

const Events := preload("res://globalScripts/game_events.gd")
const Tally := preload("res://entities/map_table/props/map_tally.gd")
const World := preload("res://entities/map_table/world_register.gd")
const War := preload("res://entities/map_table/war_sheet.gd")
const Clock := preload("res://entities/map_table/props/unrest_clock.gd")

const PAN_TIME := 1.1
## The work light is fully up from this much of the pan on (and starts to dim there on the way home).
const LIGHT_FULL := 0.6

## Stretches the whole sheet swap (every step below): 1 is the fast 2026-11-17 cut (usable after
## 0.35 s), larger is calmer.
const SWAP_PACE := 1.4
const WEIGHTS_OFF_AT := 0.0
const WEIGHT_HOP_TIME := 0.1 * SWAP_PACE
const WEIGHT_STAGGER := 0.015 * SWAP_PACE
const TUCK_TIME := 0.05 * SWAP_PACE
const TUCK_STAGGER := 0.004 * SWAP_PACE
const CURL_TIME := 0.07 * SWAP_PACE
const ROLL_UP_AT := 0.05 * SWAP_PACE
const ROLL_UP_TIME := 0.13 * SWAP_PACE
const FETCH_AT := 0.1 * SWAP_PACE
const STOW_AT := 0.15 * SWAP_PACE
const FLIGHT_TIME := 0.1 * SWAP_PACE
const LAND_AT := FETCH_AT + FLIGHT_TIME
const SWAP_BOUNCE_TIME := 0.07 * SWAP_PACE
const UNROLL_AT := LAND_AT + 0.01 * SWAP_PACE
const UNROLL_TIME := 0.14 * SWAP_PACE
## From here the new sheet lies open and takes the mouse (`swapping` ends); the weights' squash, the
## sheet's settle and the things' pop play on while it is already in use.
const USABLE_AT := UNROLL_AT + UNROLL_TIME
const WEIGHTS_ON_AT := USABLE_AT - 0.04 * SWAP_PACE
const WEIGHT_DROP_TIME := 0.07 * SWAP_PACE
const WEIGHT_DROP_STAGGER := 0.012 * SWAP_PACE
const SWAP_SETTLE_TIME := 0.18 * SWAP_PACE
const POP_AT := WEIGHTS_ON_AT + 0.04 * SWAP_PACE
const POP_TIME := 0.12 * SWAP_PACE
const POP_STAGGER := 0.01 * SWAP_PACE
## The things' wave never spreads over more than this (s), however many stand on the sheet.
const POP_SPREAD := 0.12 * SWAP_PACE
## The bounce and the settle of a roll arriving in the holder, and of the tally landing.
const BOUNCE_TIME := 0.14
const SETTLE_TIME := 0.3

## A weight hops this high (m) and lands this far beyond the sheet's end (m, along the sheet's width).
const WEIGHT_HOP := 0.22
const WEIGHT_ASIDE := 0.15
const WEIGHT_SQUASH := Vector3(1.18, 0.68, 1.18)
## How a roll's flight bulges (m): the old one up and over, the new one out towards the viewer.
const STOW_ARC := Vector3(0.0, 0.3, 0.0)
const FETCH_ARC := Vector3(-0.3, 0.12, 0.0)
const BOUNCE := 0.04
## Hovered, the roll in the holder lifts this far off its saddle (m, s).
const HOVER_LIFT := 0.07
const HOVER_TIME := 0.12
## Half sizes (m) of the click targets, on their frames (FarmTv.rect_uv): the roll in the holder
## (along it, across it) and a button (TO DESK, TO FARM, TO SPACE, RESURVEY): its cap and engraved plate
## (the plinth's raised face, 0.271 x 0.094) and a few mm round them, not the whole plinth under them.
const ROLL_HALF := Vector2(1.6, 0.066)
const BACK_HALF := Vector2(0.138, 0.05)
const BACK := &"back"
## What the mouse is on when it is on TO FARM (its plate the size of BACK's), and the card that brings it.
const FARM := &"farm"
const SHORTCUT_CARD := "farm_shortcut"
## What the mouse is on when it is on TO SPACE (its plate the size of BACK's).
const SPACE := &"space"
## What the mouse is on when it is on the roll in the holder (pick).
const HOLDER := &"holder"
## What the mouse is on when it is on the unrest clock's RESURVEY button (`UnrestClock`, BanditCamp).
const RESURVEY := &"resurvey"
## What the mouse is on when it is on the unrest clock's face (its hint slip: Clock.hint_for).
const CLOCK := &"clock"
## The world sheet's and the war sheet's ids (MapSheet.id); a country's sheet has its country's id.
const WORLD := &"world"
const WAR := &"war"
## The depot sheet's id, and what the mouse is on when it is on the depot.
const DEPOT := &"depot"
## The desk card (UpgradeDesk.CARDS) that brings the world sheet.
const WORLD_CARD := "world_map"
## A country's sheet: loaded when it is opened.
const HandScript := preload("res://globalScripts/hand.gd")
const COUNTRY_SCENE := "res://entities/map_table/countries/%s.tscn"
## A roll's arrival in the holder: it comes down from this far off the saddle (m: up, and from the
## wall's side; where a sheet that is not in the holder comes from and goes to in a swap as well),
## waits ARRIVE_AFTER s once the camera is there, falls for ARRIVE_TIME s and bounces ARRIVE_BOUNCE m.
const ARRIVE_FROM := Vector3(0.25, 0.9, 0.0)
const ARRIVE_AFTER := 0.35
const ARRIVE_TIME := 0.38
const ARRIVE_BOUNCE := 0.05
## The desk card (UpgradeDesk.CARDS) that puts the tally on the table, and how far over its place it
## drops from (m).
const TALLY_CARD := "map_readout"
const TALLY_FROM := 0.5
## The hint slip for a spot of the open sheet is this wide (px), wrapping. It lies right beside the
## hovered spot's token and tags (MapSheet.spot_box, beside), clear of them, HINT_GAP px off; a sheet
## without spot boxes puts it on its MapSheet.hint_pixel. It stays HINT_MARGIN px inside the window.
const SPOT_HINT_WIDTH := 400.0
const HINT_GAP := 14.0
const HINT_MARGIN := 8.0

## ARCHIVED: EARTH (research/chapter4-survey.md §6, set dressing): once the first memo of the
## finale is stamped (ARCHIVE_CARD) the sheet lying open rolls itself up, the weights hop aside,
## and the world sheet ends up rolled in the holder with its tag reading ARCHIVE_TAG. From then on
## nothing on the table takes the mouse but TO DESK, TO FARM and, while the bandit camps run, the
## world's roll (only the world sheet is archived: _archive). save.map_sheet is left alone (the
## ending's map step still finds the world sheet, now as the roll in the holder).
const ARCHIVE_CARD := "memo_1"
const ARCHIVE_TAG := "ARCHIVED: EARTH"
## The archive roll is slower than a swap: the paper rolls up over ARCHIVE_ROLL_TIME, then hops
## over ARCHIVE_FLY_TIME (a sheet that is not the world's flies off, the world's into the holder).
const ARCHIVE_ROLL_TIME := 1.2
const ARCHIVE_FLY_TIME := 0.5

## The sheet lying open (or on its way out during a swap), and whether a swap is running.
var shown := &""
var swapping := false

## The world sheet is archived (ARCHIVE_CARD): rolled in the holder, the table bare; its roll-up, if it ran here.
var _archived := false
var _archive_tween: Tween
## The sheet rolled up in the holder (null: none), and the arrival running, if any.
var _held: MapSheet
var _arrive_tween: Tween
## The sheet asked for during a swap (the last request wins), and the farm with it: swapped in right after.
var _queued := &""
var _queued_farm := &""
var _queued_chosen := {}
## The sheet the depot sheet was opened from: its parent, the way back.
var _depot_from := &""
## The farm just won in a war: its moment plays on its country's sheet once that lies open again.
var _won := &""
## What the mouse is on at the map: BACK, HOLDER, a spot on the open sheet, or nothing.
var _hovered := &""
## Whether the tally stands on the table (its card stamped, and landed or on its way down).
var _tally_here := false
## Where the mouse is at the map (px): the hint slip hangs below it.
var _mouse_at := Vector2.ZERO
## The spot the hint slip waits on and how long it still waits (as the desk's tooltips: at once the
## first time a spot is hovered, then after Hand.TOOLTIP_DELAY; hint_wait).
var _hint_for := ""
var _hint_wait := 0.0
## 0 on the desk, 1 at the map.
var _view := 0.0
var _at_map := false
var _pan_tween: Tween
var _swap_tween: Tween
var _hover_tween: Tween
var _camera: Camera3D
## The camera glides in on what the open sheet wants read (MapSheet.focus: a paper, the negotiation
## letter) and back when it is gone: `_zoom` 0 is the map view, 1 the camera at `_close` (the map
## view's turn, slerped, so it never rolls; moved so the paper fills FOCUS_FILL of the screen,
## centred). `_focus_at` is the middle of the paper it was worked out for.
var _zoom := 0.0
var _close := Transform3D()
var _focus_at := Vector3.INF
var _zoom_tween: Tween
var _desk_view: Transform3D
var _lamp_energy: Array[float] = []
## Each weight's place on its corner (its transform in the scene).
var _weight_rest: Array[Vector3] = []

@onready var _map_view: Marker3D = $View
@onready var _lay: Marker3D = $Lay
@onready var _slot: Marker3D = $Holder/Slot
@onready var _world: MapSheet = $Sheets/World
@onready var _war: War = $Sheets/War
@onready var _depot_sheet: DepotSheet = $Sheets/Depot
@onready var _depot: Depot = $Depot
## The bandit camps' countdown (props/unrest_clock), on the world sheet over its survey pole once their card is stamped.
@onready var _clock: Clock = $Sheets/World/UnrestClock
## TO DESK, TO FARM and TO SPACE: standing loose, and on the tally's console.
@onready var _loose: Array[Node3D] = [$DeskButton, $FarmButton, $SpaceButton]
@onready var _docked: Array[Node3D] = [$Tally/Console/DeskButton, $Tally/Console/FarmButton, $Tally/Console/SpaceButton]
@onready var _stencil_ink: Color = ($DeskButton/Stencil as Label3D).modulate
## Whether the buttons sit on the tally's console (it has landed) rather than stand loose.
var _on_console := false

## The farm TV that TO FARM hands the camera to (MainStoryWorld); without one TO FARM does nothing.
@export var farm_tv: FarmTv
## The telescope TO SPACE opens (MainStoryWorld); without one TO SPACE does nothing.
@export var telescope: Telescope
@onready var _lamps: Array[Light3D] = [$Lights/Key, $Lights/Fill]
@onready var _cursor: Control = $Cursor
@onready var _hint: Label = $HintLayer/Hint
@onready var _tally: Tally = $Tally
@onready var _swap_sound: SoundCue = $Swap
@onready var _arrive_sound: SoundCue = $Arrive
@onready var _tally_arrive_sound: SoundCue = $TallyArrive
@onready var _view_in_sound: SoundCue = $ViewIn
@onready var _view_out_sound: SoundCue = $ViewOut
@onready var _hover_sound: SoundCue = $Hover
## The desk hand at the map (Hand.lend): what stands in for a handle, a spot to look at and a box to tap
## (touch_for), and what it is on and where (the last mouse move).
@onready var _reach: Interactable = $Touch/Reach
@onready var _look: Interactable = $Touch/Look
@onready var _press: Interactable = $Touch/Press
@onready var _carry: Interactable = $Touch/Carry
var _touch: Interactable
var _touch_at := Vector3.ZERO
## The glove is this big where the camera is this far above the paper as at the map's own view, and
## smaller as the camera glides in on a paper (the negotiation letter), never below HAND_SMALLEST.
const HAND_SMALLEST := 0.45
## How far short of a carried bundle's cabbage the knuckles sit, in its widths from its centre.
const HOLD_BACK := 0.55


func _ready() -> void:
	_camera = get_viewport().get_camera_3d()
	if _camera != null:
		_desk_view = _camera.transform
	for light in _lamps:
		_lamp_energy.append(light.light_energy)
	for weight: Node3D in $Weights.get_children():
		_weight_rest.append(weight.position)
	for sheet in sheets():  # The world and the war sheet: rolled up and put away until asked for.
		sheet.sheet_wanted.connect(_on_wants)
		sheet.hide()
	shown = start_sheet(SaveManager.save)  # The sheet that lay open last lies open again.
	var open := _sheet_for(shown)
	open.global_transform = _lay.global_transform
	open.open = 1.0
	open.show()
	for i in open.thing_count():
		open.raise_thing(1.0, i)
	if parent_id(shown) != &"":  # Its parent is in the holder already, without the moment.
		_held = _sheet_for(parent_id(shown))
		_held.global_transform = _stowed()
		_held.show()
	_tally_here = tally_unlocked(SaveManager.save)
	_tally.visible = _tally_here
	_on_console = _tally_here
	_depot.visible = Depot.standing(SaveManager.save)  # Landed before: there already, without the moment.
	visible = unlocked(SaveManager.save)
	_show_buttons()
	_set_view(0.0)
	if archived(SaveManager.save) and visible:
		_archive(true)  # Archived before: rolled in the holder already, without the moment.


## Whether the world sheet is archived for `save` (ARCHIVED: EARTH): the finale's first memo is stamped.
static func archived(save: SaveGame) -> bool:
	return save.stamped.has(ARCHIVE_CARD)


func is_archived() -> bool:
	return _archived


## Archived with the world sheet rolled in the holder and nothing lying open: the bare table.
func _bare() -> bool:
	return _archived and _held == _world and shown == WORLD


## The archived world sheet's roll leaves the holder and unrolls across the table (the camps on it).
func _unroll_world() -> void:
	_hover(&"")
	_held = null
	swapping = true
	_world.open = 0.0
	_world.lift = 0.0
	_swap_sound.cue(_lay.global_position)
	var lay := _lay.global_transform
	if _swap_tween != null and _swap_tween.is_valid():
		_swap_tween.kill()
	_swap_tween = create_tween().set_parallel()
	_swap_tween.tween_method(_fly.bind(_world, _stowed(), lay, FETCH_ARC), 0.0, 1.0, FLIGHT_TIME) \
			.set_delay(FETCH_AT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_swap_tween.tween_property(_world, "open", 1.0, UNROLL_TIME).set_delay(UNROLL_AT) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in $Weights.get_child_count():
		_swap_tween.tween_method(_hop_weight.bind(i), 1.0, 0.0, WEIGHT_DROP_TIME) \
				.set_delay(WEIGHTS_ON_AT + i * WEIGHT_DROP_STAGGER).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var stagger := pop_stagger(_world.thing_count())
	for i in _world.thing_count():
		_swap_tween.tween_method(_world.raise_thing.bind(i), 0.0, 1.0, POP_TIME) \
				.set_delay(POP_AT + i * stagger).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_swap_tween.tween_callback(_swap_done).set_delay(USABLE_AT)


## ARCHIVED: EARTH: the sheet lying open rolls itself up and leaves (into the holder if it is the
## world sheet), any other roll in the holder leaves too, the weights hop aside, and the world
## sheet's roll in the holder is relabelled ARCHIVE_TAG. `instant`: no moment, as after a load.
## Only the world sheet is archived: while the bandit camps run (BanditCamp.active, §9a: they stay
## until the ending) a click on the roll lays it open again (_unroll_world), and its camps, their
## war sheets and the depot work as before; no country sheet comes out again.
func _archive(instant: bool) -> void:
	_archived = true
	_hover(&"")
	var open := sheet_of(shown)
	var leaving: Array[MapSheet] = []
	for sheet: MapSheet in [open, _held]:
		if sheet != null and sheet != _world and sheet not in leaving:
			leaving.append(sheet)
	var from := _world.global_transform if (open == _world or _held == _world) else _off()
	var was_open := open == _world
	_held = _world
	shown = WORLD  # Nothing else lies open; the world sheet is the table's last (save.map_sheet untouched).
	_world.retag(ARCHIVE_TAG)
	_world.show()
	if instant:
		for sheet in leaving:
			_retire(sheet)
		_world.open = 0.0
		_world.lift = 0.0
		_world.global_transform = _stowed()
		for i in _world.thing_count():
			_world.raise_thing(0.0, i)
		for i in $Weights.get_child_count():
			_hop_weight(1.0, i)
		return
	_swap_sound.cue(_lay.global_position)
	_archive_tween = create_tween().set_parallel()
	for i in $Weights.get_child_count():
		_archive_tween.tween_method(_hop_weight.bind(i), 0.0, 1.0, WEIGHT_HOP_TIME).set_delay(i * WEIGHT_STAGGER)
	var rolling: Array[MapSheet] = leaving.duplicate()
	if was_open:
		rolling.append(_world)
	for sheet in rolling:
		if sheet.visible and sheet.open > 0.0:
			sheet.finish_moves()
			for i in sheet.thing_count():
				_archive_tween.tween_method(sheet.raise_thing.bind(i), 1.0, 0.0, TUCK_TIME).set_delay(i * TUCK_STAGGER)
			_archive_tween.tween_property(sheet, "open", 0.0, ARCHIVE_ROLL_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	for sheet in leaving:  # Off the table, out of sight.
		_archive_tween.tween_method(_fly.bind(sheet, sheet.global_transform, _off(), STOW_ARC), 0.0, 1.0, ARCHIVE_FLY_TIME) \
				.set_delay(ARCHIVE_ROLL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_archive_tween.tween_callback(_retire.bind(sheet)).set_delay(ARCHIVE_ROLL_TIME + ARCHIVE_FLY_TIME)
	if not from.is_equal_approx(_stowed()):  # The world's roll hops into the holder and lands.
		_archive_tween.tween_method(_fly.bind(_world, from, _stowed(), STOW_ARC), 0.0, 1.0, ARCHIVE_FLY_TIME) \
				.set_delay(ARCHIVE_ROLL_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_archive_tween.tween_callback(_arrive_sound.cue.bind(_slot.global_position)).set_delay(ARCHIVE_ROLL_TIME + ARCHIVE_FLY_TIME)


## Seconds the hint slip for spot `key` waits under the mouse: none the first time it is hovered,
## then the desk tooltips' delay, so passing over the table does not flash slips.
static func hint_wait(save: SaveGame, key: String) -> float:
	return HandScript.tooltip_delay(save.tooltips_seen.has(key))


func _process(delta: float) -> void:
	WarRules.tick_training(SaveManager.save, delta)  # The depot trains its staff wherever the player is.
	BanditCamp.tick(SaveManager.save, delta, War.at_war and _war.farm == BanditCamp.SITE)  # The camps' clock runs wherever the player is.
	visible = unlocked(SaveManager.save)
	_show_buttons()
	_cursor.visible = _view > 0.0 and Hand.stand_in  # The war sheet's glove has the mouse: no desk hand.
	if _view > 0.0 and FarmTv.takes_input(_at_map, BossReport.up, _menu_open()):
		var bundle := _carried_bundle()
		if bundle != null and Hand.held == _carry:
			_touch_at = hold_point(bundle, HandScript.heading_of(_camera.global_basis))
		Hand.lend(_touch, _touch_at, hand_size(_camera.global_position.y - _lay.global_position.y,
				_map_view.global_position.y - _lay.global_position.y))
	_follow_focus()
	$Filed.visible = _bare() and not swapping  # The bare table's ARCHIVED index card.
	if not _archived and visible and archived(SaveManager.save) and not swapping and shown != WAR and _arrive_tween == null:
		_archive(false)  # Not under a war: its sheet plays out first.
	if _view >= 1.0 and _arrive_tween == null and not swapping and not _bare():
		if _held == null and parent_id(shown) != &"":
			_arrive(_sheet_for(parent_id(shown)))  # The holder lacks the open sheet's parent: its roll drops in.
		elif not _tally_here and tally_unlocked(SaveManager.save):
			_arrive_tally()
		elif Depot.drops(SaveManager.save):
			_depot.drop()
	if not Depot.unlocked(SaveManager.save):
		_depot.hide()
	var key := "map:%s:%s" % [shown, _hovered]
	if key != _hint_for:
		_hint_for = key
		_hint_wait = hint_wait(SaveManager.save, key)
	_hint_wait -= delta
	_hint.visible = FarmTv.hint_shown(_hovered != &"", BossReport.up) and _hint_wait <= 0.0
	if _hint.visible and not SaveManager.save.tooltips_seen.has(key):
		SaveManager.save.tooltips_seen.append(key)
	if _hint.visible:
		if _hovered == CLOCK:
			_hint.text = Clock.hint_for(SaveManager.save)  # The count runs on under the mouse.
		var spot := _on_spot()
		_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if spot else TextServer.AUTOWRAP_OFF
		var window := get_viewport().get_visible_rect().grow(-HINT_MARGIN)
		var at := _mouse_at + Vector2(18.0, 26.0)
		if spot:
			var sheet := sheet_of(shown)
			_hint.text = sheet.hint(_hovered)  # Its price, and what is short, as they change.
			_hint.visible = _hint.text != ""  # A spot with nothing to say (a deed lies there).
			var box := sheet.spot_box(_hovered)
			at = _camera.unproject_position(sheet.point_at(sheet.hint_pixel()))
			if box.has_area():
				_hint.size = Vector2(SPOT_HINT_WIDTH, 0.0)  # Its height for this text.
				at = beside(_on_screen_box(sheet, box), _hint.size, _on_screen_box(sheet,
						Rect2(Vector2.ZERO, MapSheet.SIZE * MapSheet.PIXELS_PER_METRE)).intersection(window))
		_hint.size = Vector2(SPOT_HINT_WIDTH if spot else 0.0, 0.0)  # As small as its text lets it.
		_hint.position = keep_in(at, _hint.size, window)


func _input(event: InputEvent) -> void:
	# As the farm TV: _input so Esc is ours before the pause menu; a boss report or an open menu
	# takes the mouse instead.
	if not FarmTv.takes_input(_at_map, BossReport.up, _menu_open()):
		return
	if event.is_action_pressed("ui_cancel"):
		back_to_desk()
		get_viewport().set_input_as_handled()
		return
	var mouse := event as InputEventMouse
	if mouse == null:
		return
	get_viewport().set_input_as_handled()  # Nothing behind the map view takes the mouse.
	_mouse_at = mouse.position
	if _bare():  # ARCHIVED: EARTH: TO DESK, TO FARM and (camps out) the world's roll are left on the table.
		_hover(pick(_camera.project_ray_origin(mouse.position), _camera.project_ray_normal(mouse.position)))
		_touch_up(mouse.position)
		var press := mouse as InputEventMouseButton
		if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
			_grab_touch()
			if _hovered == BACK:
				buttons()[0].press()
				back_to_desk()
			elif _hovered == FARM:
				buttons()[1].press()
				to_farm()
			elif _hovered == SPACE:
				buttons()[2].press()
				to_space()
			elif _hovered == HOLDER:
				_unroll_world()
		return
	var open := sheet_of(shown)
	if open.has_method(&"take_mouse") and open.call(&"take_mouse", mouse, sheet_pixel(_camera.project_ray_origin(mouse.position), _camera.project_ray_normal(mouse.position))):
		# The sheet's own controls have the mouse (the depot's research tree, with its own popup): no slip.
		_hover(&"")
		_touch_up(mouse.position)
		return
	_hover(pick(_camera.project_ray_origin(mouse.position), _camera.project_ray_normal(mouse.position)))
	_touch_up(mouse.position)
	if mouse is InputEventMouseMotion:
		sheet_of(shown).drag(sheet_pixel(_camera.project_ray_origin(mouse.position), _camera.project_ray_normal(mouse.position)))
	var button := mouse as InputEventMouseButton
	if button != null and not button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		sheet_of(shown).release(_hovered)  # What the sheet's spot dragged is let go.
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		_grab_touch()
		if _hovered == BACK:
			buttons()[0].press()
			back_to_desk()
		elif _hovered == FARM:
			buttons()[1].press()
			to_farm()
		elif _hovered == SPACE:
			buttons()[2].press()
			to_space()
		elif _hovered == HOLDER:
			show_sheet(_held.id)  # Back up one level.
		elif _hovered == DEPOT:
			open_depot()
		elif _hovered == RESURVEY:
			_clock.resurvey()
			_hint.text = _resurvey_hint()
		elif _hovered == CLOCK:
			pass  # The clock only tells the time.
		elif _hovered != &"" or not on_laid_paper(mouse.position):
			# A spot on the open sheet (a farm site, its deed's stamp box), or a click on nothing,
			# which the sheet hears too (it puts a farm's deed away). An empty part of a paper lying
			# open is the paper's: it stays.
			sheet_of(shown).press(_hovered)


## What the desk hand is on at the map for spot `what` (pick; &"": nothing): a button's own
## Interactable, else what stands in for a handle (_reach), a box to tap (_press) or a spot to look at (_look).
func touch_for(what: StringName) -> Interactable:
	match what:
		&"":
			return null
		BACK, FARM, SPACE:
			return buttons()[[BACK, FARM, SPACE].find(what)].get_node(^"Interactable")
		RESURVEY:
			return _clock.plate().get_parent().get_node(^"Interactable")
		HOLDER, DEPOT:
			return _reach
		FarmRegister.CRATE, FarmRegister.PILE:
			return _carry
		CLOCK:
			return _look
	return _press  # A box on a deed or letter, a farm site, a country, the camp.


## Whether spot `what` is on a paper lying on the sheet (a deed's or letter's box), DEED_LIFT over it.
static func on_deed(what: StringName) -> bool:
	var spot := String(what)
	return spot.begins_with("deed_") or spot.begins_with(FarmDeed.STAFF_LESS) or spot.begins_with(FarmDeed.STAFF_MORE)


## The hand's target for the mouse at `at` (screen): what it is on (touch_for) and where the mouse's ray
## meets the top of a button's cap (the fingertip stays under the mouse, as on the desk's buttons: no jump
## onto the cap), the roll's top, the depot's roof or the paper.
func _touch_up(at: Vector2) -> void:
	_touch = touch_for(_hovered)
	var cap := _touch.feel_node as MeshInstance3D if _touch != null else null
	var height := _lay.global_position.y
	if cap != null:
		height = (cap.global_transform * cap.get_aabb()).end.y
	elif _hovered == HOLDER:
		height = _slot.global_position.y + MapSheet.roll_radius(0.0) + HOVER_LIFT  # On the roll's top, lifted while hovered.
	elif _hovered == DEPOT:
		height = (_depot.global_transform * _depot._box.end).y
	elif on_deed(_hovered) or (_hovered == &"" and on_laid_paper(at)):  # On the paper, not under it.
		height += FarmRegister.DEED_LIFT + FarmDeed.HAGGLE_LIFT
		var open := sheet_of(shown) as FarmRegister
		if open != null and open.deed_site() != &"" and open._deed.haggling:
			height = maxf(height, open._deed.negotiation.lying_top())  # Over the bundles lying on the letter, never under them.
	var hit: Variant = Plane(Vector3.UP, height).intersects_ray(_camera.project_ray_origin(at), _camera.project_ray_normal(at))
	if hit != null:
		_touch_at = hit


## The bundle the negotiation letter of the open sheet has in the hand, or null.
func _carried_bundle() -> Node3D:
	var open := sheet_of(shown) as FarmRegister
	if open == null or open.deed_site() == &"" or not open._deed.negotiation.holding():
		return null
	return open._deed.negotiation._held


## Where the hand holds a carried `bundle` (its knuckles, Pose.GRAB): on top of its cabbage, just short
## of the near edge (toward the player on a screen turned `heading`: Hand.heading_of), so the curled
## fingers come over the rim and the bundle and its count stay in view in front of them.
static func hold_point(bundle: Node3D, heading: float) -> Vector3:
	var cabbage := bundle.get_node(^"Cabbage") as MeshInstance3D
	var box := cabbage.global_transform * cabbage.get_aabb()
	# Its width from its own (unturned) box: every cabbage mesh is turned at random, and a turned box
	# is wider than the cabbage.
	var width := cabbage.get_aabb().size.x * cabbage.global_basis.get_scale().x
	return Vector3(box.get_center().x, box.end.y, box.get_center().z) + Basis(Vector3.UP, heading) * Vector3.BACK * width * HOLD_BACK


## The glove's size with the camera `eye` m above the paper, `home` at the map's own view.
static func hand_size(eye: float, home: float) -> float:
	return clampf(eye / home, HAND_SMALLEST, 1.0)


## A click: the desk hand takes hold of what it is on (a button goes in under its finger, a handle is
## gripped); a spot on the map is only looked at.
func _grab_touch() -> void:
	if _touch != null and _touch != _look:
		Hand.grab(_touch, false)


## Seconds into the pan home from `view` (1 at the map) until the work light starts to dim.
static func light_off_after(view: float) -> float:
	return PAN_TIME * maxf(view - LIGHT_FULL, 0.0)


## Whether the map table exists yet for `save`: from chapter 3 on.
static func unlocked(save: SaveGame) -> bool:
	return Events.chapter_3(save)


## Whether TO FARM stands below TO DESK (and the TV's back key is split) for `save`: its card is stamped.
static func shortcut(save: SaveGame) -> bool:
	return save.stamped.has(SHORTCUT_CARD)


## Whether sheet `id` can lie on the table for `save`: the home country's always, the world sheet and
## every other country's once the world card (WORLD_CARD) is stamped. (The war sheet: show_sheet.)
static func sheet_unlocked(id: StringName, save: SaveGame) -> bool:
	if id == DEPOT:
		return Depot.unlocked(save)
	return id == World.HOME or ((id == WORLD or World.COUNTRIES.has(id)) and save.stamped.has(WORLD_CARD))


## The sheet that lies open when the table is set up for `save`: the one that lay open last
## (save.map_sheet) if it still can, else the home country's.
static func start_sheet(save: SaveGame) -> StringName:
	var last := StringName(save.map_sheet)
	return last if sheet_unlocked(last, save) else World.HOME


## Seconds a whole swap takes, from the request until the new sheet's things stand.
static func swap_time() -> float:
	return POP_AT + POP_SPREAD + POP_TIME


## Seconds between two things popping up on a sheet with `count` of them: POP_STAGGER, closer
## together on a crowded sheet so the wave stays within POP_SPREAD.
static func pop_stagger(count: int) -> float:
	return minf(POP_STAGGER, POP_SPREAD / maxf(count - 1, 1))


## TO DESK, TO FARM and TO SPACE that stand now: on the tally's console once it has landed, else the loose ones.
func buttons() -> Array[Node3D]:
	return _docked if _on_console else _loose


## The loose buttons stand until the tally's console carries them; TO FARM and TO SPACE only with their
## cards (on the console their sockets stay, blanked off: no cap, a bare plate).
func _show_buttons() -> void:
	var farm := shortcut(SaveManager.save)
	var space := Telescope.bought(SaveManager.save)
	_loose[0].visible = not _on_console
	_loose[1].visible = farm and not _on_console
	_loose[2].visible = space and not _on_console
	for at: int in [1, 2]:
		var on := farm if at == 1 else space
		_docked[at].get_node(^"Button").visible = on
		_docked[at].get_node(^"Stencil").visible = on


## Whether the tally belongs on the table for `save`: its card (TALLY_CARD) is stamped.
static func tally_unlocked(save: SaveGame) -> bool:
	return save.stamped.has(TALLY_CARD)


## Whether sheet `id` is on the table: lying open or rolled in the holder (not still arriving).
func on_table(id: StringName) -> bool:
	return id == shown or (_held != null and _held.id == id)


## The sheet one level up from sheet `id`, the one the holder carries while `id` lies open: the
## war's country for the war sheet, the sheet it was opened from for the depot sheet, the world
## sheet for a country once it is unlocked, none (&"") at the top level.
func parent_id(id: StringName) -> StringName:
	if id == WAR:
		return WORLD if _war.farm == BanditCamp.SITE else World.country_of(_war.farm)
	if id == DEPOT:
		return _depot_from
	return WORLD if id != WORLD and sheet_unlocked(WORLD, SaveManager.save) else &""


## The id of the sheet in the holder, or &"".
func held() -> StringName:
	return _held.id if _held != null else &""


## Glides the camera from the desk to the map table. Nothing before chapter 3, or while the camera
## is away elsewhere (the farm TV).
func go_to_map() -> void:
	if _at_map or not unlocked(SaveManager.save) or _camera == null or (FarmTv.away and _view <= 0.0):
		return
	_pan(true)


## The farm TV's TO MAP, in its dip's dark: the camera cuts to the last stretch of the desk's glide
## here (FarmTv.SETTLE_FROM) and settles over the sheet from there.
func arrive() -> void:
	if _at_map or not unlocked(SaveManager.save) or _camera == null:
		return
	_view = FarmTv.SETTLE_FROM
	_pan(true)
	_set_view(_view)  # Now, not on the tween's first step: no frame shows the desk.


## TO FARM: the screen dips to dark (FarmTv.dip), the light here is off and the camera at the farm TV.
func to_farm() -> void:
	if not _at_map or farm_tv == null or farm_tv.dipping():
		return
	_at_map = false  # Takes nothing meanwhile (the dip eats Esc and the mouse).
	_hover(&"")
	farm_tv.dip(func() -> void:
		_pan(false)
		_pan_tween.kill()
		_set_view(0.0)
		farm_tv.go_to_tv())


## TO SPACE: the screen dips to dark (FarmTv.dip), the camera is home at the desk and the telescope's
## view opens (Telescope.look, as a click on the telescope). Only with the telescope there.
func to_space() -> void:
	if not _at_map or telescope == null or not Telescope.bought(SaveManager.save) or (farm_tv != null and farm_tv.dipping()):
		return
	_at_map = false  # Takes nothing meanwhile (the dip eats Esc and the mouse).
	_hover(&"")
	var cut := func() -> void:
		_pan(false)
		_pan_tween.kill()
		_set_view(0.0)
		telescope.look(true)
	if farm_tv != null:
		farm_tv.dip(cut)
	else:
		cut.call()


## Glides the camera home to the desk view.
func back_to_desk() -> void:
	if _at_map:
		_pan(false)


## Whether the camera is at the map table or on its way there or back (not at the desk).
func is_away() -> bool:
	return _at_map or _view > 0.0


## To the map from the desk, home from the map (the debug key; in the game the FieldLine's handset).
func toggle_view() -> void:
	if _at_map:
		back_to_desk()
	else:
		go_to_map()


## Rolls out sheet `id` (a MapSheet.id: "world", a country's, "war", "depot") in place of the one
## lying open; the war sheet is for `farm`, with the figures `chosen` for it (unit id -> count,
## already out of save.army: WarSheet.begin). The sheet already out changes nothing, nor does one that is locked
## (sheet_unlocked) or a war without a farm; asked during a swap, it is remembered (the last request
## wins) and swapped in as soon as the running swap is done.
func show_sheet(id: StringName, farm: StringName = &"", chosen := {}) -> void:
	if _archived and (_bare() or id not in [WORLD, WAR, DEPOT]):
		return  # ARCHIVED: EARTH: no country sheet comes out again (the world's only from its roll).
	if not (sheet_unlocked(id, SaveManager.save) or (id == WAR and farm != &"")) or sheet_of(shown).busy():
		return  # Not there, or a purchase plays out on the open sheet: it is not rolled up under it.
	if swapping:
		_queued = id
		_queued_farm = farm
		_queued_chosen = chosen
	elif id != shown:
		if id == WAR:
			_war.begin(farm, chosen)
		_swap(sheet_of(shown), _sheet_for(id))


## A click on the depot: the depot sheet rolls out, the sheet lying open goes into the holder (the
## way back). Not during a war; while the depot sheet is out already, the sheet it was opened from
## comes back (as the holder would bring it).
func open_depot() -> void:
	if shown == WAR or swapping or not Depot.unlocked(SaveManager.save):
		return
	if shown == DEPOT:
		show_sheet(_depot_from)
	else:
		_depot_from = shown
		show_sheet(DEPOT)
	if _hovered == DEPOT:
		_hint.text = _depot_hint()  # Still on the depot: its slip says what the next click does.


## The hint slip's words on the depot: open it, or (open already) go back to the map.
func _depot_hint() -> String:
	return tr("Back to the map") if shown == DEPOT else tr("Personnel depot")


## The hint slip on RESURVEY: what it does and what it costs now.
func _resurvey_hint() -> String:
	return tr("Resurvey: a new camp at the same level, and the clock starts again. %s.") % ("$" + Num.text(BanditCamp.resurvey_price(SaveManager.save)))


## The sheets alive: the world sheet, the war sheet and the country sheet loaded, if any.
func sheets() -> Array[MapSheet]:
	var out: Array[MapSheet] = []
	for child in $Sheets.get_children():
		if not child.is_queued_for_deletion():
			out.append(child as MapSheet)
	return out


## The sheet with this id if it is alive, else null (a country's sheet that is not loaded).
func sheet_of(id: StringName) -> MapSheet:
	for sheet in sheets():
		if sheet.id == id:
			return sheet
	return null


## Starts loading country `id`'s sheet in the background (the mouse is on it on the world sheet),
## so opening it does not stall.
func warm(id: StringName) -> void:
	if sheet_of(id) == null and ResourceLoader.exists(COUNTRY_SCENE % id) and ResourceLoader.load_threaded_get_status(COUNTRY_SCENE % id) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(COUNTRY_SCENE % id)


## The sheet with this id: a country's is loaded now if it is not alive (rolled up, out of sight).
func _sheet_for(id: StringName) -> MapSheet:
	var sheet := sheet_of(id)
	if sheet == null:
		sheet = (load(COUNTRY_SCENE % id) as PackedScene).instantiate()
		$Sheets.add_child(sheet)
		sheet.sheet_wanted.connect(_on_wants)
		sheet.global_transform = _off()
		sheet.hide()
	return sheet


## A sheet asks for another one (MapSheet.sheet_wanted). From the war sheet with the farm now ours: the war
## is won, and the farm's moment plays on its country's sheet once that lies open again.
func _on_wants(id: StringName, farm: StringName) -> void:
	if id == FarmRegister.TV:  # The first farm bought: off to see it, as TO FARM.
		to_farm()
		return
	if shown == WAR and SaveManager.save.farms_owned.has(farm):
		_won = farm
		(_sheet_for(id) as FarmRegister).expect(farm)
	var from := sheet_of(shown)  # A country's register, or the world sheet (a camp's operation), hands over the staff sent.
	var sent: Variant = from.get(&"committed") if id == WAR and from != null else null
	show_sheet(id, farm, sent if sent is Dictionary else {})


## A sheet that left the table: out of sight, and a country's sheet is freed.
func _retire(sheet: MapSheet) -> void:
	sheet.hide()
	if sheet != _world and sheet != _war and sheet != _depot_sheet:
		sheet.queue_free()


## What a ray from the map camera is on: BACK (the TO DESK plate), FARM (TO FARM's, with its card),
## HOLDER (the roll in the holder),
## a spot on the open sheet (MapSheet.spot_at: a farm site's id, a country's), or nothing.
func pick(from: Vector3, dir: Vector3) -> StringName:
	var standing := buttons()
	if FarmTv.on_glass(FarmTv.rect_uv((standing[0].get_node(^"Plate") as Node3D).global_transform, BACK_HALF, from, dir)):
		return BACK
	if shortcut(SaveManager.save) and FarmTv.on_glass(FarmTv.rect_uv((standing[1].get_node(^"Plate") as Node3D).global_transform, BACK_HALF, from, dir)):
		return FARM
	if Telescope.bought(SaveManager.save) and FarmTv.on_glass(FarmTv.rect_uv((standing[2].get_node(^"Plate") as Node3D).global_transform, BACK_HALF, from, dir)):
		return SPACE
	if _bare():  # Only the world's roll, and only while the camps run on it.
		var roll := BanditCamp.active(SaveManager.save) and not swapping and FarmTv.on_glass(FarmTv.rect_uv(_slot.global_transform, ROLL_HALF, from, dir))
		return HOLDER if roll else &""
	if _held != null and not swapping and FarmTv.on_glass(FarmTv.rect_uv(_slot.global_transform, ROLL_HALF, from, dir)):
		return HOLDER
	if _depot.hit(from, dir):
		return DEPOT
	if _clock.can_press() and FarmTv.on_glass(FarmTv.rect_uv(_clock.plate().global_transform, BACK_HALF, from, dir)):
		return RESURVEY
	if _clock.is_visible_in_tree() and FarmTv.on_glass(FarmTv.rect_uv(_clock.face().global_transform, Clock.FACE_HALF, from, dir)):
		return CLOCK
	return sheet_of(shown).spot_at(sheet_pixel(from, dir))


## The art pixel of the open sheet (0..3200, 0..1800) that a ray (the mouse at the map) hits, or
## (-1, -1) off the paper or during a swap: how farm sites and countries are clicked.
func sheet_pixel(from: Vector3, dir: Vector3) -> Vector2:
	var hit: Variant = Plane(Vector3.UP, _lay.global_position.y).intersects_ray(from, dir)
	if hit == null or swapping:
		return Vector2(-1, -1)
	var pixel := sheet_of(shown).pixel_at(hit as Vector3)
	return pixel if MapSheet.on_paper(pixel) else Vector2(-1, -1)


## Whether screen point `at` is on a paper lying open on the open sheet (MapSheet.on_laid_paper), its
## empty parts too, even where it reaches past the sheet's edge. Never during a swap.
func on_laid_paper(at: Vector2) -> bool:
	var hit: Variant = Plane(Vector3.UP, _lay.global_position.y).intersects_ray(_camera.project_ray_origin(at), _camera.project_ray_normal(at))
	return hit != null and not swapping and sheet_of(shown).on_laid_paper(sheet_of(shown).pixel_at(hit as Vector3))


## Where a rolled-up sheet rests in the holder: its roll's middle on the saddle.
func _stowed() -> Transform3D:
	return Transform3D(_lay.global_basis, _slot.global_position - Vector3.UP * MapSheet.roll_radius(0.0))


## Where a rolled-up sheet that is not in the holder comes from and goes to: above the holder, out of sight.
func _off() -> Transform3D:
	return _stowed().translated(ARRIVE_FROM)


## `old` rolls up and `new` rolls out. `new` comes out of the holder if it lay there (a step up),
## else in from above; `old` goes into the holder if it is `new`'s parent (a step down), else away;
## a roll in the holder that is neither leaves first.
func _swap(old: MapSheet, new: MapSheet) -> void:
	_hover(&"")
	old.finish_moves()  # The hover's let-down lands now: the tuck below is the last to move the things.
	shown = new.id
	SaveManager.save.map_sheet = String(parent_id(new.id) if new.id in [WAR, DEPOT] else new.id)
	swapping = true
	var up := new == _held
	var stow := parent_id(new.id) == old.id
	var leaving: MapSheet = null if up else _held
	_held = null
	var new_from := _stowed() if up else _off()
	var old_to := _stowed() if stow else _off()
	new.global_transform = new_from
	new.open = 0.0
	new.show()
	_swap_sound.cue(_lay.global_position)
	var lay := _lay.global_transform
	var weights := $Weights.get_children()
	if _swap_tween != null and _swap_tween.is_valid():
		_swap_tween.kill()  # The last swap's settle still plays: the weights stand up straight for the hop.
		for weight: Node3D in weights:
			weight.scale = Vector3.ONE
	_swap_tween = create_tween().set_parallel()
	# The weights hop off, the things tuck away, the free edge curls up.
	for i in weights.size():
		_swap_tween.tween_method(_hop_weight.bind(i), 0.0, 1.0, WEIGHT_HOP_TIME) \
				.set_delay(WEIGHTS_OFF_AT + i * WEIGHT_STAGGER).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for i in old.thing_count():
		_swap_tween.tween_method(old.raise_thing.bind(i), 1.0, 0.0, TUCK_TIME) \
				.set_delay(WEIGHTS_OFF_AT + i * TUCK_STAGGER).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_swap_tween.tween_property(old, "lift", 1.0, CURL_TIME).set_delay(WEIGHTS_OFF_AT) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# The old sheet rolls itself up and hops to its slot.
	_swap_tween.tween_property(old, "open", 0.0, ROLL_UP_TIME).set_delay(ROLL_UP_AT) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_swap_tween.tween_method(_fly.bind(old, lay, old_to, STOW_ARC), 0.0, 1.0, FLIGHT_TIME) \
			.set_delay(STOW_AT).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_swap_tween.tween_callback(_stowed_or_gone.bind(old, stow)).set_delay(STOW_AT + FLIGHT_TIME)
	if leaving != null:  # The roll in the holder makes room.
		_swap_tween.tween_method(_fly.bind(leaving, _stowed(), _off(), Vector3.ZERO), 0.0, 1.0, FLIGHT_TIME) \
				.set_delay(WEIGHTS_OFF_AT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_swap_tween.tween_callback(_retire.bind(leaving)).set_delay(WEIGHTS_OFF_AT + FLIGHT_TIME)
	_swap_tween.tween_property(old, "lift", 0.0, 0.01).set_delay(STOW_AT)
	# The new roll flies out, lands with a little bounce and unrolls, its edge still curled.
	_swap_tween.tween_method(_fly.bind(new, new_from, lay, FETCH_ARC if up else Vector3.ZERO), 0.0, 1.0, FLIGHT_TIME) \
			.set_delay(FETCH_AT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_swap_tween.tween_method(_bounce.bind(new, lay.origin), 0.0, 1.0, SWAP_BOUNCE_TIME).set_delay(LAND_AT)
	_swap_tween.tween_property(new, "lift", 1.0, 0.01).set_delay(LAND_AT)
	_swap_tween.tween_property(new, "open", 1.0, UNROLL_TIME).set_delay(UNROLL_AT) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# The weights drop onto the corners with a squash and pin the edge; the things pop up in a wave.
	for i in weights.size():
		var at := WEIGHTS_ON_AT + i * WEIGHT_DROP_STAGGER
		_swap_tween.tween_method(_hop_weight.bind(i), 1.0, 0.0, WEIGHT_DROP_TIME) \
				.set_delay(at).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_swap_tween.tween_property(weights[i], "scale", Vector3.ONE, SWAP_SETTLE_TIME).from(WEIGHT_SQUASH) \
				.set_delay(at + WEIGHT_DROP_TIME).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_swap_tween.tween_property(new, "lift", 0.0, SWAP_SETTLE_TIME).set_delay(WEIGHTS_ON_AT + WEIGHT_DROP_TIME) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var stagger := pop_stagger(new.thing_count())
	for i in new.thing_count():
		_swap_tween.tween_method(new.raise_thing.bind(i), 0.0, 1.0, POP_TIME) \
				.set_delay(POP_AT + i * stagger).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_swap_tween.tween_callback(_swap_done).set_delay(USABLE_AT)


## The old sheet has reached the holder (`stow`: it is the new one's parent) or left the table.
func _stowed_or_gone(old: MapSheet, stow: bool) -> void:
	if stow:
		_held = old
	else:
		_retire(old)


## `sheet`'s roll drops into the holder's saddle; from the landing on it is on the table.
func _arrive(sheet: MapSheet) -> void:
	var rest := _stowed()
	var from := _off()
	sheet.global_transform = from
	sheet.open = 0.0
	_arrive_tween = create_tween()
	_arrive_tween.tween_interval(ARRIVE_AFTER)
	_arrive_tween.tween_callback(sheet.show)
	_arrive_tween.tween_method(_fly.bind(sheet, from, rest, Vector3.ZERO), 0.0, 1.0, ARRIVE_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_arrive_tween.tween_callback(_landed.bind(sheet))
	_arrive_tween.tween_method(_bounce.bind(sheet, rest.origin, ARRIVE_BOUNCE), 0.0, 1.0, BOUNCE_TIME)
	_arrive_tween.finished.connect(func() -> void: _arrive_tween = null)


## The tally drops into its place left of the sheet, as a roll does into its saddle.
func _arrive_tally() -> void:
	_tally_here = true
	var rest := _tally.position
	_arrive_tween = create_tween()
	_arrive_tween.tween_interval(ARRIVE_AFTER)
	_arrive_tween.tween_callback(_tally.show)
	_arrive_tween.tween_property(_tally, "position", rest, ARRIVE_TIME).from(rest + Vector3.UP * TALLY_FROM) 			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_arrive_tween.tween_callback(_tally_arrive_sound.cue.bind(_tally.global_position))
	_arrive_tween.tween_callback(func() -> void:  # Its console takes the buttons: the loose ones blink off.
		_on_console = true
		_show_buttons())
	_arrive_tween.tween_property(_tally, "scale", Vector3.ONE, SETTLE_TIME).from(WEIGHT_SQUASH) 			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_arrive_tween.finished.connect(func() -> void: _arrive_tween = null)


func _landed(sheet: MapSheet) -> void:
	_held = sheet
	_arrive_sound.cue(sheet.global_position)


func _swap_done() -> void:
	swapping = false
	if _won != &"":  # Back from a war won: the farm's moment.
		var farm := _won
		_won = &""
		(sheet_of(shown) as FarmRegister).celebrate(farm)
	var next := _queued
	_queued = &""
	if next != &"":
		show_sheet(next, _queued_farm, _queued_chosen)


## Weight `i` `k` of the way (0 on its corner .. 1 beside the sheet) along its hop.
func _hop_weight(k: float, i: int) -> void:
	var weight: Node3D = $Weights.get_child(i)
	var rest := _weight_rest[i]
	var aside := rest + Vector3(0.0, 0.0, signf(rest.z - _lay.position.z) * WEIGHT_ASIDE)
	weight.position = rest.lerp(aside, k) + Vector3.UP * sin(k * PI) * WEIGHT_HOP


## A rolled `sheet` `k` of the way from `from` to `to`, its path bulging by `arc` in the middle.
func _fly(k: float, sheet: MapSheet, from: Transform3D, to: Transform3D, arc: Vector3) -> void:
	sheet.global_transform = from.interpolate_with(to, k)
	sheet.global_position += arc * sin(clampf(k, 0.0, 1.0) * PI)


func _bounce(k: float, sheet: MapSheet, at: Vector3, height := BOUNCE) -> void:
	sheet.global_position = at + Vector3.UP * sin(k * PI) * height


## The mouse is on spot `what` of the open sheet (&"": nothing), as a sheet that takes the mouse
## itself says (the war sheet's control box): the hint slip names it.
func hover_spot(what: StringName) -> void:
	_hover(what)


func _hover(what: StringName) -> void:
	if what == _hovered:
		return
	_hovered = what
	if what not in [&"", BACK, FARM, SPACE, RESURVEY]:  # A button ticks for itself (its Interactable).
		_hover_sound.cue(_lay.global_position)
	for pair: Array[Node3D] in [_loose, _docked]:
		(pair[0].get_node(^"Stencil") as Label3D).modulate = Color(0.95, 0.97, 0.96) if what == BACK else _stencil_ink
		(pair[1].get_node(^"Stencil") as Label3D).modulate = Color(0.95, 0.97, 0.96) if what == FARM else _stencil_ink
		(pair[2].get_node(^"Stencil") as Label3D).modulate = Color(0.95, 0.97, 0.96) if what == SPACE else _stencil_ink
	if what == BACK:
		_hint.text = "Back to the desk"
	elif what == FARM:
		_hint.text = "Straight to the farm"
	elif what == SPACE:
		_hint.text = "Straight to the telescope"
	elif what == HOLDER:
		_hint.text = _held.hint_title()
	elif what == DEPOT:
		_hint.text = _depot_hint()
	elif what == RESURVEY:
		_hint.text = _resurvey_hint()
	elif what == CLOCK:
		_hint.text = Clock.hint_for(SaveManager.save)
	elif what != &"":
		_hint.text = sheet_of(shown).hint(what)
		if shown == WORLD:
			warm(what)  # The mouse is on a country: its sheet may be asked for next.
	sheet_of(shown).hover(what)  # A spot on the open sheet lifts; anything else lets it down.
	_depot.hover(what == DEPOT)
	DisplayServer.cursor_set_shape(DisplayServer.CURSOR_POINTING_HAND if what not in [&"", CLOCK] else DisplayServer.CURSOR_ARROW)
	if swapping or _held == null or _arrive_tween != null:
		return  # The rolls are flying, or the holder is empty: nothing is lifted.
	if _hover_tween != null:
		_hover_tween.kill()
	_hover_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(_held, "global_position:y", _stowed().origin.y + (HOVER_LIFT if what == HOLDER else 0.0), HOVER_TIME)


## Whether the mouse is on a spot of the open sheet (not the plate, not the roll in the holder).
func _on_spot() -> bool:
	return not _hovered in [&"", BACK, FARM, SPACE, HOLDER, DEPOT, RESURVEY, CLOCK]


## Where a hint slip `slip` big lies beside `spot` (on screen, px): to its right, else to its left,
## below or above it, slid along that side to stay in `room` (the paper on screen, inside the
## window); the first that fits wholly in `room`. None fits: the right one, pushed into `room`.
static func beside(spot: Rect2, slip: Vector2, room: Rect2) -> Vector2:
	var top := clampf(spot.position.y, room.position.y, room.end.y - slip.y)
	var left := clampf(spot.position.x, room.position.x, room.end.x - slip.x)
	var right := Vector2(spot.end.x + HINT_GAP, top)
	for at: Vector2 in [right, Vector2(spot.position.x - HINT_GAP - slip.x, top),
			Vector2(left, spot.end.y + HINT_GAP), Vector2(left, spot.position.y - HINT_GAP - slip.y)]:
		if room.encloses(Rect2(at, slip)):
			return at
	return keep_in(right, slip, room)


## `at` moved as little as it takes for a slip `slip` big there to lie inside `room`.
static func keep_in(at: Vector2, slip: Vector2, room: Rect2) -> Vector2:
	return Vector2(clampf(at.x, room.position.x, maxf(room.end.x - slip.x, room.position.x)),
			clampf(at.y, room.position.y, maxf(room.end.y - slip.y, room.position.y)))


## What art rect `box` of `sheet` covers on the screen (px).
func _on_screen_box(sheet: MapSheet, box: Rect2) -> Rect2:
	var out := Rect2(_camera.unproject_position(sheet.point_at(box.position)), Vector2.ZERO)
	for corner: Vector2 in [Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y), box.end]:
		out = out.expand(_camera.unproject_position(sheet.point_at(corner)))
	return out


func _menu_open() -> bool:
	return get_tree().get_nodes_in_group(&"blocks_hand").any(func(n: Node) -> bool:
		return n != _cursor and n is CanvasItem and (n as CanvasItem).is_visible_in_tree())


func _pan(to_map: bool) -> void:
	_at_map = to_map
	FarmTv.away = FarmTv.away_at(to_map, _view)
	_touch = null  # Until the mouse moves at the map again.
	if _pan_tween != null:
		_pan_tween.kill()
	var goal := 1.0 if to_map else 0.0
	_pan_tween = create_tween()
	_pan_tween.tween_method(_set_view, _view, goal, PAN_TIME * absf(goal - _view))
	if to_map:
		_view_in_sound.cue(_lay.global_position)
	else:
		# The light's switch clicks when the light starts to dim, not when the camera leaves.
		_pan_tween.parallel().tween_callback(_view_out_sound.cue.bind(_lay.global_position)) \
				.set_delay(light_off_after(_view))
		_hover(&"")
		var open := sheet_of(shown)
		if open is DepotSheet:
			(open as DepotSheet).drop_mouse()  # The depot's tree lets go now, not at the next mouse move.


## The table lit as `t` of the way (0 desk, 1 here) along the glide here: its lamps, the tally's
## windows. The ending's camera (entities/ending/) lights it this way too.
func light_up(t: float) -> void:
	_tally.live = t > 0.0  # Its windows flick and tick only where they are seen.
	for i in _lamps.size():
		_lamps[i].light_energy = _lamp_energy[i] * smoothstep(0.0, LIGHT_FULL, t)
		_lamps[i].visible = t > 0.0


## The scene left (a load, the menu, a test freeing it): the desk is in front again.
func _exit_tree() -> void:
	Mix.set_focus(Mix.Table.MAP, 0.0)


func _set_view(t: float) -> void:
	_view = t
	Mix.set_focus(Mix.Table.MAP, t)  # The tables' sounds fade with the camera.
	if _at_map or t > 0.0 or _pan_tween != null:
		FarmTv.away = FarmTv.away_at(_at_map, t)
	light_up(t)
	if _camera != null and (t > 0.0 or _pan_tween != null):
		_camera.transform = _zoomed(FarmTv.view_at(_desk_view, _map_view.global_transform, t))

## How long the camera takes to glide in on a paper or back (s), eased both ways: calm, no roll.
const FOCUS_TIME := 0.4
## The paper glided in on fills this much of the screen's height or width, whichever comes first.
const FOCUS_FILL := 0.94


## Keeps the camera on what the open sheet wants read: when its paper comes or goes (or moves), the
## camera glides there, or back to the map view.
func _follow_focus() -> void:
	if _camera == null:
		return
	var sheet := sheet_of(shown)
	var corners: PackedVector3Array = sheet.focus() if sheet != null and _at_map and not swapping else PackedVector3Array()
	var at := Vector3.INF
	if not corners.is_empty():
		at = Vector3.ZERO
		for corner in corners:
			at += corner / corners.size()
		if _focus_at.is_finite() and at.distance_to(_focus_at) < 0.001:
			return
		_close = close_view(_map_view.global_transform, corners, _camera.fov, _aspect(), FOCUS_FILL)
	elif not _focus_at.is_finite():
		return
	_focus_at = at
	if _zoom_tween != null:
		_zoom_tween.kill()
	_zoom_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_zoom_tween.tween_method(_set_zoom, _zoom, 0.0 if corners.is_empty() else 1.0, FOCUS_TIME)


func _set_zoom(k: float) -> void:
	_zoom = k
	if _at_map and _view >= 1.0 and (_pan_tween == null or not _pan_tween.is_running()):
		_camera.transform = _zoomed(FarmTv.view_at(_desk_view, _map_view.global_transform, _view))


## `view` moved `_zoom` of the way to the close view: position lerped, turn slerped (one turn here,
## so it never rolls).
func _zoomed(view: Transform3D) -> Transform3D:
	if _zoom <= 0.0:
		return view
	var turn := view.basis.get_rotation_quaternion().slerp(_close.basis.get_rotation_quaternion(), _zoom)
	return Transform3D(Basis(turn).scaled(view.basis.get_scale()), view.origin.lerp(_close.origin, _zoom))


func _aspect() -> float:
	var size := get_viewport().get_visible_rect().size
	return size.x / maxf(size.y, 1.0)


## The camera of `view`'s turn that sees the paper with these corners (world) centred and filling
## `fill` of the screen (a perspective camera of vertical `fov` degrees and `aspect`).
static func close_view(view: Transform3D, corners: PackedVector3Array, fov: float, aspect: float, fill: float) -> Transform3D:
	var middle := Vector3.ZERO
	for corner in corners:
		middle += corner / corners.size()
	var back := view.basis.z.normalized()
	var reach := tan(deg_to_rad(fov) / 2.0)
	var near := 0.05
	var far := view.origin.distance_to(middle) * 2.0
	for step in 40:  # The distance at which the paper just fills the screen.
		var distance := (near + far) / 2.0
		var eye := Transform3D(view.basis, middle + back * distance)
		var widest := 0.0
		for corner in corners:
			var p := eye.affine_inverse() * corner
			if p.z >= -0.001:
				widest = INF
				break
			widest = maxf(widest, maxf(absf(p.y) / (-p.z * reach), absf(p.x) / (-p.z * reach * aspect)))
		if widest > fill:
			near = distance
		else:
			far = distance
	return Transform3D(view.basis, middle + back * far)
