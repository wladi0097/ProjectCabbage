class_name Planet
extends Node3D
## A body in the telescope's universe (Universe): this node is its orbit, turning about its parent;
## `Body` sits `distance` out along it, the globe (`size` in radius) spinning on itself.
## Hovered (Universe), the `rim` overlay rings it; `title` is its tooltip. Moons are Planets under a
## planet's Body. The faint ring drawn on the orbit is part of the scene.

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
@onready var _ring: Node3D = $Ring


func _ready() -> void:
	_body.position.x = distance
	_globe.scale = Vector3.ONE * size
	_ring.scale = Vector3(distance, 1.0, distance)
	_ring.visible = distance > 0.0
	_mesh.material_override = material


func _process(delta: float) -> void:
	if not driven:
		rotate_y(orbit_speed * delta)
	_globe.rotate_y(spin * delta)


func centre() -> Vector3:
	return _globe.global_position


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
## True once the Survey sets the angle: the orbit stops turning itself (the globe still spins).
var driven := false

@onready var _state: MeshInstance3D = $Body/Globe/State


## The local orbit angle about the parent (Survey.angle).
func set_angle(radians: float) -> void:
	rotation.y = radians
	driven = true


## The survey's tint over the globe: `side` is Survey.GREY 0 / OURS 1 / UNAFFILIATED 2, `progress` 0..1
## the conversion sweep. Lives on the `State` shell only, never on `material` or the globe's overrides.
func show_state(side: int, progress: float) -> void:
	_state.set_instance_shader_parameter(&"owner", side)
	_state.set_instance_shader_parameter(&"progress", progress)
	_state.visible = side != 0 or progress > 0.0