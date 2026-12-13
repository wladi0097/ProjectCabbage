class_name ParticleCue
extends CPUParticles3D
## A one-shot particle burst for an event that can fire very often (chalk rewritten, coins into the
## tally): the scene sets its look; cue() restarts it, at most once per min_interval, so a stream
## of events stays one small, steady effect. No nodes are made per event.

## Shortest gap between two bursts, in seconds. Cues inside it are dropped.
@export var min_interval := 0.0

## Bursts fired so far.
var bursts := 0
var _last_msec := -100000


## Bursts at `at` (world) unless the last burst was under min_interval ago (`now` in ms). True if it burst.
func cue(at: Vector3, now := Time.get_ticks_msec()) -> bool:
	if now - _last_msec < min_interval * 1000.0:
		return false
	_last_msec = now
	bursts += 1
	global_position = at
	restart()
	return true
