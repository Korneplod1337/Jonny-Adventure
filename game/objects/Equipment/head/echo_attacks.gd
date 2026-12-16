extends Base_equip

const ECHO_PROJECTILE := preload("res://game/combat/combat_effects/equipment_echo_projectile.gd")


static func on_hit(player: Node2D, target: Node2D, amount: float, attack: WeaponAttack, shot: Node) -> void:
	if player.floor_transition_active:
		return
	var copies: int = player.equipment_copies("Echo_Attacks")
	if copies == 0:
		return
	var parent := player.get_tree().current_scene
	if parent == null:
		return
	var origin := player.global_position + Vector2(0, -15)
	var direction := origin.direction_to(target.global_position)
	if direction.is_zero_approx():
		direction = shot.direction.normalized() if shot is BaseShot else Vector2.RIGHT
	if shot is SolarisShot:
		for copy in copies:
			var echo := ECHO_PROJECTILE.new()
			echo.position = ShotFactory.local_position(parent, origin)
			echo.direction = direction
			echo.damage = amount * 0.5
			echo.remaining = origin.distance_to(target.global_position) + 32.0
			echo.attack = attack
			echo.visual_size = 0.5
			parent.call_deferred("add_child", echo)
		return
	if shot is SwordShot:
		var reach: float = shot.global_position.distance_to(shot._get_weapon_hit_point()) * 0.5
		origin = target.global_position - direction * reach
	var launch: Dictionary = ShotFactory.echo_snapshot(shot, origin, direction, amount) \
		if shot is BaseShot else shot.get_hit_echo_launch(origin, direction, amount)
	if not shot is SwordShot:
		launch.speed = maxf(launch.speed, 300.0)
		launch.minimum_range = origin.distance_to(target.global_position) + 32.0
	for copy in copies:
		ShotFactory.spawn_echo.call_deferred(parent, player, attack, launch, true)
