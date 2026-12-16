extends Base_equip

const SPEED_BONUS := 8
const ANIM_SPEED_BONUS := 0.2
const EFFECT_SOURCE := &"equip_speed_boots"


func effect_on() -> void:
	var player := get_player()
	var effect := EffectDefinition.new()
	effect.id = EFFECT_SOURCE
	effect.stack_policy = EffectDefinition.StackPolicy.REPLACE
	effect.player_stats = [StatModifier.flat(&"speed_bonus", SPEED_BONUS)]
	player.effects.add(effect)
	GameState.animated_world_speed += ANIM_SPEED_BONUS


func effect_off() -> void:
	var player := get_player()
	player.effects.remove_source(EFFECT_SOURCE)
	GameState.animated_world_speed -= ANIM_SPEED_BONUS


func promote_effect(player: Node) -> void:
	player.effects.promote_source(EFFECT_SOURCE)
