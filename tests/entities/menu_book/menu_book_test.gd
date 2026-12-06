extends GdUnitTestSuite

const SCENE := "res://entities/menu_book/menu_book.tscn"
const WORLD := "res://worlds/MainStoryWorld.tscn"


func _book() -> MenuBook:
	var book: MenuBook = auto_free(load(SCENE).instantiate())
	book.menu = auto_free(Control.new())
	add_child(book.menu)
	book.menu.hide()
	add_child(book)
	return book


func _world() -> Node3D:
	return auto_free((load(WORLD) as PackedScene).instantiate())


## `node`'s transform in `root`'s space, without a tree.
func _to_root(node: Node3D, root: Node) -> Transform3D:
	var xform := node.transform
	var up := node.get_parent()
	while up != root and up != null:
		if up is Node3D:
			xform = (up as Node3D).transform * xform
		up = up.get_parent()
	return xform


## The desk-top footprint (x, z) of every mesh under `path` in the world.
func _footprint(world: Node, path: String) -> Rect2:
	var root := world.get_node(path) as Node3D
	var rect := Rect2()
	var first := true
	for node: Node in [root] + root.find_children("*", "MeshInstance3D", true, false):
		if node is MeshInstance3D:
			var box := _to_root(node, world) * (node as MeshInstance3D).get_aabb()
			var flat := Rect2(Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z))
			rect = flat if first else rect.merge(flat)
			first = false
	return rect


func test_the_menu_book_is_on_the_desk_and_clickable_from_the_first_day() -> void:
	SaveManager.save = SaveGame.new()
	var book := _book()
	await await_idle_frame()
	assert_bool(book.is_visible_in_tree()).is_true()
	assert_object(Interactable.of(book.get_node("Book/Hit"))).is_not_null()


func test_clicking_the_menu_book_opens_the_menu() -> void:
	var book := _book()
	await await_idle_frame()
	(book.get_node("Book/Hit/Interactable") as Interactable).grabbed.emit()
	assert_bool(book.menu.visible).is_true()


func test_the_menu_book_opens_the_same_in_game_menu_esc_opens() -> void:
	var world := _world()
	var book := world.get_node("MenuBook") as MenuBook
	assert_object(book.menu).is_same(world.get_node("UI/InGameMenu"))


func test_hovered_the_menu_book_lifts_and_tips_like_the_ledger_and_settles_back() -> void:
	var book := _book()
	await await_idle_frame()
	var hit := book.get_node("Book/Hit/Interactable") as Interactable
	var lying := (book.get_node("Book") as Node3D).position
	hit.hovered.emit()
	await await_millis(int(Ledger.HOVER_TIME * 1000) + 150)
	assert_float((book.get_node("Book") as Node3D).position.y - lying.y).is_equal_approx(Ledger.HOVER_LIFT, 0.001)
	assert_float((book.get_node("Book/Model") as Node3D).rotation.x).is_equal_approx(-Ledger.HOVER_TILT, 0.001)
	hit.unhovered.emit()
	await await_millis(int(Ledger.HOVER_TIME * 1000) + 150)
	assert_vector((book.get_node("Book") as Node3D).position).is_equal_approx(lying, Vector3.ONE * 0.001)
	assert_float((book.get_node("Book/Model") as Node3D).rotation.x).is_equal_approx(0.0, 0.001)


func test_the_menu_book_is_visibly_smaller_than_the_ledger() -> void:
	var world := _world()
	var book := _footprint(world, "MenuBook/Book/Model")
	var ledger := _footprint(world, "Ledger/Binder/Model")
	assert_float(book.get_area()).is_less(ledger.get_area() * 0.5)


func test_the_menu_book_lies_right_of_the_remote_above_the_files_clear_of_its_neighbours() -> void:
	var world := _world()
	var book := _footprint(world, "MenuBook/Book")
	var remote := _footprint(world, "FarmTv/Remote")
	var files := _footprint(world, "MilestoneMemo/Folder")
	assert_float(book.position.x).is_greater(remote.end.x)
	assert_float(book.end.y).is_less(files.position.y)
	for path: String in ["FarmTv/Remote", "MilestoneMemo/Folder", "Ledger/Binder", "PriceSlate"]:
		assert_bool(book.intersects(_footprint(world, path))).override_failure_message("overlaps " + path).is_false()
	# Left of the mat's leather edge: cabbages and coins on the mat never land on it.
	assert_float(book.end.x).is_less(_footprint(world, "Table/cabbage_mat").position.x)


func test_coins_and_cabbages_pass_the_menu_book_as_they_do_the_ledger() -> void:
	var book: Node = auto_free(load(SCENE).instantiate())
	var ledger: Node = auto_free(load("res://entities/ledger/ledger.tscn").instantiate())
	var hit := book.get_node("Book/Hit") as StaticBody3D
	var ledger_hit := ledger.get_node("Binder/Hit") as StaticBody3D
	assert_int(hit.collision_layer).is_equal(ledger_hit.collision_layer)
	assert_int(hit.collision_mask).is_equal(ledger_hit.collision_mask)
