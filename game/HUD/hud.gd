extends CanvasLayer

const font: FontFile = preload("res://Fonts/JonnyAdventureFont.ttf")
const TutorialProgress := preload("res://Tutorial/tutorial_progress.gd")
const WIN_MENU_TEX: Texture2D = preload("res://image/interface/HUD/Win_menu.png")
const TRUE_WIN_MENU_TEX: Texture2D = preload("res://image/interface/HUD/True_Win_menu.png")
const BossHpBarScene := preload("res://game/HUD/BossHpBar.tscn")
## Один стиль HP-бара на всех боссов. Настраивается в BossHpBarPreview / этом .tres.
const SHARED_BOSS_HP_STYLE: BossHpBarStyle = preload("res://game/HUD/styles/boss_hp_bar_template.tres")
const BONUS_CLAMP_MIN := -40
const BONUS_CLAMP_MAX := 40
const STAT_HIGHLIGHT_SHADER := preload("res://game/HUD/stat_highlight.gdshader")
const STAT_HIGHLIGHT_PEAK := 0.28
const DEATH_FADE_DURATION := 0.5
const VICTORY_FADE_DELAY := 0.5
const VICTORY_FADE_DURATION := 2.0
const VICTORY_MESSAGES := {
	"easy": "You can beat it on harder difficulty level. Try it",
	"med": 'Maybe try "Hard"?',
	"hard": "Amazing job!!!",
}
var ui_open := false
var network_view := false
var _network_items: Array = []
var _network_glasses := false
var victory_location := 0
var _has_ability_equipped := false
var _bonus_labels: Dictionary = {}
var _last_bonuses: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
var _shown_stat_frames: Dictionary[AnimatedSprite2D, int] = {}
var _stat_highlight_tweens: Dictionary[AnimatedSprite2D, Tween] = {}
var _death_menu_dragging := false
var _death_menu_drag_offset := Vector2.ZERO
var _victory_fade_tween: Tween
var _victory_sway_tween: Tween
var _fog_player: Node2D
@onready var _secret_status: HBoxContainer = $HUD/SecretStatus
var _achievement_popup_queue: Array[Texture2D] = []
@onready var _fog_overlay: ColorRect = $Fog
@onready var _achievement_popup: Panel = $HUD/Achivements
@onready var _achievement_popup_sprite: Sprite2D = $HUD/Achivements/Sprite2D
@onready var _achievement_popup_timer: Timer = $HUD/Achivements/achiv_timer

func _ready() -> void:
	death_menu.visible = false
	victory_menu.visible = false
	victory_menu.modulate.a = 0.0
	pause_menu.visible = false
	equip_panel.visible = false
	ability_slot_container.visible = false
	stats_panel.visible = false
	inventory_panel.visible = false
	_configure_minimap()
	AchievementManager.achievement_unlocked.connect(_show_new_achievement)
	AchievementManager.on_hud_ready()
	stats_panel.visibility_changed.connect(_on_stats_panel_visibility_changed)
	if network_view:
		# No local actor, wallet, save file or second input handler on P2.
		set_process(false)
		hit_points_stat.visible = DungeonManager.selected_character != "Joaquin"
		_setup_bonus_labels()
		$HUD/PauseMenu/ButtonRestart.hide()
		$HUD/PauseMenu/ButtonMainSave.hide()
		$HUD/DeathMenu/Restart_button.disabled = true
		$HUD/DeathMenu/Restart_button.modulate.a = 0.5
		return

	GameState.coins_changed.connect(vitals.set_coins)
	vitals.set_coins(GameState.coins)
		# подключения к игроку
	var player := DungeonManager.local_player
	if player:
		_fog_player = player
		player.hud = self
		player.inventory.changed.connect(_render_inventory)
		player.alchemists_glasses_changed.connect(_on_alchemists_glasses_changed)
		hit_points_stat.visible = player.player_name != "Joaquin"
		_setup_bonus_labels()
		player.hp_visual_changed.connect(_on_hp_visual_changed)
		_on_hp_visual_changed(player._build_hp_array())
		
		player.stats_changed.connect(_on_player_stats_changed)
		_on_player_stats_changed.callv(stat_levels(player))
		
		player.bonuses_changed.connect(_on_player_bonuses_changed)
		_on_player_bonuses_changed.callv(stat_bonuses(player))
		if player.current_ability != null or player.ability_id != "":
			set_ability_hud_active(true)
	
	else: print('Худ не нашёл Игрока')
	bufs_render()
	# The dungeon restores checkpoint stats after adding the HUD.
	_remember_stat_frames.call_deferred()


