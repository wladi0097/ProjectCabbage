class_name LaunchSite
extends Node3D
## What the telescope shows before the launch (TelescopeView): a fenced grass headland on a cold coast,
## the sea behind it, seen from a little height. The rocket stands on `RocketSite` (RocketSite, the
## rocket stage, is instanced under it) and its `launched` is passed on as this scene's own.
## Motion: grass sways (telescope_grass shader), the sea rolls (telescope_ocean), the overcast drifts
## (telescope_sky), gulls wheel off the cliff, the windsock turns in the wind. The grass clumps are
## scattered here, kept off the pad.

signal launched

const TUFTS := 5000
## The grass field on the plateau (x, z, width, depth in m) and the bare patch kept round the pad.
const FIELD := Rect2(-28.0, -12.5, 56.0, 32.0)
const PAD_CLEAR := 3.2
const SEED := 4417
## Gulls wheel round their Wheel node at this rate (rad/s on a 9 m circle, wider circles slower).
const GULL_TURN := 0.32
## The lettering area inside the sign's black border (m, local to SignText): every language must fit.
const SIGN_TEXT := Vector2(2.1, 0.66)

@onready var camera: Camera3D = $Camera
@onready var _grass: MultiMeshInstance3D = $Grass
@onready var _gulls: Node3D = $Gulls
@onready var _sock: Node3D = $Windsock/Sock
@onready var _fabric: GeometryInstance3D = $Windsock/Sock/Fabric
@onready var _pad: Marker3D = $RocketSite


func _ready() -> void:
	for child in _pad.get_children():
		if child.has_signal(&"launched"):
			child.connect(&"launched", launched.emit)
	var spots := tuft_spots(TUFTS, _pad.position, SEED)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var mm := _grass.multimesh
	mm.instance_count = spots.size()
	for i in spots.size():
		var turn := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.45, 1.0))
		mm.set_instance_transform(i, Transform3D(turn, spots[i]))


func _process(delta: float) -> void:
	for wheel: Node3D in _gulls.get_children():
		wheel.rotate_y(GULL_TURN * delta * 9.0 / wheel.get_child(0).position.x)
	var t := Time.get_ticks_msec() / 1000.0
	_sock.rotation = sock_pose(t)
	_fabric.set_instance_shader_parameter(&"wind", wind_at(t))


## Wind strength 0.1..1 at time t: slow gusts over a steady breeze.
static func wind_at(t: float) -> float:
	return clampf(0.6 + 0.28 * sin(t * 0.21) + 0.14 * sin(t * 0.53 + 1.3), 0.1, 1.0)


## The windsock's rotation at time t: it swings round the pole, rolls a little, and droops when the
## wind drops (it points along +x, so a negative z turn hangs it down).
static func sock_pose(t: float) -> Vector3:
	var wind := wind_at(t)
	var swing := sin(t * 0.37) * 0.45 + sin(t * 1.3) * 0.1 * wind
	var droop := -(1.0 - wind) * 1.0 + sin(t * 6.0) * 0.05 * wind
	return Vector3(sin(t * 4.1) * 0.08 * wind, swing, droop)


## Size (m) the label's text takes in the current language, unwrapped, at its pixel size.
static func sign_text_size(label: Label3D) -> Vector2:
	var font := label.font if label.font else ThemeDB.fallback_font
	var lines := label.tr(label.text).split("\n")
	var width := 0.0
	for line in lines:
		width = maxf(width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x)
	var height := font.get_height(label.font_size) * lines.size() + label.line_spacing * (lines.size() - 1)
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
