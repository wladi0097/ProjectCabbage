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
## closed, and drawn by the Universe while the view is open; the SURVEY tab at the right edge slides
## its tree sheet in.

const FADE_TIME := 0.35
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
## Moon (Universe) and HINT_DRAG stands over the controls (`Lesson`) until drones are sent there by hand;
## then the camera eases out to the whole system, and the operating instructions wait LESSON_OUT s for it.
## Until LAUNCH PAYLOAD is stamped there is no drone to drag: HINT_PAYLOAD stands there instead.
const HINT_DRAG := "DRAG FROM EARTH TO THE MOON. THE DRONE WILL HANDLE THE REST."
const HINT_PAYLOAD := "DRONE 1 AWAITS APPROVAL. THE FORM IS IN YOUR TRAY."
const LESSON_OUT := 1.5
## The one-time hint slip after SELF-REPLICATION CLAUSE, in the hover slip; seen (save.tooltips_seen)
## once a drag sends.
const HINT_SEND := "GREEN BODIES BUILD STAFF. A DRAG SENDS ALL OF THEM. SHIFT+DRAG SENDS HALF."
## The action line at the bottom of the board (`Controls`): every gesture there is, per tier (SYSTEM
## and GALAXY share one), and SWEEPING REFORMS' hold added on UNIVERSE once it is stamped.
const CONTROLS: Array[String] = [
	"CLICK: SELECT · DOUBLE-CLICK: FOCUS / BACK OUT · DRAG FROM A BODY OF OURS: SEND ALL DRONES · SHIFT+DRAG: SEND HALF · DRAG DRONES: REDIRECT · DRAG EMPTY SPACE: PAN · WHEEL: ZOOM · RIGHT CLICK OR ESC: CANCEL",
	"CLICK A CLUSTER: ISSUE A DIRECTIVE · RIGHT CLICK ITS TAG: WITHDRAW · DOUBLE-CLICK: FOCUS / BACK OUT · DRAG FROM A BODY OF OURS: SEND ALL DRONES · SHIFT+DRAG: SEND HALF · DRAG EMPTY SPACE: PAN · WHEEL: ZOOM · ESC: CANCEL",
]
const CONTROLS_SWEEP := "HOLD AND DRAG DURING A BEAM: SWEEP"
## STANDING ORDERS on a lane tier: the right-drag that draws a body's standing route (SurveyInput).
const CONTROLS_ROUTE := "RIGHT-DRAG FROM A BODY OF OURS: STANDING ROUTE · RIGHT CLICK IT: CLEAR"
## The newest survey tape line (Survey.taped: walkouts, battles, raids, suggestions) shows under the
## slip for this long.
const TAPE_TIME := 4.0
## The first time each status word shows on the board, its one-line memo stands under the tape
## (`Note`) for NOTE_TIME s, once per save (save.tooltips_seen holds the memo).
const NOTE_TIME := 10.0
const NOTE_OVERSTAFFED := "MEMO: OVERSTAFFED. MORE DRONES ON SITE THAN THE WORK CAN USE. THE REST STAND AROUND. SEND THEM ELSEWHERE."
const NOTE_REVIEW := "MEMO: UNDER REVIEW. UNTIL ITS CLOCK RUNS OUT, THAT BODY TAKES A QUARTER OF THE USUAL EFFORT. STAFF IT NOW."
const NOTE_CHARGE := "MEMO: THE DIRECTIVE CHARGE FILLS BY ITSELF. AT 100% THE HEAD OFFICE FIRES ON THE NEXT CLUSTER IN ITS QUEUE. CLICK A CLUSTER TO QUEUE IT."
const NOTE_EMPLOYEE := "MEMO: DRONE 1 IS EMPLOYEE OF THE MONTH. THE NAME TAG IS THE ENTIRE REWARD. IT CHANGES NOTHING."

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

var _fade: Tween
var _refocus: Tween
var _slide: Tween