var ui_locked := false

func _process(_delta) -> void:
	if _fog_overlay.visible and is_instance_valid(_fog_player):
		var fog_material := _fog_overlay.material as ShaderMaterial
		var center := _fog_player.get_global_transform_with_canvas() * Vector2(0, -16)
		fog_material.set_shader_parameter("player_center", center)
		var dungeon := get_parent()
		var in_boss_room: bool = dungeon.has_method("is_current_room_boss") and dungeon.is_current_room_boss()
		fog_material.set_shader_parameter("in_boss_room", in_boss_room)

	if DebugMenu.blocks_gameplay_input() or DebugMenu.paused_by_debugger or DialogDB.is_minigame_open:
		return
	if _is_run_ended():
		if Input.is_action_just_pressed("button_L"):
			_on_button_main_pressed()
		return
	if Input.is_action_just_pressed("tab_button") and not ui_locked and not pause_menu.visible:
		_toggle_full_ui()
	if not DialogDB.is_dialog_open and Input.is_action_just_pressed("Escape"):
		_toggle_pause()
	if Input.is_action_just_pressed("button_L"):
		if pause_menu.visible:
			_on_button_main_pressed()


func set_ability_hud_active(active: bool) -> void:
	_has_ability_equipped = active
	_refresh_ability_hud_visibility()


func _refresh_ability_hud_visibility() -> void:
	ability_slot_container.visible = _has_ability_equipped


func set_ui_locked(locked: bool) -> void:
	ui_locked = locked
	if locked and ui_open:
		ui_open = false
		stats_panel.visible = false
		inventory_panel.visible = false
		equip_panel.visible = false
		_secret_status.hide()
		_resume_achievements()
	_refresh_minimap_visibility()


func show_boss_effect(text: String, color: Color) -> void:
	effect_timer.stop()
	effect_label.text = text
	effect_label.label_settings.set_font_color(color)
	effect_label.show()


func hide_boss_effect() -> void:
	effect_label.hide()


func show_boss_hp_bars(bosses: Array) -> void:
	_ensure_boss_hp_ui()
	_clear_boss_hp_bars()
	var living: Array = []
	for b in bosses:
		if b is Boss and is_instance_valid(b) and not b.is_dead:
			living.append(b)
	if living.is_empty():
		_boss_hp_root.visible = false
		return
	var count: int = living.size()
	var bar_h := 14.0
	if count >= 4:
		bar_h = 12.0
	_boss_hp_root.add_theme_constant_override("separation", 6)
	for boss in living:
		var bar: BossHpBar = BossHpBarScene.instantiate()
		_boss_hp_root.add_child(bar)
		bar.setup(boss, bar_h, SHARED_BOSS_HP_STYLE)
	_boss_hp_root.visible = true


func hide_boss_hp_bars() -> void:
	if _boss_hp_root == null:
		return
	_clear_boss_hp_bars()
	_boss_hp_root.visible = false


func boss_ratios() -> PackedFloat32Array:
	var ratios := PackedFloat32Array()
	if _boss_hp_root and _boss_hp_root.visible:
		for bar: BossHpBar in _boss_hp_root.get_children():
			if is_instance_valid(bar.boss) and not bar.boss.is_dead:
				ratios.append(bar._fill_ratio())
	return ratios


func set_boss_ratios(ratios: PackedFloat32Array) -> void:
	if ratios.is_empty():
		hide_boss_hp_bars()
		return
	_ensure_boss_hp_ui()
	if _boss_hp_root.get_child_count() != ratios.size():
		_clear_boss_hp_bars()
		for i in ratios.size():
			var bar: BossHpBar = BossHpBarScene.instantiate()
			_boss_hp_root.add_child(bar)
			bar.setup(null, 12.0 if ratios.size() >= 4 else 14.0, SHARED_BOSS_HP_STYLE)
	for i in ratios.size():
		_boss_hp_root.get_child(i).set_network_ratio(ratios[i])
	_boss_hp_root.show()


