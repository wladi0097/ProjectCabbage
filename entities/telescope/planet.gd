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
## Whose a body is, on its rim (StateRing, show_state): ours solid green, rivals solid rust, grey broken
## into RING_DASHES dashes (nobody's yet). Rivals' figures (the interns an attack needs) read in RIVAL_INK.
const OURS_RIM := Color(0.48, 0.75, 0.26, 0.85)
const RIVAL_RIM := Color(0.8, 0.5, 0.42, 0.9)
const GREY_RIM := Color(0.62, 0.66, 0.65, 0.28)
const RING_DASHES := 16.0
const RIVAL_INK := Color(0.88, 0.62, 0.52, 1.0)
const NEED_INK := Color(0.6, 0.62, 0.6, 0.9)
## The icons on a body's count row (Mark, Hire) stand this many label units tall and wide.
const ICON_UNITS := 18.0
## Hiring on a body of ours (Survey.hiring_state, show_count's `hire`): none, hiring, full (stopped).
const HIRE_NONE := 0
const HIRE_ON := 1
const HIRE_FULL := 2

@export var title := ""
@export var distance := 0.0
@export var size := 1.0
## rad/s about the parent, and about itself.
@export var orbit_speed := 0.0
@export var spin := 0.1
@export var material: Material
@export var rim: Material
## The count row's icons: the interns a grey body needs (`Mark`, need_icon), the interns an attack on a
## rival body needs (fight_icon); hiring (`Hire`: hire_icon) or stopped at its cap (full_hire_icon).
@export var need_icon: Texture2D
@export var fight_icon: Texture2D
@export var hire_icon: Texture2D
@export var full_hire_icon: Texture2D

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
## The interns a grey body next to ours needs (Survey.needs), in grey: alone where the count stands, or
## after our count as "/ 400".
@onready var _needs: Label3D = $Body/Needs
## The status tag above the count, in rust (GALAXY: OVERSTAFFED): Universe fills it.
@onready var _tag: Label3D = $Body/Tag
@onready var _mark: Sprite3D = $Body/Mark
@onready var _hire: Sprite3D = $Body/Hire
@onready var _hire_note: Label3D = $Body/HireNote
## Ours flying in, a row of its own above the count and the status tag: "→ [intern] 25" in our ink (show_coming).
@onready var _coming_arrow: Label3D = $Body/ComingArrow
@onready var _coming_icon: Sprite3D = $Body/ComingIcon
@onready var _coming_count: Label3D = $Body/ComingCount


func _ready() -> void:
	_name_ink = _name.modulate
	_needs.offset.y = _count.offset.y
	_row_y = _count.offset.y
	_tag_gap = _tag.offset.y - _count.offset.y
	_name_y = _name.offset.y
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
	if look >= 0:
		for layer: MeshInstance3D in [_mesh, _state]:
			layer.set_instance_shader_parameter(&"look", float(look))
			layer.set_instance_shader_parameter(&"body_seed", float(index))
	_name.text = title


func _process(delta: float) -> void:
	if not driven:
		rotate_y(orbit_speed * delta)
	_globe.rotate_y(spin * delta)
	var camera := get_viewport().get_camera_3d()
	if _threat.visible or _full.visible:  # The zoom changes the ring's size on screen.
		pin_alert(camera)
	if _count.visible or _needs.visible or _tag.visible or _coming_count.visible:
		lift_row(camera)
	if not orbit_ring and (_name.visible or _done.visible):
		drop_name(camera)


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
	var at := _count.global_position
	if camera.is_position_behind(at):
		return box
	var height := maxf(1.0, camera.get_viewport().get_visible_rect().size.y)
	var px := _count.pixel_size * height / (2.0 * tan(deg_to_rad(camera.fov) * 0.5))
	for node: Node3D in _row_nodes():
		if not node.visible or not _spots.has(node):
			continue
		var spot: Rect2 = _spots[node]  # Centre and size in label units.
		var extent := spot.size * px
		var mid := camera.unproject_position(at) + Vector2(spot.position.x, -spot.position.y) * px
		var one := Rect2(mid - extent / 2.0, extent)
		box = one if box.size == Vector2.ZERO else box.merge(one)
	if _coming_count.visible:
		var one := Universe.label_rect(camera, _coming_count).merge(Universe.label_rect(camera, _coming_arrow))
		box = one if box.size == Vector2.ZERO else box.merge(one)
	return box


