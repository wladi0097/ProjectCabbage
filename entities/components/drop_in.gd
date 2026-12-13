class_name DropIn
## The way a desk object arrives once it is unlocked: it falls from HEIGHT above its rest spot onto
## the desk in TIME, easing in like a dropped weight, and the owner's `landed` runs on impact (a
## thud, dust). Call fall from the owner when the object first shows.

const HEIGHT := 1.6
const TIME := 0.45


## Drops `node` onto `rest` (its position in its parent) from `height` straight up in the world,
## whatever the parent's tilt; `landed` runs as it hits. The fall's tween.
static func fall(node: Node3D, rest: Vector3, landed := Callable(), height := HEIGHT) -> Tween:
	var parent := node.get_parent_node_3d()
	var up := Vector3.UP * height
	node.position = rest + (parent.global_basis.inverse() * up if parent != null else up)
	var tween := node.create_tween()
	tween.tween_property(node, "position", rest, TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if landed.is_valid():
		tween.tween_callback(landed)
	return tween