func _ensure_boss_hp_ui() -> void:
	if _boss_hp_root != null:
		return
	# Одна горизонтальная линия баров, узкая и по центру.
	_boss_hp_root = HBoxContainer.new()
	_boss_hp_root.name = "BossHpBars"
	_boss_hp_root.visible = false
	_boss_hp_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_hp_root.alignment = BoxContainer.ALIGNMENT_CENTER
	_boss_hp_root.anchor_left = 0.5
	_boss_hp_root.anchor_right = 0.5
	_boss_hp_root.anchor_top = 0.0
	_boss_hp_root.anchor_bottom = 0.0
	var half := BOSS_HP_ROW_MAX_WIDTH * 0.5
	_boss_hp_root.offset_left = -half
	_boss_hp_root.offset_right = half
	_boss_hp_root.offset_top = 10.0
	_boss_hp_root.offset_bottom = 36.0
	_boss_hp_root.add_theme_constant_override("separation", 6)
	$HUD.add_child(_boss_hp_root)


func _clear_boss_hp_bars() -> void:
	if _boss_hp_root == null:
		return
	while _boss_hp_root.get_child_count() > 0:
		var child := _boss_hp_root.get_child(0)
		_boss_hp_root.remove_child(child)
		child.free()


# Здоровье
func _on_hp_visual_changed(hp_array: Array) -> void:
	vitals.set_health(Vitals.heart_types(hp_array))


func stat_levels(player: Node) -> Array:
	return [
		StatManager.get_level(player, &"move_speed_level"), StatManager.get_level(player, &"luck_level"),
		StatManager.get_level(player, &"damage_level"), StatManager.get_level(player, &"spread_level"),
		StatManager.get_level(player, &"range_level"), StatManager.get_level(player, &"hit_points_level"),
		StatManager.get_level(player, &"fire_rate_level"), StatManager.get_level(player, &"magic_level")
	]


func stat_bonuses(player: Node) -> Array:
	return [
		StatManager.get_bonus(player, &"hp_bonus"), StatManager.get_bonus(player, &"speed_bonus"),
		StatManager.get_bonus(player, &"luck_bonus"), StatManager.get_bonus(player, &"magic_bonus"),
		StatManager.get_bonus(player, &"damage_bonus"), StatManager.get_bonus(player, &"accuracy_bonus"),
		StatManager.get_bonus(player, &"range_bonus"), StatManager.get_bonus(player, &"fire_rate_bonus")
	]


# Применить статы
func _on_player_stats_changed(move_speed_level: float,\
 luck_level: float, damage_level: float, spread_level: float,\
 range_level: float, hit_points_level: float, fire_rate_level: float,\
 magic_level: float) -> void:
	# уровни 1–10 → кадры 0–9
	move_speed_stat.frame	= int(move_speed_level)		- 1
	luck_stat.frame			= int(luck_level)			- 1
	damage_stat.frame		= int(damage_level)			- 1
	spread_stat.frame		= int(spread_level)			- 1
	range_stat.frame		= int(range_level)			- 1
	hit_points_stat.frame	= int(hit_points_level)		- 1
	fire_rate_stat.frame	= int(fire_rate_level)		- 1
	magic_stat.frame		= int(magic_level)			- 1
	if stats_panel.is_visible_in_tree():
		_highlight_changed_stats()


func _remember_stat_frames() -> void:
	for stat in _stat_sprites:
		_shown_stat_frames[stat] = stat.frame


func _on_stats_panel_visibility_changed() -> void:
	if stats_panel.is_visible_in_tree():
		_highlight_changed_stats()
		return

	for stat in _stat_highlight_tweens:
		_stat_highlight_tweens[stat].kill()
		var material := stat.material as ShaderMaterial
		material.set_shader_parameter("highlight_amount", 0.0)
	_stat_highlight_tweens.clear()


func _highlight_changed_stats() -> void:
	for stat in _stat_sprites:
		if stat.visible and stat.frame != _shown_stat_frames.get(stat, stat.frame):
			_play_stat_highlight(stat)
		_shown_stat_frames[stat] = stat.frame


