extends Base_equip

const MODIFIER_ID := "Kaliya_boots"


func effect_on() -> void:
	var modifier := SpeedBoostOnHitModifier.new()
	get_player().modifiers.add_modifier(modifier, MODIFIER_ID)


func effect_off() -> void:
	get_player().modifiers.remove_modifier_by_id(MODIFIER_ID)
	var player := get_player()
	if player == null or has_promoted_copy():
		return
	player.effects.remove_source(SpeedBoostOnHitModifier.EFFECT_SOURCE)


func promote_effect(_player: Node) -> void:
	_player.modifiers.promote_modifier(MODIFIER_ID)
