class_name LaunchSite
extends Node3D
## What the telescope shows before the launch (TelescopeView): a fenced grass headland on a cold coast,
## the sea behind it, seen from a little height. The rocket stands on `RocketSite` (RocketSite, the
## rocket stage, is instanced under it) and its `launched` is passed on as this scene's own. The
## stage is a placeholder in the scene (`RocketSite/Rocket`), loaded in _ready: the demo leaves it
## out (Demo.FULL_ONLY), so its meshes and textures never reach the demo's .pck.
## Motion: grass sways (telescope_grass shader), the sea rolls (telescope_ocean), the overcast drifts
## (telescope_sky), the windsock turns in the wind. The turf rolls in low swells (ground_height, shared
## with the telescope_ground shader), flat under the pad and the props. The grass clumps are scattered
## here on it, kept off the pad.

signal launched
## The rocket stage's TO DESK sign was clicked.
signal to_desk

const Demo := preload("res://globalScripts/demo.gd")
const TUFTS := 5000
## The grass field on the plateau (x, z, width, depth in m) and the bare patch kept round the pad.
const FIELD := Rect2(-28.0, -12.5, 56.0, 32.0)
const PAD_CLEAR := 3.2
const SEED := 4417
## The turf's swell (m, peak) and the spots kept flat for what stands on it (x, z, radius in m): the
## rocket stage, blockhouse, cable trough, floodlight tower, sign and windsock. Behind TURF_FLAT_Z the
## turf flattens out to meet the fence and the plateau lip.
const SWELL := 0.32
const FLATS: PackedVector3Array = [
	Vector3(0.8, 0.5, 6.2), Vector3(-10.0, -3.0, 3.6), Vector3(-6.5, -1.8, 1.8),
	Vector3(8.5, -5.0, 2.2), Vector3(-4.75, 7.5, 2.0), Vector3(-6.6, -8.6, 1.2),
]
const TURF_FLAT_Z := -7.5
## The windsock's arm (to the hoop, m) and hoop radius, as built in tools/launch_props_geo.py.
const SOCK_HOOP := Vector2(0.6, 0.42)
## The lettering area inside the sign's black border (m, local to SignText): every language must fit.
const SIGN_TEXT := Vector2(2.1, 0.66)

@onready var camera: Camera3D = $Camera
@onready var _grass: MultiMeshInstance3D = $Grass
@onready var _sock: Node3D = $Windsock/Sock
@onready var _fabric: GeometryInstance3D = $Windsock/Sock/Fabric
@onready var _pad: Marker3D = $RocketSite
@onready var _ground: MeshInstance3D = $Ground


func _ready() -> void:
	var stage := _pad.get_node(^"Rocket") as InstancePlaceholder
	if stage != null and not Demo.active():
		stage.create_instance(true)
		stage.free()  # Only queued by create_instance: gone now, not left orphaned until the next frame.
	for child in _pad.get_children():
		if child.has_signal(&"launched"):
			child.connect(&"launched", launched.emit)
		if child.has_signal(&"to_desk"):
			child.connect(&"to_desk", to_desk.emit)
	(_ground.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter(&"flats", FLATS)
	var spots := tuft_spots(TUFTS, _pad.position, SEED)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var mm := _grass.multimesh
	mm.instance_count = spots.size()
	for i in spots.size():
		var turn := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.45, 1.0))
		var spot := spots[i]
		spot.y = ground_height(spot.x, spot.z)
		mm.set_instance_transform(i, Transform3D(turn, spot))


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	_sock.rotation = sock_pose(t)
	_fabric.set_instance_shader_parameter(&"wind", wind_at(t))


## Wind strength 0.1..1 at time t: slow gusts over a steady breeze.
static func wind_at(t: float) -> float:
	return clampf(0.6 + 0.28 * sin(t * 0.21) + 0.14 * sin(t * 0.53 + 1.3), 0.1, 1.0)


## The windsock's rotation at time t: it swings round the pole, rolls a little, and droops when the
## wind drops (it points along +x, so a negative z turn hangs it down). The droop stops short of
## swinging the hoop's lower rim back into the mast (about 0.8 rad on the 0.6 m arm).
static func sock_pose(t: float) -> Vector3:
	var wind := wind_at(t)
	var swing := sin(t * 0.37) * 0.45 + sin(t * 1.3) * 0.1 * wind
	var droop := -(1.0 - wind) * 0.75 + sin(t * 6.0) * 0.04 * wind
	return Vector3(sin(t * 4.1) * 0.08 * wind, swing, droop)


## Height (m) of the turf at (x, z): low swells from four crossing waves, flattened at FLATS and
## behind TURF_FLAT_Z. telescope_ground.gdshader builds the same surface, so keep the two in step.
static func ground_height(x: float, z: float) -> float:
	var h := sin(0.19 * x + 0.11 * z) * 0.5 + sin(-0.13 * x + 0.27 * z + 1.7) * 0.3 \
			+ sin(0.47 * x + 0.31 * z + 0.6) * 0.14 + sin(-0.83 * x + 0.71 * z + 2.1) * 0.06
	var keep := smoothstep(TURF_FLAT_Z - 3.0, TURF_FLAT_Z, z)
	for flat in FLATS:
		keep *= smoothstep(flat.z, flat.z + 2.5, Vector2(x - flat.x, z - flat.y).length())
	return h * SWELL * keep


## Size (m) the label's text takes in the current language, unwrapped, at its pixel size and the size it
## fits itself to (FitLabel3D: a long translation shrinks to SIGN_TEXT's width).
static func sign_text_size(label: FitLabel3D) -> Vector2:
	var font := label.font if label.font else ThemeDB.fallback_font
	var shown := label.tr(label.text)
	var lines := shown.split("\n")
	var px := label.size_for(shown)
	var width := 0.0
	for line in lines:
		width = maxf(width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var height := font.get_height(px) * lines.size() + label.line_spacing * (lines.size() - 1)
	return Vector2(width, height) * label.pixel_size


## `count` grass spots on the field, none within PAD_CLEAR of the pad.
static func tuft_spots(count: int, pad: Vector3, seed_value: int) -> PackedVector3Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var spots := PackedVector3Array()
	while spots.size() < count:
		var spot := Vector3(rng.randf_range(FIELD.position.x, FIELD.end.x), 0.0,
				rng.randf_range(FIELD.position.y, FIELD.end.y))
		# clumps gather in drifts with thinner turf between them
		var drift := 0.5 + 0.5 * sin(spot.x * 0.23 + cos(spot.z * 0.31) * 2.0)
		if rng.randf() > 0.3 + 0.7 * drift:
			continue
		if spot.z > 12.0 and rng.randf() < 0.4:  # thinner right under the eyepiece
			continue
		if Vector2(spot.x - pad.x, spot.z - pad.z).length() >= PAD_CLEAR:
			spots.append(spot)
	return spots
