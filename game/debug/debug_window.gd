extends PanelContainer

const WINDOW_SIZE := Vector2(560, 500)
const SHOP_TRADES := preload("res://game/presets/secret_floor_trades.gd")
const SLOTS := {"Оружие": "weapon", "Способность": "ability", "Голова": "head",
	"Торс": "chest", "Обувь": "boots"}
const LOYALTY_STATS := {
	"shop_loyalty": "Шерочка",
	"armory_loyalty": "Пепяка",
	"bank_loyalty": "Эрик",
}

var _header: HBoxContainer
var _title: Label
var _toggle: Button
var _body: VBoxContainer
var _tabs: TabContainer
var _status: Label
var _marker: Control
var _dragging := false
var _drag_offset := Vector2.ZERO
var _run_buttons: Array[Button] = []
var _log: Array[String] = []
var _history: TextEdit
var _search: LineEdit
var _category: OptionButton
var _results: ItemList
var _filtered: Array[Dictionary] = []
var _spawn_button: Button
var _give_button: Button
var _level_modifier: OptionButton
var _boss_modifier: OptionButton
var _level_state: Label
var _seed_state: Label
var _seed: LineEdit
var _floor: OptionButton
var _rooms: OptionButton
var _boss_room_button: Button
var _boss_position := Vector2.INF
var _enchant_type: OptionButton
var _enchant_level: SpinBox
var _invulnerability: CheckButton
var _player_state: Label
var _pause_button: Button
var _step_button: Button
var _speed: OptionButton
var _loyalty_fields: Dictionary[String, SpinBox] = {}
var _quest_status: ItemList


func _ready() -> void:
	position = Vector2(16, 16)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#171e2cf5")
	panel_style.border_color = Color("#526078")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(7)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		panel_style.set_content_margin(side, 8)
	add_theme_stylebox_override("panel", panel_style)

	var column := VBoxContainer.new()
	add_child(column)
	_header = _row(column)
	_header.gui_input.connect(_on_header_input)
	_title = _label(_header, "Дебаг-меню")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toggle = _button(_header, "Свернуть", _toggle_window)

	_body = VBoxContainer.new()
	column.add_child(_body)
	_tabs = TabContainer.new()
	_tabs.custom_minimum_size = Vector2(0, 410)
	_body.add_child(_tabs)
	_build_catalog_tab()
	_build_player_tab()
	_build_equipment_tab()
	_build_dungeon_tab()
	_build_tools_tab()
	_build_loyalty_tab()
	_tabs.tab_changed.connect(func(index: int) -> void:
		DebugMenu.cancel_placement()
		if index == 0 and DebugMenu.captured:
			focus_search()
	)
	_status = _label(_body, "Кликните по окну, чтобы захватить ввод.")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_marker = Control.new()
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.draw.connect(_draw_marker)
	get_parent().add_child.call_deferred(_marker)
	_marker.hide()

	DebugMenu.message.connect(_report)
	DebugMenu.run_changed.connect(_refresh_run)
	get_viewport().size_changed.connect(_clamp_position)
	_refresh_catalog()
	open()


func open() -> void:
	_body.show()
	_toggle.text = "Свернуть"
	_toggle.focus_mode = Control.FOCUS_ALL
	reset_size()
	size = WINDOW_SIZE
	_clamp_position()


func is_expanded() -> bool:
	return _body.visible


func _toggle_window() -> void:
	if not is_expanded():
		open()
		DebugMenu.capture_input()
		return
	DebugMenu.release_input()
	_body.hide()
	_toggle.text = "Развернуть"
	_toggle.focus_mode = Control.FOCUS_NONE
	reset_size()


func set_captured(active: bool) -> void:
	_title.text = "Дебаг-меню  •  ввод захвачен" if active else "Дебаг-меню"
	if active:
		focus_search()
		return
	_dragging = false
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and is_ancestor_of(focus):
		focus.release_focus()


func focus_search() -> void:
	if is_expanded() and _tabs.current_tab == 0:
		_search.grab_focus()


