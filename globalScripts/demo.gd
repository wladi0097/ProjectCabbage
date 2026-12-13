extends RefCounted
## The demo build, in one place. The demo is the full game's chapter 1 with the full game's pacing,
## prices and upgrades (no numbers of its own): it ends when the family farm card is stamped (`over`,
## BossReport's demo_end paper; DONE there quits, LITTLE MORE, PLEASE plays on: extra,
## chapter 1's leftover forms only, UpgradeDesk.next_cards).
## The demo is the "demo" export preset (feature tag `demo`, export_presets.cfg); in the editor the
## project setting game/demo turns it on. The demo export also leaves out every file matching
## FULL_ONLY (exclude_filter), so the later chapters are not in the demo's .pck at all: a demo whose
## feature tag is patched away runs as a full game without them (LateGame places nothing).
## `python tools/pace.py demo` prints when the demo ends.

## Full-game-only files, left out of the demo export: its exclude_filter (export_presets.cfg) holds
## each of these patterns (String.matchn on the path without res://, as the export matches them).
## The later chapters as a whole: their desk pieces (full/late_game.tscn, which only the full game
## places: LateGame) with every scene, script, model, texture and map they bring (the farm TV and the
## farm, the map table, the countries and the war, the field line, the telescope with the survey, the
## launch site, the rocket and the head office, the final directive, the ending with the cabbage gun,
## the boss's cards and the end card), and the chapter starts. Nothing the demo ships may reference
## one of these files (demo_test checks the scenes, resources, preloads, class names and paths in its
## scripts); chapter-1 code reaches them only through LateGame, which finds none in the demo.
const FULL_ONLY: Array[String] = [
	"full/*",
	"ressources/save/chapter_starts/*",
	"entities/farm_tv/*", "entities/farm_screen/*", "entities/farm_tree/*", "entities/field_line/*",
	"worlds/components/field_exchange*",
	"entities/map_table/*", "entities/war/*",
	"entities/telescope/*", "entities/rocket/*",
	"entities/ending/*", "entities/cabbage_gun/*", "ui/elements/boss_card/*", "ui/sub/end_card*",
	"assets/meshes/Props/farm_tv*", "assets/meshes/Props/tv_remote*", "assets/meshes/Machines/field_line*",
	"assets/sprites/farm/*",
	"assets/meshes/Props/map_*", "assets/sprites/maps/*", "assets/textures/map_parcels/*",
	"assets/meshes/War/*", "assets/meshes/Army/*", "assets/audio/music/war/*",
	"assets/meshes/Props/telescope_*", "assets/meshes/Telescope/*", "assets/materials/telescope/*",
	"assets/sprites/survey/*", "assets/textures/head_office/*",
	"assets/meshes/Rocket/*", "assets/textures/rocket_skin/*",
	"assets/meshes/Props/cabbage_gun*",
	# Their own sounds, shaders and icons (the field line's relay clicks stay: the upgrade tree uses them).
	"assets/audio/effects/war_*", "assets/audio/effects/head_office_*", "assets/audio/effects/telescope_*",
	"assets/audio/effects/ending_*", "assets/audio/effects/field_line_hang_up*", "assets/audio/effects/field_line_lift*",
	"assets/audio/effects/field_line_open*", "assets/audio/effects/field_line_stir*", "assets/audio/voice/launch_countdown*",
	"assets/shaders/telescope_*", "assets/shaders/galaxy_*", "assets/shaders/survey_*", "assets/shaders/country_spread*",
	"assets/sprites/icons/galaxy_icon*", "assets/sprites/icons/survey_tab_icon*", "assets/sprites/icons/universe_tab_icon*",
]


static func active() -> bool:
	return OS.has_feature("demo") or ProjectSettings.get_setting("game/demo", false)


## LITTLE MORE, PLEASE was chosen on the end paper: the demo goes on past the farm this session (the
## paper asks again on the next launch). Stamping the farm card clears it.
static var extra := false


## Whether the demo is over in `save`: the demo build, the family farm (SaveGame.DESK_CARD) bought and no extra play on.
static func over(save: SaveGame) -> bool:
	return active() and save.stamped.has(SaveGame.DESK_CARD) and not (extra and extra_allowed(save))


## Whether the end paper still offers LITTLE MORE, PLEASE in `save`: while chapter 1 has a form left
## to stamp. The demo never deals a card that needs the farm (UpgradeDesk.needs_farm), so once the
## last chapter-1 form is stamped the paper comes back with WISHLIST and DONE only.
## (Loaded when asked: a class reference here would close a loop through SaveManager, which preloads this.)
static func extra_allowed(save: SaveGame) -> bool:
	var desk: Script = load("res://entities/upgrade_desk/upgrade_desk.gd")
	return (desk.CARDS as Array).any(func(card: Dictionary) -> bool:
		return not save.stamped.has(card.id) and not desk.needs_farm(card) and not desk.retired(card.id, save.stamped))
