extends Node2D

## Presentation only: no dungeons, AI, loot rolls or damage are simulated here.
const Display := preload("res://coop/party_display.gd")
const RitualFX := preload("res://coop/ritual_fx.gd")
const Ritual := preload("res://coop/ritual.gd")
const ROOM_FONT := preload("res://Fonts/JonnyAdventureFont.ttf")
var hud := preload("res://game/HUD/HUD.tscn").instantiate()
var party := Display.new()
var world_labels := Node2D.new()
var prompt := Label.new()
var ritual_hint := Label.new()
var picture := TextureRect.new()
var room := {}
var state := {}
var textures := {}
var shot_kind := BaseShot.FireSfxKind.TEAR
var ordered := []
var last_positions := {}
var blend := 1.0
var seq := 0
var pending := []
var dt := 0.0
var predicted := Vector2.ZERO
var motion := Vector2.ZERO
var correction := Vector2.ZERO
var shot_clock := 0.0
var flashes := []
var last_packet := 0
var camera := Transform2D.IDENTITY


func _ready() -> void:
	add_child(world_labels)
	prompt.add_theme_font_override("font", Display.FONT)
	prompt.add_theme_font_size_override("font_size", 16)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prompt)
	Ritual.setup_hint(ritual_hint)
	add_child(ritual_hint)
	hud.network_view = true
	add_child(hud)
	hud.hide()
	party.local_index = 1
	hud.add_child(party)
	hud.add_child(picture)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2(1280, 720)
	picture.hide()
	Coop.client_ready(self)


func _input(event: InputEvent) -> void:
	if not Coop.playing:
		return
	if state.get("ended", "") != "":
		if event.is_action_pressed("Escape") or event.is_action_pressed("button_L"):
			Coop.leave()
		return
	if state.get("watch", false):
		if event.is_action_pressed("button_E") or (event is InputEventMouseButton and event.pressed):
			Coop.action.rpc_id(1, "talk")
		return
	if event.is_action_pressed("Escape"):
		hud._toggle_pause()
	elif Coop.local_pause and event.is_action_pressed("button_L"):
		Coop.leave()
	elif event.is_action_pressed("tab_button") and not hud.ui_locked and not Coop.local_pause:
		hud._toggle_full_ui()
	elif event.is_action_released("give"):
		Coop.action.rpc_id(1, "release")
	elif not Coop.local_pause:
		if event.is_action_pressed("give"):
			Coop.action.rpc_id(1, "give")
		elif event.is_action_pressed("Ability"):
			Coop.action.rpc_id(1, "ability")
		elif event.is_action_pressed("button_E"):
			Coop.action.rpc_id(1, "use")


func describe(data: Dictionary) -> void:
	if data.has("textures"):
		for id in data.textures:
			textures[id] = Display.safe_texture(data.textures[id])
		return
	if not data.has("tiles"):
		_update_loadout(data)
		return
	if room.get("location", -1) != data.location:
		SoundManager.play_location_music(data.location)
	room = data
	state = {}
	textures.clear()
	last_positions.clear()
	pending.clear()
	flashes.clear()
	party.members.clear()
	world_labels.hide()
	prompt.hide()
	ritual_hint.hide()
	for tile in room.tiles:
		if not textures.has(tile[0]):
			textures[tile[0]] = Display.safe_texture(tile[0])


