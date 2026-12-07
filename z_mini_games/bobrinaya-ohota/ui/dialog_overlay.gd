extends Control

signal finished(won: bool)
signal losses_changed(losses: int)

const Hunt := preload("../hunt.gd")

@onready var _hunt: Hunt = $Hunt
@onready var _return: Button = $Return


func _ready() -> void:
	_hunt.finished.connect(func(won: bool): finished.emit(won))
	_hunt.losses_changed.connect(func(losses: int): losses_changed.emit(losses))
	_hunt.stage_changed.connect(_on_stage_changed)


func start(mode: int, losses: int) -> void:
	_hunt.start(mode as Hunt.Mode, losses)


func cancel() -> void:
	_hunt.cancel()


func _physics_process(_delta: float) -> void:
	_hunt.input_enabled = not DebugMenu.blocks_gameplay_input()


func _input(event: InputEvent) -> void:
	if DebugMenu.blocks_gameplay_input() or DebugMenu.owns_mouse_event(event):
		return
	if _hunt.handle_input(event):
		get_viewport().set_input_as_handled()


func _on_stage_changed(stage: Hunt.Stage) -> void:
	_return.visible = stage == Hunt.Stage.RUNNING or stage == Hunt.Stage.LOST
