extends CanvasLayer

func show_message(message: String, duration := 2.0) -> void:
	$MessageTimer.stop()
	$Message.text = message
	$Message.show()
	if duration > 0.0:
		$MessageTimer.start(duration)


func hide_message() -> void:
	$MessageTimer.stop()
	$Message.hide()


func update_score(score: int) -> void:
	$ScoreLabel.text = str(score)


func _on_message_timer_timeout():
	$Message.hide()
	
