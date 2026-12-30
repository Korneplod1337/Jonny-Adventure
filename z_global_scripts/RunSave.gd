extends Node

var SAVE_PATH := Coop.profile("user://run_save.cfg")
const VERSION := 1
const PLAYER_FIELDS := [
	"base_max_hp", "base_move_speed", "base_luck", "base_magic", "base_damage",
	"base_spread", "base_range", "base_fire_rate", "hit_points_level", "move_speed_level",
	"luck_level", "magic_level", "damage_level", "spread_level", "range_level", "fire_rate_level",
	"hp_bonus", "speed_bonus", "luck_bonus", "magic_bonus", "damage_bonus", "accuracy_bonus",
	"range_bonus", "fire_rate_bonus", "crit_chance_bonus", "immune_time_bonus",
	"sacrosanct_power", "accelerator_power", "crown_damage_per_item",
	"pass_through_enemies", "ez_retaliation_count", "force_shield_max", "force_shield_charges",
	"minimap", "revival_count", "_revival_charges", "max_hp_mult", "necronomicon_stacks",
	"ball_lightning_proc_bonus", "saw_mask_active", "extra_fire_rate", "EquipFireRateBoost",
	"EquipMoveSpeedFlat", "EquipMoveSpeedMult", "dodge_chance", "hp_list", "size_bonus_percent",
	"total_distance_travelled", "total_time_alive", "total_kills",
	"steel_health_converted", "_empowered_shot_count",
]
const PERSONAL_FLAGS := [
	"AlchemistsGlasses", "Surestrike", "SpreadShot", "SatelliteOrbit",
	"satellite_bonus_slots", "WildBoots", "LuckyHead", "LuckyGoldShield", "SawMask",
]
const WORLD_FIELDS := [
	"coins", "cost_multiplier", "cost_plus", "animated_world_speed", "time_flow_mult",
	"extra_enemy_coin_chance",
	"extra_chest_loot_chance", "mimic_chest_chance", "KeresMaria", "enemy_ms_multiplier",
	"enemy_hp_multiplier", "enemy_dmg_multiplier", "enemy_cooldown_multiplier",
	"iron_maiden_chance", "boss_hp_multiplier", "boss_size_multiplier",
]
const LOYALTY_STATS := ["shop_loyalty", "armory_loyalty", "bank_loyalty"]
const ABILITY_FIELDS := {
	"AbsoluteZero": ["_remaining", "_lifetime"],
	"StealLife": ["_next_shot_buffed"],
}
const ARMOR_EFFECTS := {
	"White_Boots": ["boots/white_boots_effect.gd", ["_time_since_shot", "_boosted"]],
	"Poison_boots": ["boots/poison_boots_trail.gd", ["_distance_since_last"]],
	"Accelerator_Cloak": ["Chest/accelerator_cloak_effect.gd", ["_linger_left", "_held_boost"]],
	"Dragon_Shield": ["Chest/dragon_shield_effect.gd", ["_timer"]],
}
const HIT_MODIFIERS := {
	"AoeHitModifier": ["radius"],
	"AssassinationHitModifier": ["stacks"],
	"CleavingAoeHitModifier": [],
	"DamageMultiplierHitModifier": ["multiplier"],
	"ExecuteLowHpHitModifier": ["hp_threshold"],
	"ExplosiveHitModifier": ["radius"],
	"FirstStrikeHitModifier": ["bonus"],
	"PenetrationHitModifier": ["bonus"],
	"SpeedBoostOnHitModifier": [],
}
const STAT_MODIFIER_FIELDS := ["stat", "operation", "amount"]

var pending: Dictionary = {}


func read_checkpoint() -> Dictionary:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK or config.get_value("run", "version", 0) != VERSION:
		return {}
	var data: Variant = config.get_value("run", "checkpoint", {})
	if not data is Dictionary or not data.get("character") is String \
			or not data.get("skin") is String or not data.get("floor") is int \
			or not data.get("seed") is int or not data.get("run_id") is String \
			or not data.get("floor_options") is Dictionary or not data.get("player") is Dictionary \
			or not data.get("world") is Dictionary or data.run_id.is_empty() \
			or data.floor < 0 or not data.floor_options.get("layout_seed") is int \
			or not data.floor_options.get("level") is String or not data.floor_options.get("boss") is String \
			or data.get("difficulty") not in ["easy", "med", "hard"]:
		return {}
	return data


