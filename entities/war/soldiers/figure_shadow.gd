class_name FigureShadow
extends MeshInstance3D
## The soft contact shadow of a war figure on display (the depot sheet, the declaration of war), in
## place of the shadow it would cast: the table's lamp stands low, and that one runs over the numbers
## printed beside the figure. It stays on the paper while the figure lifts, turns or jumps. The units
## in a fight cast their own.

const SCENE := "res://entities/war/soldiers/figure_shadow.tscn"
## The shadow is this many times the figure's footprint, slid this share of it down the paper and to the
## right (away from the lamp), and lies this far (m) over the paper.
const SPREAD := 1.35
const SLIDE := Vector3(0.05, 0.0, 0.09)
const OVER_PAPER := 0.0015

var _foot := AABB()


## Puts `figure` (standing on its parent's ground, y = 0) on display: it casts nothing, this lies under it.
static func put_under(figure: Node3D) -> void:
	for part: GeometryInstance3D in figure.find_children("*", "GeometryInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shadow: FigureShadow = (load(SCENE) as PackedScene).instantiate()
	var model := figure.get_node("Model") as MeshInstance3D
	shadow._foot = model.transform * model.get_aabb()
	figure.add_child(shadow)
	shadow.lie_down()


func _process(_delta: float) -> void:
	lie_down()


## Flat on the paper under the figure, whatever the figure's own lift and turn.
func lie_down() -> void:
	var figure := get_parent() as Node3D
	if is_zero_approx(figure.transform.basis.determinant()):
		return  # Raised from nothing (or folded away): no size to undo yet.
	var middle := figure.transform * _foot.get_center()
	var turn := Basis(Vector3.UP, figure.rotation.y)
	var foot := Vector3(_foot.size.x, 1.0, _foot.size.z) * figure.scale
	var at := Vector3(middle.x, OVER_PAPER, middle.z) + SLIDE * maxf(foot.x, foot.z)
	transform = figure.transform.affine_inverse() * Transform3D(turn * Basis.from_scale(foot * SPREAD), at)
