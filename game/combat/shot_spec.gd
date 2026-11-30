class_name ShotSpec
extends RefCounted
## Resolved combat parameters for a new shot. Flight progress and hit counters
## belong to the projectile instance.

var damage: int
var speed: float
var atk_range: float
var extra_reload: float
var use_spread: bool
var spread_angle: float
var spread_shot_enabled: bool
var satellite_enabled: bool
var self_damage_multiplier: float
var self_speed_multiplier: float
var self_range_multiplier: float
var boomerang_power: int
var boomerang_first_leg_mult: float
var hack: int
var ricochet: int
var penetration: int
var aoe_radius: float
var enchantment: EnchantmentResource
var extra_enchantment: EnchantmentResource
var base_crit_bonus: float
var crit_spread_offset: float
var critical_flower_power: float
var sine_amplitude: float
var sine_frequency: float
var sine_use_cos: bool


func apply_launch_effects(effects: EffectContainer, is_melee: bool) -> int:
	var stage := EffectContainer.Stage.MELEE_LAUNCH if is_melee else EffectContainer.Stage.LAUNCH
	damage = roundi(effects.resolve(stage, &"damage", damage))
	speed = effects.resolve(stage, &"speed", speed)
	atk_range = effects.resolve(stage, &"range", atk_range)
	boomerang_power = int(effects.resolve(stage, &"boomerang_power", boomerang_power))
	penetration = int(effects.resolve(stage, &"penetration", penetration))
	ricochet = int(effects.resolve(stage, &"ricochet", ricochet))
	hack = int(effects.resolve(stage, &"hack", hack))
	base_crit_bonus = effects.resolve(stage, &"base_crit_bonus", base_crit_bonus)
	critical_flower_power = effects.resolve(stage, &"critical_flower_power", critical_flower_power)
	self_range_multiplier = effects.resolve(stage, &"range_multiplier", self_range_multiplier)
	var new_sine_amplitude := effects.resolve(stage, &"sine_amplitude", sine_amplitude)
	if new_sine_amplitude != sine_amplitude and new_sine_amplitude > 0.0:
		sine_use_cos = randi() % 2 == 0
	sine_amplitude = new_sine_amplitude
	return maxi(0, int(effects.resolve(stage, &"star_fruit", 0.0)))


func _init(source: BaseShot) -> void:
	damage = source.damage
	speed = source.speed
	atk_range = source.atk_range
	extra_reload = source.extra_reload
	use_spread = source.use_spread
	spread_angle = source.spread_angle
	spread_shot_enabled = source.spread_shot_enabled
	satellite_enabled = source.satellite_enabled
	self_damage_multiplier = source.self_damage_multiplier
	self_speed_multiplier = source.self_speed_multiplier
	self_range_multiplier = source.self_range_multiplier
	boomerang_power = source.boomerang_power
	boomerang_first_leg_mult = source.boomerang_first_leg_mult
	hack = source.hack
	ricochet = source.ricochet
	penetration = source.penetration
	aoe_radius = source.aoe_radius
	enchantment = source.enchantment
	extra_enchantment = source.extra_enchantment
	base_crit_bonus = source.base_crit_bonus
	crit_spread_offset = source.crit_spread_offset
	critical_flower_power = source.critical_flower_power
	sine_amplitude = source.sine_amplitude
	sine_frequency = source.sine_frequency
	sine_use_cos = source.sine_use_cos


func apply_to(shot: BaseShot) -> void:
	shot.damage = damage
	shot.speed = speed
	shot.atk_range = atk_range
	shot.extra_reload = extra_reload
	shot.use_spread = use_spread
	shot.spread_angle = spread_angle
	shot.spread_shot_enabled = spread_shot_enabled
	shot.satellite_enabled = satellite_enabled
	shot.self_damage_multiplier = self_damage_multiplier
	shot.self_speed_multiplier = self_speed_multiplier
	shot.self_range_multiplier = self_range_multiplier
	shot.boomerang_power = boomerang_power
	shot.boomerang_first_leg_mult = boomerang_first_leg_mult
	shot.hack = hack
	shot.ricochet = ricochet
	shot.penetration = penetration
	shot.aoe_radius = aoe_radius
	shot.enchantment = enchantment
	shot.extra_enchantment = extra_enchantment
	shot.base_crit_bonus = base_crit_bonus
	shot.crit_spread_offset = crit_spread_offset
	shot.critical_flower_power = critical_flower_power
	shot.sine_amplitude = sine_amplitude
	shot.sine_frequency = sine_frequency
	shot.sine_use_cos = sine_use_cos
