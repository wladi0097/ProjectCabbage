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
## closed, and drawn by the Universe while the view is open; the SURVEY tab in the tab row along the bottom edge (SURVEY, TO DESK) slides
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
## After a fight's result: a raid's lost staff (Taken) this much later.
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
	Survey.NOTE_CALMED: &"Calmed",
	Survey.NOTE_RESTORED: &"Restored",
	Survey.NOTE_ESCALATED: &"Escalated",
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
## OVERFLOW's lesson (Survey.overflow_teaching: the first GALAXY look once OVERFLOW is stamped), in
## `Lesson`, the board locked to its steps like the Moon's: the view sits close on home (Universe.lesson),
## and the OVERFLOW toggle (`OverflowMode`), which pulses under HINT_CLICK; with it on, home and the target
## (Survey.overflow_target) pulse (Survey.flagged) and a ghost drag runs from home onto it under
## HINT_OVERFLOW. The route drawn ends it for good (Survey.OVERFLOW_SEEN) and blinks under HINT_ROUTED
## (SurveyInput.routed_left).
const HINT_CLICK := "PRESS OVERFLOW, BOTTOM CENTRE."
const HINT_OVERFLOW := "DRAG FROM YOUR BRANCH OFFICE ONTO %s. ITS SPARE INTERNS WILL GO THERE."
const HINT_ROUTED := "ITS SPARE INTERNS NOW GO THERE."
## How much brighter the OVERFLOW toggle gets at its peak while its lesson asks for it.
const PULSE_GLOW := 0.35
## FINAL DIRECTIVE: HOME MARKET (final_directive): the charge before the shot, the beam's hold on
## the camera before the hard cut to the desk (s), and the longest the turn may take before the shot
## goes anyway (s: above the worst case, 180 degrees and a 90-degree tip-up at Universe.FINALE_TURN
## plus the charge, about 41 s: it never fires before it is aimed).
const FINALE_CHARGE := 2.5
const FINALE_HOLD := 1.2
const FINALE_LONGEST := 50.0
## How far the beam's green floods the lens (`BeamFlash`'s alpha) by the cut.
const FINALE_FLOOD := 0.9

var survey := Survey.new()
## FINAL DIRECTIVE is playing: the view takes no input and has no way out.
var finale := false
## The tier whose board the survey has loaded (a turn loads the next one).
var _board_tier := 0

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
var _raid_warned := false
## The raid's last seconds as Universe.raid_tick counts them (0: none); each new one ticks (RaidTick).
var _raid_tick := 0

@onready var _back: Button = %Back
@onready var _site: LaunchSite = %World/LaunchSite
@onready var _universe: Universe = %World/Universe
@onready var _eyepiece: ColorRect = $Focus
@onready var _focus: ShaderMaterial = _eyepiece.material
## The eyepiece in focus (telescope_vignette): the same picture as _focus at defocus 0, without the
## full-screen copy of the screen it needs to blur. _set_defocus swaps between them.
@onready var _in_focus: ShaderMaterial = preload("res://assets/shaders/telescope_vignette.tres")
## The slip at the top (telescope_theme): the purse on the left, the share owned on the right (caption,
## figure, the odds under 1 %, the bar of bodies ours with their count, then the rest of stage_rows beside
## it, each an icon and a short figure). No stage stamp: the board itself shows which it is (user 2026-12-20).
@onready var _owned: Control = %Owned
@onready var _owned_label: Label = %OwnedLabel
@onready var _owned_odds: Label = %OwnedOdds
@onready var _owned_bar: ProgressBar = %OwnedBar
@onready var _bodies: Label = %Bodies
@onready var _terms: Array[Node] = [$Owned/Rows/Columns/Centre/BarRow/Term1, $Owned/Rows/Columns/Centre/BarRow/Term2,
		$Owned/Rows/Columns/Centre/BarRow/Term3]
