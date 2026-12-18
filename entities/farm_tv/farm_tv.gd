class_name FarmTv
extends Node3D
## Stage 2's way to the farm: a TV remote drops onto the desk once card `family_farm` is stamped
## (never in the demo, `bought`: it ends at that card, and LITTLE MORE, PLEASE plays on without the farm).
## Clicked, the camera glides left to an old CRT standing at 45 degrees in the back-left corner of the
## L desk (table.blend's left arm, left of the desk view) and frames its glass; the set powers on. The glass shows `ScreenViewport`, a 2D
## SubViewport (`screen_scene`), and mouse input over the glass is
## passed into it. TO DESK (the top view key right of the glass, see below) or Esc pans back (a
## click elsewhere off the glass does nothing). The TV corner (`Corner`) is its own
## node so the farm section can be built onto it later. Sits at the world origin; the remote, the set,
## its lamps and materials are laid out in farm_tv.tscn.
## Channels: the CH 1 / CH 2 keys at the top of the right panel (built like BACK; Corner/Tv/Channel1, Channel2
## are their pilot windows, lit for the channel showing) switch the glass
## between `screen_scene` (the fields) and `tree_scene` (the farm tree, locked until its card) with
## STATIC_TIME of static; the channel is kept in save.farm_channel.
## The view keys under the CH keys: one framed block (`Corner/Tv/Frame`: a chrome surround round a dark
## well), three keys of one size (KEY_HALF) evenly spaced (KEY_CENTRES), built like the CH keys (a pale
## plate in a chrome rim, the arrow lit and the stencil inked oxblood on hover). Top to bottom they read
## in VIEW_ORDER like every view switcher, each always in its own place (KEY_VIEWS): TO DESK (`Desk`, the
## model's BackArrow, `Stencil`; Esc too: back to the desk), TO MAP (`Split`: to_map, a dip to dark, `Dip`,
## the camera at the map table, `map`, the set off; once the shortcut card is stamped, MapTable.shortcut),
## TO SPACE (`Space`: to_space, the same dip, the set off, the camera home at the desk and the telescope's
## view open, Telescope.look; with the telescope, Telescope.bought: its card, nothing to buy). A key not
## open yet stands blank in its place (plate and rim, no arrow, no stencil, not pressable), as the map
## table's console blanks its sockets. The power lamp sits on the case under the panel.
## go_to_tv() is the map's way here (its TO FARM button, in the same dip).

