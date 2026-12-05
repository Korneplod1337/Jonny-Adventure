extends Node

signal finished(won: bool)
signal victory_started(duration: float)

enum Mode { EASY, SHORT, FULL }
enum Phase { GREEN, RED, BLUE, ORANGE, PREPARE, BOSS_ONE, BOSS_TWO, BOSS_THREE, VICTORY }

const EASY_LENGTHS := [25.0]
const SHORT_LENGTHS := [15.0, 15.0, 15.0]
const FULL_LENGTHS := [10.0, 15.0, 20.0, 25.0, 7.0, 14.0, 10.0, 4.0, 5.0]
const PHASE_COLORS := [
	Color(0.15, 0.9, 0.6), Color(0.8, 0.5, 0.5), Color(0.2, 0.84, 0.88),
	Color(0.96, 0.59, 0.25), Color(0.9, 0.6, 0.6),
]
const NORMAL_INTERVALS := [0.6, 0.42, 0.35]
const FULL_INTERVALS := [0.56, 0.40, 0.33]
const NORMAL_SPEEDS := [Vector2(100, 200), Vector2(350, 425), Vector2(200, 250)]
const FULL_SPEEDS := [Vector2(95, 210), Vector2(340, 425), Vector2(195, 260)]
const WAVE_DIRECTIONS := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
const WAVE_LANE_WIDTH := 72.0
const WAVE_WARNING_TIME := 0.8
const WAVE_PERIOD := 2.0
const WAVE_SPEED := 350.0
const SHORT_VICTORY_TIME := 2.0
const DEFEAT_TIME := 2.0

@export var mob_scene: PackedScene
@export var heal_scene: PackedScene

@onready var player = $Player
@onready var hud = $HUD
@onready var warning: Node2D = $WaveWarning

var _mode := Mode.FULL
var _phase := -1
var _phase_lengths: Array = FULL_LENGTHS
var _phase_time := 0.0
var _elapsed := 0.0
var _lives := 0
var _active := false
var _result_pending := false
var _won := false
var _result_time := 0.0
var _next_mob := 0.0
var _heal_at := INF
var _wave_direction := Vector2.ZERO
var _wave_side := 0
var _wave_gap := 0
var _wave_lanes := 0
var _wave_at := 0.0
var _wave_warn_at := 0.0
var _color_tween: Tween
var _victory_tween: Tween
var _victory_duration := 0.0


func _ready() -> void:
	warning.draw.connect(_draw_wave_warning)
	set_physics_process(false)


func start_run(mode: Mode) -> void:
	_mode = mode
	_phase = -1
	match mode:
		Mode.EASY: _phase_lengths = EASY_LENGTHS
		Mode.SHORT: _phase_lengths = SHORT_LENGTHS
		Mode.FULL: _phase_lengths = FULL_LENGTHS

	_elapsed = 0.0
	_result_pending = false
	_won = false
	_active = true
	_lives = 1
	$winSound.stop()
	$deathSound.stop()
	$boss_music.stop()
	$damage.stop()
	_reset_victory_visuals()
	_hide_boss()
	_clear_creatures()
	_clear_wave_warning()
	_set_color(PHASE_COLORS[Phase.GREEN], 0.0)
	hud.hide_message()
	hud.update_score(0)
	player.start($StartPosition.position)
	player.set_extra_lives(0)
	$music.play()
	_advance_phase()
	set_physics_process(true)


func cancel_run() -> void:
	if not (_active or _result_pending):
		return
	_return_result()


func _physics_process(delta: float) -> void:
	if _result_pending:
		_result_time -= delta
		if _won and _mode == Mode.FULL:
			_elapsed += delta
			hud.update_score(roundi(_elapsed))
			$Fireworks.update_time(_victory_duration - maxf(_result_time, 0.0))
		if _result_time <= 0.00001:
			_return_result()
		return
	if not _active:
		return

	_phase_time += delta
	_elapsed += delta
	hud.update_score(int(_elapsed + 0.00001))
	if _phase_time + 0.00001 >= _phase_lengths[_phase]:
		var carry: float = maxf(0.0, _phase_time - _phase_lengths[_phase])
		_advance_phase()
		if not _active:
			return
		_phase_time = carry

	if _phase == Phase.ORANGE:
		_update_wave()
	elif _phase == Phase.PREPARE and _phase_time >= _phase_lengths[_phase] - 2.0:
		$boss.show()
	elif _phase_time + 0.00001 >= _next_mob:
		var is_boss := _phase >= Phase.BOSS_ONE
		_spawn_random_mob(is_boss)
		_next_mob += _mob_interval()
	if _phase_time + 0.00001 >= _heal_at:
		_spawn_heal(_phase >= Phase.BOSS_ONE)
		_heal_at = INF


