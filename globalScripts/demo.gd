extends RefCounted
## The demo build, in one place. The demo is the full game's chapter 1 with the full game's pacing,
## prices and upgrades (no numbers of its own): it ends when the family farm card is stamped (`over`,
## BossReport's demo_end paper; DONE there quits, LITTLE MORE, PLEASE plays on: extra,
## chapter 1's leftover forms only, UpgradeDesk.next_cards).
## The demo is the "demo" export preset (feature tag `demo`, export_presets.cfg); in the editor the
## project setting game/demo turns it on. The demo export also leaves out every file matching
## FULL_ONLY (exclude_filter), so full-game content can't be pulled out of the demo's .pck.
## `python tools/pace.py demo` prints when the demo ends.

## Full-game-only files, left out of the demo export: its exclude_filter (export_presets.cfg) holds
## each of these patterns (String.matchn on the path without res://, as the export matches them).
## Only what the demo never loads goes here: nothing it ships may reference one of these files
## (demo_test checks the scenes, resources and preloads), nor load one by name at any time (the
## depot sheet builds its soldiers at start, so they stay). In: what chapter 3 on loads by name (the
## other countries' sheets, maps and war maps, the chapter starts) and the rocket stage (a
## placeholder in launch_site.tscn, loaded in the full game only). The later chapters' scenes that
## MainStoryWorld instances (MapTable, Telescope, Ending...) and their scripts stay in.
const FULL_ONLY: Array[String] = [
	"full/*",
	"ressources/save/chapter_starts/*",
	"entities/rocket/*.tscn", "entities/rocket/*.tres", "assets/meshes/Rocket/*",
	"assets/textures/rocket_skin/*",
	"entities/war/maps/K-*",
	"*/endmark*", "*/grauland*", "*/lower_provinces*", "*/morrow*", "*/nordhal*", "*/ostrevia*",
	"*/sulvania*", "*/veldmark*",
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
