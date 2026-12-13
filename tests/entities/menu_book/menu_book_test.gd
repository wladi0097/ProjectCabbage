extends GdUnitTestSuite

const SCENE := "res://entities/menu_book/menu_book.tscn"


func _book() -> MenuBook:
	var book: MenuBook = auto_free(load(SCENE).instantiate())
	book.menu = auto_free(Control.new())
	add_child(book.menu)
	book.menu.hide()
	add_child(book)
	return book


## The full game's world: the farm TV's remote is one of the book's neighbours.
func _world() -> Node3D:
	return auto_free(preload("res://tests/worlds/full_world.gd").instance())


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
	var hit := book.get_node("Book/Hit/Interactable") as Interactable
	var model := book.get_node("Book/Model") as Node3D
	var lying := model.global_position
	hit.hovered.emit()
	book._lifting.custom_step(1.0)
	assert_float(model.global_position.y - lying.y).is_equal_approx(Ledger.HOVER_LIFT, 0.001)
	assert_float(model.rotation.x).is_equal_approx(-Ledger.HOVER_TILT, 0.001)
	hit.unhovered.emit()
	book._lifting.custom_step(1.0)
	assert_vector(model.global_position).is_equal_approx(lying, Vector3.ONE * 0.001)
	assert_float(model.rotation.x).is_equal_approx(0.0, 0.001)


func test_a_menu_book_hovered_at_its_edge_stays_hovered_as_it_lifts() -> void:
	var book := _book()
	var body := book.get_node("Book/Hit") as Node3D
	var resting := body.global_transform
	(book.get_node("Book/Hit/Interactable") as Interactable).hovered.emit()
	book._lifting.custom_step(1.0)
	assert_bool(body.global_transform.is_equal_approx(resting)).is_true()  # Only the look lifts.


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


func test_the_gear_lies_flat_on_the_cover_inside_its_edges_with_a_margin_and_reads_from_the_desk() -> void:
	var book := _book()  # In the tree: a sprite sizes its box once drawn.
	await await_idle_frame()
	var model := book.get_node("Book/Model") as Node3D
	var gear := book.get_node("Book/Model/Gear") as Sprite3D
	var cover := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		cover = cover.merge(_to_root(mesh, model) * mesh.get_aabb()) if cover.has_volume() else _to_root(mesh, model) * mesh.get_aabb()
	var box := gear.transform * gear.get_aabb()
	var margin := 0.03  # Clear of the spine, the corner caps and the cover's bevelled edge (model m).
	assert_float(box.position.x).is_greater(cover.position.x + margin)
	assert_float(box.end.x).is_less(cover.end.x - margin)
	assert_float(box.position.z).is_greater(cover.position.z + margin)
	assert_float(box.end.z).is_less(cover.end.z - margin)
	# Flat on the cover's face: facing straight up, within 2 mm over the cover top.
	assert_float(gear.transform.basis.z.normalized().dot(Vector3.UP)).is_equal_approx(1.0, 0.001)
	assert_float(gear.position.y).is_between(cover.end.y - 0.006, cover.end.y + 0.002)
	# Big enough to read from the desk camera: over half the cover's width.
	assert_float(box.size.x).is_greater(cover.size.x * 0.5)


func test_coins_and_cabbages_pass_the_menu_book_as_they_do_the_ledger() -> void:
	var book: Node = auto_free(load(SCENE).instantiate())
	var ledger: Node = auto_free(load("res://entities/ledger/ledger.tscn").instantiate())
	var hit := book.get_node("Book/Hit") as StaticBody3D
	var ledger_hit := ledger.get_node("Binder/Hit") as StaticBody3D
	assert_int(hit.collision_layer).is_equal(ledger_hit.collision_layer)
	assert_int(hit.collision_mask).is_equal(ledger_hit.collision_mask)


func test_hovering_the_menu_book_rustles_once_and_not_again_while_the_hand_stays_on_it() -> void:
	var book := _book()
	await await_idle_frame()
	var hit := book.get_node("Book/Hit/Interactable") as Interactable
	var rustle := book.get_node("Hover") as AudioStreamPlayer
	Hand._set_hovered(hit)
	assert_bool(rustle.playing).is_true()
	rustle.stop()
	Hand._set_hovered(hit)  # The hand checks every frame; still on it.
	assert_bool(rustle.playing).is_false()
	Hand._set_hovered(null)
	assert_bool(rustle.playing).is_false()  # Leaving is silent.


func test_clicking_the_menu_book_thumps_its_cover_with_a_book_click() -> void:
	var book := _book()
	await await_idle_frame()
	var latch := book.get_node("Latch") as AudioStreamPlayer
	assert_str((latch.stream as AudioStreamRandomizer).get_stream(0).resource_path).contains("book_click")
	(book.get_node("Book/Hit/Interactable") as Interactable).grabbed.emit()
	assert_bool(latch.playing).is_true()
