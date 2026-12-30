extends Node

var SAVE_PATH := Coop.profile("user://stats.cfg")

var stats := {}
var show_full_collection := false
var _distance_run_id := ""
var _distance_run_meters := 0.0


signal stat_changed(stat_name: String, new_value: float)


func _ready() -> void:
	_init_stats_from_registry()
	load_statistic()


func _init_stats_from_registry() -> void:
	stats.clear()
	for key in AchivStatsRegistry.STATS.keys():
		var entry: Dictionary = AchivStatsRegistry.STATS[key]
		stats[key] = {
			"value": 0.0,
			"desc": entry.get("desc", key),
			"show_in_menu": entry.get("show_in_menu", false),
			"custom_display": entry.get("custom_display", ""),
		}


func load_statistic() -> void:
	var config = ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		show_full_collection = config.get_value("collection", "show_all", false)
		_distance_run_id = str(config.get_value("distance_checkpoint", "run_id", ""))
		_distance_run_meters = float(config.get_value("distance_checkpoint", "meters", 0.0))
		for key in stats.keys():
			if _is_run_scoped(key):
				continue
			if config.has_section_key("stats", key):
				stats[key]["value"] = config.get_value("stats", key, 0)


func save_statistic() -> Error:
	var config = ConfigFile.new()
	config.set_value("collection", "show_all", show_full_collection)
	for key in stats.keys():
		if _is_run_scoped(key):
			continue
		config.set_value("stats", key, stats[key]["value"])
	config.set_value("distance_checkpoint", "run_id", _distance_run_id)
	config.set_value("distance_checkpoint", "meters", _distance_run_meters)
	return RunSave.save_config_atomically(config, SAVE_PATH)


func credit_checkpoint_distance(run_id: String, meters: float) -> void:
	if not AchivStatsRegistry.TRACKING_ENABLED:
		return
	# Cumulative within one run; record the credited amount alongside the profile total.
	meters = snappedf(meters, 0.001)
	var credited := _distance_run_meters if run_id == _distance_run_id else 0.0
	var delta := meters - credited
	if delta < 0.0005:
		return
	var previous_run := _distance_run_id
	var previous_meters := _distance_run_meters
	var previous_total: float = stats["distance_traveled"]["value"]
	_distance_run_id = run_id
	_distance_run_meters = meters
	stats["distance_traveled"]["value"] = previous_total + delta
	if save_statistic() != OK:
		_distance_run_id = previous_run
		_distance_run_meters = previous_meters
		stats["distance_traveled"]["value"] = previous_total
		push_error("Could not save distance for run checkpoint")
		return
	stat_changed.emit("distance_traveled", stats["distance_traveled"]["value"])


func capture_run_stats() -> Dictionary:
	var result := {}
	for key in stats:
		if _is_run_scoped(key):
			result[key] = stats[key]["value"]
	return result


func restore_run_stats(saved: Dictionary) -> void:
	for key in saved:
		if stats.has(key) and _is_run_scoped(key):
			set_statistic_value(key, float(saved[key]))


func add_statistic_progress(key: String, value: float) -> void:
	if GameState.in_tutorial:
		return
	if not AchivStatsRegistry.TRACKING_ENABLED:
		return
	if stats.has(key):
		Coop.credit(["stat", key, value])
		stats[key]["value"] += value
		stat_changed.emit(key, stats[key]["value"])
		if not _is_run_scoped(key):
			save_statistic()


## Жёстко выставить значение (например bank_loyalty = bank_coins).
## Не зависит от TRACKING_ENABLED — зеркало состояния банка должно работать всегда.
func set_statistic_value(key: String, value: float) -> void:
	if not stats.has(key):
		return
	stats[key]["value"] = value
	stat_changed.emit(key, stats[key]["value"])
	if not _is_run_scoped(key):
		save_statistic()


func reset_run_stats() -> void:
	for key in stats.keys():
		if _is_run_scoped(key):
			stats[key]["value"] = 0.0


func _is_run_scoped(key: String) -> bool:
	var entry: Dictionary = AchivStatsRegistry.STATS.get(key, {})
	return entry.get("run_scoped", false)


func get_stat_display(key: String) -> Dictionary:
	return stats.get(key, {})


func get_menu_stat_keys() -> Array[String]:
	return AchivStatsRegistry.get_menu_stat_keys()
