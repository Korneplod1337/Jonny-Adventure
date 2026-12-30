extends Base_equip


static func enchanted(target: Node) -> bool:
	if not target is BaseEnemy:
		return false
	if target.hitstun > 0.0 and not target.knockback_velocity.is_zero_approx():
		return true
	for status in target.active_effects:
		if status in [&"freeze", &"poison", &"fire0", &"fire1", &"lightning"]:
			return true
	return false


static func splash_multiplier(shot: BaseShot, target: Node) -> float:
	# All enemies in an area share the same crit roll, but only enchanted
	# enemies receive the extra levels.
	if shot.scope_multiplier == 1.0:
		return 1.0
	var primary := shot.scope_multiplier if shot.scope_applied else 1.0
	return (shot.scope_multiplier if enchanted(target) else 1.0) / primary
