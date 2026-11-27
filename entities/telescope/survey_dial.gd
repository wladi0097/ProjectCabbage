class_name SurveyDial
extends Control
## THE SURVEY's filing dial (TelescopeView's `%Dial`, over the eyepiece so its vignette never dims
## it; shown with the board): three stops, SYSTEM, GALAXY, UNIVERSE, turned one way only. The current tier's stop is marked; its seal shows once the
## tier can be filed (Survey.can_seal: three quarters of its bodies and its boss ours). Turning to
## GALAXY is slice 2: for now TURN only answers with a line. TelescopeView hands it the `survey`.

## Seconds the dial's answer stays on its slip.
const LINE_TIME := 4.0
const REFUSED := "FILING REFUSED. THE SYSTEM IS NOT YET THREE QUARTERS OURS, OR THE SUN OBJECTS."
const PENDING := "GALAXY FILING RECEIVED. IT IS AWAITING A DEPARTMENT THAT DOES NOT EXIST YET."

var survey: Survey
var _line_left := 0.0

@onready var _stops: Array[Label] = [%System, %Galaxy, %Universe]
@onready var _seal: Label = %Seal
@onready var _turn: Button = %Turn
@onready var _line: Label = %Line


func _ready() -> void:
	_turn.pressed.connect(turn)


func _process(delta: float) -> void:
	var tier := survey.tier if survey != null else 0
	for i in _stops.size():
		_stops[i].modulate.a = 1.0 if i == tier else 0.35
	_seal.visible = survey != null and survey.can_seal()
	_line_left -= delta
	_line.visible = _line_left > 0.0


## The player turns the dial: slice 1 answers only (GALAXY opens in slice 2).
func turn() -> void:
	_line.text = PENDING if survey != null and survey.can_seal() else REFUSED
	_line_left = LINE_TIME
	_line.visible = true
