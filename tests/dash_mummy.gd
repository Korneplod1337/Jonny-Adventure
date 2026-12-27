extends SceneTree

## Run with --headless --fixed-fps 60 --script res://tests/dash_mummy.gd
## and a temporary APPDATA directory named "jonny-dash-test".
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + label)


func _run() -> void:
	if "/jonny-dash-test/" not in OS.get_user_data_dir().replace("\\", "/"):
		quit(2)
		return
	root.get_node("DungeonManager").difficulty = "med"
	var actor = load("res://game/player/Jonny/Jonny.tscn").instantiate()
	actor.start_weapon = false
	root.add_child(actor)
	var mummy = load("res://game/enemy/2-st floor pyramid/Mummy.tscn").instantiate()
	root.add_child(mummy)
	# Keep the attack stationary, with the regular move_and_slide() running.
	mummy.active = true
	mummy._start_attack()
	mummy.sprite.pause()
	for distance in [90.0, 170.0]:
		actor.position = Vector2.ZERO
		mummy.position = Vector2(distance, 0)
		var start: Vector2 = mummy.position
		await physics_frame
		_check(actor.test_move(actor.global_transform, Vector2.RIGHT * distance), "Normal movement blocked")
		actor.now_move_direction = Vector2.RIGHT * actor.move_speed
		_check(actor.current_ability.activate(), "Dash activated")
		var max_push := 0.0
		for frame in 60:
			await physics_frame
			max_push = maxf(max_push, mummy.position.distance_to(start))
		print("Dash: mummy at ", distance, ", max push ", max_push, ", landing ", actor.position)
		_check(not actor.is_dashing and actor.position.x > distance, "Dash crosses mummy")
		_check(max_push < 0.01, "Mummy stays in place during Dash")
		_check(actor.test_move(actor.global_transform, start - actor.position), "Collision restored")

	# Without a navigation map, chase in a straight line toward a stationary player.
	actor.position = Vector2.ZERO
	mummy.position = Vector2(90, 0)
	mummy.use_pathfinding = false
	mummy._finish_attack()
	mummy._attack_cooldown_left = 2.0
	for frame in 60:
		await physics_frame
	_check(mummy.position.x < 60 and actor.position.is_zero_approx(), "Chase stops before pushing player")
	mummy.queue_free()
	actor.queue_free()
	await process_frame
	root.get_node("SoundManager").stop_all()
	print("Dash/mummy failures: ", failures)
	quit(1 if failures else 0)