func take_pending() -> Dictionary:
	var data := pending
	pending = {}
	return data


func clear_checkpoint() -> Error:
	if DungeonManager.party_run and not Coop.hosting:
		return OK # This file belongs to the solo run.
	pending.clear()
	if not FileAccess.file_exists(SAVE_PATH):
		return OK
	var error := DirAccess.remove_absolute(SAVE_PATH)
	if error != OK:
		push_error("Could not clear run checkpoint: %s" % error_string(error))
	return error


func write_checkpoint(dungeon: Node) -> Error:
	if DungeonManager.party_run and not Coop.hosting:
		return ERR_UNAVAILABLE
	var loyalty := {}
	for stat in LOYALTY_STATS:
		loyalty[stat] = StatsManager.get_stat_display(stat).get("value", 0.0)
	var data := {
		"run_id": dungeon.run_id,
		"seed": dungeon.world_seed,
		"floor": dungeon.current_floor,
		"extra_floor": dungeon.extra_floor.capture(),
		"secret_rewards": dungeon.capture_secret_rewards(),
		"bobr_floor_losses": dungeon.bobr_floor_losses,
		"floor_options": dungeon.floor_options,
		"distance_at_hatches": dungeon.distance_at_hatches,
		"character": DungeonManager.selected_character,
		"skin": DungeonManager.selected_skin_id,
		"difficulty": DungeonManager.difficulty,
		"player": _capture_player(dungeon.player),
		"world": _capture_fields(GameState, WORLD_FIELDS),
		"active_dialog_events": GameState.active_dialog_events,
		"visited_traders": GameState.visited_traders,
		"item_state": dungeon.player.inventory.capture_run_state(),
		"inventory": dungeon.player.inventory.capture_inventory(),
		"run_stats": StatsManager.capture_run_stats(),
		"loyalty": loyalty,
		"damage_modifiers": _capture_damage_modifiers(dungeon.player),
	}
	if Coop.playing and Coop.hosting and DungeonManager.members.size() == 2:
		var guest = DungeonManager.members[1]
		data.guest = {
			"character": guest.player_name, "skin": Coop.roster[1][1],
			"player": _capture_player(guest), "world": {}, "floor": dungeon.current_floor,
			"wallet": guest.wallet, "life": guest.life_state,
			"item_state": guest.inventory.capture_run_state(),
			"inventory": guest.inventory.capture_inventory(),
			"damage_modifiers": _capture_damage_modifiers(guest)
		}
		data.host_life = dungeon.player.life_state
	var config := ConfigFile.new()
	config.set_value("run", "version", VERSION)
	config.set_value("run", "checkpoint", data)
	var error := save_config_atomically(config, SAVE_PATH)
	if error != OK:
		push_error("Could not write run checkpoint: %s" % error_string(error))
	return error


func update_bobr_losses(run_id: String, floor: int, losses: int) -> void:
	_update_floor_fields(run_id, floor, {"bobr_floor_losses": losses})


func update_trader_visits(run_id: String, floor: int) -> void:
	_update_floor_fields(run_id, floor, {
		"visited_traders": GameState.visited_traders,
		"active_dialog_events": GameState.active_dialog_events,
	})


func _update_floor_fields(run_id: String, floor: int, fields: Dictionary) -> void:
	if DungeonManager.party_run and not Coop.hosting:
		return
	var data := read_checkpoint()
	if data.get("run_id", "") != run_id or data.get("floor", -1) != floor:
		return
	data.merge(fields, true)
	var config := ConfigFile.new()
	config.set_value("run", "version", VERSION)
	config.set_value("run", "checkpoint", data)
	var error := save_config_atomically(config, SAVE_PATH)
	if error != OK:
		push_error("Could not update floor checkpoint: %s" % error_string(error))


func save_config_atomically(config: ConfigFile, path: String) -> Error:
	var temporary := path + ".tmp"
	var error := config.save(temporary)
	if error == OK:
		error = DirAccess.rename_absolute(temporary, path)
	if error != OK and FileAccess.file_exists(temporary):
		DirAccess.remove_absolute(temporary)
	return error


