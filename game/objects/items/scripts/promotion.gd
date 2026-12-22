extends Item


func can_collect() -> bool:
	return super.can_collect() and not player.promotion_used


func apply_item_effect() -> void:
	# Transfer equipment after pickup recording so rerolls cannot undo the transfer.
	pass


func on_collected(hud: Node) -> void:
	player.promotion_used = true
	var slots := {"head": hud.HeadSlot, "chest": hud.ChestSlot, "boots": hud.BootsSlot}
	for slot in slots:
		var id: String = player.get(slot + "_id")
		if id.is_empty() or (slot == "head" and (player.saw_mask_active or GameState.SawMask)):
			continue
		player.promoted_equipment[slot] = id
		var scene := EquipManager.get_equipment_scene(id)
		if scene != null:
			var pickup: Base_equip = scene.instantiate()
			pickup.promote_effect(player)
			pickup.free()
		player.set(slot + "_id", "")
		slots[slot].set_icon(null)
		slots[slot].set_tooltip("")
	player.update_equipment_visuals()
	hud.show_promotion_slots(player.promoted_equipment)
