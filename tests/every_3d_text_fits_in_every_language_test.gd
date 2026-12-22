extends GdUnitTestSuite
## The words printed in the 3D office (stencils, plates, tags, the papers rendered onto the map table and
## the farm TV) in every language game.csv has a column for (GameLocales: a new column is checked the day
## it lands). Measured with each label's real font, size and pixel size, never rendered.
## Texts with their own fit test elsewhere (they loop GameLocales too): the desk buttons, the mini tube's
## lever words, the price chalk, the PULL pennant, the launch site sign, the card titles, form lines,
## prices and share line, the reminder slip, the stamp tag, the map title blocks, the deed, letter, slips
## and declaration, the farm register tags, the war sheet and depot sheet, the farm tree. Floating tags
## with no plate (the survey's names, counts and handles, the catch combo, the vacuum's cry, the war
## timer's self-shrinking plates) only need their glyphs: the last test.

const GameLocales := preload("res://tests/game_locales.gd")

## Where 3D text lives: every scene holding a Label3D or a SubViewport (a page drawn onto a 3D surface).
const ROOTS := ["res://entities", "res://worlds"]


## One plate: `scene`, `label` (node path), `texts` (game.csv keys, or a Callable returning the shown
## strings in the current language), `box` (m: the plate's width, the text centred on it), and optionally
## `lines` (most lines a wrapped label may take; 1 if unset) and `size` (Callable text -> font size: the
## label's own fit logic).
static func _plates() -> Array[Dictionary]:
	var views: Array = FarmTv.VIEW_LABELS.values()
	var limits := func() -> Array:
		var shown := []
		for mark: String in ["$", "¶"]:
			for full: bool in [false, true]:
				shown.append(TallyMachine.limit_text(mark, 888_888_888_888_888, full))
		return shown
	var sheets: Array[Node] = []  # Set up on the first call and kept for every language after: freed by _free_held.
	var tags := func() -> Array:
		if sheets.is_empty():
			for file in DirAccess.get_files_at("res://entities/map_table/countries"):
				if file.ends_with(".tscn"):
					sheets.append(load("res://entities/map_table/countries/" + file).instantiate())
		var shown := [tr_upper("WORLD"), tr_upper("WAR"), tr_upper("DEPOT"), tr_upper(MapTable.ARCHIVE_TAG)]
		for sheet: MapSheet in sheets:
			shown.append(sheet.tag_name())
		return shown
	return [
		# The paper label on the binder's cover, 12 cm inside its steel frame.
		{scene = "res://entities/ledger/ledger.tscn", label = "Binder/Label", texts = ["LEDGER"], box = 0.11},
		# The bare map table's index card, 50 cm.
		{scene = "res://entities/map_table/map_table.tscn", label = "Filed/Tag", texts = [MapTable.ARCHIVE_TAG], box = 0.46},
		# A roll's name tag, 66 cm, the lettering shrunk for long names (MapSheet.tag_size).
		{scene = "res://entities/map_table/props/roll_core.tscn", label = "Tag/Name", texts = tags, box = 0.62, held = sheets,
				size = func(shown: String) -> int: return MapSheet.tag_size(shown)},
		# The RESURVEY button's plate beside its cap (as the desk buttons: 14.5 cm), two lines at most.
		{scene = "res://entities/map_table/props/unrest_clock.tscn", label = "Resurvey/Stencil", texts = ["RESURVEY"], box = 0.145, lines = 2},
		# The red plate on the depot's roof, 12 cm across.
		{scene = "res://entities/war/depot/depot.tscn", label = "Stencil", texts = ["PERSONNEL\nDEPOT"], box = 0.104},
		# The FILES folder's stamp, 19 cm across the folder.
		{scene = "res://entities/milestone/milestone_memo.tscn", label = "Folder/Model/Armature/Skeleton3D/Stamp/Label", texts = ["FILES"], box = 0.18},
		# The slate's board, 48 cm at the header's height.
		{scene = "res://entities/price_slate/price_slate.tscn", label = "Header", texts = ["PRICE PER CABBAGE"], box = 0.46},
		# The rocket console's face: 35 cm left of the stencil's middle, 43 right.
		{scene = "res://entities/rocket/rocket_site.tscn", label = "Console/Stencil", texts = ["LAUNCH"], box = 0.66},
		# The MAX / FULL plate under the tally and the findings counter (17.6 cm), with a long limit.
		{scene = "res://entities/tally_machine/tally_machine.tscn", label = "Limit", texts = limits, box = 0.165},
		{scene = "res://entities/tally_machine/findings_counter.tscn", label = "Limit", texts = limits, box = 0.165},
		{scene = "res://entities/tally_machine/findings_counter.tscn", label = "Full", texts = limits, box = 0.165},
		{scene = "res://entities/tally_machine/tally_machine.tscn", label = "Full", texts = limits, box = 0.165},
		# The field line's rebel screen, 42 cm across.
		{scene = "res://entities/field_line/field_line.tscn", label = "RebelScreen/Status", texts = [FieldLine.REBELS_TEXT, FieldLine.NO_REBELS_TEXT], box = 0.4},
		# The inbox tray's brass plate and the press's, each about 14 cm.
		{scene = "res://entities/upgrade_desk/upgrade_desk.tscn", label = "Tray/Plate", texts = ["REQUISITIONS"], box = 0.13},
		{scene = "res://entities/upgrade_desk/upgrade_desk.tscn", label = "Press/Plate", texts = ["APPROVALS"], box = 0.13},
		# The press's empty bed (36 cm), two lines at most.
		{scene = "res://entities/upgrade_desk/upgrade_desk.tscn", label = "Press/Ghost/Words", texts = ["PLACE FORM HERE"], box = 0.34, lines = 2},
		# The farm TV's three view keys, one size: each wrapped on its 3.8 cm plate, two lines.
		{scene = "res://entities/farm_tv/farm_tv.tscn", label = "Corner/Tv/Stencil", texts = views, box = 0.036, lines = 2},
		{scene = "res://entities/farm_tv/farm_tv.tscn", label = "Corner/Tv/Split/MapStencil", texts = views, box = 0.036, lines = 2},
		{scene = "res://entities/farm_tv/farm_tv.tscn", label = "Corner/Tv/Space/Stencil", texts = views, box = 0.036, lines = 2},
		# The fine print under the tally's $$$, the findings counter's ¶¶¶ and the chute's cabbage (brass plates
		# about 9 cm between the screws at the ends of the line), and the word on the acceptance gauge's face (14 cm across there: 7 in the gauge's own units, it is set at twice its size).
		{scene = "res://entities/tally_machine/tally_machine.tscn", label = "PlateLine", texts = ["TALLY MODEL 9  ·  DEPT. OF REVENUE"], box = 0.088},
		{scene = "res://entities/tally_machine/findings_counter.tscn", label = "PlateLine", texts = ["DEPT. OF QUALITY"], box = 0.088},
		{scene = "res://worlds/MainStoryWorld.tscn", label = "CabbageFeeder/Model/PlateLine", texts = ["DEPT. OF SUPPLY"], box = 0.082},
		# The catch tally on the chute bed, 29 cm between its walls (they cover what runs past them).
		{scene = "res://entities/catch_combo/catch_combo.tscn", label = "Intercepts", texts = func() -> Array: return [TranslationServer.translate("INTERCEPTS %d") % 128], box = 0.29},
		{scene = "res://entities/price_slate/price_slate.tscn", label = "Gauge/GaugeWord", texts = ["ACCEPTANCE"], box = 0.07},
		# The frames of the earlier games on the back wall: the brass plate on the bottom rail, about 29 cm.
		{scene = "res://worlds/components/prior_venture_frame.tscn", label = "Plate",
				texts = ["PRIOR VENTURE No. 1", "PRIOR VENTURE No. 2", "PRIOR VENTURE No. 3"], box = 0.27},
	]


