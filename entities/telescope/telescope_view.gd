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
## While the view shows, the desk behind it sounds damped (the SPACE table's focus in Mix eased in); the
## music plays on as usual. The view's own sounds (`Sounds`, the Universe's, the sheet's, the rocket
## site's) play on SfxSpace, in front while the view shows and under the SFX slider.

const FADE_TIME := 0.35
## The SPACE focus (Mix.set_focus): in over DAMP_IN s as the view opens, out over DAMP_OUT s once it
## has gone. The music is never damped by it.
const DAMP_IN := 0.35
const DAMP_OUT := 0.6
## A sound under `Sounds` plays at most once every SOUND_GAP s; OVERFLOW going out (it can send from
## every full body on one beat) at most once every STANDING_GAP s.
const SOUND_GAP := 0.06
const STANDING_GAP := 1.5
## Fleets landing (Arrive) at most once every ARRIVE_GAP s: OVERFLOW sets many down on one beat.
const ARRIVE_GAP := 0.12
## The converting loop (ConvertLoop) runs while interns wear a body down, and CONVERT_HOLD s after.
const CONVERT_HOLD := 0.15
## After a fight's result: commendations (Commendations) and a raid's lost staff (Taken) this much later.
const AFTER_FIGHT := 0.25
## Survey.noted's names and the sound each plays under `Sounds` (LANDED: Arrive; FIRST_CAPTURE: on_captured).
const NOTE_SOUNDS := {
	Survey.NOTE_LANDED: &"Arrive",
	Survey.NOTE_ONE_PERCENT: &"OnePercent",
	Survey.NOTE_SEALED: &"Sealed",
	Survey.NOTE_COMPLETE: &"Complete",
	Survey.NOTE_WORKS_COUNCIL: &"WorksCouncil",
	Survey.NOTE_WALKOUT: &"Walkout",
	Survey.NOTE_PICKETS_CLEARED: &"PicketCleared",
}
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
const HINT_SEND := "GREEN BODIES HIRE INTERNS. DRAG FROM ONE ONTO ANOTHER BODY. THE SLIDER AT THE BOTTOM SETS HOW MANY GO."
## OVERFLOW's lesson (Survey.overflow_teaching: the first GALAXY look once OVERFLOW is stamped), in
## `Lesson`, the board locked to its steps like the Moon's: the view sits close on home (Universe.lesson),
## and the OVERFLOW toggle (`OverflowMode`), which pulses under HINT_CLICK; with it on, home and the target
## (Survey.overflow_target) pulse (Survey.flagged) and a ghost drag runs from home onto it under
## HINT_OVERFLOW. The route drawn ends it for good (Survey.OVERFLOW_SEEN) and blinks under HINT_ROUTED
## (SurveyInput.routed_left).
const HINT_CLICK := "PRESS OVERFLOW, BOTTOM CENTRE."
const HINT_OVERFLOW := "DRAG FROM YOUR BRANCH OFFICE ONTO %s. ITS SPARE INTERNS WILL GO THERE."
const HINT_ROUTED := "ITS SPARE INTERNS NOW GO THERE."
## The gestures the HELP tab's panel lists (there is no line of them on the board): the three core ones
## from the first look, then each further one only once it works (controls): the cancel with
## SELF-REPLICATION CLAUSE, the redirect on SYSTEM once a body is converted, OVERFLOW (its
## toggle, bottom centre) on a lane tier with OVERFLOW, and the directive once the HEAD OFFICE is up.
## Each says in plain words which button, from where, to where, and what
## it does. A new gesture is introduced on the memo line (`Note`, CONTROL_TAPE: its short HELP name, the
## rule itself is the HELP row marked NEW) like every other introduction (status_note: one at a time)
## while the HELP tab pulses for NEW_TIME s; seen once (save.tooltips_seen), it never is again.
const CONTROLS_CORE: Array[String] = ["CLICK YOUR BODY: PICK 100 / 50 / 25 % AND DRAG TO ANOTHER BODY",
		"DOUBLE-CLICK A BODY OR TURN THE WHEEL: ZOOM IN / OUT", "DRAG EMPTY SPACE: MOVE THE VIEW"]
