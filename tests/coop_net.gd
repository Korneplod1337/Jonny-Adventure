extends SceneTree

## Run via tests/coop_net.ps1; never run against the real user profile.
var net: Node
var party: Node
var failures := 0
var server := false
var checks := 0
var link: PacketPeerUDP
var queue := []
var client_port := 0
var received := 0
var dropped := 0


func _relay() -> void:
	# Loopback only. Delay both directions 50 ms and periodically drop
	# a datagram while playing. Keep ENet handshakes and exits intact.
	var now := Time.get_ticks_msec()
	while link.get_available_packet_count():
		var data := link.get_packet()
		var source := link.get_packet_port()
		if source != net.PORT:
			client_port = source
		received += 1
		if net.playing and received % 41 == 0 and data.size() > 100:
			dropped += 1
			continue
		queue.append([now + 50, client_port if source == net.PORT else net.PORT, data])
	while queue.size() and queue.front()[0] <= now:
		var packet = queue.pop_front()
		link.set_dest_address("127.0.0.1", packet[1])
		link.put_packet(packet[2])


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)


func until(condition: Callable, label: String, timeout := 7.0) -> bool:
	var deadline := Time.get_ticks_msec() + timeout * 1000
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			check(true, label)
			return true
		await process_frame
	check(false, label)
	quit(1)
	return false


func _run() -> void:
	if "/jonny-net-test/" not in OS.get_user_data_dir().replace("\\", "/"):
		quit(2)
		return
	server = "--server-test" in OS.get_cmdline_user_args()
	net = root.get_node("Coop")
	net.multiplayer.peer_connected.connect(func(id): print("NET connected ", id, " @", Time.get_ticks_msec()))
	net.multiplayer.peer_disconnected.connect(func(id): print("NET disconnected ", id, " @", Time.get_ticks_msec()))
	party = root.get_node("DungeonManager")
	for loc in 7:
		root.get_node("SoundManager").set_location_playlist(loc, [])
	change_scene_to_file("res://menu_scripts/main_menu.tscn")
	await scene_changed
	await process_frame
	var lobby := current_scene.get_node("CoopLobby")
	await create_timer(1.6).timeout
	screenshot("menu")
	lobby.open(server)
	if server:
		check(net.hosting, "Host")
		root.get_node("RunSave").clear_checkpoint()
	else:
		lobby.address.text = "127.0.0.1"
		if "--link-test" in OS.get_cmdline_user_args():
			link = PacketPeerUDP.new()
			check(link.bind(0, "127.0.0.1") == OK, "Bind local relay")
			process_frame.connect(_relay)
			net.join("127.0.0.1", link.get_local_port())
		else:
			lobby._join()
	if not await until(func(): return net.partner != 0, "Handshake"):
		return
	check("Jonny" in net.available, "Shared character")
	screenshot("lobby")
	net.select("Jonny", "default", true)
	if server:
		if not await until(func(): return net.roster[1][2], "P2 ready"):
			return
		net.start()
	await scene_changed
	if server:
		await _server()
	else:
		await _client()
	print("NET ", "HOST" if server else "CLIENT", ": ", checks, " checks, failures: ", failures)
	quit(1 if failures else 0)


