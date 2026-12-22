class_name CatchCombo
extends Node3D
## The catch combo, there once the "catch_combo" card is stamped: every cabbage caught in mid-air
## off the chute (Cabbage calls `caught` on the "catch_combo" group) adds a step, and every sale
## pays ×multiplier (the SaleWindow's "combo" boost). There is no timer: the combo lasts until a
## miss (a chute unit that lands uncaught: Cabbage calls `missed`), which ends the streak and keeps
## only save.miss_keep of the steps (none until the GRACE PERIOD node). `streak` counts the catches
## in a row since the last miss. A miss doesn't count while the player can't catch (missed_counts:
## away at the farm TV, a boss note up, working the desk); holding a cabbage is no excuse. Stencilled on the chute bed (the node lies
## on it), under the cabbages that roll over it and always shown once the card is stamped (×1.00 at no
## combo); only over the shut flap (save.chute_blocked: nothing rolls then), which would hide the end of
## the lines. It pops on each catch: the Label is the big ×multiplier line (a plain "x": Oswald's × is a speck),
## Intercepts the streak under it. Their size and paint live in the scene. Each line's Shadow and
## Highlight children are its relief: the same text a few mm off either way, so it reads as pressed
## into the chute's metal, fading with the stencil's ink.

const CARD := "catch_combo"
const POP := 1.3
## Every COMBO_EVERY catches in a row the combo sting plays ($Combo), pitched up COMBO_PITCH per
## milestone so far, up to COMBO_PITCH_MAX.
const COMBO_EVERY := 5
const COMBO_PITCH := 0.05
const COMBO_PITCH_MAX := 1.3
## A miss that ends a streak of at least LOST_AT catches clunks the counter back ($Lost); a lone
## catch lost is not worth a sound (misses are frequent).
const LOST_AT := 2
## A miss rolls the ×multiplier down over ROLL_TIME (CUBIC out, like the money roll-up) instead of
## snapping, the ink dipping to RUST for RUST_TIME. Each milestone re-sprays the stencil: full ink for
## SPRAY_TIME. At the cap the ink is the harder MAX_INK, breathing (MAX_BREATH of its alpha) every
## BREATH_TIME s until the next miss. The chute's flap slamming jolts the stencil JOLT (m) along z.
const ROLL_TIME := 0.35
const RUST := Color(0.45, 0.33, 0.3)
const RUST_TIME := 0.3
const SPRAY_TIME := 0.035
const MAX_INK := Color(0.08, 0.1, 0.11, 0.85)
const MAX_BREATH := 0.15
const BREATH_TIME := 2.4
const JOLT := 0.002

var steps := 0
var streak := 0
var _pop := 0.0
## The factor shown while a miss rolls it down (null: the real one), the seconds since the miss and
## since the last milestone, and the breathing clock.
var _shown_factor: Variant = null
var _rolling: Tween
var _since_miss := INF
var _since_spray := INF
var _clock := 0.0

## Each stencil line's own ink (from the scene, read in _ready) and the Label's resting z.
var _inks := {}
var _label_z := 0.0
## The relief's own paint (from the scene), per child of a line.
var _relief := {}

@onready var _label: Label3D = $Label
@onready var _intercepts: Label3D = $Intercepts


func _ready() -> void:
	add_to_group(&"catch_combo")
	_label_z = _label.position.z
	for line: Label3D in [_label, _intercepts]:
		_inks[line] = line.modulate
		line.visible = false
		for edge: Label3D in line.get_children():
			_relief[edge] = edge.modulate
	_show(SaveManager.save)


func _process(delta: float) -> void:
	var save := SaveManager.save
	_label.visible = save.stamped.has(CARD)
	_intercepts.visible = _label.visible
	_pop = maxf(0.0, _pop - delta * 4.0)
	_since_miss += delta
	_since_spray += delta
	_clock += delta
	# Every frame, so a combo_step/combo_cap bought mid-combo or a language switch shows at once.
	if _label.visible:
		_show(save)


## A mid-air catch at `_at`.
func caught(_at: Vector3) -> void:
	var save := SaveManager.save
	if not save.stamped.has(CARD):
		return
	if multiplier(steps + 1, save.combo_step, save.combo_cap) > multiplier(steps, save.combo_step, save.combo_cap):
		steps += 1
	streak += 1
	save.best_streak = maxi(save.best_streak, streak)
	_pop = 1.0
	$Tick.pitch_scale = 1.0 + 0.06 * steps
	$Tick.cue($Tick.global_position)
	if milestone(streak):
		$Combo.pitch_scale = sting_pitch(streak)
		$Combo.play()
		_since_spray = 0.0
	_show(save)


## Whether a streak of `count` catches in a row earns the combo sting (5, 10, 15...).
static func milestone(count: int) -> bool:
	return count > 0 and count % COMBO_EVERY == 0


## The sting's pitch at a streak of `count`: a little higher each milestone, up to COMBO_PITCH_MAX.
static func sting_pitch(count: int) -> float:
	@warning_ignore("integer_division")
	return minf(1.0 + COMBO_PITCH * (count / COMBO_EVERY - 1), COMBO_PITCH_MAX)