const CARD := "family_farm"
const Demo := preload("res://globalScripts/demo.gd")
## The camera's places and the one order every view switcher lists them in, top to bottom (this set's
## keys; the map table's buttons stand in it in its scene): the desk first, then the views as they open
## (the farm TV, the map table, the telescope). A switcher leaves out its own view and those not open yet.
const VIEW_DESK := &"desk"
const VIEW_FARM := &"farm"
const VIEW_MAP := &"map"
const VIEW_SPACE := &"space"
const VIEW_ORDER: Array[StringName] = [VIEW_DESK, VIEW_FARM, VIEW_MAP, VIEW_SPACE]
## Each view's stencil on a switcher's button.
const VIEW_LABELS := {VIEW_DESK: "TO DESK", VIEW_FARM: "TO FARM", VIEW_MAP: "TO MAP", VIEW_SPACE: "TO SPACE"}
## The view keys (keys()), top to bottom, and where each goes (in VIEW_ORDER).
const KEY_DESK := 0
const KEY_MAP := 1
const KEY_SPACE := 2
const KEY_VIEWS: Array[StringName] = [VIEW_DESK, VIEW_MAP, VIEW_SPACE]
## The hint slip under a view key, by where it goes.
const HINTS := {VIEW_DESK: "Back to the desk", VIEW_MAP: "Straight to the map", VIEW_SPACE: "Straight to the telescope"}
## The glass in the model: centre, normal +Z, half size (m), and the viewport it shows (px).
const SCREEN_CENTRE := Vector3(-0.025, 0.33, 0.262)
const SCREEN_HALF := Vector2(0.374063, 0.19)
const SCREEN_PIXELS := Vector2(1512, 768)
## Barrel warp of the glass; the same as WARP in crt_screen.gdshader.
const WARP := 0.06
## The view keys' faces (KEY_*, top to bottom, the block under the CH keys on the narrow right panel)
## and the half size of each, rim included (the click target), as the glass.
const KEY_CENTRES: Array[Vector3] = [Vector3(0.404063, 0.299, 0.2655), Vector3(0.404063, 0.243, 0.2655), Vector3(0.404063, 0.187, 0.2655)]
const KEY_HALF := Vector2(0.023, 0.024)
## A view key's stencil hovered: the oxblood of the map table's buttons (pale ink would vanish on the key).
const MAP_HOVER_INK := Color(0.6, 0.1, 0.08)
## The CH 1 / CH 2 keys at the top of the panel, as BACK (the model's CZ), rim included.
const CHANNEL_CENTRES: Array[Vector3] = [Vector3(0.404063, 0.47, 0.263), Vector3(0.404063, 0.385, 0.263)]
const CHANNEL_HALF := Vector2(0.023, 0.039)
## The power lamp's glow at full power; dark (0) with the set off, i.e. while the camera is on the desk.
const LAMP_GLOW := 1.1
## The TV view: the set's case (CASE_HALF_W either side of the glass's centre + VIEW_SHIFT) fills
## WIDTH_FILL of the view's width, unless the glass would then fill more than FILL of its height
## (wide screens): the closer of the two never crops the set.
const WIDTH_FILL := 0.9
const FILL := 0.72
const CASE_HALF_W := 0.446
const DESK_FOV := 40.0
## The TV view sits this far right of the glass (m): on the middle of the case, BACK button included.
const VIEW_SHIFT := 0.03
## ...and looks down at it this much (degrees): nearly from the front, the desk under the set showing.
const VIEW_PITCH := 10.0
const PAN_TIME := 1.05
## The set switches on this far into the pan and takes POWER_TIME to open up; off takes OFF_TIME.
const POWER_AT := 0.45
const POWER_TIME := 0.55
const OFF_TIME := 0.25
const HUM_DB := -10.0
const DROP_HEIGHT := 1.6
const DROP_TIME := 0.45
## A key's face (plate, arrow or pilot window, stencil) grows KEY_GROW hovered and shrinks KEY_SINK into
## its rim pressed, round the key's centre. The TV is seen straight on, where a key's depth (the desk
## buttons' lift and press) does not show: its size does.
const KEY_GROW := 0.08
const KEY_SINK := 0.15
## Hovered, the remote lifts off the desk and tips its nose up at the set (m, rad, s), like the ledger.
const REMOTE_LIFT := 0.03
const REMOTE_TILT := 0.14
const REMOTE_HOVER_TIME := 0.15
const STATIC_TIME := 0.12
## A channel switch also slips the vertical hold: the picture rolls ROLL_FROM of its height and
## settles back over ROLL_TIME s (the glass shader's `roll`), under the static.
const ROLL_FROM := 0.3
const ROLL_TIME := 0.22
## A buy on either channel (their `purchased`): the glass flashes like a CRT refresh, up REFRESH_GAIN
## over REFRESH_IN s and back over REFRESH_OUT s (the glass shader's `brightness`).
const REFRESH_GAIN := 0.14
const REFRESH_IN := 0.04
const REFRESH_OUT := 0.26
## The set's keys: hovered they come up (KEY_GROW) over KEY_IN s and sink back over KEY_OUT s; pressed
## they go in (KEY_SINK) over KEY_DOWN s and come back up over KEY_UP s with a short overshoot.
## The remote on the desk dips REMOTE_DIP m when clicked, the same way.
const KEY_IN := 0.1
const KEY_OUT := 0.14
const KEY_DOWN := 0.06
const KEY_UP := 0.15
const REMOTE_DIP := 0.006
## The shortcuts (TO FARM, TO MAP) do not fly the camera across the room (twice the desk glides' way and
## a half turn with a roll, in the same time: it made players sick). The screen dips to dark over
## DIP_OUT s, the camera cuts to SETTLE_FROM of the way along the destination's own glide from the
## desk, and the rest of that glide (its last, small stretch) plays as the dark lifts over DIP_IN s.
const DIP_OUT := 0.15
const DIP_IN := 0.25
const SETTLE_FROM := 0.85
## A channel key's pilot window glow (a pale phosphor green, the keys' material): off, the channel
## showing (times the set's power: dark with the set off), hovered.
const BUTTON_GLOW: Array[float] = [0.0, 1.4, 4.5]
## The OS cursor at the TV (the desk's 3D hand hides there): the TV's own pixel glove images
## (tools/make_farm_sprites.py, the screen's pixel style) for the pointer, the open and the closed hand
## (FarmScreen.POINT / OPEN_HAND / GRAB), with their hotspots (px). The plain arrow is the pointing glove
## too, as the desk's hand points when it is over nothing: the whole TV view shows only the TV's icons.
## Only while the TV has the mouse (use_gloves): everywhere else the same shapes are the system's.
const CURSORS := {
	Input.CURSOR_ARROW: [preload("res://assets/sprites/cursors/pointer.png"), Vector2(11, 1)],
	Input.CURSOR_POINTING_HAND: [preload("res://assets/sprites/cursors/pointer.png"), Vector2(11, 1)],
	Input.CURSOR_CAN_DROP: [preload("res://assets/sprites/cursors/hand_open.png"), Vector2(15, 15)],
	Input.CURSOR_DRAG: [preload("res://assets/sprites/cursors/hand_grab.png"), Vector2(15, 17)],
}

## The camera is off the desk: on its way to the TV, there, or on its way back (away_at). The
## projector's PULL tab hides meanwhile and only comes back once the camera is home. Kept in LateGame
## (LateGame.away), where the chapter-1 desk reads it.
static var away: bool:
	get:
		return LateGame.away
	set(value):
		LateGame.away = value
## Whether the pixel gloves are the OS cursors now (use_gloves); Godot has no getter for them.
static var gloves := false

@export var screen_scene: PackedScene
@export var tree_scene: PackedScene
## The telescope TO SPACE opens (MainStoryWorld); without one the key is not on the set.
@export var telescope: Telescope
## The map table TO MAP hands the camera to (MainStoryWorld); without one the key is never split.
@export var map: MapTable

