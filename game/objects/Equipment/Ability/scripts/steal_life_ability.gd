## Steal Life — следующий выстрел при попадании лечит 1 зелёное (или синее, если нет слотов). CD: этаж.
class_name StealLifeAbility
extends BaseAbility

class HealCharge:
	extends RefCounted
	var _spent := false
	var heal_amount := 1

	func heal_on_hit(owner: Node) -> void:
		if _spent or not is_instance_valid(owner):
			return
		_spent = true
		var free_slots: int = owner.max_hp - (owner.hp_list["red"] + owner.hp_list["green"])
		if free_slots > 0:
			owner.heal(0, heal_amount, 0, 0)
		else:
			owner.heal(0, 0, heal_amount, 0)


var _next_shot_buffed: bool = false


func _init() -> void:
	ability_id = "StealLife"
	cooldown_type = CooldownType.FLOOR


func activate() -> bool:
	_next_shot_buffed = true
	return true


## All projectiles in the next volley share this single heal.
func consume_for_next_shot() -> HealCharge:
	if not _next_shot_buffed:
		return null
	_next_shot_buffed = false
	var charge := HealCharge.new()
	charge.heal_amount = 2 if is_fortified() else 1
	return charge


func _exit_tree() -> void:
	_next_shot_buffed = false
	super._exit_tree()
