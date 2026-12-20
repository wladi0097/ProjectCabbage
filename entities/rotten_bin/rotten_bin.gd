class_name RottenBin
extends Node3D
## Rotten units and the bin (the "rotten_units" big event in globalScripts/game_events.gd). From
## the moment the catch_combo card is stamped, save.rotten_unlocked is set, the chute sends one
## rotten unit in CabbageFeeder.ROTTEN_EVERY and the boss's note announces them. Selling one is
## fined by the SaleWindow; this node shows the fine notice (FineNotice). At the same moment a steel
## waste bin drops in for free at the mat's bottom edge, just inside the screen, beside the supply
## console: a unit the player lets go of (or a hired hand lobs) near its mouth is
## lifted over the rim and dropped in (Cabbage.drop_into), and is gone (stock −1). One that only
## rolled or was bumped in (Cabbage.meant_for_bin false) is popped back out onto the desk. A rotten one pays
## a rebate once DISPOSAL REBATE is bought: save.bin_coins dollars (SPOILAGE PREMIUM: a share of the price, see rebate), popped out of
## the mouth as coins onto the mat (counted in save.binned); a fresh one is simply
## wasted, for nothing. The mouth grows with save.bin_mouth. Hired hands sell rotten units too
## (fined) until save.hands_bin, then lob them at hand_aim(); they never bin fresh ones (bin_for).

const Events := preload("res://globalScripts/game_events.gd")
## Mouth radius at bin_mouth 1, and how far past it a cabbage's centre may be and still drop in.
const MOUTH := 0.132
## The model is drawn at this scale of what was built (its mouth then is MOUTH at bin_mouth 1).
const MODEL_SCALE := 0.935
## The built model's rim height; a binned cabbage's centre clears it by CLEAR on its way in.
const RIM := 0.262
## Landing in it, a ring of desk dust this many times the base ring (DeskDust.puff) hugs its rim.
const RIM_DUST := 1.5
## The bin is sunk this share of its height into the desk (the node stays at desk level); a black
## disc at desk level inside the mouth hides the desk top, so it reads as going on down.
const SINK := 0.5
const CLEAR := 0.16
const SLACK := 0.11
## A unit let go this far (m) past the mouth's reach still counts as aimed at the bin (let_go_over).
const AIM_SLACK := 0.12
## Only below this height: one carried high over the bin is not in it yet.
const TOP_Y := 1.15
const FALL_TIME := 0.4
const DROP_HEIGHT := 1.0
const DROP_TIME := 0.35
## A rotten unit (only a rotten one) flicked from the mat at the bin counts as aimed at it: its flat
## path passes over the mouth (give or take AIM_SLACK), the bin is at most FLICK_RANGE (m) ahead and it
## leaves the hand at FLICK_SPEED (m/s) or more (flick_eta). Everything else still has to be let go
## over the mouth.
const FLICK_RANGE := 2.2
const FLICK_SPEED := 1.0
## Binned, a breath out of the mouth: grey-green spores for a rotten unit, a paler dry breath for a
## fresh one (a fresh one wasted still reads as going in).
const EXHALE_ROTTEN := Color(0.42, 0.5, 0.33)
const EXHALE_FRESH := Color(0.66, 0.67, 0.62)
## A rotten unit's last SPORE_FROM seconds of fuse seep spores (one shared emitter in the bin, moved
## between the units it serves; one in its quiver counts twice).
const SPORE_FROM := 10.0
## Hired hands lob rotten units at this height over the mouth.
const HAND_AIM_Y := 0.3
## Seconds between looks over the mouth for rotten units.
const CHECK_EVERY := 0.1
## A unit that only rolled in is popped back out this fast (m/s) sideways and up.
const REJECT_SPEED := 1.2
const REJECT_LIFT := 1.5

## Where the rebate's coins go.
@export var coins: CoinPile

var _rest := Vector3.ZERO
## The stamped count rotten_due was last checked at (it only changes with a stamp).
var _due_checked := -1
var _check := 0.0
## The units seeping spores now (spore_weight; a quivering one listed twice) and the next one served.
var _sporing: Array[Cabbage] = []
var _spore_turn := 0

@onready var _exhale: ParticleCue = $Exhale
@onready var _spores: CPUParticles3D = $Spores


func _ready() -> void:
	add_to_group(&"rotten_bin")
	_rest = position
	visible = SaveManager.save.rotten_unlocked
	_size(Vector3.ONE * MODEL_SCALE * SaveManager.save.bin_mouth)
	_connect_window.call_deferred()


