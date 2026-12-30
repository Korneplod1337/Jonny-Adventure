extends SceneTree

## --headless --fixed-fps 60 --script res://tests/equipment_synergies.gd
## Use an isolated APPDATA directory named jonny-equip-test.
var checks := 0
var failures := 0
var gear
var stats
var player
var room


class Arena extends Node2D:
	var extra_floor := {"took_damage": false}

	func record_actual_hp_loss() -> void:
		extra_floor.took_damage = true


class Probe extends Node:
	var slow := 0.0
	var fire := 0.0
	var push := 0.0
	var poison := 0.0

	func apply_slow(_m, duration, _attack):
		slow = duration

	func apply_fire(amount, _d, _hack, _dir, _attack):
		fire = amount

	func apply_knockback(_dir, force, _attack):
		push = force

	func apply_poison(amount, _attack):
		poison = amount


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func equip(id: String) -> void:
	var pickup = gear.get_equipment_scene(id).instantiate()
	if pickup.type in ["boots", "chest", "head"]:
		var before: String = player.get(pickup.type + "_id")
		if not before.is_empty():
			var old = gear.get_equipment_scene(before).instantiate()
			old.equipped_by = player
			old.effect_off()
			old.free()
	pickup.apply_equip(player)
	pickup.free()


func promote() -> void:
	var promo = load("res://game/objects/items/scripts/promotion.gd").new()
	promo.player = player
	promo.on_collected(null)
	promo.free()


func new_arena(character := "Jonny") -> void:
	if current_scene:
		current_scene.free()
	var arena := Arena.new()
	root.add_child(arena)
	current_scene = arena
	room = load("res://game/presets/RoomScript_enemy.gd").new()
	var tile := TileMapLayer.new()
	tile.name = "TileMapLayer"
	room.add_child(tile)
	arena.add_child(room)
	player = load("res://game/player/%s/%s.tscn" % [character, character]).instantiate()
	player.start_weapon = false
	player.start_ability = false
	arena.add_child(player)
	player.set_process(false)
	equip("Jonny_shot")
	player.set_room(room)


func _run() -> void:
	if "/jonny-equip-test/" not in OS.get_user_data_dir().replace("\\", "/"):
		quit(2)
		return
	root.get_node("DungeonManager").difficulty = "med"
	gear = root.get_node("EquipManager")
	stats = root.get_node("StatManager")
	var all = load("res://game/presets/1-st floor/standart/Room with all.tscn").instantiate()
	var catalog: Dictionary = gear.get_collection_entries()
	for id in ["One_Bullet_Cult", "Shatter_Scope", "Stillness_Rune", "Reverse_Trigger",
			"Glacial_Core", "Door_Sacraments", "Pacifist_Contract", "Still_Shield",
			"Rime_Boots", "War_Banner", "Curse_Gravity_Boots", "LongShadow", "AbsoluteZero"]:
		var matches := 0
		for child in all.get_children():
			if child.get("equip_id") == id:
				matches += 1
				check(child.equip_icon != null and child.get_node("Sprite2D").texture == child.equip_icon, id + " icon")
		check(matches == 1 and catalog.has(id), id + " in room and catalog")
	all.free()
	test_pools_and_unlocks()
	new_arena()
	test_stationary()
	new_arena()
	await test_ice()
	new_arena()
	test_trigger()
	new_arena()
	test_trigger_partial()
	new_arena()
	test_trigger_transition()
	for character in ["Jonny", "JonnyAlt", "JonnyttaAlt"]:
		new_arena(character)
		test_shotgun_burst(character)
	new_arena()
	test_solaris()
	new_arena()
	await test_cult()
	for variant in ["OblationShrine", "bloodShrine"]:
		new_arena()
		await test_shrine(variant)
	new_arena()
	await test_contract()
	new_arena()
	await test_contract_stack()
	new_arena()
	await test_contract_stack_cross()
	current_scene.queue_free()
	root.get_node("SoundManager").stop_all()
	await create_timer(3.2).timeout
	print("Equipment synergy checks: ", checks, ", failures: ", failures)
	quit(1 if failures else 0)


