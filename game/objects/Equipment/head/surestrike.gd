extends Base_equip


func effect_on() -> void:
	get_player().Surestrike = true

func effect_off() -> void:
	get_player().Surestrike = has_promoted_copy()
