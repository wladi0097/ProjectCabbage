extends Node
## Test shortcuts, debug builds only, each worth GIFT cabbages as the save stands now (so they keep up
## with the game): 1 pays what GIFT condensed cabbages sell for at the chalked price (coins), 2 what
## GIFT condensed research cabbages yield (findings), 3 puts GIFT condensed cabbages into stock, past
## the storage cap if need be (loading clamps it back). Coins and findings stay under their limits.
## 4 takes the camera to chapter 3's map table and back (MapTable.toggle_view; nothing before
## chapter 3): the shortcut for the FieldLine's handset.
## 5 gives the company one more farm for free (save.farms_owned, up to GameEvents.FARMS), the home
## sites not yet bought on the map first: the first brings the "first_farm" paper, the fifth lets
## HOME PORTFOLIO REVIEW be stamped (its stamp brings "no_more_sellers"), the eighth (every home site) "home_country"; then the farms abroad, nearest
## country first (WorldRegister.next_farm: a country turns green on the world sheet with its last).

const MONEY_KEY := KEY_1
const RESEARCH_KEY := KEY_2
const STOCK_KEY := KEY_3
const GIFT := 100
const MAP_KEY := KEY_4
const FARM_KEY := KEY_5
const Events := preload("res://globalScripts/game_events.gd")


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	press(key.keycode, SaveManager.save)
	if key.keycode == MAP_KEY:
		get_tree().call_group(&"map_table", &"toggle_view")


## What debug key `keycode` does to `save` (nothing for any other key).
static func press(keycode: Key, save: SaveGame) -> void:
	if keycode == MONEY_KEY:
		save.earn(&"coins", GIFT * save.condense * save.sale_price)
		print("debug: coins now %d" % save.coins)
	if keycode == RESEARCH_KEY:
		save.earn(&"findings", GIFT * save.research_condense * save.findings_per_cabbage)
		print("debug: findings now %d" % save.findings)
	if keycode == STOCK_KEY:
		save.stock += GIFT * save.condense
		print("debug: stock now %d" % save.stock)
	var world: Variant = LateGame.rules(LateGame.WORLD_REGISTER)  # WorldRegister; no farms in the demo.
	if keycode == FARM_KEY and world != null and save.farms_owned.size() < Events.FARMS and world.next_farm(save) != "":
		# The home sites' real ids first (K-1..K-8, the ones not bought on the map yet), then the
		# farms abroad, nearest country first ("veldmark-1").
		save.farms_owned.append(world.next_farm(save))
		print("debug: farms owned %d" % save.farms_owned.size())
