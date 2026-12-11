class_name RollingNumber
extends RefCounted
## A money figure that rolls to a new total instead of jumping, like a mechanical counter: CUBIC
## ease-out over MIN_TIME..MAX_TIME (longer for bigger jumps, by decades up to SCALE_JUMP). A new
## total mid-roll rolls on from where it is. `value()` is what to print: always the exact total once
## the roll is over. The coin tally machine's drums have their own roll (TallyMachine).

const MIN_TIME := 0.25
const MAX_TIME := 0.6
const SCALE_JUMP := 1e6

var target := 0
var _shown := 0.0
var _roll: Tween
var _seen := false


func _init(start := 0) -> void:
	target = start
	_shown = start


## Seconds a roll over `jump` takes: MIN_TIME for a single coin, MAX_TIME from SCALE_JUMP on.
static func roll_time(jump: float) -> float:
	return lerpf(MIN_TIME, MAX_TIME, clampf(log(1.0 + absf(jump)) / log(SCALE_JUMP), 0.0, 1.0))


## Rolls toward `total` on `host`'s tweens, or sets it at once when `animate` is false (a loaded save,
## a counter out of sight).
func to(total: int, host: Node, animate := true) -> void:
	if total == target and (animate or not rolling()):
		return
	target = total
	if _roll != null:
		_roll.kill()
		_roll = null
	if not animate:
		_shown = total
		return
	_roll = host.create_tween()
	_roll.tween_method(func(v: float) -> void: _shown = v, _shown, float(total), roll_time(total - _shown)) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## For a figure on a screen that comes and goes: rolls only while `seen` now and at the last call;
## on first show and while out of sight it snaps to `total`.
func follow(total: int, host: Node, seen: bool) -> void:
	to(total, host, seen and _seen)
	_seen = seen


func rolling() -> bool:
	return _roll != null and _roll.is_running()


## The figure to print now.
func value() -> int:
	return roundi(_shown) if rolling() else target
