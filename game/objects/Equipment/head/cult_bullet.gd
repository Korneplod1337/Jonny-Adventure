extends BaseShot

const TURN_SPEED := 3.6
var gun_crit := false
var _bonus := 0
var _straight_time := 0.0
var _crit_time := 0.0


func _ready() -> void:
	super()
	pierces_walls_and_enemies = false
	collision_mask |= PiercingShots.WALL_LAYER


func _get_crit_chance() -> float:
	return super() + (0.1 + StatManager.get_stat(player, "luck") / 2.0 if gun_crit else 0.0)


func _physics_process(delta: float) -> void:
	if exploded:
		return
	if not is_instance_valid(player) or not player.is_alive() or player.equipment_copies("One_Bullet_Cult") == 0:
		queue_free()
		return
	_straight_time -= delta
	_crit_time -= delta
	if _crit_time <= 0.0:
		$Crit.hide()
	var aim := global_position.direction_to(get_global_mouse_position())
	if Coop.playing and player != DungeonManager.local_player:
		aim = player.aim_input()
	if _straight_time <= 0.0 and not aim.is_zero_approx():
		direction = Vector2.RIGHT.rotated(rotate_toward(direction.angle(), aim.angle(), TURN_SPEED * delta))
	var movement := direction * get_effective_speed() * delta
	# A fast orb must never escape through a thin wall between physics ticks.
	var ray := PhysicsRayQueryParameters2D.create(global_position, global_position + movement, PiercingShots.WALL_LAYER)
	var wall := get_world_2d().direct_space_state.intersect_ray(ray)
	if wall.is_empty():
		global_position += movement
	else:
		direction = direction.bounce(wall.normal)
		global_position = wall.position + wall.normal * (12.0 * scale.x)
		_straight_time = 0.1
	_sync_facing_after_redirect()


func _resolve_collision(body: Node) -> void:
	if body.has_method("hit_by_attack"):
		body.hit_by_attack(weapon_attack, direction)
	elif body.has_method("hit") and not body.get("is_dead"):
		var hp_before: float = body.current_hp if body is BaseEnemy else 0.0
		_deal_hit(body, _get_final_damage(body) + _bonus)
		if body is BaseEnemy and (body.current_hp < hp_before or body.is_in_group("training_target")):
			_bonus += 5 * player.equipment_copies("One_Bullet_Cult")
			queue_redraw()
		_crit_time = 0.32
	ricochet = 1
	_perform_projectile_ricochet(body)
	_straight_time = 0.1


func _draw() -> void:
	var glow := Color("ffaf44")
	for i in mini(_bonus / 5, 6):
		draw_circle(Vector2.RIGHT.rotated(TAU * i / 6.0) * 13.0, 1.7, glow)
