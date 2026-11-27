class_name SurveyFleets
extends MultiMeshInstance3D
## THE SURVEY: the drone fleets in flight on the telescope board, one chunky speck each, drawn from one
## MultiMesh (Universe's `Fleets`). Fed every frame with `show_fleets`: one Speck per fleet, the ends in
## the board plane (Universe-local x, z, scene units). A speck rides a low arc from `from` to `to`,
## nose first, bigger for a bigger fleet.

## Height of the speck over the board, and the extra height at the top of its arc.
const LIFT := 0.6
const ARC := 2.0
## Speck scale for one drone, and how much it grows per tenfold drones (capped at MAX_GROW).
const GROW := 0.5
const MAX_GROW := 3.0


## One fleet as drawn: from and to on the board plane, how far along (0..1), how many drones.
class Speck:
	var from: Vector2
	var to: Vector2
	var t: float
	var count: float

	func _init(from_at: Vector2, to_at: Vector2, along: float, drones: float) -> void:
		from = from_at
		to = to_at
		t = clampf(along, 0.0, 1.0)
		count = drones


func show_fleets(fleets: Array[Speck]) -> void:
	var at := transforms(fleets)
	if at.size() > multimesh.instance_count:
		multimesh.instance_count = at.size()
	multimesh.visible_instance_count = at.size()
	for i in at.size():
		multimesh.set_instance_transform(i, at[i])


## Where a speck flying from `from` to `to` is at `t` (0..1) on its arc (Universe-local).
static func spot(from: Vector2, to: Vector2, t: float) -> Vector3:
	var flat := from.lerp(to, t)
	return Vector3(flat.x, LIFT + ARC * sin(PI * t), flat.y)


## Where each fleet's speck sits (Universe-local), in the order given.
static func transforms(fleets: Array[Speck]) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for fleet in fleets:
		var grow := minf(1.0 + GROW * log(maxf(fleet.count, 1.0)) / log(10.0), MAX_GROW)
		var heading := Vector3(fleet.to.x - fleet.from.x, 0.0, fleet.to.y - fleet.from.y)
		var nose := Basis.looking_at(heading) if heading.length_squared() > 0.0 else Basis.IDENTITY
		out.append(Transform3D(nose.scaled(Vector3.ONE * grow), spot(fleet.from, fleet.to, fleet.t)))
	return out
