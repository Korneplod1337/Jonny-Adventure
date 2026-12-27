extends SceneTree

var checks := 0
var failed := 0
var party: Node
var net: Node


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + label)


func frames(n := 3) -> void:
	for i in n:
		await process_frame


func check_toss(guest: Node, host: Node) -> void:
	var start: Vector2 = guest.position
	var origin := Vector2(180, 62)
	var balance: int = guest.wallet
	guest.position = origin
	guest.ritual.facing = Vector2.RIGHT
	var coins := []
	for i in 8:
		guest.ritual.press()
		guest.ritual.release()
		coins.append(current_scene.get_child(-1))
	check(guest.wallet == balance - 8, "Short G charges only thrower")
	await create_timer(0.14).timeout
	var first: Node = coins[0]
	check(not first.landed and first.get_node("AnimatedSprite2D").position.y < -10.0 \
			and first.get_node("AnimatedSprite2D").position.y >= -11.0, "Reduced arc")
	await create_timer(0.19).timeout
	var points := {}
	for coin in coins:
		check(coin.landed and coin.position.distance_to(origin + Vector2(82, 0)) <= 15.001, "Coin lands in jitter disk")
		points[coin.position] = true
	check(points.size() > 1, "Separate landing positions")
	guest.position = first.position
	await create_timer(0.12).timeout
	check(guest.wallet == balance - 8, "Owner pickup delay")
	for coin in coins.slice(1):
		coin.queue_free()
	await create_timer(0.32).timeout
	check(guest.wallet == balance - 7 and not is_instance_valid(first), "Owner pickup after delay")
	guest.position = start
	guest.change_coins(7)
	var host_balance: int = host.wallet
	guest.ritual.facing = Vector2.RIGHT
	guest.ritual.press()
	guest.ritual.release()
	var other: Node = current_scene.get_child(-1)
	var old_pos: Vector2 = host.position
	await create_timer(0.32).timeout
	host.position = other.position
	await create_timer(0.12).timeout
	check(host.wallet == host_balance + 1 and guest.wallet == balance - 1, "Partner can collect immediately")
	host.position = old_pos
	host.change_coins(-1, false)
	guest.change_coins(1)
	var wall := StaticBody2D.new()
	wall.collision_layer = 16
	wall.position = origin + Vector2(49, 0)
	var obstacle := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(8, 80)
	obstacle.shape = box
	wall.add_child(obstacle)
	current_scene.add_child(wall)
	guest.position = origin
	guest.ritual.facing = Vector2.RIGHT
	guest.ritual.press()
	guest.ritual.release()
	var blocked: Node = current_scene.get_child(-1)
	await create_timer(0.35).timeout
	check(blocked.landed and blocked.position.x > origin.x and blocked.position.x < wall.position.x - 4, "Wall stops toss")
	blocked.queue_free()
	wall.queue_free()
	guest.position = start
	guest.change_coins(1)


