class_name ShotFactory
extends RefCounted

const MUZZLE_OFFSET := Vector2(0, -15)
const STAR_FRUIT_RAYS := 5
const STAR_FRUIT_DAMAGE_MULT := 0.5
const STAR_FRUIT_WAVE_DELAY := 0.08
const CRYSTAL_FADE_TIME := 0.2
const CRYSTAL_OPACITY := 0.5

enum Flight { FRESH, CONTINUE }


static func spawn(parent: Node, shot: BaseShot, on_spawned := Callable()) -> void:
	parent.add_child(shot)
	if on_spawned.is_valid():
		on_spawned.call(shot)
	if not shot._flight_inherited:
		_correct_wall_spawn(shot)


static func _correct_wall_spawn(shot: BaseShot) -> void:
	if shot is SwordShot or shot.exploded or not (shot.collision_mask & PiercingShots.WALL_LAYER):
		return
	var collider: CollisionShape2D = shot.get_node("CollisionShape2D")
	var space := shot.get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collider.shape
	query.transform = collider.global_transform
	query.collision_mask = PiercingShots.WALL_LAYER
	if space.intersect_shape(query, 1).is_empty():
		return

	# Cast upward with the hitbox's top edge starting at the original shooter center.
	# Even a large projectile can overlap the wall if centered on a small player.
	var bounds := collider.global_transform * collider.shape.get_rect()
	query.motion = MUZZLE_OFFSET + Vector2.UP * (bounds.size.y * 0.5)
	query.transform = collider.global_transform.translated(-query.motion)
	query.margin = 0.5 # Keep parallel shots clear of contact after position rounding.
	var fractions := space.cast_motion(query)
	if not fractions.is_empty() and fractions[0] < 1.0:
		shot.global_position -= query.motion * (1.0 - fractions[0])
		shot.reset_physics_interpolation()


static func local_position(parent: Node, world_position: Vector2) -> Vector2:
	if parent is Node2D:
		return (parent as Node2D).to_local(world_position)
	return world_position


static func fade_crystal(node: CanvasItem, opacity: float, duration := CRYSTAL_FADE_TIME) -> Tween:
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", opacity, duration)
	return tween


## A new projectile starts its own flight unless the caller explicitly forks a flight.
static func create_child(source: BaseShot, spec: ShotSpec, dir: Vector2,
		flight := Flight.FRESH) -> BaseShot:
	var scene: PackedScene
	if not source.scene_file_path.is_empty():
		scene = load(source.scene_file_path) as PackedScene
	var shot: BaseShot = scene.instantiate() if scene != null else source.duplicate()
	shot.setup_from_spec(spec)
	shot.player = source._get_player()
	shot.weapon_attack = source.weapon_attack
	shot.steal_life_charge = source.steal_life_charge
	shot.effects.inherit_projectile_effects(source.effects)
	shot.position = source.position
	shot.direction = dir
	shot.pellet_count = 1
	shot.spawned_spread = true
	shot._ricochet_ignore_ids = source._ricochet_ignore_ids.duplicate()
	if flight == Flight.CONTINUE:
		shot.inherit_flight(source)
	elif shot.sine_amplitude > 0.0:
		shot.sine_use_cos = randi() % 2 == 0
	return shot


static func echo_snapshot(source: BaseShot, origin: Vector2, dir: Vector2, amount: float) -> Dictionary:
	return {
		"scene": load(source.scene_file_path) as PackedScene,
		"origin": origin, "direction": dir, "damage": amount * 0.5,
		"scale": source.scale, "speed": source.get_effective_speed(), "range": source.get_effective_range(),
	}


