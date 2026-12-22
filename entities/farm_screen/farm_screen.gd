class_name FarmScreen
extends Control
## CH1 FIELDS of the family farm on the TV (stage 2, card family_farm; entities/farm_tv/ shows this
## in its SubViewport): an old green-screen game. The left 3/4 is the field, a grid of squares:
## START_PLOTS open, the rest locked (each shows its price; click the next one to clear it). Press on
## the seed box (bottom of the yard, the right 1/4) to pick up a seed, let go over an empty square to
## plant it (anywhere else it flies back into the box; CH2's SEED_TRAY: a handful, filling that
## square and its nearest neighbours). Squares are drawn with pixel sprites like an
## old home-computer game: bare soil (SOILS), a plant growing through the STAGES over grow_time, then
## the ripe cabbage (CABBAGE_SPRITE) is grabbed and pulled
## PULL_DISTANCE out of its square to harvest yield_of units into the desk's stock (save.stock).
## The status row along the top (seeds, cabbages, money) only shows once STATUS_CARD is stamped.
## The cursor (cursor_for, set as the OS cursor by entities/farm_tv/) shows what a press would do.
## The seed packs are the two buttons under the box. Farm hands (a work glove) and tractors
## (save.farm_hands / farm_tractors) stand in the yard and go out on shifts (Worker, work): a hand takes
## seeds from the crate and plants empty squares, a tractor harvests ripe ones; after
## save.farm_hand_shift / farm_tractor_shift jobs they come back to the yard. The farm's
## one-off upgrades are bought on CH2 (save.farm_bought, read by grow_time, yield_of, seed_price).
## The fields grow and the workers work while the camera is at the desk; only the redraw stops.
## save.farm_growth holds each open square's seconds grown (EMPTY: unplanted, ROTTEN: rotted).
## Golden squares (save.farm_golden, card golden_cabbage) are rolled at planting and harvest golden
## units. Once the overripe event is on (save.overripe) a ripe square keeps counting past ripe and
## rots save.rot_after s later (ROT_AFTER, CH2's SPOILAGE nodes raise it): it gives nothing and blocks the square until clicked clear; workers skip
## it. GREEN THUMB (card green_thumb): a square pulled by hand yields save.hand_yield times.
## The yard shows a hut per farm hand slot (a hand walks out of its own and back in, its window lit
## while it is inside) and a parking bay per tractor slot, the unbought ones faint (SLOTS of each).
## STANDING SEED ORDER (card AUTO_CARD): the AutoSeed switch in the yard; on, auto_seed buys a pack
## whenever the crate runs low.
## Farm squares (chapter 3): each farm owned (save.farms_owned) makes one cleared square of the
## player's choice a farm square (save.farm_squares, fixed; FARM_ sprites) that harvests
## save.farm_square_mult times the cabbages on every path. While a farm waits for its square
## (choosing) green arrows hang over the squares that can take it, and a press on one places the
## farm and does nothing else (no harvest, no clearing); everything else works as usual.
## A farm square holds save.farm_slots seeds (2; CH2's SEED BEDS raise it), one planted per drop or per
## farm hand's visit (seeds_in, can_sow), at any time while a slot is free. Every seed has its own
## clock (save.farm_seed_clocks, oldest first; golden or not on its own, save.farm_seed_golden) and
## ripens as its own batch: a harvest takes the oldest ripe batch (one pull by hand each; a tractor
## comes as soon as one is ripe, stays FARM_STAY times as long and loads the ripe ones one by one)
## while the rest keep growing. save.farm_growth and save.farm_golden hold a farm square's oldest
## seed (_sync), so the square looks, ripens and rots by it: left ripe for save.rot_after the whole
## farm rots. The square shows its count (seed_label: "2/4" planted of slots, "1/2/4" with one ripe).

const SIZE := Vector2(1512, 768)
const START_PLOTS := 4
const MAX_PLOTS := 24
const COLUMNS := 6
const GROW_TIME := 30.0
const YIELD := 3
const EMPTY := -1.0
## A rotted square: no crop, no planting until it is clicked clear (clear_rot).
const ROTTEN := -2.0
## Seconds a ripe square waits before it rots, once the overripe event is on, before CH2's SPOILAGE
## nodes (save.rot_after starts here).
const ROT_AFTER := 180.0
## The card that makes a hand harvest yield save.hand_yield times (on a farm square only its
## save.farm_hand_share, hand_factor).
const THUMB_CARD := "green_thumb"
## The CH2 node that lets farm squares grow golden (sow): until it is bought only plain squares roll.
const FARM_GOLD := "farm_gold"
## The CH2 nodes that let the workers onto farm squares (can_work): until bought, farm hands never
## sow one and tractors never harvest one (the player still can by hand).
const PLANT_PERMIT := UpgradeDesk.PLANT_PERMIT
const HARVEST_LICENCE := "estate_licence"
## The CH2 node that lets farm hands clear a rotten square (and sow the seed they carry in it).
const COMPOST := "compost_detail"
## The CH2 node under ONE IN, ONE OUT: every hand pull of a farm square puts one seed back, not
## only the last one that empties it (harvest).
const FARM_REPLANT := "farm_replant"
## The CH2 node (shown once a farm is owned) that lets the box give out a handful: carry() seeds at
## once, TRAY_SEEDS or a farm square's beds if more; one drop plants them all (plant_handful).
const SEED_TRAY := "seed_tray"
const TRAY_SEEDS := 3
## A hand harvest's readout: "+N" rising POP_RISE px over POP_TIME s from the square.
const POP_TIME := 1.1
const POP_RISE := 60.0
## Seeds the uncle leaves you, and the seed packs under the box: [seeds, dollars].
const START_SEEDS := 10
const SEED_PACKS := [[10, 50], [50, 220]]
## The desk card that adds the AUTO SEED switch (auto_seed).
const AUTO_CARD := "standing_seed_order"
## Clearing a plot: the first costs PLOT_PRICE, each next PLOT_STEP times more ($300 up to ~$11k for
## the 18th; user 2026-12-09: twice the old $150 start). The last six are set by hand (user 2026-12-18,
## LATE_PLOT_PRICES) and wait for chapter 3's purse cards (the cash card, then the TREASURY nodes).
const PLOT_PRICE := 300
const PLOT_STEP := 1.32
const LATE_PLOT_PRICES := [300000, 500000, 700000, 1000000, 2500000, 5000000]
## Workers at speed 1.0 (save.farm_hand_speed / farm_tractor_speed multiply both walking and work):
## a farm hand walks HAND_SPEED px/s across the 1512 px screen (a square is ~157 px apart, the field
## ~5 s to the far corner) and plants for HAND_WORK s; a tractor drives TRACTOR_SPEED px/s and
## harvests for TRACTOR_WORK s.
const HAND_SPEED := 160.0
const HAND_WORK := 1.5
const TRACTOR_SPEED := 220.0
const TRACTOR_WORK := 2.0
## A tractor stays this many times TRACTOR_WORK on a farm square, loading its batches evenly over it.
const FARM_STAY := 3.0
## No seeds to plant: the SEEDS count and box blink red for SEED_BLINK seconds, BLINK_RATE blinks a second.
const SEED_BLINK := 0.8
const BLINK_RATE := 5.0
## Every warning on the hint line (_warn: no seeds or money, storage full, a wrong click) shakes it: SHAKE_TIME s, SHAKE_PX px
## at most, SHAKE_HZ swings a second, dying away.
const SHAKE_TIME := 0.45
const SHAKE_PX := 9.0
const SHAKE_HZ := 9.0
const DENIED_RED := Color(1, 0.25, 0.2)
## The desk card that adds the status row.
const STATUS_CARD := "farm_readout"
## ORBITAL ALLOTMENTS (chapter 4's desk card, user 2026-12-06): every body the survey has turned to
## cabbage (save.bodies_converted: planet, star or cluster) raises the farm yield by ALLOT_RATE
## (×SurveyTree.STEP.allot per ALLOTMENT YIELD step). tools/survey_sim.py sets it.
const ALLOT_CARD := "allotments"
const ALLOT_RATE := 0.01
## Cursors over the screen: a pointer on what is clicked (the next locked square, the pack buttons
## in the scene), an open hand on what can be picked up or pulled (the seed box, a ripe cabbage), a
## closed one while holding a seed or pulling. FarmTv skins the three shapes with glove images.
const POINT := Input.CURSOR_POINTING_HAND
const OPEN_HAND := Input.CURSOR_CAN_DROP
const GRAB := Input.CURSOR_DRAG
## A ripe cabbage pops out once dragged PULL_DISTANCE px from where it was grabbed; until then it
## strains toward the mouse, at most STRAIN px, stretched by up to STRETCH. Let go sooner (or with
## storage full) it springs back in SNAP_TIME.
const PULL_DISTANCE := 70.0
const STRAIN := 20.0
const STRETCH := 0.22
const SNAP_TIME := 0.25
## The pop: BURST_BITS bits of leaf and soil fly for BURST_TIME s.
const BURST_BITS := 16
const BURST_TIME := 0.5
## A seed let go off an empty square flies back into the box in SEED_BACK s.
const SEED_BACK := 0.22
## A sprout's stages over grow_time, one string per line, in the screen font at growing sizes.
## The squares' pixel sprites (assets/sprites/farm/, PIXEL px SVGs made by tools/make_farm_sprites.py),
## drawn at a whole multiple of their size with the scene's nearest filter: bare soil (a variant per
## square, soil_variant), the growth STAGES from seed to young head, and the ripe cabbage.
const PIXEL := 16
## The most of a square's width its sprites take (whole pixels round it down a little).
const SPRITE_FILL := 0.8
## The seed box: a pixel crate (32x12) with a pile of seeds on it (32x8, three sizes), drawn at
## SEED_SCALE screen px per pixel (the squares' 7), the count on its label in CRATE_INK. The pile
## is small under PILE_SOME seeds and full from PILE_LOTS.
const Events := preload("res://globalScripts/game_events.gd")
const SEED_CRATE: Texture2D = preload("res://assets/sprites/farm/seed_crate.svg")
const SEED_PILES: Array[Texture2D] = [preload("res://assets/sprites/farm/seed_pile_1.svg"),
		preload("res://assets/sprites/farm/seed_pile_2.svg"), preload("res://assets/sprites/farm/seed_pile_3.svg")]
const SEED_SCALE := 7.0
const SEED_SPRITE: Texture2D = preload("res://assets/sprites/farm/seed.svg")
const CRATE_INK := Color(0.1, 0.11, 0.1)
const PILE_SOME := 10
const PILE_LOTS := 50
const SOILS: Array[Texture2D] = [preload("res://assets/sprites/farm/soil_0.svg"),
		preload("res://assets/sprites/farm/soil_1.svg"), preload("res://assets/sprites/farm/soil_2.svg")]
const STAGES: Array[Texture2D] = [preload("res://assets/sprites/farm/stage_0.svg"),
		preload("res://assets/sprites/farm/stage_1.svg"), preload("res://assets/sprites/farm/stage_2.svg"),
		preload("res://assets/sprites/farm/stage_3.svg"), preload("res://assets/sprites/farm/stage_4.svg")]
const CABBAGE_SPRITE: Texture2D = preload("res://assets/sprites/farm/cabbage.svg")
const CABBAGE_GOLD: Texture2D = preload("res://assets/sprites/farm/cabbage_gold.svg")
const CABBAGE_ROTTEN: Texture2D = preload("res://assets/sprites/farm/cabbage_rotten.svg")
## Farm squares (chapter 3: one per farm owned, save.farm_squares, placed by the player on a cleared
## square of their choice, the crop on it kept): the same states in farm sprites. The buildings and
## fence are in FARM_SOILS only; the crop sprites (six small heads) are drawn over them.
const FARM_SOILS: Array[Texture2D] = [preload("res://assets/sprites/farm/farm_soil_0.svg"),
		preload("res://assets/sprites/farm/farm_soil_1.svg"), preload("res://assets/sprites/farm/farm_soil_2.svg")]
const FARM_STAGES: Array[Texture2D] = [preload("res://assets/sprites/farm/farm_stage_0.svg"),
		preload("res://assets/sprites/farm/farm_stage_1.svg"), preload("res://assets/sprites/farm/farm_stage_2.svg"),
		preload("res://assets/sprites/farm/farm_stage_3.svg"), preload("res://assets/sprites/farm/farm_stage_4.svg")]
