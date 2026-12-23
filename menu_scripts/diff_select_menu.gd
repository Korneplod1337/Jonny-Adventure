extends CanvasLayer

func _ready() -> void:
	$easy.focus_mode = Control.FOCUS_NONE
	$med.focus_mode = Control.FOCUS_NONE
	$hard.focus_mode = Control.FOCUS_NONE

func _process(_delta: float) -> void:
	if not DebugMenu.blocks_gameplay_input() and Input.is_action_just_pressed('Escape') and self.visible:
		_on_exit_pressed()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("space"):
		var viewport := get_viewport()
		if viewport:
			viewport.set_input_as_handled()
		_on_hard_pressed()


func _on_exit_pressed() -> void:
	self.hide()
	get_parent().get_node('Char_select_menu').show()


func _on_exit_mouse_entered() -> void:
	$exit/exit_select.show()
func _on_exit_mouse_exited() -> void:
	$exit/exit_select.hide()
	

func _on_easy_pressed() -> void:
	DungeonManager.difficulty = 'easy'
	get_tree().change_scene_to_file("res://game/dungeon.tscn")
func _on_med_pressed() -> void:
	DungeonManager.difficulty = 'med'
	get_tree().change_scene_to_file("res://game/dungeon.tscn")
func _on_hard_pressed() -> void:
	DungeonManager.difficulty = 'hard'
	get_tree().change_scene_to_file("res://game/dungeon.tscn")
