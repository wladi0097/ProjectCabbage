class_name TelescopeView
extends Control
## What the telescope shows (Telescope, clicked): a full-screen 3D view through it. `Lens` is a
## SubViewportContainer over a SubViewport with its own World3D (`World`, physics picking on, so the
## rocket stage picks with its own camera and physics); mouse and keys reach it through the container.
## Before the launch (save.rocket_launched false) it shows the LaunchSite, where the rocket is put
## together; its `launched` sets rocket_launched and plays the refocus (`Focus`, telescope_focus
## shader: blur, colour split, the iris shutting and opening again with focus-ring ticks), behind
## which the view swaps to the Universe. From then on the telescope opens on the Universe, with the
## share of it the company owns (save.universe_owned) on a slip at the top. TO DESK or Esc leaves
## (Esc first drops a drag, closes the SURVEY sheet, eases back out of a focused body); the game keeps
## running behind it. The slip's second line names the stage. It holds THE SURVEY (`survey`), stepped every frame after the launch, open or
## closed, and drawn by the Universe while the view is open; the SURVEY tab in the tab row along the bottom edge (SURVEY, TO DESK, HELP) slides
## its tree sheet in.
## While the view shows, the desk behind it sounds damped (the SFX bus eased into WarSheet.duck); the
## music plays on as usual. The view's own sounds (`Sounds`, the Universe's, the sheet's) play on the War
## bus, clear of every duck and still under the SFX slider (SettingsResource.sfx_volume).

const FADE_TIME := 0.35
## The desk's damping: only the SFX bus (never Music), in over DAMP_IN s as the view opens, out over
## DAMP_OUT s once it has gone.
const WarSheet := preload("res://entities/map_table/war_sheet.gd")
const DAMPED: Array[StringName] = [&"SFX"]
const DAMP_IN := 0.35
const DAMP_OUT := 0.6
## A sound under `Sounds` plays at most once every SOUND_GAP s; OVERFLOW going out (it can send from
## every full body on one beat) at most once every STANDING_GAP s.
const SOUND_GAP := 0.06
const STANDING_GAP := 1.5
## The refocus: the iris shuts over CLOSE_TIME (TICKS focus-ring ticks), stays shut HOLD_TIME while
## the view swaps, then opens over OPEN_TIME.
const CLOSE_TIME := 1.0
const HOLD_TIME := 0.25
const OPEN_TIME := 1.1
const TICKS := 4
## The SURVEY sheet slides in over this many seconds.
const SHEET_TIME := 0.25
## The tier turn: the camera backs off for this long, the iris shutting over its last CLOSE_TIME.
const TURN_TIME := 2.5
## The first open's lesson (Survey.teaching): the view starts close on Earth, a ghost drag runs to the
## Moon (Universe) and HINT_DRAG stands over the controls (`Lesson`); both rest while interns fly to or
## convert the Moon (Survey.moon_underway). Once the Moon is ours the camera eases out to the whole
## system, and boss papers (THE MOON IS AN ASSET) wait LESSON_OUT s for it (lesson_over).
## While Earth has no drone to drag (the first tick, or the one sent elsewhere before the free
## replacement, Survey.FREE_DRONE), HINT_PAYLOAD stands there instead.
const HINT_DRAG := "DRAG FROM EARTH TO THE MOON. YOUR INTERN TURNS IT INTO CABBAGE."
const HINT_PAYLOAD := "NO INTERN AT EARTH RIGHT NOW. A NEW ONE ARRIVES SHORTLY."
const LESSON_OUT := 1.5
## The one-time hint slip after SELF-REPLICATION CLAUSE, in the hover slip; seen (save.tooltips_seen)
## once a drag sends.
const HINT_SEND := "GREEN BODIES HIRE INTERNS. CLICK ONE, PICK 100 / 50 / 25 % AND DRAG TO ANOTHER BODY."
## The handles lesson (GALAXY): while a body's handles are out, until the first GALAXY drag sends or picks
## a share (save.tooltips_seen, SurveyInput._lesson_done), this stands over the controls (`Lesson`).
const HINT_HANDLES := "DRAG FROM YOUR BODY. DROP ON A HANDLE TO PICK 100 / 50 / 25 %, ON A BODY TO SEND."
## OVERFLOW's tutorial (GALAXY, once OVERFLOW is stamped and the handles lesson is done: overflow_lesson),
## in `Lesson`, never locking the board: the view pans once per open onto the fullest owned body
## (overflow_body) with HINT_FULL (HINT_WHEN_FULL while it is not full), joined by HINT_CLICK after
## OVERFLOW_STEP s; with any body's handles out a ghost drag runs from its OVERFLOW handle onto the next
## body (overflow_next) under HINT_OVERFLOW; the first route drawn ends it (save.tooltips_seen gets
## HINT_OVERFLOW, SurveyInput.standing_release) and pulses that route under HINT_ROUTED
## (SurveyInput.routed_left). A save already routing when it would start never sees it.
const HINT_FULL := "THIS BODY IS FULL. IT HAS STOPPED HIRING INTERNS."
const HINT_WHEN_FULL := "WHEN FULL, A BODY STOPS HIRING INTERNS."
const HINT_CLICK := "CLICK IT TO BRING OUT ITS HANDLES."
const HINT_OVERFLOW := "DRAG OVERFLOW ONTO THE NEXT BODY."
const HINT_ROUTED := "ITS SPARE INTERNS NOW GO THERE."
const OVERFLOW_STEP := 3.0
## The gestures the HELP tab's panel lists (there is no line of them on the board): the three core ones
## from the first look, then each further one only once it works (controls): the cancel with
## SELF-REPLICATION CLAUSE, the redirect on SYSTEM once a body is converted, OVERFLOW (its
## handle on a pressed body) on a lane tier with OVERFLOW, and the directive once the HEAD OFFICE is up.
## Each says in plain words which button, from where, to where, and what
## it does. A new gesture is announced on the tape by its short HELP name only (CONTROL_TAPE: one line,
## the rule itself is the HELP row marked NEW) for ANNOUNCE_TIME s while the HELP tab pulses for NEW_TIME
## s; seen once (save.tooltips_seen), it never is again.
const CONTROLS_CORE: Array[String] = ["CLICK YOUR BODY: PICK 100 / 50 / 25 % AND DRAG TO ANOTHER BODY",
		"DOUBLE-CLICK A BODY OR TURN THE WHEEL: ZOOM IN / OUT", "DRAG EMPTY SPACE: MOVE THE VIEW"]