func _server() -> void:
	if not await until(func(): return net.ack > 0, "Movement packets"):
		return
	var p = party.members[0]
	var guest = party.members[1]
	screenshot("host")
	root.get_node("AchievementManager").unlock_achievement("unlock_jo")
	net.credit(["location", 0])
	check(is_equal_approx(root.get_node("GameState").enemy_hp_multiplier, 1.4), "Duo hp")
	check(p.wallet == 3 and guest.wallet == 3, "Independent starting coins")
	check(current_scene.current_floor == 1, "Start floor")
	check(guest.get_combat_room().scene_file_path == current_scene.start_room_preset[1].resource_path, "Dungeon start preset")
	var dummy = load("res://game/enemy/base/dartboard.tscn").instantiate()
	dummy.position = guest.position + Vector2.UP * 85
	current_scene.add_child(dummy)
	if not await until(func(): return dummy.hit_count > 0, "P2 projectile damages host target"):
		return
	dummy.queue_free()
	var origin: Vector2 = guest.position
	if not await until(func(): return guest.position.x > origin.x + 25, "Independent P2 movement"):
		return
	check(guest.shooting or guest._attack_cooldown > 0, "Shooting input")
	if not await until(func(): return guest.current_ability.get_cooldown_ratio() > 0, "Guest dash"):
		return
	if not await until(func(): return guest.wallet == 2, "G sent across network"):
		return
	check(p.wallet == 3, "P1 wallet unchanged")
	if not await until(func(): return net.remote_pause, "P2 pause"):
		return
	check(not paused, "Local pause only")
	current_scene.hud_instance._toggle_pause()
	check(paused, "Both paused")
	if not await until(func(): return not paused, "Remote unpause"):
		return
	current_scene.hud_instance._toggle_pause()
	print("NET await disconnect @", Time.get_ticks_msec(), " partner=", net.partner)
	if not await until(func(): return net.partner == 0, "Disconnected"):
		return
	check(guest.away, "Offline player suspended")
	if not await until(func(): return net.partner != 0 and net.ack > 0, "Reconnected"):
		return
	check(guest == party.members[1] and not guest.away, "Restored same player")
	var sale = root.get_node("ItemManager").get_item_scene("ballista").instantiate()
	sale.position = guest.position
	sale.cost = 1
	sale.item_name = "Test purchase"
	current_scene.add_child(sale)
	var old_coins: int = guest.wallet
	if not await until(func(): return guest.inventory.last_picked_item_id == "ballista", "Guest interacted with pickup"):
		return
	check(guest.wallet == old_coins - 1 and p.wallet == 3 and p.inventory.items.is_empty(), "Personal payment")
	var pickup = root.get_node("ItemManager").get_item_scene("broom").instantiate()
	pickup.position = p.position
	pickup.cost = 0
	current_scene.add_child(pickup)
	pickup._on_interact(p)
	var hud = current_scene.hud_instance
	var boss = load("res://game/enemy/base/boss.gd").new()
	boss.base_hp = 100
	boss.current_hp = 73
	hud.show_boss_hp_bars([boss])
	guest.minimap = 2
	guest.damage_bonus = 4
	guest._emit_stats_changed()
	hud._toggle_full_ui()
	if not await until(func(): return net.remote_pause, "Guest inspected purchase"):
		return
	var item = guest.inventory.items[0]
	guest.inventory.add_item(item.icon, item.tooltip, item.tooltip2, item.id, item.scene)
	guest.AlchemistsGlasses = true
	check(root.get_node("EquipManager").enchant_equipped_weapon(guest), "Enchant guest weapon")
	guest.promotion_used = true
	guest.promoted_equipment = {"head": "Goblin_Mask"}
	if not await until(func(): return not net.remote_pause, "Guest resumed"):
		return
	await hover_at(net.world.PANEL.get_center())
	check(net.world.hovering_partner() and net.world.partner_items[0][1] == 2, "Host sees guest stack on hover")
	check(hud.items_container.get_child(0).icon.texture != item.icon, "Separate host inventory")
	screenshot("host-tab")
	hud.hide_boss_hp_bars()
	boss.free()
	var saved_host = p.inventory.capture_inventory()
	var saved_guest = guest.inventory.capture_inventory()
	var grid := test_grid()
	p.inventory.restore_inventory(grid)
	guest.inventory.restore_inventory(grid)
	await scroll_inventory(hud)
	await grid_screenshot(hud, "host-grid")
	if not await until(func(): return net.remote_pause, "Guest viewed full inventory"):
		return
	p.inventory.restore_inventory(saved_host)
	guest.inventory.restore_inventory(saved_guest)
	if not await until(func(): return not net.remote_pause, "Ready for revival"):
		return
	hud._toggle_full_ui()
	guest.position = p.position + Vector2(0, 70)
	p.die()
	if not await until(func(): return p.is_alive(), "Network revival"):
		return
	check(p.hp_list.red == 1 and p.invulnerable, "Host revived")
	var db := root.get_node("DialogDB")
	db.start_dialog("sherochka", p, guest)
	check(db.is_dialog_open, "Guest dialog")
	if not await until(func(): return not db.is_dialog_open, "Guest closed dialog"):
		return
	db.start_dialog("sherochka", p, p)
	await create_timer(1.0).timeout
	net.dialog._start_minigame(0)
	await create_timer(1.65).timeout
	check(db.is_minigame_open and paused, "Host minigame pauses world")
	net.dialog._minigame.cancel()
	if not await until(func(): return not db.is_minigame_open and not paused, "Resume after minigame"):
		return
	net.dialog._close_dialog()
	await create_timer(0.7).timeout
	current_scene._save_floor_checkpoint()
	var saved = root.get_node("RunSave").read_checkpoint()
	check(saved.guest.wallet == guest.wallet, "Guest checkpoint")
	var room = current_scene.rooms[current_scene.current_room_pos]
	var dir = room.exits.keys()[0]
	current_scene.teleport_player(room.scene.get_node(current_scene.DOOR_NAMES[dir]), guest)
	check(current_scene.current_room_pos == room.exits[dir] and p.get_combat_room() == guest.get_combat_room(), "Host party transition")
	if not await until(func(): return net.remote_pause, "Client received room"):
		return
	screenshot("next-host")
	if not await until(func(): return not net.remote_pause, "Client ready for next floor"):
		return
	await current_scene.regenerate_floor(2, true)
	if not await until(func(): return guest.away, "P2 offline on second floor"):
		return
	var saved_coins: int = guest.wallet
	var hatch := Node2D.new()
	hatch.position = p.position
	current_scene.add_child(hatch)
	await current_scene.go_to_next_floor(hatch)
	check(current_scene.current_floor == 3 and not guest.visible and guest.collision_layer == 0, "Offline hatch travel")
	if not await until(func(): return net.partner != 0 and net.ack > 0, "Reconnect on third floor"):
		return
	check(guest.visible and guest.collision_layer != 0 and guest.collision_mask != 0 and guest.wallet == saved_coins, "Restored guest after hatch")
	await create_timer(0.45).timeout
	guest.die()
	p.die()
	check(paused and current_scene.hud_instance._is_run_ended() and root.get_node("RunSave").read_checkpoint().is_empty(), "Defeat clears checkpoint")
	await create_timer(0.85).timeout
	net.leave()
	await scene_changed


