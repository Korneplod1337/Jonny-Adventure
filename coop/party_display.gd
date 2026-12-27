extends Control

const FONT := preload("res://Fonts/JonnyAdventureFont2.ttf")
const Vitals := preload("res://game/HUD/player_vitals.gd")
const COLORS := [Color("ffb36b"), Color("45318f")]
const PANEL := Rect2(525, 42, 230, 101)
var hearts: SpriteFrames
var textures := {}
var members := []
var hover_area := Control.new()
var expanded := false:
	set(value):
		expanded = value
		hover_area.visible = value
		if value and members.size() == 2:
			hover_area.position.y = 96 if members[local_index].hp.size() >= 13 else PANEL.position.y
var partner_items := []
var local_index := 0
var screen := Transform2D.IDENTITY
var notification := ""
var until := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_area.position = PANEL.position
	hover_area.size = PANEL.size
	hover_area.hide()
	add_child(hover_area)
	texture_filter = TEXTURE_FILTER_NEAREST
	var icon := Vitals.HEART.instantiate()
	hearts = icon.get_node("AnimatedSprite2D").sprite_frames
	icon.free()


static func item_icons(p: Node) -> Array:
	var items := []
	for item in p.inventory.items:
		if item.icon:
			items.append([item.icon.resource_path, item.count])
	return items


static func capture(p: Node) -> Dictionary:
	var hp := Vitals.heart_types(p._build_hp_array())
	return {"name": p.player_name, "hp": hp, "state": p.life_state, "coins": p.wallet,
		"pos": p.global_position, "away": p.away,
		"ritual": p.ritual.progress(), "flash": p.ritual.flash}


func notice(message: String) -> void:
	notification = message
	until = Time.get_ticks_msec() + 4000


func text_at(point: Vector2, value: String, size_px := 32, color := Color.WHITE) -> void:
	draw_string_outline(FONT, point, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color.BLACK)
	draw_string(FONT, point, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func icons(items: Array, panel: Rect2) -> void:
	var step := mini(37, floori((415 - panel.end.y) / maxf(1, ceilf(items.size() / 8.0))))
	var origin := Vector2(panel.get_center().x - mini(8, items.size()) * step * 0.5, panel.end.y + 4).round()
	for i in items.size():
		var path: String = items[i][0]
		if not textures.has(path):
			textures[path] = safe_texture(path)
		if textures[path]:
			var point := origin + Vector2(i % 8, floori(i / 8.0)) * step
			draw_rect(Rect2(point, Vector2.ONE * (step - 1)), Color("181328ee"))
			draw_texture_rect(textures[path], Rect2(point, Vector2.ONE * (step - 3)), false)
			if items[i][1] > 1:
				text_at(point + Vector2(step - 15, step - 5), str(items[i][1]), 16)


static func safe_texture(path: String) -> Texture2D:
	if not path.begins_with("res://") or ".." in path or path.get_extension().to_lower() not in ["png", "jpg", "webp", "svg"]:
		return null
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func health(p: Dictionary, point: Vector2, width: float) -> void:
	if p.away or p.state != 0:
		text_at(point + Vector2(0, 20), "OFFLINE" if p.away else ["", "DOWNED", "SPECTATING", "DEAD"][p.state], 16)
		return
	if p.hp.is_empty():
		text_at(point + Vector2(0, 20), "Joaquin", 16)
		return
	for i in p.hp.size():
		var tex := hearts.get_frame_texture(Vitals.TYPES[p.hp[i]], i % 2)
		draw_texture_rect(tex, Rect2(point + Vector2(i * width, 0), Vector2(width, width * 2)), false)


func hovering_partner() -> bool:
	return expanded and members.size() == 2 and get_viewport().gui_get_hovered_control() == hover_area


func _draw() -> void:
	if Time.get_ticks_msec() < until and not hovering_partner():
		text_at(Vector2(490, 180), notification)
	if members.size() != 2:
		return
	var other: Dictionary = members[1 - local_index]
	if members[0].name == members[1].name and not members[1].away:
		var dist: float = members[0].pos.distance_to(members[1].pos)
		if dist < 225:
			for i in 2:
				var color: Color = COLORS[i]
				color.a = 1 - smoothstep(145, 225, dist)
				var tip: Vector2 = screen * members[i].pos + Vector2((i * 2 - 1) * 9 if dist < 25 else 0, -72)
				if not get_viewport_rect().grow(12).has_point(tip):
					continue # Actors are parked far outside the map during a floor change.
				draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-7, -9), tip + Vector2(7, -9)]), color)
	if not expanded:
		return
	var panel := hover_area.get_rect()
	draw_rect(panel, Color("19132bee"))
	var left := panel.position + Vector2(14, 26)
	var title := "P%d  %s" % [2 - local_index, other.name]
	var size_px := 32 if FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x <= 204 else 24
	text_at(left, title, size_px, Color("ffcb86"))
	health(other, left + Vector2(0, 6), minf(13, 200.0 / maxi(1, other.hp.size())))
	text_at(left + Vector2(0, 61), "Coins: %d" % other.coins, 32)
	if hovering_partner():
		icons(partner_items, panel)
