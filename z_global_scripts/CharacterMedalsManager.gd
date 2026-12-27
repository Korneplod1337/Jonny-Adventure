extends Node

## Прогресс медалей за прохождение локаций каждым персонажем,
## глобальный unlock локаций, скины и последний выбранный персонаж.
## user://character_medals.cfg
##   секция персонажа: medal_1 … medal_6, medal_final, selected_skin, skin_<id>=true
##   секция _locations: max_unlocked (1…7)
##   секция _selection: last_character, all_characters_unlocked
## Windows: %APPDATA%\Godot\app_userdata\Jonny adventure\character_medals.cfg

var SAVE_PATH := Coop.profile("user://character_medals.cfg")
const LOCATIONS_SECTION := "_locations"
const SELECTION_SECTION := "_selection"
const MEDAL_COUNT := 7
const LOCATION_COUNT := 7
const DEFAULT_MAX_UNLOCKED_LOCATION := 1
const DEFAULT_SKIN_ID := "default"

## false = бета: все локации открыты, медали не выдаются, люк всегда ведёт дальше.
## true = релиз: гейт локаций, медали и экран победы на frontier.
var PROGRESSION_ENABLED := GameState.RELEASE_MODE or Coop.enabled

## Все персонажи с медалями прогресса локаций.
const CHARACTER_IDS: Array[String] = [
	"Jonny",
	"Jonnytta",
	"Jovita",
	"JonnyAlt",
	"JonnyttaAlt",
	"Jo",
	"John",
	"Joker",
	"Joab",
	"Joaquin",
]

var _medals: Dictionary = {}
## Биты медалей, которые ещё не показывали в меню выбора героя.
var _pending_medals: Dictionary = {}
## character_id -> Array[String] unlocked skin ids (explicit unlocks in save).
var _unlocked_skins: Dictionary = {}
## character_id -> selected skin id.
var _selected_skins: Dictionary = {}
var _last_character: String = ""
var _all_characters_unlocked := false
## 1-based: сколько локаций доступно глобально (1 = только подвал).
var _max_unlocked_location: int = DEFAULT_MAX_UNLOCKED_LOCATION


func _ready() -> void:
	load_medals()
	ensure_all_characters()
	call_deferred("_check_final_medal_achievements")


func get_all_character_ids() -> Array[String]:
	return CHARACTER_IDS.duplicate()


func get_save_path() -> String:
	return ProjectSettings.globalize_path(SAVE_PATH)


## 0-based индекс локации по этажу.
## Локация 1: этажи 0–3; дальше по 2 этажа на локацию.
func location_index_for_floor(floor_index: int) -> int:
	if floor_index < 4:
		return 0
	return int(floor_index - 2) / 2


func get_max_unlocked_location() -> int:
	if not PROGRESSION_ENABLED:
		return LOCATION_COUNT
	return _max_unlocked_location


func is_location_unlocked(location_1based: int) -> bool:
	if not PROGRESSION_ENABLED:
		return true
	return location_1based >= 1 and location_1based <= _max_unlocked_location


## Разблокирует локацию (1-based). Возвращает true, если это новый unlock.
func unlock_location(location_1based: int) -> bool:
	if not PROGRESSION_ENABLED:
		return false
	if location_1based < 1 or location_1based > LOCATION_COUNT:
		return false
	if location_1based <= _max_unlocked_location:
		return false
	_max_unlocked_location = location_1based
	save_medals()
	return true


func get_medals(character_id: String) -> Array:
	_ensure_character(character_id)
	return _medals[character_id].duplicate()


func is_medal_unlocked(character_id: String, index: int) -> bool:
	var medals := get_medals(character_id)
	if index < 0 or index >= medals.size():
		return false
	return medals[index]


func take_pending_medals(character_id: String) -> int:
	var pending := int(_pending_medals.get(character_id, 0))
	if pending != 0:
		_pending_medals[character_id] = 0
		save_medals()
	return pending


func _update_medal(character_id: String, index: int, unlocked: bool) -> void:
	if _medals[character_id][index] == unlocked:
		return
	_medals[character_id][index] = unlocked
	var pending := int(_pending_medals.get(character_id, 0))
	var bit := 1 << index
	_pending_medals[character_id] = (pending | bit) if unlocked else (pending & ~bit)


func set_medal(character_id: String, index: int, unlocked: bool) -> void:
	_ensure_character(character_id)
	if index < 0 or index >= MEDAL_COUNT:
		return
	_update_medal(character_id, index, unlocked)
	save_medals()
	if index == MEDAL_COUNT - 1 and unlocked:
		_check_final_medal_achievements()


