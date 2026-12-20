class_name Planet
extends Node3D
## A body in the telescope's universe (Universe): this node is its orbit, turning about its parent;
## `Body` sits `distance` out along it, the globe (`size` in radius) spinning on itself.
## Hovered (Universe), the `rim` overlay rings it; `title` is its tooltip. Moons are Planets under a
## planet's Body. The faint ring drawn on the orbit is its own torus, 2 · RING_WIDTH wide at any distance.
## `Name` is its title on a constant-size tag (Universe shows it under EXTENDED SURVEY's wide home).

## Half the width of the orbit ring (scene units), the same at every distance.
const RING_WIDTH := 0.05
## The conversion gauge's outer radius, in body radii (`Progress`), and the ink of a converted body's
## name (its `Done` tick is the same cabbage green).
const PROGRESS_RING := 1.6
const DONE_INK := Color(0.6, 0.82, 0.48, 1.0)

@export var title := ""
@export var distance := 0.0
@export var size := 1.0
## rad/s about the parent, and about itself.
@export var orbit_speed := 0.0
@export var spin := 0.1
@export var material: Material
@export var rim: Material

@onready var _body: Node3D = $Body
@onready var _globe: Node3D = $Body/Globe
@onready var _mesh: MeshInstance3D = $Body/Globe/Mesh
@onready var _ring: MeshInstance3D = $Ring
@onready var _name: Label3D = $Body/Name
## The drone count tag, above the body (the name sits below): Universe fills it while the survey runs.
## Always OUR interns, in our pale green ink on every body (grey ones too: never the body's defence); a
## rival count only ever shows in rust beside the ⚠ (show_alert).
@onready var _count: Label3D = $Body/Count
## Ours flying in, right of the count in a dimmer shade of our ink with an arrow ("→200"): never read as a cost.
@onready var _coming: Label3D = $Body/Coming
## The interns a grey body next to ours needs (Survey.needs), in grey: alone where the count stands, or
## after our count as "/ 400".
@onready var _needs: Label3D = $Body/Needs
## The status tag above the count, in rust (GALAXY: OVERSTAFFED): Universe fills it.
@onready var _tag: Label3D = $Body/Tag


func _ready() -> void:
	_name_ink = _name.modulate
	_coming.font_size = _count.font_size
	_coming.offset.y = _count.offset.y
	_needs.offset.y = _count.offset.y
	_needs.font_size = mini(_count.font_size, maxi(_needs.font_size, roundi(_count.font_size * 0.8)))  # Never bigger than the count.
	_done.pixel_size = _name.pixel_size
	_done.font_size = _name.font_size
	_body.position.x = distance
	_globe.scale = Vector3.ONE * size
	_ring.visible = distance > 0.0 and orbit_ring
	if _ring.visible:
		var torus := TorusMesh.new()
		torus.inner_radius = distance - RING_WIDTH
		torus.outer_radius = distance + RING_WIDTH
		torus.rings = 160
		torus.ring_segments = 3
		_ring.mesh = torus
	_mesh.material_override = material
	_name.text = title


func _process(delta: float) -> void:
	if not driven:
		rotate_y(orbit_speed * delta)
	_globe.rotate_y(spin * delta)
	if _threat.visible:  # The zoom changes the ring's size on screen.
		pin_alert(get_viewport().get_camera_3d())


func centre() -> Vector3:
	return _globe.global_position


## The globe's shown radius: `size`, or more while Universe holds it at a minimum (show_min_radius).
func radius() -> float:
	return _globe.scale.x


## Draws the globe at least `min_radius` big (0: its own size) so a small body still reads from far
## out. Picking grows with it (the collision shape is under the globe); `size` stays the authored one.
func show_min_radius(min_radius: float) -> void:
	_globe.scale = Vector3.ONE * maxf(size, min_radius)


## Slides the name tag sideways just enough that it stays `margin` px inside `camera`'s frame (a body
## near the edge would cut its name off: "ANIAKEA"); the done tick moves with it. Centred again once
## the body is clear of the edge.
func keep_name_on_screen(camera: Camera3D, margin := 16.0) -> void:
	var was := _name.offset.x
	_name.offset.x = 0.0
	var at := _name.global_position
	if _name.visible and camera != null and not camera.is_position_behind(at):
		var width := _width(_name, tr(_name.text))
		var depth := -(camera.global_transform.affine_inverse() * at).z
		var half := camera.global_basis.x * (width / 2.0 * _name.pixel_size * depth)
		var left := camera.unproject_position(at - half).x
		var right := camera.unproject_position(at + half).x
		var frame := camera.get_viewport().get_visible_rect().size.x
		if right > left and width > 0.0:
			var shift := maxf(margin - left, 0.0) + minf(frame - margin - right, 0.0)
			_name.offset.x = shift * width / (right - left)
	_done.offset.x += _name.offset.x - was


