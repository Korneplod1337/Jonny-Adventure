extends CanvasLayer

@export var characters: Array[CharacterSelectEntry] = []
@export var lock_portrait: Texture2D = preload("res://image/main_menu/char_select_lock.png")
@export var lock_portrait_selected: Texture2D = preload("res://image/main_menu/char_select_lock_select.png")

@export_group("Layout")
@export var center_scale := Vector2(1.75, 1.75)
@export var side_scale := Vector2(1.25, 1.25)
@export var side_modulate := Color(0.75, 0.75, 0.75, 0.85)
@export var locked_modulate := Color(0.55, 0.55, 0.55, 0.75)

@export_group("Carousel Animation")
@export_range(0.05, 0.5, 0.01, "suffix:s") var single_step_duration := 0.18
@export_range(0.05, 0.6, 0.01, "suffix:s") var double_step_duration := 0.28

const DETAILS_MEDAL_INDEX := 3
const CENTER_SLOT := 2
const MEDAL_EMPTY_SMALL := preload("res://image/main_menu/locations_mark1.png")
const MEDAL_FILLED_SMALL := [
	preload("res://image/main_menu/locations_mark2.png"),
	preload("res://image/main_menu/locations_mark3.png"),
	preload("res://image/main_menu/locations_mark4.png"),
	preload("res://image/main_menu/locations_mark5.png"),
	preload("res://image/main_menu/locations_mark6.png"),
	preload("res://image/main_menu/locations_mark7.png"),
]
const MEDAL_EMPTY_BIG := preload("res://image/main_menu/locations_mark8.png")
const MEDAL_FILLED_BIG := preload("res://image/main_menu/locations_mark9.png")
const MedalDrop := preload("res://menu_scripts/medal_drop.gd")
const MEDAL_INTERVAL := 0.25

@onready var _slot_prev2: Control = $Carousel/SlotPrev2
@onready var _slot_prev: Control = $Carousel/SlotPrev
@onready var _slot_center: Button = $Carousel/SlotCenter
@onready var _slot_next: Control = $Carousel/SlotNext
@onready var _slot_next2: Control = $Carousel/SlotNext2
@onready var _medals_panel: HBoxContainer = $MedalsPanel
@onready var _character_details = $CharacterDetails

@onready var _medal_slots: Array[TextureRect] = [
	$MedalsPanel/SmallMedals/Medal1,
	$MedalsPanel/SmallMedals/Medal2,
	$MedalsPanel/SmallMedals/Medal3,
	$MedalsPanel/SmallMedals/Medal4,
	$MedalsPanel/SmallMedals/Medal5,
	$MedalsPanel/SmallMedals/Medal6,
	$MedalsPanel/MedalBig,
]
var _medal_drops: Array[MedalDrop] = []
@onready var _skin_panel: Control = $SkinPanel
@onready var _switch_skin_button: Button = $SkinPanel/SwitchSkinButton
@onready var _skin_name_label: Label = $SkinPanel/SkinNameLabel

var _current_index := 0
var _carousel_slots: Array[Control] = []
var _carousel_tween: Tween
var _moving_slots: Array[Control] = []
var _queued_offset := 0


func _ready() -> void:
	_carousel_slots = [_slot_prev2, _slot_prev, _slot_center, _slot_next, _slot_next2]
	# В сцене слой виден для раскладки в редакторе; в игре первым открывается главное меню.
	if get_parent().get_node("start_menu").visible:
		hide()
	visibility_changed.connect(_on_visibility_changed)
	_connect_carousel()
	_switch_skin_button.pressed.connect(_on_switch_skin_pressed)
	CharacterMedalsManager.load_medals()
	CharacterMedalsManager.ensure_all_characters()
	update_character_unlocks()
	_restore_last_character()
	_refresh_carousel()


func _process(_delta: float) -> void:
	if not DebugMenu.blocks_gameplay_input() and Input.is_action_just_pressed('Escape') and self.visible:
		_on_exit_pressed()


func update_character_unlocks() -> void:
	if CharacterMedalsManager.are_all_characters_unlocked():
		for entry in characters:
			if entry != null:
				entry.unlocked = true
		return
	for ach_id in AchivStatsRegistry.CHARACTER_UNLOCKS.keys():
		if not AchievementManager.is_unlocked(ach_id):
			continue
		for character_id in AchivStatsRegistry.CHARACTER_UNLOCKS[ach_id]:
			for entry in characters:
				if entry != null and entry.id == character_id:
					entry.unlocked = true


func _connect_carousel() -> void:
	_slot_center.pressed.connect(_on_center_pressed)
	$BtnLeft.pressed.connect(_on_prev_pressed)
	$BtnRight.pressed.connect(_on_next_pressed)
	for slot in _carousel_slots:
		for child in slot.get_children():
			if child is Control:
				child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if slot != _slot_center:
			slot.pressed.connect(_on_side_slot_pressed.bind(slot))


func _on_side_slot_pressed(slot: Control) -> void:
	var slot_index := _carousel_slots.find(slot)
	if slot_index >= 0:
		_scroll_carousel(slot_index - CENTER_SLOT)


