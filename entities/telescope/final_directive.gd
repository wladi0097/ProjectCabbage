class_name FinalDirective
extends Node3D
## FINAL DIRECTIVE: HOME MARKET (research/chapter4-survey.md §6, the survey's last card). Stamped,
## it plays once: the hand is locked, the telescope opens on THE HEAD OFFICE turning to the camera and
## firing (TelescopeView.final_directive), the view cuts to the desk, and a green beam falls from the
## sky past the window into the street (`Beam`, shining `Flash` as it lands). Where it lands the
## street, its crates and the building across it take the cabbage-leaf skin (the Convertibles of
## group STREET, rippling out from here) and the sky turns cabbage green. The tape prints the
## closing lines (CLOSING), save.finale_done is set and the hand is free: the gun card is dealt
## (UpgradeDesk `finale`) and chapter 5's ending takes it from there. Deadpan: no shake, no fire, one
## clean beam and a slow green spread. Loaded after it played, the street and sky are cabbage already.

const CARD := "final_directive"
## The street's Convertibles (MainStoryWorld: Room/street, Room/crates, Room/facade). Not the ending's
## groups: the gun never aims at them, and their hit boxes are switched off (_quiet).
const STREET := &"home_market"
## The stamped form reaches the spike before the telescope opens (s).
const START_AFTER := 1.2
## The beam falls from its top to the street over BEAM_FALL s, holds BEAM_HOLD s and thins away
## over BEAM_FADE s; the flash fades with it.
const BEAM_FALL := 0.45
const BEAM_HOLD := 0.8
const BEAM_FADE := 1.2
## The buzz thins away with the beam by this many dB, then stops.
const BUZZ_FADE_DB := 30.0
## Low and short-ranged (the scene's Flash: street and crates, not the office wall or the blinds).
const FLASH_ENERGY := 2.5
## The sky's cabbage green (top, horizon), reached over SKY_TIME s.
const SKY_TOP := Color(0.36, 0.56, 0.24)
const SKY_HORIZON := Color(0.56, 0.7, 0.38)
const SKY_TIME := 2.5
## After the cut the desk camera glides over LOOK_TIME s to `Watch`, looking out of the window at a
## point LOOK_ABOVE m over the street where the beam lands; it glides home (twice as slow) after SETTLE.
const LOOK_TIME := 0.8
const LOOK_ABOVE := 0.35
## The pause after the spread before the camera glides home and the hand is free (s): held a beat
## longer on the converted street so the payoff reads.
const SETTLE := 2.5
## The survey tape's closing lines, after the directive's own (TelescopeView.FINALE_TAPE).
const CLOSING: Array[String] = ["HOME MARKET CONVERTED.", "THE HEAD OFFICE DOES NOT FIRE ON THE HEAD OFFICE.",
		"ALL INCIDENTS CLOSED. FILE RETURNED TO THE BOARD."]

@export var telescope: Telescope
@export var environment: WorldEnvironment

## Playing now (from the stamp until the hand is free).
var running := false
var _own_sky := false

@onready var beam: MeshInstance3D = $Beam
@onready var buzz: AudioStreamPlayer = $Buzz
@onready var flash: OmniLight3D = $Flash
@onready var _beam_rest := beam.transform


func _ready() -> void:
	beam.visible = false
	flash.light_energy = 0.0
	_quiet.call_deferred()
	if SaveManager.save.finale_done:
		_convert_street.call_deferred(true)


## Freed mid-sequence (quit to the menu): the hand is not left locked.
func _exit_tree() -> void:
	if running:
		Hand.locked = false


## Whether the directive plays now for `save`: its card is stamped and it has not played out.
static func due(save: SaveGame) -> bool:
	return save.stamped.has(CARD) and not save.finale_done


func _process(_delta: float) -> void:
	if not running and due(SaveManager.save) and telescope != null:
		play()


