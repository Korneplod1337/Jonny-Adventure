extends Base_equip


func effect_on() -> void:
	get_player().AlchemistsGlasses = true

func effect_off() -> void:
	get_player().AlchemistsGlasses = has_promoted_copy()
