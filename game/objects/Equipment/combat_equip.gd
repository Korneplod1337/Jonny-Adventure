extends Base_equip

const BONUSES: Array[StringName] = [
	&"hp_bonus", &"speed_bonus", &"luck_bonus", &"magic_bonus", &"damage_bonus",
	&"accuracy_bonus", &"range_bonus", &"fire_rate_bonus",
]


func effect_on() -> void:
	var player := get_player()
	if player == null:
		return
	var modifiers: Array[StatModifier] = []
	match equip_id:
		"Speed_Multiplier":
			modifiers.append(StatModifier.flat(&"speed_bonus", 6))
			GameState.animated_world_speed += 0.2
		"Range_Increase":
			modifiers.append(StatModifier.flat(&"range_bonus", 10))
		"Steel_Heart":
			modifiers.append(StatModifier.scale_by(&"damage", 2.0))
		"Pure_Goodness":
			modifiers.append(StatModifier.flat(&"hp", 1))
			for bonus in BONUSES:
				modifiers.append(StatModifier.flat(bonus, 2))
		"Sacrifice_Slot":
			modifiers.append(StatModifier.flat(&"equip_stat_level", 1))
	if modifiers.is_empty():
		return
	var effect := EffectDefinition.new()
	effect.id = _effect_source()
	effect.stack_policy = EffectDefinition.StackPolicy.REPLACE
	effect.player_stats = modifiers
	player.effects.add(effect)


func effect_off() -> void:
	var player := get_player()
	if player == null:
		return
	player.effects.remove_source(_effect_source())
	if equip_id == "Speed_Multiplier":
		GameState.animated_world_speed -= 0.2


func _effect_source() -> StringName:
	return StringName("equip:" + equip_id)
