## Expedition — +1 ко всем 8 бонусам статов. CD: 8 зачищенных комнат (старт 0/8).
class_name ExpeditionAbility
extends BaseAbility


func _init() -> void:
	ability_id = "Expedition"
	cooldown_type = CooldownType.ROOMS
	cooldown_rooms = 8
	start_rooms_progress = 0


func activate() -> bool:
	var bonus := 2 if is_fortified() else 1
	player.hp_bonus += bonus
	player.speed_bonus += bonus
	player.luck_bonus += bonus
	player.magic_bonus += bonus
	player.damage_bonus += bonus
	player.accuracy_bonus += bonus
	player.range_bonus += bonus
	player.fire_rate_bonus += bonus

	player.max_hp = int(StatManager.get_stat(player, "hp"))
	player.move_speed = StatManager.get_stat(player, "move_speed")
	player.luck = StatManager.get_stat(player, "luck")
	player.magic = StatManager.get_stat(player, "magic")
	player.damage = StatManager.get_stat(player, "damage")
	player.spread = StatManager.get_stat(player, "spread")
	player.atk_range = StatManager.get_stat(player, "range")
	player.fire_rate = StatManager.get_stat(player, "fire_rate")
	player._emit_stats_changed()
	return true