const CONTROLS_SHIFT := "HOLD SHIFT WHILE DRAGGING: SEND HALF"
const CONTROLS_CANCEL := "RIGHT-CLICK OR ESC: CANCEL A DRAG"
## The HELP panel's row of each gesture: [the gesture, bold caps; what it does, sentence case].
const CONTROLS_HELP := {
	CONTROLS_CORE[0]:
			["DRAG FROM A HANDLE", "Click your body, pick 100, 50 or 25 % and drag it onto another body."],
	CONTROLS_CORE[1]: ["DOUBLE-CLICK / WHEEL", "Zoom in on a body, or back out."],
	CONTROLS_CORE[2]: ["DRAG EMPTY SPACE", "Move the view."],
	CONTROLS_SHIFT: ["SHIFT + DRAG", "Send half of the body's interns."],
	CONTROLS_CANCEL: ["ESC / RIGHT-CLICK", "Cancel a drag."],
	CONTROLS_REDIRECT: ["DRAG A FLIGHT", "Turn interns in flight toward another body."],
	CONTROLS_ROUTE:
			["OVERFLOW HANDLE", "Click your body, drag it onto another. Once full, the body sends its new hires there."],
	CONTROLS_DIRECTIVE:
			["CLICK A CLUSTER", "Queue it for the Head Office's beam. Right-click its number to take it back."],
}
const HELP_ROW := preload("res://entities/telescope/help_row.tscn")
## How long a newly unlocked gesture stays marked NEW in the HELP panel (s).
const HELP_NEW_TIME := 90.0
const CONTROLS_REDIRECT := "DRAG INTERNS IN FLIGHT ONTO A BODY: CHANGE THEIR TARGET"
## OVERFLOW on a lane tier: the pressed body's OVERFLOW handle dragged onto another body draws its
## route (SurveyInput).
const CONTROLS_ROUTE := "OVERFLOW: CLICK YOUR BODY, DRAG FROM THE OVERFLOW HANDLE"
const CONTROLS_DIRECTIVE := "CLICK A CLUSTER: QUEUE IT FOR THE HEAD OFFICE'S BEAM · RIGHT-CLICK ITS NUMBER: REMOVE IT"
const CONTROL_TAPE := "NEW CONTROL: %s · SEE HELP"
const ANNOUNCE_TIME := 9.0
const NEW_TIME := 6.0
## How much brighter the pulsing HELP tab gets at its peak.
const PULSE_GLOW := 0.35
## The newest survey tape line (Survey.taped: walkouts, battles, raids, suggestions) shows under the
## slip for this long. The tape is one line of news (`TapeLine`) and at most one memo line (`Note`):
## neither wraps, a longer line ends in an ellipsis, and every memo is written to fit.
const TAPE_TIME := 4.0
## The first time each status word shows on the board, its one-line memo stands under the tape
## (`Note`) for NOTE_TIME s, once per save (save.tooltips_seen holds the memo).
const NOTE_TIME := 10.0
const NOTE_OVERSTAFFED := "MEMO: OVERSTAFFED. MORE INTERNS THAN WORK. THE REST STAND AROUND. SEND THEM ELSEWHERE."
const NOTE_CHARGE := "MEMO: THE CHARGE FILLS BY ITSELF. AT 100% THE HEAD OFFICE FIRES ON THE NEXT QUEUED CLUSTER."
const NOTE_EMPLOYEE := "MEMO: INTERN 1 IS EMPLOYEE OF THE MONTH. THE NAME TAG IS THE ENTIRE REWARD."

## FINAL DIRECTIVE: HOME MARKET (final_directive): the charge before the shot, the beam's hold on
## the camera before the hard cut to the desk (s), and the longest the turn may take before the shot
## goes anyway (s: above the worst case, 180 degrees and a 90-degree tip-up at Universe.FINALE_TURN
## plus the charge, about 41 s: it never fires before it is aimed).
const FINALE_CHARGE := 2.5
const FINALE_HOLD := 1.2
const FINALE_LONGEST := 50.0
## How far the beam's green floods the lens (`BeamFlash`'s alpha) by the cut.
const FINALE_FLOOD := 0.9
## The directive's line on the survey tape.
const FINALE_TAPE := "DIRECTIVE %04d ISSUED TO HOME MARKET"

