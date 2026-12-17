extends AudioStreamPlayer
## The office room tone: loops PATH on the SfxRoom bus (heard at every table), but only while no music runs. It fades out
## (FADE seconds) when the radio plays and back in when it stops. PATH is a 60 s cut of the
## fluorescent-hum take in assets/audio/sources/office_roomtone, 3 s crossfade at the seam.
## A MINUTE'S SILENCE (the SURVEY sheet's button, research/chapter4-survey.md section 6): while
## SurveyTree.is_silent (play_seconds under save.silence_until), the radio's music fades out over FADE
## (Mix hold `silence` on the Radio bus, never its volume) and the room tone plays; then the music comes back.

const PATH := "res://assets/audio/ambience/office_roomtone.ogg"
const FADE := 1.0
const QUIET := 0.0001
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
	var quiet := SaveManager.save.silence_until > SaveManager.save.play_seconds  # SurveyTree.is_silent
	var music := move_toward(_music, 0.0 if quiet else 1.0, delta / FADE)
	if music != _music:
		_music = music
		Mix.hold(&"silence", {MUSIC_BUS: Vector2(linear_to_db(maxf(_music, QUIET)), 0.0)} if _music < 1.0 else {})
	if stream == null:
		return
	_level = move_toward(_level, 1.0 if radio_gone or quiet or plays(SaveManager.save) else 0.0, delta / FADE)
	volume_db = linear_to_db(maxf(_level, QUIET)) + level_db
	stream_paused = _level <= 0.0


## The room tone only plays while the radio isn't playing music.
static func plays(save: SaveGame) -> bool:
	return not (Radio.bought(save) and save.radio_on)

