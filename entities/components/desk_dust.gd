class_name DeskDust
extends Node3D
## The desk's one dust puff for heavy landings (the bin dropping in, the chute lever and flap, the
## mini tube's trims, the coin dock) and its breath for the mini intake. One in the world
## ("desk_dust" group): a few flat Ring cues reused round-robin and one Breath cue (ParticleCue,
## shared material), so no node is ever made per landing.

## The ring floats this far (m) over the surface it lands on.
const LIFT := 0.012

var _rings: Array[ParticleCue] = []
var _next := 0

@onready var _breath: ParticleCue = $Breath


func _ready() -> void:
	add_to_group(&"desk_dust")
	for child in get_children():
		if child is ParticleCue and child.name.begins_with("Ring"):
			_rings.append(child)


## A flat ring of office dust hugging the desk at `at`, `size` times the base spread. Any node in
## the tree may call it; nothing happens when there is no dust in the world (tests, other scenes).
static func puff(from: Node, at: Vector3, size := 1.0) -> void:
	var dust := _find(from)
	if dust != null:
		dust.ring(at, size)


## A small upward breath of dust out of a mouth at `at` (the mini intake swallowing).
static func breath(from: Node, at: Vector3) -> void:
	var dust := _find(from)
	if dust != null:
		dust._breath.cue(at)


static func _find(from: Node) -> DeskDust:
	if from == null or not from.is_inside_tree():
		return null
	return from.get_tree().get_first_node_in_group(&"desk_dust") as DeskDust


## Fires the next ring cue at `at` (lifted LIFT off the surface, so it never fights it), scaled to
## `size` (spread and speed grow with it).
func ring(at: Vector3, size := 1.0) -> ParticleCue:
	var cue := _rings[_next]
	_next = (_next + 1) % _rings.size()
	cue.scale = Vector3.ONE * size
	cue.cue(at + Vector3.UP * LIFT)
	return cue
