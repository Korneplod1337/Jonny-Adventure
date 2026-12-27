extends Node2D

const COIN := preload("res://game/objects/coins/Coin.tscn")
const EFFECT := preload("res://coop/ritual_fx.gd")
const RANGE := 94.0
const DURATION := 3.0
const HOLD := 0.21
const HINT := "Hold G to perform a ritual"
@onready var actor := get_parent()
var target: Node2D
var elapsed := -1.0
var facing := Vector2.DOWN
var revision := 0
var prompt := Label.new()
var flash := 0.0
var contour := Node2D.new()


static func setup_hint(label: Label) -> void:
	label.position = Vector2(-148, -114)
	label.size.x = 296
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", preload("res://Fonts/JonnyAdventureFont2.ttf"))
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_constant_override("outline_size", 5)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.text = HINT
	label.hide()


func _ready() -> void:
	top_level = true
	z_index = 32
	setup_hint(prompt)
	add_child(prompt)
	contour.z_as_relative = false
	contour.z_index = 9
	contour.draw.connect(_contour)
	add_child(contour)


func _contour() -> void:
	var strength := EFFECT.outline_strength(progress())
	if strength <= 0:
		return
	for part in actor.body_parts + actor.head_parts:
		if not part.visible or not part.sprite_frames or not part.sprite_frames.has_animation(part.animation):
			continue
		var tex: Texture2D = part.sprite_frames.get_frame_texture(part.animation, part.frame)
		if not tex:
			continue
		var dst := Rect2(part.offset - tex.get_size() * 0.5, tex.get_size())
		if part.flip_h:
			dst.size.x *= -1
		EFFECT.outline(contour, contour.global_transform.affine_inverse() * part.global_transform,
			tex, dst, Rect2(Vector2.ZERO, tex.get_size()), strength)


func nearby() -> Node2D:
	for other in DungeonManager.members:
		if not other.away and other.is_downed() and is_instance_valid(other._downed_body) \
				and other._downed_body.hits_left > 0 and actor.global_position.distance_to(other.global_position) <= RANGE:
			return other
	return null


func press() -> void:
	if elapsed >= 0 or not actor.is_alive() or actor.floor_transition_active or actor.victory_controls:
		return
	target = nearby()
	revision = actor.combat_room_revision
	elapsed = 0.0


func release() -> void:
	if elapsed >= 0 and elapsed < HOLD and actor.is_alive() \
			and actor.wallet > 0 and actor.combat_room_revision == revision and not actor.floor_transition_active:
		var coin := COIN.instantiate()
		coin.position = actor.position
		coin.thrower = actor
		coin.throw_direction = facing
		actor.change_coins(-1, false)
		actor.get_parent().add_child(coin)
	cancel()


func cancel() -> void:
	elapsed = -1.0
	target = null


func progress() -> float:
	return elapsed / DURATION if is_instance_valid(target) and elapsed >= HOLD else 0.0


func _process(delta: float) -> void:
	global_position = actor.global_position
	contour.queue_redraw()
	flash = maxf(0, flash - delta)
	queue_redraw()
	var ready_now: bool = actor.is_alive() and not actor.floor_transition_active and not Coop.input_blocked(actor)
	prompt.visible = ready_now and actor == DungeonManager.local_player and elapsed < HOLD and nearby() != null
	if not ready_now:
		cancel()
		return
	var direction: Vector2 = actor.aim_input()
	if direction == Vector2.ZERO:
		direction = actor.movement_input()
	if direction != Vector2.ZERO:
		facing = direction
	if elapsed < 0:
		return
	if revision != actor.combat_room_revision:
		cancel()
		return
	elapsed += delta
	if target == null:
		return
	if target.away or not target.is_downed() or not is_instance_valid(target._downed_body) or target._downed_body.hits_left <= 0:
		cancel()
	elif elapsed >= DURATION:
		target.revive_ally()
		target.ritual.flash = 0.3
		cancel()
		# Revive first: sacrificing the last heart can never end the run.
		actor.pay_ritual_cost()


func _draw() -> void:
	if progress() > 0:
		EFFECT.paint(self, Vector2.ZERO, target.global_position - global_position, progress())
	if flash > 0:
		EFFECT.burst(self, Vector2.ZERO, flash)
