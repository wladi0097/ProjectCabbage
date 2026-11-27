class_name HeadOffice
extends Node3D
## THE HEAD OFFICE: the cabbage battle station in the telescope view. A savoy head on its side, five
## wrapper leaves hinged at the stalk, the stalk barrel pointing along -Z at yaw 0. Look only: the
## Survey wires the station state in (stage, leaves, heading, beam, charge).

const STAGE_SCAFFOLD := 0
const STAGE_HEART := 1
const STAGE_LEAVES := 2
## Built: the scaffold still stands round it (GALAXY, before the UNIVERSE turn).
const STAGE_COMPLETE := 3
## The scaffold has fallen away (UNIVERSE).
const STAGE_COMMISSIONED := 4
## Fully open leaves (commissioning, charging).
const OPEN_ANGLE := deg_to_rad(22.0)
## OPEN DOOR POLICY: the leaves rest a crack open, about 7 degrees.
const DOOR_AMOUNT := 7.0 / 22.0
const OPEN_SECONDS := 3.0
## Leaf1..Leaf5 hinge axes in skeleton space (printed by head_office_geo.py); a positive turn
## peels the leaf outward. The bone rests are identity at the hinge, on the stalk.
const HINGES: Array[Vector3] = [
	Vector3(-0.8192, 0.5736, 0.0),
	Vector3(0.2924, 0.9563, 0.0),
	Vector3(0.9998, 0.0175, 0.0),
	Vector3(0.3256, -0.9455, 0.0),
	Vector3(-0.7986, -0.6018, 0.0),
]

@export_range(0, 4) var stage := STAGE_COMMISSIONED
@export_range(0.0, 1.0) var open_amount := 0.0

@onready var station: Node3D = $Model/Station
@onready var skeleton: Skeleton3D = $Model/Station/Armature/Skeleton3D
@onready var scaffold: Node3D = $Model/Scaffold
@onready var heart: Node3D = $Model/Station/Heart
@onready var leaves: Node3D = $Model/Station/Armature
@onready var stalk: Node3D = $Model/Station/Stalk
@onready var beam: MeshInstance3D = $Model/Station/Muzzle/Beam
@onready var charge: CPUParticles3D = $Model/Station/Muzzle/Charge

## The lit atlas (windows, vein girders, lens) the model's surfaces share; while charging this station's
## own copy glows CHARGE_GLOW of it, so the facing station never blooms into a white sun.
const LIGHTS := preload("res://assets/materials/telescope/head_office_lights.tres")
const CHARGE_GLOW := 0.6

var _bones: Array[int] = []
## This station's copy of LIGHTS (set_charging dims it).
var lights: StandardMaterial3D


func _ready() -> void:
	for i in HINGES.size():
		_bones.append(skeleton.find_bone("Leaf%d" % (i + 1)))
	lights = LIGHTS.duplicate()
	for mesh: MeshInstance3D in station.find_children("*", "MeshInstance3D", true, false):
		for s in mesh.mesh.get_surface_count():
			if mesh.get_active_material(s) == LIGHTS:
				mesh.set_surface_override_material(s, lights)
	show_stage(stage)
	set_open(open_amount)


## Which layers a build stage shows: [scaffold, heart, leaves, stalk].
static func stage_layers(n: int) -> Array[bool]:
	return [n <= STAGE_COMPLETE, n >= STAGE_HEART, n >= STAGE_LEAVES, n >= STAGE_COMPLETE]


static func leaf_angle(amount: float) -> float:
	return clampf(amount, 0.0, 1.0) * OPEN_ANGLE


func show_stage(n: int) -> void:
	stage = n
	var shown := stage_layers(n)
	scaffold.visible = shown[0]
	heart.visible = shown[1]
	leaves.visible = shown[2]
	stalk.visible = shown[3]


## 0 closed, 1 fully open, DOOR_AMOUNT a crack open.
func set_open(amount: float) -> void:
	open_amount = clampf(amount, 0.0, 1.0)
	var angle := leaf_angle(open_amount)
	for i in _bones.size():
		skeleton.set_bone_pose_rotation(_bones[i], Quaternion(HINGES[i].normalized(), angle))


## Eases the leaves to `to` (commissioning: 0 -> 1 over 3 s).
func open_leaves(to := 1.0, seconds := OPEN_SECONDS) -> Tween:
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(set_open, open_amount, to, seconds)
	return tween


## Charging: the station's lights (vein girders, windows, lens) glow CHARGE_GLOW of their rest.
func set_charging(on: bool) -> void:
	lights.emission_energy_multiplier = LIGHTS.emission_energy_multiplier * (CHARGE_GLOW if on else 1.0)


## Heading: 0 points the barrel along -Z. Turns only the station, never the scaffold.
func set_yaw(radians: float) -> void:
	station.rotation.y = radians


## Tips the barrel up by `radians` (FINAL DIRECTIVE: it looks down the camera's line).
func set_pitch(radians: float) -> void:
	station.rotation.x = radians


## Stretches the beam from the lens out as far as global point `at` (it still runs along the barrel:
## the station is turned to its target first).
func beam_to(at: Vector3) -> void:
	var muzzle := beam.get_parent() as Node3D
	var length := muzzle.global_position.distance_to(at) / muzzle.global_basis.get_scale().z
	beam.scale = Vector3(1.0, length, 1.0)
	beam.position.z = -length / 2.0
