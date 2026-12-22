class_name BossReport
extends CanvasLayer
## The boss's reports: the WELCOME note on a new game, and one for each big event when it starts
## (GameEvents.EVENTS, `due`; its `report`: a headline `re` and a `body`). It drops in from the top
## to the middle of the screen, big, and stays until signed: the mouse is a pen over the signature field
## and draws ink there; once SIGN_INK px are drawn an OK button shows, and clicked the signature is kept (Signatures) and the report flies
## into the FILES folder (the memo's) and the next one, if any, comes. The game keeps running, but
## only the paper takes the mouse: a grey Backdrop under it blocks the rest of the screen (not over the survey: there it docks
## in a corner, rest_at, unless the report is `centred`: instructions are read big, docks). A paper a later state made stale (Events `until`) is dropped (stale). Signed ids go into save.reports (one up or queued at quit comes again).
## In a save from before the reports, what had already happened is filed without the paper.

const Events := preload("res://globalScripts/game_events.gd")
const Memo := preload("res://entities/milestone/milestone_memo.gd")
const Signatures := preload("res://globalScripts/signatures.gd")

const WELCOME := {re = "WELCOME TO DESK 4",
	body = "You have been given a desk, a window and a supply of cabbages. Throw cabbages out of the window to sell them. The street pays in coins. Move your hand over the coins on the mat to collect them. Forms will arrive on your desk. They are orders, and each one you approve gives the desk something new: approve every one you can afford. Sign below to confirm you have understood."}
## The first paper of the new game the ending's credits start (save.closing_paper), before the
## welcome: the welcome still follows, it is the only place the desk's basics are explained.
const CLOSING := {re = "YOUR JOURNEY IS COMPLETE",
	body = "Head office confirms that your journey is complete. Your achievements are not. Steam keeps the list, and the list has gaps. As a courtesy, CHAPTERS is now unlocked in the main menu. Loading a chapter overwrites your current save. Desk 4 has been reassigned to you, effective immediately. Sign below to start again."}
## The demo's last report, once the family farm is bought (Demo.over): from then on it is the only
## paper due, every time the demo starts. No signature (`buttons`, real Buttons in the scene so UiFeel
## gives them its hover and press): WISHLIST opens the store page (STORE_URL), DONE saves and quits,
## LITTLE MORE, PLEASE files the paper and lets the demo go on (Demo.extra; the full game takes over
## the save from the farm's stamp only, SaveManager.snapshot_farm).
const DEMO_END := {re = "END OF THE TRIAL PERIOD", buttons = true,
	body = "You have reached the end of the demo. Your performance has been noted. Go and wishlist the game on Steam now: the full version continues your career at Desk 4."}
## The full game's first paper when a demo save was found (SaveGame.demo_transfer): no signature, two
## buttons (Paper/Transfer). TRANSFER FILE takes the demo's progress over (SaveManager.transfer_demo),
## OPEN NEW FILE files it and the new game goes on. Either way it is never asked again.
const TRANSFER := {re = "TRANSFER OF RECORDS", buttons = true,
	body = "Your progress can continue here. A previous file from your trial period was found. TRANSFER FILE resumes your career where the trial ended. OPEN NEW FILE starts Desk 4 from the beginning. The trial file stays on record either way. This decision is final."}
## The game's Steam store page (the app id goes here once the page exists).
const STORE_URL := "https://store.steampowered.com/"
## The top of the end paper's buttons (Paper/Buttons in the scene): the text stops above it.
const BUTTONS_Y := 312.0
const SIZE := Vector2(640, 400)
## The signature field and the OK button (paper px), and how much ink (px of stroke) counts as signed.
const SIGN_BOX := Rect2(30, 300, 330, 74)
const OK_BOX := Rect2(470, 318, 140, 50)
const SIGN_INK := 120.0
## The pen scratches while it moves on the paper: it falls silent PEN_STILL s after the last move
## (or at once when lifted), and each stroke starts somewhere in the first PEN_START s of the loop.
const PEN_STILL := 0.08
const PEN_START := 3.0
const INK := Color(0.1, 0.12, 0.2)
const CHECK_EVERY := 0.5
## Seconds to drop in and the flight into the folder.
const IN_TIME := 0.45
const FLY_TIME := 0.55
const FLY_SCALE := 0.08
const TILT := -1.5
## The paper's size on screen, × SIZE: big, in the middle of the screen.
const ZOOM := 1.45
## The text's room: from TEXT_TOP (under the header rule) to TEXT_GAP above the signature or the
## buttons. The headline shrinks from RE_SIZE to fit RE_LINES lines, then the body from BODY_SIZE
## down to BODY_MIN to fit what is left.
const TEXT_TOP := 78.0
const TEXT_GAP := 10.0
const RE_SIZE := 34
const RE_LINES := 2
const BODY_SIZE := 18
const BODY_MIN := 13
## The grey veil behind an open report (its alpha at full; it fades in with the drop, out with the flight).
const VEIL := 0.55