func _advance_phase() -> void:
	var previous_heal_at := _heal_at
	_phase += 1
	_phase_time = 0.0
	_next_mob = INF
	_heal_at = INF
	_clear_wave_warning()
	if _phase == _phase_lengths.size():
		_show_victory(SHORT_VICTORY_TIME)
		return

	match _phase:
		Phase.GREEN, Phase.RED, Phase.BLUE:
			_set_color(PHASE_COLORS[_phase], 1.0)
			_next_mob = _mob_interval()
			if _mode == Mode.EASY:
				_heal_at = randf_range(1.0, 14.0)
			elif _mode == Mode.FULL or _phase != Phase.BLUE:
				_heal_at = randf_range(1.0, _phase_lengths[_phase] - 3.0)
		Phase.ORANGE:
			_set_color(PHASE_COLORS[_phase], 1.0)
			_wave_side = randi_range(0, WAVE_DIRECTIONS.size() - 1)
			_wave_warn_at = 0.65
		Phase.PREPARE:
			$music.stop()
			$boss/AnimatedSprite2D.frame = 0
			_set_color(PHASE_COLORS[_phase], 4.0)
		Phase.BOSS_ONE, Phase.BOSS_TWO, Phase.BOSS_THREE:
			if _phase == Phase.BOSS_ONE:
				$boss.show()
				$boss/CollisionPolygon2D.set_deferred("disabled", false)
				$boss_music.play()
				var boss_duration: float = _phase_lengths[Phase.BOSS_ONE] \
					+ _phase_lengths[Phase.BOSS_TWO] + _phase_lengths[Phase.BOSS_THREE]
				_heal_at = randf_range(2.0, boss_duration - 3.0)
			else:
				# Carry the one scheduled spawn across stages. INF means it already spawned.
				_heal_at = previous_heal_at - _phase_lengths[_phase - 1]
			$boss/AnimatedSprite2D.frame = _phase - Phase.BOSS_ONE
			_next_mob = _mob_interval()
		Phase.VICTORY:
			_show_victory(_phase_lengths[_phase])


func _mob_interval() -> float:
	if _phase >= Phase.BOSS_ONE:
		return 0.38
	if _mode == Mode.FULL:
		return FULL_INTERVALS[_phase]
	return NORMAL_INTERVALS[_phase]


func _spawn_random_mob(is_boss: bool) -> void:
	var location := _random_spawn_location(is_boss)
	var direction := location.global_rotation + PI / 2.0
	var speeds := Vector2(268.0, 347.0)
	if not is_boss:
		direction += randf_range(-PI / 4.0, PI / 4.0)
		speeds = FULL_SPEEDS[_phase] if _mode == Mode.FULL else NORMAL_SPEEDS[_phase]
		if _mode == Mode.EASY:
			speeds *= 0.9
	_spawn(mob_scene, location.global_position, Vector2.from_angle(direction),
		randf_range(speeds.x, speeds.y))


func _spawn_heal(is_boss: bool) -> void:
	var location := _random_spawn_location(is_boss)
	var size := get_viewport().get_visible_rect().size
	var target := size * Vector2(randf_range(0.35, 0.65), randf_range(0.48, 0.70))
	var speed := 180.0 if _mode == Mode.EASY else 200.0
	_spawn(heal_scene, location.global_position, location.global_position.direction_to(target), speed)


func _random_spawn_location(is_boss: bool) -> PathFollow2D:
	var location: PathFollow2D
	if is_boss:
		location = $bossPath/bossSpawnLocations
		location.progress_ratio = randf_range(0.05, 0.95)
	else:
		location = $mobPath/mobSpawnLocations
		location.progress_ratio = randf()
	return location


func _spawn(scene: PackedScene, origin: Vector2, direction: Vector2, speed: float) -> void:
	var creature := scene.instantiate() as RigidBody2D
	creature.position = origin
	creature.rotation = direction.angle()
	creature.linear_velocity = direction * speed
	$Creatures.add_child(creature)