func _on_header_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if _dragging:
			_drag_offset = get_global_mouse_position() - position
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		position = get_global_mouse_position() - _drag_offset
		_clamp_position()
		accept_event()


func _clamp_position() -> void:
	position = position.clamp(Vector2.ZERO, (get_viewport_rect().size - size).max(Vector2.ZERO))


func _draw_marker() -> void:
	var color := Color("#75f1cb")
	_marker.draw_arc(Vector2.ZERO, 12, 0, TAU, 24, color, 2.0, true)
	_marker.draw_line(Vector2(-17, 0), Vector2(17, 0), color, 1.0, true)
	_marker.draw_line(Vector2(0, -17), Vector2(0, 17), color, 1.0, true)


func update_marker(mouse_position: Vector2) -> void:
	_marker.position = mouse_position
	_marker.visible = not get_global_rect().has_point(mouse_position)


func hide_marker() -> void:
	_marker.hide()


func _build_catalog_tab() -> void:
	var tab := _tab("Каталог")
	var row := _row(tab)
	_search = LineEdit.new()
	_search.placeholder_text = "Поиск по названию или ID"
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_value: String) -> void: _refresh_catalog())
	_search.text_submitted.connect(func(_value: String) -> void: _place_selected())
	row.add_child(_search)
	_category = _options(row, ["Всё"])
	_category.focus_mode = Control.FOCUS_NONE
	for category in DebugMenu.Catalog.CATEGORIES:
		_category.add_item(category)
	_category.item_selected.connect(func(_index: int) -> void: _refresh_catalog())
	_results = ItemList.new()
	_results.focus_mode = Control.FOCUS_NONE
	_results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_results.item_selected.connect(func(_index: int) -> void: _update_actions())
	_results.item_activated.connect(func(_index: int) -> void: _place_selected())
	tab.add_child(_results)
	row = _row(tab)
	_spawn_button = _button(row, "Поставить в мире", _place_selected, true)
	_give_button = _button(row, "Выдать", _give_selected, true)
	_spawn_button.focus_mode = Control.FOCUS_NONE
	_give_button.focus_mode = Control.FOCUS_NONE


func _refresh_catalog() -> void:
	_results.clear()
	_filtered.clear()
	var category := _category.get_item_text(_category.selected)
	var terms := _search.text.to_lower().split(" ", false)
	for entry in DebugMenu.catalog.entries:
		if _category.selected != 0 and entry.category != category:
			continue
		var matches := true
		for term in terms:
			if not entry.search.contains(term):
				matches = false
				break
		if not matches:
			continue
		_filtered.append(entry)
		_results.add_item("%s   ·   %s" % [entry.label, entry.category])
		_results.set_item_tooltip(_results.item_count - 1, "%s\n%s" % [entry.id, entry.scene.resource_path])
	if not _filtered.is_empty():
		_results.select(0)
	_update_actions()


func _selection() -> Dictionary:
	var selected := _results.get_selected_items()
	return {} if selected.is_empty() else _filtered[selected[0]]


func _place_selected() -> void:
	var entry := _selection()
	if not entry.is_empty():
		DebugMenu.begin_placement(entry, _selected_enchantment())


func _give_selected() -> void:
	var entry := _selection()
	if entry.get("category") in ["Экипировка", "Предметы"]:
		DebugMenu.give(entry, _selected_enchantment())


