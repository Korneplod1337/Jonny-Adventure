extends Node

## Включить трекинг статистики и выдачу достижений.
const TRACKING_ENABLED := GameState.RELEASE_MODE

## Боевые достижения с собственным счётчиком на один взмах или выстрел.
const WEAPON_MULTIKILL_ACHIEVEMENTS := {
	"triple_kill": {
		"name": "Triple Kill",
		"desc": "Kill at least 3 enemies with one weapon attack",
		"goal": 3,
		"menu_icon": "res://image/achievements/menu_achiv/Triple_Kill.png",
		"hud_popup": "res://image/achievements/hud_achiv/Triple_Kill_hud.png",
	},
	"quintuple_kill": {
		"name": "Rampage",
		"desc": "Kill at least 5 enemies with one weapon attack",
		"goal": 5,
		"menu_icon": "res://image/achievements/menu_achiv/Rampage.png",
		"hud_popup": "res://image/achievements/hud_achiv/Rampage_hud.png",
	},
}

## Единый реестр счётчиков.
##   desc          — подпись в меню статистики
##   show_in_menu  — показывать игроку в меню stats (false = только для разблокировок)
##   run_scoped    — счётчик забега: не пишется в сейв, сбрасывается в GameState.obnulenie()
##   custom_display — особый формат значения ("item_unlock_counts" и т.п.)
##   achievement / achievements — одно достижение или массив (несколько порогов на один счётчик)

