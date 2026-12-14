extends SwordShot
class_name NunchucksShot

@onready var _anim_sprite: AnimatedSprite2D = $shot_Animated
@onready var _lifetime_timer: Timer = $Timer


func _configure_weapon() -> void:
	super()
	extra_reload = 0.9
	self_damage_multiplier = 1.4


func _ready() -> void:
	prepare_launch()
	rotation = direction.angle()
	if not _melee_boomerang_copy:
		_fire_direction = direction.normalized()
	_melee_size_scale = clampf(0.6 + get_effective_range() / 600.0, 0.8, 2.0) * get_attack_size_multiplier()
	scale = Vector2(_melee_size_scale, _melee_size_scale)

	if spread_shot_enabled and not _melee_boomerang_copy:
		_play_attack_sfx()
		call_deferred("_deferred_melee_star_and_spread")
		return

	if not _melee_boomerang_copy:
		_play_attack_sfx()
		if boomerang_power > 0:
			_melee_boomerang_legs = BoomerangPath.build_legs(boomerang_power)
		_melee_spin_duration = _lifetime_timer.wait_time
	elif _melee_spin_duration <= 0.0:
		_melee_spin_duration = _lifetime_timer.wait_time
	_lifetime_timer.wait_time = _melee_spin_duration

	_anim_sprite.speed_scale = GameState.animated_world_speed
	if satellite_enabled and GameState.SatelliteOrbit:
		_anim_sprite.play("default")
		_anim_sprite.pause()
		_anim_sprite.frame = 0
		call_deferred("_try_apply_star_fruit")
		call_deferred("_deferred_melee_satellite_register")
	else:
		_anim_sprite.play("default")
		_lifetime_timer.start()
		call_deferred("_try_apply_star_fruit")
		call_deferred("_try_register_satellite")
	if not body_exited.is_connected(_on_body_exited_ricochet):
		body_exited.connect(_on_body_exited_ricochet)


func _satellite_hard_lock() -> bool:
	# С самого начала намертво на креплении, лицом от игрока.
	return true


func _on_body_entered(body: Node) -> void:
	if exploded:
		return
	if body.is_in_group("player"):
		if echo_damage < 0.0 and body.has_method("take_damage"):
			body.take_damage(1)
		return
	if _ricochet_overlap_id != 0 and body.get_instance_id() == _ricochet_overlap_id:
		return
	if body.has_method("hit"):
		if not _is_ricochet_ignored(body):
			_deal_hit(body, _get_final_damage(body))
		_try_ricochet(body)
	else:
		_try_ricochet(body)


func _on_timer_timeout() -> void:
	_try_spawn_melee_boomerang_copy()
	_finish_shot()