## The telescope's icon set (assets/sprites/icons/scope/ plus the shared ones), white: a modulate inks
## them. Every figure on the slip and the hover card stands by one, so it reads at a glance.
const ICONS := {
	&"intern": preload("res://assets/sprites/icons/scope/intern.svg"),
	&"defence": preload("res://assets/sprites/icons/scope/defence.svg"),
	&"fight": preload("res://assets/sprites/icons/scope/fight.svg"),
	&"picket": preload("res://assets/sprites/icons/scope/picket.svg"),
	&"mass": preload("res://assets/sprites/icons/scope/mass.svg"),
	&"time": preload("res://assets/sprites/icons/scope/time.svg"),
	&"chance": preload("res://assets/sprites/icons/scope/chance.svg"),
	&"complaints": preload("res://assets/sprites/icons/scope/complaints.svg"),
	&"bodies": preload("res://assets/sprites/icons/planet_icon.svg"),
	&"overflow": preload("res://assets/sprites/icons/standing_order_icon.svg"),
	&"staff": preload("res://assets/sprites/icons/staff_icon.svg"),
	&"cabbage": preload("res://assets/sprites/icons/cabbage_icon.svg"),
	&"hiring": preload("res://assets/sprites/icons/scope/hiring.svg"),
	&"not_hiring": preload("res://assets/sprites/icons/scope/not_hiring.svg"),
	&"cancel": preload("res://assets/sprites/icons/scope/cancel.svg"),
	&"hops": preload("res://assets/sprites/icons/scope/hops.svg"),
}
## The purse on the slip: coins, Findings and cabbages in store, live (their signs are in the scene).
@onready var _purse: Array[Label] = [%PurseCoins, %PurseFindings, %PurseCabbages]
## The hover card over a body (survey_rows, its name left off: the map names it): its status chip, its figures
## (one CARD_ROW per line, the send to win among them), the warnings in the refused ink and the hint.
@onready var _card: Control = %PlanetCard
@onready var _card_status: Label = %PlanetCard/Lines/Body/Rows/Status
@onready var _card_list: Control = %PlanetCard/Lines/Body/Rows/List
@onready var _card_hint: Label = %PlanetCard/Lines/Body/Rows/Hint
## The rows the card shows now (survey_rows; [] while hidden), and the hover left before it comes up.
var card_rows: Array = []
var _card_wait := 0.0
const CARD_ROW := preload("res://entities/telescope/card_row.tscn")
## The card comes up CARD_DELAY s into a hover, fading in over Hand.TOOLTIP_FADE.
const CARD_DELAY := 0.2
## The card's corner off the mouse: right of the body and below its count, clear of the name under it
## more often than the hand's tooltip offset.
const CARD_OFFSET := Vector2(56, 6)
## The status chip's look per row kind (telescope_theme).
const CHIPS := {&"ours": &"ScopeChipOurs", &"rival": &"ScopeChipRival", &"grey": &"ScopeChipGrey"}
## Bottom centre: the share every drag sends (save.survey_send_share, in %) and the OVERFLOW toggle.
@onready var _send_bar: Control = %SendBar
@onready var _send_label: Label = %SendLabel
@onready var _send_share: HSlider = %SendShare
@onready var _overflow_mode: Button = %OverflowMode
@onready var _send_divider: VSeparator = %SendDivider
@onready var _tick: AudioStreamPlayer = $Tick
@onready var _mouse: SurveyInput = %World/Universe/SurveyInput
@onready var _tab: Button = %SurveyTab
## The SURVEY tab's look while the sheet is out: it reads UNIVERSE (back to the board) with these icons.
@export var survey_icon: Texture2D
@export var universe_icon: Texture2D
@onready var _sheet: Control = %SurveySheet
@onready var _beam_flash: ColorRect = $BeamFlash
@onready var _lesson: Label = %Lesson
## What a drag says at the cursor (SurveyInput.cursor_text), in a pill like the projector's: the send's
## price ($ in ink, ¶ in the Findings cyan), OVERFLOW with its icon, or a refusal in REFUSED_INK.
@onready var _pill: Control = %CursorPill
@onready var _pill_text: RichTextLabel = %CursorPill/Row/Text
@onready var _pill_icon: TextureRect = %CursorPill/Row/Icon
const FINDINGS_INK := Color(0.1, 0.5, 0.62)
const COIN_INK := Color(0.13, 0.15, 0.14)
const REFUSED_INK := Color(0.55, 0.12, 0.1)
## The pill's corner off the cursor (px): right of it and above, clear of the body under it.
const PILL_OFFSET := Vector2(26, -58)
## A send the company cannot pay (SurveyInput.cursor_missing) reads like a refused desk stamp: what is
## missing blinks DENIED red and ink (UpgradeCard.BLINK_TIME a beat), with the hint to send fewer under it.
const MISSING := "MISSING %s"
const SEND_FEWER := "TRY SENDING FEWER"
const AFFORDABLE := "AFFORDABLE: %d %%"
@onready var _sounds: Node = $Sounds
## OVERFLOW on: the whole lens framed in the routes' ink, so every drag reads as a route now.
@onready var _overflow_frame: Control = %OverflowFrame
## A live send's card at its target (send_rows): only what it costs, outlined red when it cannot be paid
## or reached; a free send shows none.
@onready var _send_card: Control = %SendCard
## One card per body of ours a raid is about to hit (raid_rows, red), and per fight just over (its result,
## fight_result), each pinned beside its body.
@onready var _fight_cards: Control = %FightCards
## Let go here and the drag drops (SurveyInput.drops_here), or a click takes the hovered route off.
@onready var _cancel_mark: Control = %CancelMark
@onready var _lens: SubViewportContainer = $Lens
const MAP_CARD := preload("res://entities/telescope/map_card.tscn")
## The verdicts of send_rows and their outlines.
const GOOD := 0
const RISKY := 1
const BAD := 2
const VERDICT_STYLE: Array[StringName] = [&"ScopeCardGood", &"ScopeCardRisky", &"ScopeCardBad"]
## A send to a rival body at or above these odds is outlined green, below them amber.
const SAFE_ODDS := 0.75
## A card stands this far (px) right of its body's ring.
const CARD_GAP := 14.0


