extends Base_equip


func effect_on() -> void:
	get_player().SpreadShot = true


func effect_off() -> void:
	get_player().SpreadShot = has_promoted_copy()


static func pellet_count(copies: int) -> int:
	return 6 * maxi(copies, 1)


static func damage_ratio(copies: int) -> float:
	return 0.15 if copies >= 2 else 0.25
