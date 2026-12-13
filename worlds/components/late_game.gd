class_name LateGame
extends Node
## The full game's later chapters on the desk: the farm TV, the map table (its maps, the countries,
## the war), the field line, the telescope (the survey, the launch site, the head office), the final
## directive and the ending (the cabbage gun, the boss's cards, the end card). They all live in SCENE
## (full/, Demo.FULL_ONLY: the demo export ships none of their files), which this node places in the
## world once the world is ready, in the full game only. In the demo, or a demo whose feature tag was
## patched away (SCENE is not in its .pck), the world simply has none of them.
## Placing keeps the world as it was when they sat in MainStoryWorld.tscn: SCENE's Desk nodes go right
## after this node, its Camera node (the gun) under the camera, its End nodes last; each stays a direct
## child of the world (the ending finds its stations beside it) and is owned by it. SCENE wires its own
## nodes; this node hands it the world's (the radio, the room tone, the environment, the FILES folder)
## and gives the memo and the boss report the telescope.
## Chapter-1 code never names the late classes: it reads what they publish here (away, at_war) and
## asks their rules through `rules`, null when they are not there (the callers then answer as chapter
## 1 does: no farm, no survey, no war).

const Demo := preload("res://globalScripts/demo.gd")
const SCENE := "res://full/late_game.tscn"
## The late scripts chapter-1 code asks (rules).
const SURVEY_GATE := "res://entities/telescope/survey_gate.gd"
const FARM_SCREEN := "res://entities/farm_screen/farm_screen.gd"
const WAR_RULES := "res://entities/war/war_rules.gd"
const WORLD_REGISTER := "res://entities/map_table/world_register.gd"
## The ending's leaf burst and leaf skin (Convertible).
const LEAF_BURST := "res://entities/cabbage_gun/leaf_burst.tscn"
const LEAF := "res://entities/cabbage_gun/cabbage_leaf.tres"

## The camera is off the desk: at the farm TV, the map table or an ending view, or on its way there
## or back (FarmTv.away). The pull tab, the refusal slips and the combo wait meanwhile.
static var away := false
## A war is on (WarSheet.at_war): the manager is on hold, the radio plays the war.
static var at_war := false

## What `rules` has loaded, by path (it is asked every frame).
static var _loaded := {}

@export var camera: Camera3D
@export var radio: Node3D
@export var ambience: AudioStreamPlayer
@export var environment: WorldEnvironment
@export var files_folder: Node3D
## Given the telescope (their `telescope`): they wait while it is looked through.
@export var memo: CanvasLayer
@export var report: BossReport

var _placed := false


## The full game's file at `path` (a script, a scene), loaded; null in the demo or when it is missing.
static func rules(path: String) -> Variant:
	if Demo.active():
		return null
	if not _loaded.has(path):
		if not ResourceLoader.exists(path):
			return null
		_loaded[path] = load(path)
	return _loaded[path]


## SurveyGate for a card or tree node `entry`: the survey count it waits for ("" for none), whether
## `save` meets it, its "PLANETS: 3/5" text, its line ({text, icon, met}; {} for none) and the box a
## line starts with. Without the survey (the demo) nothing waits for a count.
static func gate_unit(entry: Dictionary) -> String:
	var gate: Variant = rules(SURVEY_GATE)
	return "" if gate == null else gate.unit_of(entry)


static func gate_met(entry: Dictionary, save: SaveGame) -> bool:
	var gate: Variant = rules(SURVEY_GATE)
	return gate == null or gate.met(entry, save)


static func gate_text(entry: Dictionary, save: SaveGame) -> String:
	var gate: Variant = rules(SURVEY_GATE)
	return "" if gate == null else gate.text(entry, save)


static func gate_line(entry: Dictionary, save: SaveGame) -> Dictionary:
	var gate: Variant = rules(SURVEY_GATE)
	return {} if gate == null else gate.line(entry, save)


static func gate_box(is_met: bool) -> Texture2D:
	var gate: Variant = rules(SURVEY_GATE)
	return null if gate == null else gate.box(is_met)


## FarmScreen.feeds: the farm has seeds or crops for the desk in `save` (never without the farm).
static func farm_feeds(save: SaveGame) -> bool:
	var farm: Variant = rules(FARM_SCREEN)
	return farm != null and farm.feeds(save)


func _ready() -> void:
	if not _placed:
		get_parent().ready.connect(place, CONNECT_ONE_SHOT)  # The world takes children only once ready.


## Places SCENE's nodes in the world, once (nothing in the demo). Returns whether they are there.
## Tests place them before the world enters the tree, as the scene once held them.
func place() -> bool:
	if _placed:
		return true
	var scene: PackedScene = rules(SCENE)
	if scene == null:
		return false
	_placed = true
	var late := scene.instantiate()
	var ending: Node = late.get_node("End/Ending")
	ending.radio = radio
	ending.ambience = ambience
	ending.files_folder = files_folder
	var directive: Node = late.get_node("Desk/FinalDirective")
	directive.environment = environment
	# SCENE's own nodes (not those inside the scenes it instances) become the world's, as they were in
	# MainStoryWorld.tscn. Unowned while moving (an owner left behind is inconsistent), and kept by id:
	# a node may free itself as it enters the world (the launch site's rocket placeholder).
	var owned: Array[int] = []
	for node in late.find_children("*", "", true, true):
		if node.owner == late:
			owned.append(node.get_instance_id())
			node.owner = null
	var world := get_parent()
	var at := get_index() + 1
	for node in late.get_node("Desk").get_children():
		node.reparent(world, false)
		world.move_child(node, at)
		at += 1
	for node in late.get_node("Camera").get_children():
		node.reparent(camera, false)
	for node in late.get_node("End").get_children():
		node.reparent(world, false)
	for id in owned:
		var node := instance_from_id(id) as Node
		if node != null and world.is_ancestor_of(node):
			node.owner = world
	late.free()
	var telescope: Node3D = world.get_node("Telescope")
	memo.telescope = telescope
	report.telescope = telescope
	return true
