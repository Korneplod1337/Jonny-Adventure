class_name ExecuteLowHpHitModifier
extends HitModifier

## Порог HP для инстакилла (Efir Blade +0.12 за стак). Без капа 1.0 —
## иначе full HP (ratio == 1) никогда не проходит проверку «< threshold».
var hp_threshold: float = 0.0


func is_per_target() -> bool:
	return true


func apply(info: DamageInfo) -> void:
	info.execute_threshold += hp_threshold


static func try_execute(enemy: BaseEnemy, threshold: float) -> void:
	if enemy is Boss or enemy.base_hp <= 0 or enemy.current_hp <= 0:
		return
	if float(enemy.current_hp) / enemy.base_hp >= threshold:
		return
	enemy.current_hp = 0
	var burst := ExecutionBurst.new()
	burst.top_level = true
	burst.position = enemy.global_position
	burst.z_as_relative = false
	burst.z_index = 12
	enemy.get_parent().add_child(burst)


class ExecutionBurst extends Node2D:
	const DURATION := 0.28
	const DISTANCE := 40.0
	const SIZE := 6.0
	var elapsed := 0.0

	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= DURATION:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var remaining := 1.0 - elapsed / DURATION
		var distance := DISTANCE * (1.0 - remaining * remaining)
		var size := Vector2.ONE * SIZE * remaining
		for diagonal in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var center: Vector2 = diagonal.normalized() * distance
			draw_rect(Rect2(center - size * 0.5, size), Color("#ff2538"))