var survey := Survey.new()
## FINAL DIRECTIVE is playing: the view takes no input and has no way out.
var finale := false
## The tier whose board the survey has loaded (a turn loads the next one).
var _board_tier := 0
## Seconds the newest tape line has left under the slip.
var _tape_left := 0.0
## Seconds the status memo has left under the tape.
var _note_left := 0.0
## A battle's tape line waits for its fight to play out on the board (Universe.FIGHT_TIME): the next line
## taped after a `fought` is held until `_hold_until` (sim s; -1: none), then [line, sim time] in `_held`.
var _hold_until := -1.0
var _held: Array = []
## Gestures new on the bottom line: key -> seconds left of their NEW_TIME.
var _new_left := {}
## Gestures the HELP panel marks NEW: key -> seconds left of HELP_NEW_TIME.
var _help_new := {}
## What the HELP panel's rows were built for ([gestures, NEW keys, locale]): rebuilt when it changes.
var _help_state: Array = []

var _fade: Tween
## The view has switched the desk's 3D off (_cover_desk).
var _covering := false
var _refocus: Tween
## The refocus started by the launch (launch_locked holds the view until it ends).
var _launch_refocus: Tween
var _slide: Tween
## How far the desk is damped (0..1).
var _damped := 0.0
## Seconds the view has run (its sounds' clock), each sound's next allowed play on it, and whether a
## raid was already warned of.
var _sound_clock := 0.0
var _sound_next := {}
var _raid_warned := false
## OVERFLOW's tutorial: the body it pans to this open (-1: not yet), and the s since.
var _overflow_body := -1
var _overflow_since := 0.0

@onready var _back: Button = %Back
@onready var _site: LaunchSite = %World/LaunchSite
@onready var _universe: Universe = %World/Universe
@onready var _eyepiece: ColorRect = $Focus
@onready var _focus: ShaderMaterial = _eyepiece.material
## The eyepiece in focus (telescope_vignette): the same picture as _focus at defocus 0, without the
## full-screen copy of the screen it needs to blur. _set_defocus swaps between them.
@onready var _in_focus: ShaderMaterial = preload("res://assets/shaders/telescope_vignette.tres")
@onready var _owned: Control = %Owned
@onready var _owned_label: Label = %OwnedLabel
@onready var _stage: Label = %Stage
@onready var _owned_bar: ProgressBar = %OwnedBar
@onready var _tape_line: Label = %TapeLine
@onready var _note: Label = %Note
@onready var _tick: AudioStreamPlayer = $Tick
@onready var _mouse: SurveyInput = %World/Universe/SurveyInput
@onready var _tab: Button = %SurveyTab
## The SURVEY tab's look while the sheet is out: it reads UNIVERSE (back to the board) with these icons.
@export var survey_icon: Texture2D
@export var universe_icon: Texture2D
@onready var _sheet: Control = %SurveySheet
@onready var _beam_flash: ColorRect = $BeamFlash
@onready var _help_button: Button = %Help
@onready var _help: Control = %HelpPanel
@onready var _help_rows: VBoxContainer = %HelpControls
@onready var _lesson: Label = %Lesson
@onready var _sounds: Node = $Sounds


func _ready() -> void:
	visibility_changed.connect(_cover_desk)  # A hard cut (FINAL DIRECTIVE's hide) shows the desk that frame.
	_set_defocus(0.0)
	visible = false
	modulate.a = 0.0
	for button: Button in [_back, _tab, _help_button]:
		button.pressed.connect(play_sound.bind(&"Tab"))
	_back.pressed.connect(close)
	_site.launched.connect(rocket_launched)
	_site.to_desk.connect(func() -> void:
		play_sound(&"Tab")
		close())
	_tab.pressed.connect(func() -> void: open_sheet(not sheet_open()))
	_help_button.pressed.connect(func() -> void: show_help(not help_open()))
	_mouse.gestured.connect(play_sound)
	_help_button.pressed.connect(func() -> void: SaveManager.save.help_opened += 1)  # The OPERATING MANUAL memo.
	survey.load_from(SaveManager.save)
	survey.load_board(_universe.board(survey.tier))
	_board_tier = survey.tier
	_mouse.survey = survey
	survey.taped.connect(show_tape)
	_tape_line.gui_input.connect(_on_tape_input)
	survey.fought.connect(_on_fought)
	survey.captured.connect(play_sound.bind(&"Captured").unbind(1))
	survey.captured.connect(lesson_over.unbind(1))
	survey.sent.connect(func(f: Survey.Fleet) -> void:
		if not f.hand:
			play_sound(&"Standing"))
	_show_universe(SaveManager.save.rocket_launched)


## The handles lesson shows on `of`'s board: GALAXY, a body's handles out (`handles_out`), and no GALAXY
## drag has sent or picked a share yet (HINT_HANDLES).
static func handles_lesson(of: Survey, handles_out: bool) -> bool:
	return handles_out and of.tier == 1 and not of.save.tooltips_seen.has(HINT_HANDLES)


## OVERFLOW's tutorial is due on `of`'s board: GALAXY, OVERFLOW stamped, the handles lesson done, and no
## route drawn since (HINT_OVERFLOW).
static func overflow_lesson(of: Survey) -> bool:
	var seen := of.save.tooltips_seen
	return of.tier == 1 and Survey.stamped(of.save, Survey.CARD_ORDERS) and seen.has(HINT_HANDLES) 			and not seen.has(HINT_OVERFLOW)


## The body OVERFLOW's tutorial points at: ours with a whole intern on it (its handles come out), the
## fullest against its cap (a full one first); -1 if none.
static func overflow_body(of: Survey) -> int:
	var best := -1
	var best_fill := -1.0
	for i in of.owner.size():
		if of.owner[i] != Survey.OURS or of.drones[i] < 1.0:
			continue
		var fill := of.drones[i] / maxf(of.hire_cap(i), 0.001)
		if fill > best_fill:
			best = i
			best_fill = fill
	return best


