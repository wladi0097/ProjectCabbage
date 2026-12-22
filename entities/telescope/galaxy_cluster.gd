class_name GalaxyCluster
extends MultiMeshInstance3D
## A UNIVERSE node's galaxies (universe_node: Body/Globe/Galaxies): small tilted discs (galaxy_cluster
## shader, every kind of galaxy_shape) at different heights, so from the board camera the cluster has real
## depth and parallax; the globe's spin turns it slowly. How they stand is the node's own form (Planet.look,
## FORMS), so a cluster is told from its neighbours by its outline; the rest is seeded by its title, the same
## on every run. The count grows with the node's size. In globe units, so the globe's scale sizes it.
## Planet.show_state tints it (`owner`, `progress`).

## Galaxies in a cluster of size 1, extra per unit of size, and the most any cluster holds.
const BASE := 3
const PER_SIZE := 3.5
const MOST := 14
## The flattened ball the galaxies fill (globe units): out to RADIUS round (the ring stands at
## Planet.PROGRESS_RING), HEIGHT above and below.
const RADIUS := 1.15
const HEIGHT := 0.3
## Two galaxies keep at least this share of their radii together apart, so a crowd never melts into one blot.
const APART := 0.85
## The shapes a cluster takes: a round swarm about one giant elliptical; a chain; two groups merging; a loose
## ring round one great spiral; a tight knot; a crescent; three arms; a lone giant with a few strays.
enum { GIANT, CHAIN, PAIR, WREATH, KNOT, CRESCENT, TRIDENT, LONER }
const FORMS := 8
## Each form's middle galaxy: its kind (galaxy_shape) and radius.
const HEART_KIND: Array[int] = [3, 8, 0, 7, 9, 10, 1, 0]
const HEART_SIZE: Array[float] = [0.8, 0.55, 0.62, 0.7, 0.55, 0.55, 0.55, 1.0]


func _ready() -> void:
	var planet := get_parent().get_parent().get_parent() as Planet
	var placed := layout(planet.title.hash() + planet.index, planet.size, maxi(planet.look, 0))
	multimesh.instance_count = placed.size()
	for k in placed.size():
		multimesh.set_instance_transform(k, placed[k].disc)
		multimesh.set_instance_custom_data(k, placed[k].custom)


static func count_for(size: float) -> int:
	return clampi(roundi(BASE + PER_SIZE * size), BASE, MOST)


## Every galaxy of a cluster: `disc` (the unit disc's transform in globe units: a 2×2 plane, normal up)
## and `custom` (r seed, g kind, b brightness). The first is the form's great middle one.
static func layout(layout_seed: int, size: float, form := GIANT) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed
	var facing := rng.randf() * TAU
	var count := count_for(size)
	var out: Array[Dictionary] = []
	var spots := PackedVector2Array()
	var radii := PackedFloat32Array()
	for k in count:
		var at := Vector3.ZERO
		var radius := HEART_SIZE[form]
		var kind := HEART_KIND[form]
		if k > 0:
			var flat := _place(form, k, (k - 0.5) / (count - 1), rng).rotated(facing)
			at = Vector3(flat.x, rng.randf_range(-HEIGHT, HEIGHT), flat.y)
			radius = lerpf(0.22, 0.42, pow(rng.randf(), 1.4)) * (0.6 if form == LONER else 1.0)
			kind = rng.randi_range(0, 11)
		elif form == PAIR:
			at = Vector3(0.5, 0.1, 0.0).rotated(Vector3.UP, -facing)
		# Tilted off the board plane about a random level axis (never edge-on), then turned about its own axis.
		var level := rng.randf() * TAU
		var turn := Basis(Vector3(cos(level), 0.0, sin(level)), rng.randf_range(0.25, 0.75)) * Basis(Vector3.UP, rng.randf() * TAU)
		var custom := Color(rng.randf(), float(kind), 1.0 if k == 0 else rng.randf_range(0.7, 1.0), 0.0)
		out.append({disc = Transform3D(turn.scaled_local(Vector3.ONE * radius), at), custom = custom})
		spots.append(Vector2(at.x, at.z))
		radii.append(radius)
	spots = _spread(spots, radii)
	for k in count:
		out[k].disc.origin = Vector3(spots[k].x, out[k].disc.origin.y, spots[k].y)
	return out


## Pushes galaxies that stand on one another apart (the middle one stays), all kept within RADIUS.
static func _spread(spots: PackedVector2Array, radii: PackedFloat32Array) -> PackedVector2Array:
	for turn in 40:
		for a in spots.size():
			for b in range(a + 1, spots.size()):
				var gap := spots[b] - spots[a]
				var short := (radii[a] + radii[b]) * APART - gap.length()
				if short <= 0.0:
					continue
				var push := (gap.normalized() if gap.length() > 0.001 else Vector2.from_angle(b * 2.4)) * short
				spots[b] += push * (1.0 if a == 0 else 0.5)
				if a > 0:
					spots[a] -= push * 0.5
		for k in range(1, spots.size()):
			spots[k] = spots[k].limit_length(maxf(RADIUS, radii[0] * APART + radii[k]))
	return spots


## Where galaxy `k` of a `form` stands (globe units, before the cluster's own turn); `u` runs 0..1 over them.
static func _place(form: int, k: int, u: float, rng: RandomNumberGenerator) -> Vector2:
	var drift := Vector2.from_angle(rng.randf() * TAU) * rng.randf()
	match form:
		CHAIN:
			return Vector2(lerpf(-1.1, 1.1, u), 0.28 * sin(u * 5.0)) + drift * 0.12
		PAIR:
			return Vector2(0.55 if k % 2 == 0 else -0.6, 0.0) + drift * 0.45
		WREATH:
			return Vector2.from_angle(u * TAU) * 0.95 + drift * 0.14
		KNOT:
			return drift * 0.62
		CRESCENT:
			return Vector2.from_angle(lerpf(-1.7, 1.7, u)) * 0.95 - Vector2(0.25, 0.0) + drift * 0.16
		TRIDENT:
			return Vector2.from_angle(TAU * (k % 3) / 3.0) * lerpf(0.4, 1.15, u) + drift * 0.13
		LONER:
			return Vector2.from_angle(u * TAU * 2.4) * lerpf(0.95, 1.15, rng.randf())
	return Vector2.from_angle(u * TAU * 3.0 + drift.x) * lerpf(0.5, RADIUS, sqrt(rng.randf()))
