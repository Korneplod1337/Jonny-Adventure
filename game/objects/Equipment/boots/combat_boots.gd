extends Base_equip

const STAT_SOURCE := &"equip:range_runner"


func effect_on() -> void:
	if equip_id != BootCombatEffects.RANGE_RUNNER:
		return
	var player := get_player()
	if player == null:
		return
	var effect := EffectDefinition.new()
	effect.id = STAT_SOURCE
	effect.stack_policy = EffectDefinition.StackPolicy.REPLACE
	effect.player_stats = [
		StatModifier.flat(&"speed_bonus", 4),
		StatModifier.flat(&"range_bonus", 6),
	]
	player.effects.add(effect)


func effect_off() -> void:
	var player := get_player()
	if player != null and equip_id == BootCombatEffects.RANGE_RUNNER:
		player.effects.remove_source(STAT_SOURCE)