## The count row, left to right: the needs mark, the count, the needs figure, the hiring icon and its FULL
## note.
func _row_nodes() -> Array[Node3D]:
	return [_mark, _count, _needs, _hire, _hire_note]


## The count row's height over the body as the scene has it, and the status tag's above the row (label units).
var _row_y := 30.0
var _tag_gap := 24.0


## The count row's height (label units) over a body whose ring is `ring` units big on screen: the scene's,
## or just clear of the ring's top on a bigger ring (a dash of a grey rim between the digits read as a
## stray mark: "'59.5B", user 2026-12-20).
static func row_height(scene_y: float, ring: float, font_size: int) -> float:
	return maxf(scene_y, ring + font_size * 0.5 + PIN_GAP)


## Lifts the count row and the status tag over the ring on `camera`'s screen (row_height); the row is laid
## out again at the next show_count. Moves of under a unit are not applied (a Label3D rebuilds its mesh).
func lift_row(camera: Camera3D) -> void:
	if camera == null or camera.is_position_behind(centre()):
		return
	var y := row_height(_row_y, ring_units(camera, _count), _count.font_size)
	if absf(y - _count.offset.y) < 1.0:
		return
	_count.offset.y = y
	_needs.offset.y = y
	_tag.offset.y = y + _tag_gap
	_place_coming()
	_row_key = []  # Lay the row out again at the new height.


## The name's height as the scene has it (label units, below the body).
var _name_y := -34.0


## Drops the name and the done tick just clear of the ring's foot on `camera`'s screen, as lift_row lifts the
## count over its top (lane boards: their rings differ in size, and a name across its own ring did not read).
func drop_name(camera: Camera3D) -> void:
	if camera == null or camera.is_position_behind(centre()):
		return
	var y := -row_height(-_name_y, ring_units(camera, _name), _name.font_size)
	if absf(y - _name.offset.y) >= 1.0:
		_name.offset.y = y
		_done.offset.y = y


## The count tag's text width (font units) as show_count last set it (-1: not yet), and each row
## label's (count, needs, arrivals) by label.
var _count_width := -1.0
var _widths := {}
## Each row node's centre (position) and size, in label units, as show_count last laid them out.
var _spots := {}
## A count tag's figure changes at most once per COUNT_TICK_USEC: Label3D rebuilds its whole mesh for
## every new text, and dozens of garrisons growing every frame cost more than the rest of the board (12
## ticks a second still reads as a running count). A tag appearing or going blank shows at once, and
## several calls in one frame (a fight's count over the garrison's) all apply. When and in which frame
## the figure last changed.
const COUNT_TICK_USEC := 83333
var _count_at := 0
var _count_frame := -1
## The row's mark and hiring state as last laid out.
var _row_key := []


## Every label the body wears (shown or not): name, count, arrivals, status tag, done tick, alert,
## threat line and stamp (SurveyInput fades the ones its handles would cover).
func labels() -> Array[Label3D]:
	return [_name, _count, _needs, _tag, _done, _threat, _stamp, _hire_note, _coming_arrow, _coming_count]


## Hides the count tag and the arrivals beside it until the next show_count (Universe.declutter_counts).
func hide_count() -> void:
	for node in _row_nodes():
		node.visible = false
	show_coming("")


## Shows "→ [intern] `text`" (our interns flying here, Num-formatted) above the count row and the status
## tag, in our ink; "" hides it. Never beside the count: the row above it is free of every other tag.
func show_coming(text: String) -> void:
	var on := text != ""
	_coming_arrow.visible = on
	_coming_icon.visible = on
	_coming_count.visible = on
	if not on:
		return
	if _coming_count.text != text:
		_coming_count.text = text
	var gap := _count.font_size * 0.3
	var widths: Array[float] = [_width(_coming_arrow, _coming_arrow.text), ICON_UNITS, _width(_coming_count, text)]
	var x := -(widths[0] + widths[1] + widths[2] + gap * 2.0) / 2.0
	_coming_x = [x + widths[0] / 2.0, x + widths[0] + gap + ICON_UNITS / 2.0, x + widths[0] + widths[1] + gap * 2.0 + widths[2] / 2.0]
	_place_coming()


## Where the incoming row's three parts stand across (label units), set by show_coming.
var _coming_x: Array[float] = [0.0, 0.0, 0.0]


