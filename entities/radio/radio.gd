class_name Radio
extends Node3D
## The desk radio: a Bakelite set left of the inbox tray. It drops onto the desk once desk card
## `radio` is stamped and plays every song in MUSIC_DIR in name order, round and round, through the
## Radio bus (old-set filter, switchable in the settings). The top key plays or stops it (fading,
## save.radio_on), the bottom key skips to the next song (save.songs_skipped). A song crossfades
## into the next one at its end and on a skip. The amber window shows the track number, dim while
## stopped. Bought and stopped, the silence is counted (save.radio_silent). While a war is on it fades
## out and pauses (the fight has its own songs) and picks the song up again afterwards, only if it was on.
## While it is heard, a few faint music notes drift up off the grille (Notes), a touch more on loud bits.


const MUSIC_DIR := "res://assets/audio/music/radio/"
const EXTENSIONS: PackedStringArray = ["ogg", "mp3", "wav"]
## Seconds for one song to hand over to the next, and for play/stop to fade in or out.
const CROSSFADE := 1.8
const FADE := 0.8
## Below this linear gain a player counts as silent.
const QUIET := 0.0001
const DROP_HEIGHT := 1.6
const DROP_TIME := 0.45
## How far a key sinks when pressed (bone space, -Y is down).
const KEY_DEPTH := 0.024
const AMBER := Color(1, 0.62, 0.18, 1)
const AMBER_OFF := Color(0.5, 0.3, 0.09, 1)
## Play: the window warms like a valve, a beat late (s). A skip rolls the digits over like a drum
## (out, then in, s); a song ending on its own only dims the window for a moment.
const WARM_DELAY := 0.1
const ROLL_OUT := 0.06
const ROLL_IN := 0.09
const DIP := 0.06
## The notes show while the play/stop fade is above NOTES_LEVEL and the Radio bus (with the buses it
## sends into, Master aside) is louder than NOTES_DB: a stopped, paused, muted or slid-down radio has none.
const NOTES_LEVEL := 0.05
const NOTES_DB := -50.0
## The notes' rate follows the Radio bus's peak (dB): quiet bits at NOTES_RATE.x, loud ones at y.
const NOTES_RATE := Vector2(0.5, 1.0)
const NOTES_PEAK := Vector2(-40.0, -12.0)

var _tracks: Array[AudioStream] = []
## The player the current song is on; the other one fades out the song before.
var _cur := 0
## Crossfade progress, 0 (just started) to 1 (the old song is gone).
var _mix := 1.0
## Play/stop fade, 0 silent to 1 full.
var _level := 0.0
## The two keys' caps (BoneKey): sink a little hovered, bottom out pressed, spring back.
var _keys := {}
## The window's warm/cool fade (one at a time).
var _glow: Tween
## The track number's roll or dim (a new one takes over).
var _flipping: Tween

@onready var _players: Array[AudioStreamPlayer] = [$SongA, $SongB]
@onready var _skeleton: Skeleton3D = $Model/Armature/Skeleton3D
@onready var _window: Label3D = $Track
@onready var _notes: GPUParticles3D = $Notes
@onready var _rest := position


func _ready() -> void:
	for path in track_paths(ResourceLoader.list_directory(MUSIC_DIR)):
		_tracks.append(load(MUSIC_DIR + path))
	$PlayKey/Interactable.grabbed.connect(_toggle)
	$SkipKey/Interactable.grabbed.connect(_skip)
	for key: String in ["PlayKey", "SkipKey"]:
		var cap := BoneKey.new(self, _skeleton, key, Vector3.DOWN * KEY_DEPTH)
		_keys[key] = cap
		var hit: Interactable = get_node(key + "/Interactable")
		hit.grabbed.connect(cap.press.bind(true))
		hit.released.connect(cap.press.bind(false))
		hit.hovered.connect(_hover_key.bind(key, true))
		hit.unhovered.connect(_hover_key.bind(key, false))
	var save := SaveManager.save
	if _tracks.size() > 0:
		save.radio_track = posmod(save.radio_track, _tracks.size())
	_show_track()
	if bought(save):
		_start()
	else:
		visible = false
		_enable_keys(false)
		position = _rest + Vector3.UP * 10.0