static func spawn_echo(parent: Node, player: Node, attack: WeaponAttack, launch: Dictionary, hit_echo: bool) -> void:
	if not is_instance_valid(parent) or not is_instance_valid(player) or not player.is_alive() or player.floor_transition_active:
		return
	var scene: PackedScene = launch.scene
	if scene == null or launch.damage <= 0.0:
		return
	var shot: BaseShot = scene.instantiate()
	shot.player = player
	shot.weapon_attack = attack
	shot.echo_damage = launch.damage
	shot.is_hit_echo = hit_echo
	shot.pellet_count = 1
	shot.position = local_position(parent, launch.origin)
	shot.direction = launch.direction
	shot.prepare_launch()
	shot.speed = launch.speed
	shot.atk_range = launch.range
	shot.self_speed_multiplier = 1.0
	shot.self_range_multiplier = 1.0
	shot.scale = launch.scale * (0.5 if hit_echo else 1.0)
	if hit_echo:
		shot.atk_range = maxf(shot.atk_range, launch.get("minimum_range", 0.0))
	else:
		shot.modulate.a = 0.0
	# Melee _ready configures its hitbox; preserve the size of the original swing.
	var echo_scale := shot.scale
	parent.add_child(shot)
	shot.scale = echo_scale
	if not hit_echo:
		_correct_wall_spawn(shot)
		shot._crystal_fade_in = fade_crystal(shot, CRYSTAL_OPACITY)


## Runs before the first movement step (after weapon pellet directions are set).
static func spawn_star_fruit_rays(source: BaseShot, stacks: int, on_spawned := Callable()) -> void:
	var parent := source.get_parent()
	var spec := ShotSpec.new(source)
	var angle := source.direction.angle()
	var step := TAU / STAR_FRUIT_RAYS
	spec.damage = roundi(float(spec.damage) * STAR_FRUIT_DAMAGE_MULT)

	# Keep the original ray's one-shot ability and existing flight state.
	source.damage = spec.damage
	source.direction = Vector2.RIGHT.rotated(angle)
	source._retarget_sine_base()
	source._sync_facing_after_redirect()

	for index in range(1, STAR_FRUIT_RAYS):
		var ray := create_child(source, spec, Vector2.RIGHT.rotated(angle + index * step))
		spawn(parent, ray, on_spawned)

	if stacks <= 1:
		return
	var launch := _star_wave_launcher(source, spec, on_spawned)
	for wave in range(1, stacks):
		var timer := source.get_tree().create_timer(STAR_FRUIT_WAVE_DELAY * wave, false)
		timer.timeout.connect(launch.bind(angle + step * wave / stacks))


## Capture launch state once: the original shot may be gone before the next wave.
static func _star_wave_launcher(source: BaseShot, spec: ShotSpec, on_spawned: Callable) -> Callable:
	# The scene can be torn down while the delayed waves are still scheduled.
	var parent_ref: WeakRef = weakref(source.get_parent())
	var owner := source._get_player()
	var player_ref: WeakRef = weakref(owner) if owner != null else null
	var revision: int = owner.combat_room_revision if owner != null else -1
	var scene := load(source.scene_file_path) as PackedScene
	var origin := source.position
	var attack := source.weapon_attack
	var heal := source.steal_life_charge
	var ignored := source._ricochet_ignore_ids.duplicate()
	var effects := EffectContainer.new()
	effects.inherit_projectile_effects(source.effects)
	return func(angle: float) -> void:
		var parent: Node = parent_ref.get_ref()
		var player: Node = player_ref.get_ref() if player_ref != null else null
		if not is_instance_valid(parent) or not parent.is_inside_tree() or parent.is_queued_for_deletion():
			return
		if revision != -1 and (not is_instance_valid(player) or player.floor_transition_active \
				or player.combat_room_revision != revision):
			return
		for index in STAR_FRUIT_RAYS:
			var ray: BaseShot = scene.instantiate()
			ray.setup_from_spec(spec)
			ray.player = player
			ray.weapon_attack = attack
			ray.steal_life_charge = heal
			ray.effects.inherit_projectile_effects(effects)
			ray.position = origin
			ray.direction = Vector2.RIGHT.rotated(angle + TAU * index / STAR_FRUIT_RAYS)
			ray.pellet_count = 1
			ray.spawned_spread = true
			ray._ricochet_ignore_ids.assign(ignored)
			if ray.sine_amplitude > 0.0:
				ray.sine_use_cos = randi() % 2 == 0
			spawn(parent, ray, on_spawned)
