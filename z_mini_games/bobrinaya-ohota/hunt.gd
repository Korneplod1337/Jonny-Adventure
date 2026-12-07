extends Node2D

signal finished(won: bool)
signal losses_changed(losses: int)
signal stage_changed(stage: Stage)

enum Stage { IDLE, RUNNING, LOST, SCARE, WON }
enum Mode { SHORT, SHORTENED, FULL }

class Projectile:
	var position: Vector2
	var previous_position: Vector2

	func _init(origin: Vector2) -> void:
		position = origin
		previous_position = origin


const ARENA := Vector2(1280, 720)
const MAX_LOSSES := 6
const TICKS_PER_SECOND := 24
const STEP := 1.0 / TICKS_PER_SECOND
const SCROLL_STEP := 10.0
const HORIZONTAL_STEP := 13.0
const BASE_MAGAZINE_CHANCE := 8
const MODE_RULES := {
	Mode.SHORT: {
		"duration": 12, "timer_start": 12, "starting_ammo": 1,
		"magazine_chance": 0, "max_magazine_ammo": 0, "ground_speed": 1.3, "air_speed": 1.3,
	},
	Mode.SHORTENED: {
		"duration": 25, "timer_start": 25, "starting_ammo": 0,
		"magazine_chance": BASE_MAGAZINE_CHANCE * 2, "max_magazine_ammo": 1,
		"ground_speed": 1.15, "air_speed": 1.2,
	},
	Mode.FULL: {
		"duration": 35, "timer_start": 25, "starting_ammo": 3,
		"magazine_chance": BASE_MAGAZINE_CHANCE, "max_magazine_ammo": 3,
		"ground_speed": 1.0, "air_speed": 1.1,
	},
}
const ENTRANCE := Vector2(1400, 430)
const ENEMY_LANE_Y := 460.0
const PLAYER_START := Vector2(50, 400)
const PLAYER_SIZE := Vector2(120, 250)
const FORESTS: Array[Texture2D] = [
	preload("assets/bg_0.png"), preload("assets/bg_1.png"),
	preload("assets/bg_2.png"), preload("assets/bg_3.png"),
]
const WALK: Array[Texture2D] = [
	preload("assets/0.png"), preload("assets/1.png"), preload("assets/2.png"),
	preload("assets/3.png"), preload("assets/4.png"), preload("assets/5.png"),
]
const ENEMY := preload("assets/enemy.png")
const MAGAZINE := preload("assets/magazine.png")
const BULLET := preload("assets/bullet.png")
const WIN_IMAGE := preload("assets/bober_win.jpg")
const SCARE_IMAGE := preload("assets/angry 2.png")
const FONT := preload("assets/Ya_Spokoen.ttf")
const LOSE_FONT := preload("assets/YA+NE_SPOKOEN.ttf")
const LOSE_TEXT := "Слился как лох"
const LOSE_POSITION := Vector2(500, 300)
const LOSE_FONT_SIZE := 80
const HUD_COLOR := Color8(197, 75, 140)
const MUSIC := preload("assets/musik.mp3")
const LOSE_SOUND := preload("assets/sad_lose.mp3")
const WIN_SOUND := preload("assets/Happy happy.mp3")
const SCARE_SOUND := preload("assets/scream55.mp3")

@export var volume_db := 0.0
@export var scare_volume_db := 0.0

var stage := Stage.IDLE
var input_enabled := true
var losses := 0
var _rules: Dictionary = MODE_RULES[Mode.FULL]
var _ticks := 0
var _step_left := 0.0
var _stage_left := 0.0
var _spawn_left := 0.0
var _background_x := 0.0
var _forest := 0
var _player := PLAYER_START
var _previous_player := PLAYER_START
var _jump_power := 16
var _jumping := false
var _ammo := 0
var _enemies: Array[Rect2] = []
var _magazines: Array[Rect2] = []
var _bullets: Array[Projectile] = []
var _rng := RandomNumberGenerator.new()
var _voice := AudioStreamPlayer.new()


func _ready() -> void:
	add_child(_voice)
	set_process(false)
	set_physics_process(false)


