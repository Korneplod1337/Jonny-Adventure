extends Control

const CONTINUE_TEXTURE := preload("res://image/main_menu/button_new_game_select_Continue.png")
const BUTTON_POP_DURATION := 0.25
const BUTTON_SETTLE_DURATION := 0.25
const BUTTON_GROUP_DELAY := 0.2
const BUTTON_PEAK_SCALE := 1.2
const BUTTON_PEAK_TILT := 15.0
const BUTTON_PEAK_RISE := Vector2(0.0, -8.0)
const BUTTON_ENTRANCE_GROUPS := [
	[&"Button_tutorial"],
	[&"Button_NewGame", &"Button_achivement"],
	[&"Button_stats", &"Button_Settings"],
	[&"Button_Quit", &"Button_patch_note"],
]

@onready var _start_menu: CanvasLayer = get_parent()
@onready var _new_game_hover: Sprite2D = $Button_NewGame/Select_NewGame
@onready var _new_game_texture := _new_game_hover.texture
@onready var line_edit: LineEdit = $"../LineEdit"
@onready var _new_year_checkbox: CheckBox = $"../NewYearCheckBox"

var _button_home: Dictionary[Button, Dictionary] = {}
var _entrance_tween: Tween
var lobby: CanvasLayer


func _ready() -> void:
	$Button_tutorial.visible = GameState.RELEASE_MODE or Coop.enabled
	if Coop.enabled:
		$Button_NewGame.icon = preload("res://image/main_menu/button_Host_not.png")
		_new_game_texture = preload("res://image/main_menu/button_Host_select.png")
		_new_game_hover.texture = _new_game_texture
		$Button_tutorial.icon = preload("res://image/main_menu/button_Join1.png")
		$Button_tutorial/Select_tutorial.texture = preload("res://image/main_menu/button_Join2.png")
		lobby = preload("res://coop/lobby.gd").new()
		lobby.name = "CoopLobby"
		get_parent().get_parent().add_child.call_deferred(lobby)
	get_parent().get_parent().get_node("Main_menu_music").play()
	get_parent().get_parent().get_node('settings_menu/Settings_layer/Settings_Control/Button_sound').update_audio()
	_new_year_checkbox.toggled.connect(_on_new_year_toggled)
	NewYearMode.availability_changed.connect(_refresh_new_year_checkbox)
	_refresh_new_year_checkbox()
	_start_menu.visibility_changed.connect(_on_start_menu_visibility_changed)
	# Даём перетаскиваемым кнопкам сначала запомнить исходную позицию.
	_on_start_menu_visibility_changed.call_deferred()


func _refresh_new_year_checkbox() -> void:
	_new_year_checkbox.set_pressed_no_signal(NewYearMode.enabled)
	_new_year_checkbox.visible = NewYearMode.available


func _on_new_year_toggled(pressed: bool) -> void:
	NewYearMode.enabled = pressed


func _on_start_menu_visibility_changed() -> void:
	_restore_menu_buttons()
	if not _start_menu.visible:
		return

	_entrance_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in BUTTON_ENTRANCE_GROUPS.size():
		for button_name in BUTTON_ENTRANCE_GROUPS[i]:
			_queue_button_entrance(get_node(NodePath(button_name)), i * BUTTON_GROUP_DELAY)
	_entrance_tween.finished.connect(_restore_menu_buttons)


