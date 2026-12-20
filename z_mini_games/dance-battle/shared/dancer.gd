extends Resource

## Textures share a canvas and are anchored at the feet. Pose order: left, down, up, right.
@export var idle: Array[Texture2D]
@export var poses: Array[Texture2D]
@export var defeat: Texture2D
@export var fps := 6.0
@export var zoom := 3.0
@export var mirror_left := false
@export var mirror_down := false
@export var feet_offset := 0.0
var heads: Array[Texture2D]
var _mask := 0
var _pose_age := 1.0
var _shake := 0.0


func move(mask: int) -> void:
	_mask = mask
	_pose_age = 0.0


func miss() -> void:
	_shake = 0.23


func update(delta: float) -> void:
	_pose_age += delta
	_shake = maxf(0, _shake - delta)
	if _pose_age >= 1.0:
		_mask = 0


func paint(canvas: CanvasItem, feet: Vector2, clock: float, pulse: float, active: bool, lost: bool) -> void:
	var texture := idle[int(clock * fps) % idle.size()]
	var side := int(bool(_mask & 8)) - int(bool(_mask & 1))
	var vertical := int(bool(_mask & 2)) - int(bool(_mask & 4))
	var pose := -1
	if _mask:
		pose = (0 if side < 0 else 3) if side else (2 if vertical < 0 else 1)
		texture = poses[pose]
	var double := _mask != 0 and (_mask & (_mask - 1)) != 0
	var spring := sin(PI * minf(_pose_age / 0.34, 1.0)) * (1.55 if double else 1.0)
	var lean := side * (0.08 + 0.13 * spring)
	var squash := vertical * (0.06 + spring * 0.09) + pulse * 0.025
	feet.y -= (34 if vertical < 0 else 7) * spring
	if _mask == 9:
		lean = sin(_pose_age * 18) * spring * 0.2
	elif _mask == 6:
		squash += sin(_pose_age * 20) * spring * 0.13
		feet.y -= 24 * spring
	if lost:
		if defeat:
			texture = defeat
			pose = -1
			lean = 0
			squash = 0
		else:
			lean = -0.22
			squash = 0.24
	feet.x += sin(_shake * 100) * _shake * 48
	var tint := Color.WHITE if active else Color("b4aed4")
	if _shake > 0:
		tint = Color("ff858b")
	var scale := zoom * Vector2(1.0 + squash * 0.55, 1.0 - squash)
	var origin := Vector2(-texture.get_width() * 0.5, -texture.get_height() + feet_offset)
	var mirrored := (mirror_left and pose == 0) or (mirror_down and pose == 1)
	canvas.draw_set_transform(feet, lean, scale * Vector2(-1 if mirrored else 1, 1))
	canvas.draw_texture(texture, origin, tint)
	if not heads.is_empty():
		canvas.draw_set_transform(feet, lean, scale)
		var head := heads[pose if pose >= 0 else 1]
		canvas.draw_texture(head, Vector2(0, -38) - head.get_size() * 0.5, tint)
	canvas.draw_set_transform(Vector2.ZERO)
