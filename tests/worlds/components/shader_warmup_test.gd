extends GdUnitTestSuite

const SCENE := preload("res://worlds/components/shader_warmup.tscn")
const CABBAGE := preload("res://assets/materials/cabbage.tres")


func _drawn(warmup: Node) -> Array:
	var pairs := []
	for mesh: MeshInstance3D in warmup.find_children("*", "MeshInstance3D", true, false):
		pairs.append([mesh.mesh, mesh.material_override])
	return pairs


func test_the_warm_up_shows_every_cabbage_look_on_every_cabbage_mesh() -> void:
	var warmup: Node3D = auto_free(SCENE.instantiate())
	var drawn := _drawn(warmup)
	for look: Material in [CABBAGE, Cabbage.ROTTEN_MATERIAL, Cabbage.GOLD_MATERIAL, Cabbage.RESEARCH_MATERIAL]:
		for mesh: Mesh in Cabbage.MESHES:
			assert_bool(drawn.has([mesh, look])).is_true()


func test_the_research_look_is_drawn_under_the_research_cabbages_cyan_glow() -> void:
	var warmup: Node3D = auto_free(SCENE.instantiate())
	var glows := warmup.find_children("*", "OmniLight3D", true, false)
	assert_int(glows.size()).is_equal(1)
	var glow: OmniLight3D = glows[0]
	assert_that(glow.light_color).is_equal(Cabbage.RESEARCH_LIGHT)
	assert_float(glow.light_energy).is_equal_approx(Cabbage.RESEARCH_GLOW, 0.0001)
	assert_float(glow.omni_range).is_equal_approx(0.35, 0.0001)
	for mesh: MeshInstance3D in warmup.find_children("*", "MeshInstance3D", true, false):
		assert_float(mesh.position.distance_to(glow.position)).is_less(glow.omni_range)


func test_the_warm_up_draws_every_shared_material_and_the_coin_multimesh() -> void:
	var warmup: Node3D = auto_free(SCENE.instantiate())
	var used := []
	for pair: Array in _drawn(warmup):
		used.append(pair[1])
	var coins: MultiMeshInstance3D = warmup.get_node("Coin")
	assert_bool(coins.multimesh.use_custom_data and coins.multimesh.use_colors).is_true()
	used.append(coins.multimesh.mesh.surface_get_material(0))
	for file in DirAccess.get_files_at("res://assets/materials"):
		if file.ends_with(".tres"):
			assert_bool(used.has(load("res://assets/materials/" + file))).override_failure_message(file).is_true()


func test_the_warm_up_has_no_bodies_and_nothing_hidden() -> void:
	var warmup: Node3D = auto_free(SCENE.instantiate())
	assert_array(warmup.find_children("*", "CollisionObject3D", true, false)).is_empty()
	for node: Node in warmup.find_children("*", "", true, false):
		if node is Node3D or node is CanvasItem:
			assert_bool(node.visible).is_true()


func test_the_warm_up_removes_itself_after_its_frames() -> void:
	var warmup: Node3D = SCENE.instantiate()
	add_child(warmup)
	for i in ShaderWarmup.FRAMES + 1:
		await await_idle_frame()
	assert_bool(is_instance_valid(warmup)).is_false()


func test_the_sleeves_hand_keeps_the_associates_skin_when_the_editor_saves_the_warm_up_again() -> void:
	var skin := preload("res://worlds/components/shader_warmup.tscn").instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	var resaved := PackedScene.new()
	assert_int(resaved.pack(skin)).is_equal(OK)  # What the editor writes on a save.
	skin.free()
	var warmup: Node3D = auto_free(resaved.instantiate())
	var hand: MeshInstance3D = warmup.get_node("Sleeve/Armature/Skeleton3D/Hand")
	assert_object(hand.material_override).is_not_null()
	assert_str(hand.material_override.resource_path).ends_with("associate_hand.tres")


func test_the_warm_up_draws_the_field_lines_lamps_and_the_map_sheets_shader() -> void:
	var warmup: Node3D = auto_free(SCENE.instantiate())
	var late: Node3D = auto_free(load("res://full/late_shader_warmup.tscn").instantiate())  # The full game's part.
	var used := []
	var shaders := []
	for pair: Array in _drawn(warmup) + _drawn(late):
		used.append(pair[1])
		if pair[1] is ShaderMaterial:
			shaders.append((pair[1] as ShaderMaterial).shader)
	assert_bool(used.has(load("res://entities/field_line/field_line_lamps.tres"))).is_true()
	assert_bool(shaders.has(load("res://assets/shaders/map_sheet.gdshader"))).is_true()


