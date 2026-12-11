extends Button
## A menu button with its own typewriter hover tick and key click (feel_off: UiFeel leaves it alone,
## so it never ticks twice). `clicked` fires on the press down; it never locks, so fast clicks all count.

signal clicked

@onready var hover_audio: AudioStreamPlayer = $HoverAudio
@onready var click_audio: AudioStreamPlayer = $ClickAudio


func _on_mouse_entered() -> void:
	hover_audio.play()


func _on_button_down() -> void:
	click_audio.play()
	clicked.emit()