func _build_player_tab() -> void:
	var tab := _tab("Игрок")
	_player_state = _label(tab, "")
	_invulnerability = CheckButton.new()
	_invulnerability.text = "Неуязвимость"
	_invulnerability.toggled.connect(func(active: bool) -> void:
		DebugMenu.invulnerable = active
		_report("Неуязвимость: %s." % ("вкл." if active else "выкл."))
	)
	tab.add_child(_invulnerability)
	var row := _row(tab)
	_label(row, "Здоровье (в половинках)")
	var hp := _options(row, ["Красное", "Зелёное", "Синее", "Чёрное"])
	var hp_value := _number(row, 0, 200, 2)
	_button(row, "Добавить", func() -> void:
		var player := DebugMenu.get_player()
		if player == null:
			return
		var values := [0, 0, 0, 0]
		values[hp.selected] = int(hp_value.value)
		player.heal(values[0], values[1], values[2], values[3])
		_report("Лечение применено по правилам персонажа.")
	, true)
	_button(row, "Задать", func() -> void:
		var player := DebugMenu.get_player()
		if player == null:
			return
		var key: String = ["red", "green", "blue", "black"][hp.selected]
		var before: int = player._total_hp_units()
		player.hp_list[key] = int(hp_value.value)
		player.trim_live_hp_to_max()
		player._emit_stats_changed()
		player._update_heartbeat_sfx()
		if before > 0 and player._total_hp_units() == 0:
			player.die()
		_report("Здоровье обновлено.")
	, true)
	row = _row(tab)
	_label(row, "Монеты")
	var coins := _number(row, -99999, 99999, 10)
	_button(row, "Изменить", func() -> void:
		GameState.add_coins(maxi(-GameState.coins, int(coins.value)))
		_report("Монеты: %d." % GameState.coins)
	, true)
	_button(row, "Сбросить перезарядку", func() -> void:
		var player := DebugMenu.get_player()
		if player == null:
			return
		player._attack_cooldown = 0.0
		if player.current_ability != null:
			player.current_ability.apply_cooldown_state({})
		_report("Перезарядка сброшена.")
	, true)
	row = _row(tab)
	_label(row, "Уровень стата")
	var stats := _options(row, DebugMenu.STAT_NAMES.values())
	var amount := _number(row, -9, 9, 1)
	_button(row, "Изменить", func() -> void:
		var player := DebugMenu.get_player()
		if player != null:
			StatManager.upgrade_stat(player, DebugMenu.STAT_NAMES.keys()[stats.selected], int(amount.value))
			player.trim_live_hp_to_max()
			player._emit_hp_visual_changed()
			_report("Стат изменён: %s." % stats.get_item_text(stats.selected))
	, true)
	row = _row(tab)
	_label(row, "Временный бонус")
	var effect_stat := _options(row, DebugMenu.STAT_NAMES.values())
	var effect_amount := _number(row, -90, 100, 25)
	effect_amount.allow_greater = true
	effect_amount.suffix = "%"
	effect_amount.tooltip_text = "Процент от значения стата. Для скорострельности — от числа атак в секунду."
	var duration := _number(row, 1, 120, 10)
	duration.suffix = "с"
	_button(row, "Применить", func() -> void:
		_apply_stat_effect(DebugMenu.STAT_NAMES.keys()[effect_stat.selected], effect_amount.value, duration.value)
	, true)
	_button(tab, "Снять временные бонусы меню", func() -> void:
		var player := DebugMenu.get_player()
		if player != null:
			player.effects.remove_source(&"debug_menu")
			_report("Временные бонусы меню сняты.")
	, true)
	_add_shop_effect_controls(tab)


func _add_shop_effect_controls(tab: Control) -> void:
	_label(tab, "Эффекты секретных магазинов")
	var row := _row(tab)
	var mode := _options(row, ["Керес: бафф", "Керес: дебафф", "Мария: Blessing"])
	var tier := _options(row, ["Тир I", "Тир II"])
	var effect := _options(row, [])
	effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var populate := func() -> void:
		var maria := mode.selected == 2
		tier.disabled = maria
		effect.clear()
		for id in SHOP_TRADES.MARIA_PRICES if maria else SHOP_TRADES.PRICES.keys():
			effect.add_item(SHOP_TRADES.effect_name(id, 0 if maria else tier.selected, mode.selected == 0, maria))
			effect.set_item_metadata(effect.item_count - 1, id)
	mode.item_selected.connect(func(_index: int) -> void: populate.call())
	tier.item_selected.connect(func(_index: int) -> void: populate.call())
	populate.call()
	_button(row, "Выдать", func() -> void:
		if DebugMenu.get_player() == null or effect.selected < 0:
			return
		var maria := mode.selected == 2
		var denial := SHOP_TRADES.grant_debug_effect(DebugMenu.dungeon, effect.get_selected_metadata(),
			0 if maria else tier.selected, mode.selected == 0, maria)
		_report("Выдан эффект: %s." % effect.get_item_text(effect.selected) if denial.is_empty() else denial)
	, true)


