class_name ScheduleCell
extends Button
## One picture on the handling schedule: a cabbage kind (`kind`, HandSchedule.KINDS) in the lab
## hands' (`research`) or hired hands' half. Clicked, the sheet strikes or clears it. Struck: the
## picture pales under a red NOT TO BE HANDLED. A kind the schedule does not list yet is
## faint, with a padlock, and takes no click. Instance schedule_cell.tscn and set kind, research,
## caption, ink and picture_scale.

## The printed cabbage's ink when the kind is not listed yet, and how much of it shows when struck.
const FAINT := Color(0.13, 0.15, 0.14, 0.2)
const STRUCK := 0.4
## Struck, the stamp lands: from LAND_SCALE down to size in LAND_TIME, at a random tilt up to
## LAND_TILT (degrees), its ink from LAND_INK to full. The picture pales and a cleared stamp fades
## in FADE_TIME.
const LAND_SCALE := 1.25
const LAND_TIME := 0.09
const LAND_TILT := 4.0
const LAND_INK := 0.6
const FADE_TIME := 0.12

@export var kind := "regular"
@export var research := false
## The kind's name under the picture.
@export var caption := "PLAIN"
## The picture's ink (the kind's colour) and its size (a mini is printed smaller).
@export var ink := Color(0.33, 0.6, 0.18)
@export var picture_scale := 1.0

@onready var _picture: TextureRect = $Picture
@onready var _name: Label = $Name
@onready var _stamp: Label = $Stamp

## What it shows (-1 nothing yet, 0 not listed, 1 listed, 2 struck): it only animates on a change.
var _state := -1
var _landing: Tween


func _ready() -> void:
	_name.text = caption
	_picture.scale = Vector2.ONE * picture_scale


## Shows the cell for a kind that is `listed` (else faint and padlocked) and `struck` or not.
func show_state(listed: bool, struck: bool) -> void:
	disabled = not listed
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if listed else Control.CURSOR_ARROW
	_name.modulate.a = 1.0 if listed else 0.4
	$Lock.visible = not listed
	var state := (2 if struck else 1) if listed else 0
	if state == _state:
		return
	var animate := _state > 0 and state > 0  # Struck or cleared by a click, not a first show.
	_state = state
	if _landing != null:
		_landing.kill()
	var look := Color(ink, STRUCK if struck else 1.0) if listed else FAINT
	_stamp.scale = Vector2.ONE
	_stamp.modulate.a = 1.0
	_stamp.visible = state == 2 or animate
	if not animate:
		_picture.modulate = look
		return
	_landing = create_tween().set_parallel()
	_landing.tween_property(_picture, "modulate", look, FADE_TIME)
	if state == 2:
		_stamp.pivot_offset = _stamp.size / 2.0
		_stamp.rotation = deg_to_rad(randf_range(-LAND_TILT, LAND_TILT))
		_stamp.scale = Vector2.ONE * LAND_SCALE
		_stamp.modulate.a = LAND_INK
		_landing.tween_property(_stamp, "scale", Vector2.ONE, LAND_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_landing.tween_property(_stamp, "modulate:a", 1.0, LAND_TIME)
	else:
		_landing.tween_property(_stamp, "modulate:a", 0.0, FADE_TIME)
		_landing.chain().tween_callback(_stamp.hide)