func _queue_button_entrance(button: FloatingMenuButton, delay: float) -> void:
	button.reset_to_dock()
	var home := {
		"position": button.position,
		"scale": button.scale,
		"rotation": button.rotation_degrees,
		"pivot": button.pivot_offset,
		"mouse_filter": button.mouse_filter,
	}
	_button_home[button] = home
	var center := button.size * 0.5
	var center_before := button.get_global_transform() * center
	button.pivot_offset = center
	button.global_position += center_before - button.get_global_transform() * center
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.scale *= 0.001

	var resting_position := button.position
	var peak_scale: Vector2 = home.scale * BUTTON_PEAK_SCALE
	var peak_rotation: float = home.rotation + BUTTON_PEAK_TILT
	var peak_position := resting_position + BUTTON_PEAK_RISE
	var settle_start := delay + BUTTON_POP_DURATION
	_entrance_tween.tween_property(button, "scale", peak_scale, BUTTON_POP_DURATION) \
		.set_delay(delay)
	_entrance_tween.tween_property(button, "rotation_degrees", peak_rotation, BUTTON_POP_DURATION) \
		.set_delay(delay)
	_entrance_tween.tween_property(button, "position", peak_position, BUTTON_POP_DURATION) \
		.set_delay(delay)
	_entrance_tween.tween_property(button, "scale", home.scale, BUTTON_SETTLE_DURATION) \
		.from(peak_scale).set_delay(settle_start)
	_entrance_tween.tween_property(button, "rotation_degrees", home.rotation, BUTTON_SETTLE_DURATION) \
		.from(peak_rotation).set_delay(settle_start)
	_entrance_tween.tween_property(button, "position", resting_position, BUTTON_SETTLE_DURATION) \
		.from(peak_position).set_delay(settle_start)
	_entrance_tween.tween_callback(_restore_menu_button.bind(button)) \
		.set_delay(settle_start + BUTTON_SETTLE_DURATION)


func _restore_menu_buttons() -> void:
	if _entrance_tween != null:
		_entrance_tween.kill()
		_entrance_tween = null
	for button in _button_home.keys():
		_restore_menu_button(button)


func _restore_menu_button(button: FloatingMenuButton) -> void:
	var home := _button_home[button]
	button.scale = home.scale
	button.rotation_degrees = home.rotation
	button.pivot_offset = home.pivot
	button.position = home.position
	button.mouse_filter = home.mouse_filter
	button.reset_to_dock()
	_button_home.erase(button)


func _unhandled_input(event: InputEvent) -> void:
	if not get_parent().visible:
		return
	if line_edit.has_focus():
		return
	if event.is_action_pressed("space"):
		get_viewport().set_input_as_handled()
		_on_button_new_game_pressed()


func _checkpoint_character(checkpoint: Dictionary) -> CharacterSelectEntry:
	if not checkpoint.is_empty():
		for entry: CharacterSelectEntry in $"../../Char_select_menu".characters:
			if entry.id == checkpoint.character:
				return entry
	return null


func _on_button_new_game_mouse_entered() -> void:
	var can_continue := not Coop.enabled and _checkpoint_character(RunSave.read_checkpoint()) != null
	_new_game_hover.texture = CONTINUE_TEXTURE if can_continue else _new_game_texture
	_new_game_hover.show()


func _on_button_new_game_mouse_exited() -> void:
	_new_game_hover.hide()


func _on_button_settings_mouse_entered() -> void:
	$Button_Settings/Select_Settings.show()
func _on_button_settings_mouse_exited() -> void:
	$Button_Settings/Select_Settings.hide()


func _on_button_quit_mouse_entered() -> void:
	$Button_Quit/Select_Quit.show()
func _on_button_quit_mouse_exited() -> void:
	$Button_Quit/Select_Quit.hide()


func _on_button_achivement_mouse_entered() -> void:
	$Button_achivement/Select_achivement.show()
func _on_button_achivement_mouse_exited() -> void:
	$Button_achivement/Select_achivement.hide()


func _on_button_quit_pressed() -> void:
	get_tree().quit()

func _on_button_settings_pressed() -> void:
	get_parent().get_parent().get_node('settings_menu/Settings_layer').show()
	get_parent().get_parent().get_node('start_menu').hide()


func _on_button_achivement_pressed() -> void:
	get_parent().get_parent().get_node('start_menu').hide()
	get_parent().get_parent().get_node('Achivements_menu').show()


func _on_button_stats_pressed() -> void:
	get_parent().get_parent().get_node('start_menu').hide()
	get_parent().get_parent().get_node('stats_menu').show()
	

func _on_button_stats_mouse_entered() -> void:
	$Button_stats/Select_stats.show()
