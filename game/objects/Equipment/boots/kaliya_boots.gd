extends Base_equip

const MODIFIER_ID := "Kaliya_boots"


func effect_on() -> void:
	var modifier := SpeedBoostOnHitModifier.new()
	DamageDealer.add_modifier(modifier, MODIFIER_ID)


func effect_off() -> void:
	DamageDealer.remove_modifier_by_id(MODIFIER_ID)
	var player := get_player()
	if player == null or has_promoted_copy():
		return
	player.effects.remove_source(SpeedBoostOnHitModifier.EFFECT_SOURCE)


func promote_effect(_player: Node) -> void:
	DamageDealer.promote_modifier(MODIFIER_ID)
