extends Control

const PLAYER_SCENES := preload("res://game/player/character_scenes.gd").BY_ID
const HEART_ICON := preload("res://game/HUD/HeartIcon.tscn")
const HUD_SCENE := preload("res://game/HUD/HUD.tscn")
const HEART_ANIMATIONS := [&"empty", &"red", &"green", &"blue", &"black", &"special"]
# База, эталон, шаг оценки. Отрицательный шаг означает, что меньшая база лучше.
const BASE_RATINGS := {
	"SpeedGrade": [&"base_move_speed", 250.0, 25.0],
	"LuckGrade": [&"base_luck", 0.2, 0.1],
	"MagicGrade": [&"base_magic", 0.0, 0.15],
	"DamageGrade": [&"base_damage", 25.0, 7.0],
	"AccuracyGrade": [&"base_spread", 14.0, -8.0],
	"RangeGrade": [&"base_range", 150.0, 15.0],
	"FireRateGrade": [&"base_fire_rate", 0.5, -0.15],
}
# Связывает каждый значок с игровым уровнем и его набором кадров в HUD.
const LEVEL_ICONS := {
	"HP": [&"hit_points_level", "Brown_Stat"],
	"Speed": [&"move_speed_level", "Blue_Stat"],
	"Luck": [&"luck_level", "Green_stat"],
	"Magic": [&"magic_level", "Pink_Stat"],
	"Damage": [&"damage_level", "Red_Stat"],
	"Accuracy": [&"spread_level", "Yellow_Stat"],
	"Range": [&"range_level", "Purple_Stat"],
	"FireRate": [&"fire_rate_level", "Sea_Stat"],
}

@onready var _hearts: HBoxContainer = $StartingHealth/Hearts
@onready var _no_hearts: Label = $StartingHealth/NoHearts
@onready var _base_stats: GridContainer = $BaseStats
@onready var _weapon: Sprite2D = $StartingEquipment/Weapon
@onready var _ability: Sprite2D = $StartingEquipment/Ability
@onready var _levels: GridContainer = $StartingLevels/Gems
@onready var _trait: PanelContainer = $Trait
@onready var _trait_label: Label = $Trait/Name

var _hud_frames: Dictionary[String, SpriteFrames] = {}


func show_character(entry: CharacterSelectEntry) -> void:
	var player_scene: PackedScene = PLAYER_SCENES.get(entry.id)
	if player_scene == null:
		hide()
		return

	# Читаем сцену вне дерева: без старта забега и выдачи экипировки.
	var player := player_scene.instantiate() as Jonny
	_render_health(player.get_starting_health_icons())
	_render_ratings(player)
	_render_levels(player)
	_weapon.texture = _equipment_icon(player._get_start_weapon_scene()) if player.start_weapon else null
	_ability.texture = _equipment_icon(player._get_start_ability_scene()) if player.start_ability else null
	_trait_label.text = entry.trait_name
	_trait.visible = not entry.trait_name.is_empty()
	player.free()
	show()


func _render_health(health: Array) -> void:
	for child in _hearts.get_children():
		_hearts.remove_child(child)
		child.queue_free()
	_no_hearts.visible = health.is_empty()
	for half in health:
		var icon := HEART_ICON.instantiate() as Control
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hearts.add_child(icon)
		var sprite: AnimatedSprite2D = icon.get_node("AnimatedSprite2D")
		sprite.animation = HEART_ANIMATIONS[half["type"]]
		sprite.frame = half["side"]


func _render_ratings(player: Jonny) -> void:
	for grade_name: String in BASE_RATINGS:
		var rating: Array = BASE_RATINGS[grade_name]
		var difference := float(player.get(rating[0])) - float(rating[1])
		var grade := clampi(roundi(difference / float(rating[2])), -3, 3)
		var mark := "+" if grade > 0 else "-"
		var label: Label = _base_stats.get_node(grade_name)
		label.text = mark.repeat(absi(grade))


func _render_levels(player: Jonny) -> void:
	if _hud_frames.is_empty():
		var hud := HUD_SCENE.instantiate()
		var panel := hud.get_node("HUD/StatsPanel")
		for icon_name: String in LEVEL_ICONS:
			var source: AnimatedSprite2D = panel.get_node(LEVEL_ICONS[icon_name][1])
			_hud_frames[icon_name] = source.sprite_frames
		hud.free()

	for icon_name: String in LEVEL_ICONS:
		var icon: TextureRect = _levels.get_node(icon_name)
		var frames := _hud_frames[icon_name]
		var animation := frames.get_animation_names()[0]
		var level := int(player.get(LEVEL_ICONS[icon_name][0]))
		var frame := clampi(level - 1, 0, frames.get_frame_count(animation) - 1)
		icon.texture = frames.get_frame_texture(animation, frame)


func _equipment_icon(equipment_scene: PackedScene) -> Texture2D:
	var equipment := equipment_scene.instantiate()
	var icon: Texture2D = equipment.get("equip_icon")
	equipment.free()
	return icon
