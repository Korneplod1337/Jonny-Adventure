extends Node

var _enchantment_templates: Array[EnchantmentResource] = [
	preload("uid://8pwbn1wjmvu1"), # ice enchant
	preload("uid://c8hfht7lr6kje"), # fire
]
const RELEASE_ENCHANTMENTS: Array[EnchantmentResource] = [
	preload("uid://dtqiretlw8pb1"), # lightning
	preload("uid://1t58a5xdtapu"), # poison
	preload("uid://b5olpo70xaavd"), # punch
]

const STARTING_DISCOVERED_EQUIP := ["Dash", "Dodge"]
const PLACEHOLDER_HEAD := preload("res://image/equip/head/Satilette.tres")
const PLACEHOLDER_CHEST := preload("res://image/equip/chest/armory_plate.tres")
const PLACEHOLDER_BOOTS := preload("res://image/equip/boots/White_boots.tres")

# Пулы эквипмента
'''
Тир 0- бафы 4-х атакующих квадрантов
Тир 1- начальные оружки/слабый эквип
Тир 2- обычные оружки/обычный эквип
Тир 3- имбовые оружки/имба эквип 
'''

# Обновить разблокировку в ачивках для armory
var POOLS := {
	"treasure": [ ## шмотки + абилки
		{"id": "Alchemists_glasses", "scene": preload("uid://8nlac1wigti"),
		 "tier": 1, "weight": 0.0},
		{"id": "Surestrike", "scene": preload("uid://rm084balo4ar"),
		 "tier": 1, "weight": 10.0},
		{"id": "lucky_head", "scene": preload("uid://b6vskrremanrc"),
		 "tier": 1, "weight": 0.0},
		{"id": "Third_Eye", "scene": preload("res://game/objects/Equipment/head/Third_Eye.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "Speed_Multiplier", "scene": preload("res://game/objects/Equipment/head/Speed_Multiplier.tscn"), "tier": 1, "weight": 10.0},
		{"id": "Reflect_Damage", "scene": preload("res://game/objects/Equipment/head/Reflect_Damage.tscn"), "tier": 1, "weight": 10.0},
		{"id": "Shatter_Scope", "scene": preload("res://game/objects/Equipment/head/Shatter_Scope.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Kaliya_star_hat", "scene": preload("uid://bi5g2vqe6xdek"),
		 "tier": 2, "weight": 10.0},
		{"id": "Iron_Maiden", "scene": preload("res://game/objects/Equipment/head/Iron_Maiden.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Satellite", "scene": preload("res://game/objects/Equipment/head/Satellite.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Saw_Mask", "scene": preload("res://game/objects/Equipment/head/Saw_Mask.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Secret_Chord", "scene": preload("res://game/objects/Equipment/head/Secret_Chord.tscn"), "tier": 2, "weight": 10.0},
		{"id": "Empowers_Shot", "scene": preload("res://game/objects/Equipment/head/Empowers_Shot.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Healing_Crown", "scene": preload("res://game/objects/Equipment/head/Healing_Crown.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Range_Increase", "scene": preload("res://game/objects/Equipment/head/Range_Increase.tscn"), "tier": 2, "weight": 0.0},
		{"id": "One_Bullet_Cult", "scene": preload("res://game/objects/Equipment/head/One_Bullet_Cult.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Stillness_Rune", "scene": preload("res://game/objects/Equipment/head/Stillness_Rune.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Goblin_Mask", "scene": preload("res://game/objects/Equipment/head/Goblin_Mask.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "Echo_Attacks", "scene": preload("res://game/objects/Equipment/head/Echo_Attacks.tscn"), "tier": 3, "weight": 0.0},
		{"id": "Mind_Flay", "scene": preload("res://game/objects/Equipment/head/Mind_Flay.tscn"), "tier": 3, "weight": 0.0},
		{"id": "Reverse_Trigger", "scene": preload("res://game/objects/Equipment/head/Reverse_Trigger.tscn"), "tier": 3, "weight": 0.0},

		{"id": "armory_plate", "scene": preload("res://game/objects/Equipment/Chest/Armory_plate.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "Lucky_Gold_Shield", "scene": preload("res://game/objects/Equipment/Chest/Lucky_Gold_Shield.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "Cleaving", "scene": preload("uid://bdx03qht6dlwl"),
		 "tier": 1, "weight": 0.0},
		{"id": "Fortify_Magic_Ability", "scene": preload("res://game/objects/Equipment/Chest/Fortify_Magic_Ability.tscn"), "tier": 1, "weight": 10.0},
		{"id": "Pure_Goodness", "scene": preload("res://game/objects/Equipment/Chest/Pure_Goodness.tscn"), "tier": 1, "weight": 10.0},
		{"id": "Piercing_Shots", "scene": preload("res://game/objects/Equipment/Chest/Piercing_Shots.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Glacial_Core", "scene": preload("res://game/objects/Equipment/Chest/Glacial_Core.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Door_Sacraments", "scene": preload("res://game/objects/Equipment/Chest/Door_Sacraments.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Still_Shield", "scene": preload("res://game/objects/Equipment/Chest/Still_Shield.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Lion_Shield", "scene": preload("res://game/objects/Equipment/Chest/Lion_Shield.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Find_More_Gold", "scene": preload("res://game/objects/Equipment/Chest/Find_More_Gold.tscn"), "tier": 2, "weight": 10.0},
		{"id": "Steel_Heart", "scene": preload("res://game/objects/Equipment/Chest/Steel_Heart.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Slow_Enemy_Projectiles", "scene": preload("res://game/objects/Equipment/Chest/Slow_Enemy_Projectiles.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Echo_Crystals", "scene": preload("res://game/objects/Equipment/Chest/Echo_Crystals.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Sacrifice_Slot", "scene": preload("res://game/objects/Equipment/Chest/Sacrifice_Slot.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Enchant_Master", "scene": preload("res://game/objects/Equipment/Chest/Enchant_Master.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Cleaver", "scene": preload("res://game/objects/Equipment/Chest/Cleaver.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Pacifist_Contract", "scene": preload("res://game/objects/Equipment/Chest/Pacifist_Contract.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Dragon_Shield", "scene": preload("res://game/objects/Equipment/Chest/Dragon_Shield.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Death_shield", "scene": preload("uid://bgibadaeek4on"),
		 "tier": 3, "weight": 0.0},
		{"id": "Accelerator_Cloak", "scene": preload("uid://c6snhkx0masi2"),
		 "tier": 3, "weight": 10.0},

		{"id": "White_Boots", "scene": preload("res://game/objects/Equipment/boots/White_Boots.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "Speed_boots", "scene": preload("uid://lcbyc42s480y"),
		 "tier": 1, "weight": 0.0},
		{"id": "Wild_Boots", "scene": preload("res://game/objects/Equipment/boots/Wild_Boots.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "Tumble_When_Firing", "scene": preload("res://game/objects/Equipment/boots/Tumble_When_Firing.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "Coin_Boots", "scene": preload("res://game/objects/Equipment/boots/Coin_Boots.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "Rime_Boots", "scene": preload("res://game/objects/Equipment/boots/Rime_Boots.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Poison_boots", "scene": preload("uid://c1fiyctd2xrli"),
		 "tier": 2, "weight": 0.0},
		{"id": "Gravity_Orb", "scene": preload("res://game/objects/Equipment/boots/Gravity_Orb.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Range_Runner", "scene": preload("res://game/objects/Equipment/boots/Range_Runner.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Gravity_Wells", "scene": preload("res://game/objects/Equipment/boots/Gravity_Wells.tscn"), "tier": 2, "weight": 10.0},
		{"id": "Merchanter", "scene": preload("res://game/objects/Equipment/boots/Merchanter.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Curse_Gravity_Boots", "scene": preload("res://game/objects/Equipment/boots/Curse_Gravity_Boots.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Finisher_Boots", "scene": preload("res://game/objects/Equipment/boots/Finisher_Boots.tscn"),
		 "tier": 3, "weight": 10.0},
		{"id": "Decay_Boots", "scene": preload("res://game/objects/Equipment/boots/Decay_Boots.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "Double_Shots", "scene": preload("res://game/objects/Equipment/boots/Double_Shots.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "Flight_Boots", "scene": preload("res://game/objects/Equipment/boots/Flight_Boots.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "Marias_Guard", "scene": preload("res://game/objects/Equipment/boots/Marias_Guard.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "Kaliya_boots", "scene": preload("uid://by8qnvewpw3v3"),
		 "tier": 3, "weight": 10.0},
		{"id": "War_Banner", "scene": preload("res://game/objects/Equipment/boots/War_Banner.tscn"), "tier": 3, "weight": 0.0},
		
		{"id": "Dash", "scene": preload("res://game/objects/Equipment/Ability/equip/Dash_equip.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "Dodge", "scene": preload("res://game/objects/Equipment/Ability/equip/Dodge_equip.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "CoinRoulette", "scene": preload("res://game/objects/Equipment/Ability/equip/CoinRoulette_equip.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "CrackedEruption", "scene": preload("res://game/objects/Equipment/Ability/equip/CrackedEruption_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Ember", "scene": preload("res://game/objects/Equipment/Ability/equip/Ember_equip.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "Shield", "scene": preload("res://game/objects/Equipment/Ability/equip/Shield_equip.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "StealLife", "scene": preload("res://game/objects/Equipment/Ability/equip/StealLife_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "TatteredTrade", "scene": preload("res://game/objects/Equipment/Ability/equip/TatteredTrade_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "DoomedChance", "scene": preload("res://game/objects/Equipment/Ability/equip/DoomedChance_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "MiromirBlessing", "scene": preload("res://game/objects/Equipment/Ability/equip/MiromirBlessing_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "BoonOfKeres", "scene": preload("res://game/objects/Equipment/Ability/equip/BoonOfKeres_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "AbsoluteZero", "scene": preload("res://game/objects/Equipment/Ability/equip/AbsoluteZero_equip.tscn"), "tier": 2, "weight": 0.0},
		{"id": "LongShadow", "scene": preload("res://game/objects/Equipment/Ability/equip/LongShadow_equip.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Surge", "scene": preload("res://game/objects/Equipment/Ability/equip/Surge_equip.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "GoldHoard", "scene": preload("res://game/objects/Equipment/Ability/equip/GoldHoard_equip.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "ThePilgrimage", "scene": preload("res://game/objects/Equipment/Ability/equip/ThePilgrimage_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Expedition", "scene": preload("res://game/objects/Equipment/Ability/equip/Expedition_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "MiromirGift", "scene": preload("res://game/objects/Equipment/Ability/equip/MiromirGift_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "KeresCall", "scene": preload("res://game/objects/Equipment/Ability/equip/KeresCall_equip.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "MariaCall", "scene": preload("res://game/objects/Equipment/Ability/equip/MariaCall_equip.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "PoisonotingPotion", "scene": preload("res://game/objects/Equipment/Ability/equip/PoisonotingPotion_equip.tscn"),
		 "tier": 2, "weight": 0.0},
	
	
	
	],
	"armory": [
		{"id": "lvlup_atk", "scene": preload("res://game/objects/items/scenes/tier 0/LvlupAtk.tscn"),
		 "tier": 0, "weight": 10.0},
		{"id": "Jonny_shot",   "scene": preload("uid://bwiytmmsxjtk5"),
		 "tier": 1, "weight": 10.0},
		{"id": "test_shot", "scene": preload("uid://dyq3vlj4jlml5"),
		 "tier": 1, "weight": 0.0},
		{"id": "Jonny_shot_Alt", "scene": preload("uid://f07ikj132ro1"),
		 "tier": 2, "weight": 0.0},
		{"id": "tome_of_fairy_tales", "scene": preload("uid://2dtjjer8eim8"),
		 "tier": 2, "weight": 0.0},
		{"id": "arid_membrane", "scene": preload("uid://ck8xe35a25xmt"),
		 "tier": 2, "weight": 0.0},
		{"id": "CardWeapon", "scene": preload("uid://6ngyovpkns22"),
		 "tier": 3, "weight": 0.0},
		
		{"id": "Spear", "scene": preload("uid://d153rj7fiouha"),
		 "tier": 1, "weight": 0.0},
		{"id": "Nunchucks", "scene": preload("uid://buh4o48vfo1ln"),
		 "tier": 1, "weight": 0.0},
		{"id": "Sword", "scene": preload("uid://dke6t1j0r80ny"),
		 "tier": 2, "weight": 10.0},
		{"id": "Axe", "scene": preload("res://game/objects/Equipment/Weapon/equip/Axe_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "EXSpear", "scene": preload("uid://dwqy4pk0blosi"),
		 "tier": 3, "weight": 0.0},
		{"id": "Solaris", "scene": preload("uid://ci4paxr8kkjx2"),
		 "tier": 3, "weight": 0.0},
		
		{"id": "Matchlock", "scene": preload("uid://d4b16tebiwudm"),
		 "tier": 1, "weight": 0.0},
		{"id": "Base_Gun", "scene": preload("uid://clqoo37e0j35j"),
		 "tier": 2, "weight": 10.0},
		{"id": "Sniper_Gun", "scene": preload("uid://i6kqba6ow2yq"),
		 "tier": 2, "weight": 0.0},
		{"id": "Scatterhand", "scene": preload("uid://ixfqllfdouf6"),
		 "tier": 2, "weight": 0.0},
		{"id": "ShotGun", "scene": preload("uid://xi3j7etugnhg"),
		 "tier": 3, "weight": 0.0},
		{"id": "Magic pistol", "scene": preload("uid://c6exdflntaqki"),
		 "tier": 3, "weight": 0.0},
		
		
		{"id": "Alchemists_glasses", "scene": preload("uid://8nlac1wigti"),
		 "tier": 1, "weight": 0.0},
		{"id": "Surestrike", "scene": preload("uid://rm084balo4ar"),
		 "tier": 1, "weight": 10.0},
		{"id": "lucky_head", "scene": preload("uid://b6vskrremanrc"),
		 "tier": 1, "weight": 0.0},
		{"id": "Third_Eye", "scene": preload("res://game/objects/Equipment/head/Third_Eye.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "Speed_Multiplier", "scene": preload("res://game/objects/Equipment/head/Speed_Multiplier.tscn"), "tier": 1, "weight": 10.0},
		{"id": "Reflect_Damage", "scene": preload("res://game/objects/Equipment/head/Reflect_Damage.tscn"), "tier": 1, "weight": 10.0},
		{"id": "Shatter_Scope", "scene": preload("res://game/objects/Equipment/head/Shatter_Scope.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Kaliya_star_hat", "scene": preload("uid://bi5g2vqe6xdek"),
		 "tier": 2, "weight": 10.0},
		{"id": "Iron_Maiden", "scene": preload("res://game/objects/Equipment/head/Iron_Maiden.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Satellite", "scene": preload("res://game/objects/Equipment/head/Satellite.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Saw_Mask", "scene": preload("res://game/objects/Equipment/head/Saw_Mask.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Secret_Chord", "scene": preload("res://game/objects/Equipment/head/Secret_Chord.tscn"), "tier": 2, "weight": 10.0},
		{"id": "Empowers_Shot", "scene": preload("res://game/objects/Equipment/head/Empowers_Shot.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Healing_Crown", "scene": preload("res://game/objects/Equipment/head/Healing_Crown.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Range_Increase", "scene": preload("res://game/objects/Equipment/head/Range_Increase.tscn"), "tier": 2, "weight": 0.0},
		{"id": "One_Bullet_Cult", "scene": preload("res://game/objects/Equipment/head/One_Bullet_Cult.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Stillness_Rune", "scene": preload("res://game/objects/Equipment/head/Stillness_Rune.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Goblin_Mask", "scene": preload("res://game/objects/Equipment/head/Goblin_Mask.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "Echo_Attacks", "scene": preload("res://game/objects/Equipment/head/Echo_Attacks.tscn"), "tier": 3, "weight": 0.0},
		{"id": "Mind_Flay", "scene": preload("res://game/objects/Equipment/head/Mind_Flay.tscn"), "tier": 3, "weight": 0.0},
		{"id": "Reverse_Trigger", "scene": preload("res://game/objects/Equipment/head/Reverse_Trigger.tscn"), "tier": 3, "weight": 0.0},

		{"id": "armory_plate", "scene": preload("res://game/objects/Equipment/Chest/Armory_plate.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "Lucky_Gold_Shield", "scene": preload("res://game/objects/Equipment/Chest/Lucky_Gold_Shield.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "Cleaving", "scene": preload("uid://bdx03qht6dlwl"),
		 "tier": 1, "weight": 0.0},
		{"id": "Fortify_Magic_Ability", "scene": preload("res://game/objects/Equipment/Chest/Fortify_Magic_Ability.tscn"), "tier": 1, "weight": 10.0},
		{"id": "Pure_Goodness", "scene": preload("res://game/objects/Equipment/Chest/Pure_Goodness.tscn"), "tier": 1, "weight": 10.0},
		{"id": "Piercing_Shots", "scene": preload("res://game/objects/Equipment/Chest/Piercing_Shots.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Glacial_Core", "scene": preload("res://game/objects/Equipment/Chest/Glacial_Core.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Door_Sacraments", "scene": preload("res://game/objects/Equipment/Chest/Door_Sacraments.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Still_Shield", "scene": preload("res://game/objects/Equipment/Chest/Still_Shield.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Lion_Shield", "scene": preload("res://game/objects/Equipment/Chest/Lion_Shield.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Find_More_Gold", "scene": preload("res://game/objects/Equipment/Chest/Find_More_Gold.tscn"), "tier": 2, "weight": 10.0},
		{"id": "Steel_Heart", "scene": preload("res://game/objects/Equipment/Chest/Steel_Heart.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Slow_Enemy_Projectiles", "scene": preload("res://game/objects/Equipment/Chest/Slow_Enemy_Projectiles.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Echo_Crystals", "scene": preload("res://game/objects/Equipment/Chest/Echo_Crystals.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Sacrifice_Slot", "scene": preload("res://game/objects/Equipment/Chest/Sacrifice_Slot.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Enchant_Master", "scene": preload("res://game/objects/Equipment/Chest/Enchant_Master.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Cleaver", "scene": preload("res://game/objects/Equipment/Chest/Cleaver.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Pacifist_Contract", "scene": preload("res://game/objects/Equipment/Chest/Pacifist_Contract.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Dragon_Shield", "scene": preload("res://game/objects/Equipment/Chest/Dragon_Shield.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Death_shield", "scene": preload("uid://bgibadaeek4on"),
		 "tier": 3, "weight": 0.0},
		{"id": "Accelerator_Cloak", "scene": preload("uid://c6snhkx0masi2"),
		 "tier": 3, "weight": 10.0},

		{"id": "White_Boots", "scene": preload("res://game/objects/Equipment/boots/White_Boots.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "Speed_boots", "scene": preload("uid://lcbyc42s480y"),
		 "tier": 1, "weight": 0.0},
		{"id": "Wild_Boots", "scene": preload("res://game/objects/Equipment/boots/Wild_Boots.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "Tumble_When_Firing", "scene": preload("res://game/objects/Equipment/boots/Tumble_When_Firing.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "Coin_Boots", "scene": preload("res://game/objects/Equipment/boots/Coin_Boots.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "Rime_Boots", "scene": preload("res://game/objects/Equipment/boots/Rime_Boots.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Poison_boots", "scene": preload("uid://c1fiyctd2xrli"),
		 "tier": 2, "weight": 0.0},
		{"id": "Gravity_Orb", "scene": preload("res://game/objects/Equipment/boots/Gravity_Orb.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Range_Runner", "scene": preload("res://game/objects/Equipment/boots/Range_Runner.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Gravity_Wells", "scene": preload("res://game/objects/Equipment/boots/Gravity_Wells.tscn"), "tier": 2, "weight": 10.0},
		{"id": "Merchanter", "scene": preload("res://game/objects/Equipment/boots/Merchanter.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Curse_Gravity_Boots", "scene": preload("res://game/objects/Equipment/boots/Curse_Gravity_Boots.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Finisher_Boots", "scene": preload("res://game/objects/Equipment/boots/Finisher_Boots.tscn"),
		 "tier": 3, "weight": 10.0},
		{"id": "Decay_Boots", "scene": preload("res://game/objects/Equipment/boots/Decay_Boots.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "Double_Shots", "scene": preload("res://game/objects/Equipment/boots/Double_Shots.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "Flight_Boots", "scene": preload("res://game/objects/Equipment/boots/Flight_Boots.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "Marias_Guard", "scene": preload("res://game/objects/Equipment/boots/Marias_Guard.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "Kaliya_boots", "scene": preload("uid://by8qnvewpw3v3"),
		 "tier": 3, "weight": 10.0},
		{"id": "War_Banner", "scene": preload("res://game/objects/Equipment/boots/War_Banner.tscn"), "tier": 3, "weight": 0.0},
		
		{"id": "Dash", "scene": preload("res://game/objects/Equipment/Ability/equip/Dash_equip.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "Dodge", "scene": preload("res://game/objects/Equipment/Ability/equip/Dodge_equip.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "CoinRoulette", "scene": preload("res://game/objects/Equipment/Ability/equip/CoinRoulette_equip.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "CrackedEruption", "scene": preload("res://game/objects/Equipment/Ability/equip/CrackedEruption_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Ember", "scene": preload("res://game/objects/Equipment/Ability/equip/Ember_equip.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "Shield", "scene": preload("res://game/objects/Equipment/Ability/equip/Shield_equip.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "StealLife", "scene": preload("res://game/objects/Equipment/Ability/equip/StealLife_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "TatteredTrade", "scene": preload("res://game/objects/Equipment/Ability/equip/TatteredTrade_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "DoomedChance", "scene": preload("res://game/objects/Equipment/Ability/equip/DoomedChance_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "MiromirBlessing", "scene": preload("res://game/objects/Equipment/Ability/equip/MiromirBlessing_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "BoonOfKeres", "scene": preload("res://game/objects/Equipment/Ability/equip/BoonOfKeres_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "AbsoluteZero", "scene": preload("res://game/objects/Equipment/Ability/equip/AbsoluteZero_equip.tscn"), "tier": 2, "weight": 0.0},
		{"id": "LongShadow", "scene": preload("res://game/objects/Equipment/Ability/equip/LongShadow_equip.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Surge", "scene": preload("res://game/objects/Equipment/Ability/equip/Surge_equip.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "GoldHoard", "scene": preload("res://game/objects/Equipment/Ability/equip/GoldHoard_equip.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "ThePilgrimage", "scene": preload("res://game/objects/Equipment/Ability/equip/ThePilgrimage_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Expedition", "scene": preload("res://game/objects/Equipment/Ability/equip/Expedition_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "MiromirGift", "scene": preload("res://game/objects/Equipment/Ability/equip/MiromirGift_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "KeresCall", "scene": preload("res://game/objects/Equipment/Ability/equip/KeresCall_equip.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "MariaCall", "scene": preload("res://game/objects/Equipment/Ability/equip/MariaCall_equip.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "PoisonotingPotion", "scene": preload("res://game/objects/Equipment/Ability/equip/PoisonotingPotion_equip.tscn"),
		 "tier": 2, "weight": 0.0},

	],
	"weapon": [ # Оружейный кейс
		{"id": "Jonny_shot",   "scene": preload("uid://bwiytmmsxjtk5"),
		 "tier": 1, "weight": 10.0},
		{"id": "test_shot", "scene": preload("uid://dyq3vlj4jlml5"),
		 "tier": 1, "weight": 0.0},
		{"id": "Jonny_shot_Alt", "scene": preload("uid://f07ikj132ro1"),
		 "tier": 2, "weight": 0.0},
		{"id": "tome_of_fairy_tales", "scene": preload("uid://2dtjjer8eim8"),
		 "tier": 2, "weight": 0.0},
		{"id": "arid_membrane", "scene": preload("uid://ck8xe35a25xmt"),
		 "tier": 2, "weight": 0.0},
		{"id": "CardWeapon", "scene": preload("uid://6ngyovpkns22"),
		 "tier": 3, "weight": 0.0},
		
		{"id": "Spear", "scene": preload("uid://d153rj7fiouha"),
		 "tier": 1, "weight": 0.0},
		{"id": "Nunchucks", "scene": preload("uid://buh4o48vfo1ln"),
		 "tier": 1, "weight": 0.0},
		{"id": "Sword", "scene": preload("uid://dke6t1j0r80ny"),
		 "tier": 2, "weight": 10.0},
		{"id": "Axe", "scene": preload("res://game/objects/Equipment/Weapon/equip/Axe_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "EXSpear", "scene": preload("uid://dwqy4pk0blosi"),
		 "tier": 3, "weight": 0.0},
		{"id": "Solaris", "scene": preload("uid://ci4paxr8kkjx2"),
		 "tier": 3, "weight": 0.0},
		
		{"id": "Matchlock", "scene": preload("uid://d4b16tebiwudm"),
		 "tier": 1, "weight": 0.0},
		{"id": "Base_Gun", "scene": preload("uid://clqoo37e0j35j"),
		 "tier": 2, "weight": 10.0},
		{"id": "Sniper_Gun", "scene": preload("uid://i6kqba6ow2yq"),
		 "tier": 2, "weight": 0.0},
		{"id": "Scatterhand", "scene": preload("uid://ixfqllfdouf6"),
		 "tier": 2, "weight": 0.0},
		{"id": "ShotGun", "scene": preload("uid://xi3j7etugnhg"),
		 "tier": 3, "weight": 0.0},
		{"id": "Magic pistol", "scene": preload("uid://c6exdflntaqki"),
		 "tier": 3, "weight": 0.0},
		],
	
	"ability": [ ## дебаг / certain_spawn, пока не в сундуках
		{"id": "Dash", "scene": preload("res://game/objects/Equipment/Ability/equip/Dash_equip.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "Dodge", "scene": preload("res://game/objects/Equipment/Ability/equip/Dodge_equip.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "CoinRoulette", "scene": preload("res://game/objects/Equipment/Ability/equip/CoinRoulette_equip.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "CrackedEruption", "scene": preload("res://game/objects/Equipment/Ability/equip/CrackedEruption_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Ember", "scene": preload("res://game/objects/Equipment/Ability/equip/Ember_equip.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "Shield", "scene": preload("res://game/objects/Equipment/Ability/equip/Shield_equip.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "StealLife", "scene": preload("res://game/objects/Equipment/Ability/equip/StealLife_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "TatteredTrade", "scene": preload("res://game/objects/Equipment/Ability/equip/TatteredTrade_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "DoomedChance", "scene": preload("res://game/objects/Equipment/Ability/equip/DoomedChance_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "MiromirBlessing", "scene": preload("res://game/objects/Equipment/Ability/equip/MiromirBlessing_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "BoonOfKeres", "scene": preload("res://game/objects/Equipment/Ability/equip/BoonOfKeres_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "AbsoluteZero", "scene": preload("res://game/objects/Equipment/Ability/equip/AbsoluteZero_equip.tscn"), "tier": 2, "weight": 0.0},
		{"id": "LongShadow", "scene": preload("res://game/objects/Equipment/Ability/equip/LongShadow_equip.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Surge", "scene": preload("res://game/objects/Equipment/Ability/equip/Surge_equip.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "GoldHoard", "scene": preload("res://game/objects/Equipment/Ability/equip/GoldHoard_equip.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "ThePilgrimage", "scene": preload("res://game/objects/Equipment/Ability/equip/ThePilgrimage_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Expedition", "scene": preload("res://game/objects/Equipment/Ability/equip/Expedition_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "MiromirGift", "scene": preload("res://game/objects/Equipment/Ability/equip/MiromirGift_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "KeresCall", "scene": preload("res://game/objects/Equipment/Ability/equip/KeresCall_equip.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "MariaCall", "scene": preload("res://game/objects/Equipment/Ability/equip/MariaCall_equip.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "PoisonotingPotion", "scene": preload("res://game/objects/Equipment/Ability/equip/PoisonotingPotion_equip.tscn"),
		 "tier": 2, "weight": 0.0},
	],
	"all": [ # without ability
		{"id": "Jonny_shot",   "scene": preload("uid://bwiytmmsxjtk5"),
		 "tier": 1, "weight": 10.0},
		{"id": "test_shot", "scene": preload("uid://dyq3vlj4jlml5"),
		 "tier": 1, "weight": 0.0},
		{"id": "Jonny_shot_Alt", "scene": preload("uid://f07ikj132ro1"),
		 "tier": 2, "weight": 0.0},
		{"id": "tome_of_fairy_tales", "scene": preload("uid://2dtjjer8eim8"),
		 "tier": 2, "weight": 0.0},
		{"id": "arid_membrane", "scene": preload("uid://ck8xe35a25xmt"),
		 "tier": 2, "weight": 0.0},
		{"id": "CardWeapon", "scene": preload("uid://6ngyovpkns22"),
		 "tier": 3, "weight": 0.0},
		
		{"id": "Spear", "scene": preload("uid://d153rj7fiouha"),
		 "tier": 1, "weight": 0.0},
		{"id": "Nunchucks", "scene": preload("uid://buh4o48vfo1ln"),
		 "tier": 1, "weight": 0.0},
		{"id": "Sword", "scene": preload("uid://dke6t1j0r80ny"),
		 "tier": 2, "weight": 10.0},
		{"id": "Axe", "scene": preload("res://game/objects/Equipment/Weapon/equip/Axe_equip.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "EXSpear", "scene": preload("uid://dwqy4pk0blosi"),
		 "tier": 3, "weight": 0.0},
		{"id": "Solaris", "scene": preload("uid://ci4paxr8kkjx2"),
		 "tier": 3, "weight": 0.0},
		
		{"id": "Matchlock", "scene": preload("uid://d4b16tebiwudm"),
		 "tier": 1, "weight": 0.0},
		{"id": "Base_Gun", "scene": preload("uid://clqoo37e0j35j"),
		 "tier": 2, "weight": 10.0},
		{"id": "Sniper_Gun", "scene": preload("uid://i6kqba6ow2yq"),
		 "tier": 2, "weight": 0.0},
		{"id": "Scatterhand", "scene": preload("uid://ixfqllfdouf6"),
		 "tier": 2, "weight": 0.0},
		{"id": "ShotGun", "scene": preload("uid://xi3j7etugnhg"),
		 "tier": 3, "weight": 0.0},
		{"id": "Magic pistol", "scene": preload("uid://c6exdflntaqki"),
		 "tier": 3, "weight": 0.0},
		
		{"id": "special_weapon", "scene": preload("res://game/objects/Equipment/Weapon/equip/Special_weapon_equip.tscn"),
		 "tier": 3, "weight": 0.0},
		
		
		{"id": "Alchemists_glasses", "scene": preload("uid://8nlac1wigti"),
		 "tier": 1, "weight": 0.0},
		{"id": "Surestrike", "scene": preload("uid://rm084balo4ar"),
		 "tier": 1, "weight": 10.0},
		{"id": "lucky_head", "scene": preload("uid://b6vskrremanrc"),
		 "tier": 1, "weight": 0.0},
		{"id": "Third_Eye", "scene": preload("res://game/objects/Equipment/head/Third_Eye.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "Speed_Multiplier", "scene": preload("res://game/objects/Equipment/head/Speed_Multiplier.tscn"), "tier": 1, "weight": 10.0},
		{"id": "Reflect_Damage", "scene": preload("res://game/objects/Equipment/head/Reflect_Damage.tscn"), "tier": 1, "weight": 10.0},
		{"id": "Shatter_Scope", "scene": preload("res://game/objects/Equipment/head/Shatter_Scope.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Kaliya_star_hat", "scene": preload("uid://bi5g2vqe6xdek"),
		 "tier": 2, "weight": 10.0},
		{"id": "Iron_Maiden", "scene": preload("res://game/objects/Equipment/head/Iron_Maiden.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Satellite", "scene": preload("res://game/objects/Equipment/head/Satellite.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Saw_Mask", "scene": preload("res://game/objects/Equipment/head/Saw_Mask.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Secret_Chord", "scene": preload("res://game/objects/Equipment/head/Secret_Chord.tscn"), "tier": 2, "weight": 10.0},
		{"id": "Empowers_Shot", "scene": preload("res://game/objects/Equipment/head/Empowers_Shot.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Healing_Crown", "scene": preload("res://game/objects/Equipment/head/Healing_Crown.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Range_Increase", "scene": preload("res://game/objects/Equipment/head/Range_Increase.tscn"), "tier": 2, "weight": 0.0},
		{"id": "One_Bullet_Cult", "scene": preload("res://game/objects/Equipment/head/One_Bullet_Cult.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Stillness_Rune", "scene": preload("res://game/objects/Equipment/head/Stillness_Rune.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Goblin_Mask", "scene": preload("res://game/objects/Equipment/head/Goblin_Mask.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "Echo_Attacks", "scene": preload("res://game/objects/Equipment/head/Echo_Attacks.tscn"), "tier": 3, "weight": 0.0},
		{"id": "Mind_Flay", "scene": preload("res://game/objects/Equipment/head/Mind_Flay.tscn"), "tier": 3, "weight": 0.0},
		{"id": "Reverse_Trigger", "scene": preload("res://game/objects/Equipment/head/Reverse_Trigger.tscn"), "tier": 3, "weight": 0.0},

		{"id": "armory_plate", "scene": preload("res://game/objects/Equipment/Chest/Armory_plate.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "Lucky_Gold_Shield", "scene": preload("res://game/objects/Equipment/Chest/Lucky_Gold_Shield.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "Cleaving", "scene": preload("uid://bdx03qht6dlwl"),
		 "tier": 1, "weight": 0.0},
		{"id": "Fortify_Magic_Ability", "scene": preload("res://game/objects/Equipment/Chest/Fortify_Magic_Ability.tscn"), "tier": 1, "weight": 10.0},
		{"id": "Pure_Goodness", "scene": preload("res://game/objects/Equipment/Chest/Pure_Goodness.tscn"), "tier": 1, "weight": 10.0},
		{"id": "Piercing_Shots", "scene": preload("res://game/objects/Equipment/Chest/Piercing_Shots.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Glacial_Core", "scene": preload("res://game/objects/Equipment/Chest/Glacial_Core.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Door_Sacraments", "scene": preload("res://game/objects/Equipment/Chest/Door_Sacraments.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Still_Shield", "scene": preload("res://game/objects/Equipment/Chest/Still_Shield.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Lion_Shield", "scene": preload("res://game/objects/Equipment/Chest/Lion_Shield.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Find_More_Gold", "scene": preload("res://game/objects/Equipment/Chest/Find_More_Gold.tscn"), "tier": 2, "weight": 10.0},
		{"id": "Steel_Heart", "scene": preload("res://game/objects/Equipment/Chest/Steel_Heart.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Slow_Enemy_Projectiles", "scene": preload("res://game/objects/Equipment/Chest/Slow_Enemy_Projectiles.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Echo_Crystals", "scene": preload("res://game/objects/Equipment/Chest/Echo_Crystals.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Sacrifice_Slot", "scene": preload("res://game/objects/Equipment/Chest/Sacrifice_Slot.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Enchant_Master", "scene": preload("res://game/objects/Equipment/Chest/Enchant_Master.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Cleaver", "scene": preload("res://game/objects/Equipment/Chest/Cleaver.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Pacifist_Contract", "scene": preload("res://game/objects/Equipment/Chest/Pacifist_Contract.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Dragon_Shield", "scene": preload("res://game/objects/Equipment/Chest/Dragon_Shield.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Death_shield", "scene": preload("uid://bgibadaeek4on"),
		 "tier": 3, "weight": 0.0},
		{"id": "Accelerator_Cloak", "scene": preload("uid://c6snhkx0masi2"),
		 "tier": 3, "weight": 10.0},

		{"id": "White_Boots", "scene": preload("res://game/objects/Equipment/boots/White_Boots.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "Speed_boots", "scene": preload("uid://lcbyc42s480y"),
		 "tier": 1, "weight": 0.0},
		{"id": "Wild_Boots", "scene": preload("res://game/objects/Equipment/boots/Wild_Boots.tscn"),
		 "tier": 1, "weight": 10.0},
		{"id": "Tumble_When_Firing", "scene": preload("res://game/objects/Equipment/boots/Tumble_When_Firing.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "Coin_Boots", "scene": preload("res://game/objects/Equipment/boots/Coin_Boots.tscn"),
		 "tier": 1, "weight": 0.0},
		{"id": "Rime_Boots", "scene": preload("res://game/objects/Equipment/boots/Rime_Boots.tscn"), "tier": 1, "weight": 0.0},
		{"id": "Poison_boots", "scene": preload("uid://c1fiyctd2xrli"),
		 "tier": 2, "weight": 0.0},
		{"id": "Gravity_Orb", "scene": preload("res://game/objects/Equipment/boots/Gravity_Orb.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Range_Runner", "scene": preload("res://game/objects/Equipment/boots/Range_Runner.tscn"),
		 "tier": 2, "weight": 0.0},
		{"id": "Gravity_Wells", "scene": preload("res://game/objects/Equipment/boots/Gravity_Wells.tscn"), "tier": 2, "weight": 10.0},
		{"id": "Merchanter", "scene": preload("res://game/objects/Equipment/boots/Merchanter.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Curse_Gravity_Boots", "scene": preload("res://game/objects/Equipment/boots/Curse_Gravity_Boots.tscn"), "tier": 2, "weight": 0.0},
		{"id": "Finisher_Boots", "scene": preload("res://game/objects/Equipment/boots/Finisher_Boots.tscn"),
		 "tier": 3, "weight": 10.0},
		{"id": "Decay_Boots", "scene": preload("res://game/objects/Equipment/boots/Decay_Boots.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "Double_Shots", "scene": preload("res://game/objects/Equipment/boots/Double_Shots.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "Flight_Boots", "scene": preload("res://game/objects/Equipment/boots/Flight_Boots.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "Marias_Guard", "scene": preload("res://game/objects/Equipment/boots/Marias_Guard.tscn"),
		 "tier": 3, "weight": 0.0},
		{"id": "Kaliya_boots", "scene": preload("uid://by8qnvewpw3v3"),
		 "tier": 3, "weight": 10.0},
		{"id": "War_Banner", "scene": preload("res://game/objects/Equipment/boots/War_Banner.tscn"), "tier": 3, "weight": 0.0},
	]
}


var equip_visuals := {
	"One_Bullet_Cult": preload("res://image/equip/head/One_Bullet_Cult.tres"),
	"Shatter_Scope": preload("res://image/equip/head/Shatter_Scope.tres"),
	"Stillness_Rune": preload("res://image/equip/head/Stillness_Rune.tres"),
	"Reverse_Trigger": preload("res://image/equip/head/Reverse_Trigger.tres"),
	"Pacifist_Contract": preload("res://image/equip/chest/Pacifist_Contract.tres"),
	"Glacial_Core": preload("res://image/equip/chest/Glacial_Core.tres"),
	"Door_Sacraments": preload("res://image/equip/chest/Door_Sacraments.tres"),
	"Curse_Gravity_Boots": preload("res://image/equip/boots/Curse_Gravity_Boots.tres"),
	"Rime_Boots": preload("res://image/equip/boots/Rime_Boots.tres"),
	"War_Banner": preload("res://image/equip/boots/War_Banner.tres"),
	# HEAD
	"Kaliya_star_hat":
		preload("uid://cpdenuif162v0"),
	"Alchemists_glasses":
		preload("uid://h7lm83qrvm2y"),
	"Surestrike":
		preload("uid://big2quf10m3j8"),
	"lucky_head":
		preload("uid://dfoxvsjwytkk7"),
	"Iron_Maiden":
		preload("res://image/equip/head/Iron_Maiden.tres"),
	"Goblin_Mask":
		preload("res://image/equip/head/Spread_shot.tres"),
	"Satellite":
		preload("res://image/equip/head/Satilette.tres"),
	"Third_Eye":
		preload("res://image/equip/head/minimap.tres"),
	"Saw_Mask":
		preload("res://image/equip/head/Saw_mask.tres"),
		
	# CHEST
	"Death_shield":
		preload("uid://bupakre411yu6"),
	"Accelerator_Cloak":
		preload("uid://d1xaywuwy2w1e"),
	"Cleaving":
		preload("uid://ceswef8mjmxf4"),
	"armory_plate":
		preload("res://image/equip/chest/armory_plate.tres"),
	"Lion_Shield":
		preload("res://image/equip/chest/lion_shield.tres"),
	"Lucky_Gold_Shield":
		preload("res://image/equip/chest/lucky_gold_shield.tres"),
	"Dragon_Shield":
		preload("res://image/equip/chest/dragon_shield.tres"),
	
	# BOOTS
	"Poison_boots":
		preload("uid://bo8mktvnh36np"),
	"Kaliya_boots":
		preload("uid://b5n6x6aiv8j01"),
	"Speed_boots":
		preload("uid://37cru6ygwhba"),
	"Wild_Boots":
		preload("res://image/equip/boots/Wild_boots.tres"),
	"White_Boots":
		preload("res://image/equip/boots/White_boots.tres"),
	"Gravity_Orb":
		preload("res://image/equip/boots/Gravity_Orb.tres"),
	"Tumble_When_Firing":
		preload("res://image/equip/boots/White_boots.tres"),
	"Finisher_Boots":
		preload("res://image/equip/boots/Finisher_Boots.tres"),
	"Decay_Boots":
		preload("res://image/equip/boots/White_boots.tres"),
	"Range_Runner":
		preload("res://image/equip/boots/bootsqe.tres"),
	"Coin_Boots":
		preload("res://image/equip/boots/bootscool.tres"),
	"Double_Shots":
		preload("res://image/equip/boots/double_shots.tres"),
	"Secret_Chord": preload("res://image/equip/head/Secret_Chord.tres"),
	"Echo_Attacks": PLACEHOLDER_HEAD,
	"Mind_Flay": PLACEHOLDER_HEAD,
	"Speed_Multiplier": preload("res://image/equip/head/Speed_Multiplier.tres"),
	"Reflect_Damage": preload("res://image/equip/head/Reflect_Damage.tres"),
	"Empowers_Shot": preload("res://image/equip/head/Empowers_Shot.tres"),
	"Healing_Crown": PLACEHOLDER_HEAD,
	"Find_More_Gold": preload("res://image/equip/chest/Find_More_Gold.tres"),
	"Still_Shield":
		preload("res://image/equip/chest/dragon_shield.tres"),
	"Steel_Heart": PLACEHOLDER_CHEST,
	"Fortify_Magic_Ability": preload("res://image/equip/chest/Fortify_Magic_Ability.tres"),
	"Range_Increase": PLACEHOLDER_HEAD,
	"Slow_Enemy_Projectiles": PLACEHOLDER_CHEST,
	"Echo_Crystals": PLACEHOLDER_CHEST,
	"Sacrifice_Slot": PLACEHOLDER_CHEST,
	"Pure_Goodness": preload("res://image/equip/chest/Pure_Goodness.tres"),
	"Flight_Boots": PLACEHOLDER_BOOTS,
	"Marias_Guard": PLACEHOLDER_BOOTS,
	"Gravity_Wells": preload("res://image/equip/boots/Gravity_Wells.tres"),
	"Merchanter": PLACEHOLDER_BOOTS,
	"Enchant_Master": PLACEHOLDER_CHEST,
	"Cleaver": PLACEHOLDER_CHEST,
	"Piercing_Shots": PLACEHOLDER_CHEST,
	
}

var rng := RandomNumberGenerator.new()
var picked_equip: Dictionary = {}
var _achievement_unlocks: Dictionary[String, bool] = {}
var SAVE_PATH := Coop.profile("user://equip.cfg")


func _ready() -> void:
	if GameState.RELEASE_MODE:
		_enchantment_templates.append_array(RELEASE_ENCHANTMENTS)
	rng.randomize()
	load_config()
	update_unlocks()
	AchievementManager.achievement_unlocked.connect(_on_achievement_unlocked)


func mark_picked(id: String) -> void:
	if id.is_empty() or GameState.in_tutorial:
		return
	Coop.credit(["equipment", id])
	picked_equip[id] = true
	save_config()


func is_picked(id: String) -> bool:
	return id in STARTING_DISCOVERED_EQUIP or picked_equip.get(id, false)


func save_config() -> void:
	var cfg := ConfigFile.new()
	for k in picked_equip:
		cfg.set_value("picked", k, true)
	cfg.save(SAVE_PATH)


func load_config() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)
	if err != OK:
		return
	if cfg.has_section("picked"):
		for k in cfg.get_section_keys("picked"):
			picked_equip[normalize_equip_id(k)] = true


func _on_achievement_unlocked(_popup_path: String) -> void:
	update_unlocks()


func _run_weight(equipment: Dictionary) -> float:
	var weight := float(equipment.get("weight", 1.0))
	if not DungeonManager.host_loot.is_empty():
		return DungeonManager.host_loot.equipment.get(equipment.id, weight)
	return weight


func is_equipped(id: String) -> bool:
	if id.is_empty():
		return false
	for actor in DungeonManager.members:
		if id == actor.ability_id or id == actor.head_id or id == actor.chest_id or id == actor.boots_id:
			return true
	return false


func is_drop_blocked(id: String, exclude_equipped := true) -> bool:
	if id == "Dash" or id == "Dodge":
		return is_equipped("Dash") or is_equipped("Dodge")
	return exclude_equipped and is_equipped(id)


func random_pick(pool_type: String, tiers: Array, exclude_equipped := false) -> Dictionary:
	# Фильтруем по типу пула и тиру
	var pool: Array = POOLS.get(pool_type, []).filter(
		func(e): return e["tier"] in tiers
	)
	if pool.is_empty():
		return {}

	# Собираем кандидатов с весами из данных
	var candidates: Array = []
	for equipment in pool:
		if not DungeonManager.is_random_drop_allowed(equipment.id):
			continue
		if is_drop_blocked(equipment.id, exclude_equipped):
			continue
		var w := _run_weight(equipment)
		if w <= 0.0:
			continue
		candidates.append({"equipment": equipment, "weight": w})

	if candidates.is_empty():
		return {}

	# Взвешенный рандом
	var total := 0.0
	for c in candidates:
		total += c.weight

	var r := rng.randf() * total
	var acc := 0.0
	for c in candidates:
		acc += c.weight
		if r <= acc:
			return c.equipment

	return candidates[0].equipment

func get_enchantment_templates() -> Array[EnchantmentResource]:
	return _enchantment_templates.duplicate()


func roll_enchantment() -> EnchantmentResource:
	var template: EnchantmentResource = _enchantment_templates[rng.randi_range(0, _enchantment_templates.size() - 1)]
	var e: EnchantmentResource = template.duplicate(true)
	e.level = rng.randi_range(1, 3)
	
	
	if randi() % 100 > 75: #80 / 0
		print(e, e.get_tooltip_text())
		return e
	return null


func normalize_equip_id(id: String) -> String:
	return "Goblin_Mask" if id == "Spread_Shot" else id


func get_equipment_scene(id: String) -> PackedScene:
	id = normalize_equip_id(id)
	if not id.is_empty():
		for pool in POOLS.values():
			for equipment in pool:
				if equipment.id == id:
					return equipment.scene
	return null


func restore_enchantment(state: Dictionary) -> EnchantmentResource:
	for template in _enchantment_templates:
		if template.enchant_name == state.get("name", ""):
			var enchantment := template.duplicate() as EnchantmentResource
			enchantment.level = clampi(int(state.get("level", 1)), 1, 3)
			return enchantment
	return null


func roll_guaranteed_enchantment() -> EnchantmentResource:
	if _enchantment_templates.is_empty():
		return null
	var template: EnchantmentResource = _enchantment_templates[rng.randi_range(0, _enchantment_templates.size() - 1)]
	var e: EnchantmentResource = template.duplicate(true)
	e.level = rng.randi_range(1, 3)
	return e

func enchant_equipped_weapon(player: Node, enchantment: EnchantmentResource = null) -> bool:
	if not is_instance_valid(player) or not player.shot_scene:
		return false
	var scene := get_equipment_scene(player.shot_id)
	if not scene:
		scene = player._get_start_weapon_scene()
	var weapon := scene.instantiate() as BaseShot_equip
	if not weapon or weapon.equip_id != player.shot_id or weapon.projectile != player.shot_scene:
		if weapon:
			weapon.free()
		return false
	weapon.enchantment = enchantment if enchantment else roll_guaranteed_enchantment()
	weapon.apply_equip(player)
	weapon.free()
	return true


func spawn(pool_type: String, tiers: Array, pos: Vector2, cost: int = -1, armory: Node = null) -> Node:
	var equipment := random_pick(pool_type, tiers)
	if not equipment.is_empty() and is_drop_blocked(equipment.id):
		# Exclude all worn gear on the retry so an exhausted pool cannot loop.
		equipment = random_pick(pool_type, tiers, true)
	if equipment.is_empty():
		print("No equipment for pool:", pool_type, " tiers:", tiers)
		return null

	var inst = equipment["scene"].instantiate()
	inst.position = pos
	if inst is Item:
		inst.where = pool_type
		inst.loot_tier = equipment.tier
	elif inst.get("type") == "weapon":
		inst.enchantment = roll_enchantment()

	if cost != -1:
		inst.cost = cost
	if is_instance_valid(armory):
		inst.set_meta(GameState.ARMORY_PRICE_SOURCE, armory)
	#else :
		#inst.cost = 0

	var scene := get_tree().current_scene
	if scene.has_method("mark_secret_reward"):
		scene.mark_secret_reward(inst)
	scene.add_child(inst)
	return inst

func spawn_guaranteed_tier(tier: int, where: Vector2) -> bool:
	var candidates := {}
	for pool in POOLS.values():
		for equipment in pool:
			if equipment.tier == tier and _run_weight(equipment) > 0.0 \
					and is_unlocked(equipment.id) \
					and not is_drop_blocked(equipment.id) \
					and DungeonManager.is_random_drop_allowed(equipment.id):
				candidates[equipment.id] = equipment.scene
	if candidates.is_empty():
		push_warning("No unlocked equipment for guaranteed tier %d" % tier)
		return false
	var scene: PackedScene = candidates.values().pick_random()
	var pickup := scene.instantiate()
	if pickup.type == "weapon":
		pickup.enchantment = roll_enchantment()
	pickup.position = where
	var dungeon := get_tree().current_scene
	if dungeon.has_method("mark_secret_reward"):
		dungeon.mark_secret_reward(pickup)
	dungeon.add_child(pickup)
	return true


# certain_spawn спавнить любой предмет по его id на определённой позиции с нужным зачарованием
# !И! выключает эффект этого предмета, независимо от того надет он или нет
# ability_cd — остаток перезарядки способности, переносится на pickup на земле
func certain_spawn(id: String, pos: Vector2, enchantment: EnchantmentResource = null,
		ability_cd: Dictionary = {}, drop_effect := true, actor: Node = null) -> void:
	for pool in POOLS.values():
		for equipment in pool:
			if equipment["id"] == id:
				var inst = equipment["scene"].instantiate()
				inst.position = pos
				inst.cost = 0
				if enchantment:
					inst.enchantment = enchantment.duplicate(true)
				if inst.type != "weapon":
					inst.equipped_by = actor
				if inst.type == "ability" and is_instance_valid(actor):
					if not ability_cd.is_empty() and inst.has_method("set_saved_cooldown"):
						inst.set_saved_cooldown(ability_cd)
					inst.effect_off()
				elif inst.type != 'weapon' and drop_effect and is_instance_valid(actor):
					inst.effect_off()
				var dungeon := get_tree().current_scene
				if dungeon.has_method("mark_secret_reward"):
					dungeon.mark_secret_reward(inst)
				dungeon.add_child(inst)
				return


func update_unlocks() -> void:
	_achievement_unlocks.clear()
	for ach_id in AchivStatsRegistry.EQUIP_UNLOCKS:
		var unlocked := AchievementManager.is_unlocked(ach_id)
		for id in AchivStatsRegistry.EQUIP_UNLOCKS[ach_id]:
			_achievement_unlocks[id] = unlocked or _achievement_unlocks.get(id, false)
	for pool in POOLS.values():
		for equipment in pool:
			if _achievement_unlocks.has(equipment.id):
				equipment.weight = 10.0 if _achievement_unlocks[equipment.id] else 0.0


func capture_unlock_weights() -> Dictionary:
	var weights := {}
	for id in _achievement_unlocks:
		weights[id] = 10.0 if _achievement_unlocks[id] else 0.0
	return weights


func is_unlocked(equipment_id: String) -> bool:
	if not DungeonManager.host_loot.is_empty() and DungeonManager.host_loot.equipment.has(equipment_id):
		return DungeonManager.host_loot.equipment[equipment_id] > 0.0
	if _achievement_unlocks.has(equipment_id):
		return _achievement_unlocks[equipment_id]
	# Без привязки к ачивке нулевой вес в общем пуле означает закрытый эквип.
	for equipment in POOLS["all"]:
		if equipment.id == equipment_id:
			return equipment.weight > 0.0
	return true


func get_collection_entries() -> Dictionary:
	var entries := {}
	# В оружейной продаётся также повышение атаки — это не экипировка.
	for pool_name in ["all", "ability", "armory", "weapon", "treasure"]:
		for equipment in POOLS.get(pool_name, []):
			if equipment.id == "lvlup_atk" or entries.has(equipment.id):
				continue
			entries[equipment.id] = equipment
	return entries


func get_equip_unlock_counts() -> String:
	update_unlocks()
	var ids := get_collection_entries().keys()
	return "%d/%d" % [ids.filter(is_unlocked).size(), ids.size()]