var _lamp_energy: Array[float] = []
var _back_hover := false
var _map_hover := false
var _space_hover := false
## The shortcuts' dip to dark (dip), while it runs.
var _dip_tween: Tween
## The channel button under the mouse (1, 2; 0 none), the channels' screens, seconds of static left.
var _channel_hover := 0
var _channels: Array[CanvasItem] = []
var _static_left := 0.0
## 0 on the desk, 1 at the TV; the set's power 0..1.
var _view := 0.0
var _power := 0.0
var _at_tv := false
var _on_glass := false
var _tween: Tween
var _remote_tween: Tween
var _camera: Camera3D
## One tween per key (its lift and press), keyed by its lead mesh (the arrow, a CH key's pilot window),
## each key's pose now (key_scale) and its face: [centre, [part, resting transform]...].
var _key_tweens := {}
var _key_poses := {}
var _faces := {}
var _refresh_tween: Tween
var _roll_tween: Tween
var _desk_view: Transform3D

@onready var _screen: SubViewport = $ScreenViewport
@onready var _remote: StaticBody3D = $Remote
@onready var _model: Node3D = $Remote/Model
## Where the remote lies: on the desk's left, between the tally machine and the ledger.
@onready var _remote_rest := _remote.position
## The TV corner, its own node so the farm section can be built onto it later.
@onready var _corner: Node3D = $Corner
@onready var _glass: ShaderMaterial = $Corner/Tv/Screen.material_override
@onready var _led: StandardMaterial3D = $Corner/Tv/Led.material_override
@onready var _arrow: StandardMaterial3D = $Corner/Tv/BackArrow.material_override
@onready var _arrow_mesh: MeshInstance3D = $Corner/Tv/BackArrow
## The screen's own glow, with the power.
@onready var _glow: OmniLight3D = $Corner/Glow
## The TV corner's own lamps: they fade in with the pan so the desk view's light stays as it was.
@onready var _lamps: Array[OmniLight3D] = [$Corner/Lamp, $Corner/Fill, $Corner/Step, $Corner/Wash]
## Shown while the camera is off the desk: the hand hides and the OS cursor comes back.
@onready var _cursor: Control = $Cursor
## The shortcuts' dark (dip), over everything; clear (alpha 0) otherwise.
@onready var _dark: ColorRect = $Dip/Dark
## The hint slip that follows the mouse over a view key (HINTS: where it goes).
@onready var _hint: Label = $HintLayer/Hint
## TO MAP's stencil and arrow (the BACK arrow's mesh), shown once it is open.
@onready var _map_stencil: Label3D = $Corner/Tv/Split/MapStencil
@onready var _map_ink := _map_stencil.modulate
@onready var _map_arrow: MeshInstance3D = $Corner/Tv/Split/MapArrow
## The burst of static over the glass on a channel switch, and the channel buttons.
@onready var _static: CanvasItem = $ScreenViewport/Static
@onready var _buttons: Array[MeshInstance3D] = [$Corner/Tv/Channel1, $Corner/Tv/Channel2]  # their pilot windows
## TO SPACE's arrow and stencil, shown with the telescope.
@onready var _space_arrow: MeshInstance3D = $Corner/Tv/Space/Arrow
@onready var _space_stencil: Label3D = $Corner/Tv/Space/Stencil


func _ready() -> void:
	away = false  # Static: a scene reload (reset, debug start) must not keep the camera "at the TV".
	use_gloves(false)
	_camera = get_viewport().get_camera_3d()
	_desk_view = _camera.transform
	for light in _lamps:
		_lamp_energy.append(light.light_energy)
	var hit := $Remote/Interactable as Interactable
	hit.grabbed.connect(_toggle)
	hit.hovered.connect(func() -> void: $DeskHover.cue(_remote.global_position))  # On the desk: its bus.
	hit.hovered.connect(_lift_remote.bind(1.0))
	hit.unhovered.connect(_lift_remote.bind(0.0))
	_glass.set_shader_parameter(&"screen_tex", _screen.get_texture())
	_screen.world_2d = World2D.new()  # Its own canvas: the desk's 2D overlays must not show on the glass.
	for scene: PackedScene in [screen_scene, tree_scene]:
		var channel: CanvasItem = scene.instantiate()
		_screen.add_child(channel)
		_channels.append(channel)
		if channel is FarmScreen:
			(channel as FarmScreen).purchased.connect(refresh)
		elif channel is FarmTree:
			(channel as FarmTree).purchased.connect(refresh)
	_show_channel()
	var owned := bought(SaveManager.save)
	_remote.visible = owned
	_corner.visible = owned
	_set_power(0.0)
	_show_keys()
	var tv := $Corner/Tv
	_face(_arrow_mesh, KEY_CENTRES[KEY_DESK], [$Corner/Tv/Desk/Plate, $Corner/Tv/Stencil])
	_face(_map_arrow, KEY_CENTRES[KEY_MAP], [$Corner/Tv/Split/Plate, _map_stencil])
	_face(_space_arrow, KEY_CENTRES[KEY_SPACE], [$Corner/Tv/Space/Plate, _space_stencil])
	for i in _buttons.size():
		_face(_buttons[i], CHANNEL_CENTRES[i], [tv.get_node("Ch%dPlate" % (i + 1)), tv.get_node("Ch%dStencil" % (i + 1))])