func _on_visibility_changed() -> void:
	if visible:
		CharacterMedalsManager.load_medals()
		CharacterMedalsManager.ensure_all_characters()
		update_character_unlocks()
		_restore_last_character()
		_refresh_carousel()
	else:
		_finish_medal_drops()
		_cancel_scroll()
		_persist_current_character()


func _persist_current_character() -> void:
	var entry := _get_character_at(0)
	if entry != null and not entry.id.is_empty():
		CharacterMedalsManager.set_last_character(entry.id)


func _restore_last_character() -> void:
	var last_id := CharacterMedalsManager.get_last_character()
	if last_id.is_empty() or characters.is_empty():
		return
	for i in characters.size():
		if characters[i] != null and characters[i].id == last_id:
			_current_index = i
			return


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_left"):
		_on_prev_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_on_next_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		_on_center_pressed()
		get_viewport().set_input_as_handled()


func _wrap_index(index: int) -> int:
	var count := characters.size()
	if count == 0:
		return 0
	return ((index % count) + count) % count


func _on_prev_pressed() -> void:
	_scroll_carousel(-1)


func _on_next_pressed() -> void:
	_scroll_carousel(1)


func _scroll_carousel(offset: int) -> void:
	if not visible or offset == 0 or characters.size() < 2:
		return
	if _carousel_tween != null:
		_queued_offset = offset
		return
	if _wrap_index(_current_index + offset) == _current_index:
		return

	_finish_medal_drops()
	var last_slot := _carousel_slots.size() - 1
	var duration := single_step_duration if absi(offset) == 1 else double_step_duration
	_carousel_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN_OUT)

	for from_index in range(mini(0, offset), maxi(last_slot, last_slot + offset) + 1):
		var entry := _get_character_at(from_index - CENTER_SLOT)
		if entry == null:
			continue
		var to_index := from_index - offset
		var source := _carousel_slots[clampi(from_index, 0, last_slot)]
		var moving := source.duplicate(0) as Button
		moving.mouse_filter = Control.MOUSE_FILTER_IGNORE
		moving.disabled = false
		$Carousel.add_child(moving)
		_moving_slots.append(moving)
		_apply_slot(moving, entry, from_index == CENTER_SLOT)
		moving.position = _slot_position(from_index)
		if from_index < 0 or from_index > last_slot:
			moving.modulate.a = 0.0
		var target_tint := _slot_tint(entry, to_index == CENTER_SLOT)
		if to_index < 0 or to_index > last_slot:
			target_tint.a = 0.0
		var target_scale := center_scale if to_index == CENTER_SLOT else side_scale
		_carousel_tween.tween_property(moving, "position", _slot_position(to_index), duration)
		_carousel_tween.tween_property(moving, "scale", target_scale, duration)
		_carousel_tween.tween_property(moving, "modulate", target_tint, duration)

	if _moving_slots.is_empty():
		_finish_scroll(offset)
		return
	for slot in _carousel_slots:
		slot.hide()
	_carousel_tween.finished.connect(_finish_scroll.bind(offset))


func _slot_position(index: int) -> Vector2:
	var last_slot := _carousel_slots.size() - 1
	if index < 0:
		var first := _carousel_slots[0].position
		return first + (_carousel_slots[1].position - first) * index
	if index > last_slot:
		var last := _carousel_slots[last_slot].position
		return last + (last - _carousel_slots[last_slot - 1].position) * (index - last_slot)
	return _carousel_slots[index].position


func _finish_scroll(offset: int) -> void:
	var queued := _queued_offset
	_cancel_scroll()
	_current_index = _wrap_index(_current_index + offset)
	_refresh_carousel()
	_scroll_carousel(queued)


func _cancel_scroll() -> void:
	if _carousel_tween != null:
		_carousel_tween.kill()
		_carousel_tween = null
	for slot in _moving_slots:
		slot.hide()
		slot.queue_free()
	_moving_slots.clear()
	_queued_offset = 0


func _get_character_at(offset: int) -> CharacterSelectEntry:
	if characters.is_empty():
		return null
	return characters[_wrap_index(_current_index + offset)]


func _refresh_carousel() -> void:
	for i in _carousel_slots.size():
		_apply_slot(_carousel_slots[i], _get_character_at(i - CENTER_SLOT), i == CENTER_SLOT)
	var entry := _get_character_at(0)
	_slot_center.disabled = entry == null or not _allowed(entry)
	_refresh_medals(entry)
	_refresh_skin_panel(entry)
	if entry != null and _allowed(entry) and CharacterMedalsManager.is_medal_unlocked(entry.id, DETAILS_MEDAL_INDEX):
		_character_details.show_character(entry)
	else:
		_character_details.hide()


