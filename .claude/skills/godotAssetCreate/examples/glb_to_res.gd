extends SceneTree
# Args after --: <glb path> <res dir> <prefix>. Saves every mesh as <res dir>/<prefix>_<node>.res
# with the shared materials (by Blender material name) baked into its surfaces. A name not in MATS
# (maquette_card, maquette_balsa, ...) is a war maquette material in assets/materials/maquette/.
const MATS := {
	"cabbage": "res://assets/materials/cabbage.tres",
	"machine_paint": "res://assets/materials/machine_paint_matte.tres",
	"machine_metal": "res://assets/materials/machine_metal.tres",
	"ramp_steel": "res://assets/materials/ramp_steel.tres",
	"research_glow": "res://assets/materials/machine_metal.tres",
}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():  # ARGS=<glb>,<dir>,<prefix> in the environment instead.
		args = OS.get_environment("ARGS").split(",")
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(args[0], state) != OK:
		push_error("cannot read " + args[0]); quit(1); return
	var scene := doc.generate_scene(state)
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var src: ArrayMesh = mi.mesh
		var mesh := ArrayMesh.new()
		for k in src.get_surface_count():
			var mat_name := src.surface_get_material(k).resource_name
			mesh.add_surface_from_arrays(src.surface_get_primitive_type(k), src.surface_get_arrays(k))
			var mat_path: String = MATS.get(mat_name, "res://assets/materials/maquette/%s.tres" % mat_name)
			mesh.surface_set_material(k, load(mat_path))
		var path := "%s/%s_%s.res" % [args[1], args[2], mi.name.to_snake_case()]
		print(path, " surfaces ", mesh.get_surface_count(), " at ", mi.position, " aabb ", mesh.get_aabb())
		ResourceSaver.save(mesh, path)
	scene.free()
	quit()