## Key `lead`'s face: it and `parts`, posed round `centre` (the Tv's space).
func _face(lead: Node3D, centre: Vector3, parts: Array) -> void:
	var face: Array = [centre]
	for part: Node3D in [lead] + parts:
		face.append([part, part.transform])
	_faces[lead] = face


func _process(delta: float) -> void:
	_show_keys()
	use_gloves(gloves_wanted(_at_tv and takes_input(_at_tv, BossReport.up, _menu_open()), Hand.tree_under_mouse()))
	if _at_tv:
		SaveManager.save.tv_seconds += delta
	_static_left = maxf(_static_left - delta, 0.0)
	_static.visible = _static_left > 0.0
	if not _remote.visible and bought(SaveManager.save):
		_drop()
	_cursor.visible = _view > 0.0
	_light_corner()
	_hint.visible = hint_shown(_back_hover or _map_hover or _space_hover, BossReport.up)
	if _hint.visible:
		var key := key_frame(KEY_MAP if _map_hover else KEY_SPACE if _space_hover else KEY_DESK)
		var below := _camera.unproject_position(key * Vector3(0.0, -KEY_HALF.y - 0.07, 0.0))
		_hint.position = below - Vector2(_hint.size.x / 2.0, 0.0)
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _view > 0.0 else SubViewport.UPDATE_DISABLED
	var hum := _view * _power
	if hum > 0.001:
		$Hum.volume_db = HUM_DB + linear_to_db(hum)
		if not $Hum.playing:
			$Hum.play()
	elif $Hum.playing:
		$Hum.stop()


func _input(event: InputEvent) -> void:
	# _input, not _unhandled_input: the pause menu (later in the tree) would take Esc first.
	# A boss report is up: it takes the mouse (and Esc goes to the pause menu), not the TV.
	# The pause menu is open (Esc during a report's flight can open it): its buttons take the mouse.
	if dipping():
		get_viewport().set_input_as_handled()  # Esc or a click mid-shortcut must not catch the camera mid-cut.
		return
	if not takes_input(_at_tv, BossReport.up, _menu_open()):
		return
	if event.is_action_pressed("ui_cancel"):
		_pan(false)
		get_viewport().set_input_as_handled()
		return
	var mouse := event as InputEventMouse
	if mouse == null:
		return
	# Nothing behind the TV view takes the mouse: it goes into the screen or pans back.
	get_viewport().set_input_as_handled()
	var from := _camera.project_ray_origin(mouse.position)
	var dir := _camera.project_ray_normal(mouse.position)
	_hover_back(_on_key(KEY_DESK, from, dir))
	_hover_map(_on_key(KEY_MAP, from, dir))
	_hover_space(_on_key(KEY_SPACE, from, dir))
	_hover_channel(_channel_at(from, dir))
	var uv := glass_uv(screen_frame(), from, dir)
	var was_on := _on_glass
	_on_glass = on_glass(uv)
	if _on_glass:
		if not was_on:  # Without it the screen only hears hover motion after a click.
			_screen.notification(NOTIFICATION_VP_MOUSE_ENTER)
		var inner := mouse.duplicate() as InputEventMouse
		inner.position = screen_pixel(uv)
		inner.global_position = inner.position
		_screen.push_input(inner, true)
		_set_cursor()
		return
	if was_on:
		_screen.notification(NOTIFICATION_VP_MOUSE_EXIT)
	_set_cursor()
	var button := mouse as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		if _map_hover:
			_press(KEY_MAP)
			return
		if _space_hover:
			_press(KEY_SPACE)
			return
		if _channel_hover > 0:
			$Click.cue(channel_frame(_channel_hover).origin)
			_press_key(_buttons[_channel_hover - 1])
			_switch(_channel_hover)
			return
		if leaves_tv(_back_hover):
			_press(KEY_DESK)


## The views `shown` maps to true, in VIEW_ORDER.
static func views_listed(shown: Dictionary) -> Array[StringName]:
	var on: Array[StringName] = []
	for view in VIEW_ORDER:
		if shown.get(view, false):
			on.append(view)
	return on


## View key `key` pressed: off to where it goes (key_view).
func _press(key: int) -> void:
	$Click.cue(key_frame(key).origin)
	_press_key(_key_mesh(key))
	match key_view(key):
		VIEW_DESK:
			_pan(false)
		VIEW_MAP:
			to_map()
		VIEW_SPACE:
			to_space()


## The view keys open on the set, top to bottom (KEY_*): TO DESK always, TO MAP and TO SPACE once open.
func keys() -> Array[int]:
	var on: Array[int] = [KEY_DESK]
	if map_shown():
		on.append(KEY_MAP)
	if space_shown():
		on.append(KEY_SPACE)
	return on


## Where the set's open keys go, in VIEW_ORDER: the desk, the map with the shortcut, space with the telescope.
func views() -> Array[StringName]:
	return views_listed({VIEW_DESK: true, VIEW_MAP: map_shown(), VIEW_SPACE: space_shown()})


