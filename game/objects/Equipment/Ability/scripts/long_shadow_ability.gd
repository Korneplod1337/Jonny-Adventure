extends BaseAbility

const SOURCE := &"ability:long_shadow"


func _init() -> void:
	ability_id = "LongShadow"
	cooldown_time = 4.0
	fortified_cooldown_time = 3.5


func activate() -> bool:
	var fortified := is_fortified()
	var effect := EffectDefinition.new()
	effect.id = SOURCE
	effect.duration = 3.0
	effect.stack_policy = EffectDefinition.StackPolicy.REPLACE
	effect.player_stats = [
		StatModifier.flat(&"range_bonus", 12 if fortified else 8),
		StatModifier.flat(&"speed_bonus", -6 if fortified else -8)
	]
	player.effects.add(effect)
	return true


func unequip() -> void:
	if _is_equipped():
		player.effects.remove_source(SOURCE)
	super.unequip()