const STATS := {
	"kills": {
		"desc": "Kills",
		"show_in_menu": true,
		"achievements": [
			{
				"id": "first_kill",
				"name": "First kill",
				"desc": "Kill 1 enemy",
				"goal": 1,
				"menu_icon": "res://image/achievements/menu_achiv/first_enemy.png",
				"hud_popup": "res://image/achievements/hud_achiv/first_enemy_hud.png",
			},
			{
				"id": "honestwork",
				"name": "Honest work",
				"desc": "Kill 150 enemies",
				"goal": 150,
				"menu_icon": "res://image/achievements/menu_achiv/honest_work.png",
				"hud_popup": "res://image/achievements/hud_achiv/honest_work_hud.png",
			},
			{
				"id": "killer",
				"name": "Killer",
				"desc": "Kill 50 enemies",
				"goal": 50,
				"menu_icon": "res://image/achievements/menu_achiv/killer.png",
				"hud_popup": "res://image/achievements/hud_achiv/killer_hud.png",
			},
		],
	},
	"nunchucks_kills": {
		"desc": "Nunchucks kills",
		"show_in_menu": false,
		"achievement": {
			"id": "jonatello",
			"name": "Jonatello",
			"desc": "Kill 10 enemies with nunchucks",
			"goal": 10,
			"menu_icon": "res://image/achievements/menu_achiv/Jonatello.png",
			"hud_popup": "res://image/achievements/hud_achiv/Jonatello_hud.png",
		},
	},
	"lifetime": {
		"desc": "Lifetime",
		"show_in_menu": true,
	},
	"distance_traveled": {
		"desc": "Distance traveled",
		"show_in_menu": true,
		"achievement": {
			"id": "long_distance",
			"name": "Far away...",
			"desc": "Runs of 10 km",
			"goal": 10000,
			"menu_icon": "res://image/achievements/menu_achiv/long_distance.png",
			"hud_popup": "res://image/achievements/hud_achiv/long_distance_hud.png",
		},
	},
	"items_equipped": {
		"desc": "Items equipped",
		"show_in_menu": true,
		"achievements": [
			{
				"id": "first_item",
				"name": "Iron luck",
				"desc": "Put on 1-st item",
				"goal": 1,
				"menu_icon": "res://image/achievements/menu_achiv/first_item.png",
				"hud_popup": "res://image/achievements/hud_achiv/first_item_hud.png",
			},
			{
				"id": "100i",
				"name": "100 items",
				"desc": "Pick up 100 items",
				"goal": 100,
				"menu_icon": "res://image/achievements/menu_achiv/100i.png",
				"hud_popup": "res://image/achievements/hud_achiv/100i_hud.png",
			},
		],
	},
	"tier2_items_picked": {
		"desc": "Tier 2 items picked",
		"show_in_menu": false,
		"achievement": {
			"id": "someluck",
			"name": "Some luck",
			"desc": "Pick up a tier 2 item",
			"goal": 1,
			"menu_icon": "res://image/achievements/menu_achiv/SomeLuck.png",
			"hud_popup": "res://image/achievements/hud_achiv/SomeLuck_hud.png",
		},
	},
	"tier3_items_picked": {
		"desc": "Tier 3 items picked",
		"show_in_menu": false,
		"achievement": {
			"id": "manyluck",
			"name": "Many luck",
			"desc": "Pick up a tier 3 item",
			"goal": 1,
			"menu_icon": "res://image/achievements/menu_achiv/ManyLuck.png",
			"hud_popup": "res://image/achievements/hud_achiv/ManyLuck_hud.png",
		},
	},
	"slot_jackpot_7": {
		"desc": "Slot machine 777",
		"show_in_menu": false,
		"achievement": {
			"id": "winner",
			"name": "Winner",
			"desc": "Hit 777 on the slot machine",
			"goal": 1,
			"menu_icon": "res://image/achievements/menu_achiv/winner.png",
			"hud_popup": "res://image/achievements/hud_achiv/winner_hud.png",
		},
	},
	"slot_empty": {
		"desc": "Slot machine empty",
		"show_in_menu": false,
		"achievement": {
			"id": "fCasino",
			"name": "Failed casino",
			"desc": "Get nothing from slot machine",
			"goal": 1,
			"menu_icon": "res://image/achievements/menu_achiv/fCasino.png",
			"hud_popup": "res://image/achievements/hud_achiv/fCasino_hud.png",
		},
	},
	"items_unlock": {
		"desc": "Items unlocked",
		"show_in_menu": true,
		"custom_display": "item_unlock_counts",
	},
	"minigame_chains_completed": {
		"desc": "Trader minigame chains completed",
		"show_in_menu": false,
		"achievement": {
			"id": "trader_minigames",
			"name": "Arcade regular",
			"desc": "Complete all three traders' minigame chains",
			"goal": 3,
			"menu_icon": "res://image/achievements/menu_achiv/Arcade_regular.png",
			"hud_popup": "res://image/achievements/hud_achiv/Arcade_regular_hud.png",
		},
	},
	"visited_shops": {
		"desc": "Shops u entered",
		"show_in_menu": true,
	},
	"shop_loyalty": {
		"desc": "Sherochka's loyalty",
		"show_in_menu": true,
		"achievement": {
			"id": "shop_loyality",
			"name": "Sherochka lover",
			"desc": "up shop loyality",
			"goal": 100,
			"menu_icon": "res://image/achievements/menu_achiv/shop_loyality.png",
			"hud_popup": "res://image/achievements/hud_achiv/shop_loyality_hud.png",
		},
	},
	"armory_loyalty": {
		"desc": "Pepyaka's loyalty",
		"show_in_menu": true,
		"achievement": {
			"id": "armory_loyality",
			"name": "Pepyaka's friend",
			"desc": "up armory loyality",
			"goal": 100,
			"menu_icon": "res://image/achievements/menu_achiv/armory_loyality.png",
			"hud_popup": "res://image/achievements/hud_achiv/armory_loyality_hud.png",
		},
	},
	"bank_loyalty": {
		"desc": "Erik's loyalty",
		"show_in_menu": true,
		"achievement": {
			"id": "bank_loyality",
			"name": "Erik's vault",
			"desc": "Keep 100 coins in the bank",
			"goal": 100,
			"menu_icon": "res://image/achievements/menu_achiv/bank_loyality.png",
			"hud_popup": "res://image/achievements/hud_achiv/bank_loyality_hud.png",
		},
	},
	"Mega_crit": {
		"desc": "Count of megacrits",
		"show_in_menu": false,
		"achievement": {
			"id": "Mega_crit",
			"name": "Mega Crit",
			"desc": "Roll five-x critical",
			"goal": 1,
			"menu_icon": "res://image/achievements/menu_achiv/mega_crit.png",
			"hud_popup": "res://image/achievements/hud_achiv/mega_crrit_hud.png",
		},
	},
	"bad_spear_kills": {
		"desc": "Hits by weak spear",
		"show_in_menu": false,
		"achievement": {
			"id": "bad_spear_kills",
			"name": "Spear!",
			"desc": "Hit 100 times with weak spear",
			"goal": 100,
			"menu_icon": "res://image/achievements/menu_achiv/Spear_unlock.png",
			"hud_popup": "res://image/achievements/hud_achiv/Spear_unlock_hud.png",
		},
	},
	"death_potions_picked": {
		"desc": "Death potions picked",
		"show_in_menu": false,
		"run_scoped": true,
	},
	"cards_picked": {
		"desc": "Cards picked",
		"show_in_menu": false,
		"run_scoped": true,
		"achievement": {
			"id": "cards_collector",
			"name": "Cardmaster",
			"desc": "Pick up 10 cards in one run",
			"goal": 10,
			"menu_icon": "res://image/achievements/menu_achiv/cards_collector.png",
			"hud_popup": "res://image/achievements/hud_achiv/cards_collector_unlock_hud.png",
		},
	},
}

