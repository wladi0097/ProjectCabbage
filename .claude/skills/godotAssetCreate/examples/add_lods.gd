extends SceneTree
# Gives .res ArrayMeshes the automatic LODs a .blend import would have made (meshes written by
# glb_to_res.gd / army_to_res.gd have none). Vertex data, surfaces and materials stay as they are;
# only the LOD index lists are added (made afresh if there were some). Run it after every export.
# FILES (env, comma separated .res paths or folders); TRY=1 only prints what it would do.
#   FILES=res://assets/meshes/Army godot --headless --path . -s .claude/skills/godotAssetCreate/examples/add_lods.gd
# Not for a mesh used in a MultiMesh of much smaller copies: Godot picks one LOD for the whole
# MultiMesh and ignores the copies' own scale, so those need their own small mesh.

func _initialize() -> void:
	var paths := PackedStringArray()
	for entry in OS.get_environment("FILES").split(",", false):
		if entry.ends_with(".res"):
			paths.append(entry)
		else:
			for file in DirAccess.get_files_at(entry):
				if file.ends_with(".res"):
					paths.append(entry.path_join(file))
	for path in paths:
		var old := load(path) as ArrayMesh
		if old == null:
			printerr("ERROR: no ArrayMesh in ", path)
			continue
		var made := with_lods(old)
		var problem := differs(old, made)
		if problem != "":
			printerr("ERROR: ", path, " not saved: ", problem)
			continue
		print("info ", path.get_file(), " ", lods(made))
		if OS.get_environment("TRY") != "1":
			var err := ResourceSaver.save(made, path)
			if err != OK:
				printerr("ERROR: ", error_string(err), " saving ", path)
	quit()


static func with_lods(mesh: ArrayMesh) -> ArrayMesh:
	var maker := ImporterMesh.new()
	for s in mesh.get_surface_count():
		maker.add_surface(mesh.surface_get_primitive_type(s), mesh.surface_get_arrays(s), [], {},
				mesh.surface_get_material(s), mesh.surface_get_name(s), mesh.surface_get_format(s))
	maker.generate_lods(60.0, 25.0, [])  # The importer's own angles.
	var out := maker.get_mesh()
	out.resource_name = mesh.resource_name
	return out


## "" if `made` is `old` plus LODs, else what is not the same.
static func differs(old: ArrayMesh, made: ArrayMesh) -> String:
	if old.get_surface_count() != made.get_surface_count():
		return "surface count"
	for s in old.get_surface_count():
		if old.surface_get_material(s) != made.surface_get_material(s):
			return "material %d" % s
		if old.surface_get_format(s) != made.surface_get_format(s):
			return "streams %d" % s
		if old.surface_get_array_len(s) != made.surface_get_array_len(s) or old.surface_get_array_index_len(s) != made.surface_get_array_index_len(s):
			return "size %d" % s
	return "" if old.get_aabb().is_equal_approx(made.get_aabb()) else "bounds"


## Triangles per level of each surface: [[full, lod 1, ...], ...] with the error (m) each starts at.
static func lods(mesh: ArrayMesh) -> String:
	var out := []
	for s in mesh.get_surface_count():
		var data := RenderingServer.mesh_get_surface(mesh.get_rid(), s)
		var row := [mesh.surface_get_array_index_len(s) / 3]
		for lod: Dictionary in data.get("lods", []):
			var bytes: int = 2 if mesh.surface_get_array_len(s) <= 65536 else 4
			row.append("%d@%.4f" % [(lod.index_data as PackedByteArray).size() / bytes / 3, lod.edge_length])
		out.append(row)
	return str(out)
