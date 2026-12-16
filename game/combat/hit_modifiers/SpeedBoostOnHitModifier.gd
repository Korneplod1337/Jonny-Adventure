class_name SpeedBoostOnHitModifier
extends HitModifier

const EFFECT_SOURCE := &"equip_kaliya_boots"
const SPEED_FLAT := 20.0
const DURATION := 3.0


func is_per_target() -> bool:
	return true


func apply(info: DamageInfo) -> void:
	if info.target == null:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var player := tree.get_first_node_in_group("player")
	if player == null:
		return
	var speed_bonus := SPEED_FLAT * (0.5 + StatManager.get_stat(player, "magic") / 2.0)
	var effect := EffectDefinition.new()
	effect.id = EFFECT_SOURCE
	effect.duration = DURATION
	effect.stack_policy = EffectDefinition.StackPolicy.REPLACE
	effect.player_stats = [StatModifier.flat(&"kaliya_boots_speed", speed_bonus)]
	player.effects.add(effect)