const CONTROLS_SHIFT := "HOLD SHIFT WHILE DRAGGING: SEND HALF"
const CONTROLS_CANCEL := "RIGHT-CLICK OR ESC: CANCEL A DRAG"
## The HELP panel's row of each gesture: [the gesture, bold caps; what it does, sentence case].
const CONTROLS_HELP := {
	CONTROLS_CORE[0]:
			["DRAG FROM YOUR BODY", "Drag onto another body. The slider at the bottom sets how many go."],
	CONTROLS_CORE[1]: ["DOUBLE-CLICK / WHEEL", "Zoom in on a body, or back out."],
	CONTROLS_CORE[2]: ["DRAG EMPTY SPACE", "Move the view."],
	CONTROLS_SHIFT: ["SHIFT + DRAG", "Send half of the body's interns."],
	CONTROLS_CANCEL: ["ESC / RIGHT-CLICK", "Cancel a drag."],
	CONTROLS_REDIRECT: ["DRAG A FLIGHT", "Turn interns in flight toward another body."],
	CONTROLS_ROUTE:
			["OVERFLOW BUTTON", "Press it, then drag between bodies: spare interns go along. Click the arrow to stop."],
	CONTROLS_DIRECTIVE:
			["CLICK A CLUSTER", "Queue it for the Head Office's beam. Right-click its number to take it back."],
}
const HELP_ROW := preload("res://entities/telescope/help_row.tscn")
const CONTROLS_REDIRECT := "DRAG INTERNS IN FLIGHT ONTO A BODY: CHANGE THEIR TARGET"
## OVERFLOW on a lane tier: with the OVERFLOW toggle on, a drag from a body onto another draws its
## route (SurveyInput). The keys are the gestures' ids (save.tooltips_seen), kept from the old handles.
const CONTROLS_ROUTE := "OVERFLOW: CLICK YOUR BODY, DRAG FROM THE OVERFLOW HANDLE"
const CONTROLS_DIRECTIVE := "CLICK A CLUSTER: QUEUE IT FOR THE HEAD OFFICE'S BEAM · RIGHT-CLICK ITS NUMBER: REMOVE IT"
const CONTROL_TAPE := "NEW CONTROL: %s · SEE HELP"
const NEW_TIME := 6.0
## How much brighter the pulsing HELP tab gets at its peak.
const PULSE_GLOW := 0.35
## The newest survey tape line (Survey.taped: walkouts, battles, raids, suggestions) shows under the
## slip for this long. The tape is one line of news (`TapeLine`) and at most one memo line (`Note`):
## neither wraps, a longer line ends in an ellipsis, and every memo is written to fit.
const TAPE_TIME := 4.0
## The survey is taught one thing at a time: the opening memo and HELP hold only the basics, and the
## first time each further thing shows on the board, its one-line memo stands under the tape (`Note`)
## for NOTE_TIME s, once per save (save.tooltips_seen holds the memo), one memo at a time (the next due
## waits for the line to clear). A memo with a LEGEND entry also unlocks that row of HELP's ON THE BOARD,
## marked NEW until HELP is next closed.
const NOTE_TIME := 10.0
const NOTE_COMING := "MEMO: AN ARROW AND A NUMBER ON A BODY MEANS INTERNS ARE ON THEIR WAY."
const NOTE_DONE := "MEMO: A GREEN TICK MEANS CONVERTED. THE INTERNS MOVE ON. THE BODY KEEPS HIRING."
const NOTE_SUFFIX := "MEMO: A LETTER AFTER A COUNT IS ITS SCALE. EACH LETTER IS 1,000 TIMES THE LAST."
const NOTE_OVERSTAFFED := "MEMO: OVERSTAFFED. MORE INTERNS THAN WORK. THE REST STAND AROUND. SEND THEM ELSEWHERE."
const NOTE_PICKETS := "MEMO: A RUST TRIANGLE MEANS RIVAL PICKETS. OUTNUMBER THEM TO TAKE THE BODY."
const NOTE_CLEARED := "MEMO: PICKETS CLEARED MEANS WE WON. THE BODY IS GREY AGAIN. CONVERT IT."
const NOTE_RAID := "MEMO: RAID. RIVALS ARE COMING FOR ONE OF YOURS. MORE INTERNS THERE WILL HOLD IT."
## HELP's ON THE BOARD rows each memo unlocks: [chip node, line node, the tier it is taught on]. The line's
## NEW tag is its node + "New". A save already past a row's tier, or loading with the thing already on
## the board (a save from before this), gets the row without the memo (catch_up). Rows not here are the
## basics, there from the start.
const LEGEND := {
	NOTE_COMING: ["ComingChip", "Coming", 0],
	NOTE_DONE: ["TickChip", "Done", 0],
	NOTE_SUFFIX: ["SuffixChip", "Suffixes", 0],
	NOTE_OVERSTAFFED: ["StaffChip", "Staff", 1],
	NOTE_PICKETS: ["PicketChip", "Pickets", 1],
	NOTE_CLEARED: ["ClearedChip", "Cleared", 1],
	NOTE_RAID: ["RaidChip", "Raid", 1],
}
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
## What the HELP panel marks NEW (gestures and LEGEND memos introduced since HELP was last closed): key -> true.
var _help_new := {}
## catch_up has run on the loaded save.
var _caught_up := false
## What the HELP panel's rows were built for ([gestures, legend rows, NEW keys, locale]): rebuilt when it changes.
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
var _first_capture := false
var _convert_left := 0.0
var _raid_warned := false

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
## The purse on the slip under the share owned: coins, Findings and cabbages in store, live.
@onready var _purse: Array[Label] = [%PurseCoins, %PurseFindings, %PurseCabbages]
## Bottom centre: the share every drag sends (save.survey_send_share, in %) and the OVERFLOW toggle.
@onready var _send_bar: Control = %SendBar
@onready var _send_label: Label = %SendLabel
@onready var _send_share: HSlider = %SendShare
@onready var _overflow_mode: Button = %OverflowMode
@onready var _tape_line: Label = %TapeLine
@onready var _note: Label = %Note
@onready var _tick: AudioStreamPlayer = $Tick
@onready var _convert_loop: AudioStreamPlayer = $ConvertLoop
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
## What a drag says at the cursor (SurveyInput.cursor_text), in a pill like the projector's: the send's
## price ($ in ink, ¶ in the Findings cyan), OVERFLOW with its icon, or a refusal in REFUSED_INK.
@onready var _pill: Control = %CursorPill
@onready var _pill_text: RichTextLabel = %CursorPill/Row/Text
@onready var _pill_icon: TextureRect = %CursorPill/Row/Icon
const FINDINGS_INK := Color(0.1, 0.5, 0.62)
const REFUSED_INK := Color(0.55, 0.12, 0.1)
## The pill's corner off the cursor (px): right of it and above, clear of the body under it.
const PILL_OFFSET := Vector2(26, -58)
## A send the company cannot pay (SurveyInput.cursor_missing) reads like a refused desk stamp: what is
## missing blinks DENIED red and ink (UpgradeCard.BLINK_TIME a beat), with the hint to send fewer under it.
const MISSING := "MISSING %s"
const SEND_FEWER := "TRY SENDING FEWER"
const AFFORDABLE := "AFFORDABLE: %d %%"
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
	_send_share.min_value = Survey.SEND_MIN * 100.0
	_send_share.step = Survey.SEND_STEP * 100.0
	_send_share.value = SaveManager.save.survey_send_share * 100.0
	_send_share.value_changed.connect(func(pct: float) -> void: SaveManager.save.survey_send_share = pct / 100.0)
	_overflow_mode.toggled.connect(func(on: bool) -> void:
		_mouse.overflow_on = on
		_mouse.cancel()
		play_sound(&"OverflowOn" if on else &"OverflowOff"))
	_help_button.pressed.connect(func() -> void: SaveManager.save.help_opened += 1)  # The OPERATING MANUAL memo.
	survey.load_from(SaveManager.save)
	survey.load_board(_universe.board(survey.tier))
	_board_tier = survey.tier
	_mouse.survey = survey
	survey.taped.connect(show_tape)
	_tape_line.gui_input.connect(_on_tape_input)
	survey.fought.connect(_on_fought)
	survey.noted.connect(_on_noted)
	survey.captured.connect(on_captured.unbind(1))
	survey.holding_signed.connect(play_sound.bind(&"SignOff").unbind(3))
	survey.captured.connect(lesson_over.unbind(1))
	survey.sent.connect(func(f: Survey.Fleet) -> void:
		if not f.hand:
			play_sound(&"Standing"))
	_show_universe(SaveManager.save.rocket_launched)



