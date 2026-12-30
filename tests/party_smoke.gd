extends SceneTree

## Run with --headless --script res://tests/party_smoke.gd --fixed-fps 60
## and a temporary APPDATA directory named "jonny-party-test" on Windows.
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func _frames(count: int) -> void:
	for index in count:
		await physics_frame
		await process_frame


func _take(scene: PackedScene, actor: Node) -> Node:
	var pickup := scene.instantiate()
	pickup.cost = 0
	pickup.position = actor.position
	current_scene.add_child(pickup)
	pickup.interactable.interact.call(actor)
	return pickup


func _check_equipment_rolls(equipment: Node, host: Node, guest: Node) -> void:
	var pools: Dictionary = equipment.POOLS
	var by_id: Dictionary = equipment.get_collection_entries()
	var host_ability: String = host.ability_id
	var guest_ability: String = guest.ability_id
	guest.ability_id = ""
	equipment.POOLS = {"treasure": [by_id.Dash, by_id.Dodge]}
	for ability in ["Dash", "Dodge"]:
		host.ability_id = ability
		_check(equipment.random_pick("treasure", [1]).is_empty(), ability + " blocks both drops")
	# Offer Dodge before the party equips Dash.
	host.ability_id = ""
	equipment.POOLS = {"armory": [by_id.Dodge], "all": pools.all}
	var armory = current_scene.armory_room_preset[0].instantiate()
	armory.position = Vector2(50000, 50000)
	armory.loyality = 0
	current_scene.add_child(armory)
	var table = armory._stock_tables[0]
	table._stock.cost = 1
	host.ability_id = host_ability
	guest.ability_id = guest_ability
	host.chest_id = "armory_plate"
	var worn := [by_id.Dash, by_id.Surestrike, by_id.armory_plate, by_id.Merchanter]
	for entry in worn:
		_check(equipment.is_equipped(entry.id), "Party wears " + entry.id)
	_check(not equipment.is_equipped(host.shot_id), "Weapons can still roll")
	worn.append(by_id.Dodge)
	equipment.POOLS = {"treasure": worn, "armory": worn, "all": []}
	_check(equipment.spawn("treasure", [1], armory.position) == null, "Exhausted pool stops")
	worn.append(by_id.Ember)
	var drop = equipment.spawn("treasure", [1], armory.position)
	_check(drop != null and drop.equip_id == "Ember", "Chest excludes both players' gear")
	var guaranteed := current_scene.get_child(-1) if equipment.spawn_guaranteed_tier(1, armory.position) else null
	_check(guaranteed != null and guaranteed.equip_id == "Ember", "Guaranteed chest excludes worn gear")
	armory.bounds_body_entered(guest)
	armory.bounds_body_entered(host)
	await _frames(2)
	_check(is_instance_valid(table._stock) and table._stock.equip_id == "Ember"
		and table._stock.cost == 1, "First visit rerolls and keeps discount")
	equipment.POOLS = pools
	_take(by_id.Dodge.scene, guest)
	_check(equipment.is_equipped("Dodge"), "Guest wears Dodge")
	host.chest_id = ""
	_check(not equipment.is_equipped("armory_plate"), "Removed gear becomes eligible again")
	for node in [table._stock, table, armory, drop, guaranteed]:
		if is_instance_valid(node):
			node.queue_free()