func _apply_stat_effect(stat: StringName, percent: float, duration: float) -> void:
	var player := DebugMenu.get_player()
	if player == null:
		return
	if not is_finite(percent):
		_report("Введите конечное значение бонуса.")
		return

	var multiplier := 1.0 + percent / 100.0
	# fire_rate хранит интервал в секундах, а в меню задаётся частота атак.
	if stat == &"fire_rate":
		multiplier = 1.0 / multiplier

	var effect := EffectDefinition.new()
	effect.id = stat
	effect.duration = duration
	effect.stack_policy = EffectDefinition.StackPolicy.REPLACE
	effect.player_stats = [StatModifier.scale_by(stat, multiplier)]
	player.effects.add(effect, &"debug_menu")
	_report("Временный бонус: %s, %+.0f%% на %.0f с." % [DebugMenu.STAT_NAMES[str(stat)], percent, duration])


func _build_equipment_tab() -> void:
	var tab := _tab("Экипировка")
	_label(tab, "Выдача экипировки — во вкладке «Каталог».")
	var row := _row(tab)
	_label(row, "Слот")
	var slot := _options(row, SLOTS.keys())
	_button(row, "Снять экипировку", func() -> void: DebugMenu.unequip(SLOTS.values()[slot.selected]), true)
	_label(tab, "Зачарование для текущего оружия и нового оружия из каталога.")
	row = _row(tab)
	_enchant_type = _options(row, ["Без зачарования"])
	for enchantment in DebugMenu.ENCHANTMENTS:
		_enchant_type.add_item(enchantment.enchant_name)
	_enchant_level = _number(row, 1, 3, 1)
	_button(row, "Применить", func() -> void: DebugMenu.set_weapon_enchantment(_selected_enchantment()), true)
	_button(row, "Снять", func() -> void: DebugMenu.set_weapon_enchantment(null), true)


func _selected_enchantment() -> EnchantmentResource:
	if _enchant_type.selected == 0:
		return null
	var enchantment: EnchantmentResource = DebugMenu.ENCHANTMENTS[_enchant_type.selected - 1].duplicate(true)
	enchantment.level = int(_enchant_level.value)
	return enchantment


func _build_dungeon_tab() -> void:
	var tab := _tab("Подземелье")
	_level_state = _label(tab, "")
	if OS.is_debug_build():
		_button(tab, "Переключить секретные этажи в забеге", DebugMenu.toggle_secret_floors, true)
		_button(tab, "Призвать люк Кереса", func(): DebugMenu.summon_secret_hatch(1), true)
		_button(tab, "Призвать люк Марии", func(): DebugMenu.summon_secret_hatch(2), true)
		_button(tab, "Шансы и блокировки секретных этажей", DebugMenu.show_secret_floor_state, true)
	_level_modifier = _modifier_options(tab, "Следующий модификатор этажа", GameState.level_bufs)
	_level_modifier.item_selected.connect(func(index: int) -> void:
		DebugMenu.next_level_modifier = _modifier_choice(_level_modifier, index)
	)
	_boss_modifier = _modifier_options(tab, "Следующий модификатор босса", GameState.boss_bufs)
	_boss_modifier.item_selected.connect(func(index: int) -> void:
		DebugMenu.next_boss_modifier = _modifier_choice(_boss_modifier, index)
	)
	var row := _row(tab)
	_label(row, "Seed схемы следующего этажа")
	_seed = LineEdit.new()
	_seed.placeholder_text = "Случайный"
	_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed.text_changed.connect(func(value: String) -> void: DebugMenu.next_layout_seed = value.strip_edges())
	row.add_child(_seed)
	_seed_state = _label(tab, "Seed повторяет схему при тех же настройках этажа.")
	row = _row(tab)
	_floor = _options(row, [])
	_button(row, "Перейти на этаж", func() -> void:
		if _floor.selected >= 0:
			DebugMenu.change_floor(_floor.get_selected_id())
	, true)
	_button(row, "Перегенерировать этаж", func() -> void:
		if DebugMenu.get_player() != null:
			DebugMenu.change_floor(DebugMenu.dungeon.current_floor)
	, true)
	row = _row(tab)
	_rooms = _options(row, [])
	_rooms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(row, "Телепорт", func() -> void:
		if _rooms.selected >= 0:
			DebugMenu.teleport(_rooms.get_selected_metadata())
	, true)
	_boss_room_button = _button(tab, "К входу в комнату босса", func() -> void:
		if _boss_position != Vector2.INF:
			DebugMenu.teleport(_boss_position)
	, true)
	_label(tab, "Настройки «Следующий» сбрасываются после генерации.")


