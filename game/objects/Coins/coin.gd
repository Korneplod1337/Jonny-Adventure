extends Node2D

var toss_offset := Vector2.ZERO


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		GameState.add_coins(1)
		SoundManager.play_coins(1)
		queue_free()
		if is_in_group("secret_floor_reward"):
			get_tree().current_scene.save_secret_checkpoint()

func _ready() -> void:
	$AnimatedSprite2D.play()
	if toss_offset.is_zero_approx():
		return
	var origin := global_position
	var landing := origin + toss_offset
	var pickup := $Area2D as Area2D
	pickup.monitoring = false
	var toss := create_tween()
	toss.tween_method(func(t: float) -> void:
		global_position = origin.lerp(landing, t) + Vector2.UP * sin(PI * t) * 5.0
	, 0.0, 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	toss.tween_callback(pickup.set.bind("monitoring", true))