func _play_stat_highlight(stat: AnimatedSprite2D) -> void:
	var material := stat.material as ShaderMaterial
	if material == null:
		material = ShaderMaterial.new()
		material.shader = STAT_HIGHLIGHT_SHADER
		material.set_shader_parameter("highlight_amount", 0.0)
		stat.material = material

	var previous: Tween = _stat_highlight_tweens.get(stat)
	if previous:
		previous.kill()

	var pulse := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	_stat_highlight_tweens[stat] = pulse
	var set_amount := func(amount: float) -> void:
		material.set_shader_parameter("highlight_amount", amount)
	var current_amount: float = material.get_shader_parameter("highlight_amount")
	pulse.tween_method(set_amount, current_amount, STAT_HIGHLIGHT_PEAK, 0.10)
	pulse.tween_method(set_amount, STAT_HIGHLIGHT_PEAK, 0.0, 0.35)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_interval(0.10)
	pulse.tween_method(set_amount, 0.0, STAT_HIGHLIGHT_PEAK, 0.10)
	pulse.tween_method(set_amount, STAT_HIGHLIGHT_PEAK, 0.0, 0.35)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_callback(func() -> void: _stat_highlight_tweens.erase(stat))


func _setup_bonus_labels() -> void:
	var label_settings := LabelSettings.new()
	label_settings.font = font
	label_settings.font_size = 32
	label_settings.outline_size = 4
	label_settings.outline_color = Color(0.1, 0.1, 0.1, 1.0)
	
	var stat_nodes: Array[AnimatedSprite2D] = [
		hit_points_stat, move_speed_stat, luck_stat, magic_stat,
		damage_stat, spread_stat, range_stat, fire_rate_stat,
	]
	var bonus_keys: Array[String] = [
		"hp", "speed", "luck", "magic",
		"damage", "accuracy", "range", "fire_rate",
	]
	
	for i in stat_nodes.size():
		if not stat_nodes[i].visible:
			continue
		var label := Label.new()
		label.label_settings = label_settings
		label.position = stat_nodes[i].position + Vector2(52, 20)
		label.hide()
		stats_panel.add_child(label)
		_bonus_labels[bonus_keys[i]] = label


func _on_player_bonuses_changed(hp_bonus: int, speed_bonus: int, luck_bonus: int,\
 magic_bonus: int, damage_bonus: int, accuracy_bonus: int,\
 range_bonus: int, fire_rate_bonus: int) -> void:
	_last_bonuses = [
		hp_bonus, speed_bonus, luck_bonus, magic_bonus,
		damage_bonus, accuracy_bonus, range_bonus, fire_rate_bonus,
	]
	_refresh_bonus_labels()


func _on_alchemists_glasses_changed() -> void:
	_refresh_bonus_labels()
	_render_inventory()


func _has_glasses() -> bool:
	return _network_glasses if network_view else is_instance_valid(_fog_player) and _fog_player.AlchemistsGlasses


func _refresh_bonus_labels() -> void:
	if _bonus_labels.is_empty():
		return
	
	var show_bonuses := _has_glasses()
	var keys: Array[String] = [
		"hp", "speed", "luck", "magic",
		"damage", "accuracy", "range", "fire_rate",
	]
	
	for i in keys.size():
		var label: Label = _bonus_labels.get(keys[i])
		if label == null:
			continue
		var value := clampi(_last_bonuses[i], BONUS_CLAMP_MIN, BONUS_CLAMP_MAX)
		if show_bonuses and value != 0:
			label.text = ("+%d" % value) if value > 0 else str(value)
			label.show()
		else:
			label.hide()


# Смерть, победа и пауза
func _is_run_ended() -> bool:
	return death_menu.visible or victory_menu.visible


func show_death_menu(total_time_alive: float, distance_travelled: float, kills: int = 0) -> void:
	if death_menu.visible:
		return
	victory_menu.visible = false
	pause_menu.visible = false
	set_ui_locked(true)
	distance_travelled = snappedf(distance_travelled / 100, 0.1)
	total_time_alive = snappedf(total_time_alive, 0.1)
	distance_label.text = "Distance: %.1f m" % distance_travelled
	kills_label.text = "Kills: %d" % kills
	time_label.text = "Time: %s" % _format_run_time(total_time_alive)

	if not network_view:
		StatsManager.add_statistic_progress("lifetime", total_time_alive)

	death_menu.get_parent().move_child(death_menu, -1)
	death_menu.modulate.a = 0.0
	death_menu.show()
	var fade := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	fade.tween_property(death_menu, "modulate:a", 1.0, DEATH_FADE_DURATION)


