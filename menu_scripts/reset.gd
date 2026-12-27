extends Button

const SETTINGS_PATH := "user://settings.cfg"
const TutorialProgress := preload("res://Tutorial/tutorial_progress.gd")

const FILES_TO_WIPE := [
	"user://stats.cfg",
	"user://achievements.cfg",
	"user://items.cfg",
	"user://equip.cfg",
	"user://character_medals.cfg",
	"user://game_state.cfg",
	TutorialProgress.SAVE_PATH,
]


func _on_pressed() -> void:
	$ResetConfirmation.popup_centered()
	$ResetConfirmation.get_cancel_button().grab_focus()


func _on_reset_confirmed() -> void:
	if RunSave.clear_checkpoint() != OK:
		return
	for original in FILES_TO_WIPE + ["user://dance_records.cfg"]:
		var path := Coop.profile(original)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

	_set_first_time(true)
	get_tree().quit()


func _set_first_time(value: bool) -> void:
	var config := ConfigFile.new()
	config.load(Coop.profile(SETTINGS_PATH))
	config.set_value("settings", "first", value)
	config.save(Coop.profile(SETTINGS_PATH))
