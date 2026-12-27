extends RefCounted

## One inventory per character. The HUD is an optional observer.
signal changed

var items: Array[Dictionary] = []
var run_picked_items: Dictionary = {}
var last_picked_item_id: String = ""
var _last_picked_scene_path := ""
var inventory_pickups: Array[Dictionary] = []
var reroll_active := false
var _next_pickup_serial := 0
var _rerolled_uniques := {}
var _legacy_inventory := false

func add_item(icon: Texture2D, tooltip: String, tooltip2: String, item_id: String = "", scene_path: String = "") -> void:
	for item_data in items:
		if item_data.id == item_id:
			item_data.count += 1
			changed.emit()
			return
	
	items.insert(0, {
		"id": item_id,
		"scene": scene_path,
		"icon": icon,
		"tooltip": tooltip,
		"tooltip2": tooltip2,
		"count": 1,
	})
	changed.emit()

func capture_inventory() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in items:
		result.append({"id": item.id, "scene": item.scene, "count": item.count})
	return result


func remove_item_copy(id: String) -> Texture2D:
	if id in ItemManager.PERMANENT_ITEMS:
		return null
	for index in items.size():
		var entry: Dictionary = items[index]
		if entry.id != id:
			continue
		entry.count -= 1
		if entry.count == 0:
			items.remove_at(index)
		changed.emit()
		return entry.icon
	return null


func restore_inventory(saved: Array) -> void:
	items.clear()
	for entry in saved:
		var scene := ItemManager.get_item_scene(entry.id, entry.scene)
		if scene == null:
			continue
		var item := scene.instantiate() as Item
		items.append({
			"id": entry.id, "scene": entry.scene, "count": entry.count,
			"icon": item.item_icon, "tooltip": item.item_tooltip, "tooltip2": item.item_tooltip2,
		})
		item.free()
	changed.emit()


func mark_picked(id: String, scene_path := "") -> void:
	if GameState.in_tutorial:
		return
	if id != "blueprint":
		last_picked_item_id = id
		_last_picked_scene_path = scene_path
	if not ItemManager.is_unlocked(id):
		return
	run_picked_items[id] = true
	ItemManager.discover(id)


func capture_run_state() -> Dictionary:
	return {
		"picked": run_picked_items,
		"last_id": last_picked_item_id,
		"last_scene": _last_picked_scene_path,
		"weight_add": ItemManager.runtime_weight_add,
		"inventory_pickups": inventory_pickups,
		"next_pickup_serial": _next_pickup_serial,
		"rerolled_uniques": _rerolled_uniques,
		"legacy_inventory": _legacy_inventory,
	}


func restore_run_state(state: Dictionary) -> void:
	run_picked_items.assign(state.get("picked", {}))
	last_picked_item_id = str(state.get("last_id", ""))
	_last_picked_scene_path = str(state.get("last_scene", ""))
	inventory_pickups.assign(state.get("inventory_pickups", []))
	_next_pickup_serial = int(state.get("next_pickup_serial", 0))
	_rerolled_uniques.assign(state.get("rerolled_uniques", {}))
	_legacy_inventory = bool(state.get("legacy_inventory", not state.has("inventory_pickups")))


func restore_inventory_history(player: Node, floor: int) -> void:
	var counts := {}
	for pickup in inventory_pickups:
		counts[pickup.id] = int(counts.get(pickup.id, 0)) + 1
	var missing: Array[Dictionary] = []
	var stacks: Array[Dictionary] = capture_inventory()
	stacks.reverse() # The inventory puts the newest distinct item first.
	for stack in stacks:
		for copy in maxi(0, stack.count - int(counts.get(stack.id, 0))):
			missing.append(stack)
	_legacy_inventory = false
	if missing.is_empty():
		return

	# Old checkpoints only stored stacks in first-pickup order and the latest
	# non-Blueprint pickup. Recover that last copy if there is no recorded suffix.
	if inventory_pickups.is_empty():
		for index in range(missing.size() - 1, -1, -1):
			if missing[index].id == last_picked_item_id:
				missing.append(missing.pop_at(index))
				break
	var old_pickups := ItemManager.PICKUP_EFFECTS.recover_legacy(player, missing, floor, _next_pickup_serial)
	_next_pickup_serial += old_pickups.size()
	old_pickups.append_array(inventory_pickups)
	inventory_pickups = old_pickups


