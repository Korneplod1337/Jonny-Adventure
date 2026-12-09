extends EnemyWeakSkull

# Ice II only slows. With Torch, the sword deals 21.6 damage, or 23.2 with Beaver Leg.
const TUTORIAL_HP := 23


func _apply_level_buffs() -> void:
	base_hp = TUTORIAL_HP
	damage = 0
	move_speed = hard_move_speed