## Frees what the plates' texts kept between calls (`held`).
static func _free_held(plates: Array[Dictionary]) -> void:
	for plate in plates:
		for node: Node in plate.get("held", []):
			node.free()


static func tr_upper(key: String) -> String:
	return Num.upper(TranslationServer.translate(key))


func after() -> void:
	TranslationServer.set_locale("en")


func test_every_language_in_game_csv_is_loaded_as_a_translation() -> void:
	var loaded: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations")
	for locale in GameLocales.all():
		assert_bool(loaded.has("res://ressources/translations/game.%s.translation" % locale)) \
				.override_failure_message("game.csv has a %s column, but game.%s.translation is not in the project's translations" % [locale, locale]).is_true()


func test_every_word_on_a_3d_plate_fits_its_plate_in_every_language() -> void:
	var problems := plate_problems(GameLocales.all())
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


func test_every_self_fitting_3d_word_keeps_its_scene_size_in_english_and_german() -> void:
	# FitLabel3D only shrinks for a longer translation: the English and German office looks as designed.
	var fitted := 0
	var plates := _plates()
	for plate in plates:
		var root: Node = load(plate.scene).instantiate()
		var label := root.get_node(plate.label) as FitLabel3D
		for locale: String in ["en", "de"]:
			TranslationServer.set_locale(locale)
			var texts: Array = plate.texts.call() if plate.texts is Callable else plate.texts.map(func(key: String) -> String: return TranslationServer.translate(key))
			for text: String in texts:
				if label != null and not plate.has("size"):
					fitted += 1
					assert_int(label.size_for(text)).override_failure_message("%s %s: \"%s\"" % [locale, plate.label, text.c_escape()]).is_equal(label.font_size)
		root.free()
	_free_held(plates)
	TranslationServer.set_locale("en")
	assert_int(fitted).is_greater(0)


