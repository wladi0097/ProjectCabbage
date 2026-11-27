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
## (Esc first eases back out of a focused body); the game keeps running behind it.

const FADE_TIME := 0.35
## The refocus: the iris shuts over CLOSE_TIME (TICKS focus-ring ticks), stays shut HOLD_TIME while
## the view swaps, then opens over OPEN_TIME.
const CLOSE_TIME := 1.0
const HOLD_TIME := 0.25
const OPEN_TIME := 1.1
const TICKS := 4

var _fade: Tween
var _refocus: Tween

@onready var _back: Button = %Back
@onready var _site: LaunchSite = %World/LaunchSite
@onready var _universe: Universe = %World/Universe
@onready var _focus: ShaderMaterial = ($Focus as ColorRect).material
@onready var _owned: Control = %Owned
@onready var _owned_label: Label = %OwnedLabel
@onready var _owned_bar: ProgressBar = %OwnedBar
@onready var _tick: AudioStreamPlayer = $Tick


func _ready() -> void:
	visible = false
	modulate.a = 0.0
	_back.pressed.connect(close)
	_site.launched.connect(rocket_launched)
	_show_universe(SaveManager.save.rocket_launched)


func _process(_delta: float) -> void:
	if not visible:
		return
	var owned: float = SaveManager.save.universe_owned
	_owned_label.text = owned_text(owned)
	_owned_bar.value = owned
	var hovered := _universe.hovered
	if showing_universe():
		Hand.show_tip(hovered.title if hovered != null else "")
	else:
		var rocket := _site.get_node_or_null(^"RocketSite/Rocket") as RocketSite
		Hand.show_tip(rocket.hovered_tip() if rocket != null else "")


func open() -> void:
	if visible:
		return
	if _refocus == null or not _refocus.is_running():
		_show_universe(SaveManager.save.rocket_launched)
	visible = true
	_fade_to(1.0)


func close() -> void:
	if not visible:
		return
	_fade_to(0.0).tween_callback(hide)
	visible = modulate.a > 0.0  # Shut at once if it never faded in (a test, a frame-zero close).


func showing_universe() -> bool:
	return _universe.visible


## The rocket has flown off (LaunchSite.launched): it is on the books at once, and the telescope
## refocuses onto the universe.
func rocket_launched() -> void:
	SaveManager.save.rocket_launched = true
	if _refocus != null:
		_refocus.kill()
	_refocus = create_tween()
	_refocus.tween_method(_set_defocus, 0.0, 1.0, CLOSE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	for i in TICKS:
		_refocus.parallel().tween_callback(_tick.play).set_delay(CLOSE_TIME * i / TICKS)
	_refocus.tween_callback(_show_universe.bind(true))
	_refocus.tween_interval(HOLD_TIME)
	_refocus.tween_method(_set_defocus, 1.0, 0.0, OPEN_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for i in TICKS:
		_refocus.parallel().tween_callback(_tick.play).set_delay(OPEN_TIME * i / TICKS)


## The slip's line: the share owned to nine places ("UNIVERSE OWNED 0.000000000%").
func owned_text(percent: float) -> String:
	return tr("UNIVERSE OWNED %s") % ("%.9f%%" % percent)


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


## Esc eases back out of a focused body, else leaves; in _input so it gets Esc before the in-game
## menu (unhandled) opens.
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		if not (showing_universe() and _universe.back_out()):
			close()
		get_viewport().set_input_as_handled()