func _modifier_options(parent: VBoxContainer, title: String, modifiers: Array) -> OptionButton:
	var row := _row(parent)
	var label := _label(row, title)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var picker := _options(row, ["Авто", "Нет"])
	for modifier in modifiers:
		picker.add_item(modifier[0])
	return picker


func _modifier_choice(picker: OptionButton, index: int) -> String:
	return "" if index == 0 else ("Nothing" if index == 1 else picker.get_item_text(index))


func _build_tools_tab() -> void:
	var tab := _tab("Инструменты")
	var row := _row(tab)
	_pause_button = _button(row, "Пауза мира", DebugMenu.toggle_pause, true)
	_step_button = _button(row, "Шаг физики", DebugMenu.step_physics, true)
	_speed = _options(row, ["×0.25", "×0.5", "×1", "×2"])
	_speed.select(2)
	_speed.item_selected.connect(func(index: int) -> void:
		DebugMenu.set_speed([0.25, 0.5, 1.0, 2.0][index])
	)
	_button(tab, "Очистить объекты из дебаг-меню", DebugMenu.clear_spawns, true)
	_label(tab, "Последние команды")
	_history = TextEdit.new()
	_history.editable = false
	_history.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab.add_child(_history)


func _build_loyalty_tab() -> void:
	var tab := _tab("Лояльность")
	var fields := GridContainer.new()
	fields.columns = 3
	tab.add_child(fields)
	for stat in LOYALTY_STATS:
		_label(fields, LOYALTY_STATS[stat])
		var field := _number(fields, 0, 9_007_199_254_740_991, 0)
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		field.value = float(StatsManager.get_stat_display(stat).value)
		_loyalty_fields[stat] = field
		_button(fields, "Применить", _set_loyalty.bind(stat))

	var note := _label(tab, "Лояльность Эрика равна вкладу в банке. Ассортимент обновляется при генерации комнаты.")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(tab, "Обновить квесты", _update_quests)
	_quest_status = ItemList.new()
	_quest_status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab.add_child(_quest_status)

	StatsManager.stat_changed.connect(_on_loyalty_changed)
	GameState.dialog_events_changed.connect(_refresh_quest_status)
	_refresh_quest_status()


func _set_loyalty(stat: String) -> void:
	var field := _loyalty_fields[stat]
	field.apply()
	var value := int(field.value)
	if stat == "bank_loyalty":
		GameState.add_bank_coins(value - GameState.bank_coins)
	else:
		StatsManager.set_statistic_value(stat, float(value))
	DialogDB.evaluate_triggers(true)
	_report("%s: лояльность %d. Квесты обновлены." % [LOYALTY_STATS[stat], value])


func _on_loyalty_changed(stat: String, value: float) -> void:
	if _loyalty_fields.has(stat):
		_loyalty_fields[stat].value = value


func _update_quests() -> void:
	DialogDB.evaluate_triggers(true)
	_report("Квесты торговцев обновлены.")


func _refresh_quest_status() -> void:
	_quest_status.clear()
	for event_id in DialogDB.EVENTS:
		var status := "Недоступен"
		if GameState.is_dialog_event_completed(event_id):
			status = "Завершён"
		elif GameState.is_dialog_event_active(event_id):
			status = "Доступен"
		_quest_status.add_item("%s — %s" % [event_id.capitalize(), status])
		_quest_status.set_item_tooltip(_quest_status.item_count - 1, event_id)