## Достижения без привязки к счётчику 
##(разблокируются вручную через AchievementManager.unlock)
const STANDALONE_ACHIEVEMENTS := {
	"marias_blessing": {
		"name": "Maria's Blessing",
		"desc": "Leave Maria's secret floor through the exit hatch",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/marias_blessing.png",
		"hud_popup": "res://image/achievements/hud_achiv/marias_blessing_hud.png",
	},
	"keress_curse": {
		"name": "Keres's Curse",
		"desc": "Leave Keres's secret floor through the exit hatch",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/keress_curse.png",
		"hud_popup": "res://image/achievements/hud_achiv/keress_curse_hud.png",
	},
	"trader": {
		"name": "Trader",
		"desc": "Reach 25 approval with all three traders",
		"goal": 25,
		"menu_icon": "res://image/achievements/menu_achiv/traider.png",
		"hud_popup": "res://image/achievements/hud_achiv/traider_hud.png",
	},
	"mystery_knowledge": {
		"name": "Mystery Knowledge",
		"desc": "Find all secrets",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/Mystery Knowledge.png",
		"hud_popup": "res://image/achievements/hud_achiv/Mystery Knowledge_hud.png",
	},
	"Alpha test": {
		"name": "Alpha test",
		"desc": "Survive until game released",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/survive.png",
		"hud_popup": "",
	},
	"First time": {
		"name": "First time ?",
		"desc": "",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/first_time.png",
		"hud_popup": "res://image/achievements/hud_achiv/first_time_hud.png",
	},
	"unlock_jovita": {
		"name": "Lucky girl",
		"desc": "Complete Casino",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/unlock_jovita.png",
		"hud_popup": "res://image/achievements/hud_achiv/unlock_jovita_hud.png",
	},
	"unlock_jonny_alt": {
		"name": "Alt Jonny",
		"desc": "Complete stock game as Jonny",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/unlock_jonny_alt.png",
		"hud_popup": "res://image/achievements/hud_achiv/unlock_jonny_alt_hud.png",
	},
	"unlock_jonnytta_alt": {
		"name": "Alt Jonnytta",
		"desc": "Complete stock game as Jonnytta",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/unlock_jonnytta_alt.png",
		"hud_popup": "res://image/achievements/hud_achiv/unlock_jonnytta_alt_hud.png",
	},
	"unlock_jo": {
		"name": "Armored",
		"desc": "Complete Mine as Jonny and Jonnytta",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/unlock_jo.png",
		"hud_popup": "res://image/achievements/hud_achiv/unlock_jo_hud.png",
	},
	"unlock_john": {
		"name": "Big John",
		"desc": "got a lot of heart slots",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/unlock_john.png",
		"hud_popup": "res://image/achievements/hud_achiv/unlock_john_hud.png",
	},
	"unlock_joab": {
		"name": "Necromancer",
		"desc": "Drink many black potions and stay alive",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/unlock_joab.png",
		"hud_popup": "res://image/achievements/hud_achiv/unlock_joab_hud.png",
	},
	"unlock_joaquin": {
		"name": "God gives strength",
		"desc": "Complete fairy tale with every character",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/unlock_joaquin.png",
		"hud_popup": "res://image/achievements/hud_achiv/unlock_joaquin_hud.png",
	},
	"unlock_arid_membrane": {
		"name": "First boss",
		"desc": "Complete basement",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/unlock_arid_membrane.png",
		"hud_popup": "res://image/achievements/hud_achiv/unlock_arid_membrane_hud.png",
	},
	"unlock_forest_gear": {
		"name": "Rotting forest",
		"desc": "Complete Rotting Forest",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/unlock_forest_gear.png",
		"hud_popup": "res://image/achievements/hud_achiv/unlock_forest_gear_hud.png",
	},
	"Anton": {
		"name": "Anton",
		"desc": "Talk to the traider obsessively",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/anton.png",
		"hud_popup": "res://image/achievements/hud_achiv/anton_hud.png",
	},
	"gamer": {
		"name": "Gamer",
		"desc": "Complete the game with any character",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/gamer.png",
		"hud_popup": "res://image/achievements/hud_achiv/Gamer_hud.png",
	},
	"korneplods_lover": {
		"name": "Korneplod's lover",
		"desc": "Complete the game with every character",
		"goal": 1,
		"menu_icon": "res://image/achievements/menu_achiv/Korneplod's lover.png",
		"hud_popup": "res://image/achievements/hud_achiv/Korneplods_lover_hud.png",
	},
	# TODO: Когда появится особый торговец, проверять
	# AchievementManager.is_unlocked("devils_devil") перед его появлением.
	"devils_devil": {
		"name": "Devil's devil",
		"desc": "Unlock 26 other achievements",
		"goal": 26,
		"menu_icon": "res://image/achievements/menu_achiv/Devil's devil.png",
		"hud_popup": "res://image/achievements/hud_achiv/Devil's devil_hud.png",
	},
}

