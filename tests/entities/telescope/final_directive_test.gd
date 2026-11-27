extends GdUnitTestSuite

const SCENE := preload("res://entities/telescope/final_directive.tscn")

var _real_save: SaveGame
var _locale: String


func before_test() -> void:
	_real_save = SaveManager.save
	SaveManager.save = SaveGame.new()
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")


func after_test() -> void:
	SaveManager.save = _real_save
	Engine.time_scale = 1.0
	TranslationServer.set_locale(_locale)


## A stand-in street (a flat mesh with a Convertible in the street group), a sky, and the directive.
func _scene() -> Array:
	var root: Node3D = auto_free(Node3D.new())
	add_child(root)
	var street := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(4.0, 2.0)
	street.mesh = plane
	root.add_child(street)
	var convertible := Convertible.new()
	convertible.mode = Convertible.Mode.MATERIAL
	convertible.add_to_group(FinalDirective.STREET)
	street.add_child(convertible)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.sky = Sky.new()
	env.environment.sky.sky_material = ProceduralSkyMaterial.new()
	root.add_child(env)
	var directive := SCENE.instantiate() as FinalDirective
	directive.environment = env
	root.add_child(directive)
	return [directive, convertible, env]


func test_the_final_directive_plays_once_its_card_is_stamped_and_never_again() -> void:
	var save := SaveGame.new()
	assert_bool(FinalDirective.due(save)).is_false()
	save.stamped.append(FinalDirective.CARD)
	assert_bool(FinalDirective.due(save)).is_true()
	FinalDirective.close_file(save)
	assert_bool(FinalDirective.due(save)).is_false()


func test_the_closing_lines_go_on_the_tape_and_the_gun_card_is_dealt_after_them() -> void:
	var save := SaveGame.new()
	FinalDirective.close_file(save)
	assert_array(Array(save.survey_tape)).is_equal([TelescopeView.FINALE_TAPE % 1] + Array(FinalDirective.CLOSING))
	assert_bool(save.finale_done).is_true()
	assert_bool(UpgradeDesk.due(UpgradeDesk.card_data(UpgradeDesk.Events.GUN_CARD), save)).is_true()


func test_a_finale_quit_halfway_and_played_again_counts_the_final_directive_once() -> void:
	var save := SaveGame.new()
	save.directives_issued = 41
	save.stamped.append(FinalDirective.CARD)
	# The first run fired (its line shown) but was quit before the file closed: nothing is counted.
	assert_str(TelescopeView.finale_line(save)).is_equal(TelescopeView.FINALE_TAPE % 42)
	assert_int(save.directives_issued).is_equal(41)
	assert_bool(FinalDirective.due(save)).is_true()  # So it plays again...
	FinalDirective.close_file(save)  # ...and closes once.
	assert_int(save.directives_issued).is_equal(42)
	assert_int(Array(save.survey_tape).count(TelescopeView.FINALE_TAPE % 42)).is_equal(1)
	assert_bool(FinalDirective.due(save)).is_false()


func test_a_directive_freed_mid_sequence_leaves_the_hand_free() -> void:
	var parts := _scene()
	var directive: FinalDirective = parts[0]
	directive.running = true
	Hand.locked = true
	directive.get_parent().remove_child(directive)
	assert_bool(Hand.locked).is_false()
	directive.free()


func test_the_tape_states_the_policy_line() -> void:
	assert_array(FinalDirective.CLOSING).contains(["THE HEAD OFFICE DOES NOT FIRE ON THE HEAD OFFICE."])


func test_the_beam_turns_the_street_and_the_sky_to_cabbage() -> void:
	var parts := _scene()
	var directive: FinalDirective = parts[0]
	var street: Convertible = parts[1]
	var env: WorldEnvironment = parts[2]
	var shared := env.environment
	directive._convert_street(true)
	assert_bool(street.is_converted).is_true()
	var sky := directive.sky_material()
	assert_object(sky.sky_top_color).is_equal(FinalDirective.SKY_TOP)
	assert_object(sky.sky_horizon_color).is_equal(FinalDirective.SKY_HORIZON)
	# Its own copy: the scene's sky (shared with the next load of the world) stays grey.
	assert_object((shared.sky.sky_material as ProceduralSkyMaterial).sky_top_color).is_not_equal(FinalDirective.SKY_TOP)


func test_the_head_office_buzz_sounds_only_while_its_beam_is_in_the_street() -> void:
	var parts := _scene()
	var directive: FinalDirective = parts[0]
	var loud := directive.buzz.volume_db
	assert_bool(directive.buzz.playing).is_false()
	directive._fall()
	assert_bool(directive.buzz.playing).is_true()
	Engine.time_scale = 20.0
	var waited := 0
	while directive.beam.visible and waited < 600:
		await await_idle_frame()
		waited += 1
	Engine.time_scale = 1.0
	assert_bool(directive.beam.visible).is_false()
	assert_bool(directive.buzz.playing).is_false()
	assert_float(directive.buzz.volume_db).is_equal(loud)  # Faded out with the beam, set back for next time.


func test_the_street_is_never_a_target_for_the_cabbage_gun() -> void:
	var parts := _scene()
	var street: Convertible = parts[1]
	await await_idle_frame()
	await await_idle_frame()
	assert_int(street.body.collision_layer).is_equal(0)


func test_after_the_finale_a_loaded_world_shows_the_street_already_cabbage() -> void:
	SaveManager.save.finale_done = true
	var parts := _scene()
	await await_idle_frame()
	assert_bool((parts[1] as Convertible).is_converted).is_true()
	assert_bool((parts[0] as FinalDirective).beam.visible).is_false()
	var street := (parts[1] as Convertible).get_parent() as MeshInstance3D
	var skin := street.material_overlay as ShaderMaterial
	assert_float(skin.get_shader_parameter(&"radius") as float).is_greater(2.0)  # All of the 4 m street at once, no ripple.


func test_the_landing_flash_is_cabbage_green_and_stays_out_in_the_street() -> void:
	var directive: FinalDirective = auto_free(SCENE.instantiate())
	var flash := directive.get_node("Flash") as OmniLight3D
	assert_float(flash.light_color.g).is_greater(flash.light_color.r * 1.4)  # Toward the cabbage hue, not white.
	# MainStoryWorld puts the directive 1.1 m beyond the window (z -0.55): the light never reaches the office.
	assert_float(flash.position.z + flash.omni_range).is_less(1.1)
	assert_float(FinalDirective.FLASH_ENERGY).is_less_equal(3.0)
