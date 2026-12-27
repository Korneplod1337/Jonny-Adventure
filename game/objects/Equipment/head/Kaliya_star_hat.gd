extends Base_equip

const MODIFIER_ID := "Kaliya_star_hat"


func effect_on() -> void:
	var modifier := ExplosiveHitModifier.new()
	modifier.radius = 30.0
	get_player().modifiers.add_modifier(modifier, MODIFIER_ID)

func effect_off() -> void:
	get_player().modifiers.remove_modifier_by_id(MODIFIER_ID)


func promote_effect(_player: Node) -> void:
	_player.modifiers.promote_modifier(MODIFIER_ID)