func test_pools_and_unlocks() -> void:
	var expected_tiers := {
		"Shatter_Scope": 1, "Rime_Boots": 1, "Glacial_Core": 1, "Door_Sacraments": 1, "Still_Shield": 1,
		"One_Bullet_Cult": 2, "Stillness_Rune": 2, "Pacifist_Contract": 2, "Curse_Gravity_Boots": 2,
		"AbsoluteZero": 2, "LongShadow": 2, "Reverse_Trigger": 3, "War_Banner": 3,
	}
	var expected_achievements := {
		"Pacifist_Contract": "fCasino", "One_Bullet_Cult": "fCasino",
		"Curse_Gravity_Boots": "fCasino", "Stillness_Rune": "fCasino",
		"Door_Sacraments": "long_distance", "War_Banner": "long_distance", "LongShadow": "long_distance",
		"Reverse_Trigger": "gamer",
		"Shatter_Scope": "killer", "Rime_Boots": "killer", "AbsoluteZero": "killer",
		"Still_Shield": "trader_minigames", "Glacial_Core": "unlock_arid_membrane",
	}
	for id in expected_tiers:
		var pools := ["treasure", "armory", "all"]
		if id in ["AbsoluteZero", "LongShadow"]:
			pools = ["treasure", "armory", "ability"]
		for pool_name in ["treasure", "armory", "ability", "all"]:
			var matches := 0
			for entry in gear.POOLS[pool_name]:
				if entry["id"] == id:
					matches += 1
					check(entry["tier"] == expected_tiers[id], "%s tier in %s" % [id, pool_name])
					check(entry["scene"] != null, "%s scene in %s" % [id, pool_name])
			check(matches == (1 if pool_name in pools else 0), "%s once in %s" % [id, pool_name])
		var registry = load("res://z_global_scripts/AchivementAndStatsRegistry.gd")
		var mapped_to: Array[String] = []
		for ach_id in registry.EQUIP_UNLOCKS:
			if id in registry.EQUIP_UNLOCKS[ach_id]:
				mapped_to.append(ach_id)
		check(mapped_to == [expected_achievements[id]], "%s achievement mapping" % id)
	var achievement_manager = root.get_node("AchievementManager")
	var achievement_ids: Array[String] = []
	for ach_id in expected_achievements.values():
		if ach_id not in achievement_ids:
			achievement_ids.append(ach_id)
	var original_unlocked := {}
	for ach_id in achievement_ids:
		original_unlocked[ach_id] = achievement_manager.achievements[ach_id]["unlocked"]
	for ach_id in achievement_ids:
		achievement_manager.achievements[ach_id]["unlocked"] = false
	gear.update_unlocks()
	for id in expected_tiers:
		for pool_name in ["treasure", "armory", "ability", "all"]:
			for entry in gear.POOLS[pool_name]:
				if entry["id"] == id:
					check(entry["weight"] == 0.0, "%s locked weight in %s" % [id, pool_name])
	for ach_id in achievement_ids:
		achievement_manager.achievements[ach_id]["unlocked"] = true
	gear.update_unlocks()
	for id in expected_tiers:
		for pool_name in ["treasure", "armory", "ability", "all"]:
			for entry in gear.POOLS[pool_name]:
				if entry["id"] == id:
					check(entry["weight"] == 10.0, "%s unlocked weight in %s" % [id, pool_name])
	for ach_id in achievement_ids:
		achievement_manager.achievements[ach_id]["unlocked"] = original_unlocked[ach_id]
	gear.update_unlocks()