## A chute unit landed uncaught: the streak is gone, and the multiplier down to what miss_keep keeps.
func missed() -> void:
	if (steps == 0 and streak == 0) or not missed_counts(LateGame.away, BossReport.up, at_the_desk(Hand.held)):
		return
	var save := SaveManager.save
	if streak_lost(streak):
		$Lost.play()
	var before := multiplier(steps, save.combo_step, save.combo_cap)
	steps = kept_steps(steps, save.miss_keep)
	var after := multiplier(steps, save.combo_step, save.combo_cap)
	if after < before:
		_since_miss = 0.0
		if _rolling != null:
			_rolling.kill()
		_rolling = create_tween()
		_rolling.tween_method(func(t: float) -> void: _shown_factor = rolled_factor(before, after, t), 0.0, 1.0, ROLL_TIME)
		_rolling.tween_callback(func() -> void: _shown_factor = null)
	streak = 0
	_pop = 0.0
	_show(save)


## Whether a miss ending a streak of `count` catches in a row clunks the counter back.
static func streak_lost(count: int) -> bool:
	return count >= LOST_AT


## The steps left after a miss at `count` steps, keeping `keep` (0..1) of them, rounded down.
static func kept_steps(count: int, keep: float) -> int:
	return floori(count * clampf(keep, 0.0, 1.0))


## Whether a unit landing uncaught breaks the streak: not while the camera is `at_tv`, a boss note
## is `note_up` or the player is `busy` working the desk (at_the_desk). Holding a cabbage is no excuse.
static func missed_counts(at_tv: bool, note_up: bool, busy: bool) -> bool:
	return not (at_tv or note_up or busy)


## Whether the hand, holding `held`, is busy working the desk: any Interactable but a cabbage (the
## price arrow, the projector pull, a lever). Untyped: a held cabbage may have been freed.
static func at_the_desk(held: Variant) -> bool:
	return is_instance_valid(held) and not (held as Node).get_parent() is Cabbage


## The factor shown `t` (0..1) through a miss's roll from `from` down to `to`: fast first, settling (CUBIC out).
static func rolled_factor(from: float, to: float, t: float) -> float:
	return lerpf(from, to, 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0))


## The stencil's ink: `base` normally, MAX_INK breathing at the cap (`clock` s), full alpha for a
## milestone's re-spray (`since_spray` s ago under SPRAY_TIME), dipped to RUST for RUST_TIME after a
## miss (`since_miss` s ago), easing back.
static func ink(base: Color, capped: bool, since_miss: float, since_spray: float, clock: float) -> Color:
	var out := base
	if capped:
		out = MAX_INK
		out.a *= 1.0 - MAX_BREATH * (0.5 + 0.5 * cos(clock * TAU / BREATH_TIME))
	if since_spray < SPRAY_TIME:
		out.a = 1.0
	if since_miss < RUST_TIME:
		var rust := RUST
		rust.a = out.a
		out = rust.lerp(out, since_miss / RUST_TIME)
	return out


## A relief edge painted `paint` while the stencil's ink rests at alpha `rest`: its alpha follows
## the ink's `alpha` now (brighter on a re-spray, softer while breathing), never past opaque.
static func relief(paint: Color, rest: float, alpha: float) -> Color:
	var out := paint
	out.a = clampf(paint.a * alpha / maxf(rest, 0.01), 0.0, 1.0)
	return out


## The chute's flap slammed shut: the stencil on the chute bed jolts and settles.
func jolt() -> void:
	var tween := create_tween()
	tween.tween_property(_label, "position:z", _label_z + JOLT, 0.04)
	tween.parallel().tween_property(_intercepts, "position:z", _label_z + JOLT, 0.04)
	tween.tween_property(_label, "position:z", _label_z, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_intercepts, "position:z", _label_z, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## The sale multiplier at `count` steps of `step` each, capped at `cap`.
static func multiplier(count: int, step: float, cap: float) -> float:
	return minf(1.0 + count * step, maxf(cap, 1.0))


func _show(save: SaveGame) -> void:
	var factor := multiplier(steps, save.combo_step, save.combo_cap)
	var window := get_tree().get_first_node_in_group(&"sale_window") as SaleWindow
	if window != null:
		if steps > 0:
			window.boosts["combo"] = factor
		else:
			window.boosts.erase("combo")
	var capped := steps > 0 and factor >= save.combo_cap
	var shown: float = factor if _shown_factor == null else _shown_factor
	_label.text = "x%s%s" % [Num.fixed(shown, 2), "  MAX" if capped else ""]
	_intercepts.text = tr("INTERCEPTS %d") % streak
	for part: Label3D in _inks.keys() + _relief.keys():
		part.no_depth_test = save.chute_blocked
	for line: Label3D in _inks:
		line.modulate = ink(_inks[line], capped, _since_miss, _since_spray, _clock)
	for edge: Label3D in _relief:
		var line: Label3D = edge.get_parent()
		edge.text = line.text
		edge.modulate = relief(_relief[edge], _inks[line].a, line.modulate.a)
	_label.scale = Vector3.ONE * (1.0 + (POP - 1.0) * _pop)
