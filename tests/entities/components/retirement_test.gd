extends GdUnitTestSuite

const SCENE := "res://entities/components/retirement.tscn"
const WORLD := "res://worlds/MainStoryWorld.tscn"

var _real_save: SaveGame


func before_test() -> void:
	_real_save = SaveManager.save
	SaveManager.save = SaveGame.new()


func after_test() -> void:
	SaveManager.save = _real_save


## A prop with a hover body (Interactable) and a Retirement child.
func _prop(arrives := false, order := 0, phase := 1) -> Node3D:
	var prop: Node3D = auto_free(Node3D.new())
	var body := StaticBody3D.new()
	body.add_child(Interactable.new())
	prop.add_child(body)
	var retirement: Retirement = (load(SCENE) as PackedScene).instantiate()
	retirement.arrives = arrives
	retirement.order = order
	retirement.phase = phase
	prop.add_child(retirement)
	add_child(prop)
	return prop


func _retirement(prop: Node3D) -> Retirement:
	return prop.get_node("Retirement")


func _interactable(prop: Node3D) -> Interactable:
	return prop.get_child(0).get_child(0)


func test_the_desk_is_in_phase_one_from_the_launch_and_phase_two_once_the_universe_opens() -> void:
	var save := SaveGame.new()
	assert_int(Retirement.phase_of(save)).is_equal(0)
	save.rocket_launched = true
	assert_int(Retirement.phase_of(save)).is_equal(1)
	save.survey_tier = 1
	assert_int(Retirement.phase_of(save)).is_equal(1)
	save.survey_tier = 2
	assert_int(Retirement.phase_of(save)).is_equal(2)


func test_a_prop_stays_on_the_desk_before_the_launch() -> void:
	var prop := _prop()
	await await_idle_frame()
	assert_bool(prop.visible).is_true()
	assert_bool(_interactable(prop).enabled).is_true()
	assert_bool(Retirement.gone(prop)).is_false()


func test_a_prop_loaded_after_the_launch_is_gone_and_not_interactable() -> void:
	SaveManager.save.rocket_launched = true
	var prop := _prop()
	await await_idle_frame()
	assert_bool(prop.visible).is_false()
	assert_bool(_interactable(prop).enabled).is_false()
	assert_bool(Retirement.gone(prop)).is_true()


func test_the_merged_console_is_hidden_until_the_launch_then_drops_in() -> void:
	var console := _prop(true)
	await await_idle_frame()
	assert_bool(console.visible).is_false()
	assert_bool(_interactable(console).enabled).is_false()
	SaveManager.save.rocket_launched = true
	await await_millis(int((Retirement.LIFT_TIME + Retirement.DROP_TIME) * 1000) + 300)
	assert_bool(console.visible).is_true()
	assert_bool(_interactable(console).enabled).is_true()
	assert_bool(Retirement.gone(console)).is_false()


func test_at_the_launch_the_props_lift_away_and_are_not_interactable_after() -> void:
	var first := _prop(false, 0)
	var second := _prop(false, 1)
	_prop(true)
	await await_idle_frame()
	SaveManager.save.rocket_launched = true
	await await_idle_frame()
	assert_bool(_interactable(first).enabled).is_false()
	assert_bool(_interactable(second).enabled).is_false()
	await await_millis(int((Retirement.GAP + Retirement.LIFT_TIME) * 1000) + 300)
	assert_bool(first.visible).is_false()
	assert_bool(second.visible).is_false()
	assert_vector(first.position).is_equal(Vector3.ZERO)


func test_the_props_lift_away_in_their_order() -> void:
	var late := _prop(false, 1)
	var early := _prop(false, 0)
	await await_idle_frame()
	var order := Retirement.retiring(get_tree().get_nodes_in_group(Retirement.GROUP), 1)
	assert_array(order).is_equal([_retirement(early), _retirement(late)])


func test_a_phase_two_prop_stays_through_the_launch() -> void:
	SaveManager.save.rocket_launched = true
	var prop := _prop(false, 0, 2)
	await await_idle_frame()
	assert_bool(prop.visible).is_true()
	assert_bool(Retirement.gone(prop)).is_false()


func test_the_findings_counter_and_the_chute_stock_readout_stay_on_the_desk_after_the_launch() -> void:
	var state := (load(WORLD) as PackedScene).get_state()
	var paths := []
	for k in state.get_node_count():
		paths.append(str(state.get_node_path(k)))
	assert_array(paths).contains(["./FindingsCounter", "./CabbageFeeder/Readout"])
	assert_array(paths).not_contains(["./FindingsCounter/Retirement", "./CabbageFeeder/Readout/Retirement"])
