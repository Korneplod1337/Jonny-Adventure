extends ScrollContainer

## Set false to remove hover name popups without touching the rest of the page.
const ENABLE_HOVER_TOOLTIP := true

const ITEM_ICON_SIZE := 72
const EQUIP_ICON_SIZE := 72
const ITEM_COLUMNS := 14
const EQUIP_COLUMNS := 14
const TOOLTIP_FONT_SIZE := 32
const TOOLTIP_OFFSET := Vector2(32, 40)

@onready var _items_grid: GridContainer = $Content/ItemsGrid
@onready var _equip_grid: GridContainer = $Content/EquipGrid

var _tooltip: PanelContainer
var _tooltip_label: Label


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_setup_grid(_items_grid, ITEM_COLUMNS)
	_setup_grid(_equip_grid, EQUIP_COLUMNS)
	if ENABLE_HOVER_TOOLTIP:
		_setup_tooltip()


func _setup_grid(grid: GridContainer, columns: int) -> void:
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func rebuild() -> void:
	_clear_grid(_items_grid)
	_clear_grid(_equip_grid)
	ItemManager.update_unlocks()
	EquipManager.update_unlocks()

	## Предметы: по тиру, внутри тира — по названию из подсказки.
	var item_entries: Array = []
	for item in ItemManager.get_collection_entries().values():
		if not StatsManager.show_full_collection and not ItemManager.is_unlocked(item.id):
			continue
		item_entries.append({
			"id": item.id,
			"kind": "item",
			"tier": item.tier,
			"visual": _extract_visual(item),
		})
	item_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.tier != b.tier:
			return a.tier < b.tier
		var name_order: int = a.visual.name.nocasecmp_to(b.visual.name)
		return name_order < 0 if name_order != 0 else a.id < b.id
	)
	for entry in item_entries:
		_add_icon(_items_grid, entry, entry.visual, ITEM_ICON_SIZE)

	## Экип: weapons → head → chest → boots → ability; внутри группы по tier.
	var equip_entries: Array = []
	for equip in EquipManager.get_collection_entries().values():
		if not StatsManager.show_full_collection and not EquipManager.is_unlocked(equip.id):
			continue
		equip_entries.append({
			"id": equip.id,
			"scene": equip.scene,
			"kind": "equip",
			"tier": equip.tier,
			"type_order": _equip_type_order(equip.scene),
		})
	equip_entries.sort_custom(func(a, b):
		if int(a.type_order) != int(b.type_order):
			return int(a.type_order) < int(b.type_order)
		return int(a.tier) < int(b.tier)
	)
	for entry in equip_entries:
		_add_icon(_equip_grid, entry, _extract_visual(entry), EQUIP_ICON_SIZE)


## 0 = weapon, 1 = head, 2 = chest, 3 = boots, 4 = ability
func _equip_type_order(scene: PackedScene) -> int:
	var inst: Node = scene.instantiate()
	var t := ""
	if "type" in inst:
		t = str(inst.type)
	inst.free()
	match t:
		"weapon":
			return 0
		"head":
			return 1
		"chest":
			return 2
		"boots":
			return 3
		"ability":
			return 4
		_:
			return 5


func _clear_grid(grid: GridContainer) -> void:
	for child in grid.get_children():
		child.queue_free()


func _add_icon(grid: GridContainer, entry: Dictionary, visual: Dictionary, icon_size: int) -> void:
	if visual.icon == null:
		return

	var rect := TextureRect.new()
	rect.texture = visual.icon
	rect.custom_minimum_size = Vector2(icon_size, icon_size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	## Чёрный силуэт = разблокирован, но ещё не подобран; цвет = подобран.
	var picked := StatsManager.show_full_collection or _is_picked(entry)
	if not picked:
		rect.modulate = Color(0, 0, 0, 1)

	if ENABLE_HOVER_TOOLTIP and picked:
		rect.mouse_filter = Control.MOUSE_FILTER_STOP
		rect.mouse_entered.connect(_on_icon_hover.bind(str(visual.name)))
		rect.mouse_exited.connect(_on_icon_unhover)
	else:
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	grid.add_child(rect)


func _is_picked(entry: Dictionary) -> bool:
	var id: String = entry.id
	if entry.kind == "item":
		return ItemManager.is_discovered(id)
	return EquipManager.is_picked(id)


func _extract_visual(entry: Dictionary) -> Dictionary:
	var inst: Node = entry.scene.instantiate()
	var icon: Texture2D = null
	var display_name: String = str(entry.id)

	if "item_icon" in inst and inst.item_icon != null:
		icon = inst.item_icon
	elif "equip_icon" in inst and inst.equip_icon != null:
		icon = inst.equip_icon
	elif "equip_icon" in inst:
		# Для экипировки без отдельной иконки показываем заглушку из сцены.
		var sprite := inst.get_node_or_null("Sprite2D") as Sprite2D
		if sprite:
			icon = sprite.texture

	if "item_name" in inst and str(inst.item_name) != "" and str(inst.item_name) != "-":
		display_name = str(inst.item_name)
	elif "interact_name" in inst and str(inst.interact_name) != "":
		display_name = str(inst.interact_name)

	inst.free()
	return {"icon": icon, "name": display_name}


# --- Hover tooltip (remove/disable via ENABLE_HOVER_TOOLTIP) ---

func _setup_tooltip() -> void:
	_tooltip = PanelContainer.new()
	_tooltip.visible = false
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.top_level = true
	_tooltip.z_index = 100

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.101961, 0.101961, 0.180392, 0.92)
	style.set_content_margin_all(8)
	_tooltip.add_theme_stylebox_override("panel", style)

	_tooltip_label = Label.new()
	_tooltip_label.add_theme_font_override("font", load("res://Fonts/JonnyAdventureFont.ttf"))
	_tooltip_label.add_theme_font_size_override("font_size", TOOLTIP_FONT_SIZE)
	_tooltip_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.9, 1))
	_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.add_child(_tooltip_label)
	add_child(_tooltip)


func _on_icon_hover(item_name: String) -> void:
	if not ENABLE_HOVER_TOOLTIP or _tooltip == null:
		return
	_tooltip_label.text = item_name
	_tooltip.visible = true
	_tooltip.reset_size()
	_position_tooltip()


func _on_icon_unhover() -> void:
	if _tooltip:
		_tooltip.visible = false


func _process(_delta: float) -> void:
	if ENABLE_HOVER_TOOLTIP and _tooltip and _tooltip.visible:
		_position_tooltip()


func _position_tooltip(mouse := get_viewport().get_mouse_position()) -> void:
	var limit := (get_viewport_rect().size - _tooltip.size).max(Vector2.ZERO)
	var pos := mouse + TOOLTIP_OFFSET
	if pos.x > limit.x:
		pos.x = mouse.x - TOOLTIP_OFFSET.x - _tooltip.size.x
	_tooltip.global_position = pos.clamp(Vector2.ZERO, limit)
