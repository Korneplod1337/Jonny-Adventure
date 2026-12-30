extends Base_equip

const SOURCE := &"still:War_Banner"
const DELAY := 2.0


static func activate(player: Node, copies: int) -> void:
	var effect := EffectDefinition.new()
	effect.id = SOURCE
	effect.stack_policy = EffectDefinition.StackPolicy.REPLACE
	effect.player_stats = [
		StatModifier.flat(&"magic_bonus", 12 * copies),
		StatModifier.flat(&"luck_bonus", 10 * copies)
	]
	player.effects.add(effect)


func effect_off() -> void:
	var player := get_player()
	player._combat_equip.banner.remove_copy(player, get_script(), has_promoted_copy())