## Where view key `key` goes (KEY_VIEWS); &"" while it stands blank.
func key_view(key: int) -> StringName:
	return KEY_VIEWS[key] if keys().has(key) else &""


## View key `key`'s face in the world, as screen_frame.
func key_frame(key: int) -> Transform3D:
	return _corner.global_transform * Transform3D(Basis(), KEY_CENTRES[key])


## The face of the key that goes to `view`, as screen_frame.
func view_frame(view: StringName) -> Transform3D:
	return key_frame(KEY_VIEWS.find(view))


## Whether a ray from `from` along `dir` hits view key `key` while it is open.
func _on_key(key: int, from: Vector3, dir: Vector3) -> bool:
	return keys().has(key) and on_glass(rect_uv(key_frame(key), KEY_HALF, from, dir))


## Whether a click off the glass presses the BACK key (TO DESK, or where key_view sends it): only on
## the key itself (a click that misses the glass, e.g. while dragging a seed or a cabbage, must not leave).
static func leaves_tv(on_back: bool) -> bool:
	return on_back


## The channel showing for `save`: 2 (the farm tree) or else 1 (the fields).
static func shown_channel(save: SaveGame) -> int:
	return 2 if save.farm_channel == 2 else 1


## The power lamp's glow for the set's power `power` (0 off .. 1 on): dark when off, no blinking.
static func lamp_glow(power: float) -> float:
	return LAMP_GLOW * clampf(power, 0.0, 1.0)


## The cursor at the TV: a pointer on BACK or a CH key (`on_key`), on the glass what the screen
## asks for (`glass`: its hovered control's shape), the arrow elsewhere.
static func tv_cursor(on_key: bool, on_glass_now: bool, glass: Input.CursorShape) -> Input.CursorShape:
	if on_key:
		return Input.CURSOR_POINTING_HAND
	return glass if on_glass_now else Input.CURSOR_ARROW


## Whether the camera is off the desk (`away`): at or bound for the TV, or still panning back (view > 0).
static func away_at(at_tv: bool, view: float) -> bool:
	return at_tv or view > 0.0


## A CH key's pilot window glow for its state `glow` (0 off, 1 the channel showing, 2 hovered) on a set
## at power `power`: the channel showing is lit only while the set is on.
static func key_glow(glow: int, power: float) -> float:
	return BUTTON_GLOW[glow] * (clampf(power, 0.0, 1.0) if glow == 1 else 1.0)


## Channel `channel`'s (1, 2) key face in the world, as screen_frame.
func channel_frame(channel: int) -> Transform3D:
	return _corner.global_transform * Transform3D(Basis(), CHANNEL_CENTRES[channel - 1])


## The channel key a ray hits (1, 2), or 0.
func _channel_at(from: Vector3, dir: Vector3) -> int:
	for i in CHANNEL_CENTRES.size():
		if on_glass(rect_uv(channel_frame(i + 1), CHANNEL_HALF, from, dir)):
			return i + 1
	return 0


## Whether TO SPACE is on the set: the telescope is there and there is one to go to.
func space_shown() -> bool:
	return telescope != null and Telescope.bought(SaveManager.save)


## A key's arrow and stencil show once it is open; until then it stands blank.
func _show_keys() -> void:
	var map_on := map_shown()
	_map_arrow.visible = map_on
	_map_stencil.visible = map_on
	var space_on := space_shown()
	_space_arrow.visible = space_on
	_space_stencil.visible = space_on


## TO SPACE: the screen dips to dark, the set is off, the camera home at the desk and the telescope's view
## opens (Telescope.look).
func to_space() -> void:
	if not _at_tv or not space_shown() or dipping():
		return
	_at_tv = false  # Takes nothing meanwhile (the dip eats Esc and the mouse).
	dip(func() -> void:
		leave()
		telescope.look(true))


## Switches the set to channel `channel` with a burst of static, kept in the save.
func _switch(channel: int) -> void:
	if channel == shown_channel(SaveManager.save):
		return
	SaveManager.save.farm_channel = channel
	_static_left = STATIC_TIME
	_roll()
	$ChannelStatic.cue(screen_frame().origin)  # The hiss under the picture's snow.
	if _on_glass:
		_on_glass = false
		_screen.notification(NOTIFICATION_VP_MOUSE_EXIT)
	_show_channel()


## Shows the saved channel's screen and lights its button.
func _show_channel() -> void:
	var channel := shown_channel(SaveManager.save)
	for i in _channels.size():
		_channels[i].visible = i + 1 == channel
	_light_buttons()


func _hover_channel(channel: int) -> void:
	if channel == _channel_hover:
		return
	if _channel_hover > 0:
		_lift_key(_buttons[_channel_hover - 1], false)
	if channel > 0:
		_lift_key(_buttons[channel - 1], true)
	_channel_hover = channel
	if channel > 0:
		$RemoteHover.cue(channel_frame(channel).origin)  # The remote's switch-contact tick.
	_light_buttons()
	_set_cursor()