func _process(delta: float) -> void:
	var save := SaveManager.save
	if not visible:
		if bought(save):
			_drop()
		return
	save.radio_silent = silent_after(save.radio_silent, delta, bought(save), save.radio_on)
	var on := playing(save.radio_on, LateGame.at_war)
	_level = move_toward(_level, 1.0 if on else 0.0, delta / FADE)
	_mix = move_toward(_mix, 1.0, delta / CROSSFADE)
	# Faded out: pause, so play picks the song up where it stopped.
	for player in _players:
		player.stream_paused = _level <= 0.0
	var song := _players[_cur]
	var old := _players[1 - _cur]
	if _mix >= 1.0 and old.playing:
		old.stop()
	if on and song.stream != null and _mix >= 1.0 \
			and (not song.playing or song.get_playback_position() >= song.stream.get_length() - CROSSFADE):
		_change(next_track(save.radio_track, _tracks.size()), false)
	song.volume_db = linear_to_db(maxf(fade_gain(_mix) * _level, QUIET))
	old.volume_db = linear_to_db(maxf(fade_gain(1.0 - _mix) * _level, QUIET))
	_show_notes(delta)


## Notes on while it is heard; off, the ones in the air finish their drift.
func _show_notes(delta: float) -> void:
	_notes.emitting = notes_show(_level if not _tracks.is_empty() else 0.0, bus_gain_db(&"Radio"))
	var bus := AudioServer.get_bus_index(&"Radio")
	var peak := AudioServer.get_bus_peak_volume_left_db(bus, 0) if bus >= 0 else -200.0
	var rate := remap(clampf(peak, NOTES_PEAK.x, NOTES_PEAK.y), NOTES_PEAK.x, NOTES_PEAK.y, NOTES_RATE.x, NOTES_RATE.y)
	_notes.amount_ratio = move_toward(_notes.amount_ratio, rate, delta)


## Whether the notes show: the radio faded in (`level`, 0..1) and its bus heard (`gain_db`).
static func notes_show(level: float, gain_db: float) -> bool:
	return level > NOTES_LEVEL and gain_db > NOTES_DB


## How loud bus `bus_name` reaches Master (dB): its volume and every bus it sends into, each one's
## Duck (Mix's Amplify) while on; -INF if any of them is muted. Master is the player's whole game.
static func bus_gain_db(bus_name: StringName) -> float:
	var gain := 0.0
	var bus := AudioServer.get_bus_index(bus_name)
	while bus > 0:
		if AudioServer.is_bus_mute(bus):
			return -INF
		gain += AudioServer.get_bus_volume_db(bus)
		for i in AudioServer.get_bus_effect_count(bus):
			var effect := AudioServer.get_bus_effect(bus, i)
			if effect is AudioEffectAmplify and AudioServer.is_bus_effect_enabled(bus, i):
				gain += (effect as AudioEffectAmplify).volume_db
		bus = AudioServer.get_bus_index(AudioServer.get_bus_send(bus))
	return gain


## Whether the radio is heard: switched on and no war on (a war only pauses it, never switches it on).
static func playing(on: bool, at_war: bool) -> bool:
	return on and not at_war


static func bought(save: SaveGame) -> bool:
	return save.stamped.has("radio")


