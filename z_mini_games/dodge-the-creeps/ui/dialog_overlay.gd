extends Control

signal finished(won: bool)

const DodgeRun := preload("res://z_mini_games/dodge-the-creeps/main.gd")
const ModeMenu := preload("../../mode_menu.gd")
const FACE := preload("../assets/fonts/Xolonium-Regular.ttf")
const BUG := preload("../assets/sprites/playerGrey_walk1.png")
const FLY := preload("../assets/sprites/enemyFlyingAlt_1.png")

@onready var _game: DodgeRun = $GameFrame/Viewport/DodgeTheCreeps
var _menu: ModeMenu
var _fade: Tween


func _ready() -> void:
	_game.finished.connect(_on_finished)
	_game.victory_started.connect(_fade_out)
	if get_tree().current_scene == self:
		show_menu([0, 1, 2])


func show_menu(unlocked: Array[int]) -> void:
	_menu = ModeMenu.new()
	add_child(_menu)
	_menu.draw.connect(_draw_menu)
	_menu.selected.connect(start)
	_menu.back.connect(cancel)
	_menu.setup(ModeMenu.ThemeId.DODGE, unlocked, FACE)
	$Return.text = "Menu (Esc)"
	$Return.hide()
	$GameFrame.hide()


func _draw_menu() -> void:
	_menu.draw_rect(Rect2(400, 0, 480, 720), DodgeRun.PHASE_COLORS[DodgeRun.Phase.GREEN])
	var ink := Color("152839")
	_menu.draw_string(FACE, Vector2(400, 111), "DODGE", HORIZONTAL_ALIGNMENT_CENTER, 480, 62, ink)
	_menu.draw_string(FACE, Vector2(400, 164), "THE CREEPS", HORIZONTAL_ALIGNMENT_CENTER, 480, 36, ink)
	_menu.draw_texture_rect(BUG, Rect2(442, 522, 64, 80), false)
	_menu.draw_set_transform(Vector2(801, 536), PI)
	_menu.draw_texture_rect(FLY, Rect2(-31, -42, 62, 84), false)
	_menu.draw_set_transform(Vector2.ZERO)


func _on_finished(won: bool) -> void:
	if not _menu:
		finished.emit(won)
		return
	if _fade:
		_fade.kill()
	modulate.a = 1.0
	$GameFrame.hide()
	$Return.hide()
	_menu.open()


func start(mode: int) -> void:
	$GameFrame.show()
	$Return.show()
	_game.start_run(mode as DodgeRun.Mode)


func cancel() -> void:
	if _menu and _menu.visible:
		if get_tree().current_scene == self:
			get_tree().quit()
		else:
			finished.emit(false)
		return
	_game.cancel_run()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not DebugMenu.blocks_gameplay_input():
		get_viewport().set_input_as_handled()
		cancel()


func _fade_out(duration: float) -> void:
	const FADE_TIME := 0.45
	_fade = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_fade.tween_interval(duration - FADE_TIME)
	_fade.tween_property(self, "modulate:a", 0.0, FADE_TIME).set_trans(Tween.TRANS_SINE)