func _light_buttons() -> void:
	var channel := shown_channel(SaveManager.save)
	for i in _buttons.size():
		var glow := 2 if _channel_hover == i + 1 else 1 if channel == i + 1 else 0
		(_buttons[i].material_override as StandardMaterial3D).emission_energy_multiplier = key_glow(glow, _power)


func _exit_tree() -> void:
	use_gloves(false)
	Mix.set_focus(Mix.Table.FARM, 0.0)


## Whether the pixel gloves are the cursor: the TV has the mouse (`tv_has_mouse`) and it is not on an
## upgrade tree (`tree`, the farm tree on CH2), where the system cursor shows as on every tree.
static func gloves_wanted(tv_has_mouse: bool, tree: UpgradeTree) -> bool:
	return tv_has_mouse and tree == null


## The pixel gloves (CURSORS) as the OS cursors, or (off) the system's own shapes back.
static func use_gloves(on: bool) -> void:
	if on == gloves:
		return
	gloves = on
	for shape: Input.CursorShape in CURSORS:
		Input.set_custom_mouse_cursor(CURSORS[shape][0] if on else null, shape, CURSORS[shape][1] if on else Vector2.ZERO)


## Sets the OS cursor (tv_cursor). Set straight on the display: the desk's default shape stays the arrow.
func _set_cursor() -> void:
	var hovered := _screen.gui_get_hovered_control() if _on_glass else null
	var glass: int = Input.CURSOR_ARROW
	if hovered != null:
		glass = hovered.get_cursor_shape()
	var shape := tv_cursor(_back_hover or _map_hover or _space_hover or _channel_hover > 0, _on_glass, glass as Input.CursorShape)
	DisplayServer.cursor_set_shape(int(shape) as DisplayServer.CursorShape)


## The SubViewport shown on the glass; its content is `screen_scene`.
func screen_viewport() -> SubViewport:
	return _screen


## The glass's frame in the world: centre, +Z out of the glass, +Y up the screen.
func screen_frame() -> Transform3D:
	return _corner.global_transform * Transform3D(Basis(), SCREEN_CENTRE)


## Whether TO MAP is open: the shortcut card is stamped and there is a map table to go to.
func map_shown() -> bool:
	return map != null and MapTable.shortcut(SaveManager.save)


## The map's TO FARM, in the dip's dark: the camera cuts to the last stretch of the desk's glide to
## the TV (SETTLE_FROM) and settles on the set from there.
func go_to_tv() -> void:
	if _at_tv:
		return
	_view = SETTLE_FROM
	_pan(true)
	_set_view(_view)  # Now, not on the tween's first step: no frame shows the desk.


## TO MAP: the screen dips to dark, the set is off and the camera at the map table (MapTable.arrive).
func to_map() -> void:
	if not _at_tv or not map_shown() or dipping():
		return
	_at_tv = false  # Takes nothing meanwhile (the dip eats Esc and the mouse).
	dip(func() -> void:
		leave()
		map.arrive())


## The shortcuts' way across the room: the screen goes dark over DIP_OUT s, `cut` moves the camera,
## and the dark lifts over DIP_IN s. Input is eaten until it is done.
func dip(cut: Callable) -> void:
	_dip_tween = create_tween()
	_dip_tween.tween_property(_dark, "color:a", 1.0, DIP_OUT)
	_dip_tween.tween_callback(cut)
	_dip_tween.tween_property(_dark, "color:a", 0.0, DIP_IN)
	_dip_tween.finished.connect(func() -> void: _dip_tween = null)


## Whether a shortcut's dip is running.
func dipping() -> bool:
	return _dip_tween != null


## In a shortcut's dark: the set is off and the corner unlit at once, the camera handed on.
func leave() -> void:
	_pan(false)
	_tween.kill()
	_set_power(0.0)
	_set_view(0.0)


## Whether the TV takes Esc and the mouse: only at the TV with no boss report up and no menu open.
static func takes_input(at_tv: bool, report_up: bool, menu_open: bool) -> bool:
	return at_tv and not report_up and not menu_open


## Whether the "Back to the desk" slip shows: on the BACK plate, and not over a boss report (it is
## on a higher layer than the report and would float above it).
static func hint_shown(back_hover: bool, report_up: bool) -> bool:
	return back_hover and not report_up


## Whether the remote and the set are on the desk: the farm card stamped, in the full game only.
static func bought(save: SaveGame) -> bool:
	return save.stamped.has(CARD) and not Demo.active()


## The camera on the glass (`screen`, as screen_frame) from VIEW_PITCH above, shifted VIEW_SHIFT
## to the right, as close as WIDTH_FILL and FILL allow on a view `aspect` (width / height) wide.
static func tv_view(screen: Transform3D, aspect := 16.0 / 9.0) -> Transform3D:
	var half_tan := tan(deg_to_rad(DESK_FOV) / 2.0)
	var distance := maxf(CASE_HALF_W / WIDTH_FILL / (half_tan * aspect), SCREEN_HALF.y / FILL / half_tan)
	var look := screen.basis * Basis(Vector3.RIGHT, -deg_to_rad(VIEW_PITCH))
	return Transform3D(look, screen.origin + look.z * distance + screen.basis.x * VIEW_SHIFT)