## OVERFLOW's lesson this frame (Survey.overflow_teaching): its hint ("" while it is not on). First the
## OVERFLOW toggle pulses; once it is on the target pulses (flagged) and a ghost drag runs from home onto it.
func _overflow_hint() -> String:
	_overflow_mode.modulate = Color.WHITE
	if _mouse.routed_left > 0.0:
		return HINT_ROUTED
	if not survey.overflow_teaching():
		return ""
	var target := survey.overflow_target()
	survey.flagged_at = survey.time
	if not _mouse.overflow_on:
		survey.flagged = -1
		var pulse := 1.0 + PULSE_GLOW * absf(sin(Time.get_ticks_msec() / 1000.0 * 4.0))
		_overflow_mode.modulate = Color(pulse, pulse, pulse * 0.9)
		return tr(HINT_CLICK)
	survey.flagged = target
	if _mouse.routing == null:
		var from := _universe.board(1)[0].centre()
		_universe.show_ghost(from, _universe.board(1)[target].centre(), SurveyInput.pixel_size(_universe.camera, from))
	return tr(HINT_OVERFLOW) % tr(survey.title_of(target))


## The slider's line: "SEND 50 %".
static func send_text(share: float) -> String:
	return TranslationServer.translate("SEND %s") % ("%d %%" % roundi(share * 100.0))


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
		Mix.set_focus(Mix.Table.SPACE, damp)
	_cover_desk()
	if SaveManager.save.rocket_launched:
		_file_tier()
		survey.step(delta)
		if not _caught_up and survey.started():  # The first frame the loaded board is up.
			_caught_up = true
			catch_up(survey)
	while not _held.is_empty() and survey.time >= float(_held[0][1]):
		_tape_now(_held.pop_front()[0])
	var raid := Universe.raid_soon(survey)
	if raid and not _raid_warned:
		play_sound(&"Raid")
	_raid_warned = raid
	var converting := visible and SaveManager.save.rocket_launched and showing_universe() and survey.converting()
	_convert_left = CONVERT_HOLD if converting else maxf(0.0, _convert_left - delta)
	if (_convert_left > 0.0) != _convert_loop.playing:
		if _convert_loop.playing:
			_convert_loop.stop()
		else:
			_convert_loop.play()
	if not visible:
		return
	# Before the launch the site's own TO DESK sign leads back; the tab row comes with the universe.
	_back.visible = showing_universe() and not finale and not launch_locked()
	if SaveManager.save.rocket_launched:
		_universe.sync(survey)
		_reveal_station()
	_owned_label.text = owned_text(SaveManager.save.universe_owned)
	_stage.text = stage_text()
	var purse := purse_text(SaveManager.save)
	for k in _purse.size():
		_purse[k].text = purse[k]
	_tape_left -= delta
	_tape_line.visible = _tape_left > 0.0
	var nodes := survey.owner.size()
	_owned_bar.value = 100.0 * survey.owner.count(Survey.OURS) / nodes if nodes > 0 else 0.0
	# The upgrade sheet waits out the first lesson (Survey.teaching): nothing leads away from the Moon.
	_tab.visible = showing_universe() and Survey.stamped(SaveManager.save, Survey.CARD_REPLICATION) and not finale \
			and not survey.teaching() and not survey.overflow_teaching()
	var board_on := showing_universe() and not sheet_open() and not finale and survey.started()
	_note_left -= delta
	if _note_left <= 0.0 and board_on:
		introduce(status_note(survey))
	_note.visible = _note_left > 0.0
	if board_on:
		for key: String in _new_left.keys():
			_new_left[key] -= delta
			if _new_left[key] <= 0.0:
				_new_left.erase(key)
		# The HELP tab pulses brighter while a gesture is new; never fainter, so it never looks disabled.
		var pulse := 1.0 + PULSE_GLOW * absf(sin(Time.get_ticks_msec() / 1000.0 * 4.0))
		_help_button.modulate = Color(pulse, pulse, pulse * 0.9) if not _new_left.is_empty() else Color.WHITE
	_help_button.visible = board_on  # The HELP tab, beside TO DESK on the bottom edge, while the board shows.
	_send_bar.visible = board_on and not survey.teaching()
	_send_share.set_value_no_signal(SaveManager.save.survey_send_share * 100.0)  # A loaded save's.
	_send_label.text = send_text(SaveManager.save.survey_send_share)
	_overflow_mode.visible = survey.tier > 0 and Survey.stamped(SaveManager.save, Survey.CARD_ORDERS)
	if not _overflow_mode.visible and _overflow_mode.button_pressed:
		_overflow_mode.button_pressed = false
	_overflow_mode.text = tr("OVERFLOW")
	_help.visible = _help.visible and board_on
	if _help.visible:
		_fill_help()
	var overflow := _overflow_hint() if board_on else ""
	# The open HELP panel covers the lesson's place: the hint waits under it and is back once HELP closes.
	_lesson.visible = ((board_on and survey.teaching() and not survey.moon_underway()) or overflow != "") and not help_open()
	if _lesson.visible:
		_lesson.text = overflow if overflow != "" else HINT_DRAG if survey.drones[0] >= 1.0 else HINT_PAYLOAD
	if showing_universe():
		_mouse.refresh(get_viewport().gui_get_hovered_control() == $Lens)
	var hovered := _universe.hovered
	if showing_universe():
		var tip := hover_tip(hovered) if not sheet_open() else ""
		if sheet_open():
			tip = (_sheet as SurveyTree).hover_tip()
		if _mouse.refusal_left > 0.0 and not sheet_open() and not tip.contains(tr(_mouse.refusal)):  # OUT OF SCOPE may already be its line.
			tip = tr(_mouse.refusal) + ("\n" + tip if tip != "" else "")
		Hand.show_tip("" if drag_live() else tip)  # A drag shows no slip: its word is the cursor pill.
		_show_pill()
	else:
		_pill.visible = false
		var rocket := _site.get_node_or_null(^"RocketSite/Rocket") as RocketSite
		Hand.show_tip(rocket.hovered_tip() if rocket != null else "")


