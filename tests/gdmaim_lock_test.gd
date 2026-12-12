extends GdUnitTestSuite
## GDMaim (the export obfuscator) renames identifiers but never strings. Every name the game also
## reads as a string must stay as written, or the release build breaks while the editor works:
## save fields and class names (`save.get(stat)`, the keys and script_class in the save file), dictionary keys (`node.mul`
## vs `.get("needs")`) and members named in strings (`tween_property(self, "_open")`).
## Those names live in GDMaim's ignore list; this suite keeps it complete.

const _GdmaimSettings := preload("res://addons/gdmaim/settings.gd")
const _SymbolTable := preload("res://addons/gdmaim/obfuscator/symbol_table.gd")
const _ResourceObfuscator := preload("res://addons/gdmaim/obfuscator/resource/resource_obfuscator.gd")
const _GdmaimLogger := preload("res://addons/gdmaim/logger.gd")
const SOURCE_DIRS := ["res://entities", "res://globalScripts", "res://ui", "res://worlds",
		"res://ressources"]
const IGNORE_LIST := "res://addons/gdmaim/user/ignore_tokens.txt"
const GDMAIM_CONFIG := "res://.gdmaim/export.cfg"
## Members named in a string: tweens (also "member:sub"), method/signal checks, string
## get/set/call/connect, group and propagated calls, Callables.
const NAMED_IN_STRING := [
	"tween_property\\([^,]+,\\s*[&^]?\"(\\w+)[\":]",
	"(?:has_method|has_signal|emit_signal|callv|get_indexed|set_indexed|propagate_call)\\(\\s*[&^]?\"(\\w+)[\":]",
	"\\.(?:get|set|call|call_deferred|set_deferred|connect)\\(\\s*&?\"(\\w+)\"",
	"call_group(?:_flags)?\\([^,]+,\\s*(?:[^,]+,\\s*)?&?\"(\\w+)\"",
	"Callable\\([^,]+,\\s*&?\"(\\w+)\"",
	# A string subscript (`fleet["t"]`, `boosts["combo"]`): the key must match the literal's renamed one.
	# Only after a name, `)` or `]`, so a one-string array literal (`["big_ideas"]`) is not a subscript.
	"[\\w\\)\\]]\\[&?\"(\\w+)\"\\]",
]


func test_every_name_the_game_reads_as_a_string_is_kept_by_the_obfuscator() -> void:
	var locked := locked_names()
	var missing: Array[String] = []
	for key in required_names():
		if not locked.has(key):
			missing.append(key)
	missing.sort()
	assert_array(missing).override_failure_message(
			"Add these to %s (one per line):\n%s" % [IGNORE_LIST, "\n".join(missing)]).is_empty()


## Every scene connection goes through GDMaim's scene pass, which renames a connection's signal and
## method to match the renamed scripts. It once renamed `refuse` inside signal="refused" (the first match
## in the line) and left method="refuse" as written: CoinPile.refused never reached TallyMachine.refuse.
func test_every_scene_connection_gets_its_own_signal_and_method_renamed_and_nothing_else() -> void:
	var locked := locked_names()
	var lines := connection_lines()
	lines.append('[connection signal="refused" from="refuse" to="Refuse" method="refuse"]')
	var settings := _GdmaimSettings.new(false)
	var table := _SymbolTable.new(settings)
	var obfuscated := func(word: String) -> String: return word if locked.has(word) else "__%s__" % word
	var attribute := RegEx.create_from_string(r'(signal|method)="([^"]*)"')
	var expected: Array[String] = []
	for line in lines:
		var want := line
		for hit in attribute.search_all(line):
			var word := hit.get_string(2)
			table.create_global_symbol(word)
			table.rename_symbol(table.find_global_symbol(word), obfuscated.call(word))
			want = want.replace(hit.get_string(), '%s="%s"' % [hit.get_string(1), obfuscated.call(word)])
		expected.append(want)
	_GdmaimLogger.swap(self)
	var pass_ := _ResourceObfuscator.new("res://connections.tscn")
	pass_.run("\n".join(lines), table)
	_GdmaimLogger.logs.erase(self)
	var wrong: Array[String] = []
	var got := pass_.get_data().strip_edges().split("\n")
	for i in lines.size():
		if got[i] != expected[i]:
			wrong.append("%s\n  became %s" % [lines[i], got[i]])
	assert_array(wrong).override_failure_message("Wrongly renamed:\n" + "\n".join(wrong)).is_empty()


