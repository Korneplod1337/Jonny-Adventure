extends CanvasLayer

signal message(text: String)
signal run_changed

const Catalog = preload("res://game/debug/debug_catalog.gd")
const SPAWN_ROOT := &"DebugSpawns"
const GAMEPLAY_ACTIONS := [
	&"move_left", &"move_right", &"move_up", &"move_down", &"fire_left", &"fire_right",
	&"fire_up", &"fire_down", &"Ability", &"button_E", &"Escape", &"tab_button", &"button_L",
]
const STAT_NAMES := {
	"hp": "Здоровье", "move_speed": "Скорость", "luck": "Удача", "magic": "Магия",
	"damage": "Урон", "spread": "Разброс", "range": "Дальность", "fire_rate": "Скорострельность",
}
const ENCHANTMENTS: Array[EnchantmentResource] = [
	preload("res://game/objects/Equipment/_enchantments/ice_enchantment.tres"),
	preload("res://game/objects/Equipment/_enchantments/fire_enchantment.tres"),
	preload("res://game/objects/Equipment/_enchantments/lightning_enchantment.tres"),
	preload("res://game/objects/Equipment/_enchantments/poison_enchantment.tres"),
	preload("res://game/objects/Equipment/_enchantments/knockback_enchantment.tres"),
]

var invulnerable := false
var catalog: Catalog
var next_level_modifier := ""
var next_boss_modifier := ""
var next_layout_seed := ""
var last_layout_seed := ""
var dungeon: Node
var captured := false
var paused_by_debugger := false

var _window: PanelContainer
var _release_actions: Array[StringName] = []
var _placement: Dictionary = {}
var _placement_enchantment: EnchantmentResource
var _stepping := false
var _original_time_scale := 1.0
var _changed_time_scale := false


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(false)
	set_process(false)


func unlock() -> void:
	if _window == null:
		catalog = Catalog.new()
		catalog.build()
		_window = load("res://game/debug/debug_window.gd").new()
		add_child(_window)
		_original_time_scale = Engine.time_scale
		get_tree().scene_changed.connect(_on_scene_changed)
		get_window().focus_exited.connect(release_input)
		set_process_input(true)
		set_process(true)
		_on_scene_changed()
	_window.open()


func _on_scene_changed() -> void:
	release_input()
	invulnerable = false
	if paused_by_debugger:
		get_tree().paused = false
	paused_by_debugger = false
	_stepping = false
	if _changed_time_scale:
		Engine.time_scale = _original_time_scale
		_changed_time_scale = false
	var scene := get_tree().current_scene
	dungeon = scene if scene != null and scene.has_method("debug_teleport_to_room") else null
	if dungeon != null:
		dungeon.floor_generated.connect(_on_floor_generated)
	run_changed.emit()


func _on_floor_generated() -> void:
	cancel_placement()
	run_changed.emit()


func get_player() -> Node:
	if not is_instance_valid(dungeon) or not is_instance_valid(dungeon.player) \
			or not is_instance_valid(dungeon.hud_instance):
		return null
	if dungeon.floor_change_in_progress or dungeon.hud_instance._is_run_ended():
		return null
	return dungeon.player


func blocks_gameplay_input() -> bool:
	return captured or not _release_actions.is_empty()


func is_gameplay_action_pressed(action: StringName) -> bool:
	return not blocks_gameplay_input() and Input.is_action_pressed(action)


func gameplay_axis(negative: StringName, positive: StringName) -> float:
	return 0.0 if blocks_gameplay_input() else Input.get_axis(negative, positive)


func owns_mouse_event(event: InputEvent) -> bool:
	if _window == null or not event is InputEventMouse:
		return false
	return not _placement.is_empty() or _window.get_global_rect().has_point(event.position)


func capture_input() -> void:
	if captured:
		return
	captured = true
	_window.set_captured(true)


func release_input() -> void:
	if captured:
		captured = false
		for action in GAMEPLAY_ACTIONS:
			if Input.is_action_pressed(action) and action not in _release_actions:
				_release_actions.append(action)
		_window.set_captured(false)
	cancel_placement()


func _process(_delta: float) -> void:
	for index in range(_release_actions.size() - 1, -1, -1):
		if not Input.is_action_pressed(_release_actions[index]):
			_release_actions.remove_at(index)
	if not _placement.is_empty():
		if get_player() == null:
			cancel_placement()
		else:
			_window.update_marker(get_viewport().get_mouse_position())


func _input(event: InputEvent) -> void:
	if captured and event.is_action_pressed("Escape"):
		if _placement.is_empty():
			release_input()
		else:
			cancel_placement()
			_window.focus_search()
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouseButton or not event.pressed:
		return
	if not _placement.is_empty() and event.button_index == MOUSE_BUTTON_RIGHT:
		cancel_placement()
		_window.focus_search()
		get_viewport().set_input_as_handled()
		return
	if event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		return
	if _window.get_global_rect().has_point(event.position):
		if _window.is_expanded():
			capture_input()
		return
	if _placement.is_empty():
		release_input()
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_place_at(event.position)