func test_stationary() -> void:
	equip("Stillness_Rune")
	equip("Still_Shield")
	equip("War_Banner")
	player.hp_list.black = 0
	var runtime = player._combat_equip
	runtime.advance(player, 0.99)
	check(player.spread > 0.0, "no early rune")
	runtime.advance(player, 0.01)
	check(player.spread == 0.0 and stats.get_bonus(player, "damage_bonus") == 4, "rune at 1s")
	promote()
	runtime.advance(player, 1.0)
	check(stats.get_bonus(player, "magic_bonus") == 12 and stats.get_bonus(player, "luck_bonus") == 10, "banner at 2s")
	check(player.hp_list.black == 0, "no early shield")
	runtime.advance(player, 1.0)
	check(player.hp_list.black == 1, "shield at 3s")
	runtime.advance(player, 3.0)
	check(player.hp_list.black == 1, "shield cap")
	equip("Stillness_Rune")
	equip("War_Banner")
	runtime.advance(player, 0.1)
	check(stats.get_bonus(player, "magic_bonus") == 24 and stats.get_bonus(player, "damage_bonus") == 8, "promoted duplicates")
	equip("Shatter_Scope")
	equip("Rime_Boots")
	check(stats.get_bonus(player, "magic_bonus") == 12 and stats.get_bonus(player, "damage_bonus") == 4, "keep promoted bonuses after swap")
	equip("LongShadow")
	check(player.current_ability.try_activate() and player.current_ability._cd_time_total == 4, "shadow cooldown")
	check(stats.get_bonus(player, "range_bonus") == 8 and stats.get_bonus(player, "speed_bonus") == -8, "shadow")
	player.effects.advance(3.0)
	check(stats.get_bonus(player, "range_bonus") == 0 and player.spread == 0.0, "independent durations")
	equip("Fortify_Magic_Ability")
	player.current_ability._process(4.0)
	check(player.current_ability.try_activate() and player.current_ability._cd_time_total == 3.5, "fortified cooldown")
	check(stats.get_bonus(player, "range_bonus") == 12 and stats.get_bonus(player, "speed_bonus") == -6, "fortified shadow")
	equip("AbsoluteZero")
	check(stats.get_bonus(player, "speed_bonus") == 0, "unequip shadow")
	check(player.current_ability.try_activate() and player.current_ability._remaining == 5.0 \
		and player.current_ability._lifetime == 4.0 and player.current_ability._cd_time_total == 8, "fortified ice")
	player.now_move_direction = Vector2.RIGHT * 90
	runtime.advance(player, 0.1)
	check(player.spread > 0.0 and stats.get_bonus(player, "damage_bonus") == 0 and stats.get_bonus(player, "magic_bonus") == 0, "movement removes both")
	equip("Curse_Gravity_Boots")
	player._process(1.0 / 60)
	check(player.velocity.length() > 20.0, "forced movement")
	player.now_move_direction = Vector2.ZERO
	runtime.advance(player, 4.0)
	check(player.spread > 0.0, "wall cannot enable stillness while cursed")
	var shot = player._spawn_weapon_shot(Vector2.RIGHT, false)
	check(shot.ricochet == 2, "two ricochets")
	equip("Rime_Boots")
	check(player._spawn_weapon_shot(Vector2.RIGHT, false).ricochet == 0, "remove ricochets")