const FARM_CABBAGE: Texture2D = preload("res://assets/sprites/farm/farm_cabbage.svg")
const FARM_CABBAGE_GOLD: Texture2D = preload("res://assets/sprites/farm/farm_cabbage_gold.svg")
const FARM_CABBAGE_ROTTEN: Texture2D = preload("res://assets/sprites/farm/farm_cabbage_rotten.svg")
## While a farm waits for its square (choosing): a big green arrow over every square that can take
## it, ARROW_PIXEL screen px per sprite pixel, swapping frames (rest / 2 px lower and brighter)
## ARROW_HZ times a second, its tip (resting, sprite row ARROW_TIP) ARROW_DIP px into the square. A farm placed: the square flashes
## and its frame stamps in from STAMP_GROW px out over STAMP_TIME s; the last one sends the other
## arrows up and away over the same time.
const ARROWS: Array[Texture2D] = [preload("res://assets/sprites/farm/arrow_0.svg"), preload("res://assets/sprites/farm/arrow_1.svg")]
const ARROW_PIXEL := 3.0
const ARROW_HZ := 3.0
const ARROW_DIP := 30.0
const ARROW_TIP := 14
const STAMP_TIME := 0.45
const STAMP_GROW := 24.0
## A farm square's seed count (seed_label): its font size on the glass.
const COUNT_SIZE := 24
## A ripe square's "xN" is RIPE_SIZE big in its top right, RIPE_PAD px off the edge and the seed plate.
const RIPE_SIZE := 22
const RIPE_PAD := 8.0
## The burst's soil bits.
const SOIL_INK := Color(0.52, 0.51, 0.44)
## A field bought (a plot cleared, _cleared): it arrives like a survey printout. Its outline traces
## itself round over OUTLINE_TIME s, then the soil prints in line by line under a print head (PRINT_AT
## to PRINT_AT + PRINT_TIME, in PRINT_ROW px rows) and the frame stamps shut. From TRACE_AT a signal
## runs along the gap to the next locked square over TRACE_TIME s and that square powers on: its
## frame and CLEAR A PLOT flicker in (DigitalReadout.FLICKER). A seed pack's seeds roll up on the
## SEEDS count over ROLL_TIME s. All cosmetic: the save changed at the click. A farm placed (_farm_placed) prints its
## sprite in the same way under its stamp.
const OUTLINE_TIME := 0.16
const PRINT_AT := 0.1
const PRINT_TIME := 0.32
const PRINT_ROW := 7.0
const TRACE_AT := 0.34
const TRACE_TIME := 0.4
const ROLL_TIME := 0.35
## A refused buy (no money, out of order): the square or pack shakes REFUSE_PX px side to side,
## REFUSE_HZ swings a second, dying away linearly over REFUSE_TIME s, its price in red ink.
const REFUSE_TIME := 0.2
const REFUSE_PX := 4.0
const REFUSE_HZ := 12.5
## The next plot's hover glow: up in HOVER_IN s, down in HOVER_OUT s.
const HOVER_IN := 0.1
const HOVER_OUT := 0.14
## A square turning ripe (seen on the screen): its frame glows a little toward PHOSPHOR (RIPE_FLASH of
## the way) and fades back over RIPE_FLASH_TIME s; the cabbage settles from RIPE_FROM to full size
## over RIPE_SETTLE s. Kept faint and short: ripening is frequent. Silent.
const RIPE_FLASH := 0.35
const RIPE_FLASH_TIME := 0.2
const RIPE_FROM := 0.9
const RIPE_SETTLE := 0.12
## A square rotting (seen on the screen): its ripe cabbage drains toward DIM in ROT_STEPS hard steps
## over ROT_TIME s, then the rotten sprite stands.
const ROT_TIME := 0.4
const ROT_STEPS := 3

const GLASS := Color(0.05, 0.07, 0.06)
const PHOSPHOR := Color(0.88, 0.94, 0.89)
const DIM := Color(0.62, 0.68, 0.63)
const LINE := Color(0.34, 0.4, 0.37)
const SOIL := Color(0.22, 0.21, 0.18)
const SOIL_HI := Color(0.3, 0.29, 0.24)
## The workers' pixel sprites: the farm hand's glove open (walking empty), carrying seeds, pressing
## one in, at WORKER_PIXEL screen px per pixel; the tractor facing right and left, two wheel frames
## each, at TRACTOR_PIXEL. The frame changes every WALK_STEP px moved (wheels turn, the glove bobs).
const HAND_OPEN: Texture2D = preload("res://assets/sprites/farm/hand_open.svg")
const HAND_CARRY: Texture2D = preload("res://assets/sprites/farm/hand_carry.svg")
const HAND_PRESS: Texture2D = preload("res://assets/sprites/farm/hand_press.svg")
const TRACTOR_SPRITES: Array[Texture2D] = [preload("res://assets/sprites/farm/tractor_right_0.svg"),
		preload("res://assets/sprites/farm/tractor_right_1.svg"), preload("res://assets/sprites/farm/tractor_left_0.svg"),
		preload("res://assets/sprites/farm/tractor_left_1.svg")]
const WORKER_PIXEL := 3.0
const TRACTOR_PIXEL := 5.0
const WALK_STEP := 16.0
## Worker slots of each kind (hands and tractors, up to 8 each since chapter 4's NUCLEAR FAMILY): a
## hut per hand in the yard's top right, rows of three, three and two (HUT_SPRITE, HUT_LIT while its
## hand is in, at HUT_PIXEL: 80 px, a tractor's size), a parking bay (BAY px, open to the field) per
## tractor in two columns of four down its left side. The AUTO SEED switch (the scene's AutoSeed, a
## lever sprite per state) sits under the huts.
const SLOTS := 8
const HUT_SPRITE: Texture2D = preload("res://assets/sprites/farm/hut.svg")
const HUT_LIT: Texture2D = preload("res://assets/sprites/farm/hut_lit.svg")
const HUT_PIXEL := 5.0
const BAY := Vector2(96, 86)
## Unbought huts and bays: drawn at this alpha.
const FAINT := 0.2
## A farm hand's target while it goes to the seed crate (squares are 0 and up, -1 is none).
const CRATE := -2
## The only saturated thing: the cabbage.
const CABBAGE := Color(0.48, 0.75, 0.26)
## Golden squares: a cold metallic gold (the one exception, like the desk lamp); rotten ones a dead brown.
const GOLD := Color(0.86, 0.76, 0.45)
const ROT := Color(0.42, 0.38, 0.3)
## A rotten square gives off stink lines (STINK_LINES) over its crop, so it reads at a glance: one
## emitter each for the first MAX_STINKS rotten squares (stink_squares), from a pool that only grows.
const STINK_LINES := preload("res://entities/components/stink_lines_2d.tscn")
const MAX_STINKS := 8
## How far above the square's centre the lines start (px; below it when negative, low on the crop).
const STINK_RISE := -14.0
## Kept ~36 px off the edges: the CRT glass warps the corners (FarmTv.WARP). The field is the left
## ~2/3 (just wide enough for its squares), the yard the rest: the workers' huts and bays in its top,
## the seed box centred at its bottom with the seed pack buttons (the scene's Packs) under it.
const FIELD := Rect2(36, 80, 940, 620)
const YARD := Rect2(992, 80, 484, 620)
const SEED_BOX := Rect2(1063, 486, 342, 140)
const GAP := 8.0


## A farm hand (plants) or a tractor (harvests) on its shift. Not saved: rebuilt from the save's
## counts, standing in the yard.
class Worker:
	var tractor: bool
	## Its place in the yard among workers of its kind (FarmScreen.home).
	var slot: int
	var pos: Vector2
	## The square it heads for or works on, CRATE (a hand fetching seeds), or -1: none, it goes home.
	var target := -1
	## Seconds of work left on `target` (0: walking).
	var busy := 0.0
	## A tractor on a farm square: seconds of work per batch (FARM_STAY shared by the batches it found).
	var batch := 0.0
	## Seeds a farm hand carries from the crate.
	var seeds := 0
	## Jobs done this trip, and whether it is walking back to the yard (shift done or nothing to do).
	var jobs := 0
	var going_home := false
	## Px moved so far (turns the wheels, bobs the glove) and whether it last moved to the left.
	var walked := 0.0
	var left := false

	func _init(is_tractor: bool, n: int) -> void:
		tractor = is_tractor
		slot = n
		pos = FarmScreen.home(is_tractor, n)


var _font := screen_font()
var _hot := -1
var _mouse := Vector2.ZERO
## A seed taken from the box follows the cursor until let go (_carry of them, SEED_TRAY); one flying back is at _fly.
var _held := false
var _carry := 1
var _flying := false
var _fly := Vector2.ZERO
## The ripe square being pulled (-1 none) and where it was grabbed; the one springing back after
## a pull let go too soon; the mouse's offset from the grab (shared by both).
var _pull := -1
var _grip := Vector2.ZERO
var _snap := -1
var _tug := Vector2.ZERO
## The pop's bits ([position, velocity, is_leaf]) and the seconds they still fly.
var _bits: Array = []
var _burst_left := 0.0
## The last hand harvest's readout: text, where it started, seconds it still shows, gold or not.
var _pop := ""
var _pop_at := Vector2.ZERO
var _pop_left := 0.0
var _pop_gold := false
## The opening hint, filled with the current grow time and yield when drawn.
const OPENING := "Drag a seed from the box on the right onto an empty square. Ripe after %d s: pull the cabbage out to harvest %d."
var _msg := OPENING
var _workers: Array[Worker] = []
@onready var _seed_buttons: Array[Button] = [$Packs/Seeds0, $Packs/Seeds1]
@onready var _auto: Button = $AutoSeed
## Seconds the SEEDS count still blinks red.
var _seed_blink := 0.0
## Seconds the hint line still shakes.
var _shake := 0.0
## The square last made a farm and seconds its stamp still shows; the squares whose arrows fly off
## (the last farm placed) and seconds they still fly; seconds the arrows have bobbed.
var _stamp := -1
var _stamp_left := 0.0
var _leaving: Array = []
var _leave_left := 0.0
var _arrow_time := 0.0
## Whether a farm was waiting at the last watched frame (the hint says so once it starts).
var _was_choosing := false
## The small number under the mouse (hover_at) and whether its explanation holds the hint line: from
## moving onto it until the next thing said (_say) or the mouse leaves it.
var _hover_key := ""
var _hovering := false
## A field just bought (_cleared): the square, the next one it powers on (-1: none, all cleared) and
## the seconds since (-1: no arrival running).
var _cleared := -1
var _cleared_next := -1
var _cleared_t := -1.0
var _powered := false
## A refused square and the seconds its shake has left; the next plot's hover glow (0..1) and its tween.
var _refused := -1
var _refuse_left := 0.0
var _glow := 0.0
var _glow_tween: Tween
var _glow_on := false
## A seed pack's refusal shake (one tween per pack) and the SEEDS count rolling up after a buy.
var _pack_tweens: Array[Tween] = [null, null]
var _seed_from := 0
var _seed_left := 0.0
## The "$" figure at the top right: rolls while the TV is watched.
var _money := RollingNumber.new()
## The ¶ Findings total left of it, in the same screen font, size and ink; rolls the same way.
var _findings := RollingNumber.new()
## Squares ripening and rotting on the screen now: square -> seconds since; and which squares were
## ripe and rotten at the last frame (to see the change).
var _ripening := {}
var _rotting := {}
var _was_ripe := PackedByteArray()
var _was_rotten := PackedByteArray()
## The stink line emitters (STINK_LINES), placed over stink_squares every watched frame.
var _stinks: Array[CPUParticles2D] = []

## Something was bought on the screen (a plot cleared, a seed pack): the set flashes its glass.
signal purchased


func _ready() -> void:
	if SaveManager.save.stamped.has("family_farm"):
		ensure(SaveManager.save)  # The first draw comes before the first _process.
	return_carried(SaveManager.save)
	_money.follow(SaveManager.save.coins, self, false)  # The first draw comes before the first _process.
	_findings.follow(SaveManager.save.findings, self, false)
	restart_overdue(SaveManager.save)
	for i in _seed_buttons.size():
		_seed_buttons[i].pressed.connect(_buy_seeds.bind(i))
	_auto.toggled.connect(_switch_auto_seed)


## Whether the farm runs (grows, its workers work): bought, and not once the ending (the gun card)
## has begun; from then on it stands still.
static func runs(save: SaveGame) -> bool:
	return save.stamped.has("family_farm") and not Events.chapter_5(save)


