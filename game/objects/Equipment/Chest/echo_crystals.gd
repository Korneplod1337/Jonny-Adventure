extends Base_equip

static func copies(player: Node) -> int:
	return player.equipment_copies("Echo_Crystals")

static func delay(index: int) -> float:
	return 0.2 * (index + 1)


static func on_shot(player: Node2D, shot: BaseShot) -> void:
	var count := copies(player)
	if count == 0 or shot.weapon_attack == null or shot.exploded:
		return
	var attack := shot.weapon_attack
	var room_revision: int = player.combat_room_revision
	var parent := shot.get_parent()
	var amount := shot.effects.resolve(EffectContainer.Stage.PROJECTILE, &"damage", shot.damage * shot.self_damage_multiplier)
	var launch := ShotFactory.echo_snapshot(shot, shot.global_position, shot.direction, amount)
	var spawn_echo := func(echo_attack: WeaponAttack) -> void:
		if is_instance_valid(parent) and player.combat_room_revision == room_revision and not player.floor_transition_active:
			ShotFactory.spawn_echo(parent, player, echo_attack, launch, false)
	for index in count:
		player.get_tree().create_timer(delay(index), false).timeout.connect(func() -> void:
			if not is_instance_valid(player):
				return
			if attack.pending_repeats > 0:
				attack.crystal_echoes.append(spawn_echo)
			else:
				spawn_echo.call(attack)
		, CONNECT_DEFERRED)