func test_every_font_printing_in_the_3d_office_has_every_letter_of_every_language() -> void:
	var problems := font_problems(GameLocales.columns())
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


## What does not fit, for `locales`: one line per text too wide, on too many lines or missing a glyph.
static func plate_problems(locales: PackedStringArray) -> Array[String]:
	var problems: Array[String] = []
	var scenes := {}
	var plates := _plates()
	for plate in plates:
		if not scenes.has(plate.scene):
			scenes[plate.scene] = load(plate.scene).instantiate()
		var label: Label3D = scenes[plate.scene].get_node(plate.label)
		var font := _font(label)
		for locale in locales:
			TranslationServer.set_locale(locale)
			var texts: Array = plate.texts.call() if plate.texts is Callable else plate.texts.map(func(key: String) -> String: return TranslationServer.translate(key))
			for text: String in texts:
				if label is FitLabel3D and not plate.has("size"):
					label.text = text
					(label as FitLabel3D).refit()  # Its size, and whether it wraps (never inside a word without spaces).
				var size: int = plate.size.call(text) if plate.has("size") else label.font_size
				var wrap_px := label.width if label.autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0
				var lines := _lines(font, size, text, wrap_px)
				var widest: float = lines.max() * label.pixel_size
				if widest > plate.box:
					problems.append("%s %s/%s: \"%s\" is %.3f m on a %.3f m plate" % [locale, plate.scene.get_file(), plate.label, text.c_escape(), widest, plate.box])
				if wrap_px > 0.0 and lines.size() > plate.get("lines", 1):
					problems.append("%s %s/%s: \"%s\" takes %d lines (%d fit)" % [locale, plate.scene.get_file(), plate.label, text.c_escape(), lines.size(), plate.get("lines", 1)])
				var missing := _missing(font, text)
				if missing != "":
					problems.append("%s %s/%s: the font has no %s for \"%s\"" % [locale, plate.scene.get_file(), plate.label, missing, text.c_escape()])
	for root: Node in scenes.values():
		root.free()
	_free_held(plates)
	TranslationServer.set_locale("en")
	return problems


