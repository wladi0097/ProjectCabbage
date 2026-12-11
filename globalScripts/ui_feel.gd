extends Node
## UiFeel: every 2D button and slider in the game reacts to the hand, like heavy office equipment.
## Each BaseButton/Slider that enters the tree (in a 3D SubViewport too) gets a brightness hover
## (self_modulate, only while it is untinted) with a quiet typewriter tick, and a key-press sound on
## button_down. Buttons outside containers also dip in scale; TextureButtons darken while held; buttons
## in containers press in through the theme (pressed StyleBox content 2 px lower). Sliders tick while
## dragged, at most every SLIDER_GAP s, the pitch following the value.
## Only user actions sound (mouse_entered, button_down, a drag): never toggled/value_changed from code.
## Opt-outs (metadata in the .tscn): feel_off skips a node entirely; feel_quiet keeps the hover but
## plays no press sound (for buttons that play their own). The in-game menu and settings are skipped
## (SKIPPED_SCENES), as they have their own sound code.
## Also the shared panel slide (panel_in/panel_out) and the shared refusal (refuse).

const SKIPPED_SCENES: Array[String] = ["res://ui/in_game_menu.tscn", "res://ui/sub/settings_ui.tscn"]
const HOVER_LIGHT := Color(1.1, 1.1, 1.1)
const HOVER_IN := 0.1
const HOVER_OUT := 0.14
## Hover ticks closer together than this are dropped (sweeping over a row of buttons).
const HOVER_GAP := 0.03
const PRESS_SCALE := Vector2(0.97, 0.97)
const PRESS_DARK := Color(0.88, 0.88, 0.88)
const PRESS_DOWN := 0.06
const PRESS_UP := 0.15
const SLIDER_GAP := 0.06
## Panels: in with a slide + fade, out faster.
const PANEL_IN := 0.19
const PANEL_OUT := 0.12
const PANEL_SLIDE := Vector2(0, 20)
## The refusal: a red blink and a small horizontal shake, about REFUSE_STEP * 4 s.
const REFUSE_RED := Color(1.0, 0.42, 0.36)
const REFUSE_SHAKE := 4.0
const REFUSE_STEP := 0.05

@onready var _hover: AudioStreamPlayer = $Hover
@onready var _press: AudioStreamPlayer = $Press
@onready var _slider: AudioStreamPlayer = $Slider
@onready var _denied: AudioStreamPlayer = $Denied

var _hover_next := 0
var _slider_next := 0


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	_sweep(get_tree().root)


func _sweep(node: Node) -> void:
	_on_node_added(node)
	for child in node.get_children():
		_sweep(child)


## Deferred: metadata a parent's _ready sets and the node's final place are known by then.
func _on_node_added(node: Node) -> void:
	if node is BaseButton or node is Slider:
		_hook_later.call_deferred(node)


## A node freed before the deferred call comes through as a dead Variant: skipped.
func _hook_later(node: Variant) -> void:
	if is_instance_valid(node):
		hook(node as Control)


## Whether `node` gets no feel: opted out, or inside the menu or settings.
func skipped(node: Node) -> bool:
	if node.get_meta(&"feel_off", false):
		return true
	var at := node
	while at != null:
		if at.scene_file_path in SKIPPED_SCENES:
			return true
		at = at.get_parent()
	return false


## Whether `control` has the feel wired.
func hooked(control: Control) -> bool:
	return control.has_meta(&"_feel")


## Wires the feel into `control` once (reparent() adds a node again: the meta guards that).
func hook(control: Control) -> void:
	if not control.is_inside_tree() or hooked(control) or skipped(control):
		return
	control.set_meta(&"_feel", true)
	control.mouse_entered.connect(_on_hover.bind(control, true))
	control.mouse_exited.connect(_on_hover.bind(control, false))
	if control is BaseButton:
		var button := control as BaseButton
		button.button_down.connect(_on_press.bind(button, true))
		button.button_up.connect(_on_press.bind(button, false))
	else:
		var slider := control as Slider
		slider.drag_started.connect(slider.set_meta.bind(&"_feel_drag", true))
		slider.drag_ended.connect(func(_changed: bool) -> void: slider.set_meta(&"_feel_drag", false))
		slider.value_changed.connect(_on_slide.bind(slider))


func _on_hover(control: Control, on: bool) -> void:
	if control is BaseButton and (control as BaseButton).disabled:
		on = false
	elif on and Time.get_ticks_msec() >= _hover_next:
		_hover_next = Time.get_ticks_msec() + int(HOVER_GAP * 1000.0)
		_hover.play()
	# Only an untinted control lights up, so a colour the game set is never overwritten.
	var lit := control.self_modulate == HOVER_LIGHT
	if not lit and control.self_modulate != Color.WHITE:
		return
	if on == lit:
		return
	var t := _tween(control, &"_feel_hover").set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if on else Tween.EASE_IN)
	t.tween_property(control, "self_modulate", HOVER_LIGHT if on else Color.WHITE, HOVER_IN if on else HOVER_OUT)


