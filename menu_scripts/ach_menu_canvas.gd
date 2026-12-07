extends CanvasLayer

func _ready() -> void:
	visibility_changed.connect(_check_menu_achievements)
	_check_menu_achievements()


func _check_menu_achievements() -> void:
	if visible:
		AchievementManager.check_achievements_menu_unlocks()

func _process(_delta: float) -> void:
	if DebugMenu.is_gameplay_action_pressed('Escape'):
		_on_exit_button_pressed()


func _on_exit_button_mouse_entered() -> void:
	$exit_button/exit_button_sprite.show()

func _on_exit_button_mouse_exited() -> void:
	$exit_button/exit_button_sprite.hide()


func _on_exit_button_pressed() -> void:
	self.hide()
	get_parent().get_node("start_menu").show()
