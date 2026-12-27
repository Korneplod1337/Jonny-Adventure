extends CanvasLayer

const CHARS_PER_SEC := 20.0
const CAMERA_DURATION := 1.0
const CAMERA_ZOOM_MULT := 1.2
const VIGNETTE_ALPHA := 0.50
const CHOICE_FONT := preload("res://Fonts/JonnyAdventureFont2.ttf")
const CHOICE_FONT_SIZE := 32
const DODGE_OVERLAY := preload("res://z_mini_games/dodge-the-creeps/ui/dialog_overlay.tscn")
const BOBR_OVERLAY := preload("res://z_mini_games/bobrinaya-ohota/ui/dialog_overlay.tscn")
const DANCE_OVERLAY := preload("res://z_mini_games/dance-battle/battle.tscn")
const BobrOverlay := preload("res://z_mini_games/bobrinaya-ohota/ui/dialog_overlay.gd")

@onready var vignette: ColorRect = $Vignette
@onready var panel: PanelContainer = $Panel
@onready var speaker_label: Label = $Panel/Margin/VBox/Speaker
@onready var text_label: RichTextLabel = $Panel/Margin/VBox/DialogText
@onready var choices_box: VBoxContainer = $Panel/Margin/VBox/Choices
@onready var voice_player: AudioStreamPlayer = $VoicePlayer

var _trader_id: String = ""
var _dialog_id: String = ""
var _event_id: String = ""
var _focus_node: Node2D = null
var _nodes: Dictionary = {}
var _current_node_id: String = ""

var _chars_per_sec: float = CHARS_PER_SEC
var _full_char_count: int = 0
var _visible_chars: float = 0.0
var _shown_int: int = 0
var _plain_text: String = ""
var _pause_left: float = 0.0
var _typing: bool = false
var _closing: bool = false
var _intro_done: bool = false
var _minigame: Control
var _minigame_world: Node

var _mumble := MumbleSpeech.new()

var _player: Node2D = null
var _hud: Node = null
var _cam: Camera2D = null
var _orig_zoom: Vector2 = Vector2.ONE
var _orig_offset: Vector2 = Vector2.ZERO
var _orig_position: Vector2 = Vector2.ZERO
var _orig_limit_smoothed: bool = true
var _cam_hijacked: bool = false

const TRADER_NAMES := {
	"sherochka": "Sherochka",
	"pepyaka": "Pepyaka",
	"erik": "Erik",
}


func _ready() -> void:
	_mumble.setup(voice_player)


signal closed
signal page_shown(page: Dictionary)

var _local_dialog := false


func begin(trader_id: String, dialog_id: String, event_id: String, focus_node: Node2D,
		local_dialog: Dictionary = {}, actor: Node = DungeonManager.local_player) -> void:
	_trader_id = trader_id
	_dialog_id = dialog_id
	_event_id = event_id
	_focus_node = focus_node
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mumble.setup(voice_player)
	_mumble.load_voice(trader_id)

	_local_dialog = not local_dialog.is_empty()
	var dialog: Dictionary = local_dialog if _local_dialog else DialogDB.get_dialog(dialog_id)
	_nodes = dialog.get("nodes", {})
	_current_node_id = str(dialog.get("start", ""))

	speaker_label.text = TRADER_NAMES.get(trader_id, trader_id.capitalize())
	text_label.text = ""
	text_label.visible_characters = 0
	_clear_choices()
	vignette.modulate.a = 0.0
	panel.visible = false

	_player = actor as Node2D
	if Coop.playing:
		Coop.dialog = self
	# Both players see the host viewport during a conversation, including
	# when P2 initiated it and has no gameplay HUD on this machine.
	_hud = DungeonManager.local_player.hud if Coop.playing else (actor.hud if actor else null)

	if _player and _player.has_method("set_movement_locked"):
		_player.set_movement_locked(true)
	if _hud and _hud.has_method("set_ui_locked"):
		_hud.set_ui_locked(true)

	SoundManager.set_dialog_music_duck(true, CAMERA_DURATION)
	await _play_intro()
	_intro_done = true
	panel.visible = true
	_show_node(_current_node_id)


func _process(delta: float) -> void:
	if _closing or not _intro_done or not _typing:
		return

	if _pause_left > 0.0:
		_pause_left -= delta
		if _pause_left > 0.0:
			return

	_visible_chars += _chars_per_sec * delta
	var target := mini(int(_visible_chars), _full_char_count)

	## Раскрываем по одному символу, чтобы гласные/паузы сработали корректно.
	while _shown_int < target:
		_shown_int += 1
		text_label.visible_characters = _shown_int
		_on_char_revealed(_shown_int - 1)
		if _pause_left > 0.0:
			## Не копим прогресс за время паузы — зафиксировать visible float.
			_visible_chars = float(_shown_int)
			break

	if _shown_int >= _full_char_count and _pause_left <= 0.0:
		_finish_typing()


