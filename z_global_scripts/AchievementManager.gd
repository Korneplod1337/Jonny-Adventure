extends Node

var SAVE_PATH := Coop.profile("user://achievements.cfg")
const TutorialProgress := preload("res://Tutorial/tutorial_progress.gd")
const RELEASE_ACHIEVEMENT := "Alpha test"
const TUTORIAL_BLOCKED_ACHIEVEMENTS := ["first_kill", "first_item", "First time"]

var achievements := {}
var stat_to_achievements := {}


signal achievement_unlocked(data: String)


func _ready() -> void:
	achievements = AchivStatsRegistry.build_achievements_data()
	stat_to_achievements = AchivStatsRegistry.build_stat_to_achievements()
	load_achievements()
	StatsManager.stat_changed.connect(_on_stat_changed)
	# StatsManager грузится после нас — перепроверяем пороги на следующем кадре.
	call_deferred("_recheck_stat_achievements")
	call_deferred("_apply_location_unlocks_from_achievements")
	call_deferred("_check_achievement_count")
	call_deferred("_check_trader_achievement")
	call_deferred("check_tutorial_secrets")


func on_hud_ready() -> void:
	unlock_achievement(RELEASE_ACHIEVEMENT)


func _apply_location_unlocks_from_achievements() -> void:
	for ach_id in AchivStatsRegistry.LOCATION_UNLOCKS.keys():
		if not is_unlocked(ach_id):
			continue
		var loc: int = int(AchivStatsRegistry.LOCATION_UNLOCKS[ach_id])
		CharacterMedalsManager.unlock_location(loc)

func _on_stat_changed(stat_name: String, new_value: float) -> void:
	if not AchivStatsRegistry.TRACKING_ENABLED:
		return
	if stat_to_achievements.has(stat_name):
		for ach_key in stat_to_achievements[stat_name]:
			check_achievement(ach_key, new_value)
	if stat_name in RunSave.LOYALTY_STATS:
		_check_trader_achievement()


func _recheck_stat_achievements() -> void:
	for stat_name in stat_to_achievements.keys():
		var stat_data: Dictionary = StatsManager.get_stat_display(stat_name)
		var value := float(stat_data.get("value", 0.0))
		for ach_key in stat_to_achievements[stat_name]:
			check_achievement(ach_key, value)


func check_achievement(key: String, stat_value: float) -> void:
	var ach = achievements.get(key)
	if ach and not ach["unlocked"] and stat_value >= ach["goal"]:
		unlock_achievement(key)


func _check_trader_achievement() -> void:
	if not AchivStatsRegistry.TRACKING_ENABLED or is_unlocked("trader"):
		return
	var lowest_approval := INF
	for stat_name in RunSave.LOYALTY_STATS:
		var stat_data: Dictionary = StatsManager.get_stat_display(stat_name)
		lowest_approval = minf(lowest_approval, float(stat_data.get("value", 0.0)))
	check_achievement("trader", lowest_approval)


func check_tutorial_secrets() -> void:
	if not AchivStatsRegistry.TRACKING_ENABLED or is_unlocked("mystery_knowledge"):
		return
	if TutorialProgress.has_all_secrets():
		unlock_achievement("mystery_knowledge")


func unlock_achievement(key: String) -> void:
	if not AchivStatsRegistry.TRACKING_ENABLED:
		return
	if GameState.in_tutorial and key in TUTORIAL_BLOCKED_ACHIEVEMENTS:
		return
	if key == RELEASE_ACHIEVEMENT and not GameState.RELEASE_MODE:
		return
	Coop.credit(["achievement", key])
	_unlock_achievement_internal(key)


func record_weapon_attack_kills(kill_count: int) -> void:
	if not AchivStatsRegistry.TRACKING_ENABLED or GameState.in_tutorial:
		return
	for key in AchivStatsRegistry.WEAPON_MULTIKILL_ACHIEVEMENTS:
		check_achievement(key, kill_count)


func _check_achievement_count() -> void:
	if not AchivStatsRegistry.TRACKING_ENABLED or is_unlocked("devils_devil"):
		return
	var unlocked_count := 0
	for key in achievements:
		if key != "devils_devil" and is_unlocked(key):
			unlocked_count += 1
	check_achievement("devils_devil", unlocked_count)


## Обходит TRACKING_ENABLED — для читкодов / дебага.
func force_unlock_achievement(key: String) -> void:
	_unlock_achievement_internal(key)


func force_unlock_all() -> void:
	for key in achievements.keys():
		_unlock_achievement_internal(key)


func _unlock_achievement_internal(key: String) -> void:
	var ach = achievements.get(key)
	if not ach or ach["unlocked"]:
		return
	ach["unlocked"] = true
	save_achievements()
	if AchivStatsRegistry.LOCATION_UNLOCKS.has(key):
		var loc: int = int(AchivStatsRegistry.LOCATION_UNLOCKS[key])
		CharacterMedalsManager.unlock_location(loc)
	# Всегда уведомляем слушателей (ItemManager / EquipManager / меню).
	# HUD сам игнорирует пустой путь и "-".
	achievement_unlocked.emit(ach["popup_window"])
	_check_achievement_count()


func is_unlocked(key: String) -> bool:
	var ach = achievements.get(key)
	return ach.get("unlocked", false) if ach else false


func load_achievements() -> void:
	var config = ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	for key in achievements.keys():
		achievements[key]["unlocked"] = config.get_value("achievements", key + "_unlocked", false)


func save_achievements() -> void:
	var config = ConfigFile.new()
	for key in achievements.keys():
		config.set_value("achievements", key + "_unlocked", achievements[key]["unlocked"])
	config.save(SAVE_PATH)