## Each of these broke the release build once, while the editor and every test still worked.
func test_the_obfuscator_keeps_what_the_release_build_needs() -> void:
	var config := ConfigFile.new()
	assert_int(config.load(GDMAIM_CONFIG)).is_equal(OK)
	# Reads the ignore list above.
	assert_bool(config.get_value("exclude_files_category", "custom_tokens_enabled", false)).is_true()
	# Keeps @export: only exported fields are written, so without it the save file comes out empty.
	assert_bool(config.get_value("post_process", "strip_editor_annotations", true)).is_false()
	# Keeps static typing: stripping it writes code that no longer parses.
	assert_bool(config.get_value("post_process", "strip_static_typing", true)).is_false()
	# Text, not binary: binary scenes lose material overrides on nodes inside instanced models.
	assert_int(config.get_value("post_process", "export_mode", 2)).is_equal(0)
	# Keeps declaration order: shuffled, SaveManager's `save_path` was initialized before the
	# `report_files` it reads, so the demo and full builds of 2026-12-12 never wrote a save.
	assert_bool(config.get_value("obfuscator", "shuffle_top_level", true)).is_false()
	# A private seed: with seed 0 anyone with the public addon can hash likely names back.
	assert_int(config.get_value("id", "seed", 0)).is_not_equal(0)


## Our patch in the addon: an editor started before a settings change must not export with the old ones.
func test_every_export_rereads_the_obfuscator_settings() -> void:
	var source := FileAccess.get_file_as_string("res://addons/gdmaim/export_plugin.gd")
	assert_str(source).contains("settings.initialize_settings(true)\n\tsettings.deserialize()")


func test_a_method_called_through_a_group_or_a_tween_sub_path_counts_as_named_in_a_string() -> void:
	var found: Array[String] = []
	for pattern in NAMED_IN_STRING:
		for hit in RegEx.create_from_string(pattern).search_all(
				'get_tree().call_group(&"combo", &"caught", at)\ntween_property(self, "_open:x", 1.0, 0.2)\nCallable(self, "_on_hit")'
				+ '\ntween_property(x, ^"_pan", 1.0, 0.2)'):
			found.append(hit.get_string(1))
	assert_array(found).contains(["caught", "_open", "_on_hit", "_pan"])


func test_a_string_subscript_counts_as_named_in_a_string_but_a_one_string_array_does_not() -> void:
	var found: Array[String] = []
	for pattern in NAMED_IN_STRING:
		for hit in RegEx.create_from_string(pattern).search_all(
				'var t = fleet["t"]\nboosts[&"combo"] = 2\nlist()["x"]\nneeds = ["big_ideas"]\nfoo(["a"])'):
			found.append(hit.get_string(1))
	assert_array(found).contains_exactly_in_any_order(["t", "combo", "x"])


func test_a_rich_text_effects_tag_name_is_kept_by_the_obfuscator() -> void:
	assert_array(engine_reads(_script("extends RichTextEffect\nvar bbcode := \"x\""))).contains_exactly(["bbcode"])
	assert_array(engine_reads(_script("extends TremorEffect"))).contains_exactly(["bbcode"])  # A subclass.
	assert_array(engine_reads(_script("extends Node\nvar bbcode := \"x\""))).is_empty()
	assert_array(required_names()).contains(["bbcode"])  # The boss card's TremorEffect.


func _script(source: String) -> GDScript:
	var script := GDScript.new()
	script.source_code = source
	script.reload()
	return script


func test_dictionary_keys_are_found_in_both_spellings_and_only_inside_braces() -> void:
	var keys := dictionary_keys('var x = 1\nconst A := {id = "a", "body": "x = 2", n = {flag = true}}\n'
			+ '# {commented = 1}\nfunc f(a, b = 2) -> void:\n\tpass\n')
	assert_array(keys).contains_exactly_in_any_order(["id", "body", "n", "flag"])


## A script class named in a string (find_children's type, is_class) is renamed in the export while the
## string is not: such lookups never match there. Use `is` instead.
const CLASS_IN_STRING := r'(?:find_children\([^,]+,\s*|is_class\(\s*|get_class\(\)\s*==\s*)&?"(\w+)"'