## Привязка item_id → stat при подборе предмета (Item.gd).
const ITEM_PICKUP_STATS := {
	"healblack": "death_potions_picked",
	"card6": "cards_picked",
	"card7": "cards_picked",
	"card8": "cards_picked",
	"card9": "cards_picked",
	"card10": "cards_picked",
	"cardjack": "cards_picked",
	"cardqueen": "cards_picked",
	"cardking": "cards_picked",
	"cardace": "cards_picked",
}

## Разблокировка предметов в пулах ItemManager при получении достижения.
## Ключ — id достижения из achievement.id выше.
const ITEM_UNLOCKS := {
	"first_kill": ["guillotine", "cross"],
	"killer": ["secondheart"],
	"triple_kill": ["penetrating"],
	"quintuple_kill": ["starfruit"],
	"honestwork": ["magicgrimoire"],
	"long_distance": ["telescope"],
	"Mega_crit": ["assassination", "ballista"],
	"First time": ["target", "radar"],
	"Anton": ["opulence"],
	"100i": ["opulence", "fernlucky", "ouroboros"],
	"unlock_john": ["diamond"],
	"manyluck": ["multricochet"],
	"someluck": ["clover"],
	"winner": ["hunter"],
	"fCasino": ["balllightning"],
	"unlock_joab": ["blackdeal"],
	## Остальные предметы — по прогрессу локаций
	"unlock_arid_membrane": [
		"seed", "bomb", "broom", "sandclock", "harmony", "stardust",
		"luckycoin", "forceshield", "spiderweb",
		"homuncules", "shine", "cauldron", "grail", "exorcism", "basilisk", "wraith",
		"powerofdamage",
	],
	"unlock_forest_gear": [
		"aegis", "manaflame", "dragonheart", "eagleseye", "astrolabia",
		"well", "ironmaiden", "uranium",
		"petroglyph", "blueprint", "guts", "blackbrand", "desperado", "zerotohundred",
		"amplifier", "scope",
	],
	"unlock_jovita": [
		"bone", "mindseye", "mimic", "treasuremap",
		"occult", "markoftenebris", "magicseal", "genomemap", "toycastle",
		"sacrosanct", "crown", "accelerator", "siegehammer",
		"mathcircle", "lantern",
	],
	"unlock_jonnytta_alt": [
		"waterelemental", "goldbar", "spacetimecircuit", "efirblade", "necronomicon",
	],
	## Tier 4 (карты)
	"unlock_jonny_alt": [
		"card6", "card7", "card8", "card9", "card10",
		"cardjack", "cardqueen", "cardking", "cardace",
	],
}