func test_the_full_games_warm_up_keeps_the_field_line_and_army_looks_out_of_the_demos() -> void:
	var late: Node3D = auto_free(load("res://full/late_shader_warmup.tscn").instantiate())
	var looks := _drawn(late).map(func(pair: Array) -> String: return (pair[1] as Resource).resource_path)
	assert_array(looks).contains(["res://entities/field_line/field_line_lamps.tres",
			"res://assets/meshes/Army/army_plastic.tres", "res://assets/meshes/Army/army_plastic_grey.tres"])
	var shared := _drawn(auto_free(SCENE.instantiate())).map(func(pair: Array) -> Resource: return pair[1])
	for look: Resource in shared:
		assert_bool(look != null and look.resource_path.begins_with("res://assets/meshes/Army/")).is_false()


## The scenes of the game that hold a particle emitter (the warm-up itself aside).
static func _effect_scenes(dir: String, found: Array[String]) -> void:
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with(".") and sub not in ["addons", "tests", "tools", "reports", "research"]:
			_effect_scenes(dir.path_join(sub), found)
	for file in DirAccess.get_files_at(dir):
		var path := dir.path_join(file)
		if file.ends_with(".tscn") and path != SCENE.resource_path and FileAccess.get_file_as_string(path).contains("Particles3D\""):
			found.append(path)


## What compiles for an emitter: its node kind (CPU particles draw as a MultiMesh, GPU ones as
## particles) and the shape of its look's shader, plus a GPU emitter's process shader.
static func _keys(emitter: GeometryInstance3D) -> Array[String]:
	var out: Array[String] = []
	var look: Material = emitter.material_override
	if emitter is CPUParticles3D:
		if look == null:
			look = (emitter as CPUParticles3D).mesh.surface_get_material(0)
		out.append("CPU " + _shape(look))
	else:
		var gpu := emitter as GPUParticles3D
		if look == null:
			look = gpu.draw_pass_1.surface_get_material(0)
		out.append("GPU " + _shape(look))
		out.append("GPU process " + _shape(gpu.process_material))
	return out


## The shader a material compiles to: a ShaderMaterial's own shader; a BaseMaterial3D or
## ParticleProcessMaterial builds one per set of switches (its bool and enum settings and which
## optional textures it has), while its colours, numbers and albedo texture are only uniforms.
static func _shape(material: Material) -> String:
	if material is ShaderMaterial:
		return "shader %d" % (material as ShaderMaterial).shader.get_instance_id()
	var parts: Array[String] = [material.get_class()]
	for property: Dictionary in material.get_property_list():
		var key: String = property.name
		if not (property.usage & PROPERTY_USAGE_STORAGE) or key.begins_with("resource_") or key.begins_with("particles_anim") \
				or key in ["render_priority", "albedo_texture"]:
			continue
		if property.type == TYPE_BOOL or property.type == TYPE_INT:
			parts.append("%s=%s" % [key, material.get(key)])
		elif property.type == TYPE_OBJECT:
			parts.append("%s=%s" % [key, material.get(key) != null])
	return ",".join(parts)


static func _emitters(root: Node) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for node: Node in [root] + root.find_children("*", "", true, false):
		if node is CPUParticles3D or node is GPUParticles3D:
			out.append(node)
	return out


func test_every_particle_effect_in_the_game_is_drawn_once_by_the_warm_up() -> void:
	var warmup: Node3D = auto_free(SCENE.instantiate())
	var covered := {}
	for emitter in _emitters(warmup):
		for key in _keys(emitter):
			covered[key] = true
	var scenes: Array[String] = []
	_effect_scenes("res://", scenes)
	assert_int(scenes.size()).is_greater(10)
	for path in scenes:
		var scene: Node = load(path).instantiate()
		for emitter in _emitters(scene):
			for key in _keys(emitter):
				assert_bool(covered.has(key)).override_failure_message("%s %s: %s not in the warm-up" % [path, scene.get_path_to(emitter), key]).is_true()
		scene.free()


func test_the_warm_ups_emitters_burst_on_their_first_frame() -> void:
	var warmup: Node3D = auto_free(SCENE.instantiate())
	for emitter in _emitters(warmup):
		assert_bool(emitter.get("emitting")).override_failure_message(emitter.name).is_true()
		assert_float(emitter.get("explosiveness")).override_failure_message(emitter.name).is_equal(1.0)