func restore_world(data: Dictionary) -> void:
	_restore_fields(GameState, WORLD_FIELDS, data.world)
	GameState.visited_traders.assign(data.get("visited_traders", []))
	GameState.active_dialog_events.clear()
	for event_id in data.get("active_dialog_events", []):
		if not GameState.is_dialog_event_completed(event_id):
			GameState.active_dialog_events.append(event_id)
	ItemManager.runtime_weight_add.assign(data.get("item_state", {}).get("weight_add", {}))
	StatsManager.restore_run_stats(data.get("run_stats", {}))
	# Loyalty and bank funds belong to the profile; a floor rollback cannot undo them.

func restore_player(player: Node, hud: Node, data: Dictionary) -> void:
	var state: Dictionary = data.player
	# Version 1 stored personal flags alongside the floor modifiers.
	_restore_fields(player, PERSONAL_FLAGS, state.get("personal_flags", data.world))
	for pickup in player.inventory.inventory_pickups:
		var changes: Dictionary = pickup.changes
		if changes.world.has("satellite_bonus_slots"):
			changes.player.satellite_bonus_slots = changes.world.satellite_bonus_slots
			changes.world.erase("satellite_bonus_slots")
	for entry in data.get("damage_modifiers", []):
		var modifier := _restore_modifier(entry.modifier)
		if modifier != null:
			player.modifiers.add_modifier(modifier, entry.id)
	_restore_fields(player, PLAYER_FIELDS, state)
	player.promotion_used = state.get("promotion_used", false)
	player.promoted_equipment = state.get("promoted_equipment", {}).duplicate()
	_restore_fields(player._boot_effects, ["_gravity_elapsed", "_decay_elapsed"], state.get("boot_timers", {}))
	_restore_fields(player._combat_equip, ["_mind_flay_elapsed", "_still_elapsed", "_steel_elapsed"],
		state.get("equip_timers", {}))
	player.restore_character_checkpoint(state.get("character_state", {}))
	player.get_node("Camera2D").zoom = state.get("camera_zoom", Vector2.ONE)
	player.effects.restore_checkpoint_effects(state.get("effects", []))
	player.effects.remove_source(&"still:Stillness_Rune")
	player.effects.remove_source(&"still:War_Banner")
	player.effects.remove_source(&"equip:Steel_Heart")

	var armor_effects: Dictionary = state.get("armor_effects", {})
	for effect_name in ARMOR_EFFECTS:
		if armor_effects.has(effect_name):
			var spec: Array = ARMOR_EFFECTS[effect_name]
			var script := load("res://game/objects/Equipment/" + spec[0]) as Script
			var effect: Node = script.new()
			effect.name = effect_name
			player.add_child(effect)
			_restore_fields(effect, spec[1], armor_effects[effect_name])
	# White Boots initializes its movement multiplier when entering the tree.
	player.EquipMoveSpeedMult = state.get("EquipMoveSpeedMult", player.EquipMoveSpeedMult)
	player._refresh_effect_stats()
	player._update_enemy_collision()
	player._update_heartbeat_sfx()

	var equipment: Dictionary = state.get("equipment", {}).duplicate()
	_restore_reclassified_equipment(player, equipment)
	if not state.has("promotion_used") and equipment.get("chest") == "Accelerator_Cloak":
		player.speed_bonus += 1
	for slot in ["head", "chest", "boots"]:
		var id := EquipManager.normalize_equip_id(equipment.get(slot, ""))
		player.set(slot + "_id", id)
		var scene := EquipManager.get_equipment_scene(id)
		if scene != null and hud:
			var pickup := scene.instantiate()
			var hud_slot: Node = {"head": hud.HeadSlot, "chest": hud.ChestSlot, "boots": hud.BootsSlot}[slot]
			hud_slot.set_icon(pickup.equip_icon)
			hud_slot.set_tooltip(pickup.equip_tooltip)
			pickup.free()
	player.update_equipment_visuals()
	player._refresh_effect_stats()
	if player.promotion_used and hud:
		hud.show_promotion_slots(player.promoted_equipment)

	var weapon_scene := EquipManager.get_equipment_scene(equipment.get("weapon", ""))
	if weapon_scene != null:
		var weapon := weapon_scene.instantiate()
		weapon.enchantment = EquipManager.restore_enchantment(state.get("enchantment", {}))
		weapon.apply_equip(player)
		weapon.free()
	var ability_scene := EquipManager.get_equipment_scene(equipment.get("ability", ""))
	if ability_scene != null:
		var ability := ability_scene.instantiate()
		ability.apply_equip(player)
		player.current_ability.apply_cooldown_state(state.get("ability_cooldown", {}))
		_restore_fields(player.current_ability, ABILITY_FIELDS.get(player.ability_id, []), state.get("ability_state", {}))
		if player.current_ability is SurgeAbility:
			player.current_ability.restore_legacy_boost(state.get("ability_state", {}))
		if hud:
			hud.AbilitySlot.set_cooldown_progress(player.current_ability.get_cooldown_ratio())
		ability.free()
	player.inventory.restore_inventory(data.get("inventory", []))
	player.inventory.restore_inventory_history(player, data.get("floor", 0))
	if not state.has("size_bonus_percent"):
		_restore_legacy_size(player)
	_restore_chest_sources(player, state)
	GameState.notify_prices_changed()