## Whether a drag on the board is under way (a send, a turned flight or a route).
func drag_live() -> bool:
	return _mouse.dragging != null or _mouse.redirecting != null or _mouse.routing != null


## The cursor pill for a live drag: cursor_text in its colours beside the cursor, hidden otherwise.
func _show_pill() -> void:
	var text := _mouse.cursor_text() if drag_live() and not sheet_open() else ""
	_pill.visible = text != ""
	if not _pill.visible:
		return
	_pill_icon.visible = _mouse.routing != null
	if _mouse.cursor_refusal() != "":
		text = "[color=#%s]%s[/color]" % [REFUSED_INK.to_html(false), text]
	elif not _mouse.cursor_missing().is_empty():
		text = missing_text(_mouse.cursor_missing(), _mouse.cursor_affordable(), _blink_lit())
	elif _mouse.routing == null:
		text = bill_rich(_mouse.cursor_bill())
	if _pill_text.text != text:
		_pill_text.text = text
	_pill.size = Vector2.ZERO  # Shrinks to its content.
	var at := get_local_mouse_position() + PILL_OFFSET
	_pill.position = at.clamp(Vector2.ZERO, size - _pill.get_combined_minimum_size())


## A bill in the pill's colours: "$5M + ¶100K", the ¶ part in FINDINGS_INK (`ink`: one colour for all).
static func bill_rich(bill: Dictionary, ink := "") -> String:
	var parts: Array[String] = []
	if bill.coins > 0.0:
		parts.append("$" + Num.big(bill.coins))
	if bill.findings > 0.0:
		parts.append("[color=#%s]¶%s[/color]" % [FINDINGS_INK.to_html(false) if ink == "" else ink, Num.big(bill.findings)])
	return " + ".join(parts)


