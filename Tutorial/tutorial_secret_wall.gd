extends StaticBody2D

signal broken

var _hits_left := 2


func hit(_damage: float, _clear := false) -> void:
	if _hits_left == 0:
		return
	_hits_left -= 1
	if _hits_left > 0:
		SoundManager.play_crack()
		return
	SoundManager.play_breaking()
	broken.emit()
	queue_free()
