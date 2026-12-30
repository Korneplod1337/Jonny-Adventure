extends SceneTree

## Run with --headless --max-fps 60 --script res://tests/shot_wall_spawn.gd
## and a temporary APPDATA directory named "jonny-shot-test".
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)


func _run() -> void:
	if "/jonny-shot-test/" not in OS.get_user_data_dir().replace("\\", "/"):
		quit(2)
		return
	root.get_node("DungeonManager").difficulty = "med"
	var room := Node2D.new()
	room.position = Vector2(10000, 20000)
	root.add_child(room)
	current_scene = room
	var player = load("res://game/player/Jonny/Jonny.tscn").instantiate()
	player.start_weapon = false
	room.add_child(player)
	player.Surestrike = true
	player.shot_scene = load("res://game/objects/Equipment/Weapon/scene/JonnyShot.tscn")

	var wall := StaticBody2D.new()
	wall.collision_layer = 1 << 4
	var collider := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(600, 40)
	collider.shape = rect
	wall.add_child(collider)
	room.add_child(wall)
	await physics_frame
	player.position = Vector2(0, 100)
	player.move_and_collide(Vector2.UP * 100)
	await process_frame
	var muzzle: Vector2 = player.global_position + Vector2.UP * 15
	var right = player._spawn_weapon_shot(Vector2.RIGHT, false)
	var down = player._spawn_weapon_shot(Vector2.DOWN, false)
	var up = player._spawn_weapon_shot(Vector2.UP, false)
	var attack = player.begin_weapon_attack()
	attack.size_multiplier = 2.0
	var large = player._spawn_weapon_shot(Vector2.LEFT, false, 0.0, null, attack)
	_check(right.global_position.y > muzzle.y and right.global_position.y < muzzle.y + 4.0,
			"Only move the shot enough to clear the wall")
	_check(large.global_position.y > right.global_position.y, "Account for attack size")
	player.chest_id = "Piercing_Shots"
	var piercing = player._spawn_weapon_shot(Vector2.UP, false)
	_check(piercing.global_position.is_equal_approx(muzzle), "Keep piercing origin")
	player.chest_id = ""
	var tear_scene: PackedScene = player.shot_scene
	player.shot_scene = load("res://game/objects/Equipment/Weapon/scene/ShotGunBullet.tscn")
	var shotgun = player._spawn_weapon_shot(Vector2.RIGHT, false)
	player.shot_scene = tear_scene
	for frame in 8:
		await physics_frame
	_check(not right.exploded and right.global_position.x > muzzle.x, "Shoot along wall")
	_check(not down.exploded and down.global_position.y > muzzle.y, "Shoot away from wall")
	_check(up.exploded, "Wall still blocks upward shots")
	_check(not large.exploded and large.global_position.x < muzzle.x, "Large shot clears wall")
	_check(not piercing.exploded and piercing.global_position.y < muzzle.y, "Piercing still works")
	var pellets := 0
	for node in room.get_children():
		if node.scene_file_path == shotgun.scene_file_path and not node.exploded:
			pellets += 1
	_check(pellets == 3, "All three shotgun pellets clear the wall")

	player.position.y += 100
	var clear = player._spawn_weapon_shot(Vector2.RIGHT, false)
	_check(clear.global_position.is_equal_approx(player.global_position + Vector2.UP * 15),
			"Keep normal origin in open space")
	player.size_bonus_percent = -60
	await physics_frame
	player.move_and_collide(Vector2.UP * 150)
	await process_frame
	var small = player._spawn_weapon_shot(Vector2.RIGHT, false)
	for frame in 6:
		await physics_frame
	_check(not small.exploded and small.global_position.x > player.global_position.x,
			"Small player can shoot along the wall")

	wall.collision_layer = 1 << 5
	await physics_frame
	var blocked = player._spawn_weapon_shot(Vector2.RIGHT, false)
	_check(blocked.global_position.is_equal_approx(player.global_position + Vector2.UP * 15),
			"Leave layer 6 obstacles alone")
	room.queue_free()
	root.get_node("SoundManager").stop_all()
	await create_timer(0.1).timeout
	print("Shot wall spawn failures: ", failures)
	quit(1 if failures else 0)