## While the survey is open the paper docks in a corner (rest_at), smaller and without the veil, so the
## board and its hover slips stay usable.
const DOCK_ZOOM := 0.85
const DOCK_MARGIN := 28.0

## A report has flown into the FILES folder and is filed (DeskMat dyes the mat on a promotion).
signal filed(id: String)

## The memo layer: its FILES folder is where filed reports fly.
@export var memo: CanvasLayer
@export var telescope: Node3D

## Whether a report is up (FarmTv lets the mouse through to it then).
static var up := false
## Whether the report up takes the mouse: up and not docked (a docked paper leaves the board's hover
## slips usable). The Hand gates its slip on this.
static var blocks_mouse := false
## Seconds no new report comes up: a moment on screen plays out first (FarmRegister: a farm's
## acquisition on the map). One already up is not touched.
static var hold := 0.0

var _queue: Array[String] = []
var _id := ""
var _t := 0.0
## Seconds since OK was clicked, or -1 while it is up.
var _leaving := -1.0
var _check_in := 0.0
## The signature: strokes of paper px, and whether the pen is down.
var _strokes: Array[PackedVector2Array] = []
var _pen_down := false
## Seconds since the pen last moved on the paper.
var _pen_still := INF
## layout() of the report up, and the "id|locale" it was computed for.
var _fit := {}
var _fit_key := ""

@onready var _paper: Control = $Paper
## Behind the paper, over the whole screen: nothing in the game takes the mouse while a report is up.
@onready var _backdrop: ColorRect = $Backdrop
@onready var _alpha_end: AlphaEnd = $AlphaEnd
## The end paper's WISHLIST, LITTLE MORE, PLEASE and DONE.
@onready var _buttons: Control = $Paper/Buttons
## The transfer paper's TRANSFER FILE and OPEN NEW FILE.
@onready var _transfer: Control = $Paper/Transfer


func _ready() -> void:
	up = false
	blocks_mouse = false
	hold = 0.0
	_paper.size = SIZE
	_paper.pivot_offset = SIZE / 2.0
	_paper.visible = false
	_paper.draw.connect(_draw_paper)
	_paper.gui_input.connect(_on_paper_input)
	# Over the signature field the OS cursor is a pen: the cross shape, re-skinned game-wide (nothing
	# else uses CURSOR_CROSS).
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(pen_image()), Input.CURSOR_CROSS, Vector2(1, 30))
	# A save from before the reports: what has happened already is filed without the paper.
	var save := SaveManager.save
	if save.reports.is_empty() and save.sold > 0:
		save.reports = PackedStringArray(due(save))