## The playable audio files in a directory listing, in name order.
static func track_paths(files: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for file in files:
		if EXTENSIONS.has(file.get_extension().to_lower()):
			out.append(file)
	out.sort()
	return out


## The track after `index` of `count`, back to the first after the last (0 with none).
static func next_track(index: int, count: int) -> int:
	return 0 if count <= 0 else (index + 1) % count


## Equal-power crossfade: the incoming song's gain at progress `t` (0..1); the outgoing one
## plays at fade_gain(1 - t), so the sum of powers stays 1 and the handover has no dip.
static func fade_gain(t: float) -> float:
	return sin(clampf(t, 0.0, 1.0) * PI / 2.0)


## save.radio_silent after `delta` seconds: it only counts while the radio is bought and stopped.
static func silent_after(silent: float, delta: float, is_bought: bool, on: bool) -> float:
	return silent + delta if is_bought and not on else silent


## The song on the current player (at the start), with no handover.
func _start() -> void:
	var song := _players[_cur]
	if _tracks.is_empty():
		return
	song.stream = _tracks[SaveManager.save.radio_track]
	song.play()


## Song `index` starts on the free player and the current one fades out under it. The window's
## number rolls over (`tumble`, a skip) or just dims a moment (the song ended on its own).
func _change(index: int, tumble: bool) -> void:
	SaveManager.save.radio_track = index
	_flip(tumble)
	if _tracks.is_empty():
		return
	_cur = 1 - _cur
	_mix = 0.0
	var song := _players[_cur]
	song.stream = _tracks[index]
	song.volume_db = linear_to_db(QUIET)
	song.play()


func _toggle() -> void:
	var save := SaveManager.save
	save.radio_on = not save.radio_on
	$Click.cue($PlayKey.global_position)
	_warm(save.radio_on)


func _skip() -> void:
	SaveManager.save.songs_skipped += 1
	$Click.cue($SkipKey.global_position)
	_change(next_track(SaveManager.save.radio_track, _tracks.size()), true)


## Hovered, the key's cap sinks a little under the fingertip with a quiet metal tick.
func _hover_key(key: String, on: bool) -> void:
	if on:
		$HoverTick.cue(get_node(key).global_position)
	(_keys[key] as BoneKey).hover(on)


func _show_track() -> void:
	_show_number()
	_window.modulate = AMBER if SaveManager.save.radio_on else AMBER_OFF


func _show_number() -> void:
	_window.text = "%02d" % (SaveManager.save.radio_track + 1)


## The window fades with the sound (FADE): on, it warms like a valve, a beat late; off, it drops
## fast and glows faintly a while.
func _warm(on: bool) -> void:
	if _glow != null:
		_glow.kill()
	_glow = create_tween()
	if on:
		_glow.tween_property(_window, "modulate", AMBER, FADE - WARM_DELAY).set_delay(WARM_DELAY) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_glow.tween_property(_window, "modulate", AMBER_OFF, FADE).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


## The track number changes: on a skip the digits roll over like a drum (squashed flat, swapped,
## back up); on its own the window only dims for a moment as the number changes.
func _flip(tumble: bool) -> void:
	if _flipping != null:
		_flipping.kill()
		_window.scale.y = 1.0
	_flipping = create_tween()
	var tween := _flipping
	if tumble:
		# Never a zero scale: a flat basis can't be inverted.
		tween.tween_property(_window, "scale:y", 0.02, ROLL_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(_show_number)
		tween.tween_property(_window, "scale:y", 1.0, ROLL_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		var lit := _window.modulate
		tween.tween_property(_window, "modulate", lit.darkened(0.4), DIP)
		tween.tween_callback(_show_number)
		tween.tween_property(_window, "modulate", lit, DIP)


func _enable_keys(on: bool) -> void:
	$PlayKey/Interactable.enabled = on
	$SkipKey/Interactable.enabled = on


func _drop() -> void:
	visible = true
	position = _rest + Vector3.UP * DROP_HEIGHT
	var tween := create_tween()
	tween.tween_property(self, "position", _rest, DROP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_enable_keys(true)
		$Dust.restart()
		$Thud.cue(global_position)
		_start())
	tween.tween_property($Model, "scale", Vector3(1.06, 0.8, 1.06), 0.06)
	tween.tween_property($Model, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