## Sets the incoming row's height: one step above the count row, two when the status tag takes the first.
func _place_coming() -> void:
	if not _coming_count.visible:
		return
	var y := _count.offset.y + _tag_gap * (2.0 if _tag.visible else 1.0)
	_coming_arrow.offset = Vector2(_coming_x[0], y)
	_coming_count.offset = Vector2(_coming_x[2], y)
	_coming_icon.offset = Vector2(_coming_x[1], y) * (_count.pixel_size / _coming_icon.pixel_size)


func coming_shown() -> String:
	return _coming_count.text if _coming_count.visible else ""


## Shows or hides the body's name tag.
func show_name(on: bool) -> void:
	_name.visible = on


## Shows `text` on the drone count tag and `needs` (needs_text) after it, each in its own ink ("" hides
## either; ours en route are on the hover card, not the map: "→25" read as nothing, user 2026-12-20). `mark` puts an icon before the row: &"intern" (the
## interns a grey body needs, grey) or &"fight" (the interns an attack needs, its figure in RIVAL_INK).
## `hire` (HIRE_*) ends it with the hiring icon, or the stopped one and FULL. The row is centred over the body.
func show_count(text: String, needs := "", mark := &"", hire := HIRE_NONE) -> void:
	_count.visible = text != ""
	_needs.visible = needs != ""
	_mark.visible = mark != &"" and (text != "" or needs != "")
	_hire.visible = hire != HIRE_NONE and text != ""
	_hire_note.visible = hire == HIRE_FULL and _hire.visible
	var key := [mark, hire]
	if _count.text == text and _needs.text == needs and _count_width >= 0.0 and key == _row_key:
		return  # Same tags as last frame: the widths and offsets stand.
	var now := Time.get_ticks_usec()
	var frame := Engine.get_process_frames()
	var appears := (text == "") != (_count.text == "") or (needs == "") != (_needs.text == "") or key != _row_key
	if _count_width >= 0.0 and not appears and frame != _count_frame and now - _count_at < COUNT_TICK_USEC:
		return  # Held: the figure ticks on at the next tick.
	_count_at = now if _count_width >= 0.0 else now - (index % 5) * int(COUNT_TICK_USEC / 5.0)  # Staggered: not all at once.
	_count_frame = frame
	_row_key = key
	if _count.text != text:
		_count.text = text
	if _needs.text != needs:
		_needs.text = needs
	if _mark.visible:
		_mark.texture = fight_icon if mark == &"fight" else need_icon
		_mark.modulate = RIVAL_INK if mark == &"fight" else NEED_INK
	var ink := RIVAL_INK if mark == &"fight" else NEED_INK
	if _needs.modulate != ink:
		_needs.modulate = ink
	if _hire.visible:
		_hire.texture = full_hire_icon if hire == HIRE_FULL else hire_icon
		_hire.modulate = NEED_INK if hire == HIRE_FULL else _count.modulate
	_count_width = _width(_count, text)
	var row: Array[Node3D] = []
	for node in _row_nodes():
		var label := node as Label3D
		_widths[node] = _width(label, label.text) if label != null else ICON_UNITS
		if node.visible:
			row.append(node)
	var gap := _count.font_size * 0.3
	var span := -gap
	for node in row:
		span += _widths[node] + gap
	var x := -span / 2.0
	for node in row:
		var mid: float = x + _widths[node] / 2.0
		var label := node as Label3D
		if label != null:
			label.offset = Vector2(mid, _count.offset.y)
			_spots[node] = Rect2(label.offset, Vector2(_widths[node], label.font_size))
		else:
			var sprite := node as Sprite3D
			var unit := _count.pixel_size / sprite.pixel_size  # Texture px a label unit.
			sprite.offset = Vector2(mid, _count.offset.y) * unit
			_spots[node] = Rect2(Vector2(mid, _count.offset.y), Vector2.ONE * ICON_UNITS)
		x += _widths[node] + gap


func count_shown() -> String:
	return _count.text if _count.visible else ""


## The count row's icons shown: the mark (&"intern", &"fight", &"" for none) and the hiring state (HIRE_*).
func mark_shown() -> StringName:
	return _row_key[0] if _mark.visible and not _row_key.is_empty() else &""


func hire_shown() -> int:
	return _row_key[1] if _hire.visible and not _row_key.is_empty() else HIRE_NONE