func _update_wave() -> void:
	var size := get_viewport().get_visible_rect().size
	if _wave_direction == Vector2.ZERO and _phase_time >= _wave_warn_at:
		_wave_direction = WAVE_DIRECTIONS[_wave_side]
		_wave_side = (_wave_side + 1) % WAVE_DIRECTIONS.size()
		var edge_length := size.y if _wave_direction.x != 0.0 else size.x
		_wave_lanes = maxi(4, roundi(edge_length / WAVE_LANE_WIDTH))
		_wave_gap = randi_range(1, _wave_lanes - 3)
		_wave_at = _wave_warn_at + WAVE_WARNING_TIME
		warning.queue_redraw()

	if _wave_direction != Vector2.ZERO and _phase_time >= _wave_at:
		for lane in range(_wave_lanes):
			if lane != _wave_gap and lane != _wave_gap + 1:
				_spawn(mob_scene, _wave_lane_position(size, lane, -46.0), _wave_direction, WAVE_SPEED)
		_wave_warn_at += WAVE_PERIOD
		_clear_wave_warning()


func _wave_lane_position(size: Vector2, lane: int, inset: float) -> Vector2:
	var ratio := (lane + 0.5) / _wave_lanes
	if _wave_direction.x != 0.0:
		var x := inset if _wave_direction.x > 0.0 else size.x - inset
		return Vector2(x, size.y * ratio)
	var y := inset if _wave_direction.y > 0.0 else size.y - inset
	return Vector2(size.x * ratio, y)


func _draw_wave_warning() -> void:
	if _wave_direction == Vector2.ZERO:
		return
	var size := get_viewport().get_visible_rect().size
	var across := _wave_direction.orthogonal()
	for lane in range(_wave_lanes):
		var point := _wave_lane_position(size, lane, 21.0)
		if lane == _wave_gap or lane == _wave_gap + 1:
			warning.draw_circle(point, 8.0, Color("#b5ff92"))
			continue
		var tip := point + _wave_direction * 12.0
		var base := point - _wave_direction * 8.0
		warning.draw_colored_polygon(PackedVector2Array([tip, base + across * 9.0,
			base - across * 9.0]), Color("#983b18"))


func _clear_wave_warning() -> void:
	_wave_direction = Vector2.ZERO
	warning.queue_redraw()


func _set_color(color: Color, duration: float) -> void:
	if _color_tween:
		_color_tween.kill()
	if duration == 0.0:
		$ColorRect.color = color
	else:
		_color_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_color_tween.tween_property($ColorRect, "color", color, duration)


func _on_player_heal() -> void:
	if not _active or _won:
		return
	_lives += 1
	player.set_extra_lives(_lives - 1)


func game_over() -> void:
	if not _active or _won:
		return
	_lives -= 1
	player.set_extra_lives(_lives - 1)
	if _lives > 0:
		$damage.play()
		return
	_stop_action()
	player.hide()
	$deathSound.play()
	hud.show_message("Skill issue", DEFEAT_TIME)
	_result_pending = true
	_result_time = DEFEAT_TIME


func _show_victory(duration: float) -> void:
	_won = true
	_active = false
	$boss/CollisionPolygon2D.set_deferred("disabled", true)
	$music.stop()
	$boss_music.stop()
	$winSound.play()
	_set_color(Color(0.3, 0.9, 0.9), minf(duration, 2.0))
	hud.show_message("You Win!", 0.0)
	var message: Label = hud.get_node("Message")
	message.modulate.a = 0.0
	_victory_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	_victory_tween.tween_property($boss, "modulate:a", 0.0, 1.2)
	_victory_tween.tween_property($Creatures, "modulate:a", 0.0, 1.2)
	_victory_tween.tween_property(message, "modulate:a", 1.0, 0.6).set_delay(0.25)
	if _mode == Mode.FULL:
		$Fireworks.show()
	_victory_duration = duration
	_result_pending = true
	_result_time = duration
	victory_started.emit(duration)


func _reset_victory_visuals() -> void:
	if _victory_tween:
		_victory_tween.kill()
	$boss.modulate.a = 1.0
	$Creatures.modulate.a = 1.0
	hud.get_node("Message").modulate.a = 1.0
	$Fireworks.hide()
	$Fireworks.update_time(0.0)


func _stop_action() -> void:
	_active = false
	_next_mob = INF
	_heal_at = INF
	player.stop()
	_clear_creatures()
	_clear_wave_warning()
	_hide_boss()
	$music.stop()
	$boss_music.stop()


func _hide_boss() -> void:
	$boss.hide()
	$boss/CollisionPolygon2D.set_deferred("disabled", true)


func _clear_creatures() -> void:
	for creature in $Creatures.get_children():
		creature.queue_free()


func _return_result() -> void:
	_stop_action()
	_result_pending = false
	set_physics_process(false)
	$winSound.stop()
	$deathSound.stop()
	$damage.stop()
	finished.emit(_won)