## The body the ghost drag from body `i`'s OVERFLOW handle lands on: the nearest lane neighbour a route
## reaches; -1 if none.
static func overflow_next(of: Survey, i: int) -> int:
	var best := -1
	var best_d := INF
	for j in of.board_lanes[i] if i < of.board_lanes.size() else PackedInt32Array():
		var d := of.position(i).distance_to(of.position(j))
		if of.reachable(i, j) and d < best_d:
			best = j
			best_d = d
	return best


## OVERFLOW's tutorial this frame (overflow_lesson): its hint ("" while it is not on), panning to its body
## once per open and running the ghost drag while handles are out.
func _overflow_hint(delta: float) -> String:
	if _mouse.routed_left > 0.0:
		return HINT_ROUTED
	if not overflow_lesson(survey):
		return ""
	if survey.standing.count(-1) < survey.standing.size():  # Already routing (a save from before it): seen.
		survey.save.tooltips_seen.append(HINT_OVERFLOW)
		return ""
	var board := _universe.board(survey.tier)
	var out := _mouse.tabs_on if _mouse.tabs_on != null else _mouse.routing
	if out != null and out.index >= 0:
		var next := overflow_next(survey, out.index)
		var from := _mouse.route_handle()
		if next >= 0 and from.is_finite():
			_universe.show_ghost(from, board[next].centre(), SurveyInput.pixel_size(_universe.camera, from))
		return HINT_OVERFLOW
	if _overflow_body < 0 or survey.owner[_overflow_body] != Survey.OURS:
		_overflow_body = overflow_body(survey)
		_overflow_since = 0.0
		if _overflow_body < 0:
			return ""
		_universe.pan_to(board[_overflow_body])
	_overflow_since += delta
	var full := survey.drones[_overflow_body] >= survey.hire_cap(_overflow_body)
	var line := tr(HINT_FULL if full else HINT_WHEN_FULL)
	return line if _overflow_since < OVERFLOW_STEP else line + "
" + tr(HINT_CLICK)


## A capture: the first body ours on SYSTEM (the Moon, ending the lesson) holds boss papers LESSON_OUT s
## while the view eases out to the whole system.
func lesson_over() -> void:
	if survey.tier == 0 and survey.save.bodies_converted == 1:
		BossReport.hold = maxf(BossReport.hold, LESSON_OUT)


func _process(delta: float) -> void:
	_sound_clock += delta
	var damp := move_toward(_damped, 1.0 if visible else 0.0, delta / (DAMP_IN if visible else DAMP_OUT))
	if damp != _damped:
		_damped = damp
		WarSheet.duck(damp, DAMPED, &"telescope")
	_cover_desk()
	if SaveManager.save.rocket_launched:
		_file_tier()
		survey.step(delta)
	while not _held.is_empty() and survey.time >= float(_held[0][1]):
		_tape_now(_held.pop_front()[0])
	var raid := Universe.raid_soon(survey)
	if raid and not _raid_warned:
		play_sound(&"Raid")
	_raid_warned = raid
	if not visible:
		return
	# Before the launch the site's own TO DESK sign leads back; the tab row comes with the universe.
	_back.visible = showing_universe() and not finale and not launch_locked()
	if SaveManager.save.rocket_launched:
		_universe.sync(survey)
		_reveal_station()
	_owned_label.text = owned_text(SaveManager.save.universe_owned)
	_stage.text = stage_text()
	_tape_left -= delta
	_tape_line.visible = _tape_left > 0.0
	_note_left -= delta
	if _note_left <= 0.0 and showing_universe() and not sheet_open() and not finale:
		var memo := status_note(survey)
		if memo != "":
			survey.save.tooltips_seen.append(memo)
			_note.text = tr(memo)
			_note_left = NOTE_TIME
	_note.visible = _note_left > 0.0
	var nodes := survey.owner.size()
	_owned_bar.value = 100.0 * survey.owner.count(Survey.OURS) / nodes if nodes > 0 else 0.0
	# The upgrade sheet waits out the first lesson (Survey.teaching): nothing leads away from the Moon.
	_tab.visible = showing_universe() and Survey.stamped(SaveManager.save, Survey.CARD_REPLICATION) and not finale \
			and not survey.teaching()
	var board_on := showing_universe() and not sheet_open() and not finale and survey.started()
	if board_on:
		_announce_controls()
		for key: String in _new_left.keys():
			_new_left[key] -= delta
			if _new_left[key] <= 0.0:
				_new_left.erase(key)
		for key: String in _help_new.keys():
			_help_new[key] -= delta
			if _help_new[key] <= 0.0:
				_help_new.erase(key)
		# The HELP tab pulses brighter while a gesture is new; never fainter, so it never looks disabled.
		var pulse := 1.0 + PULSE_GLOW * absf(sin(Time.get_ticks_msec() / 1000.0 * 4.0))
		_help_button.modulate = Color(pulse, pulse, pulse * 0.9) if not _new_left.is_empty() else Color.WHITE
	_help_button.visible = board_on  # The HELP tab, beside TO DESK on the bottom edge, while the board shows.
	_help.visible = _help.visible and board_on
	if _help.visible:
		_fill_help()
	var handles := board_on and handles_lesson(survey, _mouse.tabs_on != null and _mouse.routing == null)
	var overflow := _overflow_hint(delta) if board_on and not handles else ""
	_lesson.visible = (board_on and survey.teaching() and not survey.moon_underway()) or handles or overflow != ""
	if _lesson.visible:
		_lesson.text = HINT_HANDLES if handles else overflow if overflow != "" 				else HINT_DRAG if survey.drones[0] >= 1.0 else HINT_PAYLOAD
	if showing_universe():
		_mouse.refresh(get_viewport().gui_get_hovered_control() == $Lens)
	var hovered := _universe.hovered
	if showing_universe():
		var tip := hover_tip(hovered) if not sheet_open() else ""
		if sheet_open():
			tip = (_sheet as SurveyTree).hover_tip()
		if _mouse.refusal_left > 0.0 and not sheet_open() and not tip.contains(tr(_mouse.refusal)):  # OUT OF SCOPE may already be its line.
			tip = tr(_mouse.refusal) + ("\n" + tip if tip != "" else "")
		Hand.show_tip(tip)
	else:
		var rocket := _site.get_node_or_null(^"RocketSite/Rocket") as RocketSite
		Hand.show_tip(rocket.hovered_tip() if rocket != null else "")


