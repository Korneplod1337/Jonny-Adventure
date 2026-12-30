extends Base_equip

const SOURCE := &"still:Stillness_Rune"
const DELAY := 1.0


static func activate(player: Node, copies: int) -> void:
	var effect := EffectDefinition.new()
	effect.id = SOURCE
	effect.stack_policy = EffectDefinition.StackPolicy.REPLACE
	effect.player_stats = [
		StatModifier.scale_by(&"spread", 0.0),
		StatModifier.flat(&"damage_bonus", 4 * copies)
	]
	player.effects.add(effect)


func effect_off() -> void:
	var player := get_player()
	player._combat_equip.rune.remove_copy(player, get_script(), has_promoted_copy())