func _process(delta: float) -> void:
	_check_in -= delta
	if _check_in <= 0.0:
		_check_in = CHECK_EVERY
		var pending := due(SaveManager.save)
		for id in pending:
			if id != _id and not _queue.has(id):
				_queue.append(id)
		# A paper a later state made stale (ONE PERCENT once the survey is done) is not posted, and one
		# up but not signed yet is filed quietly.
		_queue = _queue.filter(func(id: String) -> bool: return pending.has(id))
		if stale(_id, pending, _strokes.is_empty(), _leaving):
			_leaving = 0.0
	hold = maxf(hold - delta, 0.0)
	if _id.is_empty():
		if _alpha_end.visible or hold > 0.0:
			return
		# The demo's end quits on DONE: the memos' papers (PROBATION COMPLETE) go first.
		if _queue.has("demo_end") and memo is Memo and (memo as Memo).busy():
			return
		if _queue.is_empty():
			if AlphaEnd.due(SaveManager.save):
				_alpha_end.open()
			return
		_id = _queue.pop_front()
		_t = 0.0
		_leaving = -1.0
		_strokes.clear()
		_pen_down = false
		_paper.visible = true
		_backdrop.visible = true
		_buttons.visible = _id == "demo_end"
		_transfer.visible = _id == "transfer"
		up = true
		$Land.play()
	_t += delta
	_pen_still += delta
	_scratch(scratches(_pen_down, _pen_still))
	var view := get_viewport().get_visible_rect().size
	var docked: bool = telescope != null and telescope.is_looking() and docks(_id)
	blocks_mouse = not docked
	var rest := rest_at(view, docked)
	var zoom := DOCK_ZOOM if docked else ZOOM
	# Docked over the survey: no veil, nothing but the paper's own rect takes the mouse.
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE if docked else Control.MOUSE_FILTER_STOP
	var centre := rest.lerp(Vector2(rest.x, -SIZE.y * zoom), 1.0 - Memo.slide_at(_t * Memo.IN_TIME / IN_TIME))
	var p := 0.0
	if _leaving >= 0.0:
		_leaving += delta
		p = clampf(_leaving / FLY_TIME, 0.0, 1.0)
		centre = Memo.fly_at(p, rest, _folder_at(view))
	_backdrop.color.a = 0.0 if docked else VEIL * clampf(_t / IN_TIME, 0.0, 1.0) * (1.0 - p)
	var size := lerpf(zoom, FLY_SCALE, ease(p, 2.0))
	_paper.scale = Vector2(size, size)
	_paper.rotation = deg_to_rad(lerpf(TILT, 14.0, p))
	_paper.position = centre - SIZE * 0.5
	if p >= 1.0:
		SaveManager.save.file_report(_id)  # Filed only once signed: quit before, it comes again.
		var id := _id
		_id = ""
		_paper.visible = false
		_backdrop.visible = false
		up = false
		blocks_mouse = false
		$Rustle.play()
		filed.emit(id)


## The reports due in `save` and not shown yet: the demo transfer paper, the closing paper (a new game after the ending), the
## welcome, then started events in EVENTS order. Once the demo is over, only its end (demo_end), once
## its memo (DEMO_COMPLETE) is earned.
static func due(save: SaveGame) -> Array[String]:
	var out: Array[String] = []
	if Events.Demo.over(save):
		if save.milestones.has(Memo.DEMO_COMPLETE.id):  # Its memo first: DONE quits.
			out.append("demo_end")
		return out
	if save.demo_transfer and not save.reports.has("transfer"):
		out.append("transfer")
	if save.closing_paper and not save.reports.has("closing"):
		out.append("closing")
	if not save.reports.has("welcome"):
		out.append("welcome")
	for id: String in Events.EVENTS:
		if not save.reports.has(id) and Events.due(id, save):
			out.append(id)
	return out


## Whether report `id` (up, `unsigned` so far, `leaving` -1 while it waits) is stale: no longer in
## `pending` (due()), so it leaves unsigned. A signed or leaving one is left alone.
static func stale(id: String, pending: Array[String], unsigned: bool, leaving: float) -> bool:
	return not id.is_empty() and unsigned and leaving < 0.0 and not pending.has(id)


## Where the paper's centre rests in a `view` px viewport: the middle, or `docked` (the survey open)
## in the bottom-right corner at DOCK_ZOOM, clear of the board, its header and the TO DESK button.
static func rest_at(view: Vector2, docked: bool) -> Vector2:
	if not docked:
		return view * 0.5
	return view - SIZE * DOCK_ZOOM * 0.5 - Vector2(DOCK_MARGIN, DOCK_MARGIN)


## Whether report `id` docks in the corner over the open survey: not one marked `centred` (THE SURVEY's
## operating instructions and milestone papers), which comes big, in the middle, over the veil like any other.
static func docks(id: String) -> bool:
	return not report(id).get("centred", false)


## The report with id `id`: the welcome, the demo's end or an event's.
static func report(id: String) -> Dictionary:
	if id == "welcome":
		return WELCOME
	if id == "closing":
		return CLOSING
	if id == "transfer":
		return TRANSFER
	return DEMO_END if id == "demo_end" else Events.EVENTS[id].report


