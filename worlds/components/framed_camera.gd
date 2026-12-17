extends Camera3D
## Keeps the authored 16:9 view fully visible on every screen shape. Wider screens see more
## at the sides (up to ultrawide, black bars beyond), narrower screens see more above and below.

const SAFE_ASPECT := 16.0 / 9.0
## Real "21:9" panels are wider than 21/9 = 2.33 (2560x1080 = 2.37, 3440x1440 = 2.39, 3840x1600 =
## 2.4); a 2.33 cap gave them thin black bars that cut into edge UI (the SURVEY tab). 32:9 still bars.
const MAX_ASPECT := 12.0 / 5.0
const BASE_SIZE := Vector2i(1920, 1080)
## A shake (shake) swings the view this far (h_offset/v_offset, m: about 3 px on the desk at 1080p)
## for SHAKE_TIME s, dying out; SHAKE_HZ swings a second. A stronger shake (strength > 1) swings
## `strength` times as far and, to read as weight rather than jitter, lasts sqrt(strength) times as
## long at 1/sqrt(strength) the swings.
const SHAKE_AMOUNT := 0.004
const SHAKE_TIME := 0.15
const SHAKE_HZ := 28.0

@onready var _vertical_fov := fov
## Seconds into the running shake (INF: none), the offset it adds now, the offsets under it (rest) and
## the offsets it left last frame: changed since, something else set them and they are the new rest.
var _shake_t := INF
var _strength := 1.0
var _shook := Vector2.ZERO
var _under := Vector2.ZERO
var _left := Vector2(NAN, NAN)


func _ready() -> void:
	get_window().size_changed.connect(_reframe)
	_reframe()
	process_priority = 1000  # After anything else that moves the offsets this frame.


## A tiny decaying shake of the view (a stamp's contact), unless the player turned camera shake off.
## It only adds to the offsets and ends exactly where it began. `strength`: see SHAKE_AMOUNT.
func shake(strength := 1.0) -> void:
	if SettingsResource.camera_shake_allowed():
		_shake_t = 0.0
		_strength = strength


## How long a shake of `strength` runs (s).
static func shake_time(strength := 1.0) -> float:
	return SHAKE_TIME * sqrt(strength)


## The shake's offset `t` s in: swinging both ways, dying out, exactly zero from shake_time on.
static func shake_at(t: float, strength := 1.0) -> Vector2:
	var time := shake_time(strength)
	if t < 0.0 or t >= time:
		return Vector2.ZERO
	var hz := SHAKE_HZ / sqrt(strength)
	var fade := pow(1.0 - t / time, 2.0)
	return Vector2(sin(TAU * hz * t), sin(TAU * hz * 0.7 * t + 1.0)) * SHAKE_AMOUNT * strength * fade


func _process(delta: float) -> void:
	if _shake_t == INF and _shook == Vector2.ZERO:
		return
	# Rest is what the offsets were under the shake: ours taken off, unless something else has set them
	# since (then its value is the rest).
	var rest := Vector2(h_offset, v_offset)
	if rest.x == _left.x:
		rest.x = _under.x
	if rest.y == _left.y:
		rest.y = _under.y
	_shook = shake_at(_shake_t, _strength)
	_shake_t = INF if _shook == Vector2.ZERO else _shake_t + delta
	_under = rest
	h_offset = rest.x + _shook.x
	v_offset = rest.y + _shook.y
	_left = Vector2(h_offset, v_offset)


static func horizontal_fov(vertical_fov: float, aspect: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(vertical_fov) / 2.0) * aspect))


## The 2D canvas the UI lays out on: the authored 1920x1080, or the widest allowed shape (black
## bars around it) on screens wider than MAX_ASPECT.
static func content_size(aspect: float) -> Vector2i:
	if aspect > MAX_ASPECT + 0.001:
		return Vector2i(roundi(BASE_SIZE.y * MAX_ASPECT), BASE_SIZE.y)
	return BASE_SIZE


func _reframe() -> void:
	var window := get_window()
	if window.size.y == 0:
		return
	var aspect := float(window.size.x) / window.size.y
	var capped := aspect > MAX_ASPECT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP if capped \
			else Window.CONTENT_SCALE_ASPECT_EXPAND
	window.content_scale_size = Vector2i(roundi(BASE_SIZE.y * MAX_ASPECT), BASE_SIZE.y) if capped \
			else BASE_SIZE
	if aspect >= SAFE_ASPECT:
		keep_aspect = KEEP_HEIGHT
		fov = _vertical_fov
	else:
		keep_aspect = KEEP_WIDTH
		fov = horizontal_fov(_vertical_fov, SAFE_ASPECT)
