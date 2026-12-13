class_name Greening
extends CanvasLayer
## The chapter 5 colour flip: a screen shader over the 3D view (below every UI layer) that pushes
## saturation up and tints toward cabbage green as the amount goes 0 -> 1. At 0 it is switched off.
## The green seeps out from the mat toward the screen's edges (local_amount, in the shader).

## How green it is now (0..1).
var amount := 0.0

@onready var _screen: ColorRect = $Screen


func _ready() -> void:
	set_amount(amount)


## How green a pixel `d` (0 at the mat, 1 at the farthest corner) is at `overall` with a soft `edge`:
## the greening reaches it once overall passes about d, the whole screen at 1. greening.gdshader does
## the same sum.
static func local_amount(overall: float, d: float, edge := 0.15) -> float:
	return clampf((overall * (1.0 + edge) - d) / edge, 0.0, 1.0) * overall


func set_amount(t: float) -> void:
	amount = clampf(t, 0.0, 1.0)
	if not is_node_ready():
		return
	_screen.visible = amount > 0.0
	(_screen.material as ShaderMaterial).set_shader_parameter(&"amount", amount)