func _on_death_menu_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_death_menu_dragging = event.pressed
		if _death_menu_dragging:
			_death_menu_drag_offset = event.position
	elif event is InputEventMouseMotion and _death_menu_dragging:
		var target: Vector2 = death_menu.global_position + event.position - _death_menu_drag_offset
		var max_position := (death_menu.get_viewport_rect().size - death_menu.size).max(Vector2.ZERO)
		death_menu.global_position = target.clamp(Vector2.ZERO, max_position)


func _format_run_time(seconds: float) -> String:
	var total_sec := int(round(seconds))
	var minutes := total_sec / 60
	var secs := total_sec % 60
	return "%d:%02d" % [minutes, secs]


func show_victory_menu(
	completed_location_1based: int,
	_newly_unlocked_next: bool,
	distance_travelled: float = 0.0,
	kills: int = 0,
	total_time_alive: float = 0.0,
) -> void:
	death_menu.visible = false
	pause_menu.visible = false
	set_ui_locked(true)
	var is_true_victory := completed_location_1based >= CharacterMedalsManager.LOCATION_COUNT
	victory_location = completed_location_1based
	victory_texture.texture = TRUE_WIN_MENU_TEX if is_true_victory else WIN_MENU_TEX
	distance_travelled = snappedf(distance_travelled / 100, 0.1)
	total_time_alive = snappedf(total_time_alive, 0.1)
	victory_distance_label.text = "Distance: %.1f m" % distance_travelled
	victory_kills_label.text = "Kills: %d" % kills
	victory_message.text = VICTORY_MESSAGES.get(DungeonManager.difficulty, "")
	if _victory_sway_tween:
		_victory_sway_tween.kill()
	victory_message.rotation = 0.0
	victory_message.hide()

	if not network_view:
		StatsManager.add_statistic_progress("lifetime", total_time_alive)

	if _victory_fade_tween and _victory_fade_tween.is_valid():
		_victory_fade_tween.kill()
	victory_menu.modulate.a = 0.0
	victory_menu.visible = true
	_victory_fade_tween = create_tween()
	_victory_fade_tween.tween_interval(VICTORY_FADE_DELAY)
	_victory_fade_tween.tween_property(
		victory_menu, "modulate:a", 1.0, VICTORY_FADE_DURATION
	)
	_victory_fade_tween.tween_interval(1.0)
	_victory_fade_tween.tween_callback(_show_victory_message)


func _show_victory_message() -> void:
	victory_message.pivot_offset = victory_message.size * 0.5
	victory_message.show()
	_victory_sway_tween = create_tween().set_loops()
	_victory_sway_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_victory_sway_tween.tween_property(victory_message, "rotation_degrees", 3.0, 1.2).from(-3.0)
	_victory_sway_tween.tween_property(victory_message, "rotation_degrees", -3.0, 1.2)


func _toggle_pause() -> void:
	if _is_run_ended():
		return
	if Coop.playing:
		Coop.toggle_pause()
		pause_menu.visible = Coop.local_pause
		return
	var tree := get_tree()
	tree.paused = not tree.paused
	pause_menu.visible = tree.paused


# Предметы инвентарь
const SlotScene: PackedScene = preload("uid://bmr2p245fgr3l")
func set_network_inventory(items: Array, glasses: bool) -> void:
	_network_items = items
	_network_glasses = glasses
	_refresh_bonus_labels()
	_render_inventory()


func _render_inventory() -> void:
	var items: Array = _network_items
	if not network_view:
		if not is_instance_valid(_fog_player):
			return
		items = _fog_player.inventory.items
	# Reuse slots so a change while Tab is open preserves hover and scroll.
	while items_container.get_child_count() > items.size():
		items_container.get_child(-1).free()
	for i in items.size():
		var item_data: Dictionary = items[i]
		if i >= items_container.get_child_count():
			items_container.add_child(SlotScene.instantiate())
		var slot := items_container.get_child(i) as InventorySlot
		slot.set_icon(item_data.icon)
		# Network entries already contain the description chosen for this player.
		slot.set_tooltip(item_data.tooltip2 if not network_view and _has_glasses() else item_data.tooltip)
		slot.set_count(item_data.count)