func open() -> void:
	if visible:
		return
	if _refocus == null or not _refocus.is_running():
		_show_universe(SaveManager.save.rocket_launched)
	if SaveManager.save.rocket_launched:
		_universe.sync(survey)
		_reveal_station()
	_overflow_body = -1  # OVERFLOW's tutorial pans to its body again on this look.
	visible = true
	_fade_to(1.0)


## Leaves for the desk; an open SURVEY sheet is put away, so the next look opens on the board.
func close() -> void:
	if not visible or launch_locked():
		return
	open_sheet(false)
	_fade_to(0.0).tween_callback(hide)
	visible = modulate.a > 0.0  # Shut at once if it never faded in (a test, a frame-zero close).
	_cover_desk()


## FINAL DIRECTIVE: HOME MARKET, the telescope's part (await it): the view opens on UNIVERSE with
## no way out (no TO DESK, no SURVEY tab, no Esc, no drags), the HEAD OFFICE turns to the camera at
## its fixed slow rate (Universe.start_finale), charges for FINALE_CHARGE s and fires down the
## camera's line; FINALE_HOLD s later the view is gone on one frame (the hard cut to the desk).
func final_directive() -> void:
	finale = true
	open_sheet(false)
	_mouse.cancel()
	_mouse.process_mode = Node.PROCESS_MODE_DISABLED
	_back.visible = false
	open()
	_universe.start_finale(survey.station_yaw)
	var waited := 0.0
	while not _universe.finale_aimed() and waited < FINALE_LONGEST:
		await get_tree().process_frame
		waited += get_process_delta_time()
	var charge := create_tween()
	charge.tween_property(_universe, "finale_charge", 1.0, FINALE_CHARGE)
	await charge.finished
	_universe.finale_firing = true
	show_tape(finale_line(SaveManager.save))  # Counted and taped when the file closes (FinalDirective.close_file): a replay counts it once.
	_beam_flash.visible = true  # Down the barrel the beam is no line but a green fill of the lens.
	_beam_flash.color.a = 0.0
	var flood := create_tween()
	flood.tween_property(_beam_flash, "color:a", FINALE_FLOOD, FINALE_HOLD).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await flood.finished
	if _fade != null:
		_fade.kill()
	modulate.a = 0.0
	hide()
	_beam_flash.visible = false
	_universe.end_finale()
	_back.visible = true
	_mouse.process_mode = Node.PROCESS_MODE_INHERIT
	finale = false


## The final directive's tape line for `save`: the next directive number (FINALE_TAPE).
static func finale_line(save: SaveGame) -> String:
	return TranslationServer.translate(FINALE_TAPE) % (save.directives_issued + 1)


func showing_universe() -> bool:
	return _universe.visible


## The rocket has flown off (LaunchSite.launched): it is on the books at once, and the telescope
## refocuses onto the universe.
func rocket_launched() -> void:
	UpgradeDesk.launch(SaveManager.save)
	BossReport.hold = maxf(BossReport.hold, CLOSE_TIME + HOLD_TIME + OPEN_TIME)  # The instructions wait for the refocus.
	_refocus_to(_show_universe.bind(true))
	_launch_refocus = _refocus


## The rocket is counting down or climbing, or the refocus after it still runs: the view cannot be
## left (no TO DESK, no Esc), so the launch is seen through and never heard over the desk.
func launch_locked() -> bool:
	var rocket := _site.get_node_or_null(^"RocketSite/Rocket") as RocketSite
	return (rocket != null and rocket.launching()) or (_launch_refocus != null and _launch_refocus.is_running())


## A sealed tier files itself (Survey.sealed, no dial): the survey advances onto the next tier's
## Planets (Survey.advance loads them and opens the board), open or closed; a sealed SYSTEM only once
## its desk card is stamped (UpgradeDesk.tier_turns). With the view open the
## camera backs off ×20 (the old board shrinks to a dot) and the refocus turns it over to the new
## board; closed, the next open simply shows it (Universe.sync), as does a load.
func _file_tier() -> void:
	if survey.sealed and survey.tier == _board_tier and survey.tier + 1 < Survey.TIERS.size() \
			and UpgradeDesk.tier_turns(SaveManager.save, survey.tier):  # SYSTEM waits for ACQUISITION: THE MILKY WAY.
		var next := _universe.board(survey.tier + 1)
		if not next.is_empty():
			survey.advance(next)
	if survey.tier == _board_tier:
		return
	_board_tier = survey.tier
	for held: Array in _held:  # The new board's clock starts again: nothing waits on the old one's fights.
		_tape_now(held[0])
	_held.clear()
	if visible and showing_universe():
		_mouse.cancel()
		_universe.dolly_out()
		_refocus_to(_universe.end_turn, TURN_TIME - CLOSE_TIME)