func _process(delta: float) -> void:
	var save := SaveManager.save
	# Only redrawn while the TV's viewport renders (the camera is off the desk) or shown on its own.
	var tv := get_viewport() as SubViewport
	var watched := tv == null or tv.render_target_update_mode != SubViewport.UPDATE_DISABLED
	_money.follow(save.coins, self, watched)
	_findings.follow(save.findings, self, watched)
	if not runs(save):
		return
	ensure(save)
	save.farm_seconds += delta
	var rotted := tick(save, delta)
	sync_workers(_workers, save)
	var golden_before := save.golden_stock
	var loading := farms_loading(_workers, save)
	work(_workers, save, delta)
	var delivered := auto_seed(save)
	_seed_blink = maxf(_seed_blink - delta, 0.0)
	_shake = maxf(_shake - delta, 0.0)
	_burst_left = maxf(_burst_left - delta, 0.0)
	_pop_left = maxf(_pop_left - delta, 0.0)
	_stamp_left = maxf(_stamp_left - delta, 0.0)
	_leave_left = maxf(_leave_left - delta, 0.0)
	_arrow_time += delta
	_step_reactions(delta)
	_turns(save, delta, watched)
	for bit: Array in _bits:
		bit[0] += bit[1] * delta
		bit[1].y += 900.0 * delta
	# The button went up where the screen didn't see it (off the glass): let go there.
	if _pull >= 0 and not is_ripe(save, _pull):
		_pull = -1  # A tractor harvested it under the cursor.
	if (_held or _pull >= 0) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_release(_mouse)
	if watched:
		if rotted > 0:
			$Rot.play()
		if save.golden_stock > golden_before:  # A tractor pulled a golden square.
			$GoldHarvest.play()
		if batch_loaded(loading, save):  # A tractor loaded a batch off a farm square.
			$Batch.play()
		if delivered > 0:  # Only heard and told while the TV is watched.
			$Buy.play()
			_say(tr("Standing order: %d seeds delivered.") % delivered)
		if choosing(save) and not _was_choosing:
			_say(tr("A farm is waiting for its field: click a square under a green arrow."))
		_was_choosing = choosing(save)
		_place_stinks(save)
		_refresh(save)
		queue_redraw()
	else:
		_held = false  # Left the TV (Esc, BACK): the seed goes back in the box, the cabbage stays.
		_pull = -1
		_hover_key = ""  # Nor is anything still pointed at: no stale hint on the way back.
		_hover_plot(false)
		_hovering = false


## Sees squares turn ripe or rotten since the last frame: while the screen is watched, each starts
## its moment (_ripening, _rotting); a running moment ages by delta and ends when done.
func _turns(save: SaveGame, delta: float, watched: bool) -> void:
	for i: int in _ripening.keys():
		_ripening[i] += delta
		if _ripening[i] >= maxf(RIPE_FLASH_TIME, RIPE_SETTLE):
			_ripening.erase(i)
	for i: int in _rotting.keys():
		_rotting[i] += delta
		if _rotting[i] >= ROT_TIME:
			_rotting.erase(i)
	var squares := mini(save.farm_plots, save.farm_growth.size())
	if _was_ripe.size() != squares:  # First frame, or a field bought: no moments for what stood there.
		_was_ripe.resize(squares)
		_was_rotten.resize(squares)
		for i in squares:
			_was_ripe[i] = int(is_ripe(save, i))
			_was_rotten[i] = int(save.farm_growth[i] == ROTTEN)
		return
	for i in squares:
		var ripe := int(is_ripe(save, i))
		var rotten := int(save.farm_growth[i] == ROTTEN)
		if watched and ripe > _was_ripe[i]:
			_ripening[i] = 0.0
		if watched and rotten > _was_rotten[i]:
			_rotting[i] = 0.0
		_was_ripe[i] = ripe
		_was_rotten[i] = rotten


## The squares that give off stink lines: the rotten open ones, the first MAX_STINKS of them.
static func stink_squares(save: SaveGame) -> Array[int]:
	var out: Array[int] = []
	for i in mini(save.farm_plots, save.farm_growth.size()):
		if save.farm_growth[i] == ROTTEN and out.size() < MAX_STINKS:
			out.append(i)
	return out


## One emitter over each of stink_squares (made as needed), the rest stopped.
func _place_stinks(save: SaveGame) -> void:
	var squares := stink_squares(save)
	while _stinks.size() < squares.size():
		_stinks.append(STINK_LINES.instantiate())
		add_child(_stinks[-1])
	for k in _stinks.size():
		var on := k < squares.size()
		if on:
			_stinks[k].position = square(squares[k]).get_center() - Vector2(0, STINK_RISE)
		if _stinks[k].emitting != on:
			_stinks[k].emitting = on
		_stinks[k].visible = on


## How far toward PHOSPHOR a ripening square's frame glows 	 s into its moment (0: not at all).
static func ripe_flash(t: float) -> float:
	return RIPE_FLASH * clampf(1.0 - t / RIPE_FLASH_TIME, 0.0, 1.0)


## The size of a ripening cabbage 	 s into its moment: RIPE_FROM settling to 1 (cubic, no overshoot).
static func ripe_scale(t: float) -> float:
	var k := clampf(t / RIPE_SETTLE, 0.0, 1.0)
	return lerpf(RIPE_FROM, 1.0, 1.0 - pow(1.0 - k, 3.0))


## How far a rotting crop has drained toward DIM 	 s into its moment, in ROT_STEPS hard steps (1: all).
static func rot_drain(t: float) -> float:
	return floorf(clampf(t / ROT_TIME, 0.0, 1.0) * ROT_STEPS) / ROT_STEPS


## The screen's terminal font: a bold monospace (the scene's theme uses it too).
static func screen_font() -> SystemFont:
	return preload("res://assets/fonts/terminal_font.tres")


## Fits save.farm_growth to the open squares (new ones empty) and hands out the uncle's seeds once.
## A farm square saved with one clock for all its seeds (save.farm_square_seeds, or before seeds were
## counted: one seed if planted) gets a clock per seed, each as far grown (and as golden) as the square was.
static func ensure(save: SaveGame) -> void:
	if save.farm_plots == 0:
		save.farm_plots = START_PLOTS
		save.farm_seeds = START_SEEDS
	while save.farm_growth.size() < save.farm_plots:
		save.farm_growth.append(EMPTY)
	while save.farm_seed_clocks.size() < save.farm_squares.size():
		var at := save.farm_seed_clocks.size()
		var i := save.farm_squares[at]
		var seeds := maxi(save.farm_square_seeds[at], 1) if at < save.farm_square_seeds.size() else 1
		_add_farm_seeds(save, i, seeds if save.farm_growth[i] >= 0.0 else 0)


## Square `i` (the next of save.farm_squares) starts its per-seed clocks with `seeds` seeds, each as
## far grown and as golden as the square is now.
static func _add_farm_seeds(save: SaveGame, i: int, seeds: int) -> void:
	var clocks := PackedFloat32Array()
	var golden := PackedByteArray()
	for k in seeds:
		clocks.append(save.farm_growth[i])
		golden.append(1 if save.farm_golden.has(i) else 0)
	save.farm_seed_clocks.append(clocks)
	save.farm_seed_golden.append(golden)


## Whether the farm (once bought) can still feed the desk: seeds to plant or a square planted.
static func feeds(save: SaveGame) -> bool:
	return save.stamped.has("family_farm") and (save.farm_seeds + save.farm_seeds_carried > 0 or Array(save.farm_growth).any(func(g: float) -> bool: return g >= 0.0))


static func grow_time(save: SaveGame) -> float:
	var base := 15.0 if save.farm_bought.has("greenhouse") else 20.0 if save.farm_bought.has("fertiliser") else GROW_TIME
	return base * save.farm_grow_mult


static func yield_of(save: SaveGame) -> int:
	return YIELD + (1 if save.farm_bought.has("irrigation") else 0)


static func seed_price(pack: int, save: SaveGame) -> int:
	var price: int = SEED_PACKS[pack][1]
	return roundi(price * 0.5) if save.farm_bought.has("seed_contract") else price


## The price of locked square `i` (cleared in order: the next is save.farm_plots).
static func plot_price_of(i: int) -> int:
	var late := i - (MAX_PLOTS - LATE_PLOT_PRICES.size())
	if late >= 0:
		return LATE_PLOT_PRICES[mini(late, LATE_PLOT_PRICES.size() - 1)]
	return roundi(PLOT_PRICE * pow(PLOT_STEP, i - START_PLOTS))


static func plot_price(save: SaveGame) -> int:
	return plot_price_of(save.farm_plots)


## Clears the next locked square with coins; false at MAX_PLOTS or too dear.
static func clear_plot(save: SaveGame) -> bool:
	var price := plot_price(save)
	if save.farm_plots >= MAX_PLOTS or save.coins < price:
		return false
	save.coins -= price
	save.farm_plots += 1
	ensure(save)
	return true


## The font size the hint line `text` fits `width` px at: 22, smaller for long (German) hints.
static func msg_size(font: Font, text: String, width: float) -> int:
	var px := 22
	while px > 14 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	return px


## How far the hint line sits off its place with `left` seconds of its shake to go: a side to side
## swing that dies away, 0 once it is over.
static func shake_offset(left: float) -> float:
	if left <= 0.0:
		return 0.0
	return sin((SHAKE_TIME - left) * TAU * SHAKE_HZ) * SHAKE_PX * left / SHAKE_TIME


## Whether the SEEDS count shows red with `left` seconds of its blink to go (on and off BLINK_RATE times a second).
static func blink_on(left: float) -> bool:
	return left > 0.0 and fmod(left * BLINK_RATE, 1.0) < 0.5


static func is_ripe(save: SaveGame, i: int) -> bool:
	return save.farm_growth[i] >= grow_time(save)


## Every planted square (a farm square's every seed) grows by `delta` seconds, up to ripe. Once the
## overripe event is on it keeps counting past ripe, and save.rot_after s after ripe it rots (no longer
## golden; a farm square by its oldest batch, all its seeds lost). Returns how many rotted.
static func tick(save: SaveGame, delta: float) -> int:
	var rotted := 0
	var ripe := grow_time(save)
	for i in save.farm_growth.size():
		if save.farm_growth[i] < 0.0:
			continue
		var at := _farm_at(save, i)
		if at >= 0:  # The same step for each seed as for the square (its oldest) below.
			var clocks := save.farm_seed_clocks[at]
			for k in clocks.size():
				clocks[k] = clocks[k] + delta if save.overripe else minf(clocks[k] + delta, ripe)
			save.farm_seed_clocks[at] = clocks
		if not save.overripe:
			save.farm_growth[i] = minf(save.farm_growth[i] + delta, ripe)
			continue
		save.farm_growth[i] += delta
		if save.farm_growth[i] >= ripe + save.rot_after:
			save.farm_growth[i] = ROTTEN
			save.farm_rotted += 1
			rotted += 1
			_ungild(save, i)
			if at >= 0:
				save.farm_seed_clocks[at] = PackedFloat32Array()
				save.farm_seed_golden[at] = PackedByteArray()
	return rotted


## Plants a seed from the crate in square `i`; false if it can't take one (can_sow) or there are no seeds.
static func plant(save: SaveGame, i: int, roll := randf()) -> bool:
	if save.farm_seeds <= 0 or not sow(save, i, roll):
		return false
	save.farm_seeds -= 1
	return true


## Seeds one press on the box picks up: 1, with CH2's SEED_TRAY TRAY_SEEDS (a farm square's beds if
## more, so one drop fills it).
static func carry(save: SaveGame) -> int:
	return maxi(TRAY_SEEDS, save.farm_slots) if save.farm_bought.has(SEED_TRAY) else 1


## Plants up to `count` seeds from the crate dropped on square `i`: it first (a farm square until its
## beds are full), then the nearest open squares that take one. Nothing if `i` takes none. Returns
## how many were planted.
static func plant_handful(save: SaveGame, i: int, count: int) -> int:
	if i < 0 or i >= save.farm_plots or not can_sow(save, i):
		return 0
	var at := square(i).get_center()
	var near := range(save.farm_plots)
	near.sort_custom(func(a: int, b: int) -> bool: return square(a).get_center().distance_to(at) < square(b).get_center().distance_to(at))
	var planted := 0
	for k: int in near:
		while planted < count and plant(save, k):
			planted += 1
	return planted


## Puts a seed already in hand (a farm hand's) into square `i`; false if it can't take one (can_sow).
## It grows from now on its own clock, slowing no other. With the golden card stamped it grows golden
## when `roll` (0..1) is under save.golden_chance: every seed on its own, on a farm square only once
## CH2's FARM_GOLD is bought (seeds already golden stay golden).
static func sow(save: SaveGame, i: int, roll := randf()) -> bool:
	if not can_sow(save, i):
		return false
	var gold := save.stamped.has("golden_cabbage") and roll < save.golden_chance \
			and (not is_farm(save, i) or save.farm_bought.has(FARM_GOLD))
	var at := _farm_at(save, i)
	if at >= 0:
		var clocks := save.farm_seed_clocks[at]
		var golden := save.farm_seed_golden[at]
		clocks.append(0.0)
		golden.append(1 if gold else 0)
		save.farm_seed_clocks[at] = clocks
		save.farm_seed_golden[at] = golden
		_sync(save, i)
		return true
	save.farm_growth[i] = 0.0
	if gold and not save.farm_golden.has(i):
		save.farm_golden.append(i)
	return true


