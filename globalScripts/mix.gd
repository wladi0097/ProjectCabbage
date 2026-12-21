extends Node
## The sound mix (research/sound-mix-plan.md). Every table's sounds play on its own bus (SfxDesk,
## SfxMap, SfxFarm, SfxSpace, all sending into SFX, the slider's bus); the tables the camera is not at
## sit AWAY in the background, eased with the view: MapTable, FarmTv and TelescopeView report how far
## their view is in (set_focus), and the desk is whatever the others leave. Named holds (the war's,
## the ending's, the minute's silence) push buses down on top; each bus sits at the deepest of its
## away depth and its holds, so two reasons to be quiet never add up and releasing one never un-ducks
## another. Writes only each bus's Duck (Amplify) and HighShelfFilter, never a bus's volume: the
## settings sliders own those. The room tone (SfxRoom) never moves with the focus, only under a hold;
## SfxUi is never ducked. Reset as each scene leaves (a load, a reload), before the next one's _ready.

enum Table { DESK, MAP, FARM, SPACE }

## Each Table's bus, in Table order.
const TABLE_BUSES: Array[StringName] = [&"SfxDesk", &"SfxMap", &"SfxFarm", &"SfxSpace"]
## The buses with a Duck (and most a shelf; default_bus_layout.tres), the only ones Mix writes. The room
## tone's has one only for holds (the ending's silence): no table focus moves it.
const BUSES: Array[StringName] = [&"Music", &"Radio", &"SfxDesk", &"SfxMap", &"SfxFarm", &"SfxSpace", &"SfxRoom"]
## A table you are not at: this much quieter (dB), and above SHELF_HZ this much more. Faint, still there.
const AWAY := Vector2(-14.0, -8.0)
const SHELF_HZ := 800.0
## The survey board (SPACE) in view: the music bus (the radio sends into it) this much quieter (dB, eased with the view),
## so the board is not mixed under them. Back up as the view closes.
const SPACE_MUSIC := Vector2(-6.0, 0.0)
## The Duck goes no deeper than this (dB): silent.
const FLOOR_DB := -80.0

## Table -> how far its view is in (0..1; MAP, FARM, SPACE).
var _focus := {}
## Hold name -> {bus -> Vector2(dB down, dB more above SHELF_HZ)}.
var _holds := {}


func _ready() -> void:
	get_tree().scene_changed.connect(_watch_scene)
	_watch_scene.call_deferred()  # The first scene is not in yet.
	_apply()


## Table `table`'s view is `k` of the way in (0: away, 1: there).
func set_focus(table: Table, k: float) -> void:
	_focus[table] = clampf(k, 0.0, 1.0)
	_apply()


## Sets hold `who` to `depths` (bus -> Vector2(dB down, dB more above SHELF_HZ); {}: off).
func hold(who: StringName, depths: Dictionary) -> void:
	if depths.is_empty():
		_holds.erase(who)
	else:
		_holds[who] = depths
	_apply()


func release(who: StringName) -> void:
	hold(who, {})


## Resets the mix as `scene` leaves the tree. The leaving scene goes at once on a load and the next
## one's _ready runs at the end of the frame, so what that sets (a hold, a focus) stays.
func watch(scene: Node) -> void:
	if scene != null and not scene.tree_exiting.is_connected(reset):
		scene.tree_exiting.connect(reset, CONNECT_ONE_SHOT)


func _watch_scene() -> void:
	watch(get_tree().current_scene)


## Every view back at the desk, every hold off (a scene load).
func reset() -> void:
	_focus.clear()
	_holds.clear()
	_apply()


## Where bus `bus` sits now (Vector2(dB down, dB more above SHELF_HZ)).
func depth(bus: StringName) -> Vector2:
	return depth_for(bus, _focus, _holds)


## How far `table`'s view is in, from the views' reports `focus` (Table -> 0..1). The desk is what the
## farthest-in view leaves of it.
static func focus_of(table: Table, focus: Dictionary) -> float:
	if table != Table.DESK:
		return focus.get(table, 0.0)
	var away := 0.0
	for k: float in focus.values():
		away = maxf(away, k)
	return 1.0 - away


## Where bus `bus` sits: the deepest of its table's away depth (the music's: SPACE_MUSIC while the survey
## board is in) and every hold on it.
static func depth_for(bus: StringName, focus: Dictionary, holds: Dictionary) -> Vector2:
	var deepest := Vector2.ZERO
	var table := TABLE_BUSES.find(bus)
	if table >= 0:
		deepest = AWAY * (1.0 - focus_of(table as Table, focus))
	elif bus == &"Music":  # The radio sends into it.
		deepest = SPACE_MUSIC * focus_of(Table.SPACE, focus)
	for asked: Dictionary in holds.values():
		var asked_here: Vector2 = asked.get(bus, Vector2.ZERO)
		deepest = deepest.min(asked_here)
	return deepest


func _apply() -> void:
	for bus_name in BUSES:
		var deepest := depth(bus_name)
		var bus := AudioServer.get_bus_index(bus_name)
		for i in AudioServer.get_bus_effect_count(bus) if bus >= 0 else 0:
			var effect := AudioServer.get_bus_effect(bus, i)
			var amount := 0.0
			if effect is AudioEffectAmplify:
				amount = maxf(deepest.x, FLOOR_DB)
				(effect as AudioEffectAmplify).volume_db = amount
			elif effect is AudioEffectHighShelfFilter:
				amount = deepest.y
				var shelf := effect as AudioEffectHighShelfFilter
				shelf.cutoff_hz = SHELF_HZ
				shelf.gain = db_to_linear(amount / 2.0)  # The shelf's gain counts twice in dB (measured).
			else:
				continue
			AudioServer.set_bus_effect_enabled(bus, i, amount < 0.0)