## The camera `t` of the way (0 desk, 1 TV) along the pan, eased in and out.
static func view_at(desk: Transform3D, tv: Transform3D, t: float) -> Transform3D:
	return desk.interpolate_with(tv, ease(clampf(t, 0.0, 1.0), -2.0))


## Where a ray hits the glass, as UV (0,0 top left .. 1,1 bottom right); (-1, -1) if it misses
## the glass's plane.
static func glass_uv(screen: Transform3D, from: Vector3, dir: Vector3) -> Vector2:
	return rect_uv(screen, SCREEN_HALF, from, dir)


## Where a ray hits a flat rectangle of half size `half` centred on `frame` (+Z out of it), as
## glass_uv.
static func rect_uv(frame: Transform3D, half: Vector2, from: Vector3, dir: Vector3) -> Vector2:
	var hit: Variant = Plane(frame.basis.z, frame.origin).intersects_ray(from, dir)
	if hit == null:
		return Vector2(-1, -1)
	var local: Vector3 = frame.affine_inverse() * (hit as Vector3)
	return Vector2(local.x / half.x, -local.y / half.y) * 0.5 + Vector2(0.5, 0.5)


static func on_glass(uv: Vector2) -> bool:
	return uv.x >= 0.0 and uv.x <= 1.0 and uv.y >= 0.0 and uv.y <= 1.0


## The viewport pixel seen at glass `uv`, through the CRT's barrel warp.
static func screen_pixel(uv: Vector2) -> Vector2:
	var c := uv * 2.0 - Vector2.ONE
	c += c * Vector2(c.y * c.y, c.x * c.x) * WARP
	return (c * 0.5 + Vector2(0.5, 0.5)) * SCREEN_PIXELS


func _menu_open() -> bool:
	return get_tree().get_nodes_in_group(&"blocks_hand").any(func(n: Node) -> bool:
		return n != _cursor and n is CanvasItem and (n as CanvasItem).is_visible_in_tree())


func _pan(to_tv: bool) -> void:
	_at_tv = to_tv
	away = away_at(to_tv, _view)
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel()
	var goal := 1.0 if to_tv else 0.0
	var time := PAN_TIME * absf(goal - _view)
	_tween.tween_method(_set_view, _view, goal, time)
	if to_tv:
		_tween.tween_callback(func() -> void: $TvOn.cue(screen_frame().origin)).set_delay(time * POWER_AT)
		_tween.tween_method(_set_power, 0.0, 1.0, POWER_TIME).set_delay(time * POWER_AT)
	elif _power > 0.0:
		$TvOff.cue(screen_frame().origin)
		_tween.tween_method(_set_power, _power, 0.0, OFF_TIME)
	if _on_glass:
		_on_glass = false
		_screen.notification(NOTIFICATION_VP_MOUSE_EXIT)
	if not to_tv:
		_hover_back(false)
		_hover_map(false)
		_hover_space(false)
		_hover_channel(0)
		_set_cursor()


## The corner lit and the set on as `t` of the way (0 desk, 1 here) along the glide here; the ending's
## camera (entities/ending/) lights it this way too.
func light_up(t: float) -> void:
	_view = t
	_set_power(t)
	_light_corner()


func _light_corner() -> void:
	for i in _lamps.size():
		_lamps[i].light_energy = _lamp_energy[i] * smoothstep(0.0, 0.5, _view)  # Up early: the corner reads mid-pan.
		_lamps[i].visible = _view > 0.0


func _set_view(t: float) -> void:
	_view = t
	Mix.set_focus(Mix.Table.FARM, t)  # The tables' sounds fade with the camera.
	away = away_at(_at_tv, t)
	var view := get_viewport().get_visible_rect().size
	_camera.transform = view_at(_desk_view, tv_view(screen_frame(), view.x / maxf(view.y, 1.0)), t)


func _set_power(p: float) -> void:
	_power = p
	_glass.set_shader_parameter(&"power", p)
	_led.emission_energy_multiplier = lamp_glow(p)
	_light_buttons()
	_glow.light_energy = 0.5 * p


## Lifts the remote's model `k` (0 resting .. 1 hovered) off the desk, nose up.
func _lift_remote(k: float) -> void:
	if _remote_tween != null:
		_remote_tween.kill()
	_remote_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_remote_tween.tween_property(_model, "position:y", REMOTE_LIFT * k, REMOTE_HOVER_TIME)
	_remote_tween.tween_property(_model, "rotation:x", -REMOTE_TILT * k, REMOTE_HOVER_TIME)


func _toggle() -> void:
	$DeskClick.cue(_remote.global_position)  # The remote on the desk: the desk's bus.
	_press_remote()
	_pan(not _at_tv)