func start(mode: Mode, initial_losses := 0) -> void:
	_rules = MODE_RULES[mode]
	losses = clampi(initial_losses, 0, MAX_LOSSES)
	if losses >= MAX_LOSSES:
		_show_scare()
		return
	_start_attempt()


func cancel() -> void:
	if stage == Stage.SCARE:
		return
	if stage == Stage.LOST and losses >= MAX_LOSSES:
		_show_scare()
		return
	_finish(stage == Stage.WON)


func handle_input(event: InputEvent) -> bool:
	if not input_enabled:
		return false
	if stage == Stage.LOST and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT and _lose_rect().has_point(event.position):
		retry()
		return true
	if stage == Stage.RUNNING and event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_B:
		if _ammo > 0:
			_bullets.append(Projectile.new(_player + Vector2(40, 40)))
			_ammo -= 1
		return true
	return false


func retry() -> void:
	if stage != Stage.LOST:
		return
	if losses >= MAX_LOSSES:
		_show_scare()
	else:
		_start_attempt()


func _start_attempt() -> void:
	_ticks = 0
	_step_left = 0.0
	_background_x = 0.0
	_forest = _forest_index()
	_player = PLAYER_START
	_previous_player = _player
	_jump_power = 16
	_jumping = false
	_ammo = _rules["starting_ammo"]
	_enemies.clear()
	_magazines.clear()
	_bullets.clear()
	_schedule_spawn()
	_set_stage(Stage.RUNNING, MUSIC)


func _process(_delta: float) -> void:
	queue_redraw()


func _physics_process(delta: float) -> void:
	match stage:
		Stage.RUNNING:
			_step_left += delta
			while _step_left + 0.000001 >= STEP and stage == Stage.RUNNING:
				_step_left -= STEP
				_step()
		Stage.SCARE, Stage.WON:
			_stage_left -= delta
			if _stage_left <= 0.000001:
				_finish(stage == Stage.WON)


func _step() -> void:
	_ticks += 1
	if _ticks == int(_rules["duration"]) * TICKS_PER_SECOND:
		_stage_left = 7.0
		_set_stage(Stage.WON, WIN_SOUND)
		return
	_spawn_left -= STEP
	if _spawn_left <= 0.0:
		if _rng.randi_range(0, 99) < _rules["magazine_chance"]:
			_magazines.append(Rect2(ENTRANCE, MAGAZINE.get_size()))
		else:
			_enemies.append(Rect2(Vector2(ENTRANCE.x, ENEMY_LANE_Y), ENEMY.get_size()))
		_schedule_spawn()

	var body := Rect2(_player, PLAYER_SIZE)
	for index in range(_enemies.size() - 1, -1, -1):
		_enemies[index].position.x -= SCROLL_STEP
		if body.intersects(_enemies[index]):
			losses += 1
			losses_changed.emit(losses)
			_set_stage(Stage.LOST, LOSE_SOUND)
			return
		if _enemies[index].position.x <= -80.0:
			_enemies.remove_at(index)

	for index in range(_magazines.size() - 1, -1, -1):
		_magazines[index].position.x -= SCROLL_STEP
		if body.intersects(_magazines[index]):
			_ammo += _rng.randi_range(1, _rules["max_magazine_ammo"])
			_magazines.remove_at(index)
		elif _magazines[index].position.x <= -80.0:
			_magazines.remove_at(index)

	_move_player()
	_background_x = -fposmod(-_background_x + SCROLL_STEP, ARENA.x)
	_move_bullets()


func _move_player() -> void:
	_previous_player = _player
	if input_enabled:
		var direction := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
		var speed_multiplier: float = _rules["air_speed"] if _jumping else _rules["ground_speed"]
		_player.x = clampf(_player.x + direction * HORIZONTAL_STEP * speed_multiplier, PLAYER_START.x, 1220.0)
	if not _jumping:
		_jumping = input_enabled and Input.is_physical_key_pressed(KEY_SPACE)
	elif _jump_power >= -16:
		_player.y -= signf(_jump_power) * _jump_power * _jump_power / 1.5
		_jump_power -= 2
	else:
		_jumping = false
		_jump_power = 16
		_player.y = PLAYER_START.y


