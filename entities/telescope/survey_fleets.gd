class_name SurveyFleets
extends MultiMeshInstance3D
## THE SURVEY: drones on the telescope board as tiny ships, one MultiMesh per faction (research/
## chapter4-survey.md §9): Universe's `Fleets` (ours in flight, cold steel with a green core) and
## `Pickets` (UNAFFILIATED walkers circling the bodies they picket, rust). Fed every frame with
## `show_fleets`: one Speck per fleet, its route in the board plane (Universe-local x, z, scene units).
## A fleet flies as a stream: one ship per Survey.SPECK[tier] drones (at least one), leaving one after
## another GAP_PX apart along the route in three braided lanes, each pointing along its heading, like
## a loading bar; the last lands as the sim lands the fleet. At most MAX_SPECKS ships per faction,
## shared out so every fleet in flight shows, and a stream only as many as fit GAP_PX apart in STREAM
## of its route on screen (a short hop seen from far out flies a few, never a solid band).

## Height of a ship over the board, and the extra height at the top of a hop's arc.
const LIFT := 0.6
const ARC := 2.0
## OVERFLOW's freighters (Universe's `Cargo`, a fleet not sent by hand) fly straight and low: no arc, at
## CARGO_LIFT over the board, so they never read as a drag's interns; their mesh (universe.tscn's `Cargo`)
## is about half a hand-sent ship's size and their ink dimmed, so the hand-sent fleets stay the eye-catcher.
const CARGO_LIFT := 0.25
## At most this many ships per faction (the rest of a big fleet is understood).
const MAX_SPECKS := 200
## A ship's length and the gap between two in a stream, in screen pixels (`px`: scene units a pixel),
## and how far apart its lanes run (in ship lengths). A stream never stretches over more than STREAM of
## its route.
const SHIP_PX := 14.0
const GAP_PX := 11.0
const LANE := 0.45
const STREAM := 0.35
## Pickets circle their body at this many body radii, this fast (rad/s).
const PICKET_RING := 1.7
const PICKET_SPIN := 0.35
## `px` when nobody says: a ship about 0.33 units long (the SYSTEM home view's size).
const PX := 0.03


## One fleet as drawn: its route (`points`, source to target), how far along it is (0..1, the sim's),
## how many drones. `from`, `to` and `t` are the hop it is on now (the sim's position: Drone 1's tag
## and trail, a redirect's grab). A picket (`ring` > 0) circles `from` at that radius instead.
class Speck:
	var from: Vector2
	var to: Vector2
	var t: float
	var count: float
	var points: PackedVector2Array
	var along: float
	var ring := 0.0
	var spin := 0.0
	## The hop's arc height and the height it flies at (ARC, LIFT; cargo: 0, CARGO_LIFT).
	var arc := ARC
	var lift := LIFT
	## Ships placed one by one (a fight's, Universe._show_fights): drawn as they are, count ignored.
	var placed: Array[Transform3D] = []

	func _init(from_at: Vector2, to_at: Vector2, at: float, drones: float, route := PackedVector2Array(), whole := -1.0) -> void:
		from = from_at
		to = to_at
		t = clampf(at, 0.0, 1.0)
		count = drones
		points = route if route.size() >= 2 else PackedVector2Array([from_at, to_at])
		along = clampf(whole, 0.0, 1.0) if whole >= 0.0 else t


## Draws `fleets` on board `tier` (one ship per Survey.SPECK[tier] drones), `px` scene units a pixel.
## The MultiMesh holds MAX_SPECKS from the scene: only how many show changes.
func show_fleets(fleets: Array[Speck], tier := 0, px := PX) -> void:
	var at := transforms(fleets, Survey.SPECK[tier], px)
	multimesh.visible_instance_count = at.size()
	for i in at.size():
		multimesh.set_instance_transform(i, at[i])


## Where a ship flying a hop from `from` to `to` is at `t` (0..1) on its arc (Universe-local).
static func spot(from: Vector2, to: Vector2, t: float, arc := ARC, lift := LIFT) -> Vector3:
	var flat := from.lerp(to, t)
	return Vector3(flat.x, lift + arc * sin(PI * t), flat.y)


## Which way a ship on that arc points at `t` (the arc's tangent).
static func heading(from: Vector2, to: Vector2, t: float, arc := ARC) -> Vector3:
	var flat := to - from
	return Vector3(flat.x, arc * PI * cos(PI * t), flat.y)


