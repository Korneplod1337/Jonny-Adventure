## Shield — 0,5 с защиты и 3 с перезарядки; с Fortify — 0,7 с и 2 с.
class_name ShieldAbility
extends BaseAbility

const EFFECT_SCENE := preload("res://game/objects/Equipment/Ability/effects/ShieldEffect.tscn")
const FORTIFIED_DURATION_BONUS := 0.2


func _init() -> void:
	ability_id = "Shield"
	cooldown_type = CooldownType.TIME
	cooldown_time = 3.0
	fortified_cooldown_time = 2.0


func activate() -> bool:
	if player.get_node_or_null("AbilityShieldEffect"):
		return false
	var fx := EFFECT_SCENE.instantiate()
	fx.name = "AbilityShieldEffect"
	if is_fortified():
		fx.duration_bonus = FORTIFIED_DURATION_BONUS
	player.add_child(fx)
	return true