func needs_shown() -> String:
	return _needs.text if _needs.visible else ""


## The screen boxes (px) of the body's labels on `camera`'s screen: the count with its arrivals, the
## status tag, the conversion ring and its name, the shown ones (the hover card stands clear of them).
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
	_place_coming()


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
## Which galaxy (GALAXY: a kind of galaxy_shape) or cluster form (UNIVERSE: GalaxyCluster.FORMS) it is, the same
## on every run; no two neighbours share one (tools/survey_layout.py). -1: a globe, nothing to choose.
@export var look := -1
## Draws the faint orbit ring round the parent (false on GALAXY: its nodes stand still, lanes join them).
@export var orbit_ring := true
## True once the Survey sets the angle: the orbit stops turning itself (the globe still spins).
var driven := false

@onready var _state: MeshInstance3D = $Body/Globe/State
@onready var _warn: MeshInstance3D = $Body/Warn
@onready var _unrest: Sprite3D = $Body/Unrest
## The conversion gauge (a ring filling clockwise while a grey body is converted) and the tick a
## converted body wears beside its name.
@onready var _progress: MeshInstance3D = $Body/Progress
@onready var _state_ring: MeshInstance3D = $Body/StateRing
@onready var _done: Label3D = $Body/Done
var _name_ink := Color.WHITE
## What show_state last drew (it skips a frame that changes nothing), and the cluster's galaxy swarms it
## tints (universe_node; none elsewhere).
var _shown_side := -1
var _shown_progress := NAN
@onready var _swarms: Array[GeometryInstance3D] = _find_swarms()


func _find_swarms() -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	var swarm := get_node_or_null(^"Body/Globe/Galaxies") as GeometryInstance3D
	if swarm != null:
		out.append(swarm)
	return out


## The local orbit angle about the parent (Survey.angle).
func set_angle(radians: float) -> void:
	driven = true
	if rotation.y != radians:  # A board that stands still sends the same angle every frame: no re-transform.
		rotation.y = radians


## The survey's tint over the globe: `side` is Survey.GREY 0 / OURS 1 / UNAFFILIATED 2 / STRIKING 3, `progress` 0..1
## the conversion sweep. Lives on the `State` shell only, never on `material` or the globe's overrides.
func show_state(side: int, progress: float) -> void:
	if side == _shown_side and progress == _shown_progress:  # Every frame from Universe.sync: only changes cost.
		return
	_shown_side = side
	_shown_progress = progress
	_state.set_instance_shader_parameter(&"owner", side)
	_state.set_instance_shader_parameter(&"progress", progress)
	_state.visible = side != 0 or progress > 0.0
	if look >= 0:  # The galaxy itself: its grey stops where the state shell's colour starts.
		_mesh.set_instance_shader_parameter(&"owner", side)
		_mesh.set_instance_shader_parameter(&"progress", progress)
	# On strike (Survey.STRIKING, 3): the gauge shows how far the police have ended it, from empty.
	_progress.visible = (side == 0 and progress > 0.0 and progress < 1.0) or side == 3
	_state_ring.visible = not _progress.visible
	_state_ring.scale = Vector3.ONE * radius() * PROGRESS_RING
	_state_ring.set_instance_shader_parameter(&"ink", rim_ink(side))
	_state_ring.set_instance_shader_parameter(&"dashes", RING_DASHES if side == 0 else 0.0)
	if _progress.visible:
		_progress.set_instance_shader_parameter(&"progress", progress)
		_progress.scale = Vector3.ONE * radius() * PROGRESS_RING
	# A UNIVERSE cluster's galaxies take the same tint (universe_node, GalaxyCluster).
	for swarm in _swarms:
		swarm.set_instance_shader_parameter(&"owner", side)
		swarm.set_instance_shader_parameter(&"progress", progress)


## The rim's ink for `side` (Survey.GREY / OURS / UNAFFILIATED).
static func rim_ink(side: int) -> Color:
	return OURS_RIM if side == 1 else RIVAL_RIM if side == 2 else GREY_RIM


## The rim style shown now: the ink, or transparent while the conversion gauge stands in for it.
func rim_shown() -> Color:
	return _state_ring.get_instance_shader_parameter(&"ink") if _state_ring.visible else Color.TRANSPARENT