func test_ice() -> void:
	equip("Glacial_Core")
	equip("Shatter_Scope")
	equip("Rime_Boots")
	equip("AbsoluteZero")
	promote()
	check(stats.get_bonus(player, "magic_bonus") == 5, "promoted core")
	player.base_magic = 0.0
	player.magic_level = 1.0
	var attack = player.begin_weapon_attack()
	var probe := Probe.new()
	for kind in ["ice", "fire", "knockback", "poison"]:
		var enchant = load("res://game/objects/Equipment/_enchantments/%s_enchantment.gd" % kind).new()
		enchant.apply_on_hit(probe, Vector2.RIGHT, 0, Vector2.ZERO, attack)
	check(is_equal_approx(probe.slow, 3.0) and is_equal_approx(probe.fire, 12.0) \
		and is_equal_approx(probe.push, 48.0) and is_equal_approx(probe.poison, 18.0), "four enchantment bonuses")
	probe.free()
	var lightning = load("res://game/objects/Equipment/_enchantments/lightning_enchantment.gd").new()
	check(is_equal_approx(lightning.get_damage(player), 110) and is_equal_approx(lightning.get_proc_chance(player), 0.3), "lightning")
	var enemies := []
	for x in [0, 199, 201, 800, 900]:
		var enemy = load("res://game/enemy/1-st floor basement/Spider_small.tscn").instantiate()
		enemy.position = Vector2(x, 12)
		room.add_child(enemy)
		enemies.append(enemy)
	var shot = player._spawn_weapon_shot(Vector2.RIGHT, false)
	player.crit_chance_bonus = -1.0
	var base: float = shot._get_final_damage(enemies[0])
	var ability = player.current_ability
	check(ability.try_activate() and ability._cd_time_total == 12 and ability._remaining == 4 and ability._lifetime == 3, "ice cooldown")
	ability._mist._physics_process(0.1)
	check(is_equal_approx(enemies[0].move_speed, enemies[0].base_move_speed * 0.9), "level one ice")
	var critical: float = shot._get_final_damage(enemies[0])
	check(critical > base and shot.crit_sprite == 0, "ice + scope")
	var scope = load("res://game/objects/Equipment/head/shatter_scope.gd")
	check(is_equal_approx(critical * scope.splash_multiplier(shot, enemies[1]), base), "normal splash on unenchanted neighbor")
	shot._get_final_damage(enemies[1])
	check(is_equal_approx(base * scope.splash_multiplier(shot, enemies[0]), critical), "critical splash on enchanted neighbor")
	enemies[0].hit_from_weapon(100000.0, true, attack)
	check("freeze" in enemies[1].active_effects and is_equal_approx(enemies[1].move_speed, enemies[1].base_move_speed * 0.8), "level two ice on kill")
	check("freeze" not in enemies[2].active_effects, "rime bounds")
	ability._mist.deposit(enemies[1].global_position)
	ability._mist._physics_process(0.1)
	check(is_equal_approx(enemies[1].move_speed, enemies[1].base_move_speed * 0.8), "mist preserves stronger ice")
	equip("Rime_Boots")
	var chain = load("res://game/objects/Equipment/_enchantments/lightning_chain.tscn").instantiate()
	room.add_child(chain)
	chain._weapon_attack = attack
	chain._damage = 100000.0
	chain._deal_damage(enemies[3])
	check(enemies[3].is_dead and is_equal_approx(enemies[4].move_speed, enemies[4].base_move_speed * 0.7), "lethal lightning + promoted rime III")
	player.base_magic = 4.0
	var boots = load("res://game/objects/Equipment/boots/rime_boots.gd")
	check(boots.radius(player) == 600.0, "rime max magic")
	enemies[4].apply_slow(0.7, 1.0, attack)
	check(enemies[4].move_speed == 0.0, "ice at max magic never reverses movement")
	ability._mist._physics_process(3.0)
	check(ability._mist.is_queued_for_deletion(), "mist expires")
	# Keep targets until their flash, lightning and slow timers finish.
	room.process_mode = Node.PROCESS_MODE_DISABLED
	ability.set_process(false)
	shot.queue_free()
	await create_timer(3.1).timeout
	check("freeze" not in enemies[1].active_effects and enemies[1].move_speed == enemies[1].base_move_speed, "ice expires and restores speed")


func test_trigger() -> void:
	var interval: float = player.fire_rate
	equip("Reverse_Trigger")
	check(is_equal_approx(player.fire_rate, interval / 1.2), "true 20% fire rate")
	player.shot_direction = Vector2.RIGHT
	player.shooting = true
	var before: int = current_scene.get_child_count()
	for i in 4:
		player._process_attacks(0.75)
		check(player.head_sprite.frame == i + 1, "charge stage %d" % (i + 1))
	player._process_attacks(1.0)
	check(current_scene.get_child_count() == before and player.trigger.charge == 3.0, "charge cap and no premature shot")
	player.shooting = false
	player._process_attacks(0.01)
	var count: int = player.trigger.burst
	check(count >= 2 and current_scene.get_child_count() == before + 1, "first shot on release")
	player.shooting = true
	for step in range(1, 51):
		player._process_attacks(0.01)
		check(current_scene.get_child_count() == before + 1 + floori(step * (count - 1) / 50.0 + 0.000001), "burst step %d" % step)
	player._process_attacks(0.1)
	check(is_equal_approx(player.trigger.charge, 0.1), "held input charges after lock")
	promote()
	equip("Shatter_Scope")
	player._process_attacks(1.0)
	check(player.head_sprite.frame == 0 and player.trigger.charge > 1, "promotion keeps gauge with another helmet")


