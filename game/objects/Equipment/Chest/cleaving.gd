extends Base_equip

const MODIFIER_ID := "Cleaving"


func effect_on() -> void:
	get_player().modifiers.add_modifier(CleavingAoeHitModifier.new(), MODIFIER_ID)


func effect_off() -> void:
	get_player().modifiers.remove_modifier_by_id(MODIFIER_ID)


func promote_effect(_player: Node) -> void:
	_player.modifiers.promote_modifier(MODIFIER_ID)
