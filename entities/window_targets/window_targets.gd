class_name WindowTargets
extends Node3D
## Window targets, there once the "window_targets" card is stamped. About every save.target_every
## seconds a work lamp lights one of the three crates in the street behind the window gap for LIT_TIME
## seconds. A sale the player threw (a hand's too once HANDS_NODE is bought: counts) that goes out
## through the gap within its x span lands in it: the street
## throws save.target_shower times that sale's coins back on top, the bell rings and the lamp goes
## out. The span is span_width(save.target_size) wide, centred on the lit crate.
## The lamp is a real work lamp: it strikes with a cold-start flicker (STRIKE), sways a little on its
## cable while lit, and goes out two ways: a hit surges it and lets it die warm (the bulb used up), a
## timeout just fades it. The very first target lights at once when the card is stamped.

const CARD := "window_targets"
## The projector node after which the hands' throws hit targets too (before it, only the player's).
const HANDS_NODE := "target_hands"
## The nuclear projector node after which a player's cabbage that never touched the desk
## (Cabbage.touched_desk) pays twice the shower.
const DIRECT_NODE := "target_direct"
const Events := preload("res://globalScripts/game_events.gd")
## The street crates' centres (x) and width: the CRATES in room_geo.py (0.6 m × CS 0.8), all in the
## sell span right of the QA bay.
const CRATE_X: Array[float] = [0.60, 1.11, 1.62]
const WIDTH := 0.48
## A cabbage's radius: a sale counts once the cabbage's edge is over the lit span, not only its
## centre (playtest: at the base size a cabbage half over the crate missed, which read as unfair).
const CATCH_MARGIN := 0.11
const LIT_TIME := 15.0
## The first target after it arrives (or after loading) comes sooner.
const FIRST_WAIT := 15.0
## The lamp blinks through its last BLINK_LEFT seconds.
const BLINK_LEFT := 3.0
## Shower coins come in this long after the sale's own coins.
const SHOWER_DELAY := 0.75
const GLOW_ENERGY := 14.0
const SPILL_ENERGY := 4.0
const PULSE := 1.5
## The strike: (seconds, share of full energy) steps, uneven, ending lit. The face shows on the high ones.
const STRIKE: Array[Vector2] = [Vector2(0.05, 0.7), Vector2(0.06, 0.1), Vector2(0.05, 0.9), Vector2(0.07, 0.3), Vector2(0.12, 1.0)]
## A hit: a surge to SURGE for SURGE_TIME, then dying out over DIE_TIME while the light warms to
## FILAMENT. A timeout: a plain FADE_TIME fade.
const SURGE := 1.6
const SURGE_TIME := 0.06
const DIE_TIME := 0.45
const FADE_TIME := 0.15
const LAMP_COLOUR := Color(0.92, 0.94, 1)
const FILAMENT := Color(1, 0.7, 0.45)
## While lit the lamp sways SWAY (rad) on its cable every SWAY_PERIOD s; a sale through the gap kicks it
## up to twice that, settling in KICK_TIME.
const SWAY := deg_to_rad(1.5)
const SWAY_PERIOD := 3.1
const KICK_TIME := 1.2

var lit := false
## The lit span's centre x.
var centre := 0.0
var _wait := FIRST_WAIT
var _left := 0.0
var _window: SaleWindow
## Seconds into the strike (STRIKE), the dying tween, the sway's clock and its kick (0..1).
var _striking := INF
var _dying: Tween
var _sway_t := 0.0
var _kick := 0.0
## Whether targets shone last frame (null before the first frame, so a loaded save waits FIRST_WAIT).
var _shone: Variant = null

@onready var _glow: Node3D = $Glow
@onready var _light: SpotLight3D = $Glow/Light
@onready var _spill: OmniLight3D = $Glow/Spill
@onready var _light_rest := _light.basis


func _ready() -> void:
	_glow.visible = false
	_hook_window.call_deferred()


func _hook_window() -> void:
	_window = get_tree().get_first_node_in_group(&"sale_window") as SaleWindow
	if _window != null:
		_window.sold.connect(_on_sold)


func _process(delta: float) -> void:
	var save := SaveManager.save
	var on := shines(save)
	_wait = wait_on_unlock(_shone, on, _wait)
	_shone = on
	if not on or _window == null:
		if lit:
			_go_out(save)  # The ending has begun: the target goes dark mid-glow.
		return
	if not lit:
		_wait -= delta
		if _wait <= 0.0:
			_light_up(save)
		return
	_left -= delta
	if _left <= 0.0:
		_go_out(save)
		return
	_sway_t += delta
	_kick = maxf(0.0, _kick - delta / KICK_TIME)
	_light.basis = Basis(Vector3.BACK, sway_at(_sway_t, _kick)) * _light_rest
	if _striking < strike_time():
		_striking += delta
		_set_level(strike_at(_striking))
		return
	var blink := _left > BLINK_LEFT or fmod(_left, 0.4) > 0.15
	# A slow pulse while lit, so the eye finds it; blinking at the end.
	var pulse := 0.75 + 0.25 * cos(_left * TAU / PULSE)
	_light.light_energy = GLOW_ENERGY * pulse if blink else GLOW_ENERGY * 0.25
	_spill.light_energy = SPILL_ENERGY * pulse if blink else SPILL_ENERGY * 0.25
	$Glow/Face.visible = blink
	$Glow/Edge.visible = blink