func _on_press(button: BaseButton, down: bool) -> void:
	if down and not button.get_meta(&"feel_quiet", false):
		_press.play()
	# In a container the theme's pressed StyleBox carries the motion; a size or tint the game set stays.
	var free := not button.get_parent() is Container and button.scale.x > 0.96 and button.scale.x < 1.01
	var dark := button is TextureButton and (button.modulate == Color.WHITE or button.modulate == PRESS_DARK)
	if not free and not dark:
		return
	var t := _tween(button, &"_feel_press")
	if down:
		t.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		t.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var time := PRESS_DOWN if down else PRESS_UP
	if free:
		if button.pivot_offset == Vector2.ZERO:
			button.pivot_offset = button.size / 2.0
		t.tween_property(button, "scale", PRESS_SCALE if down else Vector2.ONE, time)
	if dark:
		t.parallel().tween_property(button, "modulate", PRESS_DARK if down else Color.WHITE, time)


## A value change while the player drags: a tick, at most every SLIDER_GAP s.
func _on_slide(value: float, slider: Slider) -> void:
	if not slider.get_meta(&"_feel_drag", false) or Time.get_ticks_msec() < _slider_next:
		return
	_slider_next = Time.get_ticks_msec() + int(SLIDER_GAP * 1000.0)
	var span := maxf(slider.max_value - slider.min_value, 0.0001)
	_slider.pitch_scale = 0.94 + 0.12 * (value - slider.min_value) / span
	_slider.play()


## The one stored tween of `control` under `key`, killed and made anew.
func _tween(control: Control, key: StringName) -> Tween:
	var old: Tween = control.get_meta(key) if control.has_meta(key) else null
	if old != null:
		old.kill()
	var t := control.create_tween()
	control.set_meta(key, t)
	return t


## Opens a panel: `root` fades in and slides up into place. Give it a full-rect root (a sheet with its
## shade), whose resting place the layout never moves, never a centred paper.
func panel_in(root: Control) -> void:
	var rest := _rest(root)
	root.remove_meta(&"_feel_closing")  # Opened again while closing: the close is called off.
	root.modulate.a = 0.0
	root.position = rest + PANEL_SLIDE
	var t := _tween(root, &"_feel_panel").set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(root, "modulate:a", 1.0, PANEL_IN)
	t.tween_property(root, "position", rest, PANEL_IN)
	t.chain().tween_callback(root.remove_meta.bind(&"_feel_rest"))


## Closes a panel opened with panel_in: a faster fade and drop, then `done` (hide it there). False if it
## is already closing (ignore the second close).
func panel_out(root: Control, done: Callable) -> bool:
	if closing(root):
		return false
	var rest := _rest(root)
	root.set_meta(&"_feel_closing", true)
	var t := _tween(root, &"_feel_panel").set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(root, "modulate:a", 0.0, PANEL_OUT)
	t.tween_property(root, "position", rest + PANEL_SLIDE * 0.5, PANEL_OUT)
	t.chain().tween_callback(func() -> void:
		done.call()
		root.modulate.a = 1.0
		root.position = rest
		root.remove_meta(&"_feel_rest")
		root.remove_meta(&"_feel_closing"))
	return true


## Whether `root` is sliding out (panel_out).
func closing(root: Control) -> bool:
	return root.get_meta(&"_feel_closing", false)


## Where `root` rests: its position when no slide runs (the running slide's own rest otherwise).
func _rest(root: Control) -> Vector2:
	if not root.has_meta(&"_feel_rest"):
		root.set_meta(&"_feel_rest", root.position)
	return root.get_meta(&"_feel_rest")


## The shared refusal (too poor, not allowed): `control` blinks red twice and shakes sideways a few
## pixels (about 0.2 s) with the denied buzz, then is back exactly as it was.
func refuse(control: Control) -> void:
	var rest: Vector2 = control.get_meta(&"_feel_refuse_rest", control.position)
	var ink: Color = control.get_meta(&"_feel_refuse_ink", control.modulate)
	control.set_meta(&"_feel_refuse_rest", rest)
	control.set_meta(&"_feel_refuse_ink", ink)
	control.position = rest
	_denied.play()
	var t := _tween(control, &"_feel_refuse")
	for step in [[REFUSE_SHAKE, REFUSE_RED], [-REFUSE_SHAKE, Color.WHITE], [REFUSE_SHAKE * 0.5, REFUSE_RED], [0.0, Color.WHITE]]:
		t.tween_property(control, "position:x", rest.x + float(step[0]), REFUSE_STEP)
		t.parallel().tween_property(control, "modulate", ink * (step[1] as Color), REFUSE_STEP)
	t.tween_callback(func() -> void:
		control.position = rest
		control.modulate = ink
		control.remove_meta(&"_feel_refuse_rest")
		control.remove_meta(&"_feel_refuse_ink"))


## Runs every feel tween on `control` to its end at once (tests, and anything that must not wait).
func finish(control: Control) -> void:
	for key: StringName in [&"_feel_hover", &"_feel_press", &"_feel_panel", &"_feel_refuse"]:
		var t: Tween = control.get_meta(key) if control.has_meta(key) else null
		if t != null and t.is_valid():
			t.custom_step(10.0)