## Разблокировка экипировки в пулах EquipManager при получении достижения.
## Ключ — id достижения из achievement.id выше.
## Вес 0 в пуле = закрыто; при unlock ставится 10.
const EQUIP_UNLOCKS := {
	"killer": [
		{"pool": "all", "equipment_id": "Saw_Mask"},
		{"pool": "all", "equipment_id": "Cleaving"},
	],
	"trader_minigames": [
		{"pool": "treasure", "equipment_id": "Dragon_Shield"},
		{"pool": "all", "equipment_id": "Dragon_Shield"},
	],
	"Mega_crit": [
		{"pool": "all", "equipment_id": "Death_shield"},
	],
	"Anton": [
		{"pool": "all", "equipment_id": "Lucky_Gold_Shield"},
	],
	"manyluck": [
		{"pool": "treasure", "equipment_id": "Wild_Boots"},
		{"pool": "armory", "equipment_id": "Wild_Boots"},
		{"pool": "all", "equipment_id": "Wild_Boots"},
	],
	"someluck": [
		{"pool": "all", "equipment_id": "Lion_Shield"},
	],
	"shop_loyality": [
		{"pool": "ability", "equipment_id": "GoldHoard"},
	],
	"bank_loyality": [
		{"pool": "ability", "equipment_id": "TatteredTrade"},
	],
	"first_item": [
		{"pool": "ability", "equipment_id": "MiromirGift"},
	],
	"honestwork": [
		{"pool": "ability", "equipment_id": "MariaCall"},
		{"pool": "ability", "equipment_id": "KeresCall"},
	],
	"long_distance": [
		{"pool": "armory", "equipment_id": "Speed_boots"},
		{"pool": "all", "equipment_id": "Speed_boots"},
		{"pool": "ability", "equipment_id": "Surge"},
	],
	"bad_spear_kills": [
		{"pool": "armory", "equipment_id": "EXSpear"},
		{"pool": "weapon", "equipment_id": "EXSpear"},
		{"pool": "all", "equipment_id": "EXSpear"},
		{"pool": "ability", "equipment_id": "DoomedChance"},
	],
	"cards_collector": [
		{"pool": "weapon", "equipment_id": "CardWeapon"},
		{"pool": "all", "equipment_id": "CardWeapon"},
	],
	"unlock_joab": [
		{"pool": "ability", "equipment_id": "PoisonotingPotion"},
		{"pool": "all", "equipment_id": "special_weapon"},
	],
	"unlock_arid_membrane": [
		{"pool": "weapon", "equipment_id": "arid_membrane"},
		{"pool": "all", "equipment_id": "arid_membrane"},
	],
	"unlock_forest_gear": [
		{"pool": "weapon", "equipment_id": "Jonny_shot_Alt"},
		{"pool": "all", "equipment_id": "Jonny_shot_Alt"},
		{"pool": "weapon", "equipment_id": "Nunchucks"},
		{"pool": "all", "equipment_id": "Nunchucks"},
		{"pool": "all", "equipment_id": "Axe"},
		{"pool": "all", "equipment_id": "ShotGun"},
		{"pool": "treasure", "equipment_id": "Surestrike"},
		{"pool": "armory", "equipment_id": "Surestrike"},
		{"pool": "all", "equipment_id": "Surestrike"},
		## остальные способности (базовые Dodge/Dash/CrackedEruption/Ember открыты сразу)
		{"pool": "ability", "equipment_id": "CoinRoulette"},
		{"pool": "armory", "equipment_id": "CoinRoulette"},
		{"pool": "ability", "equipment_id": "StealLife"},
		{"pool": "ability", "equipment_id": "MiromirBlessing"},
		{"pool": "ability", "equipment_id": "BoonOfKeres"},
		{"pool": "ability", "equipment_id": "ThePilgrimage"},
		{"pool": "ability", "equipment_id": "Expedition"},
	],
	"unlock_jovita": [
		{"pool": "weapon", "equipment_id": "Scatterhand"},
		{"pool": "all", "equipment_id": "Scatterhand"},
		{"pool": "weapon", "equipment_id": "Sniper_Gun"},
		{"pool": "all", "equipment_id": "Sniper_Gun"},
		{"pool": "treasure", "equipment_id": "Goblin_Mask"},
		{"pool": "armory", "equipment_id": "Goblin_Mask"},
		{"pool": "all", "equipment_id": "Goblin_Mask"},
	],
	"unlock_jonnytta_alt": [
		{"pool": "armory", "equipment_id": "Satellite"},
		{"pool": "all", "equipment_id": "Satellite"},
	],
	"unlock_jonny_alt": [
		{"pool": "weapon", "equipment_id": "test_shot"},
		{"pool": "armory", "equipment_id": "test_shot"},
		{"pool": "all", "equipment_id": "test_shot"},
		{"pool": "weapon", "equipment_id": "Solaris"},
		{"pool": "all", "equipment_id": "Solaris"},
	],
	"unlock_jo": [
		{"pool": "weapon", "equipment_id": "tome_of_fairy_tales"},
		{"pool": "all", "equipment_id": "tome_of_fairy_tales"},
		{"pool": "weapon", "equipment_id": "Magic pistol"},
		{"pool": "all", "equipment_id": "Magic pistol"},
		{"pool": "ability", "equipment_id": "Shield"},
	],
}

