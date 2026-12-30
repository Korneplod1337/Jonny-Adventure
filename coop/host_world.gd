extends "res://coop/party_display.gd"

## Send presentation data, never instanced scripts. Reliable room/texture
## definitions are followed by self-contained snapshots of the active room.
var dungeon: Node
var serial := 0
var epoch := 0
var current := 0
var seen := {}
var definitions := {}
var timer := 0.0
var watch_timer := 0.0
var sprites := []
var shapes := []
var labels := []
var p2: Node2D
var bounds: Rect2
var screen_clock := 0.0
var inventory_dirty := true
var levels_dirty := true
var last_gear := {}
var last_badges := []


func _ready() -> void:
	super()
	dungeon = get_parent().get_parent()
	p2 = DungeonManager.members[1]
	dungeon.player.inventory.changed.connect(_inventory_changed)
	p2.inventory.changed.connect(_inventory_changed)
	p2.alchemists_glasses_changed.connect(_inventory_changed)
	p2.stats_changed.connect(_levels_changed.unbind(8))
	p2.bonuses_changed.connect(_levels_changed.unbind(8))
	_inventory_changed()


func _inventory_changed() -> void:
	partner_items = item_icons(p2)
	inventory_dirty = true
	levels_dirty = true


func _levels_changed() -> void:
	levels_dirty = true


func reset_stream() -> void:
	current = 0
	timer = 0
	last_gear = {}
	last_badges = []
	_inventory_changed()


func _process(delta: float) -> void:
	screen_clock += delta
	if screen_clock < 1.0 / 60 or not is_instance_valid(p2):
		return
	screen_clock = 0
	members = [capture(dungeon.player), capture(p2)]
	expanded = get_parent().ui_open and not Coop.local_pause
	screen = get_viewport().canvas_transform
	queue_redraw()


func _room(room: Node2D) -> void:
	current = room.get_instance_id()
	epoch += 1
	seen.clear()
	definitions.clear()
	var camera: Camera2D = p2.get_node("Camera2D")
	bounds = Rect2(camera.limit_left, camera.limit_top, camera.limit_right - camera.limit_left,
		camera.limit_bottom - camera.limit_top)
	var layout := {}
	for key in dungeon.rooms:
		var cell = dungeon.rooms[key]
		layout[key] = [cell.type, cell.exits.keys(), cell.scene.scene_file_path if is_instance_valid(cell.scene) else ""]
	var tiles := []
	for layer in room.find_children("*", "TileMapLayer", true, false):
		if not layer.visible or not layer.tile_set:
			continue
		for cell in layer.get_used_cells():
			var source = layer.tile_set.get_source(layer.get_cell_source_id(cell))
			if source is TileSetAtlasSource and source.texture:
				var region: Rect2 = source.get_tile_texture_region(layer.get_cell_atlas_coords(cell))
				var point: Vector2 = layer.map_to_local(cell) - region.size * 0.5
				tiles.append([source.texture.resource_path, region, layer.global_transform.translated_local(point), layer.z_index])
	var description := {"epoch": epoch, "floor": dungeon.current_floor,
		"location": dungeon._location_preset_index(), "layout": layout, "room": dungeon.current_room_pos,
		"map": dungeon.build_minimap_text(), "bounds": bounds, "tiles": tiles}
	Coop.room_description.rpc_id(Coop.partner, var_to_bytes(description).compress(FileAccess.COMPRESSION_DEFLATE))


func _texture(tex: Texture2D) -> int:
	var path := tex.resource_path
	if not seen.has(path):
		seen[path] = seen.size() + 1
		definitions[seen[path]] = path
	return seen[path]


func _collect(n: Node, z := 0, tint := Color.WHITE, actor := 0) -> void:
	if n is Label and not actor and n.visible and n.text:
		var settings: LabelSettings = n.label_settings
		var font: Font = settings.font if settings and settings.font else n.get_theme_font("font")
		var size_px: int = settings.font_size if settings else n.get_theme_font_size("font_size")
		var color: Color = settings.font_color if settings else n.get_theme_color("font_color")
		# Label is a Control: only Node2D exposes global_transform as a property.
		labels.append([n.get_global_transform(), n.text, n.size, n.horizontal_alignment, n.vertical_alignment,
			font.resource_path, size_px, color * tint * n.modulate * n.self_modulate, n.autowrap_mode])
	if n is CanvasLayer or n.is_queued_for_deletion() or n is Control:
		return
	if n is CanvasItem:
		if not n.visible:
			return
		z = n.z_index + (z if n.z_as_relative else 0)
		tint *= n.modulate
	if n is Sprite2D or n is AnimatedSprite2D:
		var tex: Texture2D
		var src := Rect2()
		if n is Sprite2D:
			tex = n.texture
			if tex:
				src = n.region_rect if n.region_enabled else Rect2(Vector2.ZERO, tex.get_size())
				src.size /= Vector2(n.hframes, n.vframes)
				src.position += Vector2(n.frame_coords) * src.size
		elif n.sprite_frames and n.sprite_frames.has_animation(n.animation) and n.sprite_frames.get_frame_count(n.animation) > n.frame:
			tex = n.sprite_frames.get_frame_texture(n.animation, n.frame)
			if tex:
				src.size = tex.get_size()
		if tex:
			var dst := Rect2(n.offset, src.size)
			if n.centered:
				dst.position -= dst.size * 0.5
			if n.flip_h:
				dst.size.x *= -1
			if n.flip_v:
				dst.size.y *= -1
			while tex is AtlasTexture:
				src.position += tex.region.position
				tex = tex.atlas
			if tex:
				sprites.append([z, _texture(tex), n.global_transform, dst, src, tint * n.self_modulate, actor, n.get_instance_id()])
	elif n is Polygon2D and n.polygon.size() >= 3:
		shapes.append([z, n.global_transform, n.polygon, n.color * tint, 0.0])
	elif n is Line2D and n.points.size() > 1:
		shapes.append([z, n.global_transform, n.points, n.default_color * tint, n.width])
	for child in n.get_children():
		_collect(child, z, tint, actor)


