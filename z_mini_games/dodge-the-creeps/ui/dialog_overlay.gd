extends Control

signal finished(won: bool)

const DodgeRun := preload("res://z_mini_games/dodge-the-creeps/main.gd")

@onready var _game: DodgeRun = $GameFrame/Viewport/DodgeTheCreeps


func start(mode: int) -> void:
	_game.finished.connect(func(won: bool): finished.emit(won), CONNECT_ONE_SHOT)
	_game.victory_started.connect(_fade_out, CONNECT_ONE_SHOT)
	_game.start_run(mode as DodgeRun.Mode)


func cancel() -> void:
	_game.cancel_run()


func _fade_out(duration: float) -> void:
	const FADE_TIME := 0.45
	var fade := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	fade.tween_interval(duration - FADE_TIME)
	fade.tween_property(self, "modulate:a", 0.0, FADE_TIME).set_trans(Tween.TRANS_SINE)
