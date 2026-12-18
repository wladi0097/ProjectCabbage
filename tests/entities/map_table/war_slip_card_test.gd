extends GdUnitTestSuite


func _ink(scene: Node, path: String) -> Color:
	return (scene.get_node(path) as Label).get_theme_color(&"font_color")


func test_the_new_structure_hover_card_is_printed_on_the_slips_map_paper() -> void:
	var slip: Node = auto_free((load("res://entities/map_table/war_debut_slip.tscn") as PackedScene).instantiate())
	var card: WarSlipCard = auto_free((load("res://entities/map_table/war_slip_card.tscn") as PackedScene).instantiate())
	var paper := card.get_theme_stylebox(&"panel") as StyleBoxFlat
	assert_object(paper.bg_color).is_equal((slip.get_node("Page/Form/Paper") as ColorRect).color)
	var frame := (card.get_node("Frame") as Control).get_theme_stylebox(&"panel") as StyleBoxFlat
	var slip_frame := (slip.get_node("Page/Form/Frame") as Control).get_theme_stylebox(&"panel") as StyleBoxFlat
	assert_object(frame.border_color).is_equal(slip_frame.border_color)
	for label: String in ["FormLine", "Title", "Line", "Body", "Foot"]:
		assert_object(_ink(card, "Frame/Rows/" + label)).is_equal(_ink(slip, "Page/Form/" + label))


func test_the_new_structure_hover_card_reads_like_the_slip_then_says_what_the_building_does() -> void:
	var card: WarSlipCard = auto_free((load("res://entities/map_table/war_slip_card.tscn") as PackedScene).instantiate())
	add_child(card)
	card.show_structure("mortar")
	assert_array(Array(card.words())).is_equal(["NEW STRUCTURE ON SITE", "MASS MAILING UNIT",
			WarSlip.STRUCTURES.mortar[1], WarSlip.STRUCTURES.mortar[2], "Removed at START."])