func _update_loadout(data: Dictionary) -> void:
	if data.has("inventory"):
		var items := []
		for entry in data.inventory:
			items.append({"icon": Display.safe_texture(entry[0]), "count": entry[1], "tooltip": entry[2]})
		hud.set_network_inventory(items, data.glasses)
		party.partner_items = data.partner_items
	if data.has("levels"):
		hud._on_player_stats_changed.callv(data.levels)
		hud._on_player_bonuses_changed.callv(data.bonuses)
		if hud._shown_stat_frames.is_empty():
			hud._remember_stat_frames()
	if data.has("badges"):
		hud._secret_status.set_lines(data.badges)
	if not data.has("gear"):
		return
	var gear: Dictionary = data.gear
	var slots := [hud.HeadSlot, hud.ChestSlot, hud.BootsSlot, hud.WeaponSlot, hud.AbilitySlot]
	var enchantment := EquipManager.restore_enchantment(gear.enchantment)
	shot_kind = BaseShot.FireSfxKind.TEAR
	for i in slots.size():
		var slot: InventorySlotAlt = slots[i]
		var scene := EquipManager.get_equipment_scene(gear.ids[i])
		if not scene:
			slot.set_icon(null)
			slot.set_tooltip("")
			continue
		var pickup := scene.instantiate()
		var tip: String = pickup.equip_tooltip
		if pickup is BaseShot_equip:
			if enchantment:
				tip += enchantment.get_tooltip_text()
			if pickup.projectile:
				var shot = pickup.projectile.instantiate()
				shot_kind = shot.fire_sfx_kind
				shot.free()
		slot.set_icon(pickup.equip_icon)
		slot.set_tooltip(tip)
		pickup.free()
	hud.WeaponSlot.set_enchantment(enchantment)
	hud.set_ability_hud_active(hud.AbilitySlot.icon.texture != null)
	if gear.promotion != null:
		hud.show_promotion_slots(gear.promotion)
	else:
		hud.get_node("HUD/EquipPanel/PromotionSlots").hide()


func _update_hud() -> void:
	hud.show()
	picture.visible = state.watch
	party.members = state.members.duplicate(true)
	hud.vitals.set_health(state.members[1].hp)
	hud.vitals.set_coins(state.members[1].coins)
	hud.AbilitySlot.set_cooldown_progress(state.cooldown)
	if hud._minimap_text != room.map or hud._minimap_level != state.map_level:
		hud.update_minimap(room.map, state.map_level)
	if hud.ui_locked != state.ui_locked:
		hud.set_ui_locked(state.ui_locked)
	hud.set_boss_ratios(state.bosses)
	hud._fog_overlay.visible = state.fog
	hud.toxic_color.visible = state.toxic
	if state.effect.is_empty():
		hud.hide_boss_effect()
	elif not hud.effect_label.visible or hud.effect_label.text != state.effect[0] \
			or hud.effect_label.label_settings.font_color != state.effect[1]:
		hud.show_boss_effect(state.effect[0], state.effect[1])
	if state.ended and not hud._is_run_ended():
		var result: Array = state.results
		if state.ended == "Game over":
			hud.show_death_menu(result[0], result[1], result[2])
		else:
			hud.show_victory_menu(result[3], false, result[1], result[2], result[0])


func _update_labels() -> void:
	world_labels.show()
	var i := 0
	for line in state.labels:
		# Older hosts can send a null transform when a training target is hit.
		# Guard before the typed assignment: release builds omit type checks.
		if not line is Array or line.size() != 9 or not line[0] is Transform2D or not line[0].is_finite():
			continue
		if i >= world_labels.get_child_count():
			var node := Label.new()
			node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			world_labels.add_child(node)
		var label: Label = world_labels.get_child(i)
		i += 1
		var transform: Transform2D = line[0]
		label.position = transform.origin
		label.rotation = transform.get_rotation()
		label.scale = transform.get_scale()
		label.text = line[1]
		label.horizontal_alignment = line[3]
		label.vertical_alignment = line[4]
		var font: Font = ROOM_FONT if line[5] == ROOM_FONT.resource_path else Display.FONT
		if label.get_theme_font("font") != font:
			label.add_theme_font_override("font", font)
		var size_px := maxi(2, int(line[6]) + (int(line[6]) & 1))
		if label.get_theme_font_size("font_size") != size_px:
			label.add_theme_font_size_override("font_size", size_px)
		label.modulate = line[7]
		label.autowrap_mode = line[8]
		label.size = line[2]
	while world_labels.get_child_count() > i:
		world_labels.get_child(-1).free()
	ritual_hint.visible = state.prompt == Ritual.HINT
	prompt.visible = not ritual_hint.visible and not state.prompt.is_empty()
	if prompt.visible:
		prompt.text = state.prompt
		prompt.size = Vector2(154, 30)


