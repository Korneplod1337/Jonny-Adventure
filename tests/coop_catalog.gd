extends "res://tests/coop_rules.gd"

## Host-side guest pickup checks. Run with the isolated profile used by coop_rules.
func _run() -> void:
	if "/jonny-rules-test/" not in OS.get_user_data_dir().replace("\\", "/"):
		quit(2)
		return
	net = root.get_node("Coop")
	party = root.get_node("DungeonManager")
	for loc in 7:
		root.get_node("SoundManager").set_location_playlist(loc, [])
	net.playing = true
	net.hosting = true
	net.partner = 42
	net.roster = [["Jonny", "default", true], ["Jonny", "default", true]]
	party.difficulty = "med"
	party.selected_character = "Jonny"
	# Include the starting room's test items and scenes outside the loot pools.
	var items := {}
	var path := "res://game/objects/items/scenes/"
	for tier in ResourceLoader.list_directory(path):
		if not tier.ends_with("/"):
			continue
		for file in ResourceLoader.list_directory(path + tier):
			if file.ends_with(".tscn"):
				var scene: PackedScene = load(path + tier + file)
				var item := scene.instantiate()
				var key: String = item.item_id
				items[file if items.has(key) else key] = {"scene": scene}
				item.free()
	var gear: Dictionary = root.get_node("EquipManager").get_collection_entries()
	for catalog in [items, gear]:
		var ids: Array = catalog.keys()
		# Keep irreversible equipment at the end of the run.
		for last in ["beaver_head", "special_weapon", "Saw_Mask"]:
			if ids.has(last):
				ids.erase(last)
				ids.append(last)
		for i in ids.size():
			if i % 12 == 0:
				change_scene_to_file("res://game/dungeon.tscn")
				await scene_changed
				await frames(6)
			var guest = party.members[1]
			var host = party.members[0]
			guest.position = Vector2(335, -160)
			guest.invulnerable = true
			guest._guest_coins = 100
			var id: String = ids[i]
			var pickup = catalog[id].scene.instantiate()
			var constants: Dictionary = pickup.get_script().get_script_constant_map()
			for key in constants:
				if constants[key] is PackedScene:
					check(constants[key].can_instantiate(), id + " " + key)
			pickup.position = guest.position
			current_scene.add_child(pickup)
			pickup.interactable.interact.call(guest)
			check(pickup.is_queued_for_deletion(), "Pickup " + id)
			if pickup.get("equip_id") != null:
				var slot: String = "shot" if pickup.type == "weapon" else pickup.type
				check(guest.get(slot + "_id") == pickup.equip_id, "Equipped " + id)
				check(root.get_node("EquipManager").get_equipment_scene(pickup.equip_id) != null \
						and pickup.equip_icon != null, "Client icon " + id)
				if slot == "ability":
					var ability = guest.current_ability
					if id == "MiromirGift":
						for chest_path in ability.CHEST_PATHS:
							check(load(chest_path).can_instantiate(), "MiromirGift " + chest_path)
					var room = guest.get_combat_room()
					var before: int = room.get_child_count()
					guest._try_use_ability()
					if id == "MiromirGift":
						await frames(2)
						check(room.get_child_count() > before, "Gift created a chest")
			if id == "beaver_head" or id == "Saw_Mask":
				await frames(420)
				check(not guest.movement_locked and not guest.inventory.reroll_active, "Released controls " + id)
			if guest.shot_scene and not guest.attack_locked:
				guest.fire(Vector2.RIGHT)
			await frames(12)
			check(host.inventory.items.is_empty() and host.shot_id == "Jonny_shot" and host.head_id == "", "Host isolated " + id)
	print("CATALOG: ", items.size(), " items, ", gear.size(), " equipment; ", checks, " checks, failures: ", failed)
	quit(1 if failed else 0)
