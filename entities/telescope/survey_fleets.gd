class_name SurveyFleets
extends MultiMeshInstance3D
## THE SURVEY: the drone fleets in flight on the telescope board, one chunky speck each, drawn from one
## MultiMesh (Universe's `Fleets`). Fed every frame with `show_fleets`: each fleet is a Dictionary
## {from: Vector2, to: Vector2, t: float 0..1, count: int}, the ends in the board plane (Universe-local
## x, z, scene units). A speck rides a low arc from `from` to `to`, nose first, bigger for a bigger fleet.

## Height of the speck over the board, and the extra height at the top of its arc.
const LIFT := 0.6
const ARC := 2.0
## Speck scale for one drone, and how much it grows per tenfold drones (capped at MAX_GROW).
const GROW := 0.5
const MAX_GROW := 3.0


func show_fleets(fleets: Array) -> void:
	var at := transforms(fleets)
	if at.size() > multimesh.instance_count:
		multimesh.instance_count = at.size()
	multimesh.visible_instance_count = at.size()
	for i in at.size():
		multimesh.set_instance_transform(i, at[i])


## Where each fleet's speck sits (Universe-local), in the order given.
static func transforms(fleets: Array) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for fleet: Dictionary in fleets:
		var from: Vector2 = fleet["from"]
		var to: Vector2 = fleet["to"]
		var t := clampf(float(fleet["t"]), 0.0, 1.0)
		var flat := from.lerp(to, t)
		var spot := Vector3(flat.x, LIFT + ARC * sin(PI * t), flat.y)
		var grow := minf(1.0 + GROW * log(maxf(float(fleet["count"]), 1.0)) / log(10.0), MAX_GROW)
		var heading := Vector3(to.x - from.x, 0.0, to.y - from.y)
		var nose := Basis.looking_at(heading) if heading.length_squared() > 0.0 else Basis.IDENTITY
		out.append(Transform3D(nose.scaled(Vector3.ONE * grow), spot))
	return out