func watch(jpeg: PackedByteArray) -> void:
	if jpeg.size() > 512000:
		return
	var frame := Image.new()
	if frame.load_jpg_from_buffer(jpeg) == OK:
		if not picture.texture:
			picture.texture = ImageTexture.create_from_image(frame)
		else:
			picture.texture.update(frame)


func receive(packet: PackedByteArray) -> void:
	var raw := packet.decompress_dynamic(4194304, FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty():
		return
	var data: Variant = bytes_to_var(raw)
	if not data is Dictionary or data.epoch != room.get("epoch") or data.seq <= state.get("seq", 0):
		return
	last_packet = Time.get_ticks_msec()
	last_positions.clear()
	if not state.is_empty():
		for sprite in state.sprites:
			last_positions[sprite[7]] = sprite[2].origin
	var was := predicted + correction
	state = data
	blend = 0.0
	ordered = data.sprites.duplicate()
	for tile in room.tiles:
		ordered.append([tile[3], tile[0], tile[2], Rect2(Vector2.ZERO, tile[1].size), tile[1], Color.WHITE, 0, 0])
	for shape in data.shapes:
		ordered.append([shape[0], null, shape[1], shape[2], shape[3], shape[4]])
	# Keep tree order for equal z indices (body, equipment, head).
	var layers := {}
	for item in ordered:
		if not layers.has(item[0]):
			layers[item[0]] = []
		layers[item[0]].append(item)
	var keys := layers.keys()
	keys.sort()
	ordered.clear()
	for key in keys:
		ordered.append_array(layers[key])
	_update_hud()
	_update_labels()
	while not pending.is_empty() and pending.front()[0] <= state.ack:
		pending.pop_front()
	authoritative_pos = state.members[1].pos
	predicted = authoritative_pos
	motion = state.velocity
	for cmd in pending:
		_predict(cmd[1], cmd[2])
	correction = was - predicted if was.distance_to(predicted) < 70 and not last_positions.is_empty() else Vector2.ZERO


func _predict(dir: Vector2, delta: float) -> void:
	if state.locked or state.paused or state.members[1].state not in [0, 2]:
		return
	var target: Vector2 = dir * state.speed
	if state.ice and state.members[1].state == 0:
		motion = motion.move_toward(target, delta * state.speed * (2 if dir == Vector2.ZERO else 1))
	else:
		motion = target
	for normal in state.normals:
		if motion.dot(normal) < 0:
			motion = motion.slide(normal)
	predicted += motion * delta
	predicted = predicted.clamp(room.bounds.position, room.bounds.end)


func _process(delta: float) -> void:
	queue_redraw()
	if not Coop.playing or state.is_empty():
		return
	blend = minf(1, blend + delta * 30)
	correction *= exp(-24.0 * delta)
	var blocked: bool = Coop.local_pause or state.watch or state.paused
	var movement := Vector2.ZERO if blocked else Coop.controls(false)
	var aim := Vector2.ZERO if blocked else Coop.controls(true)
	dt += delta
	if dt >= 1.0 / 60:
		seq += 1
		Coop.move.rpc_id(1, seq, movement, aim)
		dt = 0
	pending.append([seq + (1 if dt > 0 else 0), movement, delta])
	if pending.size() > 32:
		pending.pop_front()
	_predict(movement, delta)
	shot_clock -= delta
	if aim != Vector2.ZERO and shot_clock <= 0 and not state.shoot_locked and state.members[1].state == 0 and state.attack <= 0.06:
		shot_clock = maxf(0.04, state.fire_rate)
		flashes.append([predicted + Vector2.UP * 30, aim, 0.0, seq])
		match shot_kind:
			BaseShot.FireSfxKind.GUN: SoundManager.play_gun_shot()
			BaseShot.FireSfxKind.TEAR: SoundManager.play_tear_shot()
			BaseShot.FireSfxKind.SLASH: SoundManager.play_slash()
	for flash in flashes:
		flash[2] += delta
	flashes = flashes.filter(func(f): return f[2] < 0.14 and f[3] >= state.ack)
	var center := predicted + correction
	var half: Vector2 = Vector2(640, 360) / state.zoom
	var limits: Rect2 = room.bounds
	for i in 2:
		center[i] = clampf(center[i], limits.position[i] + half[i], limits.end[i] - half[i]) \
			if limits.size[i] >= 2 * half[i] else limits.get_center()[i]
	camera = Transform2D(0, state.zoom, 0, Vector2(640, 360) - center * state.zoom)
	if state.intro != null:
		camera = state.intro
	world_labels.transform = camera
	var pos := predicted + correction
	prompt.scale = camera.get_scale()
	prompt.position = camera * (pos - Vector2(prompt.size.x / 2, 63))
	ritual_hint.scale = prompt.scale
	ritual_hint.position = camera * (pos - Vector2(148, 114))
	if state.fog:
		hud._fog_overlay.material.set_shader_parameter("player_center", camera * (pos + Vector2(0, -16)))
		hud._fog_overlay.material.set_shader_parameter("in_boss_room", state.boss_room)
	party.expanded = hud.ui_open and not Coop.local_pause
	party.screen = camera
	party.members[1].pos = pos
	party.queue_redraw()


func _draw() -> void:
	if state.is_empty():
		draw_string(Display.FONT, Vector2(490, 350), "Entering dungeon...", HORIZONTAL_ALIGNMENT_LEFT, -1, 32)
		return
	for s in ordered:
		var transform: Transform2D = s[2]
		if s[1] == null:
			draw_set_transform_matrix(camera * transform)
			if s[5] > 0:
				draw_polyline(s[3], s[4], s[5])
			else:
				draw_colored_polygon(s[3], s[4])
			continue
		var tex: Texture2D = textures.get(s[1])
		if not tex:
			continue
		if s[6] == 2:
			transform.origin += predicted + correction - authoritative_pos
		elif last_positions.has(s[7]):
			transform.origin = last_positions[s[7]].lerp(transform.origin, blend)
		if s[6]:
			var strength := RitualFX.outline_strength(party.members[s[6] - 1].ritual)
			if strength > 0:
				RitualFX.outline(self, camera * transform, tex, s[3], s[4], strength)
		draw_set_transform_matrix(camera * transform)
		draw_texture_rect_region(tex, s[3], s[4], s[5])
	draw_set_transform_matrix(camera)
	for f in flashes:
		draw_circle(f[0] + f[1] * (24 + f[2] * 370), 5, Color("ffcd77"))
	for i in 2:
		var p = party.members[i]
		if p.ritual > 0:
			RitualFX.paint(self, p.pos, party.members[1 - i].pos, p.ritual)
		if p.flash > 0:
			RitualFX.burst(self, p.pos, p.flash)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_interface()


var authoritative_pos := Vector2.ZERO


func _text(point: Vector2, text: String, size_px := 32) -> void:
	draw_string_outline(Display.FONT, point, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color.BLACK)
	draw_string(Display.FONT, point, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px)


func _draw_interface() -> void:
	var p = state.members[1]
	if p.state != 0:
		_text(Vector2(170, 134), ["", "DOWNED", "SPECTATING", "DEAD"][p.state], 16)
	if Time.get_ticks_msec() - last_packet > 900:
		_text(Vector2(525, 240), "Waiting for host...")