## Scales the model to `to` and keeps it sunk SINK of its height into the desk.
func _size(to: Vector3) -> void:
	$Model.scale = to
	$Model.position.y = -RIM * SINK * to.y


func _connect_window() -> void:
	var window := get_tree().get_first_node_in_group(&"sale_window") as SaleWindow
	if window != null:
		window.fined.connect(func(_cabbage: Cabbage, fine: int, burst: bool) -> void: $Notice.show_fine(fine, burst))


func _process(delta: float) -> void:
	var save := SaveManager.save
	if not save.rotten_unlocked and save.stamped.size() != _due_checked:
		_due_checked = save.stamped.size()
		save.rotten_unlocked = rotten_due(save)
	if not visible:
		if save.rotten_unlocked:
			_arrive()
		return
	var mouth := Vector3.ONE * MODEL_SCALE * save.bin_mouth
	if not $Model.scale.is_equal_approx(mouth):
		_size($Model.scale.move_toward(mouth, delta))
	_seep()


## One shared spore emitter for every rotten unit near its burst: hopped to the next one each frame,
## so the spores leave from all of them while only one emitter runs.
func _seep() -> void:
	while not _sporing.is_empty() and not is_instance_valid(_sporing[_spore_turn % _sporing.size()]):
		_sporing.remove_at(_spore_turn % _sporing.size())
	_spores.emitting = not _sporing.is_empty()
	if _sporing.is_empty():
		return
	_spore_turn = (_spore_turn + 1) % _sporing.size()
	_spores.global_position = _sporing[_spore_turn].global_position


## How often a rotten unit with `fuse` seconds left seeps spores, in shares of the emitter: none
## before SPORE_FROM, one share, two in its last QUIVER_FROM seconds.
static func spore_weight(fuse: float) -> int:
	if fuse >= SPORE_FROM:
		return 0
	return 2 if fuse <= Cabbage.QUIVER_FROM else 1


func _physics_process(delta: float) -> void:
	_check -= delta
	if not visible or _check > 0.0:
		return
	_check = CHECK_EVERY
	var reach := mouth_reach()
	_sporing.clear()
	for cabbage: Cabbage in get_tree().get_nodes_in_group(&"cabbages"):
		if cabbage.rotten and cabbage.burning():
			for i in spore_weight(cabbage.fuse):
				_sporing.append(cabbage)
		if cabbage.sold or cabbage.away or cabbage.freeze or (Hand.held != null and Hand.held.get_parent() == cabbage):
			continue
		var at := cabbage.global_position
		if in_mouth(global_position, at, reach):
			if cabbage.meant_for_bin():
				_take(cabbage)
			else:
				cabbage.linear_velocity = reject_velocity(global_position, at)
		elif cabbage.meant_for_bin() and passes_mouth(global_position, at, cabbage.linear_velocity * CHECK_EVERY, reach):
			_take(cabbage)  # A fast flick would cross the mouth between two looks.


## Rolled or bumped into the mouth, not put there: the rim pops the unit back out onto the desk,
## away from the bin's middle but never toward the screen's bottom edge (straight up the desk when
## dead centre).
static func reject_velocity(bin: Vector3, at: Vector3) -> Vector3:
	var out := Vector3(at.x - bin.x, 0.0, minf(at.z - bin.z, 0.0))
	out = out.normalized() if out.length() > 0.01 else Vector3.FORWARD
	return out * REJECT_SPEED + Vector3.UP * REJECT_LIFT


## Rotten units (and the bin) start coming once catch_combo is stamped.
static func rotten_due(save: SaveGame) -> bool:
	return Events.due("rotten_units", save)


## Where a hired hand lobs a rotten unit: over the mouth, once the bin is on the desk.
func hand_aim() -> Vector3:
	return global_position + Vector3.UP * HAND_AIM_Y


## How far from the bin's middle a cabbage's centre may be and still drop in.
func mouth_reach() -> float:
	return MOUTH * SaveManager.save.bin_mouth + SLACK


## A unit let go at `at` was aimed at the bin standing at `bin` (mouth `reach` wide): over the mouth
## or within AIM_SLACK of it (a short toss), at any height.
static func let_go_over(bin: Vector3, at: Vector3, reach: float) -> bool:
	return Vector2(at.x - bin.x, at.z - bin.z).length() < reach + AIM_SLACK