## Which fonts printing in the 3D office lack a glyph `texts_by_locale` (locale -> its texts) uses.
static func font_problems(texts_by_locale: Dictionary) -> Array[String]:
	# Any 3D surface may print any name or word the game has (site names, units, titles), so a font that
	# prints text there needs every letter, digit and punctuation mark its language's column uses (number notation, such as
	# the superscript powers of ten, is the same in every language and not checked here).
	var fonts := _fonts_in_3d()
	var problems: Array[String] = []
	var marks := RegEx.create_from_string("[\\p{L}\\p{Nd}\\p{P}]")
	for locale: String in texts_by_locale:
		var used := {}
		for text: String in texts_by_locale[locale]:
			for found in marks.search_all(text):
				used[found.get_string()] = true
		for font: Font in fonts:
			var missing := _missing(font, "".join(used.keys()))
			if missing != "":
				problems.append("%s: %s has no %s" % [locale, fonts[font], missing])
	return problems


## Each line's width (px) as `label` would set `text`: wrapped at `wrap_px` px (if > 0) between words or
## wherever the language allows a break (CJK), never inside a word. A word wider than `wrap_px` stays one line.
static func _lines(font: Font, size: int, text: String, wrap_px: float) -> Array[float]:
	var paragraph := TextParagraph.new()
	paragraph.add_string(text, font, size)
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	paragraph.width = wrap_px
	var widths: Array[float] = []
	for i in paragraph.get_line_count():
		widths.append(paragraph.get_line_width(i))
	return widths


## The characters of `text` (spaces aside) `font` has no glyph for, in its fallbacks either; "" if none.
static func _missing(font: Font, text: String) -> String:
	var missing := ""
	for c in text:
		if c.strip_edges() != "" and not font.has_char(c.unicode_at(0)) and not missing.contains(c):
			missing += c
	return missing


## The font a Label3D sets its text in: its own, or the project theme's default.
static func _font(label: Label3D) -> Font:
	return label.font if label.font != null else ThemeDB.get_project_theme().get_font(&"font", &"Label3D")


## Every font printing text in the 3D world -> where it was found: Label3Ds, the labels of pages drawn
## onto 3D surfaces (SubViewports), and the farm TV screen's own drawing.
static func _fonts_in_3d() -> Dictionary:
	var fonts := {FarmScreen.screen_font(): "the farm screen (FarmScreen.screen_font)"}
	var words := RegEx.create_from_string("[\\p{L}\\p{N}]")
	for path in _scenes_with_3d_text():
		var root: Node = load(path).instantiate()
		for label: Label3D in root.find_children("*", "Label3D", true, false):
			var font := _font(label)
			if label.text != "" and words.search(label.text) == null:
				continue  # A fixed sign (the survey's ✓ and ⚠, the slate's arrows), never a word.
			if font.resource_path != "res://assets/fonts/readout_font.tres":  # Figures only: digital_readout_test.
				fonts.get_or_add(font, "%s:%s" % [path.get_file(), root.get_path_to(label)])
		for page: SubViewport in root.find_children("*", "SubViewport", true, false):
			for text: Control in page.find_children("*", "Control", true, false):
				if text is Label or text is RichTextLabel:
					var face := &"font" if text is Label else &"normal_font"
					fonts.get_or_add(text.get_theme_font(face), "%s:%s" % [path.get_file(), root.get_path_to(text)])
		root.free()
	return fonts


static func _scenes_with_3d_text() -> Array[String]:
	var found: Array[String] = []
	var dirs: Array[String] = []
	dirs.assign(ROOTS)
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			dirs.append(dir.path_join(sub))
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".tscn"):
				var text := FileAccess.get_file_as_string(dir.path_join(file))
				if text.contains("type=\"Label3D\"") or text.contains("type=\"SubViewport\""):
					found.append(dir.path_join(file))
	return found
