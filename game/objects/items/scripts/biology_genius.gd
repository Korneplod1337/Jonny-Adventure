extends Item


func apply_item_effect() -> void:
	var shields: int = player.hp_list["black"]
	if shields <= 0 or player is Jo or player is Joaquin:
		return

	var red_before: int = player.hp_list["red"]
	if player.necronomicon_stacks > 0:
		var cap_shift := mini(player.necronomicon_stacks, 30)
		# Only add containers for shields that can fit under the new red HP cap.
		while shields > 0 and red_before + shields > ((player.max_hp + shields) >> cap_shift):
			shields -= 1
		if shields == 0:
			return

	# Convert existing shields only. Healing Crown must not multiply the exchange.
	add_stat_effect([StatModifier.flat(&"hp", shields)])
	player.max_hp = int(StatManager.get_stat(player, "hp"))
	player._add_live_hp("red", shields)
	# Keep shields that could not become red HP under a health restriction.
	player.hp_list["black"] -= player.hp_list["red"] - red_before
	player._update_heartbeat_sfx()
	player._emit_hp_visual_changed()