## The pill of a send the company cannot pay: MISSING and the short currencies, in DENIED red while
## `lit` (else ink), and under it TRY SENDING FEWER with the share that fits (AFFORDABLE), if any does.
static func missing_text(short: Dictionary, share: float, lit: bool) -> String:
	var ink := (UpgradeCard.DENIED_RED if lit else Color(0.13, 0.15, 0.14)).to_html(false)
	var hint := TranslationServer.translate(SEND_FEWER)
	if share > 0.0:
		hint += " · " + TranslationServer.translate(AFFORDABLE) % roundi(share * 100.0)
	return "[color=#%s]%s[/color]\n[font_size=18]%s[/font_size]" % [ink,
			TranslationServer.translate(MISSING) % bill_rich(short, ink), hint]


## The blink's beat now: on for UpgradeCard.BLINK_TIME, off for as long.
func _blink_lit() -> bool:
	return fmod(Time.get_ticks_msec() / 1000.0, UpgradeCard.BLINK_TIME * 2.0) < UpgradeCard.BLINK_TIME


## `at_once`: a shortcut from the map or the farm, the desk still away: the SPACE focus takes over in
## full now, so the desk never comes forward between the two views.
func open(at_once := false) -> void:
	if visible:
		return
	if at_once:
		_damped = 1.0
		Mix.set_focus(Mix.Table.SPACE, 1.0)
	if _refocus == null or not _refocus.is_running():
		_show_universe(SaveManager.save.rocket_launched)
	if SaveManager.save.rocket_launched:
		_universe.sync(survey)
		_reveal_station()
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
		play_sound(&"TierTurn")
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
## left and what it does on the right (CONTROLS_HELP); then ON THE BOARD, the basics and each LEGEND row
## introduced so far. Whatever was introduced since HELP was last closed is marked NEW (a legend row's tag
## only fades, so the grid's columns stay put). Rebuilt only when any of that changes.
func _fill_help() -> void:
	var keys := controls(survey)
	var rows := legend_rows(survey.save)
	var state: Array = [keys, rows, _help_new.keys(), TranslationServer.get_locale()]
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
	var legend := _help.get_node(^"Rows/Legend")
	for memo: String in LEGEND:
		var on := rows.has(memo)
		for part: String in [LEGEND[memo][0], LEGEND[memo][1], LEGEND[memo][1] + "New"]:
			(legend.get_node(part) as Control).visible = on
		(legend.get_node(LEGEND[memo][1] + "New") as Control).modulate.a = 1.0 if _help_new.has(memo) else 0.0