func _refresh_medals(entry: CharacterSelectEntry) -> void:
	_finish_medal_drops()
	if entry == null:
		_medals_panel.hide()
		return
	_medals_panel.show()
	var medals := CharacterMedalsManager.get_medals(entry.id)
	# _ready также обновляет скрытое меню. Забираем всю серию только при показе.
	var pending := CharacterMedalsManager.take_pending_medals(entry.id) if visible else 0
	for i in _medal_slots.size():
		var slot := _medal_slots[i]
		var big := i == MEDAL_FILLED_SMALL.size()
		slot.texture = MEDAL_EMPTY_BIG if big else MEDAL_EMPTY_SMALL
		if not medals[i]:
			continue
		var filled: Texture2D = MEDAL_FILLED_BIG if big else MEDAL_FILLED_SMALL[i]
		if (pending & (1 << i)) == 0:
			slot.texture = filled
			continue
		var drop := MedalDrop.new()
		slot.add_child(drop)
		drop.start(slot, filled, big, _medal_drops.size() * MEDAL_INTERVAL)
		_medal_drops.append(drop)


func _finish_medal_drops() -> void:
	for drop in _medal_drops:
		if is_instance_valid(drop):
			drop.finish()
	_medal_drops.clear()


func _refresh_skin_panel(entry: CharacterSelectEntry) -> void:
	if entry == null or not _allowed(entry):
		_skin_panel.hide()
		return
	var unlocked := entry.get_unlocked_skins()
	if unlocked.size() <= 1:
		_skin_panel.hide()
		return
	_skin_panel.show()
	var skin := entry.get_selected_skin()
	_skin_name_label.text = skin.display_name if skin else ""
	_position_skin_name.call_deferred()


func _position_skin_name() -> void:
	if not _skin_panel.visible:
		return
	_switch_skin_button.reset_size()
	_skin_name_label.reset_size()
	var gap := 16.0
	var btn_pos := _switch_skin_button.position
	var btn_size := _switch_skin_button.size
	_skin_name_label.position = Vector2(
		btn_pos.x + btn_size.x + gap,
		btn_pos.y + (btn_size.y - _skin_name_label.size.y) * 0.5
	)


func _on_switch_skin_pressed() -> void:
	if _carousel_tween != null:
		return
	var entry := _get_character_at(0)
	if entry == null or not entry.unlocked:
		return
	var next := entry.cycle_next_skin()
	if next:
		_skin_name_label.text = next.display_name
		_position_skin_name.call_deferred()


func _allowed(entry: CharacterSelectEntry) -> bool:
	return entry.unlocked and (not Coop.enabled or entry.id in Coop.available)


func _apply_slot(slot: Control, entry: CharacterSelectEntry, is_center: bool) -> void:
	if entry == null:
		slot.hide()
		return

	slot.show()
	slot.scale = center_scale if is_center else side_scale
	slot.modulate = _slot_tint(entry, is_center)

	var portrait: TextureRect = slot.get_node("Portrait")
	var name_label: Label = slot.get_node_or_null("Name")
	var name_sprite: TextureRect = slot.get_node_or_null("NameSprite")
	var select_overlay: CanvasItem = slot.get_node_or_null("SelectOverlay")

	var texture := entry.portrait
	if not _allowed(entry):
		texture = entry.portrait_locked if entry.portrait_locked else (
			lock_portrait_selected if is_center else lock_portrait
		)

	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture = texture
	if _allowed(entry) and is_center:
		portrait.texture = entry.portrait_selected if entry.portrait_selected else entry.portrait

	if select_overlay:
		select_overlay.visible = false
		select_overlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	if name_sprite and entry.name_texture:
		name_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		name_sprite.texture = entry.name_texture
		name_sprite.show()
		if name_label:
			name_label.hide()
	elif name_label:
		name_label.text = entry.display_name
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_label.clip_text = false
		name_label.show()
		if name_sprite:
			name_sprite.hide()


func _slot_tint(entry: CharacterSelectEntry, is_center: bool) -> Color:
	if not _allowed(entry):
		return locked_modulate
	return Color.WHITE if is_center else side_modulate


func _on_center_pressed() -> void:
	if _carousel_tween != null:
		return
	var entry := _get_character_at(0)
	if entry == null or not _allowed(entry):
		return
	var skin := entry.get_selected_skin()
	DungeonManager.selected_character = entry.id
	DungeonManager.selected_skin_id = skin.id if skin else CharacterMedalsManager.DEFAULT_SKIN_ID
	DungeonManager.selected_skin = skin
	CharacterMedalsManager.set_last_character(entry.id)
	if skin:
		CharacterMedalsManager.set_selected_skin(entry.id, skin.id)
	hide()
	if Coop.enabled:
		Coop.select(entry.id, DungeonManager.selected_skin_id)
		get_parent().get_node("CoopLobby").show()
		return
	get_parent().get_node("Diff_select_menu").show()


func _on_exit_pressed() -> void:
	hide()
	if Coop.enabled:
		get_parent().get_node("CoopLobby").show()
		return
	get_parent().get_node("start_menu").show()


func _on_exit_mouse_entered() -> void:
	$exit/exit_select.show()


func _on_exit_mouse_exited() -> void:
	$exit/exit_select.hide()