func record_inventory_pickup(item: Item, before: Dictionary) -> void:
	var serial := _next_pickup_serial
	_next_pickup_serial += 1
	inventory_pickups.append({
		"id": item.item_id,
		"effect_id": last_picked_item_id if item.item_id == "blueprint" else item.item_id,
		"tier": item.get_loot_tier(),
		"scene": item.scene_file_path,
		"serial": serial,
		"changes": ItemManager.PICKUP_EFFECTS.record(item.player, before, serial),
	})


func remove_latest_inventory_pickup(player: Node) -> Dictionary:
	var index := inventory_pickups.size() - 1
	while index >= 0 and inventory_pickups[index].id in ItemManager.PERMANENT_ITEMS:
		index -= 1
	return remove_inventory_pickup_at(player, index)


func remove_inventory_pickup_at(player: Node, index: int) -> Dictionary:
	if index < 0 or index >= inventory_pickups.size() or inventory_pickups[index].id in ItemManager.PERMANENT_ITEMS:
		return {}
	var entry: Dictionary = inventory_pickups.pop_at(index)
	if index < inventory_pickups.size():
		ItemManager.PICKUP_EFFECTS.rebase_later_pickups(player, entry, inventory_pickups.slice(index))
	ItemManager.PICKUP_EFFECTS.remove(player, entry.changes, entry.serial)
	if entry.id == last_picked_item_id:
		last_picked_item_id = ""
		_last_picked_scene_path = ""
		for i in range(inventory_pickups.size() - 1, -1, -1):
			if inventory_pickups[i].id != "blueprint":
				last_picked_item_id = inventory_pickups[i].id
				_last_picked_scene_path = inventory_pickups[i].scene
				break
	return entry


func note_item_revival_spent(serial: int, hp_bonus_cost: int) -> void:
	if serial < 0 or hp_bonus_cost == 0:
		return
	for pickup in inventory_pickups:
		if pickup.serial == serial:
			var deltas: Dictionary = pickup.changes.player
			deltas["hp_bonus"] = int(deltas.get("hp_bonus", 0)) - hp_bonus_cost
			return


func prepare_inventory_reroll(trigger_item: Item) -> Array[Dictionary]:
	var displayed_count := 0
	for entry in capture_inventory():
		displayed_count += entry.count
	if displayed_count != inventory_pickups.size():
		return []

	ItemManager.update_unlocks()
	var originals: Array[Dictionary] = inventory_pickups.filter(
		func(pickup): return pickup.id not in ItemManager.PERMANENT_ITEMS
	)
	originals.reverse()
	originals.push_front({"id": trigger_item.item_id, "tier": trigger_item.get_loot_tier()})
	var pools := ItemManager._reroll_pools()
	var reserved := _rerolled_uniques.duplicate()
	var results: Array[Dictionary] = []
	for start in range(0, originals.size(), ItemManager.REROLL_BATCH_SIZE):
		var batch_uniques := {}
		for index in range(start, mini(start + ItemManager.REROLL_BATCH_SIZE, originals.size())):
			var source := originals[index]
			var tier: int = ItemManager._reroll_card_tier(ItemManager.rng.randf()) if source.id in ItemManager.CARD_IDS else source.tier
			var rolled := ItemManager._roll_replacement(pools.get(tier, {}).values(), source.id, reserved, tier)
			if rolled.is_empty():
				return []
			results.append(rolled)
			if rolled.id in ItemManager.UNIQUE_ONCE_ITEMS:
				batch_uniques[rolled.id] = true
		reserved.merge(batch_uniques)
	return results


func reserve_rerolled_uniques(results: Array[Dictionary]) -> void:
	for rolled in results:
		if rolled.id in ItemManager.UNIQUE_ONCE_ITEMS:
			_rerolled_uniques[rolled.id] = true


func apply_last_item_effect(player: Node) -> bool:
	if not _last_picked_scene_path.is_empty() and ResourceLoader.exists(_last_picked_scene_path, "PackedScene"):
		var scene := load(_last_picked_scene_path) as PackedScene
		if scene != null:
			return ItemManager._apply_item_scene(scene, player)
	return ItemManager.apply_item_effect_by_id(last_picked_item_id, player)