## The LEGEND memos whose ON THE BOARD rows `save` has unlocked, in LEGEND order.
static func legend_rows(save: SaveGame) -> Array[String]:
	var out: Array[String] = []
	for memo: String in LEGEND:
		if save.tooltips_seen.has(memo):
			out.append(memo)
	return out


## An old save, or one loaded with things already on the board: every LEGEND row whose tier `of` is past,
## or whose thing is on the board right now, counts as introduced without its memo (no flood of memos on a
## load, and HELP already explains what the player sees).
static func catch_up(of: Survey) -> void:
	for memo: String in LEGEND:
		if not of.save.tooltips_seen.has(memo) and (int(LEGEND[memo][2]) < of.tier or (of.started() and note_due(of, memo))):
			of.save.tooltips_seen.append(memo)


## The ? panel is open.
func help_open() -> bool:
	return _help.visible


## Opens or closes the ? panel, with a paper sound. Closing it clears the NEW marks: they have been seen.
func show_help(on: bool) -> void:
	if on != help_open():
		_help.visible = on
		play_sound(&"SheetOut" if on else &"SheetBack")
		if not on:
			_help_new.clear()


## Plays sound `what` (the node of that name under `Sounds`, on SfxSpace) while the view shows,
## at most once every SOUND_GAP s (OVERFLOW going out: STANDING_GAP). False if it did not play.
func play_sound(what: StringName) -> bool:
	var player := _sounds.get_node_or_null(NodePath(String(what))) as AudioStreamPlayer
	if player == null or not visible or _sound_clock < float(_sound_next.get(what, 0.0)):
		return false
	_sound_next[what] = _sound_clock + (STANDING_GAP if what == &"Standing" else ARRIVE_GAP if what == &"Arrive" else SOUND_GAP)
	player.play()
	return true


## Introduces `key` (status_note's pick; "" does nothing): marked seen in the save, its line on the memo
## line for NOTE_TIME s (a gesture by its HELP name, CONTROL_TAPE), NEW in HELP, the HELP tab pulsing NEW_TIME s.
func introduce(key: String) -> void:
	if key == "":
		return
	survey.save.tooltips_seen.append(key)
	_note.text = tr(CONTROL_TAPE) % tr(CONTROLS_HELP[key][0]) if CONTROLS_HELP.has(key) else tr(key)
	_note_left = NOTE_TIME
	if CONTROLS_HELP.has(key) or LEGEND.has(key):
		_help_new[key] = true
		_new_left[key] = NEW_TIME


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
	var after := create_tween()
	after.tween_callback(play_sound.bind(fight_result_sound(f))).set_delay(Universe.FIGHT_TIME)
	var extra := fight_extra_sound(f)
	if extra != &"":
		after.tween_callback(play_sound.bind(extra)).set_delay(AFTER_FIGHT)


## A fight's result on the board: Won, or Lost (the survey's own REJECTED stamp, not the farm war's).
static func fight_result_sound(f: Survey.Fight) -> StringName:
	return &"Won" if f.won else &"Lost"


## What follows a fight's result: Commendations when it paid any, Taken when a raid wiped a garrison
## of ours, else nothing (&"").
static func fight_extra_sound(f: Survey.Fight) -> StringName:
	if f.won and f.paid > 0:
		return &"Commendations"
	if not f.won and f.raid:
		return &"Taken"
	return &""