func _ready() -> void:
	visibility_changed.connect(_cover_desk)  # A hard cut (FINAL DIRECTIVE's hide) shows the desk that frame.
	_set_defocus(0.0)
	visible = false
	modulate.a = 0.0
	for button: Button in [_back, _tab]:
		button.pressed.connect(play_sound.bind(&"Tab"))
	_back.pressed.connect(close)
	_site.launched.connect(rocket_launched)
	_site.to_desk.connect(func() -> void:
		play_sound(&"Tab")
		close())
	_tab.pressed.connect(func() -> void: open_sheet(not sheet_open()))
	_mouse.gestured.connect(play_sound)
	_send_share.min_value = Survey.SEND_MIN * 100.0
	_send_share.step = Survey.SEND_STEP * 100.0
	_send_share.value = SaveManager.save.survey_send_share * 100.0
	_send_share.value_changed.connect(func(pct: float) -> void: SaveManager.save.survey_send_share = pct / 100.0)
	_overflow_mode.toggled.connect(func(on: bool) -> void:
		_mouse.overflow_on = on
		_mouse.cancel()
		play_sound(&"OverflowOn" if on else &"OverflowOff"))
	survey.load_from(SaveManager.save)
	survey.load_board(_universe.board(survey.tier))
	_board_tier = survey.tier
	_mouse.survey = survey
	survey.fought.connect(_on_fought)
	survey.noted.connect(_on_noted)
	survey.captured.connect(on_captured.unbind(1))
	survey.holding_signed.connect(play_sound.bind(&"SignOff").unbind(3))
	survey.captured.connect(lesson_over.unbind(1))
	survey.captured.connect(func(i: int) -> void: _universe.mark_captured(i, survey.time))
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
	var raid := Universe.raid_soon(survey)
	if raid and not _raid_warned:
		play_sound(&"Raid")
	_raid_warned = raid
	var tick := Universe.raid_tick(survey)
	if tick > 0 and tick != _raid_tick:
		play_sound(&"RaidTick")
	_raid_tick = tick
	# Converting has no sound of its own: it runs nearly all the time (a loop rattled on; user 2026-12-21).
	if not visible:
		return
	# Before the launch the site's own TO DESK sign leads back; the tab row comes with the universe.
	_back.visible = showing_universe() and not finale and not launch_locked()
	if SaveManager.save.rocket_launched:
		var lens_scale := Vector2((_lens.get_child(0) as SubViewport).size) / _lens.size.max(Vector2.ONE)
		var slip := _owned.get_global_rect()
		_universe.header = Rect2(slip.position * lens_scale, slip.size * lens_scale).grow(6.0) if _owned.visible else Rect2()
		_universe.sync(survey)
		_reveal_station()
	var owned := SaveManager.save.universe_owned
	_owned_label.text = owned_figure(owned)
	_owned_odds.text = owned_odds(owned)
	_owned_odds.visible = _owned_odds.text != ""
	var stage := stage_rows()
	_bodies.text = stage[0][1]
	for k in _terms.size():
		var term := _terms[k] as Control
		term.visible = k + 1 < stage.size()
		if term.visible:
			_set_row(term, stage[k + 1][0], stage[k + 1][1], "")
			(term.get_node(^"Key") as Label).autowrap_mode = TextServer.AUTOWRAP_OFF
	var purse := purse_text(SaveManager.save)
	for k in _purse.size():
		_purse[k].text = purse[k]
	var nodes := survey.owner.size()
	_owned_bar.value = 100.0 * survey.owner.count(Survey.OURS) / nodes if nodes > 0 else 0.0
	# The upgrade sheet waits out the first lesson (Survey.teaching): nothing leads away from the Moon.
	_tab.visible = showing_universe() and Survey.stamped(SaveManager.save, Survey.CARD_REPLICATION) and not finale \
			and not survey.teaching() and not survey.overflow_teaching()
	var board_on := showing_universe() and not sheet_open() and not finale and survey.started()
	_send_bar.visible = board_on and not survey.teaching()
	_send_share.set_value_no_signal(SaveManager.save.survey_send_share * 100.0)  # A loaded save's.
	_send_label.text = send_text(SaveManager.save.survey_send_share)
	_overflow_mode.visible = survey.tier > 0 and Survey.stamped(SaveManager.save, Survey.CARD_ORDERS)
	if not _overflow_mode.visible and _overflow_mode.button_pressed:
		_overflow_mode.button_pressed = false
	_send_divider.visible = _overflow_mode.visible
	_overflow_mode.text = tr("OVERFLOW (FREE)")  # User 2026-12-21: routes cost nothing, say so on the button.
	var overflow := _overflow_hint() if board_on else ""
	_overflow_frame.visible = board_on and _overflow_mode.visible and _mouse.overflow_on
	_lesson.visible = (board_on and survey.teaching() and not survey.moon_underway()) or overflow != ""
	if _lesson.visible:
		_lesson.text = overflow if overflow != "" else HINT_DRAG if survey.drones[0] >= 1.0 else HINT_PAYLOAD
	if showing_universe():
		_mouse.refresh(get_viewport().gui_get_hovered_control() == $Lens)
	var hovered := _universe.hovered
	if showing_universe():
		var rows := hover_rows(hovered) if not sheet_open() else []
		var tip := (_sheet as SurveyTree).hover_tip() if sheet_open() else ""
		if _mouse.refusal_left > 0.0 and not sheet_open() and not rows_text(rows).contains(tr(_mouse.refusal)):  # OUT OF SCOPE may already be its line.
			if rows.is_empty():
				tip = tr(_mouse.refusal)
			else:
				rows.insert(1, [&"warn", tr(_mouse.refusal), tr(_mouse.refusal), "", &""])
		Hand.show_tip("" if drag_live() else tip)  # A drag shows no slip: its word is its card.
		_show_card([] if drag_live() else rows, delta)
		_show_pill()
		_show_send_card()
		_show_fight_cards()
		_cancel_mark.visible = not sheet_open() and (_mouse.drops_here() or (_mouse.hover_route >= 0 and not drag_live()))
		if _cancel_mark.visible:
			_cancel_mark.position = get_local_mouse_position() + Vector2(14, 10)
		_lens.mouse_default_cursor_shape = _mouse.cursor_shape()
	else:
		_show_card([], delta)
		_pill.visible = false
		_send_card.visible = false
		_release_width(_send_card)
		_cancel_mark.visible = false
		for card in _fight_cards.get_children():
			(card as Control).visible = false
		var rocket := _site.get_node_or_null(^"RocketSite/Rocket") as RocketSite
		Hand.show_tip(rocket.hovered_tip() if rocket != null else "")


## Whether a drag on the board is under way (a send, a turned flight or a route).
func drag_live() -> bool:
	return _mouse.dragging != null or _mouse.redirecting != null or _mouse.routing != null


## The cursor pill for a live drag: cursor_text in its colours beside the cursor, hidden otherwise.
func _show_pill() -> void:
	var text := _mouse.cursor_text() if drag_live() and _mouse.dragging == null and not sheet_open() else ""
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


## The pill of a send the company cannot pay: missing_line in DENIED red while `lit` (else ink), and
## under it hint_line.
static func missing_text(short: Dictionary, share: float, lit: bool) -> String:
	return "[color=#%s]%s[/color]\n[font_size=18]%s[/font_size]" % [_stamp_ink(lit).to_html(false),
			missing_line(short), hint_line(share)]


