class_name SurveyFleets
extends MultiMeshInstance3D
## THE SURVEY: drones on the telescope board as small specks, one MultiMesh per faction (research/
## chapter4-survey.md §9): Universe's `Fleets` (ours in flight, dull steel with a green core) and
## `Pickets` (UNAFFILIATED walkers on the bodies they picket, cold grey-sage). Fed every frame with `show_fleets`:
## one Speck per cluster, its ends in the board plane (Universe-local x, z, scene units). A cluster
## rides a low arc from `from` to `to` and draws one speck per Survey.SPECK[tier] drones (at least
## one), scattered round its centre, at most MAX_SPECKS in all.

## Height of the speck over the board, and the extra height at the top of its arc.
const LIFT := 0.6
const ARC := 2.0
## At most this many specks per faction (the rest of a big fleet is understood).
const MAX_SPECKS := 200
## A cluster's scatter: speck k sits SPREAD · sqrt(k) from its centre on a golden-angle spiral.
const SPREAD := 0.2
const GOLDEN := 2.39996


## One cluster as drawn: from and to on the board plane, how far along (0..1), how many drones.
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


## Draws `fleets` on board `tier` (one speck per Survey.SPECK[tier] drones).
func show_fleets(fleets: Array[Speck], tier := 0) -> void:
	var at := transforms(fleets, Survey.SPECK[tier])
	if at.size() > multimesh.instance_count:
		multimesh.instance_count = at.size()
	multimesh.visible_instance_count = at.size()
	for i in at.size():
		multimesh.set_instance_transform(i, at[i])


## Where a speck flying from `from` to `to` is at `t` (0..1) on its arc (Universe-local).
static func spot(from: Vector2, to: Vector2, t: float) -> Vector3:
	var flat := from.lerp(to, t)
	return Vector3(flat.x, LIFT + ARC * sin(PI * t), flat.y)


## How many specks `count` drones make at `per` drones a speck: at least one, at most MAX_SPECKS (a
## UNIVERSE fleet's count would overflow an int).
static func specks(count: float, per: int) -> int:
	return maxi(1, floori(minf(count / per, MAX_SPECKS)))


## Speck k of a cluster, off its centre: the golden-angle spiral, a little up and down.
static func scatter(k: int) -> Vector3:
	var r := SPREAD * sqrt(k)
	var a := GOLDEN * k
	return Vector3(cos(a) * r, sin(a * 3.7) * r * 0.25, sin(a) * r)


## Every speck (Universe-local), cluster by cluster in the order given, at most MAX_SPECKS.
static func transforms(fleets: Array[Speck], per := 1) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for fleet in fleets:
		var centre := spot(fleet.from, fleet.to, fleet.t)
		for k in mini(specks(fleet.count, per), MAX_SPECKS - out.size()):
			out.append(Transform3D(Basis.IDENTITY, centre + scatter(k)))
		if out.size() >= MAX_SPECKS:
			break
	return out
