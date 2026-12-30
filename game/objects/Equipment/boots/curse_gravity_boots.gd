extends Base_equip

const MIN_SPEED := 100.0


func effect_on() -> void:
	var effect := EffectDefinition.new()
	effect.id = _stat_source()
	effect.stack_policy = EffectDefinition.StackPolicy.REPLACE
	effect.launch_stats = [StatModifier.flat(&"ricochet", 2)]
	get_player().effects.add(effect)


func effect_off() -> void:
	remove_stats()


func promote_effect(player: Node) -> void:
	player.effects.promote_source(_stat_source())


class Drift:
	var direction := Vector2.DOWN

	func steer(player: CharacterBody2D) -> void:
		if not player.velocity.is_zero_approx():
			direction = player.velocity.normalized()
		if player.velocity.length_squared() < MIN_SPEED * MIN_SPEED:
			player.velocity = direction * MIN_SPEED

	func rebound(player: CharacterBody2D, delta: float) -> void:
		if player.get_real_velocity().length_squared() > 400.0 or player.get_slide_collision_count() == 0:
			return
		var normal := player.get_last_slide_collision().get_normal()
		direction = direction.bounce(normal).normalized()
		if direction.dot(normal) < 0.2:
			direction = normal
		player.velocity = direction * MIN_SPEED
		player.move_and_collide(player.velocity * delta)