## What a short bill lacks, on one line: "MISSING $13.5K · ¶120", each sign against its amount.
static func missing_line(short: Dictionary) -> String:
	return TranslationServer.translate(MISSING) % " · ".join(currency_lines(short).map(func(c: Array) -> String: return c[0]))


## TRY SENDING FEWER, with the share that fits (AFFORDABLE) if any does.
static func hint_line(share: float) -> String:
	var hint := TranslationServer.translate(SEND_FEWER)
	if share > 0.0:
		hint += " · " + TranslationServer.translate(AFFORDABLE) % roundi(share * 100.0)
	return hint


## The refused stamp's blink: DENIED red while `lit`, else the darker REFUSED_INK (red on either beat).
## The hop line's muted ink on the send card (send_card.tscn's).
const HOP_INK := Color(0.13, 0.15, 0.14, 0.8)


static func _stamp_ink(lit: bool) -> Color:
	return UpgradeCard.DENIED_RED if lit else REFUSED_INK


## A bill as one line per currency due: [its sign against its amount ("$14.1K"), the header purse's ink for
## it ($ ink, ¶ cyan), or REFUSED_INK where `short` (Survey.missing) lacks that currency].
static func currency_lines(bill: Dictionary, short := {}) -> Array:
	var lines: Array = []
	if bill.coins > 0.0:
		lines.append(["$" + Num.big(bill.coins), REFUSED_INK if short.get("coins", 0.0) > 0.0 else COIN_INK])
	if bill.findings > 0.0:
		lines.append(["¶" + Num.big(bill.findings), REFUSED_INK if short.get("findings", 0.0) > 0.0 else FINDINGS_INK])
	return lines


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


## The slip's figure: the share owned with every leading zero (Num.percent).
static func owned_figure(percent: float) -> String:
	return Num.percent(percent) + "%"


## Under 1 % the same share in plain words below the figure (Num.share: "= 1 IN 1 NONILLION"); else "".
static func owned_odds(percent: float) -> String:
	return "= " + Num.share(percent) if percent > 0.0 and percent < 1.0 else ""


## The slip's state ("9/13 BODIES"): the bodies ours (no stage stamp, no speck scale); then, each an icon
## and a short figure beside the bar: the works council forming and its countdown while a walkout is
## announced (the place and the seconds on one line: NBSP), the grievances the seal waits for, and the
## HEAD OFFICE's charge.
func stage_text() -> String:
	return " · ".join(stage_rows().map(func(row: Array) -> String: return row[1]))


## stage_text's parts as [icon (ICONS key), text].
func stage_rows() -> Array:
	var bodies := tr("%d/%d BODIES") % [survey.owner.count(Survey.OURS), survey.size()]
	var rows: Array = [[&"bodies", bodies]]
	if survey.walk_at >= 0.0 and survey.walk_from >= 0:
		var at := tr(survey.title_of(survey.walk_from)).replace(" ", NBSP)
		var left := (tr("%d S") % ceili(survey.walk_at - survey.time)).replace(" ", NBSP)
		rows.append([&"picket", at + NBSP + "·" + NBSP + left])
	# The HEAD OFFICE's charge is not here: the station shows it (motes, leaves peeling back), and a bare
	# "42%" by a dial icon read as nothing (user 2026-12-20).
	return rows


## Plays sound `what` (the node of that name under `Sounds`, on SfxSpace) while the view shows,
## at most once every SOUND_GAP s (OVERFLOW going out: STANDING_GAP). False if it did not play.
func play_sound(what: StringName) -> bool:
	var player := _sounds.get_node_or_null(NodePath(String(what))) as AudioStreamPlayer
	if player == null or not visible or _sound_clock < float(_sound_next.get(what, 0.0)):
		return false
	_sound_next[what] = _sound_clock + (STANDING_GAP if what == &"Standing" else ARRIVE_GAP if what == &"Arrive" else SOUND_GAP)
	player.play()
	return true


## A fight (Survey.fought) plays on the board, its result sounding once it has played out.
func _on_fought(f: Survey.Fight) -> void:
	_universe.fight(f)
	var after := create_tween()
	for step: Array in fight_sounds(f):
		after.tween_callback(play_sound.bind(step[1])).set_delay(step[0])


## Fight `f`'s sounds in order, each [s after the one before, sound]: Fight at first contact
## (Universe.CONTACT; its file runs the clash out to FIGHT_TIME), the result as the stamp lands, then
## any extra (fight_extra_sound).
static func fight_sounds(f: Survey.Fight) -> Array:
	var contact := Universe.FIGHT_TIME * Universe.CONTACT
	var steps: Array = [[contact, &"Fight"], [Universe.FIGHT_TIME - contact, fight_result_sound(f)]]
	if fight_extra_sound(f) != &"":
		steps.append([AFTER_FIGHT, fight_extra_sound(f)])
	return steps


## A fight's result on the board: Won, or Lost (the survey's own REJECTED stamp, not the farm war's).
static func fight_result_sound(f: Survey.Fight) -> StringName:
	return &"Won" if f.won else &"Lost"


## What follows a fight's result: Taken when a raid wiped a garrison of ours, else nothing (&"").
static func fight_extra_sound(f: Survey.Fight) -> StringName:
	if not f.won and f.raid:
		return &"Taken"
	return &""


## Survey.noted: its sound (NOTE_SOUNDS). The tier's first capture marks the capture beat that follows
## for FirstCapture instead of Captured (on_captured).
func _on_noted(what: StringName, _amount: float) -> void:
	if what == Survey.NOTE_WALKOUT:
		_universe.mark_walkout(survey.walk_from, survey.time)
	if what == Survey.NOTE_FIRST_CAPTURE:
		_first_capture = true
	elif NOTE_SOUNDS.has(what):
		play_sound(NOTE_SOUNDS[what])


## A body converted: the capture stamp, or FirstCapture's beat for the tier's first. True if it played.
func on_captured() -> bool:
	var first := _first_capture
	_first_capture = false
	return play_sound(&"FirstCapture" if first else &"Captured")


