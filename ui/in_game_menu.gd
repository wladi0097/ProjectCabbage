extends Control

@onready var quit_confirm: Control = %QuitConfirm
@onready var page: Control = $Page
@onready var settings_ui: Control = $SettingsUi
@onready var credits_ui: Control = $CreditsUi
@onready var chapter_select: ChapterSelect = $ChapterSelect
## The menu's binder thumps open on Esc and shut (a little lower) whenever it closes.
@onready var _open_sound: AudioStreamPlayer = $OpenSound
@onready var _close_sound: AudioStreamPlayer = $CloseSound


## CHAPTERS shows once the game has been finished (ChapterSelect.unlock).
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_node_ready():
		%Chapters.visible = ChapterSelect.is_unlocked()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		_toggle_fullscreen()
	elif event.is_action_pressed("ui_cancel"):
		if visible:
			close()
		else:
			show()
			_open_sound.play()
	else:
		return
	get_viewport().set_input_as_handled()


func close() -> void:
	if visible:
		_close_sound.play()
	settings_ui.go_back()
	credits_ui.go_back()
	chapter_select.go_back()
	quit_confirm.hide()
	hide()


func _toggle_fullscreen() -> void:
	var settings := SaveManager.settings
	settings.screen_mode = SettingsResource.toggled_screen_mode(settings.screen_mode)
	SaveManager.write_settings()


func _on_continue_clicked() -> void:
	close()


func _on_settings_clicked() -> void:
	page.hide()
	settings_ui.enable()


func _on_chapters_clicked() -> void:
	page.hide()
	chapter_select.enable()


func _on_credits_clicked() -> void:
	page.hide()
	credits_ui.enable()


func _on_quit_confirmed() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
