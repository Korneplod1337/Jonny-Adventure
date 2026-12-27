extends RefCounted

const SCENE_PATH := "res://Tutorial/tutorial.tscn"
const MENU_PATH := "res://menu_scripts/main_menu.tscn"
const SAVE_PATH := "user://tutorial.cfg"


static func is_completed() -> bool:
	var config := ConfigFile.new()
	return config.load(Coop.profile(SAVE_PATH)) == OK and bool(config.get_value("tutorial", "completed", false))


static func complete() -> Error:
	var config := ConfigFile.new()
	config.load(Coop.profile(SAVE_PATH))
	config.set_value("tutorial", "completed", true)
	var error := RunSave.save_config_atomically(config, Coop.profile(SAVE_PATH))
	if error != OK:
		push_error("Could not save tutorial completion: %s" % error_string(error))
	return error


static func record_secret_wall() -> void:
	var config := ConfigFile.new()
	config.load(Coop.profile(SAVE_PATH))
	if config.get_value("secrets", "wall_broken", false):
		return
	config.set_value("secrets", "wall_broken", true)
	var error := RunSave.save_config_atomically(config, Coop.profile(SAVE_PATH))
	if error != OK:
		push_error("Could not save tutorial secret wall: %s" % error_string(error))


static func has_all_secrets() -> bool:
	# Обе секретные находки уже сохраняются в профиле как открытые предметы.
	if not ItemManager.is_unlocked("beaverleg") or not ItemManager.is_unlocked("beaver_head"):
		return false
	var config := ConfigFile.new()
	return config.load(Coop.profile(SAVE_PATH)) == OK and bool(config.get_value("secrets", "wall_broken", false))
