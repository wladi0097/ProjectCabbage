class_name DeskMat
extends Node3D
## The cabbage mat's leather (table_mat, shared by the world's mat and the tube desk's) shows the
## player's rank: grey-sage at the start, oxblood once a Manager (the "promotion" report), ink-navy
## once Head of Acquisitions ("invest_in_growth"). On load it just shows the rank's dye; a promotion
## signed live soaks the new dye across the mat once its paper is in the folder (BossReport.filed),
## with a leather spread (Dye).

const MAT: ShaderMaterial = preload("res://assets/materials/table_mat.tres")
## The texture's own leather colour (the shader's `sage`): no dye.
const SAGE := Color(0.1345, 0.1745, 0.1604)
## Promotion report id -> the leather's new colour, in the order they come.
const RANKS := {
	promotion = Color(0.17, 0.095, 0.1),
	invest_in_growth = Color(0.07, 0.095, 0.17),
}
const SOAK_TIME := 1.4

@export var report: BossReport

var _soak: Tween


## The mat's colour in `save`: the last rank whose report is filed.
static func dye_of(save: SaveGame) -> Color:
	var out := SAGE
	for id: String in RANKS:
		if save.reports.has(id):
			out = RANKS[id]
	return out


## Shows `dye` at once, no soak running.
static func show_dye(dye: Color) -> void:
	MAT.set_shader_parameter(&"dye_from", dye)
	MAT.set_shader_parameter(&"dye_to", dye)
	MAT.set_shader_parameter(&"progress", 0.0)


func _ready() -> void:
	show_dye(dye_of(SaveManager.save))
	if report != null:
		report.filed.connect(_on_filed)


func _on_filed(id: String) -> void:
	if not RANKS.has(id):
		return
	if _soak != null:
		_soak.kill()
	MAT.set_shader_parameter(&"dye_from", MAT.get_shader_parameter(&"dye_to"))
	MAT.set_shader_parameter(&"dye_to", RANKS[id])
	MAT.set_shader_parameter(&"progress", 0.0)
	$Dye.play()
	_soak = create_tween()
	_soak.tween_method(func(p: float) -> void: MAT.set_shader_parameter(&"progress", p), 0.0, 1.0, SOAK_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_soak.tween_callback(func() -> void: show_dye(RANKS[id]))