func test_no_script_class_is_looked_up_by_its_name_in_a_string() -> void:
	var classes := {}
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		classes[entry["class"]] = true
	var scripts: Array[String] = []
	for dir in SOURCE_DIRS:
		collect_scripts(dir, scripts)
	var found: Array[String] = []
	for path in scripts:
		for hit in RegEx.create_from_string(CLASS_IN_STRING).search_all(FileAccess.get_file_as_string(path)):
			if classes.has(hit.get_string(1)):
				found.append("%s: %s" % [path, hit.get_string(1)])
	assert_array(found).is_empty()


func test_a_class_name_given_to_find_children_or_is_class_counts_as_a_string_lookup() -> void:
	var found: Array[String] = []
	for hit in RegEx.create_from_string(CLASS_IN_STRING).search_all(
			'root.find_children("*", "Manager", true, false)\nnode.is_class(&"Cabbage")\nnode.get_class() == "Hand"'):
		found.append(hit.get_string(1))
	assert_array(found).contains_exactly(["Manager", "Cabbage", "Hand"])


## A member's name held as a string in a const (`{&"coins": &"pending_coins"}`, then
## `SaveManager.get(PENDING[field])`) counts when the same script or an autoload declares that member.
func test_a_member_name_held_in_a_const_counts_as_named_in_a_string() -> void:
	var source := 'var pending_coins := 1\nconst PENDING := {&"coins": "pending_coins",\n\t"x": [&"other"]}\n' \
			+ 'const LABEL := "plain"\nfunc f() -> void:\n\tvar local := 2\n\tg(&"loose")\n'
	assert_array(held_names(source)).contains_exactly_in_any_order(["coins", "pending_coins", "x", "other", "plain"])
	assert_array(declared_names(source)).contains_exactly_in_any_order(["pending_coins", "f"])


static func locked_names() -> Dictionary:
	var locked := {}
	for line in FileAccess.get_file_as_string(IGNORE_LIST).split("\n"):
		if not line.strip_edges().is_empty() and not line.begins_with("#"):
			locked[line.strip_edges()] = true
	return locked


## Every `[connection …]` line of every scene in the game.
static func connection_lines() -> Array[String]:
	var scenes: Array[String] = []
	for dir in SOURCE_DIRS:
		collect_files(dir, ".tscn", scenes)
	var out: Array[String] = []
	for path in scenes:
		for line in FileAccess.get_file_as_string(path).split("\n"):
			if line.begins_with('[connection signal="'):
				out.append(line.strip_edges())
	return out


## Names written as strings in const initializers.
static func held_names(source: String) -> Array[String]:
	var out: Array[String] = []
	var literal := RegEx.create_from_string(r'&?"(\w+)"')
	for hit in RegEx.create_from_string(r'(?m)^\s*(?:static\s+)?const\s+\w+[^=\n]*=').search_all(source):
		var depth := 0
		var i := hit.get_end()
		while i < source.length() and not (depth == 0 and source[i] == "\n"):
			if source[i] in "([{":
				depth += 1
			elif source[i] in ")]}":
				depth -= 1
			i += 1
		for found in literal.search_all(source.substr(hit.get_end(), i - hit.get_end())):
			out.append(found.get_string(1))
	return out


## Members a script declares at its top level: vars, funcs, signals (what get/set/call/connect reach).
static func declared_names(source: String) -> Array[String]:
	var out: Array[String] = []
	for hit in RegEx.create_from_string(
			r'(?m)^(?:@\w+(?:\([^)\n]*\))?\s+)*(?:static\s+)?(?:var|func|signal)\s+(\w+)').search_all(source):
		out.append(hit.get_string(1))
	return out


## The source of every autoload's script (SaveManager, Hand, ...): their members are reached from anywhere.
static func autoload_sources() -> Array[String]:
	var out: Array[String] = []
	var root := (Engine.get_main_loop() as SceneTree).root
	for property in ProjectSettings.get_property_list():
		var key: String = property.name
		if key.begins_with("autoload/"):
			var node := root.get_node_or_null(key.trim_prefix("autoload/"))
			if node != null and node.get_script() != null:
				out.append((node.get_script() as Script).source_code)
	return out


