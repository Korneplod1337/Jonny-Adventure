extends SceneTree

## --headless --script res://tests/achievements_ui.gd
## Use an isolated APPDATA directory named jonny-ach-ui-test.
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
	if "/jonny-ach-ui-test/" not in OS.get_user_data_dir().replace("\\", "/"):
		quit(2)
		return
	var ach = root.get_node("AchievementManager")
	for key in ach.achievements:
		ach.achievements[key]["unlocked"] = true
	root.size = Vector2i(1280, 720)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var host := Control.new()
	host.size = Vector2(1280, 720)
	layer.add_child(host)
	var menu := Control.new()
	menu.size = Vector2(1280, 720)
	menu.set_script(load("res://menu_scripts/achiv_menu.gd"))
	host.add_child(menu)
	await process_frame
	await process_frame
	var viewport_size: Vector2 = root.get_visible_rect().size
	check(viewport_size.x >= 1280.0 and viewport_size.y >= 720.0, "test viewport size")
	check(menu.get_child_count() == ach.achievements.size(), "all achievements listed")
	var tooltip: PanelContainer = menu._tooltip
	var grid: GridContainer = menu._tooltip_grid
	check(is_instance_valid(tooltip) and grid != null and tooltip.get_parent() == layer, "tooltip created outside scroll clip")

	var required_names := {
		"fCasino": ["Pacifist Contract", "One Bullet Cult", "Curse Gravity Boots", "Stillness Rune"],
		"long_distance": ["Door Sacraments", "War Banner", "Long Shadow"],
		"gamer": ["Reverse Trigger"],
		"killer": ["Shatter Scope", "Rime Boots", "Absolute Zero"],
		"trader_minigames": ["Generate Shield When Still", "Dragon Shield"],
		"unlock_arid_membrane": ["Glacial Core", "Jonnytta"],
	}
	for ach_id in required_names:
		var rewards: Array = menu._get_unlock_reward_names(ach_id)
		for required_name in required_names[ach_id]:
			check(required_name in rewards, "%s reward %s" % [ach_id, required_name])
	for ach_id in ["unlock_arid_membrane", "unlock_forest_gear", "fCasino", "killer"]:
		var rewards: Array = menu._get_unlock_reward_names(ach_id)
		var description: String = ach.achievements[ach_id]["desc"]
		menu._on_icon_hover(description, rewards)
		await process_frame
		await process_frame
		check(tooltip.visible and grid.visible, ach_id + " tooltip visible")
		check(grid.columns >= 2 and grid.columns <= 3, ach_id + " tooltip columns 2-3")
		check(grid.get_child_count() == rewards.size(), ach_id + " all reward labels present")
		var rect := Rect2(tooltip.global_position, tooltip.size)
		check(tooltip.size.y <= viewport_size.y - 24.0 and tooltip.size.x <= viewport_size.x,
				"%s tooltip fits viewport (size %s)" % [ach_id, tooltip.size])
		check(rect.position.x >= -0.5 and rect.position.y >= -0.5
				and rect.end.x <= viewport_size.x + 0.5 and rect.end.y <= viewport_size.y + 0.5,
				"%s tooltip stays on screen (%s)" % [ach_id, rect])
		var font_size: int = (grid.get_child(0) as Control).get_theme_font_size("font_size") if grid.get_child_count() > 0 else 0
		check(font_size >= menu.TOOLTIP_MIN_FONT_SIZE, ach_id + " readable font")
	menu._on_icon_unhover()
	check(not tooltip.visible, "tooltip hides on unhover")
	layer.queue_free()
	await process_frame
	print("ACHIEVEMENTS UI: ", checks, " checks, failures: ", failures)
	quit(1 if failures else 0)