func set_medals_for_character(character_id: String, medals: Array) -> void:
	_ensure_character(character_id)
	for i in mini(medals.size(), MEDAL_COUNT):
		_update_medal(character_id, i, bool(medals[i]))
	save_medals()
	_check_final_medal_achievements()


func unlock_all_medals() -> void:
	for character_id in CHARACTER_IDS:
		_ensure_character(character_id)
		for i in MEDAL_COUNT:
			_update_medal(character_id, i, true)
	save_medals()
	_check_final_medal_achievements()


func _check_final_medal_achievements() -> void:
	if not AchivStatsRegistry.TRACKING_ENABLED:
		return
	var completed := 0
	for character_id in CHARACTER_IDS:
		if is_medal_unlocked(character_id, MEDAL_COUNT - 1):
			completed += 1
	if completed > 0:
		AchievementManager.unlock_achievement("gamer")
	if completed == CHARACTER_IDS.size():
		AchievementManager.unlock_achievement("korneplods_lover")


func unlock_all_characters() -> void:
	_all_characters_unlocked = true
	save_medals()


func are_all_characters_unlocked() -> bool:
	return _all_characters_unlocked


## Выдаёт медаль за локацию (0-based: 0…5 малые, 6 — финальная).
func award_location_medal(character_id: String, location_0based: int) -> void:
	if not PROGRESSION_ENABLED:
		return
	if location_0based < 0 or location_0based >= MEDAL_COUNT:
		return
	set_medal(character_id, location_0based, true)


## Разблокировки персонажей/локаций после прохождения локации.
func notify_location_completed(
	character_id: String,
	completed_location_1based: int,
	_newly_unlocked_next: bool
) -> void:
	if not PROGRESSION_ENABLED:
		return
	if completed_location_1based >= 1:
		AchievementManager.unlock_achievement("unlock_arid_membrane")
	if completed_location_1based >= 3:
		AchievementManager.unlock_achievement("unlock_forest_gear")
	if completed_location_1based >= 4:
		AchievementManager.unlock_achievement("unlock_jovita")
	if completed_location_1based >= 4 and character_id == "Jonny":
		AchievementManager.unlock_achievement("unlock_jonny_alt")
	if completed_location_1based >= 4 and character_id == "Jonnytta":
		AchievementManager.unlock_achievement("unlock_jonnytta_alt")
	# Jo: медаль локации 5 (index 4) у Jonny и Jonnytta.
	if is_medal_unlocked("Jonny", 4) and is_medal_unlocked("Jonnytta", 4):
		AchievementManager.unlock_achievement("unlock_jo")
	# Joaquin: медаль локации 6 (index 5) у всех, кроме него.
	var all_loc6 := true
	for other_id in CHARACTER_IDS:
		if other_id == "Joaquin":
			continue
		if not is_medal_unlocked(other_id, 5):
			all_loc6 = false
			break
	if all_loc6:
		AchievementManager.unlock_achievement("unlock_joaquin")
	try_unlock_joab_from_run()


## 4 чёрных зелья за забег + люк или победа.
func try_unlock_joab_from_run() -> void:
	var pot_data: Dictionary = StatsManager.get_stat_display("death_potions_picked")
	if float(pot_data.get("value", 0.0)) >= 4.0:
		AchievementManager.unlock_achievement("unlock_joab")


func try_unlock_john_from_player(player: Node) -> void:
	if player == null:
		return
	var hp_lvl := float(player.get("hit_points_level"))
	var max_hp := int(player.get("max_hp"))
	var computed_hp := int(StatManager.get_stat(player, "hp"))
	if hp_lvl >= 10.0 or max_hp >= 14 or computed_hp >= 14:
		AchievementManager.unlock_achievement("unlock_john")


func get_last_character() -> String:
	return _last_character


func set_last_character(character_id: String) -> void:
	_last_character = character_id
	save_medals()


func get_selected_skin(character_id: String) -> String:
	_ensure_character(character_id)
	return str(_selected_skins.get(character_id, DEFAULT_SKIN_ID))


func set_selected_skin(character_id: String, skin_id: String) -> void:
	_ensure_character(character_id)
	if skin_id.is_empty():
		skin_id = DEFAULT_SKIN_ID
	_selected_skins[character_id] = skin_id
	save_medals()


func is_skin_unlocked(character_id: String, skin_id: String, unlocked_by_default: bool = false) -> bool:
	if skin_id.is_empty():
		return false
	if unlocked_by_default or skin_id == DEFAULT_SKIN_ID:
		return true
	_ensure_character(character_id)
	var list: Array = _unlocked_skins.get(character_id, [])
	return skin_id in list


func unlock_skin(character_id: String, skin_id: String) -> void:
	if skin_id.is_empty():
		return
	_ensure_character(character_id)
	var list: Array = _unlocked_skins.get(character_id, [])
	if skin_id in list:
		return
	list.append(skin_id)
	_unlocked_skins[character_id] = list
	save_medals()