func name_offset() -> float:
	return _name.offset.x


func name_shown() -> bool:
	return _name.visible


## The name tag's box on `camera`'s screen (px); empty while it is hidden or behind the camera. A
## fixed-size label is the same size at any distance: pixel_size · height / (2 · tan(fov / 2)) px a point.
func name_rect(camera: Camera3D) -> Rect2:
	var at := _name.global_position
	if not _name.visible or camera.is_position_behind(at):
		return Rect2()
	var height := maxf(1.0, camera.get_viewport().get_visible_rect().size.y)
	var px := _name.pixel_size * height / (2.0 * tan(deg_to_rad(camera.fov) * 0.5))
	var box := Vector2(_width(_name, tr(_name.text)), _name.font_size) * px
	var mid := camera.unproject_position(at) + Vector2(_name.offset.x, -_name.offset.y) * px
	return Rect2(mid - box / 2.0, box)


## The count tag's box on `camera`'s screen (px), the arrivals beside it included; empty while neither
## shows or it is behind the camera (Universe.declutter_counts).
func count_rect(camera: Camera3D) -> Rect2:
	var box := Rect2()
	for label: Label3D in [_count, _coming, _needs]:
		var at := label.global_position
		if not label.visible or camera.is_position_behind(at):
			continue
		var height := maxf(1.0, camera.get_viewport().get_visible_rect().size.y)
		var px := label.pixel_size * height / (2.0 * tan(deg_to_rad(camera.fov) * 0.5))
		var width: float = _widths[label] if _widths.has(label) else _width(label, label.text)
		var extent := Vector2(width, label.font_size) * px
		var mid := camera.unproject_position(at) + Vector2(label.offset.x, -label.offset.y) * px
		var one := Rect2(mid - extent / 2.0, extent)
		box = one if box.size == Vector2.ZERO else box.merge(one)
	return box


## The count tag's text width (font units) as show_count last set it (-1: not yet), and each row
## label's (count, needs, arrivals) by label.
var _count_width := -1.0
var _widths := {}
## A count tag's figure changes at most once per COUNT_TICK_USEC: Label3D rebuilds its whole mesh for
## every new text, and dozens of garrisons growing every frame cost more than the rest of the board (12
## ticks a second still reads as a running count). A tag appearing or going blank shows at once, and
## several calls in one frame (a fight's count over the garrison's) all apply. When and in which frame
## the figure last changed.
const COUNT_TICK_USEC := 83333
var _count_at := 0
var _count_frame := -1


## Every label the body wears (shown or not): name, count, arrivals, status tag, done tick, alert,
## threat line and stamp (SurveyInput fades the ones its handles would cover).
func labels() -> Array[Label3D]:
	return [_name, _count, _coming, _needs, _tag, _done, _alert, _threat, _stamp]


## Hides the count tag and the arrivals beside it until the next show_count (Universe.declutter_counts).
func hide_count() -> void:
	_count.visible = false
	_coming.visible = false
	_needs.visible = false


## Shows or hides the body's name tag.
func show_name(on: bool) -> void:
	_name.visible = on


## Shows `text` on the drone count tag, `needs` (needs_text, grey) after it and `coming` (ours en route,
## coming_text) last, each in its own ink ("" hides any). The row is centred over the body.
func show_count(text: String, coming := "", needs := "") -> void:
	_count.visible = text != ""
	_coming.visible = coming != ""
	_needs.visible = needs != ""
	if _count.text == text and _coming.text == coming and _needs.text == needs and _count_width >= 0.0:
		return  # Same tags as last frame: the widths and offsets stand.
	var now := Time.get_ticks_usec()
	var frame := Engine.get_process_frames()
	var appears := (text == "") != (_count.text == "") or (coming == "") != (_coming.text == "") 			or (needs == "") != (_needs.text == "")
	if _count_width >= 0.0 and not appears and frame != _count_frame and now - _count_at < COUNT_TICK_USEC:
		return  # Held: the figure ticks on at the next tick.
	_count_at = now if _count_width >= 0.0 else now - (index % 5) * int(COUNT_TICK_USEC / 5.0)  # Staggered: not all at once.
	_count_frame = frame
	if _count.text != text:
		_count.text = text
	if _coming.text != coming:
		_coming.text = coming
	if _needs.text != needs:
		_needs.text = needs
	_count_width = _width(_count, text)
	var row: Array[Label3D] = []
	for label: Label3D in [_count, _needs, _coming]:
		_widths[label] = _width(label, label.text)
		if label.visible:
			row.append(label)
	var gap := _count.font_size * 0.3
	var span := -gap
	for label in row:
		span += _widths[label] + gap
	var x := -span / 2.0
	for label in row:
		label.offset.x = x + _widths[label] / 2.0
		x += _widths[label] + gap


