extends Control

signal finished(won: bool)
signal losses_changed(losses: int)

const Hunt := preload("../hunt.gd")
const ModeMenu := preload("../../mode_menu.gd")
var _menu: ModeMenu

@onready var _hunt: Hunt = $Hunt
@onready var _return: Button = $Return


func _ready() -> void:
	_hunt.finished.connect(_on_finished)
	_hunt.losses_changed.connect(func(losses: int): losses_changed.emit(losses))
	_hunt.stage_changed.connect(_on_stage_changed)
	if get_tree().current_scene == self:
		show_menu([0, 1, 2], 0)


func show_menu(unlocked: Array[int], losses: int) -> void:
	_hunt.losses = losses
	_return.text = "Menu (Esc)"
	_return.hide()
	_menu = ModeMenu.new()
	add_child(_menu)
	_menu.draw.connect(_draw_menu)
	_menu.selected.connect(func(mode: int): start(mode, _hunt.losses))
	_menu.back.connect(cancel)
	_menu.setup(ModeMenu.ThemeId.HUNT, unlocked, Hunt.FONT)


func _draw_menu() -> void:
	_menu.draw_texture(Hunt.FORESTS[0], Vector2.ZERO)
	_menu.draw_texture(Hunt.WALK[0], Vector2(264, 350))
	_menu.draw_texture(Hunt.ENEMY, Vector2(911, 452))
	var top := Vector2(0, 162)
	_menu.draw_string_outline(Hunt.FONT, top, "Bobrinaya Ohota", HORIZONTAL_ALIGNMENT_CENTER, 1280, 80, 14, Color("302619"))
	_menu.draw_string(Hunt.FONT, top, "Bobrinaya Ohota", HORIZONTAL_ALIGNMENT_CENTER, 1280, 80, Color("ffce66"))


func _on_finished(won: bool) -> void:
	if _menu and _hunt.losses < Hunt.MAX_LOSSES:
		_return.hide()
		_menu.open()
	elif get_tree().current_scene == self:
		get_tree().quit()
	else:
		finished.emit(won)


func start(mode: int, losses: int) -> void:
	_hunt.start(mode as Hunt.Mode, losses)


func cancel() -> void:
	if _menu and _menu.visible:
		if get_tree().current_scene == self:
			get_tree().quit()
		else:
			finished.emit(false)
		return
	_hunt.cancel()


func _physics_process(_delta: float) -> void:
	_hunt.input_enabled = not DebugMenu.blocks_gameplay_input()


func _input(event: InputEvent) -> void:
	if DebugMenu.blocks_gameplay_input() or DebugMenu.owns_mouse_event(event):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel()
		return
	if _hunt.handle_input(event):
		get_viewport().set_input_as_handled()


func _on_stage_changed(stage: Hunt.Stage) -> void:
	_return.visible = stage == Hunt.Stage.RUNNING or stage == Hunt.Stage.LOST
