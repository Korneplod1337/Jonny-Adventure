extends Item


func apply_item_effect() -> void:
	var shields: int = player.hp_list["black"]
	if shields <= 0 or player is Jo or player is Joaquin:
		return

	# Convert existing shields only. Healing Crown must not multiply the exchange.
	add_stat_effect([StatModifier.flat(&"hp", shields)])
	player.max_hp = int(StatManager.get_stat(player, "hp"))
	var red_before: int = player.hp_list["red"]
	player._add_live_hp("red", shields)
	# Keep shields that could not become red HP under a health restriction.
	player.hp_list["black"] -= player.hp_list["red"] - red_before
	player._update_heartbeat_sfx()
	player._emit_hp_visual_changed()