## A hiring rate (interns/s) as the slip writes it: two decimals while small, the short scale from a
## thousand on (Num.big).
static func rate_text(rate: float) -> String:
	return Num.dec(rate, 2) if rate < 1000.0 else Num.big(rate)


## The slip's purse for `save`: coins, Findings and the cabbages in store ("12.3M"; their signs, $, ¶
## and the cabbage icon, stand in the scene beside them).
static func purse_text(save: SaveGame) -> Array[String]:
	return [Num.text(save.coins), Num.text(save.findings), Num.text(save.stock)]


## The hover slip for the hovered body `planet` (null: none): "" while a drag is under way (its line,
## odds and price speak for it); else its survey_tip.
func hover_tip(planet: Planet) -> String:
	return rows_text(hover_rows(planet))


## hover_tip's rows (survey_rows): [] for no body or while a drag is under way.
func hover_rows(planet: Planet) -> Array:
	if planet == null or _mouse.dragging != null or _mouse.routing != null:
		return []
	return survey_rows(planet)


## The hover slip over `planet` as text, one row a line.
func survey_tip(planet: Planet) -> String:
	return rows_text(survey_rows(planet))


static func rows_text(rows: Array) -> String:
	return "\n".join(rows.map(func(row: Array) -> String: return row[1]))


## One row of the hover card: [kind, its line, key, value, icon (ICONS key, &"": none)]. A line `form` with one %s for `value` is split
## at it: the words before it are the key, the figure and the words after it the value; with nothing
## before it (German "%s ERDMASSEN") the words after it are the key. Kinds: title, ours/rival/grey (the
## status chip), row, warn and hint.
static func card_row(kind: StringName, form: String, value := "", icon := &"") -> Array:
	var text := TranslationServer.translate(form)
	var at := text.find("%s")
	if value == "" or at < 0:
		return [kind, text, text, "", icon]
	var line := text % value
	var before := text.left(at).replace("%%", "%").strip_edges().trim_suffix(":")
	var after := text.substr(at + 2).replace("%%", "%").strip_edges()
	if before == "":
		return [kind, line, after, value, icon]
	return [kind, line, before, (value + " " + after).strip_edges(), icon]


## The hover card over `planet` (its name is never shown, rows[0]): whose it is (the status chip), then
## the figures that decide a move, each the same figure the map shows on the body (user 2026-12-20: one
## figure per state): ours its staff against its cap and its hiring; grey its size (mass: the share it
## brings), the interns spent of those it takes and those working on it; rivals the pickets and the send
## that beats them. Then ours on the way and the ETA while a drag is live.
func survey_rows(planet: Planet) -> Array:
	var i := planet.index
	var rows: Array = [card_row(&"title", planet.title)]
	if i < 0 or not survey.started():
		return rows
	var m := survey.mass(i)
	var mass := card_row(&"row", "MASS %s EARTHS", Num.big(m) if m >= 1000.0 else Num.dec(m, 4), &"mass")
	if survey.owner[i] == Survey.OURS:  # Owned: its mass no longer decides anything.
		rows.append(card_row(&"ours", "COMPANY PROPERTY"))
		if survey.walk_at >= 0.0 and survey.walk_from == i:  # Stage 1: the unrest meter, and what to do.
			rows.append(card_row(&"warn", "UNREST %s", "%d%%" % Universe.percent(survey.unrest()), &"complaints"))
			rows.append(card_row(&"hint", "CLICK FAST TO CALM IT"))
		rows.append(card_row(&"row", "DRONES ON SITE %s", Planet.count_text(true, survey.drones[i], survey.hire_cap(i)), &"intern"))
		if survey.route_paused(i):
			rows.append(card_row(&"warn", "ROUTE PAUSED: RIVALS ON IT", "", &"fight"))
		if Universe.raid_soon(survey) and survey.raid_incoming(i) > 0.0:
			var raid := Universe.threat_text(survey, i, true)  # "RAID 4.4K · 6 S · YOU HOLD 91%": one line, no key.
			var safe := Survey.win_chance(survey.save, survey.drones[i], survey.raid_incoming(i)) >= SAFE_ODDS
			rows.append([&"row" if safe else &"warn", raid, raid, "", &"fight"])  # A sure hold is no alarm (user 2026-12-20).
		rows.append_array(hire_rows(survey, i))
	elif survey.tier == 2 and survey.is_holding(i) and survey.owner[i] == Survey.GREY:
		rows.append([&"grey", tr("HOLDING · HEAD OFFICE ONLY"), tr("HOLDING · HEAD OFFICE ONLY"), "", &""])
		rows.append(mass)
		rows.append(signoff_row(survey, i))
	elif survey.owner[i] == Survey.STRIKING:  # Stage 2: the police on it, the clock to hostile, the fight instead.
		rows.append(card_row(&"rival", "ON STRIKE"))
		rows.append(card_row(&"row", "POLICE ON SITE %s", str(roundi(survey.police_on[i] if i < survey.police_on.size() else 0.0)), &"staff"))
		rows.append(card_row(&"warn", "HOSTILE IN %s S", str(ceili(maxf(0.0, survey.since[i] + Survey.STRIKE_TIME - survey.time))), &"time"))
		rows.append(card_row(&"row", "FOR 90%%: SEND %s", Num.big(survey.to_win(i)), &"chance"))
	elif survey.owner[i] == Survey.UNAFFILIATED:
		rows.append(card_row(&"rival", "HOSTILE"))
		rows.append(card_row(&"row", "PICKETS ON SITE %s", Num.big(survey.drones[i]), &"picket"))
		if survey.drones[i] >= 1.0:
			rows.append(card_row(&"row", "FOR 90%%: SEND %s", Num.big(survey.to_win(i)), &"chance"))
	else:
		# Can a drag reach it: SYSTEM asks the lesson and the card gates, a lane board a lane from a body of ours.
		var lane := survey.eligible(i) if survey.tier > 0 else survey.reachable(0, i)
		var out := Survey.NO_STANDING if survey.tier > 0 else Survey.OUT_OF_SCOPE if survey.lesson_allows(i) else Survey.MOON_FIRST
		rows.append(card_row(&"grey", "NOT YET CABBAGE" if lane else out))
		rows.append(mass)
		rows.append(card_row(&"row", "ACQUISITION EFFORT %s", effort_text(survey, i), &"defence"))
		if survey.drones[i] >= 1.0:
			rows.append(card_row(&"row", "DRONES ON SITE %s", Num.big(survey.drones[i]), &"intern"))
	var coming := survey.arriving()[i]
	if coming >= 1.0:
		rows.append(card_row(&"row", "DRONES EN ROUTE %s", Num.big(floorf(coming)), &"intern"))
	var from := _mouse.dragging
	if from != null and from != planet and from.index >= 0 and survey.reachable(from.index, i):
		rows.append(card_row(&"row", "ETA %s s", Num.dec(survey.flight_time(from.index, i), 1), &"time"))
	return rows


