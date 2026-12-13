extends Control

@onready var quit_confirm: Control = %QuitConfirm
@onready var page: Control = $Page
@onready var settings_ui: Control = $SettingsUi
@onready var credits_ui: Control = $CreditsUi
@onready var chapter_select: ChapterSelect = $ChapterSelect
## The menu's binder thumps open on Esc and shut (a little lower) whenever it closes.
@onready var _open_sound: AudioStreamPlayer = $OpenSound
@onready var _close_sound: AudioStreamPlayer = $CloseSound
## The panel of each layer, topmost first: a click outside the shown one closes that layer.
@onready var _panels: Array[Control] = [$ChapterSelect/Center/Page, $CreditsUi/Page, $SettingsUi/Page, $Page/Card]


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


## A click on the grey beside the panel closes the topmost layer, like Esc (and like the Files):
## a sub-screen goes back to the menu page, the page closes the menu. Clicks on a panel stay there.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	for panel in _panels:
		if panel.is_visible_in_tree():
			if not panel.get_global_rect().has_point(button.global_position):
				close_top()
				accept_event()
			return


## Closes the topmost layer: an open sub-screen back to the page, else the whole menu.
func close_top() -> void:
	if settings_ui.visible or credits_ui.visible or chapter_select.visible:
		settings_ui.go_back()
		credits_ui.go_back()
		chapter_select.go_back()
	else:
		close()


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


## Opens the quit dialog with when the game was last saved, worked out once now (no live count).
func _on_quit_clicked() -> void:
	$QuitConfirm/Panel.set_note(saved_ago(SaveManager.saved_at, int(Time.get_unix_time_from_system())))
	quit_confirm.show()


## The quit dialog's note for a save written at `saved_at` (Unix s, 0 never) seen at `now`: whole
## seconds under a minute, then whole minutes under an hour, then whole hours.
static func saved_ago(saved_at: int, now: int) -> String:
	if saved_at <= 0:
		return TranslationServer.translate("menu.neverSaved")
	var seconds := maxi(now - saved_at, 0)
	var amount := seconds
	var unit := "second"
	if seconds >= 3600:
		amount = floori(seconds / 3600.0)
		unit = "hour"
	elif seconds >= 60:
		amount = floori(seconds / 60.0)
		unit = "minute"
	var key := "menu.%s%s" % [unit, "" if amount == 1 else "s"]
	return TranslationServer.translate("menu.savedAgo") % (TranslationServer.translate(key) % amount)


func _on_quit_confirmed() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