func _unhandled_key_input(_event: InputEvent) -> void:
	if captured:
		get_viewport().set_input_as_handled()


func consume_floor_options() -> Dictionary:
	if _window == null:
		return {}
	var choices := {"level": next_level_modifier, "boss": next_boss_modifier}
	choices.layout_seed = int(next_layout_seed) if next_layout_seed.is_valid_int() else randi()
	last_layout_seed = str(choices.layout_seed)
	next_level_modifier = ""
	next_boss_modifier = ""
	next_layout_seed = ""
	return choices


func change_floor(floor_index: int) -> void:
	var player := get_player()
	if player == null or player.movement_locked or player.walk_input_locked:
		message.emit("Дождитесь окончания перехода или кат-сцены.")
		return
	if not next_layout_seed.is_empty() and not next_layout_seed.is_valid_int():
		message.emit("Seed должен быть целым числом.")
		return
	if not dungeon.is_floor_available(floor_index):
		message.emit("Для этого этажа нет полного набора комнат.")
		return
	cancel_placement()
	message.emit("Загрузка этажа %d…" % (floor_index + 1))
	if await dungeon.regenerate_floor(floor_index):
		message.emit("Этаж %d готов." % (floor_index + 1))


func teleport(room_position: Vector2) -> void:
	var player := get_player()
	if player == null or player.movement_locked or player.walk_input_locked:
		message.emit("Дождитесь окончания перехода или кат-сцены.")
		return
	cancel_placement()
	if dungeon.debug_teleport_to_room(room_position):
		message.emit("Телепорт в комнату %s." % room_position)
	else:
		message.emit("Комната недоступна.")


func summon_secret_hatch(route: int) -> void:
	if get_player() != null and dungeon.debug_summon_secret_hatch(route):
		message.emit("Люк призван. Если бой идёт, он откроется после зачистки.")
	else:
		message.emit("Нужна комната обычного босса; секретный маршрут должен быть доступен.")


func toggle_secret_floors() -> void:
	if not OS.is_debug_build() or get_player() == null:
		return
	dungeon.debug_extra_floors = not dungeon.debug_extra_floors
	message.emit("Секретные этажи в этом забеге: %s" % ("включены" if dungeon.secret_floors_enabled() else "заблокированы"))


func show_secret_floor_state() -> void:
	if get_player() == null:
		return
	var state = dungeon.extra_floor
	var medals := CharacterMedalsManager.get_medals(str(DungeonManager.selected_character)).count(true)
	message.emit("Керес %d%% · Мария %d%% · Медали %d · Безбожник %d%% (+%d%%) · Визиты %s/%s · Блок Марии %s" % [
		state.keres_chance, state.maria_chance, medals, state.godless_active, state.godless_pending,
		state.keres_visited, state.maria_visited, state.maria_blocked])


func begin_placement(entry: Dictionary, enchantment: EnchantmentResource) -> void:
	if get_player() == null:
		message.emit("Размещение доступно в активном забеге.")
		return
	_placement = entry
	_placement_enchantment = enchantment
	capture_input()
	_window.update_marker(get_viewport().get_mouse_position())
	message.emit("%s: ЛКМ в мире — поставить, ПКМ / Esc — отменить." % entry.label)


func cancel_placement() -> void:
	if _placement.is_empty():
		return
	_placement = {}
	_placement_enchantment = null
	_window.hide_marker()


func _place_at(screen_position: Vector2) -> void:
	if get_player() == null:
		cancel_placement()
		return
	var world_position := get_viewport().get_canvas_transform().affine_inverse() * screen_position
	var entry := _placement
	var pickup := _spawn(entry, world_position, _placement_enchantment)
	cancel_placement()
	_window.focus_search()
	if pickup != null:
		message.emit("Создано: %s." % entry.label)


func _spawn(entry: Dictionary, point: Vector2, enchantment: EnchantmentResource = null) -> Node2D:
	var node := entry.scene.instantiate() as Node2D
	if node == null:
		message.emit("Не удалось создать %s." % entry.label)
		return null
	var parent := dungeon.get_node_or_null(NodePath(SPAWN_ROOT)) as Node2D
	if parent == null or parent.is_queued_for_deletion():
		parent = Node2D.new()
		parent.name = SPAWN_ROOT
		dungeon.add_child(parent)
	node.position = parent.to_local(point)
	if "cost" in node:
		node.cost = 0
	if node is BaseShot_equip and enchantment != null:
		node.enchantment = enchantment
	parent.add_child(node)
	if node.has_method("finalize_spawn"):
		node.finalize_spawn(false)
	return node