func _restore_legacy_size(player: Node) -> void:
	var bonus := 0
	for pickup in player.inventory.inventory_pickups:
		var changes: Dictionary = pickup.changes
		# Old saves recorded the inverse scale multiplier, including Blueprint copies.
		var ratio: Vector2 = changes.get("scale_ratio", Vector2.ONE)
		if is_equal_approx(ratio.x, 1.0 / 1.15):
			changes.player["size_bonus_percent"] = 12
		elif is_equal_approx(ratio.x, 1.0 / 0.85):
			changes.player["size_bonus_percent"] = -15
		changes.erase("scale_ratio")
		bonus += int(changes.player.get("size_bonus_percent", 0))
	player.size_bonus_percent = bonus


func _restore_reclassified_equipment(player: Node, equipment: Dictionary) -> void:
	if EquipManager.normalize_equip_id(equipment.get("chest", "")) == "Range_Increase":
		_move_legacy_equipment(player, equipment, "Range_Increase", "chest", "head")
	var id := EquipManager.normalize_equip_id(equipment.get("boots", ""))
	match id:
		"Range_Increase":
			_move_legacy_equipment(player, equipment, id, "boots", "head")
		"Slow_Enemy_Projectiles", "Echo_Crystals", "Sacrifice_Slot", "Pure_Goodness":
			_move_legacy_equipment(player, equipment, id, "boots", "chest")


func _move_legacy_equipment(player: Node, equipment: Dictionary, id: String, previous_slot: String, slot: String) -> void:
	equipment.erase(previous_slot)
	var existing := EquipManager.normalize_equip_id(equipment.get(slot, ""))
	if existing.is_empty():
		equipment[slot] = id
	elif existing != id:
		var pickup: Base_equip = EquipManager.get_equipment_scene(id).instantiate()
		pickup.equipped_by = player
		pickup.effect_off()
		pickup.position = player.position + Vector2(70.0, 0.0)
		player.get_parent().call_deferred("add_child", pickup)


func _restore_chest_sources(player: Node, state: Dictionary) -> void:
	if state.has("item_damage_cap"):
		player.incoming_damage_cap = state.item_damage_cap
	else:
		# Older saves mixed the armor limit with the item limit in one field.
		player.incoming_damage_cap = int(state.get("incoming_damage_cap", -1))
		if player.chest_id == "armory_plate" or player.incoming_damage_cap < 0:
			player.incoming_damage_cap = -1
			for pickup in player.inventory.inventory_pickups:
				var cap_change: Array = pickup.changes.flags.get("incoming_damage_cap", [])
				if not cap_change.is_empty():
					cap_change[0] = player.incoming_damage_cap
					player.incoming_damage_cap = int(cap_change[1])
				elif pickup.id == "magicseal":
					if player.incoming_damage_cap != 1:
						pickup.changes.flags["incoming_damage_cap"] = [player.incoming_damage_cap, 1]
					player.incoming_damage_cap = 1
	if player.chest_id != "Lion_Shield":
		return
	for charge in player._revival_charges:
		if charge.get("source", "") == "Lion_Shield":
			return
	# Legacy inventory recovery has already tagged charges belonging to items.
	for charge in player._revival_charges:
		if not charge.has("item_pickup_serial") and not charge.has("source") \
				and not charge.pass_through and charge.immune_time == 2.0 and charge.hp_bonus_cost == 0:
			charge["source"] = "Lion_Shield"
			return
	player._break_lion_shield(false)