func _client() -> void:
	if not await until(func(): return not current_scene.state.is_empty(), "First snapshot"):
		return
	check(party.members.is_empty(), "No local AI or actors")
	check(current_scene.state.members.size() == 2, "Two players")
	check(current_scene.room.layout.size() > 1, "Map")
	var room_path: String = current_scene.room.layout[current_scene.room.room][2]
	check(room_path.contains("/start/") and ResourceLoader.exists(room_path), "Client sees start room")
	check(current_scene.textures.values().any(func(t): return t != null), "Visual definitions")
	await create_timer(0.18).timeout
	# Rewards follow the first movement acknowledgement, on another channel.
	if not await until(func(): return root.get_node("AchievementManager").is_unlocked("unlock_jo"), "Client achievement"):
		return
	if not await until(func(): return root.get_node("CharacterMedalsManager").is_medal_unlocked("Jonny", 0), "Client medal"):
		return
	screenshot("client")
	check_vitals()
	check(current_scene.hud.AbilitySlot._pending_cooldown == 0.0, "Ability ready")
	Input.action_press("fire_up")
	await create_timer(0.55).timeout
	Input.action_press("move_right")
	await create_timer(0.17).timeout
	net.action.rpc_id(1, "ability")
	await create_timer(0.28).timeout
	check(current_scene.hud.AbilitySlot._pending_cooldown > 0.0 and is_equal_approx(
		current_scene.hud.AbilitySlot._pending_cooldown, current_scene.state.cooldown), "Personal cooldown")
	Input.action_release("move_right")
	Input.action_release("fire_up")
	give(true)
	await create_timer(0.08).timeout
	give(false)
	await create_timer(0.18).timeout
	await tap(KEY_ESCAPE)
	check(current_scene.hud.pause_menu.visible, "Client pause menu")
	if not await until(func(): return current_scene.state.paused, "Paused on both"):
		return
	await tap(KEY_ESCAPE)
	await create_timer(0.25).timeout
	print("NET leaving @", Time.get_ticks_msec())
	net.leave()
	await scene_changed
	await create_timer(0.45).timeout
	print("NET joining again @", Time.get_ticks_msec())
	var lobby := current_scene.get_node("CoopLobby")
	lobby.open(false)
	net.join("127.0.0.1", link.get_local_port() if link else net.PORT)
	if not await until(func(): return net.playing and is_instance_valid(net.viewer) and not net.viewer.state.is_empty(), "Reconnect stream"):
		return
	if not await until(func(): return net.viewer.state.prompt.begins_with("Test purchase"), "Nearby item and price"):
		return
	await tap(KEY_TAB)
	var hud = current_scene.hud
	check(hud.ui_open and hud.inventory_panel.visible and hud.equip_panel.visible and hud.stats_panel.visible, "Full Tab UI")
	check(hud.items_container.columns == 4 and hud.items_container.get_child_count() == 0, "Empty four-column grid")
	check(hud.WeaponSlot.icon.texture != null and hud.AbilitySlot.icon.texture != null, "Standard equipment slots")
	var use := InputEventKey.new()
	use.physical_keycode = KEY_E
	use.pressed = true
	Input.parse_input_event(use)
	await process_frame
	var release := use.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	if not await until(func(): return hud.items_container.get_child_count() == 1 and not net.viewer.party.partner_items.is_empty() and hud.minimap_panel.visible, "Live inventory and shared map"):
		return
	var slot = hud.items_container.get_child(0)
	check(slot.icon.texture.resource_path.ends_with("balista.png") and slot.tooltip_label.text.contains("ballista"), "Guest tooltip")
	check(not net.viewer.state.has("stats") and not hud._bonus_labels.damage.visible, "No raw stats or bonuses")
	check(net.viewer.party.partner_items[0][0] != slot.icon.texture.resource_path, "Host icons are separate")
	check(hud._boss_hp_root != null and is_equal_approx(hud._boss_hp_root.get_child(0)._fill_ratio(), 0.73), "Boss HUD ratio")
	# Wait for the ScrollContainer to sort the newly inserted grid slot.
	await process_frame
	await process_frame
	await hover_at(slot.get_global_rect().get_center())
	check(slot.tooltip_panel.visible and not current_scene.party.hovering_partner(), "Own tooltip on hover")
	screenshot("own-tooltip")
	net.toggle_pause()
	if not await until(func(): return slot.count_label.visible and hud._bonus_labels.damage.visible and hud.WeaponSlot._enchant_sprite != null and hud.get_node("HUD/EquipPanel/PromotionSlots").visible, "Stack, glasses, enchantment and Promotion"):
		return
	check(slot.count_label.text == "2" and slot.tooltip_label.text.contains("+40%") and hud._bonus_labels.damage.text == "+4", "Detailed bonus and tooltip")
	net.toggle_pause()
	await process_frame
	await process_frame
	await hover_at(current_scene.party.PANEL.get_center())
	check(current_scene.party.hovering_partner() and not slot.tooltip_panel.visible, "Only partner icons on hover")
	screenshot("client-tab")
	if not await until(func(): return hud.items_container.get_child_count() == 48, "Received 48 item grid"):
		return
	await scroll_inventory(hud)
	await grid_screenshot(hud, "client-grid")
	net.toggle_pause()
	if not await until(func(): return hud.items_container.get_child_count() == 1, "Removed items while Tab open"):
		return
	net.toggle_pause()
	if not await until(func(): return net.viewer.state.members[0].state == 1, "Host down"):
		return
	await create_timer(0.15).timeout
	screenshot("partner")
	check_vitals()
	await tap(KEY_TAB)
	check(not hud.ui_open and not current_scene.party.expanded, "Tab closes both panels")
	give(true)
	await create_timer(1.1).timeout
	screenshot("ritual")
	if not await until(func(): return net.viewer.state.watch, "Watch conversation"):
		return
	give(false)
	await create_timer(1.1).timeout
	screenshot("talk")
	if DisplayServer.get_name() != "headless":
		check(current_scene.picture.texture != null, "Spectator image")
	for i in 4:
		net.action.rpc_id(1, "talk")
		await create_timer(0.18).timeout
	if not await until(func(): return current_scene.state.get("paused", false) and current_scene.state.watch, "Watch minigame"):
		return
	await create_timer(1.0).timeout
	screenshot("minigame")
	if link:
		print("NET delayed datagrams: ", received, " dropped: ", dropped)
		check(dropped > 0, "Packet loss")
	if not await until(func(): return is_instance_valid(net.viewer) and not net.viewer.state.is_empty() and net.viewer.room.room != Vector2.ZERO, "Room transition"):
		return
	net.toggle_pause()
	await create_timer(0.35).timeout
	screenshot("next-client")
	net.toggle_pause()
	if not await until(func(): return is_instance_valid(net.viewer) and net.viewer.room.floor == 2 and not net.viewer.state.is_empty(), "New floor"):
		return
	var coins: int = net.viewer.state.members[1].coins
	net.leave()
	await scene_changed
	await create_timer(4.3).timeout
	current_scene.get_node("CoopLobby").open(false)
	net.join("127.0.0.1", link.get_local_port() if link else net.PORT)
	if not await until(func(): return is_instance_valid(net.viewer) and net.viewer.room.get("floor") == 3 and not net.viewer.state.is_empty(), "Rejoin on new floor"):
		return
	check(net.viewer.state.members[1].coins == coins, "Wallet carried between floors")
	if not await until(func(): return net.viewer.hud.items_container.get_child_count() == 1, "Inventory restored after reconnect"):
		return
	check(net.viewer.hud.items_container.get_child(0).count_label.text == "2", "Stack restored")
	if not await until(func(): return is_instance_valid(net.viewer) and net.viewer.state.get("ended") == "Game over", "Client saw defeat"):
		return
	check(net.viewer.hud.death_menu.visible and net.viewer.hud.ui_locked, "Shared defeat menu")
	await until(func(): return not net.playing and current_scene != null and current_scene.has_node("CoopLobby"), "Host quit")