func bufs_render() -> void:
	refresh_secret_status()
	var buff := GameState.get_level_bufs()
	var buff_name = buff[0]
	var dungeon := get_tree().current_scene
	var godless := 0
	if dungeon != null and dungeon.has_method("secret_floors_enabled") and dungeon.secret_floors_enabled() \
			and dungeon.extra_floor.route == 0:
		godless = dungeon.extra_floor.godless_active
	_fog_overlay.visible = buff_name == "Fog" and is_instance_valid(_fog_player)
	toxic_color.visible = buff_name == "Toxic"
	if buff_name != 'Nothing' or godless > 0:
		var title: String = "" if buff_name == "Nothing" else buff_name
		if godless > 0:
			title += ("\n" if not title.is_empty() else "") + "Godless Curse: %d%%" % godless
		effect_label.text = title
		effect_timer.start()
		effect_label.label_settings.set_font_color(buff[1])
		effect_label.show()
	else:
		_on_effect_timer_timeout()
		print('bufs_render nothing')


func refresh_secret_status() -> void:
	var dungeon := get_parent()
	if is_instance_valid(_secret_status) and dungeon.has_method("secret_floors_enabled"):
		_secret_status.refresh(dungeon.extra_floor)

func _on_effect_timer_timeout() -> void:
	effect_label.hide()


func _toggle_full_ui() -> void:
	ui_open = not ui_open
	stats_panel.visible = ui_open
	inventory_panel.visible = ui_open
	equip_panel.visible = ui_open
	_secret_status.visible = ui_open
	vitals.highlight_coins()
	if ui_open:
		# The popup occupies the last three inventory slots on the bottom row.
		_achievement_popup.hide()
		_achievement_popup_timer.paused = true
		_render_inventory()
		var dungeon := get_tree().current_scene
		if dungeon and dungeon.has_method("refresh_minimap"):
			dungeon.refresh_minimap()
	else:
		_resume_achievements()
	_refresh_minimap_visibility()

# Ачивки
func _resume_achievements() -> void:
	_achievement_popup_timer.paused = false
	if _achievement_popup_timer.is_stopped():
		_show_next_achievement_popup()
	else:
		_achievement_popup.show()


func _show_new_achievement(popup_path: String) -> void:
	if popup_path.is_empty() or popup_path == "-" or not ResourceLoader.exists(popup_path, "Texture2D"):
		return
	var texture := load(popup_path) as Texture2D
	if texture == null:
		return
	_achievement_popup_queue.append(texture)
	if not ui_open and _achievement_popup_timer.is_stopped():
		_show_next_achievement_popup()


func _show_next_achievement_popup() -> void:
	if _achievement_popup_queue.is_empty():
		_achievement_popup.hide()
		return
	_achievement_popup_sprite.texture = _achievement_popup_queue.pop_front()
	_achievement_popup.show()
	_achievement_popup_timer.start()


func _on_achiv_timer_timeout() -> void:
	_show_next_achievement_popup()


const Vitals := preload("res://game/HUD/player_vitals.gd")
@onready var vitals: Vitals = $HUD/LeftUpVBoxContainer

@onready var inventory_panel: Control = $HUD/InventoryList
@onready var items_container: GridContainer = $HUD/InventoryList/ItemsScroll/ItemsGridContainer
@onready var items_scroll: ScrollContainer = $HUD/InventoryList/ItemsScroll

@onready var equip_panel: Panel = $HUD/EquipPanel
@onready var ability_slot_container: Control = $HUD/AbilitySlot
@onready var HeadSlot: InventorySlotAlt = $HUD/EquipPanel/HeadSlot/Slot
@onready var ChestSlot: InventorySlotAlt = $HUD/EquipPanel/ChestSlot/Slot
@onready var WeaponSlot: InventorySlotAlt = $HUD/EquipPanel/WeaponSlot/Slot
@onready var BootsSlot: InventorySlotAlt = $HUD/EquipPanel/BootsSlot/Slot


func show_promotion_slots(equipment: Dictionary) -> void:
	var row := $HUD/EquipPanel/PromotionSlots
	for slot: InventorySlotAlt in row.get_children():
		var scene := EquipManager.get_equipment_scene(equipment.get(str(slot.name), ""))
		if scene == null:
			slot.set_tooltip("Promotion: empty " + str(slot.name))
			slot.set_icon(null)
		else:
			var pickup: Base_equip = scene.instantiate()
			slot.set_tooltip("%s\n%s" % [pickup.interact_name, pickup.equip_tooltip])
			slot.set_icon(pickup.equip_icon)
			pickup.free()
	row.show()
