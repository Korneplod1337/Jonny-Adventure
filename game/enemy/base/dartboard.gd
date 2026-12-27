extends BaseEnemy

const LABEL_REFRESH_INTERVAL: float = 0.1
const INACTIVITY_TIMEOUT: float = 2.0
const MEASUREMENT_DURATION: float = 5.0
const RESULT_DURATION: float = 2.0

@export var timed_mode: bool = false

@onready var label: Label = $Label

var damage_last_hit: float = 0.0
var total_damage_recent: float = 0.0
var elapsed_since_first_hit: float = 0.0
var first_hit_interval: float = 0.0
var hit_count: int = 0
var time_since_last_hit: float = 0.0
var label_refresh_elapsed: float = 0.0
var result_time_left: float = 0.0


func _physics_process(delta: float) -> void:
	super(delta)
	player = DungeonManager.nearest_alive(global_position)

	if result_time_left > 0.0:
		result_time_left -= delta
		if result_time_left <= 0.0 or is_zero_approx(result_time_left):
			_reset_measurement()
		return
	if hit_count == 0:
		return

	var measurement_delta := delta
	if timed_mode:
		measurement_delta = minf(delta, MEASUREMENT_DURATION - elapsed_since_first_hit)
	elapsed_since_first_hit += measurement_delta
	time_since_last_hit += measurement_delta

	if timed_mode and is_equal_approx(elapsed_since_first_hit, MEASUREMENT_DURATION):
		result_time_left = RESULT_DURATION
		update_label()
		return
	var inactive := time_since_last_hit >= INACTIVITY_TIMEOUT or is_equal_approx(time_since_last_hit, INACTIVITY_TIMEOUT)
	if not timed_mode and inactive:
		_reset_measurement()
		return

	label_refresh_elapsed += measurement_delta
	if label_refresh_elapsed >= LABEL_REFRESH_INTERVAL or is_equal_approx(label_refresh_elapsed, LABEL_REFRESH_INTERVAL):
		label_refresh_elapsed = maxf(0.0, label_refresh_elapsed - LABEL_REFRESH_INTERVAL)
		update_label()


func _ready() -> void:
	super()
	await get_tree().process_frame
	_apply_player_sprite()


func _apply_player_sprite() -> void:
	player = DungeonManager.nearest_alive(global_position)
	var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
	if player != null and player.player_name in ["JonnyAlt", "JonnyttaAlt"]:
		anim_sprite.animation = &"alt"
	elif NewYearMode.enabled:
		anim_sprite.animation = &"new_year"
	else:
		anim_sprite.animation = &"default"

func hit(damage: float, clear:= false) -> void:
	_flash_damage()
	if result_time_left > 0.0:
		return
	if not clear and poison > 0:
		damage *= effect_protection

	damage_last_hit = damage
	total_damage_recent += damage
	hit_count += 1
	if hit_count == 2:
		# Учитываем время на первый выстрел по интервалу между первыми двумя хитами.
		first_hit_interval = elapsed_since_first_hit
	time_since_last_hit = 0.0
	update_label()
	label.show()


func _reset_measurement() -> void:
	damage_last_hit = 0.0
	total_damage_recent = 0.0
	elapsed_since_first_hit = 0.0
	first_hit_interval = 0.0
	hit_count = 0
	time_since_last_hit = 0.0
	label_refresh_elapsed = 0.0
	result_time_left = 0.0
	label.hide()


func update_label() -> void:
	var text := "Total: %.1f\nLast hit = %.1f" % [total_damage_recent, damage_last_hit]
	var dps_time := elapsed_since_first_hit + first_hit_interval
	if hit_count >= 2 and dps_time > 0.0:
		text += "\nDPS: %.1f" % (total_damage_recent / dps_time)
	if timed_mode:
		var time_left := maxf(0.0, MEASUREMENT_DURATION - elapsed_since_first_hit)
		text += "\nTime left: %.1f s" % time_left
	else:
		text += "\nTime since first hit: %.1f s" % elapsed_since_first_hit
	if result_time_left > 0.0:
		text = "Result\n" + text
	label.text = text