func _on_char_revealed(index: int) -> void:
	if index < 0 or index >= _plain_text.length():
		return
	var ch := _plain_text.substr(index, 1)
	_mumble.on_char(ch)
	var pause := MumbleSpeech.pause_for_char_at(_plain_text, index)
	if pause > 0.0:
		_pause_left = pause


func _skip_typing() -> void:
	if not _typing:
		return
	_mumble.stop()
	_pause_left = 0.0
	_finish_typing()


func _input(event: InputEvent) -> void:
	if Coop.playing and _player != DungeonManager.host_player:
		return
	if DebugMenu.owns_mouse_event(event):
		return
	if is_instance_valid(_minigame):
		if event.is_action_pressed("Escape") and not DebugMenu.blocks_gameplay_input():
			get_viewport().set_input_as_handled()
			_minigame.cancel()
		return
	if _closing or not _intro_done or not _typing:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_skip_typing()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if Coop.playing and _player != DungeonManager.host_player:
		return
	if DebugMenu.blocks_gameplay_input():
		return
	if _closing or not _intro_done:
		return
	if event.is_action_pressed("button_E") and _typing:
		_skip_typing()
		get_viewport().set_input_as_handled()


func guest_advance() -> void:
	if not _intro_done or _closing:
		return
	if _typing:
		_skip_typing()
	else:
		_close_dialog()


func _show_node(node_id: String) -> void:
	if _trader_id == "erik" and _nodes.has("locked") and node_id != "win" and DialogDB.is_bobr_locked():
		node_id = "locked"
	if node_id.is_empty() or not _nodes.has(node_id):
		_close_dialog()
		return
	_mumble.stop()
	_current_node_id = node_id
	var node: Dictionary = _nodes[node_id]
	var enter_actions: Array = node.get("enter_actions", [])
	if _player == DungeonManager.host_player and not enter_actions.is_empty():
		DialogDB.apply_actions(enter_actions, _focus_node)
	var raw_text := str(node.get("text", ""))
	text_label.text = DialogDB.format_dialog_text(raw_text)
	_plain_text = text_label.get_parsed_text()
	_full_char_count = text_label.get_total_character_count()
	_visible_chars = 0.0
	_shown_int = 0
	_pause_left = 0.0
	_typing = true
	text_label.visible_characters = 0
	_clear_choices()
	page_shown.emit(node)


func _finish_typing() -> void:
	_typing = false
	_pause_left = 0.0
	_mumble.stop()
	_visible_chars = float(_full_char_count)
	_shown_int = _full_char_count
	text_label.visible_characters = -1
	var node: Dictionary = _nodes.get(_current_node_id, {})
	if node.has("rewrite"):
		# Abruptly erase the slip, keeping the already typed greeting in place.
		await get_tree().create_timer(0.25).timeout
		if _closing:
			return
		_show_node(node.rewrite)
		_shown_int = String(node.keep).length()
		_visible_chars = float(_shown_int)
		text_label.visible_characters = _shown_int
		return
	if _player != DungeonManager.host_player:
		_clear_choices()
		if Coop.playing:
			_add_choice("P2 • E to leave", func(): pass)
		else:
			_add_choice("Leave", _close_dialog)
		return
	if node.has("finish_actions"):
		DialogDB.apply_actions(node.finish_actions, _focus_node)
	if node.get("completes_minigame", _current_node_id == "win"):
		DialogDB.complete_minigame_quest(_event_id, _focus_node)
	_build_choices()


func _style_choice_button(btn: Button) -> void:
	btn.add_theme_font_override("font", CHOICE_FONT)
	btn.add_theme_font_size_override("font_size", CHOICE_FONT_SIZE)