func _run() -> void:
	if not "/jonny-party-test/" in OS.get_user_data_dir().replace("\\", "/"):
		push_error("Use an isolated jonny-party-test profile; the test starts a new run.")
		quit(2)
		return
	var party := root.get_node("DungeonManager")
	var items := root.get_node("ItemManager")
	var equipment := root.get_node("EquipManager")
	var state := root.get_node("GameState")
	var dialogs := root.get_node("DialogDB")
	var audio := root.get_node("SoundManager")
	for location in 6:
		audio.set_location_playlist(location, [])
	party.selected_character = "Jonny"
	party.difficulty = "med"
	change_scene_to_file("res://game/dungeon.tscn")
	await scene_changed
	await _frames(8)
	var host = current_scene.player
	_check(equipment.is_equipped("Dash") and not equipment.is_equipped("Dodge"), "Solo starting ability")
	var guest = current_scene.player_scene.Jonny.instantiate()
	guest.position = host.position + Vector2(100, 0)
	guest.set_room(host.get_combat_room())
	current_scene.add_child(guest)
	await _frames(3)
	_check(party.members.size() == 2 and party.host_player == host, "Party registration")
	_check(host.hud == current_scene.hud_instance and guest.hud == null, "Local HUD")
	_check(not guest.get_node("Camera2D").enabled, "Guest camera")
	_take(equipment.get_equipment_scene("Surestrike"), host)
	_take(equipment.get_equipment_scene("Goblin_Mask"), guest)
	_check(host.Surestrike and not guest.Surestrike and guest.SpreadShot and not host.SpreadShot, "Head effects")
	_take(equipment.get_equipment_scene("Satellite"), guest)
	_check(not guest.SpreadShot and guest.SatelliteOrbit and host.Surestrike, "Swap head equipment")
	_take(equipment.get_equipment_scene("Merchanter"), guest)
	_check(state.final_coin_price(10) == 9, "Shared discount")
	await _check_equipment_rolls(equipment, host, guest)
	var item := _take(items.get_item_scene("satellitebuff"), guest)
	item.interactable.interact.call(host)
	_check(guest.satellite_bonus_slots > 0 and host.satellite_bonus_slots == 0, "One pickup, one recipient")
	_take(items.get_item_scene("ballista"), host)
	_check(host.modifiers._modifiers.size() == 1 and guest.modifiers._modifiers.is_empty(), "Personal modifiers")
	_check(guest.inventory.last_picked_item_id == "satellitebuff", "Personal history")
	state.active_dialog_events.assign(["sherochka_torch"])
	_check(dialogs.pick_dialog_for("sherochka", host).event_id == "sherochka_torch", "Host quest")
	_check(dialogs.pick_dialog_for("sherochka", guest).event_id.is_empty(), "Guest idle")
	state.active_dialog_events.clear()

	var start: Vector2 = host.position
	var enemy = load("res://game/enemy/base/BaseEnemy.tscn").instantiate()
	var skull = load("res://game/enemy/2-st floor pyramid/Strong_skull.tscn").instantiate()
	for mob in [enemy, skull]:
		mob.position = start
		current_scene.add_child(mob)
		mob.player = host
	guest.position = start - Vector2(10, 0)
	host.position = start + Vector2(39, 0)
	enemy.update_target()
	_check(enemy.player == host, "Keep at 3.9x")
	host.position.x += 1
	enemy.update_target()
	_check(enemy.player == guest, "Switch at 4x")
	skull.update_target()
	_check(skull.player == host, "Strong Skull keeps target during chase")
	skull._start_windup()
	_check(skull.player == guest, "Strong Skull switches at rest")
	enemy.queue_free()
	skull.queue_free()
	await _frames(2)
	host.position = start
	guest.position = start + Vector2(100, 0)
	await _frames(3)
	guest.take_damage(999)
	await _frames(3)
	_check(guest.is_downed() and party.nearest_alive(guest.position) == host, "Ignore downed character")
	host.fire(Vector2.RIGHT)
	await create_timer(0.65).timeout
	_check(guest.is_downed() and guest._downed_body.hits_left == 1, "First projectile")
	host.fire(Vector2.RIGHT)
	await create_timer(0.65).timeout
	_check(guest.life_state == guest.LifeState.SPECTATING and guest.collision_layer == 0, "Second projectile")
	_check(current_scene.get_children().any(func(n): return n.scene_file_path.ends_with("/Coin.tscn")), "Drop coin")
	var room = current_scene.rooms[current_scene.current_room_pos]
	var direction = room.exits.keys()[0]
	var door = room.scene.get_node(current_scene.DOOR_NAMES[direction])
	current_scene.teleport_player(door, host)
	_check(current_scene.current_room_pos == room.exits[direction] and guest.position == host.position, "Group travel")
	host.die()
	_check(paused and host.hud._is_run_ended(), "Last player falls")
	paused = false
	current_scene.queue_free()
	await _frames(4)
	_check(party.members.is_empty(), "Roster cleanup")
	audio.stop_all()
	print("Party checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)
