class_name ChuteSheet
extends Control
## The chute's sheet: opens from the cog on the chute (ChutePanel). It shows the stock only: the
## cabbages in stock, the golden ones among them and the research and rotten ones expected to come
## down from it (CabbageFeeder.expected_kinds, marked ~). It sets how fast the chute releases them (save.chute_rate, up to what the
## conveyors allow) and opens or shuts the chute (save.chute_blocked: the lever's state, both show it).
## Mouse only; X, Esc or a click beside the paper closes it. The game keeps running behind it.

const Feeder := preload("res://worlds/components/cabbage_feeder.gd")
const RATE := "%s a minute"
## The labels that show an estimate.
const ESTIMATES := ["ExpectedResearch", "ExpectedRotten"]

## One rolling figure per count label (unique name -> RollingNumber).
var _rolls := {}

@onready var _open: CheckBox = %Open
@onready var _rate: HSlider = %Rate
@onready var _out: AudioStreamPlayer = $"../SheetOut"
@onready var _back: AudioStreamPlayer = $"../SheetBack"


func _ready() -> void:
	visible = false
	%Close.pressed.connect(close)
	_open.toggled.connect(func(on: bool) -> void: SaveManager.save.chute_blocked = not on)
	_rate.value_changed.connect(func(value: float) -> void:
		Feeder.set_rate(SaveManager.save, value)
		_show(SaveManager.save))
	$Shade.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed:
			close())


## Slides up and fades in (UiFeel.panel_in); while it shows, only brings it up to date.
func open() -> void:
	if not visible or UiFeel.closing(self):
		_out.play()
		visible = true
		UiFeel.panel_in(self)
	_show(SaveManager.save)


## Drops and fades out, faster (UiFeel.panel_out), then hides.
func close() -> void:
	if visible and UiFeel.panel_out(self, hide):
		_back.play()


func _process(_delta: float) -> void:
	if visible:
		_show(SaveManager.save)


## Esc closes it, in _input so it gets Esc before the in-game menu (unhandled) opens.
func _input(event: InputEvent) -> void:
	if visible and not UiFeel.closing(self) and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## The counts each label shows: unique name -> number (the Expected ones are estimates, shown with ~).
static func counts(save: SaveGame) -> Dictionary:
	var expected := Feeder.expected_kinds(save)
	return {Stock = save.stock, GoldenStock = save.golden_stock, ExpectedResearch = expected.research,
		ExpectedRotten = expected.rotten}


func _show(save: SaveGame) -> void:
	_open.set_pressed_no_signal(not save.chute_blocked)
	var all := counts(save)
	for key: String in all:
		if not _rolls.has(key):
			_rolls[key] = RollingNumber.new(all[key])
		var roll: RollingNumber = _rolls[key]
		roll.follow(all[key], self, visible)
		var figure := Num.grouped(roll.value())  # A ledger: every cabbage.
		(get_node("%" + key) as Label).text = "~ " + figure if key in ESTIMATES else figure
	_rate.min_value = Feeder.MIN_RATE
	_rate.max_value = Feeder.top_rate(save)
	_rate.set_value_no_signal(Feeder.rate_of(save))
	%RateValue.text = tr(RATE) % Num.text(roundi(Feeder.rate_of(save)))
	%Top.text = tr(RATE) % Num.text(roundi(Feeder.top_rate(save)))
	%TopRow.visible = save.chute_rate > 0.0  # At the top the rate above says it already.
