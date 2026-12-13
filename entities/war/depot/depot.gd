class_name Depot
extends Node3D
## The PERSONNEL DEPOT on the map table, right of the sheet (depot_model.tscn: the hut, its shutter,
## its lamp; no light of its own). It is the war card's doing (WAR_CARD): not on the table
## before, then it drops in from above with a thud and a puff of dust the first time the camera is
## at the map (drop, save.depot_dropped; a loaded save that saw it land has it there already).
## The mouse on it (MapTable.pick: hit) lifts it a little and rattles its shutter up (hover); a
## click rolls out the depot sheet (DepotSheet). Sounds: Drop as it starts to fall (its thud lands
## DROP_TIME in), Rattle as the hover rattles the shutter up.
## While staff train (save.army_training), wherever the camera is, the hut shows it: its lamp burns
## a dull warm white (LAMP_ON), a thin gauge on the roof (Gauge, hidden while idle) fills with the
## queue's training toward its last figure (the one ready last), and each trainee that finishes
## clanks the shutter half-way up and down with the Rattle at half strength. Watch (a timer)
## looks at the queue a few times a second; nothing runs per frame.

## The desk card that brings the depot (and the field associates).
const WAR_CARD := "war_mode"
## The unit types the depot deals in, in its column order (WarRules.UNITS: the whole roster of
## research/war-units.md). Each is shown once its card is stamped.
const IN_SERVICE: Array[String] = ["field_associate", "restructuring_charge", "senior_asset", "pult_crew", "courier"]
## The drop: it waits DROP_AFTER s once the camera is there, falls DROP_FROM m in DROP_TIME s,
## squashes and settles.
const DROP_AFTER := 0.5
const DROP_FROM := 1.2
const DROP_TIME := 0.42
const SQUASH := Vector3(1.12, 0.78, 1.12)
const SETTLE_TIME := 0.35
## Hovered, it lifts this far (m) and its shutter goes up this far (m), with a rattle on the way.
const HOVER_LIFT := 0.025
const SHUTTER_UP := 0.012
const RATTLE := 0.002
const HOVER_TIME := 0.14
## Training: the lamp's glow and how fast it comes and goes; the gauge eases to each reading in
## GAUGE_TIME s (the Watch timer's beat); a finished trainee's clank is CLANK of the hover rattle,
## CLANK_GAP s apart when several finish at once (the Rattle's own min_interval is shorter).
const LAMP_ON := 1.2
const LAMP_TIME := 0.3
const GAUGE_TIME := 0.25
const CLANK := 0.5
const CLANK_GAP := 0.35

## The click box (the model's Body3D shape), in the depot's own space.
@onready var _box: AABB = _shape_box()
@onready var _shutter: Node3D = $Shutter
@onready var _shutter_rest := _shutter.position
@onready var _drop_sound: SoundCue = $Drop
@onready var _rattle_sound: SoundCue = $Rattle
@onready var _dust: CPUParticles3D = $Dust
@onready var _rest := position
@onready var _glass: StandardMaterial3D = ($Lamp as MeshInstance3D).get_surface_override_material(0)
@onready var _gauge: Node3D = $Gauge
@onready var _fill: Node3D = $Gauge/Fill

var _hover_tween: Tween
var _drop_tween: Tween
var _hovered := false
## The training queue as the last look saw it (-1: not looked yet), the figures ready then, the
## seconds still to train then, and the gauge's full length (s): the queue's total once it started,
## raised by every figure queued since.
var _training := -1
var _army := 0
var _left := 0.0
var _queue_seconds := 0.0
## Shutter clanks played (trainees reported) since the hut was made.
var clanks := 0
var _lamp_tween: Tween
var _gauge_tween: Tween


func _ready() -> void:
	($Watch as Timer).timeout.connect(watch)
	watch()

## Whether the depot belongs on the table for `save`: the war card is stamped.
static func unlocked(save: SaveGame) -> bool:
	return save.stamped.has(WAR_CARD)


## Whether the depot is still to drop in for `save`: unlocked, and its first drop has not played.
static func drops(save: SaveGame) -> bool:
	return unlocked(save) and not save.depot_dropped


## The unit types the depot shows and declarations take for `save`: those IN_SERVICE whose card is stamped.
static func units(save: SaveGame) -> Array[String]:
	var out: Array[String] = []
	for unit in IN_SERVICE:
		if WarRules.unit_unlocked(save, unit):
			out.append(unit)
	return out


## Whether the depot stands on the table as `save` has it (unlocked and landed, or landing).
static func standing(save: SaveGame) -> bool:
	return unlocked(save) and save.depot_dropped


## How many trainees finished between two looks at the queue: figures that left training and joined
## the ready staff (a dismissed trainee leaves training without joining, a dismissed ready one leaves
## the staff).
static func trainees_finished(training_before: int, army_before: int, training_now: int, army_now: int) -> int:
	return mini(maxi(training_before - training_now, 0), maxi(army_now - army_before, 0))


## How full the gauge stands with left s still to train of a queue queue_seconds long (0..1).
static func gauge_fill(left: float, queue_seconds: float) -> float:
	return clampf(1.0 - left / queue_seconds, 0.0, 1.0) if queue_seconds > 0.0 else 0.0


