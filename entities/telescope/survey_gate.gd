class_name SurveyGate
extends RefCounted
## What a survey card (UpgradeDesk.CARDS) or SURVEY step (SurveyTree.NODES) waits for, counted in what
## the board shows at the stage the player meets it: `planets = 5` on SYSTEM (bodies of ours on the
## board), `systems = 30` on GALAXY, `galaxies = 2000000000` on UNIVERSE (the universe share owned, in
## solar systems or galaxies: the whole SYSTEM board is one system, the whole GALAXY board one galaxy;
## the share is a high-water mark, save.universe_owned). SYSTEM behind the survey counts as all its planets.
## Checked at the press, never spent. Each requirement prints as one line (line): a box, empty until
## met and then ticked, the icon of what it counts, and "PLANETS: 3/5".

## The unit of each stage, by survey tier.
const UNITS: Array[String] = ["planets", "systems", "galaxies"]
const LABEL := {planets = "PLANETS: %s", systems = "SYSTEMS: %s", galaxies = "GALAXIES: %s"}
## White, tinted where they are drawn (the dark card's ink, the tree popup's lamp).
const ICON := {planets = preload("res://assets/sprites/icons/planet_icon.svg"),
		systems = preload("res://assets/sprites/icons/solar_system_icon.svg"),
		galaxies = preload("res://assets/sprites/icons/galaxy_icon.svg")}
const BOX_OFF := preload("res://assets/sprites/ui/requirement_box_off.svg")
const BOX_ON := preload("res://assets/sprites/ui/requirement_box_on.svg")
## Converted Earths one solar system (the whole SYSTEM board) and one galaxy (the whole GALAXY board) stand for.
const EARTHS := {systems = 333450.0, galaxies = 5.0e17}


## The unit entry `entry` counts its requirement in, "" for none.
static func unit_of(entry: Dictionary) -> String:
	for unit in UNITS:
		if entry.has(unit):
			return unit
	return ""


## How many of `unit` the company holds in `save` (INF for planets once SYSTEM has sealed or the share
## covers a whole system: every planet counts, as in the share).
static func have(unit: String, save: SaveGame) -> float:
	if unit == "planets":
		var done := save.survey_tier > 0 or save.survey_sealed or have("systems", save) >= 1.0 - 1e-9
		return INF if done else float(save.survey_owner.count(Survey.OURS))
	return save.universe_owned / 100.0 * Survey.UNIVERSE_TOTAL / EARTHS[unit]


## Whether `entry`'s requirement is met in `save` (true with none).
static func met(entry: Dictionary, save: SaveGame) -> bool:
	var unit := unit_of(entry)
	return unit == "" or have(unit, save) >= float(entry[unit]) * (1.0 - 1e-9)


## "PLANETS: 3/5": what `entry` needs and how far `save` is, never past the need ("" with none).
static func text(entry: Dictionary, save: SaveGame) -> String:
	var unit := unit_of(entry)
	if unit == "":
		return ""
	return TranslationServer.translate(LABEL[unit]) % count(entry, save)


## `entry`'s requirement line in `save`: {text, icon, met}; {} for an entry with none. The icon names
## the unit, so the line's text is the bare count ("3/5").
static func line(entry: Dictionary, save: SaveGame) -> Dictionary:
	var unit := unit_of(entry)
	if unit == "":
		return {}
	return {text = count(entry, save), icon = ICON[unit], met = met(entry, save)}


## "3/5": how far `save` is toward what `entry` needs, never past the need ("" with none).
static func count(entry: Dictionary, save: SaveGame) -> String:
	var unit := unit_of(entry)
	if unit == "":
		return ""
	var need: int = entry[unit]
	var got := floori(minf(have(unit, save) * (1.0 + 1e-9), need))
	return "%s/%s" % [Num.text(got), Num.text(need)]


## The box a requirement line starts with: ticked once met.
static func box(is_met: bool) -> Texture2D:
	return BOX_ON if is_met else BOX_OFF