## How report `r`'s text fits its paper in the current language: {re, body} font sizes and `body_y`,
## the top of the body. `fits` is false only if the body overflows even at BODY_MIN.
static func layout(r: Dictionary) -> Dictionary:
	var width := SIZE.x - 60.0
	var re := TranslationServer.translate(r.re) + "!"
	var body := TranslationServer.translate(r.body)
	var re_size := RE_SIZE
	while re_size > BODY_SIZE and _height(Memo.FONT, re, width, re_size) > RE_LINES * Memo.FONT.get_height(re_size) + 0.5:
		re_size -= 1
	var body_y := TEXT_TOP + _height(Memo.FONT, re, width, re_size) + 6.0
	var room := (BUTTONS_Y if r.get("buttons", false) else SIGN_BOX.position.y) - TEXT_GAP - body_y
	var body_size := BODY_SIZE
	while body_size > BODY_MIN and _height(Memo.BODY_FONT, body, width, body_size) > room:
		body_size -= 1
	return {re = re_size, body = body_size, body_y = body_y, fits = _height(Memo.BODY_FONT, body, width, body_size) <= room}


static func _height(font: Font, text: String, width: float, size: int) -> float:
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, size).y


## Whether the pen sounds: down on the paper and moved within PEN_STILL s (`still` s ago).
static func scratches(pen_down: bool, still: float) -> bool:
	return pen_down and still < PEN_STILL


## The pen's scratch on or off; a stroke longer than the take starts it over.
func _scratch(on: bool) -> void:
	var pen: AudioStreamPlayer = $Pen
	if on and not pen.playing:
		pen.play(randf() * PEN_START)
	elif not on and pen.playing:
		pen.stop()


## The ink a stroke through `points` adds: its length in px.
static func ink_of(points: PackedVector2Array) -> float:
	var out := 0.0
	for i in range(1, points.size()):
		out += points[i].distance_to(points[i - 1])
	return out


## A 32 px fountain pen pointing down-left, its nib at (1, 30).
static func pen_image() -> Image:
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for i in 32:
		for j in 32:
			# Distance from the pen's axis (the diagonal from the nib up-right) and how far along it.
			var along := (i + (31 - j)) / 2.0
			var off := absf(i - (31 - j)) / 1.4
			var width := 0.6 + clampf(along / 6.0, 0.0, 1.0) * 2.4
			if off <= width + 1.0 and along <= 29.0:
				var body := Color(0.16, 0.17, 0.2) if along > 7.0 else Color(0.62, 0.6, 0.52)
				image.set_pixel(i, j, Color(0.93, 0.93, 0.9) if off > width else body)
	return image


## Where a filed report flies: the FILES folder on screen, or the bottom-right corner without one.
func _folder_at(view: Vector2) -> Vector2:
	var folder: Node3D = memo.get_node("Folder") if memo != null else null
	if folder == null or not folder.visible or LateGame.away:
		return view - Vector2(120, 80)
	return get_viewport().get_camera_3d().unproject_position(folder.global_position)


func _signed() -> bool:
	return _strokes.reduce(func(ink: float, stroke: PackedVector2Array) -> float: return ink + ink_of(stroke), 0.0) >= SIGN_INK


func _on_paper_input(event: InputEvent) -> void:
	if _leaving >= 0.0 or _t < IN_TIME:
		return
	var mouse := event as InputEventMouse
	if mouse == null:
		return
	var at := mouse.position
	var buttons: bool = report(_id).get("buttons", false)
	var in_box := not buttons and SIGN_BOX.grow(-4.0).has_point(at)
	var on_ok := not buttons and _signed() and OK_BOX.has_point(at)
	_paper.mouse_default_cursor_shape = Control.CURSOR_CROSS if in_box else (Control.CURSOR_POINTING_HAND if on_ok else Control.CURSOR_ARROW)
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed and on_ok:
			_leaving = 0.0
			Signatures.save(_id, _strokes)  # Kept for the end card's credits.
			$Stamp.play()
		_pen_down = button.pressed and in_box
		if _pen_down:
			_strokes.append(PackedVector2Array([at]))
		_paper.accept_event()
		_paper.queue_redraw()
	elif event is InputEventMouseMotion and _pen_down:
		if not in_box:
			_pen_down = false
			return
		_pen_still = 0.0
		var stroke := _strokes[-1]
		stroke.append(at)
		_strokes[-1] = stroke
		_paper.queue_redraw()