func check_vitals() -> void:
	var panel = current_scene.hud.vitals
	var player = current_scene.state.members[1]
	check(panel.hearts_row.get_child_count() == player.hp.size(), "Local HP slots")
	for i in player.hp.size():
		var sprite = panel.hearts_row.get_child(i).get_node("AnimatedSprite2D")
		check(sprite.animation == panel.TYPES[player.hp[i]] and sprite.frame == i % 2, "Local heart type and side")
	check(panel.get_node("CoinsContainer/CoinsLabel").text == str(player.coins), "Local wallet label")


func tap(code: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.pressed = pressed
		Input.parse_input_event(key)
		await process_frame
	await process_frame


func hover_at(point: Vector2) -> void:
	if root.gui_get_hovered_control() == null:
		root.notify_mouse_entered()
	var mouse := InputEventMouseMotion.new()
	mouse.position = point
	mouse.global_position = point
	root.push_input(mouse, true)
	await process_frame
	await process_frame


func test_grid() -> Array:
	var grid := []
	var items := root.get_node("ItemManager")
	for id in items.get_collection_entries():
		var scene = items.get_item_scene(id)
		if scene:
			grid.append({"id": id, "scene": scene.resource_path, "count": grid.size() % 3 + 1})
		if grid.size() == 48:
			break
	return grid


func scroll_inventory(hud: Node) -> void:
	await hover_at(Vector2(900, 200))
	hud.items_scroll.scroll_vertical = 10000
	await process_frame
	await process_frame
	var last = hud.items_container.get_child(-1)
	check(hud.items_scroll.scroll_vertical > 0 and hud.items_scroll.get_global_rect().encloses(last.get_global_rect()), "Last row reachable")
	check(last.icon.texture != null and last.count_label.text == "3", "Last stack visible")
	check(not hud._achievement_popup.visible, "Achievement leaves last row unobstructed")


func grid_screenshot(hud: Node, label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	# Isolate the HUD for pixel comparison. World animation differs by network latency.
	var background := ColorRect.new()
	background.color = Color("20192c")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.size = Vector2(1280, 720)
	hud.add_child(background)
	hud.move_child(background, 0)
	await RenderingServer.frame_post_draw
	screenshot(label)
	background.queue_free()


func give(pressed: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_G
	key.pressed = pressed
	Input.parse_input_event(key)


func screenshot(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png(OS.get_environment("APPDATA").path_join(label + ".png"))