func test_trigger_partial() -> void:
	equip("Reverse_Trigger")
	player.shot_direction = Vector2.RIGHT
	player.shooting = true
	player._process_attacks(1.0)
	player.shooting = false
	player._process_attacks(0.01)
	check(player.trigger.burst >= 1 and player.trigger.partial, "partial charge fires a shorter burst")
	player._process_attacks(0.5)
	var after_burst: int = current_scene.get_child_count()
	check(player.trigger.burst == 0 and is_equal_approx(player.trigger.recovery, 0.2)
			and player.trigger.charge == 0.0, "partial shot adds 0.2s delay")
	player.shooting = true
	player._process_attacks(0.19)
	check(is_equal_approx(player.trigger.recovery, 0.01) and player.trigger.charge == 0.0,
			"delay blocks next charge")
	check(current_scene.get_child_count() == after_burst, "no shots during partial-shot delay")
	player._process_attacks(0.02)
	check(player.trigger.recovery == 0.0 and is_equal_approx(player.trigger.charge, 0.01),
			"next charge starts after 0.2s")
	check(current_scene.get_child_count() == after_burst, "delay causes no direct damage")


func test_trigger_transition() -> void:
	equip("Reverse_Trigger")
	player.shot_direction = Vector2.RIGHT
	player.shooting = true
	player._process_attacks(1.0)
	check(is_equal_approx(player.trigger.charge, 1.0) and is_instance_valid(player.trigger.display),
			"charge before room change")
	var before: int = current_scene.get_child_count()
	player.set_room(null)
	player.set_room(room)
	check(is_equal_approx(player.trigger.charge, 1.0) and player.trigger.burst == 0
			and is_instance_valid(player.trigger.display), "charge survives room change")
	player._process_attacks(1.0)
	check(is_equal_approx(player.trigger.charge, 2.0), "held charge continues after room change")
	player.set_movement_locked(true)
	player._process_attacks(0.5)
	check(is_equal_approx(player.trigger.charge, 2.5) and current_scene.get_child_count() == before,
			"held charge continues during floor lock without firing")
	player.set_movement_locked(false)
	player.shooting = false
	player._process_attacks(0.01)
	check(player.trigger.burst > 0 and current_scene.get_child_count() > before,
			"release fires in the new room after carried charge")
	var carried: int = player.trigger.burst
	check(carried >= 2, "carried partial charge keeps stored shots")


func test_shotgun_burst(character: String) -> void:
	equip("ShotGun")
	equip("Double_Shots")
	equip("Reverse_Trigger")
	var expected: int = {"Jonny": 6, "JonnyAlt": 12, "JonnyttaAlt": 18}[character]
	var before: int = current_scene.get_child_count()
	player.shot_direction = Vector2.RIGHT
	player.shooting = true
	player._process_attacks(0.01)
	player.shooting = false
	player._process_attacks(0.01)
	check(player.trigger.burst == expected, character + " charged shotgun + double shots")
	for i in expected:
		if i > 0:
			player._process_attacks(0.5 / (expected - 1))
		check(current_scene.get_child_count() == before + i + 1, character + " single pellet %d" % i)
	check(player.trigger.burst == 0, character + " ends at 0.5s")


