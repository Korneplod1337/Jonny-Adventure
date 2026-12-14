## Surge — +200 к плоской скорости на 3 с. Перезарядка: 4 с.
class_name SurgeAbility
extends BaseAbility

const BOOST := 200.0
const DURATION := 3.0
const EFFECT_SOURCE := &"ability:surge"


func _init() -> void:
	ability_id = "Surge"
	cooldown_type = CooldownType.TIME
	cooldown_time = 4.0


func activate() -> bool:
	_apply_boost(DURATION, 300.0 if is_fortified() else BOOST)
	return true


func _apply_boost(duration: float, boost := BOOST) -> void:
	var effect := EffectDefinition.new()
	effect.id = EFFECT_SOURCE
	effect.duration = duration
	effect.stack_policy = EffectDefinition.StackPolicy.REPLACE
	effect.player_stats = [StatModifier.flat(&"equip_move_speed_flat", boost)]
	player.effects.add(effect)


func restore_legacy_boost(state: Dictionary) -> void:
	if not state.get("_boost_applied", false):
		return
	player.EquipMoveSpeedFlat -= BOOST
	var remaining := float(state.get("_surge_left", 0.0))
	if remaining > 0.0:
		_apply_boost(remaining)
	else:
		player._refresh_effect_stats()


func unequip() -> void:
	if _is_equipped():
		player.effects.remove_source(EFFECT_SOURCE)
	super.unequip()


func _exit_tree() -> void:
	if _is_equipped() and player.is_inside_tree():
		player.effects.remove_source(EFFECT_SOURCE)
	super._exit_tree()