## A flick: a unit let go at `at` moving at `velocity` heads for the bin standing at `bin` (mouth
## `reach` wide): seconds until it is over the mouth, or -1 when it is too slow, the bin is behind it
## or past FLICK_RANGE, or its flat path passes wider than the mouth plus AIM_SLACK.
static func flick_eta(bin: Vector3, at: Vector3, velocity: Vector3, reach: float) -> float:
	var flat := Vector2(velocity.x, velocity.z)
	var speed := flat.length()
	if speed < FLICK_SPEED:
		return -1.0
	var way := flat / speed
	var to := Vector2(bin.x - at.x, bin.z - at.z)
	var along := to.dot(way)
	if along <= 0.0 or along > FLICK_RANGE or absf(to.cross(way)) > reach + AIM_SLACK:
		return -1.0
	return along / speed


## A unit at `at` moving `step` (m) before the next look passes over the mouth on the way, low enough.
static func passes_mouth(bin: Vector3, at: Vector3, step: Vector3, reach: float) -> bool:
	var flat := Vector2(step.x, step.z)
	var to := Vector2(bin.x - at.x, bin.z - at.z)
	var t := clampf(to.dot(flat) / flat.length_squared(), 0.0, 1.0) if flat.length_squared() > 0.000001 else 0.0
	return in_mouth(bin, at + step * t, reach)


## A cabbage at `at` is over the bin standing at `bin` (mouth `reach` wide) and low enough to fall in.
static func in_mouth(bin: Vector3, at: Vector3, reach: float) -> bool:
	return at.y < TOP_Y and Vector2(at.x - bin.x, at.z - bin.z).length() < reach


## The nuclear bin ladder's first node: from it on the rebate's share is of a condensed cabbage's
## sale (the price times save.condense, the number a rotten one shows), not of one cabbage's.
const STAKE_NODE := "bin_nuclear_1"


## What a binned rotten cabbage pops out: save.bin_coins dollars, or once SPOILAGE PREMIUM is bought
## save.bin_share of what a fresh cabbage sells for now (the chalked price with the window's `boosts`;
## once STAKE_NODE is bought, times save.condense), never below the flat dollars.
static func rebate(save: SaveGame, boosts := {}) -> int:
	if save.bin_share <= 0.0:
		return save.bin_coins
	var stake := maxi(save.condense, 1) if save.tree_bought.has(STAKE_NODE) else 1
	return maxi(save.bin_coins, SaleWindow.payout(save.sale_price * stake * save.bin_share, boosts))


## The rebate tiers bought in `bought` (projector ids), summed: what save.bin_coins should be.
static func bin_coins_for(bought: PackedStringArray) -> int:
	var total := 0
	for id in bought:
		total += Projector.node_data(id).get("add", {}).get("bin_coins", 0)
	return total


func _take(cabbage: Cabbage) -> void:
	var save := SaveManager.save
	var rim: float = global_position.y + RIM * (1.0 - SINK) * $Model.scale.y
	cabbage.drop_into(global_position + Vector3.DOWN * 0.06, rim + CLEAR, FALL_TIME)
	cabbage.leave_stock(save)  # Minis (and grown ones) are free: no stock.
	if cabbage.rotten:
		save.binned += 1
		if save.bin_coins > 0 and coins != null:
			var mouth: Vector3 = global_position + Vector3.UP * RIM * (1.0 - SINK)
			var spot := global_position + Vector3(randf_range(-0.3, 0.0), 0.0, randf_range(-0.32, -0.22))
			var window := get_tree().get_first_node_in_group(&"sale_window") as SaleWindow
			coins.pop_out_after(FALL_TIME, mouth, spot, rebate(save, window.boosts if window else {}))
	var breath := EXHALE_ROTTEN if cabbage.rotten else EXHALE_FRESH
	get_tree().create_timer(FALL_TIME * 0.9).timeout.connect(func() -> void:
		var mouth: Vector3 = global_position + Vector3.UP * RIM * (1.0 - SINK) * $Model.scale.y
		$Drop.cue(global_position)
		DeskDust.puff(self, mouth, RIM_DUST)  # Hugging the rim.
		_exhale.color = breath
		_exhale.cue(mouth)
		var wobble := create_tween()
		wobble.tween_property($Model, "rotation:x", 0.08, 0.06)
		wobble.tween_property($Model, "rotation:x", 0.0, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT))


func _arrive() -> void:
	visible = true
	position = _rest + Vector3.UP * DROP_HEIGHT
	var tween := create_tween()
	tween.tween_property(self, "position", _rest, DROP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback($Thud.play)
	tween.tween_callback(func() -> void: DeskDust.puff(self, global_position, 1.8))