func clear_spawns() -> void:
	var root := dungeon.get_node_or_null(NodePath(SPAWN_ROOT)) if is_instance_valid(dungeon) else null
	if root == null:
		message.emit("На этаже нет объектов из дебаг-меню.")
		return
	root.name = "RemovedDebugSpawns"
	root.queue_free()
	message.emit("Объекты из дебаг-меню удалены.")


func give(entry: Dictionary, enchantment: EnchantmentResource) -> void:
	var player := get_player()
	if player == null:
		return
	var pickup := _spawn(entry, player.global_position, enchantment)
	if pickup is Item:
		pickup._on_interact()
	elif pickup is BaseShot_equip or pickup is BaseAbility_equip:
		pickup.apply_equip(player)
		EquipManager.mark_picked(pickup.equip_id)
		pickup.queue_free()
	elif pickup is Base_equip:
		var slot: String = pickup.type
		if not _remove_equipment(player, slot):
			pickup.queue_free()
			return
		pickup.apply_equip(player)
		pickup.queue_free()
	else:
		return
	message.emit("Выдано: %s." % entry.label)


func _remove_equipment(player: Node, slot: String) -> bool:
	var hud: Node = dungeon.hud_instance
	match slot:
		"weapon":
			if player.shot_id == "Solaris":
				SolarisShot.remove_for_player(player)
			player.shot_id = ""
			player.shot_scene = null
			player.shot_enchantment = null
			hud.WeaponSlot.set_icon(null)
			hud.WeaponSlot.set_tooltip("")
			hud.WeaponSlot.clear_enchantment()
		"ability":
			if player.current_ability != null:
				player.current_ability.set_process(false)
				player.current_ability.queue_free()
				player.current_ability = null
			player.ability_id = ""
			hud.AbilitySlot.set_icon(null)
			hud.AbilitySlot.set_tooltip("")
			hud.AbilitySlot.set_cooldown_progress(0.0)
			hud.set_ability_hud_active(false)
		"head", "chest", "boots":
			var property := slot + "_id"
			var old_id: String = player.get(property)
			if old_id.is_empty():
				return true
			if slot == "head" and (GameState.SawMask or player.saw_mask_active):
				message.emit("Saw Mask закреплена до конца забега.")
				return false
			var old_scene := catalog.equipment_scene(old_id)
			if old_scene == null:
				message.emit("Не найдена экипировка: %s." % old_id)
				return false
			var old_pickup := old_scene.instantiate() as Base_equip
			old_pickup.effect_off()
			old_pickup.free()
			player.set(property, "")
			player.update_equipment_visuals()
			var slots := {"head": hud.HeadSlot, "chest": hud.ChestSlot, "boots": hud.BootsSlot}
			slots[slot].set_icon(null)
			slots[slot].set_tooltip("")
	return true


func unequip(slot: String) -> void:
	var player := get_player()
	if player != null and _remove_equipment(player, slot):
		message.emit("Слот очищен.")


func set_weapon_enchantment(enchantment: EnchantmentResource) -> void:
	var player := get_player()
	if player == null:
		return
	if player.shot_scene == null:
		message.emit("Сначала экипируйте оружие.")
		return
	var scene := catalog.equipment_scene(player.shot_id)
	if scene == null:
		var starting_scene: PackedScene = player._get_start_weapon_scene()
		scene = starting_scene
	var pickup := scene.instantiate() as BaseShot_equip
	if pickup == null or pickup.equip_id != player.shot_id or pickup.projectile != player.shot_scene:
		if pickup != null:
			pickup.free()
		message.emit("Не найдена сцена экипированного оружия.")
		return
	pickup.enchantment = enchantment
	pickup.apply_equip(player)
	pickup.free()
	message.emit("Зачарование: %s." % (enchantment.get_title() if enchantment else "нет"))


func toggle_pause() -> void:
	if get_player() == null or _stepping:
		return
	if get_tree().paused and not paused_by_debugger:
		message.emit("Сначала закройте обычное меню паузы.")
		return
	paused_by_debugger = not paused_by_debugger
	get_tree().paused = paused_by_debugger
	message.emit("Мир на паузе." if paused_by_debugger else "Мир снят с паузы.")


func step_physics() -> void:
	if not paused_by_debugger or _stepping or get_player() == null:
		return
	_stepping = true
	var tree := get_tree()
	await tree.physics_frame
	if not _stepping or get_player() == null:
		_stepping = false
		return
	tree.paused = false
	await tree.physics_frame
	if _stepping and paused_by_debugger:
		_stepping = false
		if get_player() == null:
			paused_by_debugger = false
			return
		tree.paused = true
		message.emit("Выполнен один физический кадр.")


func set_speed(multiplier: float) -> void:
	if get_player() == null:
		return
	Engine.time_scale = _original_time_scale * multiplier
	_changed_time_scale = true
	message.emit("Скорость мира: ×%s." % multiplier)