func _send_hud_changes() -> void:
	# Deliver icons, counts and their descriptions together. They must never
	# depend on which unreliable movement snapshot arrived most recently.
	var changes := {}
	if inventory_dirty:
		inventory_dirty = false
		var items := []
		for item in p2.inventory.items:
			items.append([item.icon.resource_path if item.icon else "", item.count,
				item.tooltip2 if p2.AlchemistsGlasses else item.tooltip])
		changes.inventory = items
		changes.glasses = p2.AlchemistsGlasses
		changes.partner_items = item_icons(dungeon.player)
	if levels_dirty:
		levels_dirty = false
		changes.levels = get_parent().stat_levels(p2)
		changes.bonuses = get_parent().stat_bonuses(p2) if p2.AlchemistsGlasses else [0,0,0,0,0,0,0,0]
	var enchantment: EnchantmentResource = p2.shot_enchantment
	var gear := {
		"ids": [p2.head_id, p2.chest_id, p2.boots_id, p2.shot_id, p2.ability_id],
		"enchantment": {"name": enchantment.enchant_name, "level": enchantment.level} if enchantment else {},
		"promotion": p2.promoted_equipment if p2.promotion_used else null,
	}
	if gear != last_gear:
		last_gear = gear.duplicate(true)
		changes.gear = gear
	var badges: Array = get_parent()._secret_status.snapshot()
	if badges != last_badges:
		last_badges = badges
		changes.badges = badges
	if not changes.is_empty():
		Coop.describe.rpc_id(Coop.partner, changes)


func transmit(delta: float) -> void:
	timer -= delta
	watch_timer -= delta
	if timer > 0 or not is_instance_valid(p2) or not p2.is_inside_tree():
		return
	var watching := DialogDB.is_dialog_open or DialogDB.is_minigame_open
	timer = maxf(0, timer + 1.0 / (12 if watching else 30))
	var room: Node2D = p2.get_combat_room()
	if not room or not is_instance_valid(room):
		return
	if current != room.get_instance_id():
		_room(room)
	_send_hud_changes()
	if watching and not Coop.watch_pending and watch_timer <= 0 and DisplayServer.get_name() != "headless":
		watch_timer = 1.0 / 12
		Coop.watch_pending = true
		var image := get_viewport().get_texture().get_image()
		image.resize(800, 450, Image.INTERPOLATE_BILINEAR)
		Coop.watch.rpc_id(Coop.partner, image.save_jpg_to_buffer(0.65))
	sprites.clear()
	shapes.clear()
	labels.clear()
	for node in dungeon.get_children():
		if node is Node2D and (node == room or bounds.grow(180).has_point(node.global_position)):
			_collect(node, 0, Color.WHITE, 2 if node == p2 else (1 if node == dungeon.player else 0))
	if not definitions.is_empty():
		Coop.describe.rpc_id(Coop.partner, {"epoch": epoch, "textures": definitions})
		definitions.clear()
	serial += 1
	var prompt := ""
	if p2.is_alive() and not p2.victory_controls:
		var interactions = p2.get_node("InteractingComponents")
		var active = interactions._nearest_interaction() if interactions.can_interact else null
		if active:
			prompt = active.interact_name
		if p2.ritual.progress() > 0:
			prompt = ""
		elif p2.ritual.nearby() and not p2.floor_transition_active and not Coop.input_blocked(p2):
			prompt = p2.ritual.HINT
	var ended := ""
	var hud := get_parent()
	var results := []
	if hud._is_run_ended():
		ended = "Game over" if hud.death_menu.visible else "Victory"
		results = [p2.total_time_alive, p2.total_distance_travelled, p2.total_kills, hud.victory_location]
	var intro: bool = room.get("_intro_running") == true
	var normals := PackedVector2Array()
	if p2.is_alive():
		for i in p2.get_slide_collision_count():
			normals.append(p2.get_slide_collision(i).get_normal())
	var state := {
		"epoch": epoch, "seq": serial, "ack": Coop.ack, "members": [capture(dungeon.player), capture(p2)],
		"sprites": sprites, "shapes": shapes, "labels": labels, "bosses": hud.boss_ratios(), "speed": p2.move_speed, "ice": p2.on_ice,
		"velocity": p2.velocity, "normals": normals, "locked": p2.movement_locked or p2.walk_input_locked or p2.floor_transition_active,
		"shoot_locked": p2.is_shooting_blocked(),
		"zoom": p2.get_node("Camera2D").zoom, "prompt": prompt, "ended": ended, "watch": watching,
		"paused": get_tree().paused, "map_level": maxi(p2.minimap, dungeon.player.minimap),
		"ui_locked": watching or intro or p2.inventory.reroll_active or not results.is_empty(),
		"intro": get_viewport().canvas_transform if intro else null, "results": results,
		"fog": hud._fog_overlay.visible, "boss_room": dungeon.is_current_room_boss(), "toxic": hud.toxic_color.visible,
		"effect": [hud.effect_label.text, hud.effect_label.label_settings.font_color] if hud.effect_label.visible else [],
		"cooldown": p2.current_ability.get_cooldown_ratio() if p2.current_ability else 0.0,
		"fire_rate": p2.fire_rate, "attack": p2._attack_cooldown
	}
	var bytes := var_to_bytes(state)
	Coop.publish_frame(serial, bytes.compress(FileAccess.COMPRESSION_DEFLATE))
