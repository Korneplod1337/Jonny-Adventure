extends Base_equip


func effect_on() -> void:
	get_player().WildBoots = true


func effect_off() -> void:
	get_player().WildBoots = has_promoted_copy()


static func roll_enchantments(player: Node) -> Array[EnchantmentResource]:
	var result: Array[EnchantmentResource] = []
	var magic := StatManager.get_stat(player, "magic")
	var chance := lerpf(0.2, 0.4, clampf(magic / 4.0, 0.0, 1.0))
	for copy in player.equipment_copies("Wild_Boots"):
		if randf() < chance:
			var enchantment := EquipManager.roll_guaranteed_enchantment()
			if enchantment != null:
				result.append(enchantment)
	return result
