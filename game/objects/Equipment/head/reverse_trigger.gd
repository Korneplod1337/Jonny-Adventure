extends Base_equip

const CHARGE_TIME := 3.0
const BURST_TIME := 0.5
const PARTIAL_DELAY := 0.2


func effect_on() -> void:
	install_stats([StatModifier.scale_by(&"fire_rate", 1.0 / 1.2)])


func effect_off() -> void:
	remove_stats()
	if not has_promoted_copy():
		get_player().trigger.reset(get_player())


func promote_effect(player: Node) -> void:
	player.effects.promote_source(_stat_source())


class ChargeDisplay extends Node2D:
	var fill := Line2D.new()

	func _init() -> void:
		# Line2D is also visible in the guest's world snapshots after Promotion.
		var background := Line2D.new()
		background.width = 5.0
		background.default_color = Color("321e3c")
		background.points = PackedVector2Array([Vector2(-17, -49), Vector2(17, -49)])
		add_child(background)
		fill.width = 3.0
		fill.points = PackedVector2Array([Vector2(-16, -49), Vector2(-16, -49)])
		add_child(fill)

	func show_charge(fraction: float, releasing: bool) -> void:
		fill.default_color = Color("fff4b1") if fraction >= 1.0 or releasing else Color("ff9646")
		fill.set_point_position(1, Vector2(-16 + roundf(32 * fraction), -49))


class Trigger:
	var charge := 0.0
	var stored := 0.0
	var burst := 0
	var sent := 0
	var elapsed := 0.0
	var recovery := 0.0
	var partial := false
	var direction := Vector2.ZERO
	var display: ChargeDisplay
	var weapon: PackedScene
	var pellets := 1
	var offsets: Array[float] = []
	var attack: WeaponAttack
	var heal: StealLifeAbility.HealCharge

	func reset(player: Node) -> void:
		charge = 0.0
		stored = 0.0
		burst = 0
		sent = 0
		elapsed = 0.0
		recovery = 0.0
		partial = false
		offsets.clear()
		attack = null
		heal = null
		if is_instance_valid(display):
			display.hide()
			display.queue_free()
			display = null
		if player.head_id == "Reverse_Trigger" and is_instance_valid(player.head_sprite):
			player.head_sprite.frame = 0

	func _sync_weapon(player: Node) -> bool:
		if weapon == player.shot_scene:
			return weapon != null
		reset(player)
		weapon = player.shot_scene
		if weapon == null:
			return false
		# The first charge already uses the new weapon's reload multiplier.
		var probe: BaseShot = weapon.instantiate()
		probe.player = player
		probe._configure_weapon()
		pellets = probe.pellet_count
		player._update_weapon_reload(player.charged_reload(probe))
		probe.free()
		return true

	func advance(player: Node, delta: float, held: bool) -> bool:
		if not _sync_weapon(player):
			return false
		var fired := false
		if burst > 0:
			elapsed += delta
			fired = _release(player)
			if elapsed + 0.000001 < BURST_TIME:
				_show(player)
				return fired
			delta = maxf(0.0, elapsed - BURST_TIME)
			var penalty := PARTIAL_DELAY if partial else 0.0
			reset(player)
			recovery = penalty
		return _advance_idle(player, delta, held) or fired

	# While attacks are temporarily locked (floor transition), geometry cannot fire,
	# but holding the button must not lose the charge.
	func hold_locked(player: Node, delta: float) -> void:
		if burst > 0 or recovery > 0.0 or delta <= 0.0 or not _sync_weapon(player):
			return
		_charge(player, delta)

	func _advance_idle(player: Node, delta: float, held: bool) -> bool:
		if recovery > 0.0:
			var waited := minf(delta, recovery)
			recovery -= waited
			delta -= waited
			if recovery > 0.000001:
				return false
			recovery = 0.0
		if held:
			if delta > 0.0 or charge > 0.0:
				_charge(player, delta)
			return false
		if charge > 0.0:
			_prepare_burst(player)
			_show(player)
			return _release(player)
		return false

	func _charge(player: Node, delta: float) -> void:
		direction = player.shot_direction
		var step := minf(delta, CHARGE_TIME - charge)
		charge += step
		stored += step / maxf(player.fire_rate, 0.000001)
		_show(player)

	func _prepare_burst(player: Node) -> void:
		partial = charge + 0.000001 < CHARGE_TIME
		burst = maxi(1, ceili(stored - 0.000001))
		if player.equipment_copies("One_Bullet_Cult") > 0:
			burst = 1
			return
		if player.shot_id == "Solaris":
			offsets.resize(1 + player.equipment_copies("Double_Shots"))
			burst *= offsets.size()
			return
		# Flatten pellets, character volleys and repeats into one timeline.
		# A group still consumes a single first-shot bonus / Steal Life charge.
		var spread: float = 0.0 if player.Surestrike else player.spread
		var step := spread / maxi(1, pellets if pellets % 2 == 0 else pellets - 1)
		for angle in player.charged_shot_angles():
			for repeat in 1 + player.equipment_copies("Double_Shots"):
				for pellet in pellets:
					offsets.append(deg_to_rad(angle + step * (pellet - (pellets - 1) * 0.5)))
		burst *= offsets.size()

	func _release(player: Node) -> bool:
		# Use absolute deadlines so long frames do not extend the burst.
		var previous := sent
		while sent < burst and elapsed + 0.000001 >= BURST_TIME * sent / maxi(1, burst - 1):
			if offsets.is_empty():
				player.fire(direction)
			elif player.shot_id == "Solaris":
				var aura := SolarisShot.ensure_for_player(player)
				if aura:
					if sent % offsets.size() == 0:
						aura._tick_aura()
					else:
						aura.repeat_charged_pulse()
			else:
				var index := sent % offsets.size()
				if index == 0:
					attack = player.begin_weapon_attack()
					heal = player.take_weapon_heal_charge()
				var shot: BaseShot = player._spawn_weapon_shot(direction, false, offsets[index], heal, attack, true)
				if shot and index == 0:
					player._update_weapon_reload(player.charged_reload(shot))
			sent += 1
		return sent != previous

	func _show(player: Node) -> void:
		if not is_instance_valid(display):
			display = ChargeDisplay.new()
			display.z_index = 24
			player.add_child(display)
		var fraction := charge / CHARGE_TIME
		if burst > 0:
			fraction *= maxf(0.0, 1.0 - elapsed / BURST_TIME)
		display.show_charge(fraction, burst > 0)
		# Each direction in Reverse_Trigger.tres runs from empty to full.
		# Promotion keeps the gauge without changing another helmet's frames.
		if player.head_id == "Reverse_Trigger":
			var sprite: AnimatedSprite2D = player.head_sprite
			var last := sprite.sprite_frames.get_frame_count(sprite.animation) - 1
			sprite.frame = mini(last, floori(fraction * last + 0.000001))
