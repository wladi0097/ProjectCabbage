extends GdUnitTestSuite

const DRAWER := "res://entities/archive_drawer/archive_drawer.tscn"
const LEDGER := "res://entities/ledger/ledger.tscn"
const MEMO := "res://entities/milestone/milestone_memo.tscn"
const RETIREMENT := "res://entities/components/retirement.tscn"
const WORLD := "res://worlds/MainStoryWorld.tscn"

var _real_save: SaveGame


func before_test() -> void:
	_real_save = SaveManager.save
	SaveManager.save = SaveGame.new()
	SaveManager.save.rocket_launched = true
	SaveManager.save.survey_tier = 1
	SaveManager.save.stamped = PackedStringArray(["stats_ledger"])


func after_test() -> void:
	SaveManager.save = _real_save


func _ledger() -> Node:
	var ledger: Node = auto_free((load(LEDGER) as PackedScene).instantiate())
	var retirement: Retirement = (load(RETIREMENT) as PackedScene).instantiate()
	retirement.phase = 2
	ledger.get_node("Binder").add_child(retirement)
	add_child(ledger)
	return ledger


func _memo() -> CanvasLayer:
	var memo: CanvasLayer = auto_free((load(MEMO) as PackedScene).instantiate())
	add_child(memo)
	return memo


func _drawer(ledger: Node, memo: CanvasLayer) -> ArchiveDrawer:
	var drawer: ArchiveDrawer = auto_free((load(DRAWER) as PackedScene).instantiate())
	drawer.ledger = ledger.get_node("Book")
	drawer.memo = memo
	drawer.get_node("Retirement").memo = memo
	add_child(drawer)
	return drawer


func _tab(drawer: ArchiveDrawer, folder: String) -> Interactable:
	return drawer.get_node(folder + "/Hit/Interactable")


func _world_value(path: String, property: String) -> Variant:
	var state := (load(WORLD) as PackedScene).get_state()
	for k in state.get_node_count():
		if str(state.get_node_path(k)) != path:
			continue
		for p in state.get_node_property_count(k):
			if state.get_node_property_name(k, p) == property:
				return state.get_node_property_value(k, p)
	return null


func test_the_ledger_binder_and_the_files_folder_retire_at_the_universe_turn_into_the_archive_drawer() -> void:
	assert_int(_world_value("./Ledger/Binder/Retirement", "phase")).is_equal(2)
	assert_int(_world_value("./MilestoneMemo/Folder/Retirement", "phase")).is_equal(2)
	assert_str(str(_world_value("./ArchiveDrawer", "ledger"))).is_equal("../Ledger/Book")
	var drawer: ArchiveDrawer = auto_free((load(DRAWER) as PackedScene).instantiate())
	var retirement: Retirement = drawer.get_node("Retirement")
	assert_int(retirement.phase).is_equal(2)
	assert_bool(retirement.arrives).is_true()


func test_the_archive_drawer_waits_through_the_galaxy_then_drops_in_when_the_universe_opens() -> void:
	var drawer := _drawer(_ledger(), _memo())
	await await_idle_frame()
	assert_bool(drawer.visible).is_false()
	assert_bool(_tab(drawer, "Ledger").enabled).is_false()
	SaveManager.save.survey_tier = 2
	await await_millis(int((2 * Retirement.GAP + Retirement.LIFT_TIME + Retirement.DROP_TIME) * 1000) + 300)
	assert_bool(drawer.visible).is_true()
	assert_bool(_tab(drawer, "Ledger").enabled).is_true()


func test_at_the_universe_turn_the_ledger_binder_lifts_away_for_good_and_is_not_interactable() -> void:
	var ledger := _ledger()
	var binder: Node3D = ledger.get_node("Binder")
	await await_idle_frame()
	assert_bool(binder.visible).is_true()
	SaveManager.save.survey_tier = 2
	(binder.get_node("Retirement") as Retirement).lift()
	await await_millis(int(Retirement.LIFT_TIME * 1000) + 300)
	assert_bool(binder.visible).is_false()
	assert_bool((binder.get_node("Hit/Interactable") as Interactable).enabled).is_false()


func test_a_save_loaded_past_the_universe_turn_shows_the_drawer_and_no_binder() -> void:
	SaveManager.save.survey_tier = 2
	var ledger := _ledger()
	var drawer := _drawer(ledger, _memo())
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(drawer.visible).is_true()
	assert_bool(_tab(drawer, "Ledger").enabled).is_true()
	assert_bool((ledger.get_node("Binder") as Node3D).visible).is_false()
	assert_bool(Retirement.gone(ledger.get_node("Binder"))).is_true()


func test_the_drawer_posts_memo_4_r_phase_two() -> void:
	var memo := _memo()
	_drawer(_ledger(), memo)
	await await_idle_frame()
	SaveManager.save.survey_tier = 2
	await await_idle_frame()
	await await_idle_frame()
	var papers: Array = memo._queue.duplicate()
	papers.append(memo._memo)  # The paper on screen now.
	var posted: Array = papers.filter(func(m: Dictionary) -> bool: return str(m.get("re", "")).contains("PHASE 2"))
	assert_int(posted.size()).is_equal(1)
	assert_str(posted[0].bonus).contains("ARCHIVE DRAWER")


func test_the_ledger_folder_opens_the_ledger_and_the_files_folder_opens_the_files() -> void:
	SaveManager.save.survey_tier = 2
	var ledger := _ledger()
	var memo := _memo()
	var drawer := _drawer(ledger, memo)
	await await_idle_frame()
	_tab(drawer, "Ledger").grabbed.emit()
	await await_millis(200)
	assert_float(ledger.get_node("Book")._out).is_greater(0.0)
	_tab(drawer, "Files").grabbed.emit()
	assert_bool(memo._files.visible).is_true()


func test_the_ledger_folder_shows_only_once_the_ledger_card_is_stamped() -> void:
	SaveManager.save.survey_tier = 2
	SaveManager.save.stamped = PackedStringArray()
	var drawer := _drawer(_ledger(), _memo())
	await await_idle_frame()
	await await_idle_frame()
	assert_bool((drawer.get_node("Ledger") as Node3D).visible).is_false()
	SaveManager.save.stamped = PackedStringArray(["stats_ledger"])
	await await_idle_frame()
	assert_bool((drawer.get_node("Ledger") as Node3D).visible).is_true()