@onready var AbilitySlot: InventorySlotAlt = $HUD/AbilitySlot/Slot


@onready var death_menu: Control = $HUD/DeathMenu
@onready var distance_label: Label = $HUD/DeathMenu/VBoxContainer/DistanceLabel
@onready var kills_label: Label = $HUD/DeathMenu/VBoxContainer/KillsLabel
@onready var time_label: Label = $HUD/DeathMenu/VBoxContainer/TimeLabel
@onready var victory_menu: Control = $HUD/VictoryMenu
@onready var victory_message: Label = $HUD/VictoryMenu/DifficultyMessage
@onready var victory_texture: TextureRect = $HUD/VictoryMenu/TextureRect
@onready var victory_distance_label: Label = $HUD/VictoryMenu/VBoxContainer/DistanceLabel
@onready var victory_kills_label: Label = $HUD/VictoryMenu/VBoxContainer/KillsLabel
@onready var pause_menu: Control = $HUD/PauseMenu

@onready var stats_panel: Control = $HUD/StatsPanel

@onready var hit_points_stat: AnimatedSprite2D = $HUD/StatsPanel/Brown_Stat
@onready var luck_stat: AnimatedSprite2D = $HUD/StatsPanel/Green_stat
@onready var range_stat: AnimatedSprite2D = $HUD/StatsPanel/Purple_Stat
@onready var damage_stat: AnimatedSprite2D = $HUD/StatsPanel/Red_Stat
@onready var fire_rate_stat: AnimatedSprite2D = $HUD/StatsPanel/Sea_Stat 
@onready var spread_stat: AnimatedSprite2D = $HUD/StatsPanel/Yellow_Stat
@onready var magic_stat: AnimatedSprite2D = $HUD/StatsPanel/Pink_Stat
@onready var move_speed_stat: AnimatedSprite2D = $HUD/StatsPanel/Blue_Stat
@onready var _stat_sprites: Array[AnimatedSprite2D] = [
	hit_points_stat, move_speed_stat, luck_stat, magic_stat,
	damage_stat, spread_stat, range_stat, fire_rate_stat,
]

@onready var effect_label: Label = $HUD/Effect/Effect_Label
@onready var effect_timer: Timer = $HUD/Effect/Effect_timer
@onready var toxic_color = $HUD/Toxic

@onready var minimap_panel: Control = $HUD/Minimap
@onready var minimap_label: Label = $HUD/Minimap/MapLabel
var _minimap_text := ""
var _minimap_level := 1
const BOSS_HP_ROW_MAX_WIDTH := 360.0
var _boss_hp_root: HBoxContainer = null


func _configure_minimap() -> void:
	minimap_label.add_theme_font_override("font", font)
	minimap_panel.visible = false
	if Coop.playing:
		# Keep the middle of the top row free for the teammate and boss bars.
		minimap_panel.position = Vector2(120, 98)


func update_minimap(map_text: String, minimap_level: int) -> void:
	_minimap_text = map_text
	_minimap_level = minimap_level
	minimap_label.text = map_text
	_refresh_minimap_visibility()


func _refresh_minimap_visibility() -> void:
	minimap_panel.visible = ui_open and _minimap_level > 1


#Временные кнопки
func _on_button_play_pressed() -> void:
	_toggle_pause()

func _on_button_restart_pressed() -> void:
	if Coop.playing:
		Coop.restart()
		return
	if not GameState.in_tutorial and RunSave.clear_checkpoint() != OK:
		return
	var tree := get_tree()
	SoundManager.stop_all()
	tree.paused = false
	tree.reload_current_scene() 

func _on_button_main_pressed() -> void:
	if network_view:
		Coop.leave()
		return
	if GameState.in_tutorial:
		if TutorialProgress.complete() == OK:
			_return_to_main_menu()
		return
	if RunSave.clear_checkpoint() == OK:
		_return_to_main_menu()


func _on_button_main_save_pressed() -> void:
	_return_to_main_menu()


func _return_to_main_menu() -> void:
	if Coop.playing:
		Coop.leave()
		return
	var tree := get_tree()
	SoundManager.stop_all()
	tree.paused = false
	tree.change_scene_to_file("uid://ckbshuddtl78y")