## Разблокировка персонажей в меню выбора (CharacterSelectEntry.id).
## Ключ — id достижения из achievement.id выше.
const CHARACTER_UNLOCKS := {
	"unlock_jovita": ["Jovita"],
	"unlock_jonny_alt": ["JonnyAlt"],
	"unlock_jonnytta_alt": ["JonnyttaAlt"],
	"unlock_jo": ["Jo"],
	"unlock_john": ["John"],
	"cards_collector": ["Joker"],
	"unlock_joab": ["Joab"],
	"unlock_joaquin": ["Joaquin"],
}

## Разблокировка локаций (1-based) при получении достижения.
const LOCATION_UNLOCKS := {
	"unlock_jovita": 5,
	"unlock_jo": 6,
	"unlock_joaquin": 7,
}

## 1-based English display names for menus/tooltips.
const LOCATION_NAMES := {
	1: "Basement",
	2: "Pyramid",
	3: "Rotting Forest",
	4: "Casino",
	5: "Mine",
	6: "Fairy Tale",
	7: "Streets",
}


func get_location_name(location_1based: int) -> String:
	return str(LOCATION_NAMES.get(location_1based, "Location %d" % location_1based))



func get_menu_stat_keys() -> Array[String]:
	var keys: Array[String] = []
	for key in STATS.keys():
		if STATS[key].get("show_in_menu", false):
			keys.append(key)
	return keys

func _stat_achievement_defs(entry: Dictionary) -> Array:
	var defs: Array = []
	if entry.has("achievements"):
		for ach_def in entry["achievements"]:
			defs.append(ach_def)
	elif entry.has("achievement"):
		defs.append(entry["achievement"])
	return defs


func build_stat_to_achievements() -> Dictionary:
	var mapping := {}
	for stat_key in STATS.keys():
		var entry: Dictionary = STATS[stat_key]
		for ach_def in _stat_achievement_defs(entry):
			var ach_id: String = ach_def["id"]
			if not mapping.has(stat_key):
				mapping[stat_key] = []
			mapping[stat_key].append(ach_id)
	return mapping

func build_achievements_data() -> Dictionary:
	var result := {}
	for stat_key in STATS.keys():
		var entry: Dictionary = STATS[stat_key]
		for ach_def in _stat_achievement_defs(entry):
			var ach_id: String = ach_def["id"]
			result[ach_id] = _make_achievement_entry(ach_def)
	for ach_id in STANDALONE_ACHIEVEMENTS.keys():
		result[ach_id] = _make_achievement_entry(STANDALONE_ACHIEVEMENTS[ach_id])
	for ach_id in WEAPON_MULTIKILL_ACHIEVEMENTS:
		result[ach_id] = _make_achievement_entry(WEAPON_MULTIKILL_ACHIEVEMENTS[ach_id])
	return result

func _make_achievement_entry(def: Dictionary) -> Dictionary:
	return {
		"name": def.get("name", ""),
		"desc": def.get("desc", ""),
		"progress": 0,
		"goal": def.get("goal", 1),
		"unlocked": false,
		"unlocked_icon": def.get("menu_icon", ""),
		"popup_window": def.get("hud_popup", ""),
	}