@onready var _back: Button = %Back
@onready var _site: LaunchSite = %World/LaunchSite
@onready var _universe: Universe = %World/Universe
@onready var _focus: ShaderMaterial = ($Focus as ColorRect).material
@onready var _owned: Control = %Owned
@onready var _owned_label: Label = %OwnedLabel
@onready var _stage: Label = %Stage
@onready var _owned_bar: ProgressBar = %OwnedBar
@onready var _tape_line: Label = %TapeLine
@onready var _note: Label = %Note
@onready var _tick: AudioStreamPlayer = $Tick
@onready var _mouse: SurveyInput = %World/Universe/SurveyInput
@onready var _tab: Button = %SurveyTab
@onready var _sheet: Control = %SurveySheet
@onready var _beam_flash: ColorRect = $BeamFlash
@onready var _controls: Label = %Controls
@onready var _lesson: Label = %Lesson


func _ready() -> void:
	visible = false
	modulate.a = 0.0
	_back.pressed.connect(close)
	_site.launched.connect(rocket_launched)
	_tab.pressed.connect(func() -> void: open_sheet(not sheet_open()))
	survey.load_from(SaveManager.save)
	survey.load_board(_universe.board(survey.tier))
	_board_tier = survey.tier
	_mouse.survey = survey
	survey.taped.connect(show_tape)
	survey.fought.connect(_on_fought)
	_show_universe(SaveManager.save.rocket_launched)


func _process(delta: float) -> void:
	if SaveManager.save.rocket_launched:
		_file_tier()
		survey.step(delta)
	while not _held.is_empty() and survey.time >= float(_held[0][1]):
		_tape_now(_held.pop_front()[0])
	if not visible:
		return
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
	_tab.visible = showing_universe() and Survey.stamped(SaveManager.save, Survey.CARD_REPLICATION) and not finale
	_controls.visible = showing_universe() and not sheet_open() and not finale
	if _controls.visible:
		_controls.text = controls_text()
	_lesson.visible = _controls.visible and survey.teaching()
	if _lesson.visible:
		_lesson.text = HINT_DRAG if survey.drones[0] >= 1.0 else HINT_PAYLOAD
	if showing_universe():
		_mouse.refresh(get_viewport().gui_get_hovered_control() == $Lens)
	var hovered := _universe.hovered
	if showing_universe():
		var tip := survey_tip(hovered) if hovered != null and not sheet_open() else ""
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
	visible = true
	_fade_to(1.0)


## Leaves for the desk; an open SURVEY sheet is put away, so the next look opens on the board.
func close() -> void:
	if not visible:
		return
	open_sheet(false)
	_fade_to(0.0).tween_callback(hide)
	visible = modulate.a > 0.0  # Shut at once if it never faded in (a test, a frame-zero close).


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
	_refocus_to(_show_universe.bind(true))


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
		parts.append(charge_text(survey.station_charge))
	return " · ".join(parts)


## The bottom action line for the survey's tier (CONTROLS), with the standing route once STANDING ORDERS
## is in (lane tiers) and the sweep once SWEEPING REFORMS is.
func controls_text() -> String:
	var line := tr(CONTROLS[1 if survey.tier == 2 else 0])
	if survey.tier > 0 and Survey.stamped(survey.save, Survey.CARD_ORDERS):
		line += " · " + tr(CONTROLS_ROUTE)
	if survey.tier == 2 and Survey.stamped(survey.save, Survey.CARD_SWEEP):
		line += " · " + tr(CONTROLS_SWEEP)
	return line


## The HEAD OFFICE's charge (0..1) on the stage line, in whole percent, never rounded up to ready.
func charge_text(charge: float) -> String:
	return tr("DIRECTIVE CHARGE %d%%") % floori(100.0 * clampf(charge, 0.0, 1.0))


## Puts the newest survey tape line under the slip for TAPE_TIME s; a battle's line (the one right after
## a `fought`) waits until its fight has played out on the board.
func show_tape(line: String) -> void:
	if _hold_until >= 0.0:
		_held.append([line, _hold_until])
		_hold_until = -1.0
		return
	_tape_now(line)


func _tape_now(line: String) -> void:
	_tape_line.text = line
	_tape_left = TAPE_TIME


## A fight (Survey.fought) plays on the board, and its WON / LOST line is held until it ends.
func _on_fought(f: Survey.Fight) -> void:
	_universe.fight(f)
	_hold_until = f.at + Universe.FIGHT_TIME