func test_solaris() -> void:
	equip("Solaris")
	equip("Reverse_Trigger")
	equip("Double_Shots")
	var aura = load("res://game/objects/Equipment/Weapon/scene/solaris.gd").ensure_for_player(player)
	player.shooting = true
	player.shot_direction = Vector2.LEFT
	player._process_attacks(0.01)
	aura._physics_process(1.0)
	check(not player._room_shot_taken, "Solaris pauses while charging")
	player.shooting = false
	player._process_attacks(0.01)
	check(player._room_shot_taken and player.trigger.burst == 2, "Solaris release includes double shot")
	player._process_attacks(0.5)
	promote()
	equip("One_Bullet_Cult")
	aura._physics_process(1.0)
	player.shooting = true
	player._process_attacks(3.0)
	player.shooting = false
	player._process_attacks(0.01)
	check(not aura.visible and player.cult.occupied() and player.cult.bullet.speed > 0, "Solaris + promoted trigger + cult")


func test_cult() -> void:
	equip("ShotGun")
	equip("One_Bullet_Cult")
	equip("Double_Shots")
	equip("Piercing_Shots")
	var before: int = current_scene.get_child_count()
	var orb = player._spawn_weapon_shot(Vector2.RIGHT, true)
	check(player._spawn_weapon_shot(Vector2.UP, true) == null, "one bullet")
	var board = load("res://game/enemy/base/dartboard.tscn").instantiate()
	board.position = Vector2(700, 0)
	room.add_child(board)
	player.crit_chance_bonus = -1.0
	orb._resolve_collision(board)
	var damage: float = board.damage_last_hit
	orb._resolve_collision(board)
	check(is_equal_approx(board.damage_last_hit, damage + 5.0), "cult growth")
	await create_timer(0.3).timeout
	check(current_scene.get_child_count() == before + 1 and not orb.exploded, "cult suppresses pellets and repeats")
	var wall := StaticBody2D.new()
	wall.collision_layer = 16
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(4, 400)
	wall.add_child(shape)
	wall.position = Vector2(100, 0)
	room.add_child(wall)
	orb.position = Vector2(60, 0)
	orb.direction = Vector2.RIGHT
	orb._straight_time = 1.0
	for i in 20:
		await physics_frame
		if orb.direction.x < 0:
			break
	check(orb.direction.x < 0 and orb.position.x < 100 and not orb.exploded, "cult bounces off wall even with piercing")
	player.set_room(null)
	check(orb.is_queued_for_deletion() and not player.cult.occupied(), "room exit destroys orb")
	player.set_room(room)
	equip("Sword")
	orb = player._spawn_weapon_shot(Vector2.RIGHT, true)
	check(orb.speed > 0.0, "melee cult projectile moves")
	equip("Shatter_Scope")
	check(orb.is_queued_for_deletion(), "unequip cult")


func test_shrine(variant: String) -> void:
	equip("Door_Sacraments")
	promote()
	room.add_child(load("res://game/enemy/base/dartboard.tscn").instantiate())
	await process_frame
	await process_frame
	var shrine = load("res://game/presets/shrines/%s.tscn" % variant).instantiate()
	room.add_child(shrine)
	if variant == "OblationShrine":
		shrine.coin_cost = 2
		player.change_coins(2)
		shrine._on_interact(player)
		check(not room._room_clear_emitted, "partial donation keeps doors locked")
	shrine._on_interact(player)
	check(room._room_clear_emitted and room.enemy_count > 0, variant + " promoted door sacraments")
	await create_timer(0.55).timeout


