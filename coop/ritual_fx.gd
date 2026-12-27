extends RefCounted

const RED := Color("e32345")


static func outline_strength(t: float) -> float:
	return smoothstep(0.06, 0.31, t) * (1.0 - smoothstep(0.42, 0.72, t))


static func outline(canvas: CanvasItem, transform: Transform2D, tex: Texture2D, dst: Rect2, src: Rect2, strength: float) -> void:
	for side in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		canvas.draw_set_transform_matrix(transform.translated(side * 4))
		canvas.draw_texture_rect_region(tex, dst, src, Color(3, 0.05, 0.12, strength))


static func paint(canvas: CanvasItem, origin: Vector2, dest: Vector2, t: float) -> void:
	var drop := origin + Vector2.UP * 84
	var gather := smoothstep(0.31, 0.72, t)
	for i in 48:
		var f := i / 48.0
		if f > t * 3.4:
			break
		var angle := f * TAU + t * 6
		var point := origin + Vector2(0, -30) + Vector2.from_angle(angle) * Vector2(25, 34)
		point = point.lerp(drop, pow(gather, 1.0 + f))
		if gather < 1:
			canvas.draw_circle(point.round(), 2 + i % 3, RED)
	var travel := smoothstep(0.84, 1, t)
	drop = drop.lerp(dest, travel) + Vector2.UP * sin(PI * travel) * 28
	if gather > 0:
		var radius := gather * (10 + 1.2 * sin(t * 50))
		canvas.draw_circle(drop, radius, RED)
		canvas.draw_circle(drop + Vector2(-3, -3), radius * 0.35, Color("ff9c99"))


static func burst(canvas: CanvasItem, point: Vector2, left: float) -> void:
	canvas.draw_arc(point + Vector2.UP * 20, 12 + (0.3 - left) * 150, 0, TAU, 30, RED, left * 28)
