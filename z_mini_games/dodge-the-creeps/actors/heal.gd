extends RigidBody2D

var type: String = "heal"
func _ready() -> void:
	$AnimatedSprite2D.play()