## How many ships `count` drones make at `per` drones a ship: at least one, at most MAX_SPECKS (a
## UNIVERSE fleet's count would overflow an int).
static func specks(count: float, per: int) -> int:
	return maxi(1, floori(minf(count / per, MAX_SPECKS)))


## How many ships each fleet gets: its own count, scaled down together when they pass MAX_SPECKS so
## every fleet keeps at least one (past MAX_SPECKS fleets, the later ones none).
static func shares(fleets: Array[Speck], per: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var total := 0
	for fleet in fleets:
		out.append(fleet.placed.size() if not fleet.placed.is_empty() else specks(fleet.count, per))
		total += out[-1]
	if total <= MAX_SPECKS:
		return out
	var left := MAX_SPECKS
	for i in out.size():
		out[i] = mini(left, maxi(1, floori(out[i] * float(MAX_SPECKS) / total)))
		left -= out[i]
	return out


## Every ship (Universe-local), fleet by fleet, at most MAX_SPECKS, `px` scene units a pixel.
static func transforms(fleets: Array[Speck], per := 1, px := PX) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var counts := shares(fleets, per)
	for f in fleets.size():
		if not fleets[f].placed.is_empty():
			out.append_array(fleets[f].placed.slice(0, counts[f]))
		elif fleets[f].ring > 0.0:
			_circle(fleets[f], counts[f], px, out)
		else:
			_stream(fleets[f], counts[f], px, out)
	return out


## A ship at `at` pointing along `ahead`, SHIP_PX long (the mesh is one unit long, nose to -Z).
static func ship(at: Vector3, ahead: Vector3, px: float) -> Transform3D:
	var look := Basis.looking_at(ahead) if ahead.cross(Vector3.UP).length_squared() > 1e-8 else Basis.IDENTITY
	return Transform3D(look.scaled_local(Vector3.ONE * SHIP_PX * px), at)


## Fleet `fleet`'s `n` ships along its route: the lead at along · (1 + s), the rest s / (n - 1) apart
## behind it (s: the stream's share of the route), lanes 0, +1, -1 in turn. Ships not yet off the
## source or already in are not drawn.
static func _stream(fleet: Speck, n: int, px: float, out: Array[Transform3D]) -> void:
	var lengths := PackedFloat64Array([0.0])
	for k in range(1, fleet.points.size()):
		lengths.append(lengths[-1] + fleet.points[k - 1].distance_to(fleet.points[k]))
	var length: float = lengths[-1]
	# Never closer than GAP_PX: crammed into a short route on screen, 200 ships drew one flat grey band.
	if length > 0.0:
		n = mini(n, floori(STREAM * length / (GAP_PX * px)) + 1)
	var s := minf(STREAM, (n - 1) * GAP_PX * px / length) if length > 0.0 and n > 1 else 0.0
	for k in n:
		var u := fleet.along * (1.0 + s) - (s * k / (n - 1) if n > 1 else 0.0)
		if u < -1e-6 or u > 1.0 + 1e-6:
			continue
		u = clampf(u, 0.0, 1.0)
		var hop := 0
		while hop < fleet.points.size() - 2 and lengths[hop + 1] < u * length:
			hop += 1
		var a := fleet.points[hop]
		var b := fleet.points[hop + 1]
		var span: float = lengths[hop + 1] - lengths[hop]
		var lt := clampf((u * length - lengths[hop]) / span, 0.0, 1.0) if span > 0.0 else u
		var ahead := heading(a, b, lt, fleet.arc)
		var side := Vector3(-ahead.z, 0.0, ahead.x).normalized()
		var lane: float = [0.0, 1.0, -1.0][k % 3] * LANE * SHIP_PX * px
		out.append(ship(spot(a, b, lt, fleet.arc, fleet.lift) + side * lane, ahead, px))


## Picket `fleet`'s `n` ships circling its body (`ring` units out, turned `spin`), noses along the turn.
static func _circle(fleet: Speck, n: int, px: float, out: Array[Transform3D]) -> void:
	for k in n:
		var a := fleet.spin + TAU * k / n
		var at := Vector3(fleet.from.x + cos(a) * fleet.ring, LIFT, fleet.from.y + sin(a) * fleet.ring)
		out.append(ship(at, Vector3(-sin(a), 0.0, cos(a)), px))