## Body i's hiring as one icon row (Survey.hiring_state), never a sentence (user 2026-12-20: nobody reads
## it): the hiring icon and "+7.5B/S" while it hires, the stopped one and FULL once it stands at its cap
## with no route; nothing while it hires nobody.
static func hire_rows(of: Survey, i: int) -> Array:
	match of.hiring_state(i):
		Planet.HIRE_ON:
			var rate := "+%s/S" % rate_text(of.hire_rate(i))
			return [[&"row", rate, rate, "", &"hiring"]]
		Planet.HIRE_FULL:
			var full := TranslationServer.translate("FULL")
			return [[&"row", full, full, "", &"not_hiring"]]
	return []


## Shows the hover card for `rows` by the mouse (none: hidden): CARD_DELAY s into a hover it fades in,
## then is rewritten in place while the rows change (a count ticking), never faded in again.
func _show_card(rows: Array, delta: float) -> void:
	card_rows = rows
	if rows.size() < 2:  # The name alone (rows[0]) is not shown: the card holds only the facts.
		_card.visible = false
		_release_width(_card)
		_card_wait = CARD_DELAY
		return
	if not _card.visible:
		_card_wait -= delta
		if _card_wait > 0.0:
			return
		_card.visible = true
		_card.modulate.a = 0.0
		create_tween().tween_property(_card, "modulate:a", 1.0, Hand.TOOLTIP_FADE)
	_fill_card(rows)
	_card.reset_size()
	_hold_width(_card)
	var hovered := _universe.hovered
	if hovered != null and showing_universe():
		_card.position = beside(hovered, _card.size)  # Clear of the body and every label it wears.
		return
	var view := size
	var at := get_local_mouse_position() + CARD_OFFSET
	if at.x + _card.size.x > view.x:
		at.x -= _card.size.x + CARD_OFFSET.x * 2.0  # No room right of the mouse: left of it.
	_card.position = at.clamp(Vector2.ZERO, (view - _card.size).max(Vector2.ZERO))


## Where a card `box` big stands beside `planet`: right of its ring and of every label it wears (name,
## count row, status tag, rival count: Planet.upper_rects), its top level with the body; left of all of
## them when the right has no room, or when `away` (a drag's origin) lies right of it and the left has
## room; held inside the view and below the header slip.
func beside(planet: Planet, box: Vector2, away: Planet = null) -> Vector2:
	var cam := _universe.camera
	var lens_scale := _lens.size / Vector2((_lens.get_child(0) as SubViewport).size)
	var mid := cam.unproject_position(planet.centre())
	var ring := planet.radius() * Planet.PROGRESS_RING / SurveyInput.pixel_size(cam, planet.centre())
	var taken := Rect2(mid - Vector2.ONE * ring, Vector2.ONE * ring * 2.0)
	for rect: Rect2 in planet.upper_rects(cam) + [planet.threat_rect(cam)]:
		if rect.size != Vector2.ZERO:
			taken = taken.merge(rect)
	taken = Rect2(taken.position * lens_scale, taken.size * lens_scale)
	var at := Vector2(taken.end.x + CARD_GAP, mid.y * lens_scale.y - box.y * 0.35)
	var left := taken.position.x - CARD_GAP - box.x
	if at.x + box.x > size.x or (away != null and cam.unproject_position(away.centre()).x > mid.x and left >= 0.0):
		at.x = left
	var top := _owned.get_global_rect().end.y - get_global_rect().position.y + 8.0 if _owned.visible else 0.0
	return Vector2(clampf(at.x, 0.0, maxf(0.0, size.x - box.x)), clampf(at.y, top, maxf(top, size.y - box.y)))


## Fills a MapCard (map_card.tscn): `rows` ([icon, key, value, ink (optional)] each, at most four), `note` (bbcode, ""
## hides it) and its outline (VERDICT_STYLE, or the plain card for -1).
static func fill_map_card(card: Control, rows: Array, note: String, verdict: int) -> void:
	card.theme_type_variation = VERDICT_STYLE[verdict] if verdict >= 0 else &"ScopeCard"
	var list := card.get_node(^"Body/Rows")
	for k in 4:
		var line := list.get_child(k) as Control
		line.visible = k < rows.size()
		if line.visible:
			_set_row(line, rows[k][0], rows[k][1], rows[k][2], rows[k][3] if rows[k].size() > 3 else null)
	var text := list.get_node(^"Note") as RichTextLabel
	text.visible = note != ""
	if text.visible and text.text != note:
		text.text = note
	card.reset_size()
	_hold_width(card)


