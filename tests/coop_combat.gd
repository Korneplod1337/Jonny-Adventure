extends "res://tests/coop_net.gd"
class_name CoopCombatTest

## Exercise the real starting room through the guest's input channel.
## The test wallet indicates the next input: 10=use once, 20=fire, 30=finish.
var max_sprites := 0
var max_gap := 0
var saw_damage := false


func _use_at(p: Node, pickup: Node) -> bool:
	var name_before := str(pickup.name)
	var id := pickup.get_instance_id()
	var count: int = p.inventory.items.size()
	p.global_position = pickup.global_position
	await physics_frame
	await physics_frame
	await physics_frame
	p._guest_coins = 10
	var ok := await until(func(): return not is_instance_id_valid(id) or p.inventory.items.size() > count, "Take " + name_before)
	p._guest_coins = 5
	if ok:
		await until(func(): return net.remote_pause, "Use acknowledged")
		await until(func(): return not net.remote_pause, "Ready after pickup")
	return ok


func _shoot(p: Node, label: String, seconds: float) -> bool:
	print("NET fire ", label, " ", p.shot_id, " @", Time.get_ticks_msec())
	p.global_position = p.get_combat_room().get_node("EnemyTest5").global_position + Vector2(-85, 15)
	p._guest_coins = 20
	if not await until(func(): return net.remote_aim != Vector2.ZERO, "Start " + label):
		return false
	var start := Time.get_ticks_msec()
	var peak := 0
	while Time.get_ticks_msec() - start < seconds * 1000:
		if not net.partner:
			check(false, "Disconnect during " + label)
			return false
		peak = maxi(peak, net.world.sprites.size())
		await process_frame
	p._guest_coins = 5
	print("NET peak ", peak, " sprites")
	return await until(func(): return net.remote_aim == Vector2.ZERO, "Stop " + label)


func _server() -> void:
	if not await until(func(): return net.ack > 0, "Guest ready"):
		return
	var p = party.members[1]
	p.invulnerable = true
	var room: Node = p.get_combat_room()
	check(room.scene_file_path.ends_with("start_room_0.tscn"), "Real start room")
	var math_first := "--math-first" in OS.get_cmdline_user_args()
	var fruits := room.find_children("StarFruit*", "", false, false)
	var circles := room.find_children("MathCircle*", "", false, false)
	check(fruits.size() == 10 and circles.size() == 11, "Scene stacks")
	for group in ([circles, fruits] if math_first else [fruits, circles]):
		var item = group[0]
		var label: String = item.item_id
		if not await _use_at(p, item):
			return
		if not await _shoot(p, label, 2.5):
			return
	check(p.inventory.items.size() == 2 and party.members[0].inventory.items.is_empty(), "Personal items")
	check(room.get_node("EnemyTest5").hit_count > 0, "Training target hit")
	if "--weapons" in OS.get_cmdline_user_args():
		for node_name in ["Pistol", "ShotGun2", "Equip_magic_bullet", "Sword_equip", "Nunchucks_equip",
				"Axe_equip", "CardWeapon_equip", "tome_of_fairy_tales_equip", "arid membrane_equip",
				"Solaris_equip", "JonnyShot", "Goblin Mask", "Boomerang", "MultRicochet",
				"Penetrating2", "SpaceTimeCircuit", "SawMask", "Special_weapon"]:
			if not await _use_at(p, room.get_node(node_name)):
				return
			if node_name == "SawMask" and not await until(func(): return p.saw_mask_active and not p.attack_locked, "Mask cutscene ends"):
				return
			if not await _shoot(p, node_name, 1.6):
				return
	else:
		for group in [fruits, circles]:
			for pickup in group:
				if is_instance_valid(pickup):
					pickup._on_interact(p)
		check(p.inventory.items[0].count + p.inventory.items[1].count == 21, "Full stacks")
		if not await _shoot(p, "10 StarFruit + 11 MathCircle", 9.0):
			return
		# Change floors with delayed waves still pending. Both pickups share the centre.
		var damage_before: int = p.damage_bonus
		var host_damage: int = party.members[0].damage_bonus
		p.global_position = room.get_node("Upgrade").global_position
		if not await until(func(): return current_scene.current_floor == 4 and not current_scene.floor_change_in_progress, "Guest floor skip"):
			return
		check(p.damage_bonus == damage_before + 2 and party.members[0].damage_bonus == host_damage, "Personal upgrade")
		check(p.get_combat_room() == party.members[0].get_combat_room(), "Party arrived together")
	p._guest_coins = 30
	if not await until(func(): return net.remote_pause, "Client finished"):
		return
	await create_timer(0.35).timeout
	net.leave()
	await scene_changed


func _client() -> void:
	if not await until(func(): return not current_scene.state.is_empty(), "First snapshot"):
		return
	var lines: Array = net.viewer.state.labels
	lines.append([null, "Legacy", Vector2.ZERO, 0, 0, "", 32, Color.WHITE, 0])
	net.viewer._update_labels()
	lines.pop_back()
	check(net.viewer.world_labels.get_child_count() == lines.size(), "Ignore missing label transform")
	var last := -1
	var prev := Time.get_ticks_msec()
	var seq := 0
	while is_instance_valid(net.viewer) and net.playing:
		var state: Dictionary = net.viewer.state
		if not state.is_empty() and state.seq != seq:
			seq = state.seq
			var now := Time.get_ticks_msec()
			max_gap = maxi(max_gap, now - prev)
			prev = now
			var command: int = state.members[1].coins
			max_sprites = maxi(max_sprites, state.sprites.size())
			if not saw_damage:
				for label in net.viewer.world_labels.get_children():
					if "Last hit" in label.text:
						saw_damage = true
						if DisplayServer.get_name() != "headless":
							await RenderingServer.frame_post_draw
						screenshot("damage")
						break
			if command != last:
				if last == 10:
					net.toggle_pause()
				if last == 20:
					Input.action_release("fire_right")
					check(state.members[1].state == 0, "Alive after shooting")
				last = command
				match command:
					10:
						net.action.rpc_id(1, "use")
						net.toggle_pause()
					20:
						print("NET guest firing ", seq, " ", net.viewer.hud.items_container.get_child_count(), " items")
						Input.action_press("fire_right")
					30:
						check(saw_damage, "Training damage displayed")
						if "--weapons" not in OS.get_cmdline_user_args():
							check(net.viewer.room.floor == 4, "Client arrived after floor skip")
						check(max_sprites > 0 and max_gap < 1500, "Continued receiving snapshots")
						print("NET max sprites ", max_sprites, " max frame gap ", max_gap, " ms")
						net.toggle_pause()
						await until(func(): return not net.playing, "Host exited")
						return
		await process_frame
	check(false, "Unexpected exit before last volley")
