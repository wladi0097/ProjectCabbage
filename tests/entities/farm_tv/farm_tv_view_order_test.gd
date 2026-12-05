extends GdUnitTestSuite
## Every view switcher (the map table's buttons, loose and on the tally's console, and the farm TV's
## keys) reads top to bottom in FarmTv.VIEW_ORDER, TO DESK first, whatever is open yet.

var _saved: SaveGame
var _locale: String


func before_test() -> void:
	_saved = SaveManager.save
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	FarmTv.away = false
	var camera := Camera3D.new()
	camera.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-61.0)), Vector3(0.25, 3.2, 1.6))
	add_child(auto_free(camera))
	camera.make_current()


func after_test() -> void:
	SaveManager.save = _saved
	FarmTv.away = false
	TranslationServer.set_locale(_locale)


## A chapter 3 save with the farm TV, and the shortcut, telescope and tally cards as asked.
func _save(shortcut: bool, telescope: bool, tally := false) -> void:
	var save := SaveGame.new()
	save.stamped = PackedStringArray(["family_farm", "consolidation"])
	if shortcut:
		save.stamped.append(MapTable.SHORTCUT_CARD)
	if telescope:
		save.stamped.append(Telescope.CARD)
	if tally:
		save.stamped.append(MapTable.TALLY_CARD)
	SaveManager.save = save


## The labels `views` (opened or not) put on a switcher, in FarmTv.VIEW_ORDER.
func _labels(views: Dictionary) -> Array:
	return FarmTv.views_listed(views).map(func(view: StringName) -> String: return FarmTv.VIEW_LABELS[view])


func test_the_order_is_the_desk_then_the_views_as_they_open() -> void:
	assert_array(FarmTv.VIEW_ORDER).is_equal([FarmTv.VIEW_DESK, FarmTv.VIEW_FARM, FarmTv.VIEW_MAP, FarmTv.VIEW_SPACE])
	assert_array(FarmTv.views_listed({FarmTv.VIEW_SPACE: true, FarmTv.VIEW_DESK: true})).is_equal([FarmTv.VIEW_DESK, FarmTv.VIEW_SPACE])


func test_every_view_switcher_lists_the_views_in_the_same_order_main_table_first() -> void:
	for shortcut: bool in [false, true]:
		for telescope: bool in [false, true]:
			for tally: bool in [false, true]:
				_check_map(shortcut, telescope, tally)
			_check_tv(shortcut, telescope)


## The map table's standing buttons, top of the screen (+X) down, carry the labels in FarmTv.VIEW_ORDER.
func _check_map(shortcut: bool, telescope: bool, tally: bool) -> void:
	_save(shortcut, telescope, tally)
	var scope: Telescope = load("res://entities/telescope/telescope.tscn").instantiate()
	add_child(scope)
	var table: MapTable = load("res://entities/map_table/map_table.tscn").instantiate()
	table.telescope = scope
	add_child(table)
	table._process(0.0)
	var standing := table.buttons().filter(func(button: Node3D) -> bool:
		return button.is_visible_in_tree() and (button.get_node("Stencil") as Label3D).is_visible_in_tree())
	standing.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.x > b.global_position.x)
	var read := standing.map(func(button: Node3D) -> String: return (button.get_node("Stencil") as Label3D).text)
	assert_array(read).override_failure_message("map, shortcut %s telescope %s tally %s: %s" % [shortcut, telescope, tally, read]) \
			.is_equal(_labels({FarmTv.VIEW_DESK: true, FarmTv.VIEW_FARM: shortcut, FarmTv.VIEW_SPACE: telescope}))
	table.free()
	scope.free()


## The farm TV's standing view keys, top down, carry the labels in FarmTv.VIEW_ORDER, and each goes where it reads.
func _check_tv(shortcut: bool, telescope: bool) -> void:
	_save(shortcut, telescope)
	var scope: Telescope = load("res://entities/telescope/telescope.tscn").instantiate()
	add_child(scope)
	var map: MapTable = load("res://entities/map_table/map_table.tscn").instantiate()
	add_child(map)
	var tv: FarmTv = load("res://entities/farm_tv/farm_tv.tscn").instantiate()
	tv.telescope = scope
	tv.map = map
	add_child(tv)
	tv._process(0.0)
	var split := (tv.get_node("Corner/Tv/Split") as Node3D).visible
	var keys := []  # [centre y, stencil, key]
	if (tv.get_node("Corner/Tv/Space") as Node3D).visible:
		keys.append([FarmTv.SPACE_CENTRE.y, tv.get_node("Corner/Tv/Space/Stencil"), FarmTv.KEY_TOP])
	keys.append([FarmTv.SPLIT_BACK_CENTRE.y if split else FarmTv.BACK_CENTRE.y,
			tv.get_node("Corner/Tv/Split/DeskStencil" if split else "Corner/Tv/Stencil"), FarmTv.KEY_BACK])
	if split:
		keys.append([FarmTv.MAP_CENTRE.y, tv.get_node("Corner/Tv/Split/MapStencil"), FarmTv.KEY_LOW])
	keys.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var read := keys.map(func(key: Array) -> String: return (key[1] as Label3D).text)
	assert_array(read).override_failure_message("tv, shortcut %s telescope %s: %s" % [shortcut, telescope, read]) \
			.is_equal(_labels({FarmTv.VIEW_DESK: true, FarmTv.VIEW_MAP: shortcut, FarmTv.VIEW_SPACE: telescope}))
	for key: Array in keys:
		assert_str(FarmTv.VIEW_LABELS[tv.key_view(key[2])]).is_equal((key[1] as Label3D).text)
	tv.free()
	map.free()
	scope.free()