func _refresh_run() -> void:
	var dungeon := DebugMenu.dungeon
	_floor.clear()
	_rooms.clear()
	_boss_position = Vector2.INF
	_invulnerability.set_pressed_no_signal(DebugMenu.invulnerable)
	_speed.select(2 if not is_instance_valid(dungeon) else _speed.selected)
	_level_modifier.select(_modifier_index(_level_modifier, DebugMenu.next_level_modifier))
	_boss_modifier.select(_modifier_index(_boss_modifier, DebugMenu.next_boss_modifier))
	_seed.text = DebugMenu.next_layout_seed
	if not is_instance_valid(dungeon):
		_level_state.text = "Подземелье ещё не загружено."
		_seed_state.text = "Seed повторяет схему при тех же настройках этажа."
		return
	for index in dungeon.floors_config.size():
		if dungeon.is_floor_available(index):
			_floor.add_item("Этаж %d" % (index + 1), index)
	var current_index := _floor.get_item_index(dungeon.current_floor)
	if current_index >= 0:
		_floor.select(current_index)
	for key in dungeon.rooms:
		var room = dungeon.rooms[key]
		if room.type == dungeon.RoomType.BOSS:
			_boss_position = key
		var room_type: String = dungeon.RoomType.keys()[room.type]
		_rooms.add_item("%s  %s" % [room_type, key])
		_rooms.set_item_metadata(_rooms.item_count - 1, key)
	_level_state.text = "Этаж %d: %s  ·  Босс: %s" % [
		dungeon.current_floor + 1, GameState.get_level_bufs()[0], GameState.get_boss_bufs()[0],
	]
	_seed_state.text = "Seed схемы: %s" % (DebugMenu.last_layout_seed if not DebugMenu.last_layout_seed.is_empty() else "не записан")


func _modifier_index(picker: OptionButton, choice: String) -> int:
	if choice == "Nothing":
		return 1
	for index in range(2, picker.item_count):
		if picker.get_item_text(index) == choice:
			return index
	return 0


func _process(_delta: float) -> void:
	if is_expanded():
		_update_actions()


func _update_actions() -> void:
	var player := DebugMenu.get_player()
	var active := player != null
	for button in _run_buttons:
		button.disabled = not active
	_invulnerability.disabled = not active
	_speed.disabled = not active
	var entry := _selection()
	_spawn_button.disabled = not active or entry.is_empty()
	_give_button.disabled = not active or entry.get("category") not in ["Экипировка", "Предметы"]
	_give_button.text = "Экипировать" if entry.get("category") == "Экипировка" else "Выдать"
	_boss_room_button.disabled = not active or _boss_position == Vector2.INF
	_step_button.disabled = not active or not DebugMenu.paused_by_debugger
	_pause_button.text = "Продолжить" if DebugMenu.paused_by_debugger else "Пауза мира"
	if active:
		var hp: Dictionary = player.hp_list
		_player_state.text = "HP: %d / %d · синие %d · чёрные %d   |   Монеты: %d" % [
			hp.red + hp.green, player.max_hp, hp.blue, hp.black, GameState.coins,
		]
	else:
		_player_state.text = "Действия с игроком доступны в активном забеге."


func _report(text: String) -> void:
	_status.text = text
	_log.append(text)
	if _log.size() > 25:
		_log.pop_front()
	_history.text = "\n".join(_log)
	_history.set_caret_line(_log.size() - 1)


func _tab(title: String) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.name = title
	for side in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	_tabs.add_child(margin)
	var box := VBoxContainer.new()
	margin.add_child(box)
	return box


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	return row


func _label(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, action: Callable, needs_run := false) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)
	if needs_run:
		_run_buttons.append(button)
	return button


func _options(parent: Control, texts: Array) -> OptionButton:
	var option := OptionButton.new()
	for text in texts:
		option.add_item(text)
	parent.add_child(option)
	return option


func _number(parent: Control, minimum: int, maximum: int, initial: int) -> SpinBox:
	var number := SpinBox.new()
	number.min_value = minimum
	number.max_value = maximum
	number.step = 1
	number.value = initial
	parent.add_child(number)
	return number