func _draw_paper() -> void:
	if _id.is_empty():
		return
	var r := report(_id)
	var w := SIZE.x
	var ink := Memo.INK
	# The paper lies askew: feathered, or its edges and rules step.
	_paper.draw_rect(Rect2(Vector2(12, 12), SIZE), Color(0, 0, 0, 0.45), true, -1.0, true)
	_paper.draw_rect(Rect2(Vector2.ZERO, SIZE), Memo.PAPER, true, -1.0, true)
	_print(Memo.FONT, Vector2(30, 50), tr("OFFICE OF THE DIRECTOR"), 30, ink)
	_paper.draw_line(Vector2(30, 64), Vector2(w - 30, 64), ink, 3.0, true)
	_paper.draw_line(Vector2(30, 70), Vector2(w - 30, 70), ink, 1.0, true)
	# The fit runs shrink loops: once per report and language, not on every redraw (each pen move).
	var key := _id + "|" + TranslationServer.get_locale()
	if key != _fit_key:
		_fit_key = key
		_fit = layout(r)
	var fit := _fit
	_print(Memo.FONT, Vector2(30, TEXT_TOP + Memo.FONT.get_ascent(fit.re)), tr(r.re) + "!", fit.re, ink, w - 60, RE_LINES)
	_print(Memo.BODY_FONT, Vector2(30, fit.body_y + Memo.BODY_FONT.base_font.get_ascent(fit.body)), tr(r.body), fit.body, Color(ink, 0.9), w - 60)
	if not r.get("buttons", false):  # The buttons are Paper/Buttons and Paper/Transfer.
		_draw_signature(ink)


## Prints `text` on the paper at `at` (its first baseline), its glyphs drawn for the size they show at (ZOOM):
## at the paper's own size they would be stretched and soft.
func _print(font: Font, at: Vector2, text: String, print_size: int, ink: Color, width := -1.0, lines := -1, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	_paper.draw_multiline_string(font, at, text, align, width, print_size, lines, ink,
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND, TextServer.JUSTIFICATION_KASHIDA | TextServer.JUSTIFICATION_WORD_BOUND,
			TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, ZOOM)


## The signature field: a line to sign on, the ink, and OK once signed.
func _draw_signature(ink: Color) -> void:
	_paper.draw_rect(SIGN_BOX, Color(ink, 0.06), true, -1.0, true)
	_paper.draw_line(Vector2(SIGN_BOX.position.x + 10, SIGN_BOX.end.y - 17), Vector2(SIGN_BOX.end.x - 10, SIGN_BOX.end.y - 17), Color(ink, 0.5), 1.5, true)
	_print(Memo.FONT, Vector2(SIGN_BOX.position.x + 10, SIGN_BOX.end.y - 3), tr("SIGNATURE OF EMPLOYEE"), 11, Color(ink, 0.55))
	if _strokes.is_empty():
		_print(Memo.FONT, Vector2(SIGN_BOX.position.x + 14, SIGN_BOX.position.y + 32), tr("Sign here"), 16, Color(ink, 0.35))
	for stroke in _strokes:
		if stroke.size() >= 2:
			_paper.draw_polyline(stroke, INK, 2.5, true)
	if _signed():
		_paper.draw_rect(OK_BOX, Color(ink, 0.9), true, -1.0, true)
		_print(Memo.FONT, Vector2(OK_BOX.position.x, OK_BOX.position.y + 35), "OK", 28, Memo.PAPER, OK_BOX.size.x, 1, HORIZONTAL_ALIGNMENT_CENTER)


func _on_wish_pressed() -> void:
	OS.shell_open(STORE_URL)


func _on_done_pressed() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)  # SaveManager saves and quits.


## LITTLE MORE, PLEASE: the paper is filed and the demo goes on (Demo.over is false from here).
func _on_more_pressed() -> void:
	if _leaving >= 0.0:
		return
	Events.Demo.extra = true
	_leaving = 0.0


## TRANSFER FILE: the demo's save replaces this new game and the world reloads on it (asked once: the
## demo save carries no demo_transfer).
func _on_transfer_pressed() -> void:
	if _leaving >= 0.0:
		return
	set_process(false)  # The paper stays up until the world reloads: nothing is filed in the new save.
	SaveManager.transfer_demo()


## OPEN NEW FILE: the paper is filed and saved at once (never asked again, even if the game ends
## during the fly-off) and the new game goes on with the welcome.
func _on_new_file_pressed() -> void:
	if _leaving >= 0.0:
		return
	SaveManager.save.file_report("transfer")
	SaveManager.write_save()
	_leaving = 0.0