func _move_bullets() -> void:
	for index in range(_bullets.size() - 1, -1, -1):
		var bullet := _bullets[index]
		bullet.previous_position = bullet.position
		bullet.position.x += 8.0
		if bullet.position.x >= ENTRANCE.x:
			_bullets.remove_at(index)
			continue
		var hitbox := Rect2(bullet.position, BULLET.get_size())
		for enemy_index in range(_enemies.size() - 1, -1, -1):
			if hitbox.intersects(_enemies[enemy_index]):
				_enemies.remove_at(enemy_index)
				_bullets.remove_at(index)
				break


func _schedule_spawn() -> void:
	_spawn_left = _rng.randf_range(1.45, 3.0)


func _show_scare() -> void:
	_stage_left = 2.0
	_set_stage(Stage.SCARE, SCARE_SOUND)


func _set_stage(next_stage: Stage, sound: AudioStream) -> void:
	stage = next_stage
	_voice.stop()
	_voice.volume_db = scare_volume_db if stage == Stage.SCARE else volume_db
	_voice.stream = sound
	_voice.play()
	set_process(stage == Stage.RUNNING)
	set_physics_process(stage != Stage.LOST)
	queue_redraw()
	stage_changed.emit(stage)


func _finish(won: bool) -> void:
	if stage == Stage.IDLE:
		return
	stage = Stage.IDLE
	set_process(false)
	set_physics_process(false)
	_voice.stop()
	finished.emit(won)


func _forest_index() -> int:
	if losses >= 5:
		return 3
	if losses >= 4:
		return 2
	return 1 if losses >= 2 else 0


func _lose_rect() -> Rect2:
	var size := LOSE_FONT.get_string_size(LOSE_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, LOSE_FONT_SIZE)
	return Rect2(LOSE_POSITION, Vector2(size.x, LOSE_FONT.get_height(LOSE_FONT_SIZE)))


func _render_progress() -> float:
	if stage != Stage.RUNNING or _ticks == 0:
		return 1.0
	# Draw between logic ticks without moving the collision rectangles.
	var render_fraction := Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second
	return clampf((_step_left + render_fraction) / STEP, 0.0, 1.0)


func _draw() -> void:
	match stage:
		Stage.IDLE:
			return
		Stage.SCARE:
			draw_texture(SCARE_IMAGE, Vector2.ZERO)
			return
		Stage.WON:
			draw_texture(WIN_IMAGE, Vector2.ZERO)
			_draw_timer()
			return

	# On the loss screen the current forest stays until the next attempt.
	var forest := FORESTS[_forest]
	var progress := _render_progress()
	var scroll_offset := SCROLL_STEP * (1.0 - progress)
	var background_x := -fposmod(-(_background_x + scroll_offset), ARENA.x)
	draw_texture(forest, Vector2(background_x, 0))
	draw_texture(forest, Vector2(background_x + ARENA.x, 0))
	_draw_text(FONT, Vector2(100, 100), str(_ammo), 70, HUD_COLOR)
	_draw_timer()
	if stage == Stage.LOST:
		_draw_text(LOSE_FONT, LOSE_POSITION, LOSE_TEXT, LOSE_FONT_SIZE, Color.RED)
		return
	draw_texture(WALK[_ticks % WALK.size()], _previous_player.lerp(_player, progress))
	var render_offset := Vector2(scroll_offset, 0)
	for enemy in _enemies:
		draw_texture(ENEMY, enemy.position + render_offset)
	for magazine in _magazines:
		draw_texture(MAGAZINE, magazine.position + render_offset)
	for bullet in _bullets:
		draw_texture(BULLET, bullet.previous_position.lerp(bullet.position, progress))


func _remaining_seconds() -> int:
	return int(_rules["timer_start"]) - floori(float(_ticks) / TICKS_PER_SECOND)


func _draw_timer() -> void:
	_draw_text(FONT, Vector2(1000, 100), str(_remaining_seconds()), 70, HUD_COLOR)


func _draw_text(font: Font, top_left: Vector2, text: String, size: int, color: Color) -> void:
	draw_string(font, top_left + Vector2(0, font.get_ascent(size)), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
