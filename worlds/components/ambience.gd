extends AudioStreamPlayer
## The office room tone: loops PATH on the SFX bus, but only while no music runs. It fades out
## (FADE seconds) when the radio plays and back in when it stops. PATH is a 60 s cut of the
## fluorescent-hum take in assets/audio/sources/office_roomtone, 3 s crossfade at the seam.
## A MINUTE'S SILENCE (the SURVEY sheet's button, research/chapter4-survey.md section 6): while the
## survey clock is before save.silence_until, the radio's music fades out over FADE (the Radio bus) and
## the room tone plays; then the music comes back.

const PATH := "res://assets/audio/ambience/office_roomtone.ogg"
const FADE := 1.0
const QUIET := 0.0001
## How long A MINUTE'S SILENCE keeps the music off, in survey seconds (silence_until = now + SILENCE).
const SILENCE := 60.0
const MUSIC_BUS := &"Radio"

## Full level, under the radio and the effects.
@export var level_db := -8.0

var _level := 0.0
## The radio's music level under a silence, 0 silent to 1 full.
var _music := 1.0
## The radio was shot in the ending (entities/ending/): no more music, the room tone plays for good.
var radio_gone := false


func _ready() -> void:
	if not ResourceLoader.exists(PATH):
		return
	stream = load(PATH)
	stream.set("loop", true)
	_level = 1.0 if plays(SaveManager.save) else 0.0
	volume_db = linear_to_db(maxf(_level, QUIET)) + level_db
	play()


func _process(delta: float) -> void:
	var quiet := silenced(SaveManager.save)
	var music := move_toward(_music, 0.0 if quiet else 1.0, delta / FADE)
	if music != _music:
		_music = music
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(MUSIC_BUS), linear_to_db(maxf(_music, QUIET)))
	if stream == null:
		return
	_level = move_toward(_level, 1.0 if radio_gone or quiet or plays(SaveManager.save) else 0.0, delta / FADE)
	volume_db = linear_to_db(maxf(_level, QUIET)) + level_db
	stream_paused = _level <= 0.0


## The room tone only plays while the radio isn't playing music.
static func plays(save: SaveGame) -> bool:
	return not (Radio.bought(save) and save.radio_on)


## Whether a silence that lasts until survey second `until` holds the music off at survey second `now`.
static func silent(until: float, now: float) -> bool:
	return now < until


## Whether A MINUTE'S SILENCE is on in `save` (no silence_until in an older save: never).
static func silenced(save: SaveGame) -> bool:
	var until: Variant = save.get("silence_until")
	return until != null and silent(float(until), save.survey_time)