## Looks at the training queue (the Watch timer): the lamp, the gauge, and a clank per trainee done.
func watch() -> void:
	var save := SaveManager.save
	var army := 0
	for count: int in save.army.values():
		army += count
	var training := save.army_training.size()
	var left := 0.0
	var total := 0.0
	for entry: Dictionary in save.army_training:
		left += float(entry.left)
		total += float(entry.get("total", entry.left))
	if _training >= 0:
		for k in trainees_finished(_training, _army, training, army):
			_clank(k * CLANK_GAP)
	if _training < 0 or (training > 0) != (_training > 0):
		_light(training > 0, _training >= 0)
	if training == 0:
		_queue_seconds = 0.0
	elif _queue_seconds <= 0.0:
		_queue_seconds = total
	else:
		_queue_seconds += maxf(left - _left, 0.0)  # Figures queued since: the gauge has further to go.
	_training = training
	_army = army
	_left = left
	_show_gauge(training > 0, gauge_fill(left, _queue_seconds))


## Whether the gauge shows, and how full (0..1).
func gauge() -> float:
	return _fill.scale.x if _gauge.visible else -1.0


## The lamp burns (`on`) or goes out, over LAMP_TIME s when `fade`.
func _light(on: bool, fade: bool) -> void:
	if _lamp_tween != null:
		_lamp_tween.kill()
	var energy := LAMP_ON if on else 0.0
	if not fade:
		_glass.emission_energy_multiplier = energy
		return
	_lamp_tween = create_tween()
	_lamp_tween.tween_property(_glass, "emission_energy_multiplier", energy, LAMP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _show_gauge(on: bool, fill: float) -> void:
	if _gauge_tween != null:
		_gauge_tween.kill()
	var was := _gauge.visible
	_gauge.visible = on
	if not on:
		return
	var to := Vector3(maxf(fill, 0.001), 1.0, 1.0)
	if not was:
		_fill.scale = to
		return
	_gauge_tween = create_tween()
	_gauge_tween.tween_property(_fill, "scale", to, GAUGE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## A trainee reported: `after` s from now the shutter clanks CLANK of the way up and back, with the
## Rattle at half strength. Under a hovering hand the shutter stays up; only the sound plays.
func _clank(after: float) -> void:
	var clank := create_tween()
	clank.tween_interval(after)
	clank.tween_callback(func() -> void:
		clanks += 1
		_rattle_sound.cue(global_position, CLANK))
	var up := _shutter_rest + Vector3.UP * SHUTTER_UP * CLANK
	var from := _shutter_rest
	for k: float in [0.4, 0.3, 0.8, 0.65, 1.0]:
		var to := _shutter_rest.lerp(up, k) + Vector3.FORWARD * RATTLE * CLANK * (1.0 - k)
		clank.tween_method(_clank_to, from, to, HOVER_TIME / 4.0)
		from = to
	clank.tween_method(_clank_to, from, _shutter_rest, HOVER_TIME / 4.0)  # And down again.


func _clank_to(at: Vector3) -> void:
	if not _hovered:
		_shutter.position = at


## Whether a ray (the mouse at the map) is on the depot, where it stands at rest: the hover lift
## never takes it out from under the mouse (which would drop it back under it, over and over).
func hit(from: Vector3, dir: Vector3) -> bool:
	if not visible or _drop_tween != null:
		return false
	var inv := (global_transform * transform.affine_inverse() * Transform3D(basis, _rest)).affine_inverse()
	return _box.intersects_ray(inv * from, inv.basis * dir) != null


## The depot drops in: from DROP_FROM above its place, a thud and dust as it lands. Its first drop
## counts as played from here on (save.depot_dropped).
func drop() -> void:
	SaveManager.save.depot_dropped = true
	position = _rest + Vector3.UP * DROP_FROM
	_drop_tween = create_tween()
	_drop_tween.tween_interval(DROP_AFTER)
	_drop_tween.tween_callback(func() -> void:
		show()
		_drop_sound.cue(global_position))
	_drop_tween.tween_property(self, "position", _rest, DROP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_drop_tween.tween_callback(_landed)
	_drop_tween.tween_property(self, "scale", Vector3.ONE, SETTLE_TIME).from(SQUASH) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_drop_tween.finished.connect(func() -> void: _drop_tween = null)


## Whether its drop is playing now.
func dropping() -> bool:
	return _drop_tween != null


## The mouse is on it (`on`) or has left: it lifts and its shutter rattles up, or both settle.
func hover(on: bool) -> void:
	if _drop_tween != null:
		return
	_hovered = on
	if _hover_tween != null:
		_hover_tween.kill()
	_hover_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(self, "position", _rest + Vector3.UP * (HOVER_LIFT if on else 0.0), HOVER_TIME)
	var up := _shutter_rest + Vector3.UP * SHUTTER_UP
	if not on:
		_hover_tween.parallel().tween_property(_shutter, "position", _shutter_rest, HOVER_TIME)
		return
	# The shutter catches twice on its way up, rattling in its rails.
	_rattle_sound.cue(global_position)
	_hover_tween.chain()
	for k: float in [0.4, 0.3, 0.8, 0.65, 1.0]:
		_hover_tween.tween_property(_shutter, "position", _shutter_rest.lerp(up, k) + Vector3.FORWARD * RATTLE * (1.0 - k), HOVER_TIME / 4.0)


func _landed() -> void:
	_dust.restart()


func _shape_box() -> AABB:
	var shape := $Body3D/Shape as CollisionShape3D
	var size := (shape.shape as BoxShape3D).size
	return AABB(shape.position - size / 2.0, size)