func _capture_player(player: Node) -> Dictionary:
	var state := _capture_fields(player, PLAYER_FIELDS)
	state["personal_flags"] = _capture_fields(player, PERSONAL_FLAGS)
	state["promotion_used"] = player.promotion_used
	state["promoted_equipment"] = player.promoted_equipment.duplicate()
	state["boot_timers"] = _capture_fields(player._boot_effects, ["_gravity_elapsed", "_decay_elapsed"])
	state["equip_timers"] = _capture_fields(player._combat_equip,
		["_mind_flay_elapsed", "_still_elapsed", "_steel_elapsed"])
	state["item_damage_cap"] = player.incoming_damage_cap
	state["character_state"] = player.capture_character_checkpoint()
	state["camera_zoom"] = player.get_node("Camera2D").zoom
	state["effects"] = player.effects.capture_checkpoint_effects()
	state["equipment"] = {
		"head": player.head_id, "chest": player.chest_id, "boots": player.boots_id,
		"weapon": player.shot_id, "ability": player.ability_id,
	}
	if player.shot_enchantment != null:
		state["enchantment"] = {
			"name": player.shot_enchantment.enchant_name, "level": player.shot_enchantment.level,
		}
	if player.current_ability != null:
		state["ability_cooldown"] = player.current_ability.get_cooldown_state()
		state["ability_state"] = _capture_fields(player.current_ability, ABILITY_FIELDS.get(player.ability_id, []))
	var armor_effects := {}
	for effect_name in ARMOR_EFFECTS:
		var effect := player.get_node_or_null(NodePath(effect_name))
		if effect != null:
			armor_effects[effect_name] = _capture_fields(effect, ARMOR_EFFECTS[effect_name][1])
	state["armor_effects"] = armor_effects
	return state


func capture_effect(definition: EffectDefinition) -> Dictionary:
	var fields := ["id", "duration", "stack_policy", "inherit_to_children", "ranged_only_launch"]
	var data := _capture_fields(definition, fields)
	for stage in ["player_stats", "launch_stats", "projectile_stats"]:
		var modifiers: Array[Dictionary] = []
		for modifier in definition.get(stage):
			if modifier != null:
				modifiers.append(_capture_fields(modifier, STAT_MODIFIER_FIELDS))
		data[stage] = modifiers
	data["hit_modifier"] = _capture_modifier(definition.hit_modifier)
	return data


func restore_effect(data: Dictionary) -> EffectDefinition:
	var definition := EffectDefinition.new()
	_restore_fields(definition, ["id", "duration", "stack_policy", "inherit_to_children", "ranged_only_launch"], data)
	for stage in ["player_stats", "launch_stats", "projectile_stats"]:
		var modifiers: Array[StatModifier] = []
		for fields in data.get(stage, []):
			var modifier := StatModifier.new()
			_restore_fields(modifier, STAT_MODIFIER_FIELDS, fields)
			modifiers.append(modifier)
		definition.set(stage, modifiers)
	definition.hit_modifier = _restore_modifier(data.get("hit_modifier", {}))
	return definition


func _capture_damage_modifiers(player: Node) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for modifier in player.modifiers._modifiers:
		var id: Variant = player.modifiers._modifier_ids.find_key(modifier)
		result.append({"id": id if id != null else "", "modifier": _capture_modifier(modifier)})
	return result


func _capture_modifier(modifier: HitModifier) -> Dictionary:
	if modifier == null:
		return {}
	var kind: String = modifier.get_script().get_global_name()
	if not HIT_MODIFIERS.has(kind):
		push_warning("Run checkpoint: unsupported hit modifier %s" % kind)
		return {}
	return {"kind": kind, "fields": _capture_fields(modifier, HIT_MODIFIERS[kind])}


func _restore_modifier(data: Dictionary) -> HitModifier:
	var kind: String = data.get("kind", "")
	if not HIT_MODIFIERS.has(kind):
		return null
	var script := load("res://game/combat/hit_modifiers/%s.gd" % kind) as Script
	var modifier: HitModifier = script.new()
	_restore_fields(modifier, HIT_MODIFIERS[kind], data.get("fields", {}))
	return modifier


func _capture_fields(source: Object, fields: Array) -> Dictionary:
	var data := {}
	for field in fields:
		data[field] = source.get(field)
	return data


func _restore_fields(target: Object, fields: Array, data: Dictionary) -> void:
	for field in fields:
		if data.has(field):
			target.set(field, data[field])
