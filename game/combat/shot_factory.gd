class_name ShotFactory
extends RefCounted

const STAR_FRUIT_RAYS := 5
const STAR_FRUIT_DAMAGE_MULT := 0.5

enum Flight { FRESH, CONTINUE }


static func spawn(parent: Node, shot: BaseShot, on_spawned := Callable()) -> void:
	parent.add_child(shot)
	if on_spawned.is_valid():
		on_spawned.call(shot)


static func local_position(parent: Node, world_position: Vector2) -> Vector2:
	if parent is Node2D:
		return (parent as Node2D).to_local(world_position)
	return world_position


## A new projectile starts its own flight unless the caller explicitly forks a flight.
static func create_child(source: BaseShot, spec: ShotSpec, dir: Vector2,
		flight := Flight.FRESH) -> BaseShot:
	var scene: PackedScene
	if not source.scene_file_path.is_empty():
		scene = load(source.scene_file_path) as PackedScene
	var shot: BaseShot = scene.instantiate() if scene != null else source.duplicate()
	shot.setup_from_spec(spec)
	shot.player = source.player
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


## Runs before the first movement step (after weapon pellet directions are set).
static func spawn_star_fruit_rays(source: BaseShot, stacks: int, on_spawned := Callable()) -> void:
	var parent := source.get_parent()
	var spec := ShotSpec.new(source)
	var angles: Array[float] = [source.direction.angle()]
	for _stack in range(stacks):
		spec.damage = roundi(float(spec.damage) * STAR_FRUIT_DAMAGE_MULT)
		var next_angles: Array[float] = []
		for angle in angles:
			for ray in range(STAR_FRUIT_RAYS):
				next_angles.append(angle + TAU * float(ray) / STAR_FRUIT_RAYS)
		angles = next_angles

	# Keep the original ray's one-shot ability and existing flight state.
	source.damage = spec.damage
	source.direction = Vector2.RIGHT.rotated(angles[0])
	source._retarget_sine_base()
	source._sync_facing_after_redirect()

	for index in range(1, angles.size()):
		var ray := create_child(source, spec, Vector2.RIGHT.rotated(angles[index]))
		spawn(parent, ray, on_spawned)
