extends SceneTree

## --headless --script res://tests/achievements_rules.gd
## Use an isolated APPDATA directory named jonny-ach-test.
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _run() -> void:
	if "/jonny-ach-test/" not in OS.get_user_data_dir().replace("\\", "/"):
		quit(2)
		return
	var ach = root.get_node("AchievementManager")
	var stats = root.get_node("StatsManager")
	var state = root.get_node("GameState")
	var gear = root.get_node("EquipManager")
	var registry = load("res://z_global_scripts/AchivementAndStatsRegistry.gd")
	var registry_state = root.get_node("AchivStatsRegistry")
	var tracking_before: bool = registry_state.TRACKING_ENABLED
	var tutorial_before: bool = state.in_tutorial
	registry_state.TRACKING_ENABLED = true
	var blocked := ["first_kill", "first_item", "First time"]
	var required := {
		"fCasino": ["Pacifist_Contract", "One_Bullet_Cult", "Curse_Gravity_Boots", "Stillness_Rune"],
		"long_distance": ["Door_Sacraments", "War_Banner", "LongShadow"],
		"gamer": ["Reverse_Trigger"],
		"killer": ["Shatter_Scope", "Rime_Boots", "AbsoluteZero"],
		"trader_minigames": ["Still_Shield"],
		"unlock_arid_membrane": ["Glacial_Core"],
	}
	for key in blocked + required.keys():
		ach.achievements[key]["unlocked"] = false
	gear.update_unlocks()
	var signals: Array = []
	var on_unlocked := func(popup_path: String) -> void:
		signals.append(popup_path)
	ach.achievement_unlocked.connect(on_unlocked)

	var kills_before := float(stats.stats["kills"]["value"])
	var items_before := float(stats.stats["items_equipped"]["value"])
	state.in_tutorial = true
	stats.add_statistic_progress("kills", 1)
	stats.add_statistic_progress("items_equipped", 1)
	check(stats.stats["kills"]["value"] == kills_before, "tutorial does not count kills")
	check(stats.stats["items_equipped"]["value"] == items_before, "tutorial does not count items")
	for key in blocked:
		ach.unlock_achievement(key)
		check(not ach.is_unlocked(key), "tutorial blocks direct unlock " + key)
	ach.check_achievement("first_kill", 999)
	ach.check_achievement("first_item", 999)
	check(not ach.is_unlocked("first_kill") and not ach.is_unlocked("first_item"), "tutorial blocks threshold unlock")
	check(signals.is_empty(), "tutorial emits no blocked achievement popup")
	for id in ["Pacifist_Contract", "One_Bullet_Cult", "Curse_Gravity_Boots", "Stillness_Rune"]:
		check(not gear.is_unlocked(id), "tutorial does not unlock gear " + id)

	state.in_tutorial = false
	stats.add_statistic_progress("kills", 1)
	check(ach.is_unlocked("first_kill"), "first kill unlocks after tutorial")
	stats.add_statistic_progress("items_equipped", 1)
	check(ach.is_unlocked("first_item"), "iron luck unlocks after tutorial")
	ach.unlock_achievement("First time")
	check(ach.is_unlocked("First time"), "first time unlocks after tutorial")
	check(signals.size() >= 3, "normal achievements still emit popups")

	for key in required:
		for id in required[key]:
			check(not gear.is_unlocked(id), "%s starts locked for %s" % [id, key])
		if key != "fCasino":
			ach._unlock_achievement_internal(key)
		else:
			ach.unlock_achievement(key)
		for id in required[key]:
			check(gear.is_unlocked(id), "%s unlocks %s" % [key, id])
			for pool_name in ["treasure", "armory", "ability", "all"]:
				for entry in gear.POOLS[pool_name]:
					if entry["id"] == id:
						check(entry["weight"] == 10.0, "%s weight after %s in %s" % [id, key, pool_name])
	check(not registry.EQUIP_UNLOCKS["unlock_forest_gear"].has("Still_Shield"),
			"still shield not tied to forest gear")
	check(registry.CHARACTER_UNLOCKS.get("unlock_arid_membrane", []) == ["Jonnytta"],
			"first boss unlocks Jonnytta")
	ach.achievement_unlocked.disconnect(on_unlocked)
	registry_state.TRACKING_ENABLED = tracking_before
	state.in_tutorial = tutorial_before
	print("ACHIEVEMENTS: ", checks, " checks, failures: ", failures)
	quit(1 if failures else 0)