## Seeds square `i` holds at most: save.farm_slots on a farm square, one on a plain one.
static func slots_of(save: SaveGame, i: int) -> int:
	return maxi(save.farm_slots, 1) if is_farm(save, i) else 1


## Where farm square `i`'s seeds are in save.farm_seed_clocks / farm_seed_golden (-1: a plain square).
static func _farm_at(save: SaveGame, i: int) -> int:
	var at := save.farm_squares.find(i)
	return at if at < save.farm_seed_clocks.size() else -1


## Farm square `i` shows its oldest seed (the seeds lie oldest first): save.farm_growth holds that
## seed's clock (EMPTY with no seed) and save.farm_golden whether it is golden.
static func _sync(save: SaveGame, i: int) -> void:
	var at := _farm_at(save, i)
	if at < 0:
		return
	var clocks := save.farm_seed_clocks[at]
	save.farm_growth[i] = EMPTY if clocks.is_empty() else clocks[0]
	_ungild(save, i)
	if not clocks.is_empty() and save.farm_seed_golden[at][0] == 1:
		save.farm_golden.append(i)


## Seeds growing (or ripe) in square `i`: a farm square's count, one on a planted plain square.
static func seeds_in(save: SaveGame, i: int) -> int:
	var at := _farm_at(save, i)
	if at >= 0:
		return save.farm_seed_clocks[at].size()
	return 1 if save.farm_growth[i] >= 0.0 else 0


## Ripe batches waiting in square `i`: a farm square's ripe seeds, one on a ripe plain square.
static func ripe_in(save: SaveGame, i: int) -> int:
	var ripe := grow_time(save)
	var at := _farm_at(save, i)
	if at < 0:
		return 1 if save.farm_growth[i] >= ripe else 0
	var n := 0
	for c in save.farm_seed_clocks[at]:
		n += 1 if c >= ripe else 0
	return n


## Seconds grown of square `i`'s most advanced seed that is still growing (-1: none is).
static func growing_in(save: SaveGame, i: int) -> float:
	var ripe := grow_time(save)
	var at := _farm_at(save, i)
	if at < 0:
		return save.farm_growth[i] if save.farm_growth[i] >= 0.0 and save.farm_growth[i] < ripe else -1.0
	for c in save.farm_seed_clocks[at]:
		if c < ripe:
			return c
	return -1.0


## Whether square `i` takes a seed now: it is empty, or a farm square with a slot free (whatever its
## other seeds are doing, ripe ones included; not while it is rotten).
static func can_sow(save: SaveGame, i: int) -> bool:
	if save.farm_growth[i] == EMPTY:
		return true
	return _farm_at(save, i) >= 0 and save.farm_growth[i] >= 0.0 and seeds_in(save, i) < slots_of(save, i)


## A farm square's count on the glass: "planted/slots" ("1/2"), with ripe batches waiting
## "ripe/planted/slots" ("1/2/4": one ripe of two planted in four slots); it counts down as its
## batches are harvested. "" on a plain square.
static func seed_label(save: SaveGame, i: int) -> String:
	if not is_farm(save, i):
		return ""
	var ripe := ripe_in(save, i)
	return ("%d/" % ripe if ripe > 0 else "") + "%d/%d" % [seeds_in(save, i), slots_of(save, i)]


## Square `i` is no longer golden.
static func _ungild(save: SaveGame, i: int) -> void:
	var at := save.farm_golden.find(i)
	if at >= 0:
		save.farm_golden.remove_at(at)


static func is_golden(save: SaveGame, i: int) -> bool:
	return save.farm_golden.has(i)


## A rotten square `i` is cleared (empty again, no crop); false if it isn't rotten.
static func clear_rot(save: SaveGame, i: int) -> bool:
	if save.farm_growth[i] != ROTTEN:
		return false
	save.farm_growth[i] = EMPTY
	return true


## Units one harvest of square `i` gives (one batch: one seed's crop): yield_of, times hand_factor when pulled `by_hand` with
## GREEN THUMB, times save.farm_square_mult on a farm square (-1: a plain square).
static func harvest_yield(save: SaveGame, by_hand := false, i := -1) -> int:
	var units := float(yield_of(save))
	if by_hand and save.stamped.has(THUMB_CARD):
		units *= hand_factor(save, i)
	if is_farm(save, i):
		units *= save.farm_square_mult
	return roundi(units * (1.0 + allotment_bonus(save)))


## ORBITAL ALLOTMENTS' share on top of every harvest (0.3 = +30%): ALLOT_RATE per body converted
## (save.bodies_converted), the rate ×1.6 per ALLOTMENT YIELD step; 0 before the card.
static func allotment_bonus(save: SaveGame) -> float:
	if not save.stamped.has(ALLOT_CARD):
		return 0.0
	return ALLOT_RATE * SurveyTree.mult(save, "allot") * save.bodies_converted


## The status row's ORBITAL ALLOTMENTS line: "UNIVERSE YIELD +30%".
static func universe_yield_text(save: SaveGame) -> String:
	return TranslationServer.translate("UNIVERSE YIELD +%d%%") % roundi(allotment_bonus(save) * 100.0)


## GREEN THUMB's multiplier on square `i`: save.hand_yield on a plain square; on a farm square only
## save.farm_hand_share of its bonus counts (0: ×1; CH2's chain under GREEN THUMB raises the share).
static func hand_factor(save: SaveGame, i := -1) -> float:
	if not is_farm(save, i):
		return save.hand_yield
	return 1.0 + (save.hand_yield - 1.0) * save.farm_hand_share


## A multiplier as the screen writes it: "2", "1.5", "1.25".
static func times(f: float) -> String:
	return str(roundi(f)) if is_equal_approx(f, roundf(f)) else Num.dec(f, 2)


static func is_farm(save: SaveGame, i: int) -> bool:
	return save.farm_squares.has(i)


## A farm is owned that has no square yet: CH1 waits for the player to choose one (arrows).
static func choosing(save: SaveGame) -> bool:
	return save.farms_owned.size() > save.farm_squares.size()


## Whether square `i` gets an arrow and takes the waiting farm when clicked: one is waiting, and `i` is
## a cleared square that is not a farm yet (whatever grows on it).
static func can_become_farm(save: SaveGame, i: int) -> bool:
	return choosing(save) and i >= 0 and i < save.farm_plots and not is_farm(save, i)


## The waiting farm goes on square `i`: it is a farm square from now on, its crop and growth as they
## were. False (nothing changes) if it can't take one.
static func place_farm(save: SaveGame, i: int) -> bool:
	if not can_become_farm(save, i):
		return false
	ensure(save)  # Earlier farm squares have their clocks before this one's are added.
	_add_farm_seeds(save, i, 1 if save.farm_growth[i] >= 0.0 else 0)
	save.farm_squares.append(i)
	return true


## Harvests one batch of square `i` (one seed's crop: a plain square's all, a farm square's oldest) if
## ripe and its cabbages fit under save.storage_cap: they go into stock
## (into save.golden_stock too from a golden batch). Returns how many (0 if not ripe or storage is
## full; the square stays ripe). A farm square's other seeds stay and keep growing. Pulled `by_hand` (the player's pull, never a
## tractor) it yields harvest_yield, and with hand_replant a seed from the crate goes straight back in (a farm
## square only on the pull that empties it, or on every pull with FARM_REPLANT).
## The first harvest records its farm_seconds
## (save.farm_first_harvest).
static func harvest(save: SaveGame, i: int, by_hand := false) -> int:
	if save.farm_growth[i] < 0.0 or not is_ripe(save, i) or not storage_room(save, by_hand, i):
		return 0
	var units := harvest_yield(save, by_hand, i)
	save.stock += units
	if is_golden(save, i):
		save.golden_stock += units
	var at := _farm_at(save, i)
	if at >= 0:  # The oldest seed leaves; the square shows the next.
		var clocks := save.farm_seed_clocks[at]
		var golden := save.farm_seed_golden[at]
		clocks.remove_at(0)
		golden.remove_at(0)
		save.farm_seed_clocks[at] = clocks
		save.farm_seed_golden[at] = golden
		_sync(save, i)
	else:
		save.farm_growth[i] = EMPTY
		_ungild(save, i)
	save.farm_harvests += 1
	if by_hand:
		save.hand_harvested += units
	else:
		save.tractor_harvested += units
	if save.farm_first_harvest < 0.0:
		save.farm_first_harvest = save.farm_seconds
	# A farm square: one seed back on the pull that empties it, or on every pull with FARM_REPLANT.
	var replant := at < 0 or save.farm_bought.has(FARM_REPLANT) or save.farm_seed_clocks[at].is_empty()
	if by_hand and save.hand_replant > 0 and replant and plant(save, i):
		save.hand_planted += 1
	return units


## Whether one more batch (of square `i`, pulled `by_hand` or not) fits in storage, all of it.
static func storage_room(save: SaveGame, by_hand := false, i := -1) -> bool:
	return save.stock + harvest_yield(save, by_hand, i) <= save.storage_cap


## Whether a worker could do its job on open square `i` now: a farm hand plants an empty square
## or a farm square with a slot free (with a seed it carries), a tractor harvests a ripe one (a farm
## square as soon as one of its batches is ripe; with storage room for a batch). Farm squares only
## with CH2's PLANT_PERMIT (hands) / HARVEST_LICENCE (tractors); with COMPOST a hand also takes a
## rotten square (clears it and sows there, _finish).
static func can_work(save: SaveGame, tractor: bool, i: int) -> bool:
	if is_farm(save, i) and not save.farm_bought.has(HARVEST_LICENCE if tractor else PLANT_PERMIT):
		return false
	if tractor:
		return save.farm_growth[i] >= 0.0 and is_ripe(save, i) and storage_room(save, false, i)
	return can_sow(save, i) or (save.farm_growth[i] == ROTTEN and save.farm_bought.has(COMPOST))


## The square a worker heads for next (-1: no job anywhere, it goes home and waits). Route 0: any
## open square at random, checked only on arrival (wasted trips). Route 1: one it can work on that no
## other worker of its kind (`taken`) heads for. Route 2: as 1, farm squares before plain ones.
static func target_for(save: SaveGame, tractor: bool, route: int, taken: Array) -> int:
	var open := range(save.farm_plots).filter(func(i: int) -> bool: return can_work(save, tractor, i) and not (route >= 1 and taken.has(i)))
	if open.is_empty():
		return -1
	if route == 0:
		return randi() % save.farm_plots
	var farms := open.filter(func(i: int) -> bool: return route >= 2 and is_farm(save, i))
	return (open if farms.is_empty() else farms).pick_random()


## Jobs a worker does on the lot before it walks back to the yard (at least 1).
static func shift(save: SaveGame, tractor: bool) -> int:
	return maxi(1, save.farm_tractor_shift if tractor else save.farm_hand_shift)


## Where worker number `n` waits between trips: a tractor in its parking bay, a farm hand inside its
## hut (at the door).
static func home(tractor: bool, n: int) -> Vector2:
	if tractor:
		return bay_rect(n).get_center()
	return hut_rect(n).position + Vector2(10, 12.5) * HUT_PIXEL


## Tractor `n`'s parking bay down the yard's left side under its YARD heading: bays 0-3 stacked in
## the first column, 4-7 in the second.
static func bay_rect(n: int) -> Rect2:
	return Rect2(YARD.position + Vector2(10 + floori(n / 4.0) * (BAY.x + 6), 34 + n % 4 * (BAY.y + 4)), BAY)


## Farm hand `n`'s hut in the yard's top right: huts 0-2 in a row, 3-5 under them, 6 and 7 centred
## under those.
static func hut_rect(n: int) -> Rect2:
	var at := Vector2(220 + n % 3 * 88, 26 + floori(n / 3.0) * 82) if n < 6 else Vector2(264 + (n - 6) * 88, 190)
	return Rect2(YARD.position + at, HUT_SPRITE.get_size() * HUT_PIXEL)


## Worker `w` is a farm hand back inside its hut (not drawn; its window is lit).
static func indoors(w: Worker) -> bool:
	return not w.tractor and w.busy <= 0.0 and w.pos == home(false, w.slot)


## Where a farm hand takes its seeds: on the crate's pile.
static func crate_spot() -> Vector2:
	return pile_rect().get_center()


## Seeds the farm hands were carrying when the game last saved (workers aren't saved) go back into
## the crate: called once as the screen comes up, before any worker exists.
static func return_carried(save: SaveGame) -> void:
	save.farm_seeds += maxi(save.farm_seeds_carried, 0)
	save.farm_seeds_carried = 0