## A card only ever widens while it is shown, so live figures growing (852,6K to 1,2M) never make it wobble;
## _release_width gives the width back when it hides.
static func _hold_width(card: Control) -> void:
	if not card.has_meta(&"base_w"):
		card.set_meta(&"base_w", card.custom_minimum_size.x)
	if card.size.x > card.custom_minimum_size.x:
		card.custom_minimum_size.x = card.size.x


static func _release_width(card: Control) -> void:
	if card.has_meta(&"base_w"):
		card.custom_minimum_size.x = card.get_meta(&"base_w")


## A live send's card (send_card.tscn) at the body it hovers (send_rows), on the side away from the body
## the drag left, so it hides neither the drag line's end nor the body's labels; hidden with no target.
func _show_send_card() -> void:
	var target := _mouse.send_target() if not sheet_open() else null
	_send_card.visible = target != null
	if target == null:
		_release_width(_send_card)
		return
	var from := _mouse.dragging.index
	var sent := send_rows(survey, from, target.index, survey.save.survey_send_share)
	var share := survey.affordable_share(from, target.index, survey.save.survey_send_share) if not sent.missing.is_empty() else 0.0
	fill_send_card(_send_card, sent, share, _blink_lit())
	_send_card.position = beside(target, _send_card.size, _mouse.dragging)


## What a send of `share` from body `from` onto `to` costs, for its card (only the cost: a quick look while
## dragging, user 2026-12-21): {count (the interns sent, "" when it cannot go), lines (currency_lines: one per
## currency due, $ and in a war zone ¶; a free send has none), verdict (-1 plain, BAD), refusal (why it
## cannot go, ""), missing (Survey.missing, {} if paid)}.
static func send_rows(of: Survey, from: int, to: int, share: float) -> Dictionary:
	var out := {count = "", lines = [], verdict = -1, refusal = "", missing = {}, hops = 0}
	if not of.reachable(from, to):
		out.verdict = BAD
		out.refusal = Survey.NO_STANDING if of.tier > 0 else Survey.OUT_OF_SCOPE if of.lesson_allows(to) else Survey.MOON_FIRST
		if of.tier > 0 and of.owner[to] == Survey.GREY and of.is_holding(to):
			out.refusal = Survey.HEAD_OFFICE_ONLY
		return out
	var count := of.send_count(from, share)
	var bill := of.send_price(to, count, from)
	out.count = Num.big(count)
	if not of.affords(bill):
		out.verdict = BAD
		out.missing = of.missing(bill)
	out.lines = currency_lines(bill, out.missing)
	if not out.lines.is_empty() and of.tier > 0:  # Why it costs that much: each lane hop past the first ×1.2 (Survey.hop_markup).
		out.hops = of.route(from, to).size() - 1
	return out


## Fills a send card (send_card.tscn) from send_rows: the interns, each currency line (user 2026-12-21: the
## sign against its amount, the header purse's size and ink), and, when it cannot go, the refusal or the
## missing_line (the stamp blink, `lit`) over hint_line with the affordable `share`. It only ever widens
## while shown (_hold_width).
static func fill_send_card(card: Control, sent: Dictionary, share: float, lit: bool) -> void:
	card.theme_type_variation = VERDICT_STYLE[sent.verdict] if sent.verdict >= 0 else &"ScopeCard"
	var lines := card.get_node(^"Body/Lines")
	(lines.get_node(^"Interns") as Control).visible = sent.count != ""
	(lines.get_node(^"Interns/Count") as Label).text = sent.count
	for k in 2:
		var due := lines.get_node("Due%d" % (k + 1)) as Label
		due.visible = k < sent.lines.size()
		if due.visible:
			due.text = sent.lines[k][0]
			due.add_theme_color_override(&"font_color", sent.lines[k][1])
	# The hop count beside the costs (more than one hop: the price went up for it), red with them when short.
	var hops := lines.get_node(^"Hops") as Control
	hops.visible = sent.get("hops", 0) > 1
	(hops.get_node(^"Count") as Label).text = "×%d" % sent.get("hops", 0)
	var hop_ink := REFUSED_INK if not sent.missing.is_empty() else HOP_INK
	(hops.get_node(^"Icon") as CanvasItem).self_modulate = hop_ink
	(hops.get_node(^"Count") as Label).add_theme_color_override(&"font_color", hop_ink)
	var stamp := lines.get_node(^"Missing") as Label
	stamp.visible = sent.refusal != "" or not sent.missing.is_empty()
	stamp.text = String(TranslationServer.translate(sent.refusal)) if sent.refusal != "" else missing_line(sent.missing) if stamp.visible else ""
	stamp.add_theme_color_override(&"font_color", REFUSED_INK if sent.refusal != "" else _stamp_ink(lit))
	var hint := lines.get_node(^"Hint") as Label
	hint.visible = not sent.missing.is_empty()
	hint.text = hint_line(share) if hint.visible else ""
	card.reset_size()
	_hold_width(card)


static func _t(text: String) -> String:
	return TranslationServer.translate(text)


## A raid about to hit body i of ours, for its red card (its note says RAID and the raiders): our garrison
## against the garrison that holds it at SURE odds (Survey.sure_count: raiders fight at THEIRS each, so 13.4M
## against 8.6M raiders can still be a 40 % hold, user 2026-12-20), the chance it holds (Survey.win_chance)
## and the seconds left.
static func raid_rows(of: Survey, i: int) -> Array:
	var need := Survey.sure_count(of.save, of.raid_incoming(i))
	return [[&"defence", _t("DEFENDERS / NEEDED"), "%s / %s" % [Num.big(floorf(of.drones[i])), Num.big(need)]],
			[&"chance", _t("YOU HOLD"), "%d %%" % Universe.percent(Survey.win_chance(of.save, of.drones[i], of.raid_incoming(i)))],
			[&"time", _t("IMPACT"), _t("%d S") % ceili(maxf(0.0, of.raid_next - of.time))]]


