class_name GalaxyCluster
extends MultiMeshInstance3D
## A UNIVERSE node's galaxies (universe_node: Body/Globe/Galaxies): small tilted discs (galaxy_cluster
## shader) spread through a flattened ball at different heights round one big central galaxy, each with a
## glowing bulge in the sibling `Bulges` MultiMesh. From the board camera the cluster has real depth and
## parallax; the globe's spin turns it slowly. The layout is seeded by the node's title, and its count
## grows with the node's size (a holding or HEAD OFFICE is a larger, denser cluster). In globe units, so
## the globe's scale sizes it. Planet.show_state tints both MultiMeshes (`owner`, `progress`).

## Galaxies in a cluster of size 1, extra per unit of size, and the most any cluster holds.
const BASE := 6
const PER_SIZE := 3.5
const MOST := 20
## The flattened ball the galaxies fill (globe units): out to RADIUS round, HEIGHT above and below.
const RADIUS := 0.9
const HEIGHT := 0.45

@onready var _bulges: MultiMeshInstance3D = $"../Bulges"


func _ready() -> void:
	var planet := get_parent().get_parent().get_parent() as Planet
	var placed := layout(planet.title.hash() + planet.index, planet.size)
	multimesh.instance_count = placed.size()
	_bulges.multimesh.instance_count = placed.size()
	for k in placed.size():
		var disc: Transform3D = placed[k].disc
		multimesh.set_instance_transform(k, disc)
		multimesh.set_instance_custom_data(k, placed[k].custom)
		# The bulge: a small ball at the disc's centre, squashed along the disc's axis.
		var bulge := Basis(disc.basis.get_rotation_quaternion()).scaled_local(Vector3(0.32, 0.2, 0.32) * disc.basis.get_scale().x)
		_bulges.multimesh.set_instance_transform(k, Transform3D(bulge, disc.origin))


static func count_for(size: float) -> int:
	return clampi(roundi(BASE + PER_SIZE * size), BASE, MOST)


## Every galaxy of a cluster: `disc` (the unit disc's transform in globe units: a 2×2 plane, normal up)
## and `custom` (r seed, g 1 spiral / 0 elliptical, b brightness). The first is the big central one.
static func layout(layout_seed: int, size: float) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed
	var out: Array[Dictionary] = []
	for k in count_for(size):
		var at := Vector3.ZERO
		var radius := 0.36
		if k > 0:
			var angle := rng.randf() * TAU
			var out_by := lerpf(0.25, RADIUS, sqrt(rng.randf()))
			at = Vector3(cos(angle) * out_by, rng.randf_range(-HEIGHT, HEIGHT) * (1.0 - out_by * 0.4), sin(angle) * out_by)
			radius = lerpf(0.13, 0.28, pow(rng.randf(), 2.0))
		# Tilted off the board plane about a random level axis (never edge-on), then turned about its own axis.
		var level := rng.randf() * TAU
		var turn := Basis(Vector3(cos(level), 0.0, sin(level)), rng.randf_range(0.25, 1.0)) * Basis(Vector3.UP, rng.randf() * TAU)
		var spiral := k == 0 or rng.randf() < 0.6
		var custom := Color(rng.randf(), 1.0 if spiral else 0.0, 1.0 if k == 0 else rng.randf_range(0.75, 1.0), 0.0)
		out.append({disc = Transform3D(turn.scaled_local(Vector3.ONE * radius), at), custom = custom})
	return out