func _build_choices() -> void:
	_clear_choices()
	var node: Dictionary = _nodes.get(_current_node_id, {})
	var choices: Array = node.get("choices", [])
	if choices.is_empty():
		_add_choice("Leave", _close_dialog)
	else:
		for choice in choices:
			if choice is Dictionary:
				_add_choice(str(choice.get("text", "...")), _on_choice.bind(choice))

	var offers_minigame: bool = _player == DungeonManager.host_player and node.get("offers_minigame", false)
	var play_available := _trader_id != "erik" or not DialogDB.is_bobr_locked()
	if offers_minigame and play_available:
		var minigame_event := DialogDB.get_pending_minigame_event(_trader_id)
		if not minigame_event.is_empty():
			var label: String = {"erik": "Bobrinaya Ohota", "pepyaka": "Dance Battle", "sherochka": "Dodge the Creeps"}[_trader_id]
			_add_choice(label, _open_minigame_offer.bind(minigame_event))

	var just_won := DialogDB.get_minigame_mode(_event_id) >= 0 and GameState.is_dialog_event_completed(_event_id)
	var idle := _event_id.is_empty() and not DialogDB.has_pending_event_for(_trader_id)
	if play_available and not _local_dialog and (just_won or idle) \
			and not DialogDB.get_completed_minigame_modes(_trader_id).is_empty():
		_add_choice("Play again", _start_minigame)

	for button in choices_box.get_children():
		if button.text.nocasecmp_to("Leave") == 0:
			choices_box.move_child(button, -1)


func _add_choice(label: String, on_pressed: Callable) -> void:
	var button := Button.new()
	button.text = label
	_style_choice_button(button)
	button.pressed.connect(on_pressed)
	choices_box.add_child(button)


func _clear_choices() -> void:
	for child in choices_box.get_children():
		choices_box.remove_child(child)
		child.queue_free()


func _on_choice(choice: Dictionary) -> void:
	if _closing or _typing or is_instance_valid(_minigame):
		return
	if choice.get("give_torch", false) and not DialogDB.Story.give_torch(get_tree().current_scene):
		_show_node("waiting")
		return
	if choice.get("enchant_plain", false) and not DialogDB.Story.enchant_plain_weapon():
		_show_node("waiting")
		return
	var requirements: Array = choice.get("require", [])
	if not DialogDB.check_requirements(requirements):
		## Условие не выполнено — выходим без действий / complete_event.
		_close_dialog()
		return
	if choice.get("play_minigame", false):
		var mode := DialogDB.get_minigame_mode(_event_id)
		if mode != -1 and GameState.is_dialog_event_active(_event_id):
			_start_minigame(mode)
		return
	var actions: Array = choice.get("actions", [])
	var should_end: bool = DialogDB.apply_actions(actions, _focus_node)
	var next_id: String = str(choice.get("next", ""))
	if should_end or next_id.is_empty():
		_close_dialog()
		return
	_show_node(next_id)


func _open_minigame_offer(event_id: String) -> void:
	_event_id = event_id
	_dialog_id = DialogDB.EVENTS[event_id]["dialog"]
	var dialog := DialogDB.get_dialog(_dialog_id)
	_nodes = dialog["nodes"]
	_show_node(dialog["start"])