## A fight just over, for its card: [line, won]: RETAINED with our losses (a raid beaten off), PICKETS
## CLEARED (an attack won), LOST with ours lost.
static func fight_result(f: Survey.Fight) -> Array:
	var lost := f.ours_in - f.ours_out
	var line := _t("LOST" if not f.won else "RETAINED" if f.raid else "PICKETS CLEARED")
	if lost >= 1.0 and (f.raid or not f.won):
		line += " · −" + Num.big(floorf(lost))
	return [line, f.won]


## The raid cards (raid_rows, red) on our bodies a raid is about to hit, then a result card on each body
## whose fight has just played out (fight_result) for Universe.STAMP_TIME s; one MapCard each.
func _show_fight_cards() -> void:
	var cards: Array = []  # [planet, rows, note, verdict]
	var bodies := _universe.board(survey.tier)
	if survey.started() and not sheet_open() and Universe.raid_soon(survey):
		for i in survey.raid_targets():
			if i < bodies.size():
				cards.append([bodies[i], raid_rows(survey, i), "[b]%s[/b]" % tr("RAID %s") % Num.big(ceilf(survey.raid_incoming(i))), BAD])
	if not sheet_open():
		for f in _universe.fights():
			if f.tier == survey.tier and f.body < bodies.size() and Universe.fight_k(f, survey.time) >= 1.0 \
					and Universe.live(f, survey.time):
				var result := fight_result(f)
				cards.append([bodies[f.body], [], "[b]%s[/b]" % result[0], GOOD if result[1] else BAD])
	while _fight_cards.get_child_count() < cards.size():
		_fight_cards.add_child(MAP_CARD.instantiate())
	for k in _fight_cards.get_child_count():
		var card := _fight_cards.get_child(k) as Control
		card.visible = k < cards.size()
		if not card.visible:
			_release_width(card)
		else:
			fill_map_card(card, cards[k][1], cards[k][2], cards[k][3])
			card.position = beside(cards[k][0], card.size)


## The fight cards showing now, as [their rows' text, their note] (tests, probes).
func fight_cards() -> Array:
	var out: Array = []
	for card in _fight_cards.get_children():
		if (card as Control).visible:
			out.append(((card as Control).get_node(^"Body/Rows/Note") as RichTextLabel).text)
	return out


func _fill_card(rows: Array) -> void:
	_card_status.visible = false
	_card_hint.visible = false
	var shown := 0
	for row: Array in rows.slice(1):
		var kind: StringName = row[0]
		if CHIPS.has(kind):
			_card_status.visible = true
			_card_status.text = row[1]
			_card_status.theme_type_variation = CHIPS[kind]
		elif kind == &"hint":
			_card_hint.visible = true
			_card_hint.text = row[1]
		else:
			if shown == _card_list.get_child_count():
				_card_list.add_child(CARD_ROW.instantiate())
			var line := _card_list.get_child(shown) as Control
			_set_row(line, row[4], row[2], row[3])
			(line.get_node(^"Key") as Label).theme_type_variation = &"ScopeWarn" if kind == &"warn" else &"ScopeKey"
			shown += 1
	for k in range(shown, _card_list.get_child_count()):
		_card_list.get_child(k).visible = false


## Fills a CARD_ROW: its icon (ICONS key; &"": none), key and value ("": the key alone, wrapping).
static func _set_row(line: Control, icon: StringName, key: String, value: String, ink = null) -> void:
	var picture := line.get_node(^"Icon") as TextureRect
	picture.visible = icon != &""
	if picture.visible:
		picture.texture = ICONS[icon]
	var left := line.get_node(^"Key") as Label
	var right := line.get_node(^"Value") as Label
	left.text = key
	left.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if value == "" else TextServer.AUTOWRAP_OFF
	right.text = value
	right.visible = value != ""
	for label: Label in [left, right]:  # A currency's ink on both its sign and its amount.
		if ink == null:
			label.remove_theme_color_override(&"font_color")
		else:
			label.add_theme_color_override(&"font_color", ink)
	if ink == null:  # The sign stands as big as its amount.
		left.remove_theme_font_size_override(&"font_size")
	else:
		left.add_theme_font_size_override(&"font_size", right.get_theme_font_size(&"font_size"))
	line.visible = true


## A grey holding's sign-offs as one card row: the words for the key, "n/need" for the value (1 to 3 shots
## by its size), like every other row.
static func signoff_row(of: Survey, i: int) -> Array:
	var form := TranslationServer.translate("AWAITING SIGN-OFF %d/%d")
	var value := "%d/%d" % [of.signoffs[i], of.signoffs_needed(i)]
	var line := form % [of.signoffs[i], of.signoffs_needed(i)]
	return [&"row", line, form.replace("%d/%d", "").strip_edges(), value, &"complaints"]


## A grey body's ACQUISITION EFFORT as its map figure reads: the interns spent of those it takes
## ("2 / 177.3K", Universe's count and needs), or the whole once none are spent yet; a body off the lanes
## (no needs figure on the map) its interns still to spend.
static func effort_text(of: Survey, i: int) -> String:
	var needs := of.needs(i)
	if needs < 0.0:
		return Num.big(ceilf(of.resist[i] / Survey.intern_work(of.save)))
	var spent := floorf(of.spent(i))
	return Num.big(ceilf(needs)) if spent < 1.0 else "%s / %s" % [Num.big(spent), Num.big(ceilf(needs))]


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


## Esc drops a live drag, else closes the SURVEY sheet, else eases back out of a focused body, else
## leaves; in _input so it gets Esc before the in-game menu (unhandled) opens.
func _input(event: InputEvent) -> void:
	if visible and (finale or launch_locked()) and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()  # The directive and the launch are not interrupted.
		return
	if visible and event.is_action_pressed("ui_cancel"):
		if _mouse.cancel():
			pass
		elif sheet_open():
			open_sheet(false)
		elif not (showing_universe() and _universe.back_out()):
			close()
		get_viewport().set_input_as_handled()