func count_shown() -> String:
	return _count.text if _count.visible else ""


func coming_shown() -> String:
	return _coming.text if _coming.visible else ""


func needs_shown() -> String:
	return _needs.text if _needs.visible else ""


## The screen boxes (px) of the body's labels on `camera`'s screen: the count with its arrivals, the
## status tag, the conversion ring and its name, the shown ones (Universe keeps Drone 1's name tag clear
## of them: never over a body's name either, user 2026-12-20).
func upper_rects(camera: Camera3D) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _name.visible and _name.text != "" and not camera.is_position_behind(_name.global_position):
		out.append(Universe.label_rect(camera, _name))
	var count := count_rect(camera)
	if count.size != Vector2.ZERO:
		out.append(count)
	if _tag.visible and not camera.is_position_behind(_tag.global_position):
		out.append(Universe.label_rect(camera, _tag))
	if _progress.visible and not camera.is_position_behind(centre()):  # The conversion ring: no tag over it.
		var ring := radius() * PROGRESS_RING / SurveyInput.pixel_size(camera, centre())
		out.append(Rect2(camera.unproject_position(centre()) - Vector2.ONE * ring, Vector2.ONE * ring * 2.0))
	return out


static func _width(label: Label3D, text: String) -> float:
	var font := label.font if label.font != null else ThemeDB.fallback_font
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x


## Shows `text` on the status tag ("" hides it).
func show_tag(text: String) -> void:
	_tag.visible = text != ""
	if _tag.text != text:
		_tag.text = text


func tag_text() -> String:
	return _tag.text if _tag.visible else ""


## The count tag's text: whole drones on site. A body we own shows its count even at 0 (where to drag
## from), and with its hiring cap `cap` after a slash once it hires ("1.2K / 4K", Survey.hire_cap); any
## other only while drones are on it. Arrivals and carry-over may stand above the cap (only hiring stops
## there): then the count shows alone, never "219 / 109".
static func count_text(ours: bool, on_site: float, cap := 0.0) -> String:
	if ours and cap >= 1.0 and floorf(on_site) <= floorf(cap):
		return "%s / %s" % [Num.big(floorf(on_site)), Num.big(floorf(cap))]
	return Num.big(floorf(on_site)) if ours or on_site >= 1.0 else ""


## The grey needs number (Survey.needs; below 0: none): alone "400", after our count "/ 400".
static func needs_text(needs: float, after_count: bool) -> String:
	if needs < 0.0:
		return ""
	return ("/ %s" if after_count else "%s") % Num.big(ceilf(needs))


## Ours flying in, beside the count: an arrow and the whole drones on their way ("→200"); "" for none.
static func coming_text(arriving: float) -> String:
	return "→" + Num.big(floorf(arriving)) if arriving >= 1.0 else ""


func highlight(on: bool) -> void:
	_mesh.material_overlay = rim if on else null
	_state.material_overlay = rim if on else null


func is_highlighted() -> bool:
	return _mesh.material_overlay != null


# --- THE SURVEY (owned by the survey builders) ---
## Slot in the Survey arrays, unique and contiguous from 0 per tier; -1 = not on a board.
@export var index := -1
## Real Earth masses (tape and tooltip only).
@export var mass := 0.0
## Authored resistance.
@export var r0 := 0.0
## Neighbour indexes on the same tier; empty on SYSTEM (all neighbours).
@export var lanes: Array[int] = []
## Draws the faint orbit ring round the parent (false on GALAXY: its nodes stand still, lanes join them).
@export var orbit_ring := true
## True once the Survey sets the angle: the orbit stops turning itself (the globe still spins).
var driven := false

@onready var _state: MeshInstance3D = $Body/Globe/State
@onready var _warn: MeshInstance3D = $Body/Globe/Warn
## The conversion gauge (a ring filling clockwise while a grey body is converted) and the tick a
## converted body wears beside its name.
@onready var _progress: MeshInstance3D = $Body/Progress
@onready var _done: Label3D = $Body/Done
var _name_ink := Color.WHITE
## What show_state last drew (it skips a frame that changes nothing), and the cluster's galaxy swarms it
## tints (universe_node; none elsewhere).
var _shown_side := -1
var _shown_progress := NAN
@onready var _swarms: Array[GeometryInstance3D] = _find_swarms()


func _find_swarms() -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for path: NodePath in [^"Body/Globe/Galaxies", ^"Body/Globe/Bulges"]:
		var swarm := get_node_or_null(path) as GeometryInstance3D
		if swarm != null:
			out.append(swarm)
	return out


## The local orbit angle about the parent (Survey.angle).
func set_angle(radians: float) -> void:
	driven = true
	if rotation.y != radians:  # A board that stands still sends the same angle every frame: no re-transform.
		rotation.y = radians


