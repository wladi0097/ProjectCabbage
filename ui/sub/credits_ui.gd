extends Control

signal exited

# credits.txt is the single source: "#" lines open a section, blank lines split
# entries, the line before the first section is the game title. A "[logo] <path>" line is an image
# (the studio's logo), shown by both credit screens.
const CREDITS_PATH := "res://credits.txt"
const LOGO_MARK := "[logo]"
## About how many characters of a credit line fit on one row of a column before it wraps, and how many
## times as many fit in the smaller fine print.
const CHARS_PER_ROW := 30
const FINE_PRINT_FITS := 1.33
## The logo on this page: its height (px) and its colour (the logo is white: in ink on the paper).
const LOGO_HEIGHT := 96.0
const LOGO_INK := Color(0.13, 0.15, 0.14)
## Between the rows of one wrapped line (px): closer than two credit lines, so it reads as one credit.
const WRAP_SPACING := -4

## The page's columns (in the scene); the sections fill them in reading order and the page scrolls
## when they are taller than the screen.
@onready var sections_box: Container = %Sections


static func parse(text: String) -> Dictionary:
	var title := ""
	var sections: Array[Dictionary] = []
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("#"):
			sections.append({"name": line.lstrip("#- ").strip_edges(), "entries": []})
		elif sections.is_empty():
			if title.is_empty():
				title = line
		elif line.is_empty():
			sections[-1].entries.append(PackedStringArray())
		else:
			var entries: Array = sections[-1].entries
			if entries.is_empty():
				entries.append(PackedStringArray())
			entries[-1].append(line)
	for section in sections:
		section.entries = section.entries.filter(func(entry): return !entry.is_empty())
	return {"title": title, "sections": sections}


## The image a "[logo] <path>" line shows, or "" for a text line.
static func image_of(line: String) -> String:
	return line.trim_prefix(LOGO_MARK).strip_edges() if line.begins_with(LOGO_MARK) else ""


## Which of `count` columns each section goes in: in reading order, the tallest column as short as it
## can be (a long line counts the rows it wraps to), and no column empty while sections are left for it.
static func columns_of(sections: Array[Dictionary], count: int) -> PackedInt32Array:
	var rows := PackedInt32Array()
	for section in sections:
		var weight := 2  # The heading and the gap under the section.
		for entry: PackedStringArray in section.entries:
			for line in entry:
				weight += 3 if not image_of(line).is_empty() else ceili(line.length() / (CHARS_PER_ROW * (FINE_PRINT_FITS if is_fine_print(line) else 1.0)))
		rows.append(weight)
	var tallest := 0
	for weight in rows:
		tallest = maxi(tallest, weight)
	while _columns_needed(rows, tallest) > count:
		tallest += 1
	var columns := PackedInt32Array()
	var column := 0
	var filled := 0
	for i in rows.size():
		var left := rows.size() - i
		if filled > 0 and (filled + rows[i] > tallest or left <= count - 1 - column):
			column += 1
			filled = 0
		filled += rows[i]
		columns.append(column)
	return columns


## How many columns `rows` fill, in order, when no column may be taller than `tallest`.
static func _columns_needed(rows: PackedInt32Array, tallest: int) -> int:
	var needed := 1
	var filled := 0
	for weight in rows:
		if filled > 0 and filled + weight > tallest:
			needed += 1
			filled = 0
		filled += weight
	return needed


static func is_fine_print(line: String) -> bool:
	return line.begins_with("Licensed") || line.begins_with("http") || line.contains("are trademarks of")


func _ready() -> void:
	var credits := parse(FileAccess.get_file_as_string(CREDITS_PATH))
	%GameTitle.text = credits.title
	var columns := sections_box.get_children()
	var column_of := columns_of(credits.sections, columns.size())
	for i in credits.sections.size():
		columns[column_of[i]].add_child(_section(i + 1, credits.sections[i]))


func _unhandled_input(event: InputEvent) -> void:
	if visible && event.is_action_pressed("ui_cancel"):
		go_back()
		get_viewport().set_input_as_handled()


func enable() -> void:
	show()


func go_back() -> void:
	if !visible:
		return
	hide()
	exited.emit()


func _section(number: int, section: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var heading := Label.new()
	heading.theme_type_variation = &"FormLabel"
	heading.text = "§%02d  %s" % [number, section.name.to_upper()]
	box.add_child(heading)
	for entry in section.entries:
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", 0)
		for line in entry:
			lines.add_child(_line(line))
		box.add_child(lines)
	return box


func _line(text: String) -> Control:
	if not image_of(text).is_empty():
		var logo := TextureRect.new()
		logo.texture = load(image_of(text))
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		logo.custom_minimum_size = Vector2(LOGO_HEIGHT, LOGO_HEIGHT)
		logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		logo.self_modulate = LOGO_INK
		return logo
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_constant_override("line_spacing", WRAP_SPACING)
	if is_fine_print(text):
		label.theme_type_variation = &"NoteLabel"
	else:
		label.add_theme_font_size_override("font_size", 18)
	return label