## Only an active mission supplies a fixed mode. Replays always open the game's menu.
func _start_minigame(mode := -1) -> void:
	if _closing or is_instance_valid(_minigame):
		return
	var is_bobr := _trader_id == "erik"
	if is_bobr and DialogDB.is_bobr_locked():
		return
	var completes_quest := mode >= 0
	var unlocked := DialogDB.get_completed_minigame_modes(_trader_id)
	if not completes_quest and unlocked.is_empty():
		return
	_mumble.stop()
	panel.hide()
	var overlay_scene := BOBR_OVERLAY if is_bobr else DODGE_OVERLAY
	if _trader_id == "pepyaka":
		overlay_scene = DANCE_OVERLAY
	_minigame = overlay_scene.instantiate() as Control
	_minigame.finished.connect(_on_minigame_finished.bind(completes_quest), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	_minigame_world = get_tree().current_scene
	if is_instance_valid(_minigame_world):
		_minigame_world.tree_exiting.connect(queue_free, CONNECT_ONE_SHOT)
	DialogDB.is_minigame_open = true
	SoundManager.set_minigame_music_paused(true)
	add_child(_minigame)
	if is_bobr:
		var bobr := _minigame as BobrOverlay
		var losses := 0
		if is_instance_valid(_minigame_world) and _minigame_world.has_method("record_bobr_losses"):
			losses = _minigame_world.bobr_floor_losses
			bobr.losses_changed.connect(_minigame_world.record_bobr_losses.bind(_minigame_world.current_floor))
		if completes_quest:
			bobr.start(mode, losses)
		else:
			bobr.show_menu(unlocked, losses)
	elif not completes_quest:
		_minigame.show_menu(unlocked)
	else:
		_minigame.start(mode)


func _on_minigame_finished(won: bool, completes_quest: bool) -> void:
	if is_queued_for_deletion():
		return
	_minigame.hide()
	_minigame.queue_free()
	_minigame = null
	_release_minigame_locks()
	panel.modulate.a = 0.0
	panel.show()
	create_tween().tween_property(panel, "modulate:a", 1.0, 0.22)
	if won and completes_quest:
		_show_node("win")
	elif _trader_id == "erik" and DialogDB.is_bobr_locked():
		if completes_quest:
			_show_node("locked")
		else:
			text_label.text = DialogDB.BOBR_LOCKED_TEXT
			_build_choices()
	else:
		_build_choices()


func _release_minigame_locks() -> void:
	if is_instance_valid(_minigame_world) and _minigame_world.tree_exiting.is_connected(queue_free):
		_minigame_world.tree_exiting.disconnect(queue_free)
	_minigame_world = null
	DialogDB.is_minigame_open = false
	SoundManager.set_minigame_music_paused(false)


func _exit_tree() -> void:
	if is_instance_valid(_minigame):
		_release_minigame_locks()
		DialogDB.is_dialog_open = false
		SoundManager.set_dialog_music_duck(false, 0.0)


func _play_intro() -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(vignette, "modulate:a", VIGNETTE_ALPHA, CAMERA_DURATION)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	if _player == null:
		await tween.finished
		return

	var camera_owner := DungeonManager.local_player if Coop.playing else _player
	_cam = camera_owner.get_node_or_null("Camera2D") as Camera2D
	if _cam == null or _focus_node == null or not is_instance_valid(_focus_node):
		await tween.finished
		return

	_orig_zoom = _cam.zoom
	_orig_offset = _cam.offset
	_orig_position = _cam.position
	_orig_limit_smoothed = _cam.limit_smoothed
	var target_zoom := _orig_zoom * CAMERA_ZOOM_MULT
	var start_center := _cam.get_screen_center_position()
	var focus_center := _clamp_camera_center(_cam, _focus_node.global_position, target_zoom)

	_cam.limit_smoothed = false
	_cam.top_level = true
	_cam.global_position = start_center
	_cam.offset = Vector2.ZERO
	_cam_hijacked = true

	await _tween_camera_look(_cam, start_center, focus_center, _orig_zoom, target_zoom, CAMERA_DURATION)


func _close_dialog() -> void:
	if _closing:
		return
	_closing = true
	_typing = false
	_mumble.stop()
	_clear_choices()
	panel.visible = false
	SoundManager.set_dialog_music_duck(false, CAMERA_DURATION)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(vignette, "modulate:a", 0.0, CAMERA_DURATION)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	if _cam_hijacked and is_instance_valid(_cam) and is_instance_valid(_player):
		var camera_owner := DungeonManager.local_player if Coop.playing else _player
		var return_center := _clamp_camera_center(_cam, camera_owner.global_position + _orig_offset, _orig_zoom)
		await _tween_camera_look(_cam, _cam.global_position, return_center, _cam.zoom, _orig_zoom, CAMERA_DURATION)
		_cam.top_level = false
		_cam.position = _orig_position
		_cam.offset = _orig_offset
		_cam.zoom = _orig_zoom
		_cam.limit_smoothed = _orig_limit_smoothed
		_cam_hijacked = false
	else:
		await tween.finished

	if _player and is_instance_valid(_player) and _player.has_method("set_movement_locked"):
		_player.set_movement_locked(false)
	if _hud and is_instance_valid(_hud) and _hud.has_method("set_ui_locked"):
		_hud.set_ui_locked(false)

	DialogDB.is_dialog_open = false
	closed.emit()
	queue_free()


func _tween_camera_look(cam: Camera2D, from_center: Vector2, to_center: Vector2, from_zoom: Vector2, to_zoom: Vector2, duration: float) -> void:
	var tween := create_tween()
	var step := func(t: float) -> void:
		if not is_instance_valid(cam):
			return
		var z: Vector2 = from_zoom.lerp(to_zoom, t)
		var desired: Vector2 = from_center.lerp(to_center, t)
		cam.zoom = z
		cam.global_position = _clamp_camera_center(cam, desired, z)
	tween.tween_method(step, 0.0, 1.0, duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished


func _clamp_camera_center(cam: Camera2D, desired: Vector2, zoom: Vector2) -> Vector2:
	var screen := cam.get_viewport_rect().size
	var half := Vector2(screen.x / zoom.x, screen.y / zoom.y) * 0.5
	var min_x := float(cam.limit_left) + half.x
	var max_x := float(cam.limit_right) - half.x
	var min_y := float(cam.limit_top) + half.y
	var max_y := float(cam.limit_bottom) - half.y
	if min_x > max_x:
		desired.x = (min_x + max_x) * 0.5
	else:
		desired.x = clampf(desired.x, min_x, max_x)
	if min_y > max_y:
		desired.y = (min_y + max_y) * 0.5
	else:
		desired.y = clampf(desired.y, min_y, max_y)
	return desired