func _on_button_stats_mouse_exited() -> void:
	$Button_stats/Select_stats.hide()


func _on_button_new_game_pressed() -> void:
	if Coop.enabled:
		lobby.open(true)
		return
	var menu := get_parent().get_parent()
	var character_menu := menu.get_node("Char_select_menu")
	var checkpoint := RunSave.read_checkpoint()
	var entry := _checkpoint_character(checkpoint)
	if entry != null:
		DungeonManager.selected_character = entry.id
		DungeonManager.selected_skin = entry.get_skin_by_id(checkpoint.skin)
		DungeonManager.selected_skin_id = checkpoint.skin
		DungeonManager.difficulty = checkpoint.difficulty
		RunSave.pending = checkpoint
		if get_tree().change_scene_to_file("res://game/dungeon.tscn") == OK:
			return
		RunSave.pending.clear()
	menu.get_node("start_menu").hide()
	character_menu.show()


var secret_codes := {
	"bobrinaya ohota": "achiv",
	"avtomatic123": "matic",
	"dlc artbook": "artbook",
	"ieuunlocktre": "ieuunlock",
	"unlockstatstre": "stats_collection",
	"unlockcharstre": "unlockchars",
	"unlockmedalstre": "unlockmedals",
	"jonnydebugtre": "debug_menu",
}

func _SecretCode_pressed() -> void:
	var code := line_edit.text.strip_edges().to_lower()
	if secret_codes.has(code):
		match secret_codes[code]:
			"achiv":
				pass

			"matic":
				CharacterMedalsManager.unlock_skin("Jonny", "default_alt")
				print("Открыт новый скин")

			"artbook":
				pass

			"ieuunlock":
				_unlock_all_items_and_equip()
				print("Открыты все предметы и экипировка")
			"stats_collection":
				StatsManager.show_full_collection = not StatsManager.show_full_collection
				if StatsManager.save_statistic() != OK:
					StatsManager.show_full_collection = not StatsManager.show_full_collection
					push_error("Не удалось сохранить режим коллекции Stats")
					return
				print("Полная коллекция Stats: ", StatsManager.show_full_collection)
			"unlockchars":
				CharacterMedalsManager.unlock_all_characters()
				get_parent().get_parent().get_node("Char_select_menu").update_character_unlocks()
				print("Открыты все персонажи")
			"unlockmedals":
				CharacterMedalsManager.unlock_all_medals()
				print("Открыты все медали персонажей")
			"debug_menu":
				DebugMenu.unlock()
		print("Верный код")
		line_edit.clear()

	else:
		print("Неверный код")


func _unlock_all_items_and_equip() -> void:
	AchievementManager.force_unlock_all()
	ItemManager.update_unlocks()
	# Секреты обучения открываются отдельно от достижений.
	for id in ItemManager.SECRET_ITEMS:
		ItemManager.unlock_item(id)
	EquipManager.update_unlocks()
	var char_menu := get_parent().get_parent().get_node_or_null("Char_select_menu")
	if char_menu and char_menu.has_method("update_character_unlocks"):
		char_menu.update_character_unlocks()


func _on_button_tutorial_pressed() -> void:
	if Coop.enabled:
		lobby.open(false)
		return
	if not GameState.RELEASE_MODE:
		return
	get_parent().get_parent().get_node('start_menu').hide()
	get_parent().get_parent().get_node('Tutorial_select_menu').open()


func _on_button_tutorial_mouse_entered() -> void:
	$Button_tutorial/Select_tutorial.show()
func _on_button_tutorial_mouse_exited() -> void:
	$Button_tutorial/Select_tutorial.hide()


func _on_button_patch_note_pressed() -> void:
	get_parent().get_parent().get_node("start_menu").hide()
	get_parent().get_parent().get_node("Patch_note_menu").open()


func _on_button_patch_note_mouse_entered() -> void:
	$Button_patch_note/Select_patch_note.show()


func _on_button_patch_note_mouse_exited() -> void:
	$Button_patch_note/Select_patch_note.hide()
