class_name GrabPuff
extends Node3D
## The puff where the hand takes a cabbage: a few torn leaf flecks and a breath of soil dust. A catch
## in mid-air (kick = CATCH_KICK) throws them faster and further than a plain pick-up. One in the
## world ("grab_puff" group): a small pool of one-shot slots (Slot*: Flecks + Dust, shared mesh and
## material) reused round-robin, so no node is made per grab however many cabbages there are.

## A catch throws the flecks and dust this many times faster than a plain pick-up.
const CATCH_KICK := 1.3

var _slots: Array[Node3D] = []
var _next := 0
## Each emitter's scene speeds (min, max), scaled per puff.
var _speeds := {}


func _ready() -> void:
	add_to_group(&"grab_puff")
	for slot: Node3D in get_children():
		_slots.append(slot)
		for emitter: CPUParticles3D in slot.get_children():
			_speeds[emitter] = Vector2(emitter.initial_velocity_min, emitter.initial_velocity_max)


## Puffs at `at` (world). The oldest slot is reused; the hand grabs one cabbage at a time, so the
## pool never runs short in play.
func fire(at: Vector3, caught: bool) -> void:
	var slot := _slots[_next]
	_next = (_next + 1) % _slots.size()
	slot.global_position = at
	var kick := CATCH_KICK if caught else 1.0
	for emitter: CPUParticles3D in slot.get_children():
		var speed: Vector2 = _speeds[emitter] * kick
		emitter.initial_velocity_min = speed.x
		emitter.initial_velocity_max = speed.y
		emitter.restart()
