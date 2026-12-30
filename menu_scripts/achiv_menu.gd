extends Control

const TOOLTIP_FONT_SIZE := 32
const TOOLTIP_OFFSET := Vector2(32, 40)
const TOOLTIP_MARGIN := 12.0
const TOOLTIP_MAX_WIDTH := 1100.0
const TOOLTIP_DESC_MAX_WIDTH := 760.0
const TOOLTIP_COLUMN_SEPARATION := 24
const TOOLTIP_ROW_SEPARATION := 2
const TOOLTIP_MIN_FONT_SIZE := 18
const TOOLTIP_FONT_PATH := "res://Fonts/JonnyAdventureFont.ttf"

@onready var achievements_container = self

var _tooltip: PanelContainer
var _tooltip_content: VBoxContainer
var _tooltip_desc: Label
var _tooltip_grid: GridContainer
var _tooltip_font: Font


func _ready():
	_setup_tooltip()
	update_achievement_list()
	AchievementManager.achievement_unlocked.connect(_on_achievement_unlocked)

func _on_achievement_unlocked(_popup_path: String) -> void:
	update_achievement_list()

func update_achievement_list():
	_on_icon_unhover()
	for child in achievements_container.get_children():
		achievements_container.remove_child(child)
		child.queue_free()

	var sorted_keys = AchievementManager.achievements.keys()
	sorted_keys.sort_custom(func(a: String, b: String) -> bool:
		var ach_a = AchievementManager.achievements[a]
		var ach_b = AchievementManager.achievements[b]
		if ach_a["unlocked"] != ach_b["unlocked"]:
			return ach_a["unlocked"]
		return ach_a["name"].nocasecmp_to(ach_b["name"]) < 0
	)

	for key in sorted_keys:
		var achievement = AchievementManager.achievements[key]
		var hbox = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		
		var icon = TextureRect.new()
		var icon_path: String = achievement["unlocked_icon"] if achievement["unlocked"] \
			else "res://image/achievements/menu_achiv/lock_achiv.png"
		if icon_path == "" or icon_path == "-" or not ResourceLoader.exists(icon_path, "Texture2D"):
			icon_path = "res://image/achievements/menu_achiv/non_image.png"
		icon.texture = load(icon_path)
		icon.custom_minimum_size = Vector2(96, 96)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

		var rewards: Array[String] = []
		if achievement["unlocked"]:
			rewards = _get_unlock_reward_names(key)
		var description: String = achievement["desc"]
		if not description.is_empty() or not rewards.is_empty():
			icon.mouse_filter = Control.MOUSE_FILTER_STOP
			icon.mouse_entered.connect(_on_icon_hover.bind(description, rewards))
			icon.mouse_exited.connect(_on_icon_unhover)
		else:
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		
		var label = Label.new()
		var font = load("res://Fonts/JonnyAdventureFont2.ttf")
		label.add_theme_font_override('font', font)
		label.text = achievement["name"]
		label.add_theme_color_override("font_color", Color(0, 0, 0))
		label.add_theme_font_size_override('font_size', 48)
		
		
		hbox.add_child(icon)
		hbox.add_child(label)
		achievements_container.add_child(hbox)


func _get_unlock_reward_names(ach_id: String) -> Array[String]:
	var names: Array[String] = []
	var seen: Dictionary = {}

	if AchivStatsRegistry.CHARACTER_UNLOCKS.has(ach_id):
		for char_id in AchivStatsRegistry.CHARACTER_UNLOCKS[ach_id]:
			_append_unique(names, seen, str(char_id))

	if AchivStatsRegistry.ITEM_UNLOCKS.has(ach_id):
		for item_id in AchivStatsRegistry.ITEM_UNLOCKS[ach_id]:
			_append_unique(names, seen, _resolve_item_name(str(item_id)))

	if AchivStatsRegistry.EQUIP_UNLOCKS.has(ach_id):
		for equip_id in AchivStatsRegistry.EQUIP_UNLOCKS[ach_id]:
			_append_unique(names, seen, _resolve_equip_name(str(equip_id)))

	if AchivStatsRegistry.LOCATION_UNLOCKS.has(ach_id):
		var loc: int = int(AchivStatsRegistry.LOCATION_UNLOCKS[ach_id])
		_append_unique(names, seen, AchivStatsRegistry.get_location_name(loc))

	return names


func _get_unlock_reward_text(ach_id: String) -> String:
	return "\n".join(_get_unlock_reward_names(ach_id))


func _append_unique(names: Array[String], seen: Dictionary, display_name: String) -> void:
	if display_name == "" or seen.has(display_name):
		return
	seen[display_name] = true
	names.append(display_name)


func _resolve_item_name(item_id: String) -> String:
	for pool in ItemManager.POOLS.values():
		for item in pool:
			if item.id == item_id:
				return _name_from_scene(item.scene, item_id)
	return item_id


func _resolve_equip_name(equip_id: String) -> String:
	for pool in EquipManager.POOLS.values():
		for equip in pool:
			if equip.id == equip_id:
				return _name_from_scene(equip.scene, equip_id)
	return equip_id


func _name_from_scene(scene: PackedScene, fallback: String) -> String:
	var inst: Node = scene.instantiate()
	var display_name := fallback
	if "item_name" in inst and str(inst.item_name) != "" and str(inst.item_name) != "-":
		display_name = str(inst.item_name)
	elif "interact_name" in inst and str(inst.interact_name) != "":
		display_name = str(inst.interact_name)
	inst.free()
	return display_name


