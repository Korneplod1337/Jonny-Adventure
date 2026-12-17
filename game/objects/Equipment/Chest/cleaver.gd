extends Base_equip

const EXTRA_CLEAVES := 1


func effect_on() -> void:
	var effect := EffectDefinition.new()
	effect.id = _stat_source()
	effect.stack_policy = EffectDefinition.StackPolicy.REPLACE
	effect.launch_stats = [StatModifier.flat(&"hack", EXTRA_CLEAVES)]
	get_player().effects.add(effect)


func effect_off() -> void:
	remove_stats()


func promote_effect(player: Node) -> void:
	player.effects.promote_source(_stat_source())
