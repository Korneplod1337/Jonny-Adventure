extends RefCounted

## Fields written directly by item scripts. Levels, current hearts and money
## are deliberately excluded: those changes have already happened.
const PLAYER_ADDITIVE := [
	"base_damage", "base_move_speed", "base_max_hp", "hp_bonus", "speed_bonus",
	"luck_bonus", "magic_bonus", "damage_bonus", "accuracy_bonus", "range_bonus",
	"fire_rate_bonus", "crit_chance_bonus", "immune_time_bonus", "sacrosanct_power",
	"accelerator_power", "crown_damage_per_item", "ez_retaliation_count",
	"force_shield_max", "minimap", "necronomicon_stacks", "ball_lightning_proc_bonus",
]
const WORLD_ADDITIVE := [
	"extra_enemy_coin_chance", "satellite_bonus_slots", "extra_chest_loot_chance",
	"mimic_chest_chance", "iron_maiden_chance",
]
const WORLD_MULTIPLIERS := [
	"time_flow_mult", "animated_world_speed", "enemy_ms_multiplier",
	"enemy_hp_multiplier", "boss_hp_multiplier", "boss_size_multiplier",
]
const PLAYER_FLAGS := ["pass_through_enemies", "incoming_damage_cap"]


static func recover_legacy(player: Node, copies: Array[Dictionary], floor: int,
		first_serial: int) -> Array[Dictionary]:
	# Load lazily: Jonny also depends on the item scripts during startup.
	var scratch: CharacterBody2D = load("res://game/objects/items/scripts/legacy_item_effect_player.gd").new()
	scratch.player_name = player.player_name
	scratch.hp_list = player.hp_list.duplicate()
	scratch.max_hp = player.max_hp
	var camera := Camera2D.new()
	camera.name = "Camera2D"
	scratch.add_child(camera)

	var world := _read_fields(GameState, WORLD_ADDITIVE + WORLD_MULTIPLIERS)
	for field in WORLD_ADDITIVE:
		GameState.set(field, 0)
	for field in WORLD_MULTIPLIERS:
		GameState.set(field, 1.0)
	var modifiers := DamageDealer._modifiers
	var modifier_ids := DamageDealer._modifier_ids
	DamageDealer._modifiers = []
	DamageDealer._modifier_ids = {}
	var picked := ItemManager.run_picked_items
	ItemManager.run_picked_items = {}

	var recovered: Array[Dictionary] = []
	var previous: Item
	for copy in copies:
		var scene := ItemManager.get_item_scene(copy.id, copy.scene)
		var item := scene.instantiate() as Item
		var serial := first_serial + recovered.size()
		scratch.hp_list = player.hp_list.duplicate()
		scratch.max_hp = player.max_hp
		var before := capture(scratch)
		if item.item_id == "blueprint":
			if previous != null:
				_replay_passives(previous, scratch, floor)
		else:
			_replay_passives(item, scratch, floor)
		scratch.base_damage += scratch.crown_damage_per_item
		if picked.has(copy.id):
			ItemManager.run_picked_items[copy.id] = true
		recovered.append({
			"id": copy.id,
			"scene": scene.resource_path,
			"tier": item.get_loot_tier(),
			"serial": serial,
			"changes": record(scratch, before, serial),
		})
		if item.item_id == "blueprint":
			item.free()
		else:
			if previous != null:
				previous.free()
			previous = item
	if previous != null:
		previous.free()

	_restore_legacy_revivals(player, scratch._revival_charges, recovered, first_serial)
	scratch.free()
	ItemManager.run_picked_items = picked
	DamageDealer._modifiers = modifiers
	DamageDealer._modifier_ids = modifier_ids
	for field in world:
		GameState.set(field, world[field])
	return recovered


static func _replay_passives(item: Item, scratch: CharacterBody2D, floor: int) -> void:
	item.player = scratch
	match item.item_id:
		"luckycoin", "opulence":
			scratch.fire_rate_bonus += 1
		"starmap":
			scratch.minimap += 1
			scratch.range_bonus += 2
		"basilisk":
			GameState.enemy_hp_multiplier *= item.effect_power
			scratch.luck_bonus += floor / 2 + 1
		"petroglyph", "treasuremap", "lvlup", "lvlup_atk", "lvlup_def":
			pass
		_:
			if item.get_script().resource_path != "res://game/objects/items/scripts/Item.gd":
				item.apply_item_effect()
	if item.pickup_effect != null:
		scratch.effects.add(item.pickup_effect, StringName(item.item_id))


static func _restore_legacy_revivals(player: Node, charges: Array, entries: Array[Dictionary],
		first_serial: int) -> void:
	var unmatched := player._revival_charges.filter(
		func(charge: Dictionary) -> bool: return not charge.has("item_pickup_serial")
	) as Array
	for index in range(charges.size() - 1, -1, -1):
		var expected: Dictionary = charges[index]
		var serial: int = expected.item_pickup_serial
		var matched := unmatched.rfind({
			"pass_through": expected.pass_through,
			"immune_time": expected.immune_time,
			"hp_bonus_cost": expected.hp_bonus_cost,
		})
		if matched >= 0:
			unmatched.pop_at(matched)["item_pickup_serial"] = serial
		elif expected.hp_bonus_cost != 0:
			var deltas: Dictionary = entries[serial - first_serial].changes.player
			deltas["hp_bonus"] = int(deltas.get("hp_bonus", 0)) - int(expected.hp_bonus_cost)