func _setup_tooltip() -> void:
	_tooltip_font = load(TOOLTIP_FONT_PATH)
	_tooltip = PanelContainer.new()
	_tooltip.visible = false
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.top_level = true
	_tooltip.z_index = 100

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.101961, 0.101961, 0.180392, 0.92)
	style.set_content_margin_all(8)
	_tooltip.add_theme_stylebox_override("panel", style)

	_tooltip_content = VBoxContainer.new()
	_tooltip_content.add_theme_constant_override("separation", 8)
	_tooltip_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.add_child(_tooltip_content)

	_tooltip_desc = Label.new()
	_tooltip_desc.add_theme_font_override("font", _tooltip_font)
	_tooltip_desc.add_theme_font_size_override("font_size", TOOLTIP_FONT_SIZE)
	_tooltip_desc.add_theme_color_override("font_color", Color(0.95, 0.95, 0.9, 1))
	_tooltip_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_content.add_child(_tooltip_desc)

	_tooltip_grid = GridContainer.new()
	_tooltip_grid.add_theme_constant_override("h_separation", TOOLTIP_COLUMN_SEPARATION)
	_tooltip_grid.add_theme_constant_override("v_separation", TOOLTIP_ROW_SEPARATION)
	_tooltip_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_content.add_child(_tooltip_grid)
	# Keep the tooltip in the menu's CanvasLayer, outside the ScrollContainer clip.
	var tooltip_parent: Node = get_parent()
	var ancestor := get_parent()
	while ancestor != null:
		if ancestor is CanvasLayer:
			tooltip_parent = ancestor
			break
		ancestor = ancestor.get_parent()
	tooltip_parent.add_child.call_deferred(_tooltip)


func _on_icon_hover(description: String, rewards: Array) -> void:
	if _tooltip == null:
		return
	_clear_tooltip_rewards()
	var viewport_size := get_viewport().get_visible_rect().size
	var available_width := minf(TOOLTIP_MAX_WIDTH, viewport_size.x - 2.0 * TOOLTIP_MARGIN)
	var available_height := viewport_size.y - 2.0 * TOOLTIP_MARGIN
	var desc := description.strip_edges()

	var desc_width := 0.0
	if not desc.is_empty():
		desc_width = _tooltip_font.get_string_size(desc, HORIZONTAL_ALIGNMENT_LEFT, -1, TOOLTIP_FONT_SIZE).x
		_tooltip_desc.custom_minimum_size = Vector2(
			clampf(desc_width, 240.0, minf(TOOLTIP_DESC_MAX_WIDTH, available_width)), 0.0)
		_tooltip_desc.text = desc
		_tooltip_desc.visible = true
	else:
		_tooltip_desc.text = ""
		_tooltip_desc.visible = false
		_tooltip_desc.custom_minimum_size = Vector2.ZERO

	var font_size := TOOLTIP_FONT_SIZE
	var columns := _preferred_tooltip_columns(rewards.size())
	if not rewards.is_empty():
		while true:
			var max_reward_width := 0.0
			for reward in rewards:
				max_reward_width = maxf(max_reward_width, _tooltip_font.get_string_size(
					str(reward), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
			columns = _fit_tooltip_columns(columns, max_reward_width, available_width)
			var line_height := _tooltip_font.get_height(font_size) + TOOLTIP_ROW_SEPARATION
			var rows := ceili(float(rewards.size()) / float(columns))
			var desc_height := 0.0
			if not desc.is_empty():
				var desc_lines := maxi(1, ceili(desc_width / maxf(1.0, _tooltip_desc.custom_minimum_size.x)))
				desc_height = _tooltip_font.get_height(TOOLTIP_FONT_SIZE) * desc_lines + 8.0
			if desc_height + rows * line_height + 16.0 <= available_height or font_size <= TOOLTIP_MIN_FONT_SIZE:
				break
			font_size = maxi(TOOLTIP_MIN_FONT_SIZE, font_size - 2)
		_tooltip_grid.columns = columns
		for reward in rewards:
			var reward_label := Label.new()
			reward_label.add_theme_font_override("font", _tooltip_font)
			reward_label.add_theme_font_size_override("font_size", font_size)
			reward_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.9, 1))
			reward_label.text = str(reward)
			reward_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_tooltip_grid.add_child(reward_label)
		_tooltip_grid.visible = true
	else:
		_tooltip_grid.visible = false
	_tooltip.visible = true
	_tooltip.reset_size()
	_position_tooltip()


func _preferred_tooltip_columns(count: int) -> int:
	if count > 8:
		return 3
	if count > 2:
		return 2
	return 1


func _fit_tooltip_columns(columns: int, widest: float, available_width: float) -> int:
	var result := maxi(columns, 1)
	while result > 1 and result * widest + (result - 1) * TOOLTIP_COLUMN_SEPARATION > available_width:
		result -= 1
	return result


func _clear_tooltip_rewards() -> void:
	for child in _tooltip_grid.get_children():
		_tooltip_grid.remove_child(child)
		child.queue_free()


func _on_icon_unhover() -> void:
	if _tooltip:
		_tooltip.visible = false


func _process(_delta: float) -> void:
	if _tooltip and _tooltip.visible:
		_position_tooltip()


func _position_tooltip() -> void:
	var viewport := get_viewport()
	var max_position := (viewport.get_visible_rect().size - _tooltip.size).max(Vector2.ZERO)
	_tooltip.global_position = (viewport.get_mouse_position() + TOOLTIP_OFFSET).clamp(Vector2.ZERO, max_position)
