class_name EffectDefinition
extends Resource
## Shared configuration. Active timers and mutable hit-modifier state live in EffectContainer.
## Apply with owner.effects.add(effect, source); remove all entries with remove_source(source).

enum StackPolicy { STACK, REFRESH, REPLACE }

@export var id: StringName
## Negative duration lasts until explicitly removed.
@export var duration := -1.0
@export var stack_policy: StackPolicy = StackPolicy.STACK
## Already-resolved launch stats are part of the shot configuration.
## This flag controls inheritance of active projectile stats and hit modifiers.
@export var inherit_to_children := true
@export var ranged_only_launch := false
## Player keys are StatManager's stat names or legacy bonus names such as damage_bonus.
@export var player_stats: Array[StatModifier] = []
## One-time launch parameters (including boomerang_power and star_fruit). See ShotSpec.
@export var launch_stats: Array[StatModifier] = []
## Live projectile keys: damage, range, speed and aoe_radius. Melee size is set at spawn.
@export var projectile_stats: Array[StatModifier] = []
@export var hit_modifier: HitModifier