## The memo for the first status word now on `of`'s board not yet explained on this save (""
## for none): OVERSTAFFED and UNDER REVIEW on GALAXY, EMPLOYEE OF THE MONTH's tag below UNIVERSE, the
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
		if of.review >= 0 and of.review_left(of.review) > 0.0:
			on[NOTE_REVIEW] = true
	if of.tier < 2 and SurveyTree.level(of.save, "employee_month") > 0:
		on[NOTE_EMPLOYEE] = true
	if of.station_on() and not of.sealed:
		on[NOTE_CHARGE] = true
	for memo: String in [NOTE_REVIEW, NOTE_OVERSTAFFED, NOTE_CHARGE, NOTE_EMPLOYEE]:
		if on.has(memo) and not seen.has(memo):
			return memo
	return ""


## How many drones one speck on board `tier` stands for (Survey.SPECK).
func speck_text(tier: int) -> String:
	var n: int = Survey.SPECK[tier]
	return tr("1 SPECK = 1 DRONE") if n == 1 else tr("1 SPECK = %s DRONES") % Num.text(n)


## A build rate (drones/s) as the slip writes it: two decimals while small, the short scale from a
## thousand on (Num.big).
static func rate_text(rate: float) -> String:
	return Num.dec(rate, 2) if rate < 1000.0 else Num.big(rate)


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
		var rate := Survey.build_rate(save, survey.r0(i))
		if rate > 0.0:  # Its own line: the slip never wraps "/s" alone.
			lines.append(tr("BUILDING %s/s") % rate_text(rate))
	elif survey.tier == 2 and survey.is_holding(i) and survey.owner[i] == Survey.GREY:
		lines.append_array(holding_lines(i))
	elif survey.owner[i] == Survey.UNAFFILIATED:
		lines.append(tr("UNAFFILIATED · ON STRIKE"))
		lines.append(tr("PICKETS ON SITE %s") % Num.big(survey.drones[i]))
		if survey.drones[i] >= 1.0:
			lines.append(tr("TO WIN, SEND %s OR MORE") % Num.big(survey.to_win(i)))
	else:
		var from_body := _mouse.dragging.index if _mouse.dragging != null and _mouse.dragging.index >= 0 else 0
		var out := Survey.OUT_OF_SCOPE if survey.tier == 0 else Survey.NO_STANDING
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


## A grey holding's slip lines: only the HEAD OFFICE closes it, one sign-off per directive
## (AWAITING SIGN-OFF n/need), and after each it awaits countersignature for some seconds.
func holding_lines(i: int) -> Array[String]:
	var lines: Array[String] = [tr("HOLDING · HEAD OFFICE ONLY")]
	lines.append(tr("AWAITING SIGN-OFF %d/%d") % [survey.signoffs[i], survey.signoffs_needed(i)])
	var wait := survey.countersign_left(i)
	if wait > 0.0:  # The count is kept with its dot and unit (no-break spaces): the slip never wraps it alone.
		lines.append(tr("AWAITING COUNTERSIGNATURE · %d S").replace(" · %d S", NBSP + "·" + NBSP + "%d" + NBSP + "S") % ceili(wait))
	return lines


func sheet_open() -> bool:
	return _sheet.visible


## Slides the SURVEY sheet in over the board (or back out).
func open_sheet(on: bool) -> void:
	if on == sheet_open():
		return
	if _slide != null:
		_slide.kill()
	_sheet.visible = on
	if on:
		_mouse.refusal_left = 0.0  # A refusal from before the sheet never shows over it.
		_sheet.position.x = size.x
		_slide = create_tween()
		_slide.tween_property(_sheet, "position:x", 0.0, SHEET_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_defocus(amount: float) -> void:
	_focus.set_shader_parameter(&"defocus", amount)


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
	if visible and finale and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()  # The directive is not interrupted.
		return
	if visible and event.is_action_pressed("ui_cancel"):
		if _mouse.cancel():
			pass
		elif sheet_open():
			open_sheet(false)
		elif not (showing_universe() and _universe.back_out()):
			close()
		get_viewport().set_input_as_handled()