static func capture(player: Node) -> Dictionary:
	var effects := {}
	for entry in player.effects.capture_checkpoint_effects():
		if not effects.has(entry.source):
			effects[entry.source] = []
		effects[entry.source].append(entry)
	var modifiers := {}
	for entry in RunSave._capture_damage_modifiers():
		if not str(entry.id).is_empty():
			modifiers[entry.id] = entry.modifier
	return {
		"player": _read_fields(player, PLAYER_ADDITIVE),
		"world": _read_fields(GameState, WORLD_ADDITIVE),
		"world_mult": _read_fields(GameState, WORLD_MULTIPLIERS),
		"flags": _read_fields(player, PLAYER_FLAGS),
		"hp_mult": player.max_hp_mult,
		"scale": player.scale,
		"zoom": player.get_node("Camera2D").zoom,
		"effects": effects,
		"modifiers": modifiers,
		"revivals": player._revival_charges.size(),
	}


static func record(player: Node, before: Dictionary, serial: int) -> Dictionary:
	var after := capture(player)
	var world_ratios := {}
	for field in WORLD_MULTIPLIERS:
		if before.world_mult[field] != after.world_mult[field]:
			world_ratios[field] = [before.world_mult[field], after.world_mult[field]]
	var flags := {}
	for field in PLAYER_FLAGS:
		if before.flags[field] != after.flags[field]:
			flags[field] = [before.flags[field], after.flags[field]]
	for index in range(before.revivals, after.revivals):
		player._revival_charges[index]["item_pickup_serial"] = serial
	return {
		"player": _deltas(before.player, after.player),
		"world": _deltas(before.world, after.world),
		"world_mult": world_ratios,
		"flags": flags,
		"hp_mult": [before.hp_mult, after.hp_mult],
		"scale_ratio": before.scale / after.scale,
		"zoom_ratio": before.zoom / after.zoom,
		"effects": _changed_sources(before.effects, after.effects),
		"modifiers": _changed_sources(before.modifiers, after.modifiers),
	}


static func remove(player: Node, changes: Dictionary, serial: int) -> void:
	_subtract(player, changes.player)
	_subtract(GameState, changes.world)
	for field in changes.world_mult:
		GameState.set(field, _without_multiplier(GameState.get(field), changes.world_mult[field]))
	for field in changes.flags:
		var values: Array = changes.flags[field]
		if field == "incoming_damage_cap" and player.chest_id == "armory_plate":
			continue
		if field == "pass_through_enemies" and player.get("_phase_ascended") == true:
			continue
		if player.get(field) == values[1]:
			player.set(field, values[0])

	player.max_hp_mult = _without_multiplier(player.max_hp_mult, changes.hp_mult)
	player.scale *= changes.scale_ratio
	player.get_node("Camera2D").zoom *= changes.zoom_ratio
	player._revival_charges = player._revival_charges.filter(
		func(charge: Dictionary) -> bool: return int(charge.get("item_pickup_serial", -1)) != serial
	)
	player.revival_count = player._revival_charges.size()
	player.force_shield_charges = mini(player.force_shield_charges, player.force_shield_max)

	if not changes.effects.is_empty():
		player.effects.restore_item_sources(changes.effects)
	for id in changes.modifiers:
		var data: Dictionary = changes.modifiers[id]
		if data.is_empty():
			DamageDealer.remove_modifier_by_id(id)
			continue
		var modifier := DamageDealer.get_modifier_by_id(id)
		if modifier and modifier.get_script().get_global_name() == data.kind:
			RunSave._restore_fields(modifier, data.fields.keys(), data.fields)
		else:
			DamageDealer.add_modifier(RunSave._restore_modifier(data), id)
	player._refresh_effect_stats()
	player._update_enemy_collision()
	player._update_heartbeat_sfx()


static func _read_fields(source: Object, fields: Array) -> Dictionary:
	var values := {}
	for field in fields:
		values[field] = source.get(field)
	return values


static func _deltas(before: Dictionary, after: Dictionary) -> Dictionary:
	var deltas := {}
	for field in before:
		if before[field] != after[field]:
			deltas[field] = after[field] - before[field]
	return deltas


static func _subtract(target: Object, deltas: Dictionary) -> void:
	for field in deltas:
		target.set(field, target.get(field) - deltas[field])


static func _without_multiplier(value: float, recorded: Array) -> float:
	var before := float(recorded[0])
	var after := float(recorded[1])
	if before == after:
		return value
	return value * before / after if not is_zero_approx(after) else before


static func _changed_sources(before: Dictionary, after: Dictionary) -> Dictionary:
	var changes := {}
	for source in before:
		if before[source] != after.get(source):
			changes[source] = before[source]
	for source in after:
		if not before.has(source):
			changes[source] = [] if after[source] is Array else {}
	return changes