## A loaded square already past its rot time (a save from when ripe squares waited 10 min) starts its
## wait again from now instead of rotting at once: called once as the screen comes up.
static func restart_overdue(save: SaveGame) -> void:
	var ripe := grow_time(save)
	for i in save.farm_growth.size():
		if save.farm_growth[i] >= ripe + save.rot_after:
			save.farm_growth[i] = ripe
	for at in save.farm_seed_clocks.size():
		var clocks := save.farm_seed_clocks[at]
		for k in clocks.size():
			if clocks[k] >= ripe + save.rot_after:
				clocks[k] = ripe
		save.farm_seed_clocks[at] = clocks


## Adds or removes workers until there are save.farm_hands farm hands and save.farm_tractors tractors
## (a hand sent away puts its seeds back in the crate).
static func sync_workers(workers: Array[Worker], save: SaveGame) -> void:
	for tractor: bool in [false, true]:
		var want := save.farm_tractors if tractor else save.farm_hands
		var mine := workers.filter(func(w: Worker) -> bool: return w.tractor == tractor)
		for n in range(mine.size(), want):
			workers.append(Worker.new(tractor, n))
		for n in range(want, mine.size()):
			save.farm_seeds += mine[n].seeds
			save.farm_seeds_carried -= mine[n].seeds
			workers.erase(mine[n])


## What worker `w` heads for next (a square, CRATE or -1). A farm hand without seeds goes to the
## crate, but only while it has seeds and an empty square waits; one with seeds picks a square.
static func next_job(w: Worker, workers: Array[Worker], save: SaveGame) -> int:
	var taken := workers.filter(func(o: Worker) -> bool: return o != w and o.tractor == w.tractor).map(func(o: Worker) -> int: return o.target)
	if not w.tractor and w.seeds == 0:
		return CRATE if save.farm_seeds > 0 and target_for(save, false, 1, taken) >= 0 else -1
	return target_for(save, w.tractor, save.farm_tractor_route if w.tractor else save.farm_hand_route, taken)


## Where worker `w` walks to: its square, the crate, or its spot in the yard.
static func goal_of(w: Worker) -> Vector2:
	if w.going_home or w.target == -1:
		return home(w.tractor, w.slot)
	return crate_spot() if w.target == CRATE else square(w.target).get_center()


## Moves every worker `delta` seconds on. A shift: from the yard a farm hand walks to the crate and
## takes up to shift() seeds (none there: it waits in the yard), then plants them one empty square
## after another (HAND_WORK each); a tractor drives to ripe squares and harvests them (TRACTOR_WORK
## each; storage full: it waits in the yard). After shift() jobs, or out of seeds, it walks back to
## the yard (unplanted seeds go back in the crate) and sets out again. A square it can't work on
## when it gets there (a wasted trip, or someone was quicker) sends it on to the next.
static func work(workers: Array[Worker], save: SaveGame, delta: float) -> void:
	for w in workers:
		var mult := save.farm_tractor_speed if w.tractor else save.farm_hand_speed
		if w.busy > 0.0:
			w.busy -= delta * mult
			if w.busy <= 0.0:
				_finish(w, save)
			continue
		if not w.going_home and w.target == -1:
			w.target = next_job(w, workers, save)
		var goal := goal_of(w)
		var step := (TRACTOR_SPEED if w.tractor else HAND_SPEED) * mult * delta
		if not is_equal_approx(goal.x, w.pos.x):
			w.left = goal.x < w.pos.x
		w.walked += minf(step, w.pos.distance_to(goal))
		w.pos = w.pos.move_toward(goal, step)
		if w.pos != goal:
			continue
		if w.going_home or w.target == -1:  # In the yard: the trip is over.
			w.going_home = false
			w.jobs = 0
			save.farm_seeds += w.seeds
			save.farm_seeds_carried -= w.seeds
			w.seeds = 0
		elif w.target == CRATE:
			w.seeds = mini(shift(save, false), save.farm_seeds)
			save.farm_seeds -= w.seeds
			save.farm_seeds_carried += w.seeds
			w.target = -1
			w.going_home = w.seeds == 0
		elif can_work(save, w.tractor, w.target):
			w.batch = stay(save, w.target)
			w.busy = w.batch if w.tractor else HAND_WORK
		else:
			w.target = -1


## The farm squares a tractor is loading right now, each with the seeds on it (before work(): batch_loaded).
static func farms_loading(workers: Array[Worker], save: SaveGame) -> Dictionary:
	var loading := {}
	for w in workers:
		if w.tractor and w.busy > 0.0 and w.target >= 0 and is_farm(save, w.target):
			loading[w.target] = seeds_in(save, w.target)
	return loading


## Whether a tractor took a batch off one of the farm squares in `loading` (farms_loading) since.
static func batch_loaded(loading: Dictionary, save: SaveGame) -> bool:
	for i: int in loading:
		if seeds_in(save, i) < loading[i]:
			return true
	return false


## Whether a seed put on square `i` goes onto a farm square that already holds one.
static func stacks(save: SaveGame, i: int) -> bool:
	return i < save.farm_plots and is_farm(save, i) and seeds_in(save, i) > 0


## Seconds of work a tractor needs per batch on square `i`: TRACTOR_WORK on a plain square; on a
## farm square FARM_STAY times that, shared by the batches ripe as it pulls up (so a farm takes
## FARM_STAY times as long however many are ripe, its cabbages coming in batch by batch; one that
## ripens while it is there is loaded too, at the same pace).
static func stay(save: SaveGame, i: int) -> float:
	return TRACTOR_WORK * FARM_STAY / maxi(ripe_in(save, i), 1) if is_farm(save, i) else TRACTOR_WORK


## Worker `w`'s job on its square is done: plant or harvest it (a tractor on a farm square: one
## batch, and it stays for the next while one is left and fits), then on to the next or home.
static func _finish(w: Worker, save: SaveGame) -> void:
	if not w.tractor and save.farm_bought.has(COMPOST):
		clear_rot(save, w.target)
	var done := harvest(save, w.target) > 0 if w.tractor else sow(save, w.target)
	if done and w.tractor and can_work(save, true, w.target):
		w.busy = w.batch
		return
	if done and not w.tractor:
		save.farm_hand_planted += 1
	if done:
		w.jobs += 1
		if not w.tractor:
			w.seeds -= 1
			save.farm_seeds_carried -= 1
	w.target = -1
	w.going_home = w.jobs >= shift(save, w.tractor) or (not w.tractor and w.seeds == 0)


## Which of a worker's two frames shows after it moved `walked` px.
static func worker_frame(walked: float) -> int:
	return floori(walked / WALK_STEP) % 2


## Square `i` on the field: COLUMNS wide, centred in FIELD.
static func square(i: int) -> Rect2:
	var rows := ceili(float(MAX_PLOTS) / COLUMNS)
	var side := minf((FIELD.size.x - GAP * (COLUMNS - 1)) / COLUMNS, (FIELD.size.y - GAP * (rows - 1)) / rows)
	var corner := FIELD.position + (FIELD.size - Vector2(COLUMNS, rows) * side - Vector2(COLUMNS - 1, rows - 1) * GAP) * 0.5
	return Rect2(corner + Vector2(i % COLUMNS, floorf(i / float(COLUMNS))) * (side + GAP), Vector2(side, side))


## The square under `point`, or -1.
static func square_at(point: Vector2) -> int:
	for i in MAX_PLOTS:
		if square(i).has_point(point):
			return i
	return -1


## Whether the status row along the top shows: only once STATUS_CARD is stamped.
static func status_shown(save: SaveGame) -> bool:
	return save.stamped.has(STATUS_CARD)


## The status row's cabbage count: "CABBAGES 120/500".
static func stock_text(save: SaveGame) -> String:
	return TranslationServer.translate("CABBAGES %s/%s") % [Num.text(save.stock), Num.text(save.storage_cap)]


## The status row's Findings total, left of the money: "¶1.2K".
static func findings_text(findings: int) -> String:
	return "¶%s" % Num.text(findings)


## The status row's money, written as every price on the set: "$1.2K".
static func money_text(money: int) -> String:
	return "$%s" % Num.text(money)