## Создаёт файл и пустые записи для всех персонажей, если их ещё нет.
func ensure_all_characters() -> void:
	ensure_characters(CHARACTER_IDS)


## Добавляет записи для переданных id + всех из CHARACTER_IDS.
func ensure_characters(character_ids: Array = []) -> void:
	var changed := not FileAccess.file_exists(SAVE_PATH)
	var all_ids: Array[String] = []
	for id in CHARACTER_IDS:
		all_ids.append(id)
	for id in character_ids:
		var character_id := str(id)
		if character_id.is_empty() or character_id in all_ids:
			continue
		all_ids.append(character_id)
	for character_id in all_ids:
		if not _medals.has(character_id):
			_ensure_character(character_id)
			changed = true
	if changed:
		save_medals()


func load_medals() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		_max_unlocked_location = DEFAULT_MAX_UNLOCKED_LOCATION
		_last_character = ""
		_all_characters_unlocked = false
		return
	_medals.clear()
	_pending_medals.clear()
	_unlocked_skins.clear()
	_selected_skins.clear()
	for section in config.get_sections():
		if section == LOCATIONS_SECTION or section == SELECTION_SECTION:
			continue
		var entry: Array = []
		for i in range(6):
			entry.append(config.get_value(section, "medal_%d" % (i + 1), false))
		entry.append(config.get_value(section, "medal_final", false))
		_medals[section] = entry
		_pending_medals[section] = int(config.get_value(section, "pending_medals", 0))
		_selected_skins[section] = str(config.get_value(section, "selected_skin", DEFAULT_SKIN_ID))
		var unlocked: Array = []
		for key in config.get_section_keys(section):
			var key_str := str(key)
			if key_str.begins_with("skin_") and bool(config.get_value(section, key_str, false)):
				unlocked.append(key_str.trim_prefix("skin_"))
		_unlocked_skins[section] = unlocked
	_last_character = str(config.get_value(SELECTION_SECTION, "last_character", ""))
	_all_characters_unlocked = bool(config.get_value(SELECTION_SECTION, "all_characters_unlocked", false))
	if config.has_section_key(LOCATIONS_SECTION, "max_unlocked"):
		_max_unlocked_location = clampi(
			int(config.get_value(LOCATIONS_SECTION, "max_unlocked", DEFAULT_MAX_UNLOCKED_LOCATION)),
			DEFAULT_MAX_UNLOCKED_LOCATION,
			LOCATION_COUNT
		)
	else:
		_max_unlocked_location = _infer_max_unlocked_from_medals()
		save_medals()


func _infer_max_unlocked_from_medals() -> int:
	var max_unlocked := DEFAULT_MAX_UNLOCKED_LOCATION
	for character_id in _medals.keys():
		var medals: Array = _medals[character_id]
		for i in medals.size():
			if not bool(medals[i]):
				continue
			if i >= LOCATION_COUNT - 1:
				max_unlocked = maxi(max_unlocked, LOCATION_COUNT)
			else:
				max_unlocked = maxi(max_unlocked, i + 2)
	return clampi(max_unlocked, DEFAULT_MAX_UNLOCKED_LOCATION, LOCATION_COUNT)


func save_medals() -> void:
	var config := ConfigFile.new()
	for character_id in _medals.keys():
		for i in range(6):
			config.set_value(character_id, "medal_%d" % (i + 1), _medals[character_id][i])
		config.set_value(character_id, "medal_final", _medals[character_id][6])
		config.set_value(character_id, "pending_medals", _pending_medals.get(character_id, 0))
		config.set_value(
			character_id,
			"selected_skin",
			str(_selected_skins.get(character_id, DEFAULT_SKIN_ID))
		)
		var unlocked: Array = _unlocked_skins.get(character_id, [])
		for skin_id in unlocked:
			config.set_value(character_id, "skin_%s" % str(skin_id), true)
	config.set_value(LOCATIONS_SECTION, "max_unlocked", _max_unlocked_location)
	config.set_value(SELECTION_SECTION, "last_character", _last_character)
	config.set_value(SELECTION_SECTION, "all_characters_unlocked", _all_characters_unlocked)
	config.save(SAVE_PATH)


func _ensure_character(character_id: String) -> void:
	if character_id.is_empty():
		return
	if not _medals.has(character_id):
		_medals[character_id] = []
		_medals[character_id].resize(MEDAL_COUNT)
		_medals[character_id].fill(false)
	if not _unlocked_skins.has(character_id):
		_unlocked_skins[character_id] = []
	if not _selected_skins.has(character_id):
		_selected_skins[character_id] = DEFAULT_SKIN_ID