## Survey.noted: its sound (NOTE_SOUNDS). The tier's first capture marks the capture beat that follows
## for FirstCapture instead of Captured (on_captured).
func _on_noted(what: StringName, _amount: float) -> void:
	if what == Survey.NOTE_FIRST_CAPTURE:
		_first_capture = true
	elif NOTE_SOUNDS.has(what):
		play_sound(NOTE_SOUNDS[what])


## A body converted: the capture stamp, or FirstCapture's beat for the tier's first. True if it played.
func on_captured() -> bool:
	var first := _first_capture
	_first_capture = false
	return play_sound(&"FirstCapture" if first else &"Captured")


## The next thing to introduce on `of`'s board ("" for none): a gesture that works now and is not core
## (controls), else the first memo of NOTES whose thing is on the board now (note_due); never one already
## seen on this save.
static func status_note(of: Survey) -> String:
	if not of.started():
		return ""
	var seen := of.save.tooltips_seen
	for key in controls(of):
		if not CONTROLS_CORE.has(key) and not seen.has(key):
			return key
	for memo: String in NOTES:
		if not seen.has(memo) and note_due(of, memo):
			return memo
	return ""


## Every memo, in the order they queue when several are due at once.
const NOTES: Array[String] = [NOTE_COMING, NOTE_DONE, NOTE_SUFFIX, NOTE_OVERSTAFFED,
		NOTE_PICKETS, NOTE_CLEARED, NOTE_RAID, NOTE_CHARGE, NOTE_EMPLOYEE]


## Memo `memo`'s thing is on `of`'s board now: interns in flight (→200), a body converted (0 ✓), a count
## big enough to get a letter (Num.big: 1.2U), OVERSTAFFED on GALAXY, rival pickets (▲), a won fight
## (PICKETS CLEARED), a raid warned, EMPLOYEE OF THE MONTH's tag below UNIVERSE, the DIRECTIVE CHARGE
## once the HEAD OFFICE is up.
static func note_due(of: Survey, memo: String) -> bool:
	match memo:
		NOTE_COMING:
			return not of.fleets.is_empty()
		NOTE_DONE:
			return of.save.bodies_converted >= 1
		NOTE_SUFFIX:
			for i in of.size():
				if of.drones[i] >= 1e15:  # Num.big writes a count with a letter from here on.
					return true
			return false
		NOTE_OVERSTAFFED:
			for i in of.size():
				if of.overstaffed(i):
					return true
			return false
		NOTE_PICKETS:
			return of.owner.has(Survey.UNAFFILIATED)
		NOTE_CLEARED:
			return of.save.battles_won >= 1
		NOTE_RAID:
			return of.raid_soon()
		NOTE_EMPLOYEE:
			return of.tier < 2 and SurveyTree.level(of.save, "employee_month") > 0
		NOTE_CHARGE:
			return of.station_on() and not of.sealed
	return false


## How many drones one speck on board `tier` stands for (Survey.SPECK).
func speck_text(tier: int) -> String:
	var n: int = Survey.SPECK[tier]
	return tr("1 SPECK = 1 DRONE") if n == 1 else tr("1 SPECK = %s DRONES") % Num.text(n)


## A hiring rate (interns/s) as the slip writes it: two decimals while small, the short scale from a
## thousand on (Num.big).
static func rate_text(rate: float) -> String:
	return Num.dec(rate, 2) if rate < 1000.0 else Num.big(rate)


## The slip's purse for `save`: "$12.3M", "¶4.5K" and the cabbages in store (their icon is the sign).
static func purse_text(save: SaveGame) -> Array[String]:
	return ["$" + Num.text(save.coins), "¶" + Num.text(save.findings), Num.text(save.stock)]


## The hover slip for the hovered body `planet` (null: none): "" while a drag is under way (its line,
## odds and price speak for it); else its survey_tip.
func hover_tip(planet: Planet) -> String:
	if planet == null or _mouse.dragging != null or _mouse.routing != null:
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
		lines.append(tr("ACQUISITION EFFORT %s") % Num.big(ceilf(survey.resist[i] / Survey.intern_work(save))))  # Interns still to spend.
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
		Mix.set_focus(Mix.Table.SPACE, 0.0)  # The scene left (a load, the menu): the desk is clear at once.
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