static func required_names() -> Array[String]:
	var names := {}
	for resource: Resource in [SaveGame.new(), SettingsResource.new()]:
		names[(resource.get_script() as Script).get_global_name()] = true  # The file header's script_class.
		for property in resource.get_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				names[property.name] = true
	var patterns: Array[RegEx] = []
	for pattern in NAMED_IN_STRING:
		patterns.append(RegEx.create_from_string(pattern))
	var scripts: Array[String] = []
	for dir in SOURCE_DIRS:
		collect_scripts(dir, scripts)
	var shared := {}
	for source in autoload_sources():
		for key in declared_names(source):
			shared[key] = true
	for path in scripts:
		var source := FileAccess.get_file_as_string(path)
		var own := declared_names(source)
		for key in held_names(source):
			if shared.has(key) or own.has(key):
				names[key] = true
		for key in engine_reads(load(path) as Script):
			names[key] = true
		for key in dictionary_keys(source):
			names[key] = true
		for regex in patterns:
			for found in regex.search_all(source):
				names[found.get_string(1)] = true
	var out: Array[String] = []
	out.assign(names.keys())
	return out


## Script members the engine itself reads by name: a RichTextEffect's tag is its `bbcode` var (renamed,
## the label no longer knows the tag and prints it raw: the boss card's [tremor] in the 2026-12 build).
## By the script's native base, so a one-line `class_name X extends RichTextEffect` and a subclass count.
static func engine_reads(script: Script) -> Array[String]:
	var out: Array[String] = []
	if script != null and ClassDB.is_parent_class(script.get_instance_base_type(), &"RichTextEffect"):
		out.append("bbcode")
	return out


## Keys of dictionary literals, `{key = …}` and `{"key": …}`, skipping comments and strings.
static func dictionary_keys(source: String) -> Array[String]:
	var keys: Array[String] = []
	var depth := 0
	var i := 0
	while i < source.length():
		var c := source[i]
		if c == "#":
			i = source.find("\n", i)
			if i < 0:
				break
		elif c == "\"" or c == "'":
			var end := source.find(c, i + 1)
			while end > 0 and source[end - 1] == "\\":
				end = source.find(c, end + 1)
			var next := end + 1
			while next < source.length() and source[next] == " ":
				next += 1
			if depth > 0 and source[next] == ":" and source[next + 1] != "=":
				keys.append(source.substr(i + 1, end - i - 1))
			i = end
		elif c == "{":
			depth += 1
		elif c == "}":
			depth -= 1
		elif depth > 0 and c == "=" and source[i + 1] != "=" and not source[i - 1] in ["=", ":", "<", ">", "!", "+", "-", "*", "/"]:
			var stop := i
			while source[stop - 1] == " ":
				stop -= 1
			var start := stop
			while start > 0 and (source[start - 1] == "_" or source[start - 1].is_valid_identifier() or source[start - 1].is_valid_int()):
				start -= 1
			if start < stop:
				keys.append(source.substr(start, stop - start))
		i += 1
	return keys


static func collect_scripts(dir: String, into: Array[String]) -> void:
	collect_files(dir, ".gd", into)


static func collect_files(dir: String, extension: String, into: Array[String]) -> void:
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(extension):
			into.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		collect_files(dir.path_join(sub), extension, into)


## Time's date dictionaries are read by key. `d.hour` is a dot read, and GDMaim renames `hour` because it is
## also a name in game code: the release FILES then showed "FILED %04d-%02d-%02d, %02d:%02d" unformatted.
const TIME_DICT := r'var (\w+)\s*:?=\s*Time\.get_\w*dict\w*\('


func test_time_date_dictionaries_are_read_by_string_key_never_with_a_dot() -> void:
	var scripts: Array[String] = []
	for dir in SOURCE_DIRS:
		collect_scripts(dir, scripts)
	var found: Array[String] = []
	for path in scripts:
		var source := FileAccess.get_file_as_string(path)
		for hit in RegEx.create_from_string(TIME_DICT).search_all(source):
			var dot := RegEx.create_from_string(r'\b%s\.(year|month|day|weekday|hour|minute|second|dst)\b' % hit.get_string(1))
			for read in dot.search_all(source):
				found.append("%s: %s" % [path, read.get_string()])
	assert_array(found).is_empty()


func test_a_dot_read_of_a_time_date_dictionary_is_caught() -> void:
	var source := 'var d := Time.get_datetime_dict_from_unix_time(0)\nreturn d.hour'
	var hit := RegEx.create_from_string(TIME_DICT).search(source)
	assert_str(hit.get_string(1)).is_equal("d")
	assert_bool(RegEx.create_from_string(r'\bd\.(hour)\b').search(source) != null).is_true()