func test_contract() -> void:
	var contract = load("res://game/objects/Equipment/Chest/pacifist_contract.gd")
	check(contract.wait_time(1) == 6.0 and contract.wait_time(2) == 4.0, "contract wait timer")
	equip("Pacifist_Contract")
	equip("Reverse_Trigger")
	player.set_room(null)
	player.set_room(room)
	var timer: Node2D = player.contract.indicator
	check(player.contract.active and is_instance_valid(timer), "single contract starts timer")
	var fill: Polygon2D = timer.get_node_or_null("Fill") as Polygon2D
	var rim: Line2D = timer.get_node_or_null("Rim") as Line2D
	check(timer.get_node_or_null("Disc") is Polygon2D and fill != null and rim != null, "circular indicator parts")
	check(timer.position == Vector2(0, -55) and is_equal_approx(timer.modulate.a, 0.6) and rim.points[0].length() < 9.6,
			"smaller translucent mark just above head")
	check(timer.find_children("*", "Label", true, false).is_empty() and not fill.visible, "no countdown numbers before advancing")
	var initial_polygon: PackedVector2Array = fill.polygon
	player.shooting = true
	player.shot_direction = Vector2.LEFT
	player._process_attacks(1.0)
	player.contract.advance(1.0)
	check(player.contract.active and fill.visible and fill.polygon != initial_polygon, "clock fills while charging")
	check(is_equal_approx(player.contract.elapsed, 1.0), "charging advances timer")
	player.shooting = false
	player._process_attacks(0.01)
	check(player.contract.indicator == null and not player.contract.active, "early shot fails contract")
	check(is_instance_valid(timer) and fill.color == Color("8e1828") and is_equal_approx(timer.modulate.a, 0.6),
			"failure turns dark red and stays translucent")
	timer._process(0.05)
	check(is_instance_valid(timer) and absf(timer.position.x) > 0.1, "failure vibrates")
	check(player.contract.consume(player) == 0 and player.get_node_or_null("PacifistBurn") == null, "failed contract gives no reward or burn")
	var board = load("res://game/enemy/base/dartboard.tscn").instantiate()
	board.position = Vector2(4000, 4000)
	room.add_child(board)
	await create_timer(0.65).timeout
	check(not is_instance_valid(timer), "failed indicator disappears")
	player.set_room(null)
	player.set_room(room)
	timer = player.contract.indicator
	check(player.contract.active and is_instance_valid(timer), "new contract timer")
	fill = timer.get_node("Fill") as Polygon2D
	rim = timer.get_node("Rim") as Line2D
	player.contract.advance(3.0)
	check(player.contract.active and fill.visible and fill.polygon != initial_polygon, "clock fills by duration")
	player.contract.advance(3.0)
	check(player.contract.active and player.contract.completed and is_equal_approx(player.contract.elapsed, 6.0),
			"contract completes in 6 seconds")
	check(player.contract.indicator == null and fill.color == Color("ffe98a") and rim.default_color == Color("ffd45c"),
			"success flashes brighter gold")
	player.begin_weapon_attack()
	check(player.contract.active, "shot after deadline keeps contract")
	await create_timer(0.55).timeout
	check(not is_instance_valid(timer) and player.contract.active, "successful timer disappears but trial stays armed")
	for scene in [room.CHEST_SMALL, room.CHEST_BIG, room.CHEST_WEAPON, room.CHEST_TREASURE]:
		check(scene.can_instantiate(), "valid room reward: " + scene.resource_path)
	check(contract.upgrade(room, room.CHEST_WEAPON, 1) == room.CHEST_TREASURE, "flawless weapon chest")
	current_scene.extra_floor.took_damage = true
	check(contract.upgrade(room, room.CHEST_SMALL, 1) == room.CHEST_BIG, "small to big")
	check(contract.upgrade(room, room.CHEST_SMALL, 2) == room.CHEST_BIG, "one step even with extra count")
	check(contract.upgrade(room, room.CHEST_WEAPON, 1) == room.CHEST_WEAPON, "weapon chest on damaged floor")
	check(contract.upgrade(room, room.CHEST_BIG, 1) == room.CHEST_TREASURE, "big to treasure")
	check(contract.upgrade(room, room.CHEST_SMALL, 0) == room.CHEST_SMALL, "no upgrade on fail")
	current_scene.extra_floor.took_damage = false
	promote()
	equip("Door_Sacraments")
	var door = load("res://game/presets/doors/door.tscn").instantiate()
	room.add_child(door)
	await process_frame
	await process_frame
	var shrine = load("res://game/presets/shrines/shrine.tscn").instantiate()
	room.add_child(shrine)
	shrine.finalize_spawn(false)
	player.change_coins(10)
	shrine._on_interact(player)
	check(room._room_clear_emitted and room.enemy_count > 0 and door.visible, "shrine opens occupied room")
	check(player.contract.indicator == null and not player.contract.active, "contract consumed on shrine clear")
	var burn: Node2D = player.get_node_or_null("PacifistBurn") as Node2D
	check(is_instance_valid(burn) and burn.scale.x < 0.5 and burn.position == Vector2(0, -55),
			"cleared room starts new burn indicator above head")
	room.show_doors()
	await process_frame
	await process_frame
	var chests := 0
	for node in room.get_children():
		if node.scene_file_path == room.CHEST_TREASURE.resource_path:
			chests += 1
	check(chests == 1, "exactly one upgraded reward")
	check(is_instance_valid(burn) and burn.scale.x > 0.3, "burn indicator lights up")
	await create_timer(0.24).timeout
	check(is_instance_valid(burn) and burn.scale.x > 0.6 and burn.modulate.a > 0.3 and burn.modulate.a <= 0.61,
			"burn indicator visible but translucent before fading")
	await create_timer(0.55).timeout
	check(not is_instance_valid(burn), "contract burn completes")