func rim_dashed() -> bool:
	return _state_ring.visible and float(_state_ring.get_instance_shader_parameter(&"dashes")) > 0.0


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


## A works council forming on the body (Survey.walk_from): its unrest meter (`unrest` 0..1, Survey.unrest)
## as a rust gauge just outside the ring, and the complaint slip on the body with the click hint tapping it
## (a pointing hand tapping 4 times a second, its ripples overlapping, Hint "tap": click it, fast); 0 hides them all.
func warn(unrest: float) -> void:
	if _warn.visible != (unrest > 0.0):  # Every frame from Universe.sync: only a change starts or stops the hint.
		_tap.visible = unrest > 0.0
		_tap_ring.visible = _tap.visible
		_tap_ring_2.visible = _tap.visible
		_tap_marks.visible = _tap.visible
		if _tap.visible:
			_hint.play(&"tap")
		else:
			_hint.stop()
	_warn.visible = unrest > 0.0
	_unrest.visible = _warn.visible
	if _warn.visible:
		_warn.set_instance_shader_parameter(&"progress", unrest)
		_warn.scale = Vector3.ONE * radius() * PROGRESS_RING * WARN_RING


func is_warned() -> bool:
	return _warn.visible


func hint_shown() -> bool:
	return _tap.visible and _hint.is_playing()


## A click that calmed the council (SurveyInput.calm): a ripple bursts off the body (Calmed "burst").
func calmed() -> void:
	_calmed.stop()
	_calmed.play(&"burst")
	_calmed.seek(0.0, true)  # Shown this frame, under the click.


func burst_shown() -> bool:
	return _burst.visible


@onready var _tap: Sprite3D = $Body/Tap
@onready var _tap_ring: Sprite3D = $Body/TapRing
@onready var _tap_ring_2: Sprite3D = $Body/TapRing2
@onready var _tap_marks: Sprite3D = $Body/TapMarks
@onready var _burst: Sprite3D = $Body/Burst
@onready var _hint: AnimationPlayer = $Hint
@onready var _calmed: AnimationPlayer = $Calmed


## The unrest gauge sits this far outside the conversion ring.
const WARN_RING := 1.22


@onready var _alert: Sprite3D = $Body/Alert
@onready var _full: Sprite3D = $Body/Full
@onready var _routed: Sprite3D = $Body/Routed
@onready var _pop: Sprite3D = $Body/Pop
@onready var _stamp: Label3D = $Body/Stamp
@onready var _threat: Label3D = $Body/Threat


## The full tick on the ring's top-right (a body of ours at its hiring cap, `full`), with the OVERFLOW icon
## beside it while its spare interns go out along a route (`routed`).
func show_full(full: bool, routed := false) -> void:
	_full.visible = full and routed  # Full with no route: the count row's stopped icon and FULL say it (one sign, not two).
	_routed.visible = full and routed


func full_shown() -> bool:
	return _full.visible


func routed_shown() -> bool:
	return _routed.visible


## A walkout pops the picket sign off the body (`alpha` 0..1 as it fades, growing as it goes; 0 hides it).
func show_pop(alpha: float) -> void:
	_pop.visible = alpha > 0.0
	if _pop.visible:
		_pop.transparency = 1.0 - clampf(alpha, 0.0, 1.0)
		_pop.offset.y = (1.0 - alpha) * 60.0


func pop_shown() -> bool:
	return _pop.visible


## The picket sign on the body itself: rivals hold it (Universe); `threat` pinned just right of its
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
	if camera == null or camera.is_position_behind(centre()):
		return
	if _threat.visible:
		_set_offset_x(_threat, ring_units(camera, _threat) + PIN_GAP)
	if _full.visible:  # The tick sits on the ring at half past four (the count row is above), the OVERFLOW icon right of it.
		var r := ring_units(camera, _count) * 0.7071
		var unit := _count.pixel_size / _full.pixel_size
		_full.offset = Vector2(r, -r) * unit
		_routed.offset = Vector2(r + ICON_UNITS, -r) * (_count.pixel_size / _routed.pixel_size)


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


## The rival count's box right of the ring on `camera`'s screen (px); empty while it is hidden.
func threat_rect(camera: Camera3D) -> Rect2:
	if not _threat.visible or camera.is_position_behind(_threat.global_position):
		return Rect2()
	return Universe.label_rect(camera, _threat)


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