pass
''' 
 =============================================================================
 ИНСТРУКЦИЯ: как добавлять статы, достижения и разблокировки
 =============================================================================
 ВАЖНО: у каждой записи есть два разных «имени»:
   • id (ключ в словаре)       — технический идентификатор, его передаёшь в код
   • name (поле "name" внутри) — подпись для игрока в меню достижений

 -----------------------------------------------------------------------------
 1. Счётчик БЕЗ достижения (только статистика)
   a) Добавь в STATS:
        "my_stat": {
            "desc": "Подпись в меню",
            "show_in_menu": true,   # false — скрыть от игрока
        },
   b) В игровом коде:
        StatsManager.add_statistic_progress("my_stat", 1)
   c) Прочитать значение:
        StatsManager.get_stat_display("my_stat")["value"]

 -----------------------------------------------------------------------------
 2. Счётчик + достижение (авторазблокировка по порогу)
   a) Добавь в STATS блок achievement (одно) или achievements (массив порогов):
        "my_stat": {
            "desc": "...",
            "show_in_menu": false,
            "achievement": {                 # или "achievements": [ {...}, {...} ]
                "id": "my_achievement",      # ← этот id используй в коде
                "name": "Красивое имя",      # ← это видит игрок
                "desc": "Условие",
                "goal": 10,
                "menu_icon": "res://...",
                "hud_popup": "res://...",    # пустая строка = без попапа в HUD
            },
        },
   b) В игровом коде только инкремент stat (достижение проверится само):
        StatsManager.add_statistic_progress("my_stat", 1)
   c) Проверить, разблокировано ли:
        AchievementManager.is_unlocked("my_achievement")

 -----------------------------------------------------------------------------
 3. Достижение БЕЗ счётчика (ручная разблокировка)
   a) Добавь в STANDALONE_ACHIEVEMENTS (ключ словаря = id достижения):
        "alpha_test": {
            "name": "Alpha test",
            "desc": "Survive until game released",
            "goal": 1,
            "menu_icon": "",
            "hud_popup": "",
        },
   b) Разблокировать вручную (stat_changed сюда НЕ подключён):
        AchievementManager.unlock_achievement("alpha_test")

 -----------------------------------------------------------------------------
 4. Подбор предмета → счётчик
   a) Добавь stat в STATS (см. п.1).
   b) Добавь в ITEM_PICKUP_STATS:
        "item_id_из_сцены": "my_stat",
   c) Item.gd сам вызовет add_statistic_progress при подборе.

 -----------------------------------------------------------------------------
 5. Достижение → предмет в пуле ItemManager
   a) Добавь в ITEM_UNLOCKS (ключ = id достижения из achievement.id):
        "my_achievement": ["card6", "cardjack"],
   b) ItemManager.update_unlocks() вызывается при старте и при выборе лута.
   c) Или разблокировать вручную:
        ItemManager.unlock_item("card6")

 -----------------------------------------------------------------------------
 6. Достижение → предмет в пуле EquipManager
   a) Добавь в EQUIP_UNLOCKS (ключ = id достижения из achievement.id):
        "my_achievement": [
            {"pool": "weapon", "equipment_id": "EXSpear"},
        ],
   b) EquipManager.update_unlocks() вызывается сам при выборе лута.
   c) Проверка в своём коде:
        AchievementManager.is_unlocked("my_achievement")

 -----------------------------------------------------------------------------
 7. Достижение → персонаж в меню выбора
   a) Добавь в CHARACTER_UNLOCKS (ключ = id достижения, значение — CharacterSelectEntry.id):
        "my_achievement": ["Joker"],
   b) В main_menu.tscn у персонажа unlocked = false (стартово заблокирован).
   c) char_select_menu.update_character_unlocks() выставит unlocked при открытии меню.

 -----------------------------------------------------------------------------
 7b. Достижение → локация (5/6/7)
   a) Добавь в LOCATION_UNLOCKS:
        "my_achievement": 5,   # 1-based номер локации
   b) AchievementManager.unlock_achievement сам вызовет CharacterMedalsManager.unlock_location.
   c) Локации 2–4 открывает dungeon.gd при прохождении предыдущей; 5–7 — только так.

 -----------------------------------------------------------------------------
 8. Временно отключить весь трекинг
        RELEASE_MODE = false   (в начале GameState.gd)

 -----------------------------------------------------------------------------
 9. Сброс сохранений для теста
   Статы:        user://stats.cfg
   Достижения:   user://achievements.cfg
   (удали файлы или сбрось через меню reset, если есть)

 =============================================================================
'''
