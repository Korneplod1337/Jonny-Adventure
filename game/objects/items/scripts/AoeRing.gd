extends Item

func apply_item_effect() -> void:
	var modifier := AoeHitModifier.new()
	modifier.radius = effect_power if effect_power > 0.0 else 120.0
	var effect := EffectDefinition.new()
	effect.id = &"aoe_ring"
	effect.stack_policy = EffectDefinition.StackPolicy.REPLACE
	effect.hit_modifier = modifier
	player.effects.add(effect)