## The whole directive (await it).
func play() -> void:
	running = true
	Hand.locked = true
	await get_tree().create_timer(START_AFTER, false).timeout
	var view := telescope.get_node(^"View/View") as TelescopeView
	await view.final_directive()
	var camera := get_viewport().get_camera_3d()
	var desk := camera.global_transform if camera != null else Transform3D()
	if camera != null:  # From the desk the street lies under the window's top edge: the camera looks out.
		var look := create_tween()
		look.tween_property(camera, "global_transform", watch_view(), LOOK_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await look.finished
	await _fall()
	await get_tree().create_timer(SETTLE, false).timeout
	if camera != null:
		var back := create_tween()
		back.tween_property(camera, "global_transform", desk, LOOK_TIME * 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await back.finished
	close_file(SaveManager.save)
	SaveManager.log_event("event", "home_market")
	Hand.locked = false
	running = false


## The directive has played out for `save`: it is counted (directives_issued) and taped with the
## closing lines, all at once with the finale done (the gun card is dealt from here), so a run quit
## mid-sequence and played again counts it once.
static func close_file(save: SaveGame) -> void:
	ConsolidatedReadout.tape(save, TelescopeView.finale_line(save))
	save.directives_issued += 1
	for line in CLOSING:
		ConsolidatedReadout.tape(save, TranslationServer.translate(line))
	save.finale_done = true


## The beam falls past the window: its foot runs down from the top to here, the flash comes up as it
## lands, the street converts, and it thins away.
func _fall() -> void:
	beam.visible = true
	$Hum.play()
	buzz.play()  # THE HEAD OFFICE's fluorescent buzz, as long as the beam is in the street.
	var fall := create_tween()
	fall.tween_method(_beam_foot, 1.0, 0.0, BEAM_FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fall.finished
	$Impact.play()
	$Grab.play()
	flash.light_energy = FLASH_ENERGY
	_convert_street(false)
	var fade := create_tween().set_parallel()
	fade.tween_property(flash, "light_energy", 0.0, BEAM_HOLD + BEAM_FADE)
	fade.tween_method(_beam_width, 1.0, 0.0, BEAM_FADE).set_delay(BEAM_HOLD)
	fade.tween_property(buzz, "volume_db", buzz.volume_db - BUZZ_FADE_DB, BEAM_FADE).set_delay(BEAM_HOLD)
	var loud := buzz.volume_db
	await fade.finished
	buzz.stop()
	buzz.volume_db = loud
	beam.visible = false
	beam.transform = _beam_rest


## Where the desk camera looks out of the window from: `Watch` (in the scene), turned to a point
## LOOK_ABOVE over where the beam lands.
func watch_view() -> Transform3D:
	var from := ($Watch as Node3D).global_position
	return Transform3D(Basis.looking_at(global_position + Vector3.UP * LOOK_ABOVE - from), from)


## The beam's foot `k` of the way up its length (1: all up at the top, 0: on the street).
func _beam_foot(k: float) -> void:
	var length := _beam_rest.basis.get_scale().y
	var shown := maxf(length * (1.0 - k), 0.001)
	beam.transform = Transform3D(_beam_rest.basis.orthonormalized().scaled(Vector3(_beam_rest.basis.get_scale().x, shown, _beam_rest.basis.get_scale().z)),
			_beam_rest.origin + Vector3.UP * (length - shown) / 2.0)


## The beam thinned to `k` of its width.
func _beam_width(k: float) -> void:
	var size := _beam_rest.basis.get_scale()
	beam.transform = Transform3D(_beam_rest.basis.orthonormalized().scaled(Vector3(size.x * maxf(k, 0.001), size.y, size.z * maxf(k, 0.001))),
			_beam_rest.origin)


## The street, its crates and the building across take the leaf skin from where the beam landed,
## and the sky turns green (`instant`: a load, at once).
func _convert_street(instant: bool) -> void:
	for convertible in get_tree().get_nodes_in_group(STREET):
		convertible.convert_at(global_position, instant)
	var sky := sky_material()
	if sky == null:
		return
	if instant:
		sky.sky_top_color = SKY_TOP
		sky.sky_horizon_color = SKY_HORIZON
		return
	var tween := create_tween().set_parallel()
	tween.tween_property(sky, "sky_top_color", SKY_TOP, SKY_TIME)
	tween.tween_property(sky, "sky_horizon_color", SKY_HORIZON, SKY_TIME)


## The world's sky (ProceduralSkyMaterial), or null. Its own copy: the scene's environment is shared
## with the next load of the world (a new game after the ending must open on a grey sky).
func sky_material() -> ProceduralSkyMaterial:
	if environment == null or environment.environment == null or environment.environment.sky == null:
		return null
	if not _own_sky:
		_own_sky = true
		environment.environment = environment.environment.duplicate(true)
	return environment.environment.sky.sky_material as ProceduralSkyMaterial


## The street's hit boxes are off the gun's layer for good: they are no target in the ending.
func _quiet() -> void:
	for convertible in get_tree().get_nodes_in_group(STREET):
		var body := convertible.get("body") as CollisionObject3D
		if body != null:
			body.collision_layer = 0