## THE HEAD OFFICE's commissioning reveal plays once on screen: the first frame UNIVERSE shows with the
## station commissioned (behind the shut iris of the turn, when THE STALK lands later with the view
## open, or at the next open after a turn filed closed, a load or a quit: save.station_revealed).
func _reveal_station() -> void:
	var save := SaveManager.save
	if survey.station_on() and not save.station_revealed and showing_universe() and not _universe.turning():
		save.station_revealed = true
		_universe.commission()


## The refocus (Focus): after `delay` s the iris shuts with focus-ring ticks, `swap` runs behind it,
## and it opens again.
func _refocus_to(swap: Callable, delay := 0.0) -> void:
	if _refocus != null:
		_refocus.kill()
	_refocus = create_tween()
	_refocus.tween_interval(delay)
	_refocus.tween_method(_set_defocus, 0.0, 1.0, CLOSE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	for i in TICKS:
		_refocus.parallel().tween_callback(_tick.play).set_delay(CLOSE_TIME * i / TICKS)
	_refocus.tween_callback(swap)
	_refocus.tween_interval(HOLD_TIME)
	_refocus.tween_method(_set_defocus, 1.0, 0.0, OPEN_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for i in TICKS:
		_refocus.parallel().tween_callback(_tick.play).set_delay(OPEN_TIME * i / TICKS)


const NBSP := "\u00a0"


## The slip's line: the survey tape, the share owned with every leading zero (Num.percent), and under
## 1 % the same share in plain words below it (Num.share: "= 1 IN 1 NONILLION").
func owned_text(percent: float) -> String:
	var line := tr("UNIVERSE OWNED %s") % (Num.percent(percent) + "%")
	return line + ("\n= " + Num.share(percent) if percent > 0.0 and percent < 1.0 else "")


## The slip's second line: the stage (the tier, which files itself once sealed: no dial), its bodies
## ours, and the speck scale ("SYSTEM · 9/13 BODIES · 1 SPECK = 1 DRONE"; not on UNIVERSE, whose line
## is long enough with the charge: one drone is lost in a 25-drone speck anyway); then the works council
## forming and its countdown while a walkout is announced (kept on one line with its place: NBSP), and
## the grievances the seal waits for.
func stage_text() -> String:
	var bodies := tr("%d/%d BODIES") % [survey.owner.count(Survey.OURS), survey.size()]
	var parts: Array[String] = [tr(Survey.TIERS[survey.tier]), bodies]
	if survey.tier < 2:
		parts.append(speck_text(survey.tier))
	if survey.walk_at >= 0.0 and survey.walk_from >= 0:
		var at := tr(survey.title_of(survey.walk_from))
		var left := (tr("%d S") % ceili(survey.walk_at - survey.time)).replace(" ", NBSP)
		parts.append(tr("WORKS COUNCIL FORMING AT %s") % at + NBSP + "·" + NBSP + left)
	if survey.started() and survey.old_grievances() > 0:
		parts.append(tr("OUTSTANDING GRIEVANCES: %d") % survey.old_grievances())
	if survey.station_on() and not survey.sealed:  # Sealed: nothing left to charge for.
		parts.append(charge_text(survey.charge_fraction()))
	return " · ".join(parts)


## Every gesture the player has (keys, in order; the ? panel lists them): CONTROLS_CORE, then each one
## that works now.
static func controls(of: Survey) -> Array[String]:
	var save := of.save
	var out := CONTROLS_CORE.duplicate()
	if Survey.stamped(save, Survey.CARD_REPLICATION):
		out.append(CONTROLS_SHIFT)
		out.append(CONTROLS_CANCEL)
	if of.tier == 0 and save.bodies_converted >= 1:
		out.append(CONTROLS_REDIRECT)
	if of.tier > 0 and Survey.stamped(save, Survey.CARD_ORDERS):
		out.append(CONTROLS_ROUTE)
	if of.station_on():
		out.append(CONTROLS_DIRECTIVE)
	return out


## Every gesture the player has as plain text (controls, translated).
func controls_text() -> String:
	return " · ".join(controls(survey).map(func(key: String) -> String: return tr(key)))


## The HELP panel's rows (help_row.tscn): one per gesture the player has, the gesture in bold caps on the
## left and what it does on the right (CONTROLS_HELP), marked NEW for HELP_NEW_TIME s after it unlocks.
## Rebuilt only when the gestures or the NEW marks change.
func _fill_help() -> void:
	var keys := controls(survey)
	var state: Array = [keys, _help_new.keys(), TranslationServer.get_locale()]
	if state == _help_state:
		return
	_help_state = state
	for row in _help_rows.get_children():
		row.free()
	for key in keys:
		var row: Control = HELP_ROW.instantiate()
		(row.get_node("Gesture") as Label).text = tr(CONTROLS_HELP[key][0])
		(row.get_node("Effect") as Label).text = tr(CONTROLS_HELP[key][1])
		(row.get_node("New") as Label).visible = _help_new.has(key)
		_help_rows.add_child(row)


## The ? panel is open.
func help_open() -> bool:
	return _help.visible


## Opens or closes the ? panel, with a paper sound.
func show_help(on: bool) -> void:
	if on != help_open():
		_help.visible = on
		play_sound(&"SheetOut" if on else &"SheetBack")


## Plays sound `what` (the node of that name under `Sounds`, on the clear War bus) while the view shows,
## at most once every SOUND_GAP s (OVERFLOW going out: STANDING_GAP). False if it did not play.
func play_sound(what: StringName) -> bool:
	var player := _sounds.get_node_or_null(NodePath(String(what))) as AudioStreamPlayer
	if player == null or not visible or _sound_clock < float(_sound_next.get(what, 0.0)):
		return false
	_sound_next[what] = _sound_clock + (STANDING_GAP if what == &"Standing" else SOUND_GAP)
	player.play()
	return true


## Gestures that are new to the player (not core, not in save.tooltips_seen) are marked
## seen, start their NEW_TIME and go on the tape.
func _announce_controls() -> void:
	var save := survey.save
	var fresh: Array[String] = []
	for key in controls(survey):
		if not CONTROLS_CORE.has(key) and not save.tooltips_seen.has(key):
			save.tooltips_seen.append(key)
			_new_left[key] = NEW_TIME
			_help_new[key] = HELP_NEW_TIME
			fresh.append(tr(CONTROLS_HELP[key][0]))
	if not fresh.is_empty():
		show_tape(tr(CONTROL_TAPE) % ", ".join(fresh), ANNOUNCE_TIME)


## The HEAD OFFICE's charge (0..1) on the stage line, in whole percent, never rounded up to ready.
func charge_text(charge: float) -> String:
	return tr("DIRECTIVE CHARGE %d%%") % floori(100.0 * clampf(charge, 0.0, 1.0))


## Puts the newest survey tape line under the slip for `seconds` s (TAPE_TIME); a battle's line (the one
## right after a `fought`) waits until its fight has played out on the board.
func show_tape(line: String, seconds := TAPE_TIME) -> void:
	if _hold_until >= 0.0:
		_held.append([line, _hold_until])
		_hold_until = -1.0
		return
	_tape_now(line, seconds)


func _tape_now(line: String, seconds := TAPE_TIME) -> void:
	_tape_line.text = line
	_tape_left = seconds
	play_sound(&"Tape")


func _on_tape_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		follow_tape()


## A click on the tape line: the camera goes to the body the line names (Universe.flagged, while its
## pulse runs); false when the line names none.
func follow_tape() -> bool:
	var body := Universe.flagged(survey)
	if body < 0 or not showing_universe() or _mouse.lesson_holds():
		return false
	_universe.select(_universe.board(survey.tier)[body])
	return true


## A fight (Survey.fought) plays on the board, and its WON / LOST line is held until it ends.
func _on_fought(f: Survey.Fight) -> void:
	_universe.fight(f)
	_hold_until = f.at + Universe.FIGHT_TIME
	play_sound(&"Fight")
	create_tween().tween_callback(play_sound.bind(&"Won" if f.won else &"Lost")).set_delay(Universe.FIGHT_TIME)


## The memo for the first status word now on `of`'s board not yet explained on this save (""
## for none): OVERSTAFFED on GALAXY, EMPLOYEE OF THE MONTH's tag below UNIVERSE, the
## DIRECTIVE CHARGE once the HEAD OFFICE is up.
static func status_note(of: Survey) -> String:
	if not of.started():
		return ""
	var seen := of.save.tooltips_seen
	var on := {}
	if of.tier == 1:
		for i in of.size():
			if of.overstaffed(i):
				on[NOTE_OVERSTAFFED] = true
				break
	if of.tier < 2 and SurveyTree.level(of.save, "employee_month") > 0:
		on[NOTE_EMPLOYEE] = true
	if of.station_on() and not of.sealed:
		on[NOTE_CHARGE] = true
	for memo: String in [NOTE_OVERSTAFFED, NOTE_CHARGE, NOTE_EMPLOYEE]:
		if on.has(memo) and not seen.has(memo):
			return memo
	return ""


## How many drones one speck on board `tier` stands for (Survey.SPECK).
func speck_text(tier: int) -> String:
	var n: int = Survey.SPECK[tier]
	return tr("1 SPECK = 1 DRONE") if n == 1 else tr("1 SPECK = %s DRONES") % Num.text(n)


## A hiring rate (interns/s) as the slip writes it: two decimals while small, the short scale from a
## thousand on (Num.big).
static func rate_text(rate: float) -> String:
	return Num.dec(rate, 2) if rate < 1000.0 else Num.big(rate)


## The hover slip for the hovered body `planet` (null: none): "" over the selected body (its ring and
## share handles are out, and a slip would cover them), while the cursor is on a handle and while a drag
## is under way (its line and odds speak for it); any other body still gets its survey_tip.
func hover_tip(planet: Planet) -> String:
	if planet == null or planet == _mouse.selected or planet == _mouse.tabs_on or _mouse.hovered_tab >= 0 or _mouse.dragging != null:
		return ""
	return survey_tip(planet)


## The hover slip over `planet`: its name, its mass, then whose it is in plain words (drones on site
## and building, or the resistance left), the ETA while a drag is live, and the hint slips.
func survey_tip(planet: Planet) -> String:
	var i := planet.index
	var lines: Array[String] = [tr(planet.title)]
	if i < 0 or not survey.started():
		return lines[0]
	var save := survey.save
	var m := survey.mass(i)
	lines.append(tr("MASS %s EARTHS") % (Num.big(m) if m >= 1000.0 else Num.dec(m, 4)))
	if survey.owner[i] == Survey.OURS:
		lines.append(tr("COMPANY PROPERTY"))
		lines.append(tr("DRONES ON SITE %s") % Num.big(survey.drones[i]))
		if survey.route_paused(i):
			lines.append(tr("ROUTE PAUSED: RIVALS ON IT"))
		if Universe.raid_soon(survey) and survey.raid_incoming(i) > 0.0:
			lines.append(tr("RAID: %s") % Universe.threat_text(survey, i, true))
		var rate := survey.hire_rate(i)
		if rate > 0.0:  # Its own line: the slip never wraps "/S" alone.
			lines.append(tr("HIRES %s INTERNS/S") % rate_text(rate))
	elif survey.tier == 2 and survey.is_holding(i) and survey.owner[i] == Survey.GREY:
		lines.append_array(holding_lines(i))
	elif survey.owner[i] == Survey.UNAFFILIATED:
		lines.append(tr("UNAFFILIATED · ON STRIKE"))
		lines.append(tr("PICKETS ON SITE %s") % Num.big(survey.drones[i]))
		if survey.drones[i] >= 1.0:
			lines.append(tr("FOR 90%%: SEND %s") % Num.big(survey.to_win(i)))
	else:
		var from_body := _mouse.dragging.index if _mouse.dragging != null and _mouse.dragging.index >= 0 else 0
		var out := Survey.NO_STANDING if survey.tier > 0 else Survey.OUT_OF_SCOPE if survey.lesson_allows(i) else Survey.MOON_FIRST  # Grey holdings: holding_lines.
		lines.append(tr("NOT YET CABBAGE") if survey.reachable(from_body, i) else tr(out))
		lines.append(tr("ACQUISITION EFFORT %s") % Num.big(ceilf(survey.resist[i])))
		if survey.drones[i] >= 1.0:
			lines.append(tr("DRONES ON SITE %s") % Num.big(survey.drones[i]))
	var coming := survey.arriving()[i]
	if coming >= 1.0:
		lines.append(tr("DRONES EN ROUTE %s") % Num.big(floorf(coming)))
	var from := _mouse.dragging
	if from != null and from != planet and from.index >= 0 and survey.reachable(from.index, i):
		lines.append(tr("ETA %s s") % Num.dec(survey.flight_time(from.index, i), 1))
	# The send hint only where dragging sends half, until the head office takes over on tier 2 (the
	# first drag is taught by the lesson, `Lesson`).
	if survey.tier < 2 and survey.owner[i] == Survey.OURS and Survey.stamped(save, Survey.CARD_REPLICATION) \
			and not save.tooltips_seen.has(HINT_SEND):
		lines.append(tr(HINT_SEND))
	return "\n".join(lines)


## A grey holding's slip lines: only the HEAD OFFICE closes it, one sign-off per shot
## (AWAITING SIGN-OFF n/need: 1 to 3 shots by its size).
func holding_lines(i: int) -> Array[String]:
	return [tr("HOLDING · HEAD OFFICE ONLY"),
			tr("AWAITING SIGN-OFF %d/%d") % [survey.signoffs[i], survey.signoffs_needed(i)]]


func sheet_open() -> bool:
	return _sheet.visible


## Slides the SURVEY sheet in over the board (or back out).
func open_sheet(on: bool) -> void:
	if on == sheet_open():
		return
	if _slide != null:
		_slide.kill()
	_sheet.visible = on
	play_sound(&"SheetOut" if on else &"SheetBack")
	_tab.text = "UNIVERSE" if on else "SURVEY"
	_tab.icon = universe_icon if on else survey_icon
	if on:
		_mouse.refusal_left = 0.0  # A refusal from before the sheet never shows over it.
		_sheet.position.x = size.x
		_slide = create_tween()
		_slide.tween_property(_sheet, "position:x", 0.0, SHEET_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_defocus(amount: float) -> void:
	_focus.set_shader_parameter(&"defocus", amount)
	_eyepiece.material = _focus if amount > 0.0 else _in_focus


## While the view covers the whole screen (shown, faded all the way in) the desk's 3D world behind it is
## not drawn at all (its viewport's disable_3d); it is again from the first frame the view fades or
## hides. The game behind keeps running: only the picture nobody can see is skipped.
func _cover_desk() -> void:
	var covered := is_visible_in_tree() and modulate.a >= 1.0 and not (_fade != null and _fade.is_running())
	if covering_desk() != covered:
		get_viewport().disable_3d = covered
	_covering = covered


## The desk's 3D is switched off behind the view (_cover_desk).
func covering_desk() -> bool:
	return _covering and get_viewport().disable_3d


func _exit_tree() -> void:
	if _damped > 0.0:
		_damped = 0.0
		WarSheet.duck(0.0, DAMPED, &"telescope")  # The scene left (a load, the menu): the desk is clear at once.
	if covering_desk():
		get_viewport().disable_3d = false
	_covering = false


func _show_universe(on: bool) -> void:
	_site.visible = not on
	_site.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	_universe.visible = on
	_universe.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	(_universe.camera if on else _site.camera).make_current()
	_owned.visible = on


func _fade_to(alpha: float) -> Tween:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", alpha, FADE_TIME * absf(alpha - modulate.a))
	return _fade


## Esc closes the ? panel, else drops a live drag, else closes the SURVEY sheet, else eases back out of a
## focused body, else leaves; in _input so it gets Esc before the in-game menu (unhandled) opens. A click
## outside the open ? panel (and off its button) closes it too, and still does what it does.
func _input(event: InputEvent) -> void:
	if visible and (finale or launch_locked()) and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()  # The directive and the launch are not interrupted.
		return
	var click := event as InputEventMouseButton
	if help_open() and click != null and click.pressed and not _help.get_global_rect().has_point(click.position) \
			and not _help_button.get_global_rect().has_point(click.position):
		show_help(false)
	if visible and event.is_action_pressed("ui_cancel"):
		if help_open():
			show_help(false)
		elif _mouse.cancel():
			pass
		elif sheet_open():
			open_sheet(false)
		elif not (showing_universe() and _universe.back_out()):
			close()
		get_viewport().set_input_as_handled()