func _drop() -> void:
	_remote.visible = true
	_corner.visible = true
	_remote.position = _remote_rest + Vector3.UP * DROP_HEIGHT
	var tween := create_tween()
	tween.tween_property(_remote, "position", _remote_rest, DROP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: $Thud.cue(_remote.global_position))
	tween.tween_property(_model, "scale", Vector3(1.06, 0.8, 1.06), 0.06)
	tween.tween_property(_model, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Lights the BACK arrow and turns the cursor into a pointing hand while the mouse is on it.
func _hover_back(on: bool) -> void:
	if on == _back_hover:
		return
	_back_hover = on
	_arrow.emission_energy_multiplier = 2.4 if on else 0.0
	_lift_key(_arrow_mesh, on)
	if on:
		_hint.text = HINTS[VIEW_DESK]
		$RemoteHover.cue(key_frame(KEY_DESK).origin)
	_set_cursor()


## Lights the TO MAP stencil and turns the cursor into a pointing hand while the mouse is on it.
func _hover_map(on: bool) -> void:
	if on == _map_hover:
		return
	_map_hover = on
	_map_stencil.modulate = MAP_HOVER_INK if on else _map_ink
	(_map_arrow.material_override as StandardMaterial3D).emission_energy_multiplier = 2.4 if on else 0.0
	_lift_key(_map_arrow, on)
	if on:
		_hint.text = HINTS[VIEW_MAP]
		$RemoteHover.cue(key_frame(KEY_MAP).origin)
	_set_cursor()


## Lights TO SPACE's arrow, inks its stencil and turns the cursor into a pointing hand while the mouse
## is on it (as TO MAP).
func _hover_space(on: bool) -> void:
	if on == _space_hover:
		return
	_space_hover = on
	_space_stencil.modulate = MAP_HOVER_INK if on else _map_ink
	(_space_arrow.material_override as StandardMaterial3D).emission_energy_multiplier = 2.4 if on else 0.0
	_lift_key(_space_arrow, on)
	if on:
		_hint.text = HINTS[VIEW_SPACE]
		$RemoteHover.cue(key_frame(KEY_SPACE).origin)
	_set_cursor()


## The remote's button goes down under the click and comes back up (to its hovered lift).
func _press_remote() -> void:
	if _remote_tween != null:
		_remote_tween.kill()
	var lift := _model.position.y
	_remote_tween = create_tween()
	_remote_tween.tween_property(_model, "position:y", lift - REMOTE_DIP, KEY_DOWN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_remote_tween.tween_property(_model, "position:y", lift, KEY_UP).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## View key `key`'s arrow (its lead mesh: the key's face lifts and presses with it).
func _key_mesh(key: int) -> MeshInstance3D:
	return [_arrow_mesh, _map_arrow, _space_arrow][key]


## A key's face at pose `p` (-1 pressed in, 0 resting, 1 hovered): its size (1 resting).
static func key_scale(p: float) -> float:
	return 1.0 + p * (KEY_GROW if p > 0.0 else KEY_SINK)


## Key `lead` rises and grows while hovered (`on`) or sinks back, eased.
func _lift_key(lead: Node3D, on: bool) -> void:
	var tween := _key_tween(lead).set_trans(Tween.TRANS_CUBIC if on else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_method(_pose_key.bind(lead), _key_poses.get(lead, 0.0), 1.0 if on else 0.0, KEY_IN if on else KEY_OUT)


## Key `lead` pressed: in, shrinking into its rim, then back up to its hovered pose with a short overshoot.
func _press_key(lead: Node3D) -> void:
	var tween := _key_tween(lead)
	tween.tween_method(_pose_key.bind(lead), _key_poses.get(lead, 0.0), -1.0, KEY_DOWN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_method(_pose_key.bind(lead), -1.0, 1.0, KEY_UP).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Poses every part of key `lead`'s face at `p` (key_scale round the key's centre).
func _pose_key(p: float, lead: Node3D) -> void:
	_key_poses[lead] = p
	var face: Array = _faces[lead]
	var centre: Vector3 = face[0]
	var s := key_scale(p)
	var pose := Transform3D(Basis.from_scale(Vector3(s, s, 1.0)), Vector3(centre.x * (1.0 - s), centre.y * (1.0 - s), 0.0))
	for i in range(1, face.size()):
		var part: Node3D = face[i][0]
		part.transform = pose * (face[i][1] as Transform3D)


## `lead`'s one tween, the old one killed.
func _key_tween(lead: Node3D) -> Tween:
	var old: Tween = _key_tweens.get(lead)
	if old != null:
		old.kill()
	var tween := create_tween()
	_key_tweens[lead] = tween
	return tween


## A buy on the screen: the glass flashes up and settles back, like a CRT refresh.
func refresh() -> void:
	if _refresh_tween != null:
		_refresh_tween.kill()
	_refresh_tween = create_tween()
	_refresh_tween.tween_method(_set_brightness, 1.0, 1.0 + REFRESH_GAIN, REFRESH_IN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_refresh_tween.tween_method(_set_brightness, 1.0 + REFRESH_GAIN, 1.0, REFRESH_OUT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_brightness(b: float) -> void:
	_glass.set_shader_parameter(&"brightness", b)


## The channel switch's roll: the picture slips ROLL_FROM up and settles.
func _roll() -> void:
	if _roll_tween != null:
		_roll_tween.kill()
	_roll_tween = create_tween()
	_roll_tween.tween_method(_set_roll, ROLL_FROM, 0.0, ROLL_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_roll(r: float) -> void:
	_glass.set_shader_parameter(&"roll", r)