func test_contract_stack() -> void:
	var contract = load("res://game/objects/Equipment/Chest/pacifist_contract.gd")
	equip("Pacifist_Contract")
	player.set_room(null)
	player.set_room(room)
	player.contract.advance(2.0)
	check(player.contract.active and is_equal_approx(player.contract.duration, 6.0), "single contract starts at six seconds")
	promote()
	equip("Pacifist_Contract")
	check(player.equipment_copies("Pacifist_Contract") == 2 and player.contract.active, "promoted plus worn contract")
	current_scene.extra_floor.took_damage = true
	player.contract.advance(0.01)
	check(is_equal_approx(player.contract.duration, 4.0) and player.contract.active and player.contract.elapsed < 4.0,
			"second copy shortens wait live")
	equip("Still_Shield")
	player.contract.advance(0.01)
	check(is_equal_approx(player.contract.duration, 6.0) and player.contract.active, "losing duplicate restores six seconds")
	equip("Pacifist_Contract")
	player.contract.advance(0.01)
	check(is_equal_approx(player.contract.duration, 4.0) and player.contract.active, "double contract waits four seconds")
	check(player.find_children("PacifistTimer", "", true, false).size() == 1, "double contract has one timer")
	var timer = player.contract.indicator
	var fill: Polygon2D = timer.get_node("Fill") as Polygon2D
	player.contract.advance(1.96)
	check(player.contract.active and is_instance_valid(timer) and fill.color != Color("ffe98a"),
			"double contract does not finish early")
	player.contract.advance(0.01)
	check(player.contract.active and is_equal_approx(player.contract.elapsed, 4.0), "double contract completes in four seconds")
	check(contract.settle(room) == 1, "double contract yields one upgrade step")
	check(contract.upgrade(room, room.CHEST_SMALL, 1) == room.CHEST_BIG, "double contract upgrades small to big only")
	check(contract.upgrade(room, room.CHEST_SMALL, 2) == room.CHEST_BIG, "double contract cannot skip to treasure")
	check(player.get_node_or_null("PacifistBurn") != null, "double contract burns once")
	await create_timer(0.8).timeout


func test_contract_stack_cross() -> void:
	var contract = load("res://game/objects/Equipment/Chest/pacifist_contract.gd")
	equip("Pacifist_Contract")
	player.set_room(null)
	player.set_room(room)
	player.contract.advance(4.5)
	check(player.contract.active and not player.contract.completed, "single contract still waiting after 4.5 seconds")
	promote()
	check(player.contract.active and not player.contract.completed, "promotion alone keeps six-second wait")
	equip("Pacifist_Contract")
	player.contract.advance(0.001)
	check(player.contract.active and player.contract.completed and is_equal_approx(player.contract.elapsed, 4.0),
			"second copy completes already elapsed trial")
	check(player.contract.indicator == null, "live-reduced contract flashes success")
	check(contract.settle(room) == 1, "live-reduced double contract gives one step")
	await create_timer(0.8).timeout
