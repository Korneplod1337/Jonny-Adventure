extends Item

## Общий first-strike бонус с Guillotine.
const MODIFIER_ID := "first_strike"


func apply_item_effect() -> void:
	var existing: HitModifier = player.modifiers.get_modifier_by_id(MODIFIER_ID)
	if existing is FirstStrikeHitModifier:
		(existing as FirstStrikeHitModifier).bonus += effect_power
		return
	var modifier := FirstStrikeHitModifier.new()
	modifier.bonus = effect_power
	player.modifiers.add_modifier(modifier, MODIFIER_ID)
