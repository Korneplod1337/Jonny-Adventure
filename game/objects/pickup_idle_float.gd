class_name PickupIdleFloat
extends RefCounted

## Soft idle bob for world pickups: slow vertical sine motion with rare horizontal sway.

const AMPLITUDE_Y := 2.0
const AMPLITUDE_X := 2.0
## Seconds for one half of the bob (up or down).
const HALF_PERIOD := 2.75
## Chance to also drift sideways on the "out" half; return half always centers X.
const SWAY_CHANCE := 0.28
const SHADOW_SCENE := preload("res://game/objects/shadow/shadow.tscn")

enum ShadowPlacement { EXISTING, BELOW, CENTERED }

const _META_VISUAL := &"_pickup_idle_visual"
const _META_VISUAL_BASE := &"_pickup_idle_visual_base"
const _META_SHADOW := &"_pickup_idle_shadow"
const _META_SHADOW_BASE := &"_pickup_idle_shadow_base"
const _META_BACKLIGHT := &"_pickup_idle_backlight"
const _META_BACKLIGHT_BASE := &"_pickup_idle_backlight_base"
const _META_TWEEN := &"_pickup_idle_tween"


static func begin(host: Node, shadow_placement := ShadowPlacement.EXISTING) -> void:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return
	var visual := _find_visual(host)
	if visual == null:
		return

	host.set_meta(_META_VISUAL, visual)
	host.set_meta(_META_VISUAL_BASE, visual.position)

	var shadow := host.get_node_or_null("Shadow") as Node2D
	if shadow == null and shadow_placement != ShadowPlacement.EXISTING:
		shadow = SHADOW_SCENE.instantiate()
		if shadow_placement == ShadowPlacement.CENTERED:
			shadow.position = visual.position
			shadow.scale = visual.scale.abs()
			shadow.sprite_type = 1 # Round
		else:
			shadow.position = Vector2(0, 20)
			shadow.scale = Vector2(0.5, 0.5)
		shadow.z_index = visual.z_index
		host.add_child(shadow)
		host.move_child(shadow, visual.get_index())
	if shadow != null:
		host.set_meta(_META_SHADOW, shadow)
		host.set_meta(_META_SHADOW_BASE, shadow.position)

	var backlight := host.get_node_or_null("Backlight") as Node2D
	if backlight != null:
		host.set_meta(_META_BACKLIGHT, backlight)
		host.set_meta(_META_BACKLIGHT_BASE, backlight.position)

	# Desync pickups so they don't bob in lockstep.
	var delay := randf() * HALF_PERIOD
	var tree := host.get_tree()
	if tree == null:
		_cycle(host, -1.0)
		return
	# weakref: иначе после queue_free host → "Lambda capture ... was freed"
	var host_ref: WeakRef = weakref(host)
	tree.create_timer(delay, false, true).timeout.connect(
		func() -> void:
			var h := host_ref.get_ref() as Node
			if h != null:
				_cycle(h, -1.0),
		CONNECT_ONE_SHOT
	)


static func _find_visual(host: Node) -> Node2D:
	var sprite := host.get_node_or_null("Sprite2D")
	if sprite is Node2D:
		return sprite
	var anim := host.get_node_or_null("AnimatedSprite2D")
	if anim is Node2D:
		return anim
	return null


static func _cycle(host: Node, y_dir: float) -> void:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return
	if not host.has_meta(_META_VISUAL) or not host.has_meta(_META_VISUAL_BASE):
		return

	var visual: Node2D = host.get_meta(_META_VISUAL)
	if not is_instance_valid(visual):
		return

	var visual_base: Vector2 = host.get_meta(_META_VISUAL_BASE)
	var offset := Vector2(0.0, AMPLITUDE_Y * y_dir)

	# Side sway only on the upward half; downward half returns to center X.
	if y_dir < 0.0 and randf() < SWAY_CHANCE:
		offset.x = AMPLITUDE_X * (1.0 if randf() < 0.5 else -1.0)

	if host.has_meta(_META_TWEEN):
		var prev: Tween = host.get_meta(_META_TWEEN)
		if prev and prev.is_valid():
			prev.kill()

	var host_ref: WeakRef = weakref(host)
	var tween := host.create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(visual, "position", visual_base + offset, HALF_PERIOD)

	if host.has_meta(_META_SHADOW) and host.has_meta(_META_SHADOW_BASE):
		var shadow: Node2D = host.get_meta(_META_SHADOW)
		if is_instance_valid(shadow):
			var shadow_base: Vector2 = host.get_meta(_META_SHADOW_BASE)
			tween.tween_property(shadow, "position", shadow_base + offset, HALF_PERIOD)

	if host.has_meta(_META_BACKLIGHT) and host.has_meta(_META_BACKLIGHT_BASE):
		var backlight: Node2D = host.get_meta(_META_BACKLIGHT)
		if is_instance_valid(backlight):
			var backlight_base: Vector2 = host.get_meta(_META_BACKLIGHT_BASE)
			tween.tween_property(backlight, "position", backlight_base + offset, HALF_PERIOD)

	tween.chain().tween_callback(
		func() -> void:
			var h := host_ref.get_ref() as Node
			if h != null:
				_cycle(h, -y_dir)
	)
	host.set_meta(_META_TWEEN, tween)