## The free stretch of the status row (x from, x to), between the seeds and cabbages on the left and
## the ¶ figure and money on the right, three spaces kept from each; all printed in `face` at 32.
## UNIVERSE YIELD is shrunk into it.
static func yield_gap(save: SaveGame, face: Font, money: int, findings: int) -> Vector2:
	var gap := face.get_string_size("   ", HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	var seeds := TranslationServer.translate("SEEDS %d") % save.farm_seeds
	var left := 36.0 + face.get_string_size(seeds, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + gap \
			+ face.get_string_size(stock_text(save), HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + gap
	var right := SIZE.x - 36 - face.get_string_size(money_text(money), HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x - gap \
			- face.get_string_size(findings_text(findings), HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x - gap
	return Vector2(left, right)


## The STAGES sprite of a square grown `grown` of `ripe` seconds: 0 just planted, the last near ripe.
static func growth_stage(grown: float, ripe: float) -> int:
	return clampi(floori(grown / ripe * STAGES.size()), 0, STAGES.size() - 1)


## Whether a cabbage dragged `offset` px from where it was grabbed comes out of the ground.
static func pulled_out(offset: Vector2) -> bool:
	return offset.length() >= PULL_DISTANCE


## How far a cabbage dragged `offset` px leans after the mouse: up to STRAIN at the pop.
static func strain(offset: Vector2) -> Vector2:
	return offset.limit_length(PULL_DISTANCE) * (STRAIN / PULL_DISTANCE)


## The cursor at `point` for `save`, `holding` a seed or a cabbage: see POINT, OPEN_HAND, GRAB.
static func cursor_for(save: SaveGame, point: Vector2, holding: bool) -> Input.CursorShape:
	if holding:
		return GRAB
	if SEED_BOX.has_point(point):
		return OPEN_HAND
	var i := square_at(point)
	if i < 0 or i > save.farm_plots:
		return Input.CURSOR_ARROW
	if i == save.farm_plots or can_become_farm(save, i):
		return POINT
	if save.farm_growth[i] == ROTTEN:
		return POINT
	return OPEN_HAND if save.farm_growth[i] >= 0.0 and is_ripe(save, i) else Input.CURSOR_ARROW


## Square `i`'s soil sprite (SOILS): the same every time, varying between squares.
static func soil_variant(i: int) -> int:
	return posmod(hash(i * 7919 + 17), SOILS.size())


## Square `i`'s soil sprite: its variant, from FARM_SOILS on a farm square.
static func soil_of(save: SaveGame, i: int) -> Texture2D:
	return FARM_SOILS[soil_variant(i)] if is_farm(save, i) else SOILS[soil_variant(i)]


## Square `i`'s crop sprite, drawn over its soil (null: empty): its growth stage, the ripe cabbage
## (golden or not), or rotten, from the FARM_ set on a farm square.
static func crop_of(save: SaveGame, i: int) -> Texture2D:
	var farm := is_farm(save, i)
	var grown: float = save.farm_growth[i]
	if grown == EMPTY:
		return null
	if grown == ROTTEN:
		return FARM_CABBAGE_ROTTEN if farm else CABBAGE_ROTTEN
	var ripe := grow_time(save)
	if grown < ripe:
		return FARM_STAGES[growth_stage(grown, ripe)] if farm else STAGES[growth_stage(grown, ripe)]
	if is_golden(save, i):
		return FARM_CABBAGE_GOLD if farm else CABBAGE_GOLD
	return FARM_CABBAGE if farm else CABBAGE_SPRITE


## The seed crate's sprite at the bottom of SEED_BOX, centred, SEED_SCALE screen px per pixel.
static func crate_rect() -> Rect2:
	var side := Vector2(SEED_CRATE.get_width(), SEED_CRATE.get_height()) * SEED_SCALE
	return Rect2(Vector2(SEED_BOX.get_center().x - side.x * 0.5, SEED_BOX.end.y - side.y), side)


## The pile of seeds, sitting on the crate's rim (one pixel row down into it).
static func pile_rect() -> Rect2:
	var crate := crate_rect()
	var side := Vector2(SEED_PILES[0].get_width(), SEED_PILES[0].get_height()) * SEED_SCALE
	return Rect2(Vector2(crate.position.x, crate.position.y - side.y + SEED_SCALE), side)


## Which pile of seeds shows on the crate for `seeds` seeds: none when empty, 1 for a few, 2 for
## a pack's worth, 3 for a big stock.
static func pile_stage(seeds: int) -> int:
	if seeds <= 0:
		return 0
	return 1 if seeds < PILE_SOME else 2 if seeds < PILE_LOTS else 3


## Where square `r`'s sprites go: centred, the largest whole multiple of PIXEL within SPRITE_FILL
## of the square (149 px squares: 112 px, 7 screen pixels per sprite pixel).
static func sprite_rect(r: Rect2) -> Rect2:
	var side := floorf(r.size.x * SPRITE_FILL / PIXEL) * PIXEL
	return Rect2(r.get_center() - Vector2(side, side) * 0.5, Vector2(side, side))


## Seed pack `pack` is paid for and its seeds go into the crate; false (nothing changes) if the money is short.
static func buy_seeds(save: SaveGame, pack: int) -> bool:
	var price := seed_price(pack, save)
	if save.coins < price:
		return false
	save.coins -= price
	save.farm_seeds += SEED_PACKS[pack][0]
	return true


## STANDING SEED ORDER: with AUTO_CARD stamped and its switch on (save.farm_auto_seed), seed pack
## save.farm_seed_pack is bought by itself while the crate holds save.farm_seed_reserve seeds or fewer
## and the money is there. Returns the seeds delivered (0: none bought).
static func auto_seed(save: SaveGame) -> int:
	if not save.stamped.has(AUTO_CARD) or not save.farm_auto_seed or save.farm_seeds > save.farm_seed_reserve:
		return 0
	return SEED_PACKS[save.farm_seed_pack][0] if buy_seeds(save, save.farm_seed_pack) else 0


func _buy_seeds(pack: int) -> void:
	var before := SaveManager.save.farm_seeds
	if not buy_seeds(SaveManager.save, pack):
		$Denied.play()
		_refuse_pack(pack)
		_warn(tr("Not enough money for seeds."))
		return
	$Buy.play()
	_seed_from = before
	_seed_left = ROLL_TIME
	purchased.emit()
	_say(tr("%d seeds delivered.") % SEED_PACKS[pack][0])


## Square `i` was just cleared: it prints in, the next locked square powers on (cosmetic, _draw).
func _said_cleared(save: SaveGame, i: int) -> void:
	_cleared = i
	_cleared_next = save.farm_plots if save.farm_plots < MAX_PLOTS else -1
	_cleared_t = 0.0
	_powered = false
	purchased.emit()
	_say(tr("Square cleared."))


## Square `i` refuses a click: it shakes, its price in red.
func _refuse(i: int) -> void:
	_refused = i
	_refuse_left = REFUSE_TIME


## Seed pack `pack` refuses: the button shakes (REFUSE_*), its price flashing red.
func _refuse_pack(pack: int) -> void:
	if _pack_tweens[pack] != null:
		_pack_tweens[pack].kill()
	_pack_tweens[pack] = create_tween()
	_pack_tweens[pack].tween_method(_shake_pack.bind(pack), 0.0, REFUSE_TIME, REFUSE_TIME)


## Seed pack `pack`, `t` seconds into its refusal: off its place, its price going from red back to ink.
func _shake_pack(t: float, pack: int) -> void:
	var row := _seed_buttons[pack].get_node("Row") as Control
	row.position.x = refuse_offset(REFUSE_TIME - t)
	var price := row.get_node("Price") as Label
	price.add_theme_color_override("font_color", PACK_RED.lerp(PACK_INK, clampf(t / REFUSE_TIME, 0.0, 1.0)))


## The pack's price ink while refused: a dark oxblood that reads on the pale paper.
const PACK_RED := Color(0.55, 0.08, 0.06)
const PACK_INK := Color(0.1, 0.11, 0.1)


## Moves the screen's reactions `delta` seconds on: the arrival, a refusal, the seed roll.
func _step_reactions(delta: float) -> void:
	_refuse_left = maxf(_refuse_left - delta, 0.0)
	_seed_left = maxf(_seed_left - delta, 0.0)
	if _cleared_t < 0.0:
		return
	_cleared_t += delta
	if not _powered and _cleared_next >= 0 and _cleared_t >= TRACE_AT + TRACE_TIME:
		_powered = true
		$PowerOn.play()  # A relay tick as the signal lands and the next square comes on.
	if _cleared_t >= arrival_time():
		_cleared_t = -1.0


## Seconds a field's whole arrival takes: printed in, traced on, the next square flickered on.
static func arrival_time() -> float:
	var flicker := 0.0
	for span in DigitalReadout.FLICKER:
		flicker += span
	return TRACE_AT + TRACE_TIME + flicker


## How far a refused square or pack sits off its place with `left` seconds of its shake to go: at
## most REFUSE_PX, dying away linearly, 0 once over.
static func refuse_offset(left: float) -> float:
	if left <= 0.0:
		return 0.0
	return sin((REFUSE_TIME - left) * TAU * REFUSE_HZ) * REFUSE_PX * minf(left / REFUSE_TIME, 1.0)


## Whether a square powering on is lit `t` seconds in (DigitalReadout.FLICKER: dark first, off and on, then on).
static func flicker_lit(t: float) -> bool:
	if t < 0.0:
		return false
	var k := 0
	for span in DigitalReadout.FLICKER:
		if t < span:
			return k % 2 == 1
		t -= span
		k += 1
	return true


## A figure rolling from `from` to `to`, `k` (0..1) of the way: eased out, whole, never past `to`.
static func rolled(from: int, to: int, k: float) -> int:
	var eased := 1.0 - pow(1.0 - clampf(k, 0.0, 1.0), 3.0)
	return roundi(lerpf(from, to, eased))


## The signal's route from square `from` to square `to` along the gaps: straight across to a
## neighbour in the row, or down out of `from`, along the gap under its row and down into `to`.
static func trace_path(from: int, to: int) -> PackedVector2Array:
	var a := square(from)
	var b := square(to)
	if floori(from / float(COLUMNS)) == floori(to / float(COLUMNS)):
		return PackedVector2Array([Vector2(a.end.x, a.get_center().y), Vector2(b.position.x, b.get_center().y)])
	var gap := a.end.y + GAP * 0.5
	return PackedVector2Array([Vector2(a.get_center().x, a.end.y), Vector2(a.get_center().x, gap),
			Vector2(b.get_center().x, gap), Vector2(b.get_center().x, b.position.y)])


## The part of `path` the signal has run `k` (0..1) of the way along it.
static func path_part(path: PackedVector2Array, k: float) -> PackedVector2Array:
	var total := 0.0
	for n in range(1, path.size()):
		total += path[n - 1].distance_to(path[n])
	var left := total * clampf(k, 0.0, 1.0)
	var out := PackedVector2Array([path[0]])
	for n in range(1, path.size()):
		var leg := path[n - 1].distance_to(path[n])
		if left <= leg:
			out.append(path[n - 1].move_toward(path[n], left))
			return out
		out.append(path[n])
		left -= leg
	return out


## Where the SEEDS count stands while it rolls up after a buy (the true count once done).
func seeds_shown(save: SaveGame) -> int:
	if _seed_left <= 0.0 or save.farm_seeds < _seed_from:
		return save.farm_seeds
	return rolled(_seed_from, save.farm_seeds, 1.0 - _seed_left / ROLL_TIME)


## The next plot's hover glow, eased in and out (one tween, killed before the next).
func _hover_plot(on: bool) -> void:
	if on == _glow_on:
		return
	_glow_on = on
	if on:
		$PlotHover.play()
	if _glow_tween != null:
		_glow_tween.kill()
	_glow_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC if on else Tween.TRANS_QUAD)
	_glow_tween.tween_method(_set_glow, _glow, 1.0 if on else 0.0, HOVER_IN if on else HOVER_OUT)


func _set_glow(k: float) -> void:
	_glow = k


func _gui_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouse
	if mouse == null:
		return
	_mouse = mouse.position
	_hot = square_at(mouse.position)
	_hover_plot(_hot >= 0 and _hot == SaveManager.save.farm_plots)
	var key := hover_at(SaveManager.save, mouse.position)
	if key != _hover_key:
		_hover_key = key
		_hovering = key != ""
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_press(mouse.position)
		else:
			_release(mouse.position)
		accept_event()
	elif _pull >= 0:
		_drag(mouse.position)
	mouse_default_cursor_shape = int(cursor_for(SaveManager.save, mouse.position, _held or _pull >= 0)) as Control.CursorShape


## The mouse goes down at `point`: pick up a seed, grab a ripe cabbage, or clear the next plot.
func _press(point: Vector2) -> void:
	var save := SaveManager.save
	if SEED_BOX.has_point(point):
		if save.farm_seeds > 0:
			_held = true
			$SeedPick.play()  # A dry rattle of seeds out of the box.
			_carry = mini(carry(save), save.farm_seeds)
			if _carry > 1:
				_say(tr("%d seeds in hand. Let go over an empty square: they fill it and its neighbours.") % _carry)
			else:
				_say(tr("Seed in hand. Let go over an empty square to plant it."))
		else:
			_no_seeds()
		return
	var i := square_at(point)
	if i < 0:
		return
	if place_farm(save, i):  # An arrowed square takes the waiting farm, and the click does nothing else.
		_farm_placed(save, i)
		return
	if i >= save.farm_plots:
		if i > save.farm_plots:
			$Denied.play()
			_refuse(i)
			_warn(tr("Clear the squares in order."))
		elif clear_plot(save):
			$Buy.play()
			SaveManager.log_event("farm", "plot", plot_price_of(i), "coins")
			_said_cleared(save, i)
		else:
			$Denied.play()
			_refuse(i)
			_warn(tr("Not enough money."))
		return
	if clear_rot(save, i):
		$Clear.play()
		_say(tr("Rotten square cleared."))
		return
	if save.farm_growth[i] >= 0.0 and is_ripe(save, i):
		_pull = i
		_snap = -1
		_grip = point
		_tug = Vector2.ZERO
		$Grip.play()
	elif save.farm_growth[i] == EMPTY:
		$Denied.play()
		_warn(tr("Drag a seed from the box onto an empty square."))


## The mouse moves to `point` while pulling: the cabbage strains after it and pops out past
## PULL_DISTANCE (with storage full it springs back instead).
func _drag(point: Vector2) -> void:
	var save := SaveManager.save
	if _pull >= save.farm_growth.size() or save.farm_growth[_pull] < 0.0 or not is_ripe(save, _pull):
		_pull = -1  # A tractor got there first.
		return
	_tug = point - _grip
	if not pulled_out(_tug):
		return
	var i := _pull
	_pull = -1
	if not storage_room(save, true, i):
		$Denied.play()
		_warn(tr("Storage full (%s cabbages). Sell some first.") % Num.text(save.storage_cap))
		_spring_back(i)
		return
	var gold := is_golden(save, i)
	_burst(square(i).get_center() + strain(_tug), gold)
	_tug = Vector2.ZERO
	($GoldHarvest if gold else $Harvest).play()
	var units := harvest(save, i, true)
	_pop = pop_text(units, save, i)
	_pop_at = square(i).get_center()
	_pop_left = POP_TIME
	_pop_gold = gold
	if gold:
		_say(tr("Golden harvest: +%s golden cabbages to stock.") % Num.text(units))
	elif save.stamped.has(THUMB_CARD):
		_say(tr("Harvested by hand: +%s cabbages (GREEN THUMB ×%s).") % [Num.text(units), times(hand_factor(save, i))])
	else:
		_say(tr("Harvested: +%s cabbages to stock.") % Num.text(units))


## The readout over square `i` pulled by hand for `units`: "+6", with GREEN THUMB's "×2" after it
## (on a farm square its share, hand_factor).
static func pop_text(units: int, save: SaveGame, i := -1) -> String:
	if save.stamped.has(THUMB_CARD):
		return "+%s  ×%s" % [Num.text(units), times(hand_factor(save, i))]
	return "+" + Num.text(units)


## The mouse goes up at `point`: a held seed is planted on an empty square or flies back into the
## box; a cabbage not pulled out yet springs back.
func _release(point: Vector2) -> void:
	if _pull >= 0:
		_spring_back(_pull)
		_pull = -1
		_warn(tr("Grab the cabbage and yank it off its square."))
	if not _held:
		return
	_held = false
	var save := SaveManager.save
	var i := square_at(point)
	var stacked := i >= 0 and stacks(save, i)
	var planted := plant_handful(save, i, _carry)
	if planted > 0:
		save.hand_planted += planted
		($SeedTick if stacked else $Plant).play()  # Onto a farm square that already holds a seed: a tick.
		if planted > 1:
			_say(tr("%d planted. Ripe in %d s.") % [planted, grow_time(save)])
		else:
			_say(tr("Planted. Ripe in %d s.") % grow_time(save))
		if planted == _carry:
			return
	_flying = true
	_fly = point
	var back := create_tween()
	back.tween_property(self, "_fly", SEED_BOX.get_center(), SEED_BACK).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	back.tween_callback(func() -> void:
		_flying = false
		$SeedBack.play())  # A light rattle as it drops into the box.
	if planted == 0:
		_say(tr("Seed back in the box."))


## Square `i` just became a farm square: it flashes and stamps in; the last farm waiting sends the
## other arrows off.
func _farm_placed(save: SaveGame, i: int) -> void:
	$Place.play()  # A blip now, the stamp's thump as the frame closes (STAMP_TIME).
	_stamp = i
	_stamp_left = STAMP_TIME
	if not choosing(save):
		_leaving = range(save.farm_plots).filter(func(k: int) -> bool: return not is_farm(save, k))
		_leave_left = STAMP_TIME
	_say(tr("Farm established: this square now harvests %d× the cabbages.") % roundi(save.farm_square_mult))


## Square `i`'s cabbage springs back into the ground from where it was pulled to.
func _spring_back(i: int) -> void:
	_snap = i
	$SoilThump.play()  # Damp soil taking it back.
	var snap := create_tween()
	snap.tween_property(self, "_tug", Vector2.ZERO, SNAP_TIME).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	snap.tween_callback(func() -> void: _snap = -1)


## The cabbage pops out at `at`: bits of leaf and soil fly.
## Golden (`gold`): twice the bits, in gold.
func _burst(at: Vector2, gold := false) -> void:
	_bits.clear()
	for k in BURST_BITS * (2 if gold else 1):
		_bits.append([at, Vector2.from_angle(randf_range(PI, TAU)) * randf_range(140.0, 380.0), k % 2 == 0, gold])
	_burst_left = BURST_TIME


func _no_seeds() -> void:
	$Denied.play()
	_seed_blink = SEED_BLINK
	_held = false
	_warn(tr("No seeds. Buy a pack under the seed box."))


func _say(text: String) -> void:
	_msg = text
	_hovering = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover_key = ""
		_hover_plot(false)
		_hovering = false


## A warning (no seeds, no money, storage full, a wrong click): said on the hint line, which shakes
## so it gets read.
func _warn(text: String) -> void:
	_say(text)
	_shake = SHAKE_TIME


## The AUTO SEED switch flicked.
func _switch_auto_seed(on: bool) -> void:
	SaveManager.save.farm_auto_seed = on
	$SeedTick.play()  # A switch click, not the soil pat of planting.


func _refresh(save: SaveGame) -> void:
	_auto.visible = save.stamped.has(AUTO_CARD)
	_auto.set_pressed_no_signal(save.farm_auto_seed)
	_auto.text = tr("AUTO SEED: ON") if save.farm_auto_seed else tr("AUTO SEED: OFF")
	for i in _seed_buttons.size():
		var price := seed_price(i, save)
		(_seed_buttons[i].get_node("Row/Price") as Label).text = "%d×  $%s" % [SEED_PACKS[i][0], Num.text(price)]
		_seed_buttons[i].modulate.a = 1.0 if save.coins >= price else 0.55


func _draw() -> void:
	var save := SaveManager.save
	var blink := blink_on(_seed_blink)
	draw_rect(Rect2(Vector2.ZERO, SIZE), GLASS)
	if status_shown(save):  # Top: seeds and cabbages left, money right.
		var seeds := tr("SEEDS %d") % seeds_shown(save)
		draw_string(_font, Vector2(36, 52), seeds, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, DENIED_RED if blink else PHOSPHOR)
		var after := 36.0 + _font.get_string_size(seeds + "   ", HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		draw_string(_font, Vector2(after, 52), stock_text(save), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, PHOSPHOR)
		var money := money_text(_money.value())
		draw_string(_font, Vector2(0, 52), money, HORIZONTAL_ALIGNMENT_RIGHT, SIZE.x - 36, 32, PHOSPHOR)
		var room := SIZE.x - 36 - _font.get_string_size(money + "   ", HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		draw_string(_font, Vector2(0, 52), findings_text(_findings.value()), HORIZONTAL_ALIGNMENT_RIGHT, room, 32, PHOSPHOR)
		if save.stamped.has(ALLOT_CARD):  # ORBITAL ALLOTMENTS, left of the Findings, shrunk to the room left.
			var said := universe_yield_text(save)
			var gaps := yield_gap(save, _font, _money.value(), _findings.value())
			draw_string(_font, Vector2(0, 52), said, HORIZONTAL_ALIGNMENT_RIGHT, gaps.y, Num.fit_size(_font, said, gaps.y - gaps.x, 32), PHOSPHOR)
		draw_line(Vector2(36, 66), Vector2(SIZE.x - 36, 66), LINE, 2.0)
	for i in MAX_PLOTS:
		_draw_square(save, i)
		_draw_seed_count(save, i)
	_draw_arrival()
	_draw_yard(save, blink)
	for w in _workers:
		if not indoors(w):
			_draw_worker(w)
	_draw_farm_marks(save)
	if _pull >= 0 or _snap >= 0:  # On top of its neighbours while it strains.
		_draw_cabbage(save, _pull if _pull >= 0 else _snap)
	if _burst_left > 0.0:
		var fade := _burst_left / BURST_TIME
		for bit: Array in _bits:
			var ink: Color = (GOLD if bit[3] else CABBAGE) if bit[2] else SOIL_INK
			draw_rect(Rect2(bit[0] - Vector2(4, 4), Vector2(8, 8) * (0.5 + fade * 0.5)), Color(ink, fade))
	if _pop_left > 0.0:  # The hand harvest's readout, rising and fading.
		var k := 1.0 - _pop_left / POP_TIME
		var at := _pop_at + Vector2(-120, -POP_RISE * k)
		draw_string(_font, at, _pop, HORIZONTAL_ALIGNMENT_CENTER, 240, 40, Color(GOLD if _pop_gold else CABBAGE, 1.0 - k * k))
	if _held:  # A handful fans out under the cursor.
		for k in _carry:
			draw_texture(SEED_SPRITE, _mouse - SEED_SPRITE.get_size() * 0.5 + Vector2(k * 14, k * -10))
	elif _flying:
		draw_texture(SEED_SPRITE, _fly - SEED_SPRITE.get_size() * 0.5)
	var msg := hover_hint(save, _hover_key) if _hovering and not _held and _pull < 0 else ""
	if msg == "":
		msg = tr(_msg) % [roundi(grow_time(save)), yield_of(save)] if _msg == OPENING else tr(_msg)
	draw_string(_font, Vector2(36 + shake_offset(_shake), SIZE.y - 30), msg, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 72, msg_size(_font, msg, SIZE.x - 72), PHOSPHOR)


func _draw_square(save: SaveGame, i: int) -> void:
	var r := square(i)
	var mid := r.get_center().y
	if i >= save.farm_plots:
		# Powering on after the last field's arrival: drawn locked until the signal lands, then flickers on.
		var powering := i == _cleared_next and _cleared_t >= 0.0
		var next := i == save.farm_plots and (not powering or flicker_lit(_cleared_t - TRACE_AT - TRACE_TIME))
		var shake := refuse_offset(_refuse_left) if i == _refused else 0.0
		r.position.x += shake
		var glow := _glow if i == save.farm_plots else 0.0
		draw_rect(r, Color(0.1, 0.11, 0.1).lerp(Color(0.14, 0.15, 0.13), glow))
		_draw_hatch(r)
		if next:
			draw_rect(r, LINE.lerp(DIM, glow), false, 2.0)
		var ink := plot_ink(save, i) if next else LINE  # Still dark while the signal is on its way.
		draw_string(_font, Vector2(r.position.x, mid - 6), tr("CLEAR A PLOT") if next else tr("LOCKED"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, ink)
		var price := plot_price_of(i)
		var price_ink := DENIED_RED.lerp(ink, 1.0 - _refuse_left / REFUSE_TIME) if i == _refused and _refuse_left > 0.0 else ink
		draw_string(_font, Vector2(r.position.x, mid + 22), "$" + Num.text(price), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, price_ink)
		return
	var grown: float = save.farm_growth[i]
	var open := grown == EMPTY
	# Bare soil, brighter under a seed about to go in (an empty square, or a farm with a slot free).
	var lit := _held and i == _hot and can_sow(save, i)
	draw_rect(r, SOIL_HI if i == _hot and (_held or not open) else SOIL)
	draw_rect(r, PHOSPHOR if lit else LINE.lerp(PHOSPHOR, ripe_flash(_ripening.get(i, RIPE_FLASH_TIME))), false, 2.0)
	draw_texture_rect(soil_of(save, i), sprite_rect(r), false, Color(1.35, 1.35, 1.3) if lit else Color.WHITE)
	if open:
		return
	if grown == ROTTEN and _rotting.has(i):  # Rotting: the ripe cabbage drains away in hard steps first.
		draw_texture_rect(FARM_CABBAGE if is_farm(save, i) else CABBAGE_SPRITE, sprite_rect(r), false, Color.WHITE.lerp(DIM, rot_drain(_rotting[i])))
		return
	if grown == ROTTEN:
		draw_texture_rect(crop_of(save, i), sprite_rect(r), false)
		draw_string(_font, Vector2(r.position.x, r.end.y - 10), tr("ROTTEN"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, DIM)
		return
	if is_golden(save, i):
		draw_rect(r.grow(-4), GOLD, false, 2.0)
	var ripe := grow_time(save)
	if grown < ripe:
		draw_texture_rect(crop_of(save, i), sprite_rect(r), false)
	elif i != _pull and i != _snap:
		_draw_cabbage(save, i)
	var growing := growing_in(save, i)  # The bar: the square's seed, or a farm's next one to ripen.
	if growing >= 0.0:
		var bar := Rect2(r.position + Vector2(10, r.size.y - 14), Vector2(r.size.x - 20, 6))
		draw_rect(bar, LINE)
		draw_rect(Rect2(bar.position, Vector2(floorf(bar.size.x * growing / ripe / 6.0) * 6.0, bar.size.y)), DIM)


## Locked square `i`'s words: lit for the next one while its price is there, dim while it is short (as
## the seed packs and CH2's nodes), faint for the ones after it.
static func plot_ink(save: SaveGame, i: int) -> Color:
	if i != save.farm_plots:
		return LINE
	return PHOSPHOR if save.coins >= plot_price_of(i) else DIM


## A locked square's diagonal hatching over `r`.
func _draw_hatch(r: Rect2) -> void:
	for k in range(0, int(r.size.x * 2), 12):
		var a := r.position + Vector2(k, 0)
		var b := r.position + Vector2(k - r.size.y, r.size.y)
		draw_line(a.clamp(r.position, r.end), b.clamp(r.position, r.end), Color(0.15, 0.17, 0.15), 4.0)


## How much of a square has printed in, `t` seconds into its arrival: 0 until PRINT_AT, 1 after
## PRINT_TIME more, in whole PRINT_ROW px rows of a square `height` px tall.
static func printed(t: float, height: float) -> float:
	var k := clampf((t - PRINT_AT) / PRINT_TIME, 0.0, 1.0)
	return minf(floorf(k * height / PRINT_ROW) * PRINT_ROW / height, 1.0) if k < 1.0 else 1.0


## A field arriving (_cleared): its outline tracing round, the part not printed yet still hatched
## under a bright print head, a closing stamp flash; the signal running on to the next square.
## A farm placed (_stamp) prints its sprite in under its stamp the same way.
func _draw_arrival() -> void:
	if _stamp_left > 0.0 and _stamp >= 0:
		var farm := square(_stamp)
		var done := printed(STAMP_TIME - _stamp_left + PRINT_AT, farm.size.y)
		if done < 1.0:
			var unprinted := Rect2(farm.position + Vector2(0, farm.size.y * done), Vector2(farm.size.x, farm.size.y * (1.0 - done)))
			draw_rect(unprinted, GLASS)
			draw_rect(Rect2(unprinted.position, Vector2(farm.size.x, 3)), PHOSPHOR)
	if _cleared_t < 0.0 or _cleared < 0:
		return
	var r := square(_cleared)
	var t := _cleared_t
	var k := printed(t, r.size.y)
	if k < 1.0:
		var rest := Rect2(r.position + Vector2(0, r.size.y * k), Vector2(r.size.x, r.size.y * (1.0 - k)))
		draw_rect(rest, Color(0.1, 0.11, 0.1))
		_draw_hatch(rest)
		if k > 0.0:
			draw_rect(Rect2(rest.position - Vector2(0, 2), Vector2(r.size.x, 4)), PHOSPHOR)  # The print head.
	# The outline, run round clockwise from the top left.
	var round_k := clampf(t / OUTLINE_TIME, 0.0, 1.0)
	var rim := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])
	draw_polyline(path_part(rim, round_k), PHOSPHOR, 3.0)
	# Printed: the frame stamps shut, a flash closing in.
	var shut := clampf((t - PRINT_AT - PRINT_TIME) / 0.2, 0.0, 1.0)
	if shut > 0.0 and shut < 1.0:
		draw_rect(r, Color(PHOSPHOR, 0.3 * (1.0 - shut)))
		draw_rect(r.grow(floorf(12.0 * (1.0 - shut) / 3.0) * 3.0), Color(PHOSPHOR, 1.0 - shut), false, 3.0)
	if _cleared_next < 0:
		return
	var run := (t - TRACE_AT) / TRACE_TIME
	if run <= 0.0:
		return
	var path := trace_path(_cleared, _cleared_next)
	var fade := clampf(1.0 - (run - 1.0) * 2.0, 0.0, 1.0)  # The line fades once the signal is in.
	if fade <= 0.0:
		return
	var part := path_part(path, 1.0 - pow(1.0 - minf(run, 1.0), 3.0))
	draw_polyline(path, Color(LINE, 0.6 * fade), 2.0)
	draw_polyline(part, Color(PHOSPHOR, fade), 3.0)
	if run < 1.0:
		var head := part[part.size() - 1]
		draw_rect(Rect2(head - Vector2(5, 5), Vector2(10, 10)), PHOSPHOR)


## A farm square's seed count ("1/2", or "1/2/4" with its ripe batches in front, in cabbage green) in
## its top left corner on a dark plate, dim while it is empty.
func _draw_seed_count(save: SaveGame, i: int) -> void:
	if i >= save.farm_plots or not is_farm(save, i):
		return
	var text := seed_label(save, i)
	var r := square(i)
	draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(_seed_plate(save, i) - 2, COUNT_SIZE + 4)), GLASS)
	draw_string(_font, r.position + Vector2(7, COUNT_SIZE), text, HORIZONTAL_ALIGNMENT_LEFT, -1, COUNT_SIZE, PHOSPHOR if seeds_in(save, i) > 0 else DIM)
	if ripe_in(save, i) > 0:
		draw_string(_font, r.position + Vector2(7, COUNT_SIZE), str(ripe_in(save, i)), HORIZONTAL_ALIGNMENT_LEFT, -1, COUNT_SIZE, CABBAGE)


## How far square `i`'s seed count plate reaches in from its left edge (px), 0 without one.
func _seed_plate(save: SaveGame, i: int) -> float:
	if i >= save.farm_plots or not is_farm(save, i):
		return 0.0
	return _font.get_string_size(seed_label(save, i), HORIZONTAL_ALIGNMENT_LEFT, -1, COUNT_SIZE).x + 12.0


## Square `i`'s ripe cabbage, leaning and stretched toward the mouse while it is pulled.
func _draw_cabbage(save: SaveGame, i: int) -> void:
	if save.farm_growth[i] < 0.0 or not is_ripe(save, i):
		return  # A tractor took it while it sprang back.
	var r := square(i)
	var lean := strain(_tug) if i == _pull or i == _snap else Vector2.ZERO
	var k := lean.length() / STRAIN * STRETCH
	var turn := lean.angle()
	var stretch := Transform2D(0.0, Vector2(1.0 + k, 1.0 - k * 0.5), 0.0, Vector2.ZERO)
	var place := Transform2D(turn, r.get_center() + lean) * stretch * Transform2D(-turn, Vector2.ZERO)
	draw_set_transform_matrix(place)
	var sprite := sprite_rect(r)
	sprite.size *= ripe_scale(_ripening.get(i, RIPE_SETTLE))  # Just ripe: it settles to full size.
	var gold := is_golden(save, i)
	draw_texture_rect(crop_of(save, i), Rect2(-sprite.size * 0.5, sprite.size), false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if i != _pull:
		# Right of the seed count plate; a big yield (chapter 4's allotments) shrinks to fit beside it.
		var label := ripe_label(save, i)
		var room := r.size.x - RIPE_PAD - _seed_plate(save, i) - RIPE_PAD
		draw_string(_font, r.position + Vector2(0, 20), label, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - RIPE_PAD,
				Num.fit_size(_font, label, room, RIPE_SIZE), GOLD if gold else PHOSPHOR)


## Where square `i`'s arrow goes: centred over it, hanging over its top edge, the resting tip
## ARROW_DIP px in.
static func arrow_rect(i: int) -> Rect2:
	var r := square(i)
	var side := ARROWS[0].get_size() * ARROW_PIXEL
	return Rect2(Vector2(r.get_center().x - side.x * 0.5, r.position.y + ARROW_DIP - ARROW_TIP * ARROW_PIXEL), side)


## The arrows over the squares that can take the waiting farm (bobbing), the ones flying off after
## the last farm went in, and the stamp of the square just made a farm: a flash and a frame
## closing in, in whole steps.
func _draw_farm_marks(save: SaveGame) -> void:
	if _stamp_left > 0.0 and _stamp >= 0:
		var k := _stamp_left / STAMP_TIME
		var r := square(_stamp)
		draw_rect(r, Color(PHOSPHOR, 0.55 * k))
		draw_rect(r.grow(floorf(STAMP_GROW * k / 6.0) * 6.0), Color(CABBAGE, minf(1.0, 2.0 * k)), false, 6.0)
	var frame := floori(_arrow_time * ARROW_HZ) % 2
	for i in save.farm_plots:
		if can_become_farm(save, i):
			draw_texture_rect(ARROWS[frame], arrow_rect(i), false)
	if _leave_left > 0.0:
		var k := 1.0 - _leave_left / STAMP_TIME
		for i: int in _leaving:
			var up := Vector2(0, -floorf(k * 60.0 / ARROW_PIXEL) * ARROW_PIXEL)
			draw_texture_rect(ARROWS[1], Rect2(arrow_rect(i).position + up, arrow_rect(i).size), false, Color(1, 1, 1, 1.0 - k))


## Ripe square `i`'s label: what pulling it by hand gives (GREEN THUMB and a farm square's
## multiplier included), short like every count (Num.text: "x16.5K").
static func ripe_label(save: SaveGame, i := -1) -> String:
	return "x" + Num.text(harvest_yield(save, true, i))


## Which small number is under `point`, as "kind:n" ("" none): a tractor bay ("bay:0", the whole
## bay), a locked square's price ("plot:7", the whole square), a farm square's seed count in its top
## left ("count:3") or a square's "xN" in its top right ("ripe:3", hover_hint checks it is ripe).
static func hover_at(save: SaveGame, point: Vector2) -> String:
	for n in SLOTS:
		if bay_rect(n).has_point(point):
			return "bay:%d" % n
	var i := square_at(point)
	if i < 0:
		return ""
	if i >= save.farm_plots:
		return "plot:%d" % i
	var r := square(i)
	if point.y > r.position.y + COUNT_SIZE + 10:
		return ""
	if point.x >= r.get_center().x:
		return "ripe:%d" % i
	return "count:%d" % i if is_farm(save, i) else ""


## The hint line's plain explanation of number `key` (hover_at) as it stands in `save`, "" if there
## is nothing to explain there (a square that is not ripe has no "xN").
static func hover_hint(save: SaveGame, key: String) -> String:
	var n := key.get_slice(":", 1).to_int()
	match key.get_slice(":", 0):
		"bay":
			if n < save.farm_tractors:
				return TranslationServer.translate("Tractor bay %d: a tractor parks here between harvests.") % (n + 1)
			return TranslationServer.translate("Tractor bay %d: empty, no tractor leased for it yet.") % (n + 1)
		"plot":
			if n == save.farm_plots and n >= MAX_PLOTS - LATE_PLOT_PRICES.size() - 1:  # The next is a set price, not a third more.
				return TranslationServer.translate("Clear this square for $%s to plant more.") % Num.text(plot_price_of(n))
			if n == save.farm_plots:
				return TranslationServer.translate("Clear this square for $%s to plant more. Each one after it costs about a third more.") % Num.text(plot_price_of(n))
			return TranslationServer.translate("Locked. Squares are cleared in order; this one will cost $%s.") % Num.text(plot_price_of(n))
		"count":
			if n >= save.farm_plots or not is_farm(save, n):
				return ""
			var ripe := ripe_in(save, n)
			if ripe > 0:
				return TranslationServer.translate("%d ripe, %d seeds planted, %d beds. Each seed grows its own batch.") % [ripe, seeds_in(save, n), slots_of(save, n)]
			return TranslationServer.translate("%d seeds planted, %d beds. Each seed grows its own batch.") % [seeds_in(save, n), slots_of(save, n)]
		"ripe":
			if n >= save.farm_plots or save.farm_growth[n] < 0.0 or not is_ripe(save, n):
				return ""
			var parts := PackedStringArray()
			if is_farm(save, n):
				parts.append(TranslationServer.translate("farm ×%d") % roundi(save.farm_square_mult))
			if save.stamped.has(THUMB_CARD):
				parts.append(TranslationServer.translate("GREEN THUMB ×%s") % times(hand_factor(save, n)))
			var units := harvest_yield(save, true, n)
			if parts.is_empty():
				return TranslationServer.translate("Pull it by hand: %s cabbages.") % Num.text(units)
			return TranslationServer.translate("Pull it by hand: %s cabbages (%s).") % [Num.text(units), ", ".join(parts)]
	return ""


## The yard (idle workers stand here) and the seed box at its bottom.
func _draw_yard(save: SaveGame, blink: bool) -> void:
	var yard := Rect2(YARD.position, Vector2(YARD.size.x, SEED_BOX.position.y - YARD.position.y - 12))
	draw_rect(yard, Color(0.08, 0.1, 0.09))
	draw_rect(yard, LINE, false, 2.0)
	draw_string(_font, yard.position + Vector2(10, 22), tr("YARD"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, DIM)
	for n in SLOTS:
		_draw_bay(n, n < save.farm_tractors)
		var home_now := _workers.any(func(w: Worker) -> bool: return w.slot == n and indoors(w))
		draw_texture_rect(HUT_LIT if home_now else HUT_SPRITE, hut_rect(n), false, Color(1, 1, 1, 1.0 if n < save.farm_hands else FAINT))
	# The seed crate, its pile of seeds on top (smaller as they run out), the count on its label.
	var hot := SEED_BOX.has_point(_mouse)
	var tint := Color(1.6, 0.55, 0.5) if blink else (Color(1.3, 1.3, 1.25) if hot or _held else Color.WHITE)
	var crate := crate_rect()
	var stage := pile_stage(save.farm_seeds - (_carry if _held else 1 if _flying else 0))
	if stage > 0:
		draw_texture_rect(SEED_PILES[stage - 1], pile_rect(), false, tint)
	draw_texture_rect(SEED_CRATE, crate, false, tint)
	var label := Rect2(crate.position + Vector2(6, 4) * SEED_SCALE, Vector2(20, 5) * SEED_SCALE)
	draw_string(_font, Vector2(label.position.x, label.get_center().y + 8), tr("SEEDS %d") % seeds_shown(save), HORIZONTAL_ALIGNMENT_CENTER, label.size.x, 22, CRATE_INK)  # Dark on the crate blinking red: red on red can't be read.


## Tractor `n`'s parking bay: painted lines on three sides, open toward the field, its number in the
## corner; faint while that tractor isn't bought.
func _draw_bay(n: int, owned: bool) -> void:
	var r := bay_rect(n)
	var ink := Color(LINE, 1.0 if owned else FAINT * 1.5)
	var t := 4.0
	draw_rect(Rect2(r.position, Vector2(r.size.x, t)), ink)
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - t), Vector2(r.size.x, t)), ink)
	draw_rect(Rect2(r.end - Vector2(t, r.size.y), Vector2(t, r.size.y)), ink)
	draw_string(_font, r.position + Vector2(6, 24), str(n + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(DIM, 1.0 if owned else FAINT * 1.5))


## A farm hand (a glove: open, carrying seeds, pressing one in; it bobs as it goes) or a tractor
## (facing the way it drives, wheels turning, shuddering while it harvests), at whole pixels.
func _draw_worker(w: Worker) -> void:
	var at := w.pos
	var tex: Texture2D
	var px := TRACTOR_PIXEL if w.tractor else WORKER_PIXEL
	if w.tractor:
		tex = TRACTOR_SPRITES[(2 if w.left else 0) + worker_frame(w.walked)]
		if w.busy > 0.0:
			at.y -= px * (floori(w.busy * 10.0) % 2)
	else:
		tex = HAND_PRESS if w.busy > 0.0 else HAND_CARRY if w.seeds > 0 else HAND_OPEN
		at.y -= px * worker_frame(w.walked)
	var side := tex.get_size() * px
	draw_texture_rect(tex, Rect2((at - side * 0.5).round(), side), false)