func _run() -> void:
	if "/jonny-rules-test/" not in OS.get_user_data_dir().replace("\\", "/"):
		quit(2)
		return
	net = root.get_node("Coop")
	party = root.get_node("DungeonManager")
	var saves := root.get_node("RunSave")
	var gs := root.get_node("GameState")
	var items := root.get_node("ItemManager")
	for loc in 7:
		root.get_node("SoundManager").set_location_playlist(loc, [])
	check(net.enabled and saves.SAVE_PATH == "user://coop_run_save.cfg", "Profile isolation")
	# Isolate rule checks from network transport and UI.
	net.playing = true
	net.hosting = true
	net.partner = 42
	net.roster = [["Jonny", "default", true], ["Joab", "default", true]]
	party.difficulty = "med"
	party.selected_character = "Jonny"
	change_scene_to_file("res://game/dungeon.tscn")
	await scene_changed
	await frames(6)
	var host = party.members[0]
	var guest = party.members[1]
	check(guest.player_name == "Joab", "Joab")
	check(current_scene.current_floor == 1 and host.get_combat_room().scene_file_path == current_scene.start_room_preset[1].resource_path, "Configured first room without auto-skip")
	var boss = load("res://game/enemy/base/boss.gd").new()
	boss.current_hp = 100
	boss._subtract_hit_damage(10)
	check(boss.current_hp == 94, "40% boss resistance")
	for i in 5:
		boss._subtract_hit_damage(1)
	check(boss.current_hp == 91, "Fractional resistance")
	boss.free()
	var before: int = host.wallet
	guest.change_coins(10)
	await check_toss(guest, host)
	var item = items.get_item_scene("ballista").instantiate()
	item.cost = 2
	current_scene.add_child(item)
	var money: int = guest.wallet
	var price: int = item._final_price()
	item._on_interact(guest)
	item._on_interact(host)
	check(host.wallet == before and guest.wallet == money - price, "Buyer pays once")
	check(guest.inventory.items.size() == 1 and host.inventory.items.is_empty(), "Personal items")
	var pos: Vector2 = host.position
	# Keep the resurrection spot clear of the floor skip at the centre.
	guest.position = pos + Vector2(0, 63)
	guest.die()
	await frames()
	check(guest.is_downed() and host.ritual.nearby() == guest, "Ritual range")
	host.ritual.press()
	await create_timer(0.4).timeout
	check(host.ritual.progress() > 0, "Ritual active before cancellation")
	host.ritual.release()
	check(guest.is_downed() and host.wallet == before, "Cancel without charge")
	host.invulnerable = true
	var health: int = host._total_hp_units()
	host.pay_ritual_cost()
	check(host._total_hp_units() == health, "Invulnerability prevents sacrifice")
	host.invulnerable = false
	host.hp_list = {"red": 1, "green": 0, "blue": 3, "black": 0}
	host.force_shield_charges = 1
	host.ritual.press()
	await create_timer(0.4).timeout
	host.position -= Vector2(115, 0)
	await create_timer(2.8).timeout
	check(guest.is_alive() and guest.hp_list.red == 1 and guest._total_hp_units() == 1, "One dark heart")
	check(guest.invulnerable and guest.collision_layer != 0, "Protection and collisions")
	check(host.is_downed() and not paused and host.hp_list.blue == 3, "Last heart through shields")
	check(host.force_shield_charges == 1, "Force shield bypass")
	host.start_spectating()
	await current_scene.regenerate_floor(2, true)
	await frames()
	check(host.is_alive() and host._total_hp_units() == 1, "Ghost revived on next floor")
	check(is_equal_approx(gs.enemy_hp_multiplier, 1.4 * 1.12), "Duo floor growth")
	check(host.collision_mask != 0 and host.visible, "Floor collision and visibility")
	var checkpoint = saves.read_checkpoint()
	check(checkpoint.guest.character == "Joab" and checkpoint.guest.inventory.size() == 1, "Two-character save")
	saves.pending = checkpoint
	reload_current_scene()
	await scene_changed
	await frames(6)
	host = party.members[0]
	guest = party.members[1]
	check(guest.wallet == money - price and host.wallet == before, "Restored wallets")
	check(is_equal_approx(gs.enemy_hp_multiplier, 1.4 * 1.12), "No double scaling on restore")
	check(guest.inventory.items.size() == 1 and host.inventory.items.is_empty(), "Restored inventory")
	check(guest.modifiers._modifiers.size() == 1 and host.modifiers._modifiers.is_empty(), "Restored modifiers")
	check(host.shot_scene != null and guest.shot_scene != null and host.current_ability != null, "Restored weapons and ability")
	var equipment := root.get_node("EquipManager")
	check(equipment.is_equipped("Dash") and equipment.is_equipped("PoisonotingPotion"),
		"Host sees both restored abilities for loot rolls")
	var cell = current_scene.rooms[current_scene.current_room_pos]
	cell.type = current_scene.RoomType.TREASURE
	var chest = load("res://game/objects/chests/Chest_treasure.tscn").instantiate()
	current_scene.add_child(chest)
	var count: int = current_scene.get_child_count()
	chest._on_interact(guest)
	await frames()
	var drops := []
	for child in current_scene.get_children():
		if child is Node2D and absf(absf(child.position.x) - 60) < 1:
			drops.append(child.position.x)
	check(drops.has(60.0) and drops.has(-60.0) and current_scene.get_child_count() >= count + 2, "Two treasure drops")
	chest.queue_free()
	host.position = Vector2(-110, 125)
	for id in ["Jo", "Joaquin"]:
		guest.queue_free()
		await frames()
		guest = current_scene.player_scene[id].instantiate()
		guest.position = host.position + Vector2(55, 0)
		guest.set_room(host.get_combat_room())
		current_scene.add_child(guest)
		await frames()
		if id == "Joaquin":
			guest.die()
		var damage: float = guest.base_damage
		guest.die()
		await frames()
		guest.revive_ally()
		check(guest.is_alive() and guest.invulnerable, "Revived " + id)
		if id == "Jo":
			check(guest.hp_list.black == 1 and guest._total_hp_units() == 1, "Single black shield")
		else:
			check(guest._phase_ascended and guest.base_damage == damage, "Ascension once")
	guest.position = host.position + Vector2(85, 0)
	guest.die()
	await frames()
	var hp_before: int = host._total_hp_units()
	host.Surestrike = true
	host.ritual.press()
	host.fire(host.position.direction_to(guest.position + Vector2.DOWN * 15))
	await create_timer(0.65).timeout
	check(host.ritual.progress() > 0, "Shooting during ritual")
	check(guest._downed_body.hits_left == 1, "Hit the body while channeling")
	host.fire(host.position.direction_to(guest.position + Vector2.DOWN * 15))
	await create_timer(0.65).timeout
	check(guest.life_state == guest.LifeState.SPECTATING and host.ritual.elapsed < 0 and host._total_hp_units() == hp_before, "Broken body cancels ritual")
	guest.revive_ally()
	guest.position = host.position + Vector2(65, 0)
	guest.die()
	await frames()
	host.ritual.press()
	await create_timer(0.4).timeout
	check(host.ritual.progress() > 0, "Ritual active before death")
	host.die()
	check(host.ritual.elapsed < 0 and paused and host.hud._is_run_ended(), "Donor death ends ritual and run")
	paused = false
	net.playing = false
	current_scene.queue_free()
	await frames()
	print("RULES: ", checks, " checks, failures: ", failed)
	quit(1 if failed else 0)