## The wait for the next target after a frame where targets shone `was` (null: the first frame) and
## now shine `now`: the card just stamped lights the first one at once, else `wait` runs on.
static func wait_on_unlock(was: Variant, now: bool, wait: float) -> float:
	return 0.0 if was == false and now else wait


## How long the strike flicker takes (s).
static func strike_time() -> float:
	var total := 0.0
	for step in STRIKE:
		total += step.x
	return total


## The lamp's share of full energy `t` seconds into its strike: 0 before, the STRIKE steps, then 1.
static func strike_at(t: float) -> float:
	if t < 0.0:
		return 0.0
	for step in STRIKE:
		if t < step.x:
			return step.y
		t -= step.x
	return 1.0


## The lamp's sway (rad about the view axis) at clock `t`, kicked by `kick` (0..1): SWAY, up to twice that.
static func sway_at(t: float, kick: float) -> float:
	return SWAY * (1.0 + kick) * sin(t * TAU / SWAY_PERIOD)


## Lights and spill at `level` of full, warmed `warm` (0..1) toward FILAMENT; the face and edge only
## show while it is bright.
func _set_level(level: float, warm := 0.0) -> void:
	var colour := LAMP_COLOUR.lerp(FILAMENT, warm)
	_light.light_energy = GLOW_ENERGY * level
	_spill.light_energy = SPILL_ENERGY * level
	_light.light_color = colour
	_spill.light_color = colour
	$Glow/Face.visible = level > 0.45
	$Glow/Edge.visible = level > 0.45


## Whether targets light up on the window: once the card is stamped, until the ending (the gun card).
static func shines(save: SaveGame) -> bool:
	return save.stamped.has(CARD) and not Events.chapter_5(save)


## Seconds to the next target: `every` spread over 0.6..1.4 of it by `roll` (0..1).
static func next_wait(every: float, roll: float) -> float:
	return every * (0.6 + 0.8 * roll)


## The centre of the crate a `roll` (0..1) lights.
static func pick_centre(roll: float) -> float:
	return CRATE_X[mini(floori(roll * CRATE_X.size()), CRATE_X.size() - 1)]


## A sale out through the gap at `x` lands in the target centred on `at`, `width` wide.
static func hits(x: float, at: float, width: float) -> bool:
	return absf(x - at) <= width / 2.0


## How wide (m) a target catches sales at `target_size`: the lit span, plus a cabbage's radius each side.
static func span_width(target_size: float) -> float:
	return WIDTH * target_size + 2.0 * CATCH_MARGIN


## Whether a sale can hit a target: the player's own throw always, a hand's (or the tube's) only once
## the projector node HANDS_NODE is bought.
static func counts(by_player: bool, save: SaveGame) -> bool:
	return by_player or save.tree_bought.has(HANDS_NODE)


## How many times the sale's coins a hit showers on top: save.target_shower, twice that for the
## player's own throw that never `touched` the desk, once DIRECT_NODE is bought.
static func shower(touched: bool, by_player: bool, save: SaveGame) -> int:
	var direct := by_player and not touched and save.tree_bought.has(DIRECT_NODE)
	return save.target_shower * (2 if direct else 1)


## SYNERGY: a sale's `boosts` (SaleWindow.boosts) hold a Golden Age ("lamp") and the catch combo at `cap`.
static func synergy(boosts: Dictionary, cap: float) -> bool:
	return boosts.has("lamp") and float(boosts.get("combo", 0.0)) >= cap


func _light_up(save: SaveGame) -> void:
	if _dying != null:
		_dying.kill()
	centre = pick_centre(randf())
	lit = true
	_left = LIT_TIME
	_glow.position.x = centre
	_glow.scale.x = save.target_size
	_glow.visible = true
	_striking = 0.0
	_sway_t = 0.0
	_set_level(strike_at(0.0))
	$On.global_position = _glow.global_position
	$On.play()


## Out: a `hit` surges and dies warm (DIE_TIME), anything else fades plainly (FADE_TIME).
func _go_out(save: SaveGame, hit := false) -> void:
	lit = false
	_striking = INF
	_wait = next_wait(save.target_every, randf())
	if _dying != null:
		_dying.kill()
	_dying = create_tween()
	if hit:
		_dying.tween_method(_set_level.bind(0.0), 1.0, SURGE, SURGE_TIME)
		_dying.tween_method(func(t: float) -> void: _set_level(SURGE * (1.0 - t), t), 0.0, 1.0, DIE_TIME) \
				.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	else:
		_dying.tween_method(_set_level.bind(0.0), _light.light_energy / GLOW_ENERGY, 0.0, FADE_TIME)
	_dying.tween_callback(_glow.hide)


func _on_sold(cabbage: Cabbage, coins: int) -> void:
	var save := SaveManager.save
	var span := _window.sell_span()
	var x := clampf(cabbage.global_position.x, span.x, span.y)
	_kick = 1.0
	if not lit or not counts(cabbage.by_player(), save) or not hits(x, centre, span_width(save.target_size)):
		return
	_go_out(save, true)
	save.target_hits += 1
	save.synergies += int(synergy(_window.boosts, save.combo_cap))
	$Bell.global_position = _glow.global_position
	$Bell.play()
	var from := Vector3(x, _window.throw_from.y, _window.throw_from.z)
	_window.coins.throw_in_after(SaleWindow.THROW_DELAY + SHOWER_DELAY, from, coins * shower(cabbage.touched_desk, cabbage.by_player(), save))