## The survey's tint over the globe: `side` is Survey.GREY 0 / OURS 1 / UNAFFILIATED 2, `progress` 0..1
## the conversion sweep. Lives on the `State` shell only, never on `material` or the globe's overrides.
func show_state(side: int, progress: float) -> void:
	if side == _shown_side and progress == _shown_progress:  # Every frame from Universe.sync: only changes cost.
		return
	_shown_side = side
	_shown_progress = progress
	_state.set_instance_shader_parameter(&"owner", side)
	_state.set_instance_shader_parameter(&"progress", progress)
	_state.visible = side != 0 or progress > 0.0
	_progress.visible = side == 0 and progress > 0.0 and progress < 1.0
	if _progress.visible:
		_progress.set_instance_shader_parameter(&"progress", progress)
		_progress.scale = Vector3.ONE * radius() * PROGRESS_RING
	# A UNIVERSE cluster's galaxies and their bulges take the same tint (universe_node, GalaxyCluster).
	for swarm in _swarms:
		swarm.set_instance_shader_parameter(&"owner", side)
		swarm.set_instance_shader_parameter(&"progress", progress)


## A converted body's done state: its name in DONE_INK and the green tick beside it (where the name
## would be while it is hidden).
func show_done(on: bool) -> void:
	_done.visible = on
	_name.modulate = DONE_INK if on else _name_ink
	if not on:
		return
	_done.offset = _name.offset
	if _name.visible:
		var font := _name.font if _name.font != null else ThemeDB.fallback_font
		var width := font.get_string_size(tr(_name.text), HORIZONTAL_ALIGNMENT_LEFT, -1, _name.font_size).x
		_done.offset.x += width / 2.0 + _name.font_size * 0.6


func is_done() -> bool:
	return _done.visible


## The rust warning ring round the body while a works council forms on it (Survey.walk_from).
func warn(on: bool) -> void:
	_warn.visible = on


func is_warned() -> bool:
	return _warn.visible


@onready var _alert: Label3D = $Body/Alert
@onready var _stamp: Label3D = $Body/Stamp
@onready var _threat: Label3D = $Body/Threat


## The rust warning sign on the body itself: rivals hold it (Universe); `threat` pinned just right of its
## ring in the same rust (the pickets and the odds, or on a body of ours a RAID's count, countdown and
## odds; "" for none). Pinned to its own body (pin_alert), never above it where it would sit next to a
## neighbour (the review of 2026-11-29: Sagittarius A and B).
func show_alert(on: bool, threat := "") -> void:
	_alert.visible = on
	_threat.visible = threat != ""
	if _threat.text != threat:
		_threat.text = threat


## Gap between the ring and the rival number, in label units (about px at 1080).
const PIN_GAP := 4.0


## Puts the rival number just right of the conversion ring (PROGRESS_RING), level with the body, as big
## as the ring is on `camera`'s screen now (the sign stays centred on the body: the scene's offset).
func pin_alert(camera: Camera3D) -> void:
	if camera == null or not _threat.visible or camera.is_position_behind(centre()):
		return
	_set_offset_x(_threat, ring_units(camera, _threat) + PIN_GAP)


## The conversion ring's radius on `camera`'s screen in `label`'s units (a fixed-size label's offsets).
func ring_units(camera: Camera3D, label: Label3D) -> float:
	var height := maxf(1.0, camera.get_viewport().get_visible_rect().size.y)
	var per_unit := label.pixel_size * height / (2.0 * tan(deg_to_rad(camera.fov) * 0.5))
	return radius() * PROGRESS_RING / SurveyInput.pixel_size(camera, centre()) / per_unit


## A Label3D rebuilds its mesh on every offset change: only a move of half a unit or more is applied.
static func _set_offset_x(label: Label3D, x: float) -> void:
	if absf(label.offset.x - x) >= 0.5:
		label.offset.x = x


func is_alerted() -> bool:
	return _alert.visible


func threat_text() -> String:
	return _threat.text if _threat.visible else ""


## The stamp a fight leaves on the body (Universe): `text` in `ink`, `alpha` 0..1 as it fades (0 hides it).
func show_stamp(text: String, ink: Color, alpha: float) -> void:
	_stamp.visible = alpha > 0.0 and text != ""
	if not _stamp.visible:
		return
	if _stamp.text != text:
		_stamp.text = text
	_stamp.modulate = Color(ink, 1.0)
	# The fade on the instance, not the label's colours: a colour change rebuilds the Label3D's mesh every frame.
	_stamp.transparency = 1.0 - clampf(alpha, 0.0, 1.0)


func stamp_text() -> String:
	return _stamp.text if _stamp.visible else ""
