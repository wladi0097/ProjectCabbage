extends RefCounted
## The player's signatures: every boss report signed is kept as a transparent PNG, its ink strokes
## only, in DIR as "<report id>.png" (signing the same report again overwrites it). The end card's
## credits show them all (paths(), oldest first), each boss note in the FILES its own (texture()).
## A new game clears them (clear(): SaveManager), as it clears the save's boss notes.

## Where the PNGs go. Tests point it at a temp folder.
static var dir := "user://signatures"
## Pixels per paper px, the pen's width in paper px (the report's 2.5), the margin round the ink.
const SCALE := 2.0
const PEN := 2.5
const PAD := 4.0
## The ink's colour in the file: the report's pen.
const INK := Color(0.1, 0.12, 0.2)


## Draws `strokes` (paper px, BossReport._strokes) onto a transparent image cropped round the ink,
## SCALE px per paper px; null without any ink.
static func render(strokes: Array[PackedVector2Array]) -> Image:
	var bounds := Rect2()
	var any := false
	for stroke in strokes:
		for p in stroke:
			bounds = bounds.expand(p) if any else Rect2(p, Vector2.ZERO)
			any = true
	if not any:
		return null
	bounds = bounds.grow(PAD + PEN)
	var w := ceili(bounds.size.x * SCALE)
	var h := ceili(bounds.size.y * SCALE)
	var data := PackedByteArray()
	data.resize(w * h * 4)
	var r := PEN * SCALE * 0.5
	for stroke in strokes:
		for i in stroke.size():
			# Each segment (a lone point is a dot) fills the pixels near it, antialiased by distance.
			var a := (stroke[i] - bounds.position) * SCALE
			var b := (stroke[maxi(i - 1, 0)] - bounds.position) * SCALE
			var box := Rect2(a, Vector2.ZERO).expand(b).grow(r + 1.0)
			for y in range(maxi(floori(box.position.y), 0), mini(ceili(box.end.y), h)):
				for x in range(maxi(floori(box.position.x), 0), mini(ceili(box.end.x), w)):
					var px := Vector2(x + 0.5, y + 0.5)
					var d := px.distance_to(Geometry2D.get_closest_point_to_segment(px, a, b))
					var alpha := int(clampf(r + 0.5 - d, 0.0, 1.0) * 255.0)
					var at := (y * w + x) * 4
					if alpha > data[at + 3]:
						data[at] = INK.r8
						data[at + 1] = INK.g8
						data[at + 2] = INK.b8
						data[at + 3] = alpha
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)


## Saves report `id`'s signature (`strokes`) as DIR/<id>.png, over any earlier one. Quiet on failure.
static func save(id: String, strokes: Array[PackedVector2Array]) -> void:
	var image := render(strokes)
	if image == null or id.is_empty() or DirAccess.make_dir_recursive_absolute(dir) != OK:
		return
	image.save_png(dir.path_join(id + ".png"))


## Loaded signatures by path: [file's modified time, texture]. A file signed again (newer time) is read anew.
static var _textures := {}


## Report `id`'s saved signature as a texture, or null if it was never signed (or the file is gone).
## Cached: an unchanged file is read once.
static func texture(id: String) -> Texture2D:
	var path := dir.path_join(id + ".png")
	if id.is_empty() or not FileAccess.file_exists(path):
		return null
	var time := FileAccess.get_modified_time(path)
	var hit: Array = _textures.get(path, [])
	if hit.is_empty() or hit[0] != time:
		var image := Image.load_from_file(path)
		hit = [time, null if image == null or image.is_empty() else ImageTexture.create_from_image(image)]
		_textures[path] = hit
	return hit[1]


## Every saved signature's path, oldest first (the order they were signed).
static func paths() -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == "png":
			out.append(dir.path_join(file))
	var sorted := Array(out)
	sorted.sort_custom(func(a: String, b: String) -> bool:
		var ta := FileAccess.get_modified_time(a)
		var tb := FileAccess.get_modified_time(b)
		return ta < tb or (ta == tb and a < b))
	return PackedStringArray(sorted)


## Deletes every saved signature (a new game: the old run's don't reach its ending).
static func clear() -> void:
	for path in paths():
		DirAccess.remove_absolute(path)
