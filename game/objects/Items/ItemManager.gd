extends Node

const PICKUP_EFFECTS := preload("res://game/objects/items/scripts/item_pickup_effects.gd")
const REROLL_BATCH_SIZE := 4

var unlocked_items: Dictionary = {}
var picked_items: Dictionary = {}
var discovered_items: Dictionary = {}
var run_picked_items: Dictionary = {}
var SAVE_PATH := "user://items.cfg"
## Стартово открытые + расходники. Остальное — через AchivStatsRegistry.ITEM_UNLOCKS.
var DEFAULT_UNLOCKED := [
	# расходники / lvlup
	"heal", "healbig", "shield",
	"lvlup", "lvlup_def", "lvlup_atk",
	# стартовый набор
	"meat", "beard", "fountain", "torch", "pocketwatch", "sextant", "virus", "ez",
	"wildwind", "salamandra", "goldnugget", "joker", "gigantring", "satellitebuff", "ricochet",
	"promotion",
]
var DEFAULT_PICK := ["heal"]
const SECRET_ITEMS := ["beaverleg", "beaver_head"]

const CARD_IDS := [
	"card6", "card7", "card8", "card9", "card10",
	"cardjack", "cardqueen", "cardking", "cardace",
]
# Карты, подобранные за забег, усиливают выпадение остальных
const CARD_SYNERGY_SOURCES := [
	"card6", "card7", "card8", "card9", "card10",
	"cardjack", "cardqueen", "cardking", "cardace"
]
const CARD_PICK_SYNERGY_ADD := 3.0
const REROLL_CARD_SCENES := [
	preload("res://game/objects/items/scenes/tier 4/Card6.tscn"),
	preload("res://game/objects/items/scenes/tier 4/Card7.tscn"),
	preload("res://game/objects/items/scenes/tier 4/Card8.tscn"),
	preload("res://game/objects/items/scenes/tier 4/Card9.tscn"),
	preload("res://game/objects/items/scenes/tier 4/Card10.tscn"),
	preload("res://game/objects/items/scenes/tier 4/CardJack.tscn"),
	preload("res://game/objects/items/scenes/tier 4/CardQueen.tscn"),
	preload("res://game/objects/items/scenes/tier 4/CardKing.tscn"),
	preload("res://game/objects/items/scenes/tier 4/CardAce.tscn"),
]

'''
Тир 0- дорогие бафы 4-х квадрантов, хилки
Тир 1- обычные предметы/ статбафы
Тир 2- сильные предметы
Тир 3- меняющие геймплей предметы и хуй пойми что, решафлы 
Тир 4- карты

unlock items это те, которые вообще не могут попасться до того, как их не анлокнет что-то

Вес спавна:
- weight в POOLS — базовый вес (по умолчанию 1.0)
- UNIQUE_ONCE_ITEMS — после подбора вес = 0, больше не выпадают
- REPEAT_PICKED_BONUS — бонус к весу для повторяемых предметов, уже подобранных ранее
- WEIGHT_SYNERGIES — если подобран source, меняется вес targets (для карт-синергий)
'''

# Выпадают один раз за забег — после подбора вес становится 0
const UNIQUE_ONCE_ITEMS := [
	"mindseye",
	"starmap",
	"starfruit",
	"efirblade",
	"promotion",
]

# Остаются в инвентаре до конца забега, в том числе при реролле.
const PERMANENT_ITEMS := ["promotion"]

# Бонус к весу, если предмет уже подбирали (только для не-уникальных)
const REPEAT_PICKED_BONUS := 1.0

# Синергии: подобранный source усиливает выпадение targets
# multiplier — умножает вес, add — прибавляет после умножения
const WEIGHT_SYNERGIES := [
	# {"source": "some_card", "targets": ["aegis", "cross"], "multiplier": 3.0},
]

## Временный бонус веса за забег (Satellite → satellitebuff и т.п.)
var runtime_weight_add: Dictionary = {}

# настроить пулы
var POOLS := {
	"treasure": [
		{"id": "heal", 		"scene": preload("uid://baga6mxgrpf1s"), 	"tier": 0},
		{"id": "healalt", 	"scene": preload("uid://ujleakh3r3l0"), 		"tier": 0},
		{"id": "healblack", 	"scene": preload("uid://c83w3v5l3edwc"), 	"tier": 0},
		{"id": "healbig", 	"scene": preload("uid://bvy7i2nw65tyy"), 	"tier": 0},
		{"id": "shield", 	"scene": preload("uid://bpbfutvulj0wd"), 	"tier": 0},
		
		
		#{"id": "homuncules", "scene": preload("uid://ho7q2b6ru1at8"), 	"tier": 1},
		{"id": "seed", 		"scene": preload("uid://ip8r3c7sv2bu9"), 	"tier": 1},
		#{"id": "shine", 		"scene": preload("uid://jq9s4d8tw3cv0"), 	"tier": 1},
		{"id": "bomb", 		"scene": preload("uid://ls1u6f0vy5ex2"), 	"tier": 1},
		{"id": "broom", 		"scene": preload("uid://nu3w8h2xa7gz4"), 	"tier": 1},
		{"id": "sandclock", 	"scene": preload("uid://ov4x9i3yb8ha5"), 	"tier": 1},
		#{"id": "cauldron", 	"scene": preload("uid://ry7a2l6be1kd8"), 	"tier": 1},
		{"id": "harmony", 	"scene": preload("uid://sz8b3m7cf2le9"), 	"tier": 1},
		{"id": "fountain", 	"scene": preload("uid://ta9c4n8dg3mf0"), 	"tier": 1},
		#{"id": "grail", 		"scene": preload("uid://ub0d5o9eh4ng1"), 	"tier": 1},
		{"id": "stardust", 	"scene": preload("uid://vc1e6p0fi5oh2"), 	"tier": 1},
		{"id": "sextant", 	"scene": preload("uid://wd2f7q1gj6pi3"), 	"tier": 1},
		#{"id": "exorcism", 	"scene": preload("uid://bspi32myt8j6q"), 	"tier": 1},
		{"id": "virus", 		"scene": preload("uid://dex02b4e0mukt"), 	"tier": 1},
		{"id": "guillotine", "scene": preload("res://game/objects/items/scenes/tier 1/Guillotine.tscn"), "tier": 1},
		#{"id": "wraith", 	"scene": preload("res://game/objects/items/scenes/tier 1/Wraith.tscn"), 	"tier": 1},
		{"id": "target", 	"scene": preload("res://game/objects/items/scenes/tier 1/Target.tscn"), 	"tier": 1},
		{"id": "radar", 		"scene": preload("res://game/objects/items/scenes/tier 1/Radar.tscn"), 	"tier": 1},
		{"id": "ez", 		"scene": preload("res://game/objects/items/scenes/tier 1/EZ.tscn"), 		"tier": 1},
		{"id": "torch", 		"scene": preload("uid://qx6z1k5ad0jc7"), 	"tier": 1},
		{"id": "beaverleg", "scene": preload("res://game/objects/items/scenes/tier 1/ItemBeaverLeg.tscn"), "tier": 1},
			#{"id": "powerofdamage", "scene": preload("uid://pw5y0j4zc9ib6"), "tier": 1},
			#{"id": "basilisk", 	"scene": preload("uid://dxwwacpt1rply"), 	"tier": 1},
			{"id": "luckycoin", 	"scene": preload("res://game/objects/items/scenes/tier 1/LuckyCoin.tscn"), "tier": 1},
			#{"id": "petroglyph",	"scene": preload("res://game/objects/items/scenes/tier 1/Petroglyph.tscn"), "tier": 1},
			{"id": "forceshield","scene": preload("res://game/objects/items/scenes/tier 1/ForceShield.tscn"), "tier": 1},
			#{"id": "blueprint", 	"scene": preload("res://game/objects/items/scenes/tier 1/Blueprint.tscn"), "tier": 1},
		
		
		#{"id": "storybook", 	"scene": preload("uid://m6oyxodimxew"), 		"tier": 2},
		#{"id": "penetrating", 	"scene": preload("res://game/objects/items/scenes/tier 2/Penetrating.tscn"), "tier": 2},
		#{"id": "mimic", 			"scene": preload("res://game/objects/items/scenes/tier 2/Mimic_item.tscn"), "tier": 2},
		#{"id": "treasuremap", 	"scene": preload("res://game/objects/items/scenes/tier 2/TreasureMap.tscn"), "tier": 2},
		{"id": "opulence", 		"scene": preload("res://game/objects/items/scenes/tier 2/Opulence.tscn"), "tier": 2},
		#{"id": "guts", 			"scene": preload("res://game/objects/items/scenes/tier 2/Guts.tscn"), "tier": 2},
		{"id": "blackdeal", 		"scene": preload("res://game/objects/items/scenes/tier 2/BlackDeal.tscn"), "tier": 2},
		#{"id": "ouroboros", 	"scene": preload("res://game/objects/items/scenes/tier 2/Ouroboros.tscn"), "tier": 2},
		{"id": "fernlucky", 	"scene": preload("res://game/objects/items/scenes/tier 2/FernLucky.tscn"), "tier": 2},
		{"id": "clover", 		"scene": preload("res://game/objects/items/scenes/tier 2/Clover.tscn"), "tier": 2},
		#{"id": "magicgrimoire","scene": preload("res://game/objects/items/scenes/tier 2/MagicGrimoire.tscn"), "tier": 2},
		{"id": "manaflame", 		"scene": preload("res://game/objects/items/scenes/tier 2/ManaFlame.tscn"), "tier": 2},
		#{"id": "blackbrand", 	"scene": preload("res://game/objects/items/scenes/tier 2/BlackBrand.tscn"), "tier": 2},
		#{"id": "desperado", 	"scene": preload("res://game/objects/items/scenes/tier 2/Desperado.tscn"), "tier": 2},
		{"id": "wildwind", 		"scene": preload("res://game/objects/items/scenes/tier 2/WildWind.tscn"), "tier": 2},
		#{"id": "zerotohundred","scene": preload("res://game/objects/items/scenes/tier 2/ZeroToHundred.tscn"), "tier": 2},
		{"id": "salamandra", 	"scene": preload("res://game/objects/items/scenes/tier 2/Salamandra.tscn"), "tier": 2},
		{"id": "dragonheart", 	"scene": preload("res://game/objects/items/scenes/tier 2/DragonHeart.tscn"), "tier": 2},
		#{"id": "executionersaxe", "scene": preload("res://game/objects/items/scenes/tier 2/ExecutionersAxe.tscn"), "tier": 2},
		{"id": "eagleseye", 	"scene": preload("res://game/objects/items/scenes/tier 2/EaglesEye.tscn"), "tier": 2},
		#{"id": "laserscope", 	"scene": preload("res://game/objects/items/scenes/tier 2/LaserScope.tscn"), "tier": 2},
		{"id": "hunter", 		"scene": preload("res://game/objects/items/scenes/tier 2/Hunter.tscn"), "tier": 2},
		{"id": "astrolabia", 	"scene": preload("res://game/objects/items/scenes/tier 2/Astrolabia.tscn"), "tier": 2},
		#{"id": "planetary", 	"scene": preload("res://game/objects/items/scenes/tier 2/Planetary.tscn"), "tier": 2},
		#{"id": "telescope", 	"scene": preload("res://game/objects/items/scenes/tier 2/Telescope.tscn"), "tier": 2},
		#{"id": "lantern", 		"scene": preload("res://game/objects/items/scenes/tier 2/Lantern.tscn"), "tier": 2},
		{"id": "balllightning","scene": preload("res://game/objects/items/scenes/tier 2/BallLightning.tscn"), "tier": 2},
		#{"id": "waterelemental", "scene": preload("res://game/objects/items/scenes/tier 2/WaterElemental.tscn"), "tier": 2},
		{"id": "goldnugget", 	"scene": preload("res://game/objects/items/scenes/tier 2/GoldNugget.tscn"), "tier": 2},
		#{"id": "goldbar", 		"scene": preload("res://game/objects/items/scenes/tier 2/GoldBar.tscn"), "tier": 2},
		{"id": "well", 			"scene": preload("res://game/objects/items/scenes/tier 2/Well.tscn"), "tier": 2},
		{"id": "gigantring", 	"scene": preload("res://game/objects/items/scenes/tier 2/GigantRing.tscn"), "tier": 2},
		#{"id": "occult", 		"scene": preload("res://game/objects/items/scenes/tier 2/Occult.tscn"), "tier": 2},
		#{"id": "markoftenebris","scene": preload("res://game/objects/items/scenes/tier 2/MarkOfTenebris.tscn"), "tier": 2},
		#{"id": "genomemap", 	"scene": preload("res://game/objects/items/scenes/tier 2/GenomeMap.tscn"), "tier": 2},
		{"id": "ironmaiden", 	"scene": preload("res://game/objects/items/scenes/tier 2/IronMaiden.tscn"), "tier": 2},
		#{"id": "siegehammer", 	"scene": preload("res://game/objects/items/scenes/tier 2/SiegeHammer.tscn"), "tier": 2},
		#{"id": "criticalflower","scene": preload("res://game/objects/items/scenes/tier 2/CriticalFlower.tscn"), "tier": 2},
		#{"id": "mathcircle", 	"scene": preload("res://game/objects/items/scenes/tier 2/MathCircle.tscn"), "tier": 2},
		{"id": "ricochet", 		"scene": preload("res://game/objects/items/scenes/tier 2/Ricochet.tscn"), "tier": 2},
		{"id": "satellitebuff", "scene": preload("res://game/objects/items/scenes/tier 2/SatelliteBuff.tscn"), "tier": 2, "weight": 0.0},
		#{"id": "beard", 		"scene": preload("uid://gn6p1a5qt0zs7"), 	"tier": 1},
			#{"id": "magicseal", 	"scene": preload("res://game/objects/items/scenes/tier 2/MagicSeal.tscn"), "tier": 2}
			#{"id": "accelerator", 	"scene": preload("res://game/objects/items/scenes/tier 2/Accelerator.tscn"), "tier": 2},
			#{"id": "crown", 		"scene": preload("res://game/objects/items/scenes/tier 2/Crown.tscn"), "tier": 2},
			#{"id": "sacrosanct", 	"scene": preload("res://game/objects/items/scenes/tier 2/Sacrosanct.tscn"), "tier": 2},
			#{"id": "scope", 		"scene": preload("res://game/objects/items/scenes/tier 2/Scope.tscn"), "tier": 2},
			#{"id": "amplifier", 	"scene": preload("res://game/objects/items/scenes/tier 2/Amplifier.tscn"), "tier": 2},
			{"id": "diamond", 		"scene": preload("res://game/objects/items/scenes/tier 2/Diamond.tscn"), "tier": 2},
			
		#{"id": "boomerang", 	"scene": preload("uid://duqt5c8r3bui4"), 	"tier": 3},
		{"id": "multricochet", 	"scene": preload("res://game/objects/items/scenes/tier 3/MultRicochet.tscn"), "tier": 3},
		#{"id": "spacetimecircuit", "scene": preload("res://game/objects/items/scenes/tier 3/SpaceTimeCircuit.tscn"), "tier": 3},
		{"id": "starfruit", 		"scene": preload("res://game/objects/items/scenes/tier 3/StarFruit.tscn"), "tier": 3},
		{"id": "assassination", "scene": preload("res://game/objects/items/scenes/tier 3/Assassination.tscn"), "tier": 3},
		{"id": "ballista", 		"scene": preload("res://game/objects/items/scenes/tier 3/Ballista.tscn"), "tier": 3},
		{"id": "beaver_head", "scene": preload("res://game/objects/items/scenes/tier 3/BeaverHead.tscn"), "tier": 3},
		#{"id": "efirblade", 	"scene": preload("res://game/objects/items/scenes/tier 3/EfirBlade.tscn"), "tier": 3},
		#{"id": "necronomicon", 	"scene": preload("res://game/objects/items/scenes/tier 3/Necronomicon.tscn"), "tier": 3},
			#{"id": "undead", 		"scene": preload("res://game/objects/items/scenes/tier 3/Undead.tscn"), "tier": 3},
		
		#{"id": "card6", 		"scene": preload("res://game/objects/items/scenes/tier 4/Card6.tscn"), 		"tier": 4},
		#{"id": "card7", 		"scene": preload("res://game/objects/items/scenes/tier 4/Card7.tscn"), 		"tier": 4},
		#{"id": "card8", 		"scene": preload("res://game/objects/items/scenes/tier 4/Card8.tscn"), 		"tier": 4},
		#{"id": "card9", 		"scene": preload("res://game/objects/items/scenes/tier 4/Card9.tscn"), 		"tier": 4},
		#{"id": "card10", 	"scene": preload("res://game/objects/items/scenes/tier 4/Card10.tscn"), 		"tier": 4},
		#{"id": "cardjack", 	"scene": preload("res://game/objects/items/scenes/tier 4/CardJack.tscn"), 	"tier": 4},
		#{"id": "cardqueen", 	"scene": preload("res://game/objects/items/scenes/tier 4/CardQueen.tscn"), 	"tier": 4},
		#{"id": "cardking", 	"scene": preload("res://game/objects/items/scenes/tier 4/CardKing.tscn"), 	"tier": 4},
		#{"id": "cardace", 	"scene": preload("res://game/objects/items/scenes/tier 4/CardAce.tscn"), 	"tier": 4},
		
	],
	"shop": [
		{"id": "lvlup_def", 	"scene": preload("res://game/objects/items/scenes/tier 0/LvlupDef.tscn"), "tier": 0},
		{"id": "heal", 		"scene": preload("uid://baga6mxgrpf1s"), 	"tier": 0},
		{"id": "heal", 		"scene": preload("uid://baga6mxgrpf1s"), 	"tier": 0},
		{"id": "healalt", 	"scene": preload("uid://ujleakh3r3l0"), 		"tier": 0},
		{"id": "healblack", 	"scene": preload("uid://c83w3v5l3edwc"), 	"tier": 0},
		{"id": "healbig", 	"scene": preload("uid://bvy7i2nw65tyy"), 	"tier": 0},
		{"id": "shield", 	"scene": preload("uid://bpbfutvulj0wd"), 	"tier": 0},
		
		{"id": "heal", 		"scene": preload("uid://baga6mxgrpf1s"), 	"tier": 1},
		{"id": "healalt", 	"scene": preload("uid://ujleakh3r3l0"), 		"tier": 1},
		{"id": "healblack", 	"scene": preload("uid://c83w3v5l3edwc"), 	"tier": 1},
		{"id": "healbig", 	"scene": preload("uid://bvy7i2nw65tyy"), 	"tier": 1},
		{"id": "shield", 	"scene": preload("uid://bpbfutvulj0wd"), 	"tier": 1},
		
		
		#{"id": "homuncules", "scene": preload("uid://ho7q2b6ru1at8"), 	"tier": 1},
		{"id": "seed", 		"scene": preload("uid://ip8r3c7sv2bu9"), 	"tier": 1},
		#{"id": "shine", 		"scene": preload("uid://jq9s4d8tw3cv0"), 	"tier": 1},
		{"id": "bomb", 		"scene": preload("uid://ls1u6f0vy5ex2"), 	"tier": 1},
		{"id": "broom", 		"scene": preload("uid://nu3w8h2xa7gz4"), 	"tier": 1},
		{"id": "sandclock", 	"scene": preload("uid://ov4x9i3yb8ha5"), 	"tier": 1},
		#{"id": "cauldron", 	"scene": preload("uid://ry7a2l6be1kd8"), 	"tier": 1},
		{"id": "harmony", 	"scene": preload("uid://sz8b3m7cf2le9"), 	"tier": 1},
		{"id": "fountain", 	"scene": preload("uid://ta9c4n8dg3mf0"), 	"tier": 1},
		#{"id": "grail", 		"scene": preload("uid://ub0d5o9eh4ng1"), 	"tier": 1},
		{"id": "stardust", 	"scene": preload("uid://vc1e6p0fi5oh2"), 	"tier": 1},
		{"id": "sextant", 	"scene": preload("uid://wd2f7q1gj6pi3"), 	"tier": 1},
		#{"id": "exorcism", 	"scene": preload("uid://bspi32myt8j6q"), 	"tier": 1},
		{"id": "virus", 		"scene": preload("uid://dex02b4e0mukt"), 	"tier": 1},
		{"id": "guillotine", "scene": preload("res://game/objects/items/scenes/tier 1/Guillotine.tscn"), "tier": 1},
		#{"id": "wraith", 	"scene": preload("res://game/objects/items/scenes/tier 1/Wraith.tscn"), 	"tier": 1},
		{"id": "target", 	"scene": preload("res://game/objects/items/scenes/tier 1/Target.tscn"), 	"tier": 1},
		{"id": "radar", 		"scene": preload("res://game/objects/items/scenes/tier 1/Radar.tscn"), 	"tier": 1},
		{"id": "ez", 		"scene": preload("res://game/objects/items/scenes/tier 1/EZ.tscn"), 		"tier": 1},
		{"id": "beard", 		"scene": preload("uid://gn6p1a5qt0zs7"), 	"tier": 1},
		{"id": "torch", 		"scene": preload("uid://qx6z1k5ad0jc7"), 	"tier": 1},
		{"id": "beaverleg", "scene": preload("res://game/objects/items/scenes/tier 1/ItemBeaverLeg.tscn"), "tier": 1},
			{"id": "spiderweb", 	"scene": preload("uid://cgcss4ubm0tjd"), 	"tier": 1},
			#{"id": "mindseye", 	"scene": preload("uid://b2l04uommikl0"), 	"tier": 1},
			{"id": "aegis", 		"scene": preload("uid://ccrdfupi8hyq2"), 	"tier": 1}, 
			{"id": "cross", 		"scene": preload("uid://dk3m8x2nq7wp4"), 	"tier": 1},
			#{"id": "bone", 		"scene": preload("uid://el4n9y3or8xq5"), 	"tier": 1},
			{"id": "meat", 		"scene": preload("uid://fm5o0z4ps9yr6"), 	"tier": 1},
			{"id": "pocketwatch","scene": preload("uid://kr0t5e9ux4dw1"), 	"tier": 1},
			#{"id": "jetfuel", 	"scene": preload("uid://mt2v7g1wz6fy3"), 	"tier": 1},
		
		
		#{"id": "storybook", 	"scene": preload("uid://m6oyxodimxew"), 		"tier": 2},
		#{"id": "penetrating", 	"scene": preload("res://game/objects/items/scenes/tier 2/Penetrating.tscn"), "tier": 2},
		#{"id": "mimic", 			"scene": preload("res://game/objects/items/scenes/tier 2/Mimic_item.tscn"), "tier": 2},
		#{"id": "treasuremap", 	"scene": preload("res://game/objects/items/scenes/tier 2/TreasureMap.tscn"), "tier": 2},
		{"id": "opulence", 		"scene": preload("res://game/objects/items/scenes/tier 2/Opulence.tscn"), "tier": 2},
		#{"id": "guts", 			"scene": preload("res://game/objects/items/scenes/tier 2/Guts.tscn"), "tier": 2},
		{"id": "blackdeal", 		"scene": preload("res://game/objects/items/scenes/tier 2/BlackDeal.tscn"), "tier": 2},
		#{"id": "ouroboros", 	"scene": preload("res://game/objects/items/scenes/tier 2/Ouroboros.tscn"), "tier": 2},
		{"id": "fernlucky", 	"scene": preload("res://game/objects/items/scenes/tier 2/FernLucky.tscn"), "tier": 2},
		{"id": "clover", 		"scene": preload("res://game/objects/items/scenes/tier 2/Clover.tscn"), "tier": 2},
		#{"id": "magicgrimoire","scene": preload("res://game/objects/items/scenes/tier 2/MagicGrimoire.tscn"), "tier": 2},
		{"id": "manaflame", 		"scene": preload("res://game/objects/items/scenes/tier 2/ManaFlame.tscn"), "tier": 2},
		#{"id": "blackbrand", 	"scene": preload("res://game/objects/items/scenes/tier 2/BlackBrand.tscn"), "tier": 2},
		#{"id": "desperado", 	"scene": preload("res://game/objects/items/scenes/tier 2/Desperado.tscn"), "tier": 2},
		{"id": "wildwind", 		"scene": preload("res://game/objects/items/scenes/tier 2/WildWind.tscn"), "tier": 2},
		#{"id": "zerotohundred","scene": preload("res://game/objects/items/scenes/tier 2/ZeroToHundred.tscn"), "tier": 2},
		{"id": "salamandra", 	"scene": preload("res://game/objects/items/scenes/tier 2/Salamandra.tscn"), "tier": 2},
		{"id": "dragonheart", 	"scene": preload("res://game/objects/items/scenes/tier 2/DragonHeart.tscn"), "tier": 2},
		#{"id": "executionersaxe", "scene": preload("res://game/objects/items/scenes/tier 2/ExecutionersAxe.tscn"), "tier": 2},
		{"id": "eagleseye", 	"scene": preload("res://game/objects/items/scenes/tier 2/EaglesEye.tscn"), "tier": 2},
		#{"id": "laserscope", 	"scene": preload("res://game/objects/items/scenes/tier 2/LaserScope.tscn"), "tier": 2},
		{"id": "hunter", 		"scene": preload("res://game/objects/items/scenes/tier 2/Hunter.tscn"), "tier": 2},
		{"id": "astrolabia", 	"scene": preload("res://game/objects/items/scenes/tier 2/Astrolabia.tscn"), "tier": 2},
		#{"id": "planetary", 	"scene": preload("res://game/objects/items/scenes/tier 2/Planetary.tscn"), "tier": 2},
		#{"id": "telescope", 	"scene": preload("res://game/objects/items/scenes/tier 2/Telescope.tscn"), "tier": 2},
		#{"id": "lantern", 		"scene": preload("res://game/objects/items/scenes/tier 2/Lantern.tscn"), "tier": 2},
		{"id": "balllightning","scene": preload("res://game/objects/items/scenes/tier 2/BallLightning.tscn"), "tier": 2},
		#{"id": "waterelemental", "scene": preload("res://game/objects/items/scenes/tier 2/WaterElemental.tscn"), "tier": 2},
		{"id": "goldnugget", 	"scene": preload("res://game/objects/items/scenes/tier 2/GoldNugget.tscn"), "tier": 2},
		#{"id": "goldbar", 		"scene": preload("res://game/objects/items/scenes/tier 2/GoldBar.tscn"), "tier": 2},
		{"id": "well", 			"scene": preload("res://game/objects/items/scenes/tier 2/Well.tscn"), "tier": 2},
		{"id": "gigantring", 	"scene": preload("res://game/objects/items/scenes/tier 2/GigantRing.tscn"), "tier": 2},
		#{"id": "occult", 		"scene": preload("res://game/objects/items/scenes/tier 2/Occult.tscn"), "tier": 2},
		#{"id": "markoftenebris","scene": preload("res://game/objects/items/scenes/tier 2/MarkOfTenebris.tscn"), "tier": 2},
		#{"id": "genomemap", 	"scene": preload("res://game/objects/items/scenes/tier 2/GenomeMap.tscn"), "tier": 2},
		{"id": "ironmaiden", 	"scene": preload("res://game/objects/items/scenes/tier 2/IronMaiden.tscn"), "tier": 2},
		#{"id": "siegehammer", 	"scene": preload("res://game/objects/items/scenes/tier 2/SiegeHammer.tscn"), "tier": 2},
		#{"id": "criticalflower","scene": preload("res://game/objects/items/scenes/tier 2/CriticalFlower.tscn"), "tier": 2},
		#{"id": "mathcircle", 	"scene": preload("res://game/objects/items/scenes/tier 2/MathCircle.tscn"), "tier": 2},
		{"id": "ricochet", 		"scene": preload("res://game/objects/items/scenes/tier 2/Ricochet.tscn"), "tier": 2},
		{"id": "satellitebuff", "scene": preload("res://game/objects/items/scenes/tier 2/SatelliteBuff.tscn"), "tier": 2, "weight": 0.0},
				#{"id": "toycastle", 	"scene": preload("res://game/objects/items/scenes/tier 2/ToyCastle.tscn"), "tier": 2},
				#{"id": "cyborg", 		"scene": preload("res://game/objects/items/scenes/tier 2/Cyborg.tscn"), "tier": 2},
				{"id": "joker", 			"scene": preload("res://game/objects/items/scenes/tier 2/Joker.tscn"), "tier": 2},
				{"id": "uranium", 		"scene": preload("res://game/objects/items/scenes/tier 2/Uranium.tscn"), "tier": 2},
				#{"id": "starmap", 		"scene": preload("res://game/objects/items/scenes/tier 2/StarMap.tscn"), "tier": 2},
		
		#{"id": "boomerang", 	"scene": preload("uid://duqt5c8r3bui4"), 	"tier": 3},
		{"id": "multricochet", 	"scene": preload("res://game/objects/items/scenes/tier 3/MultRicochet.tscn"), "tier": 3},
		#{"id": "spacetimecircuit", "scene": preload("res://game/objects/items/scenes/tier 3/SpaceTimeCircuit.tscn"), "tier": 3},
		{"id": "starfruit", 		"scene": preload("res://game/objects/items/scenes/tier 3/StarFruit.tscn"), "tier": 3},
		{"id": "assassination", "scene": preload("res://game/objects/items/scenes/tier 3/Assassination.tscn"), "tier": 3},
		{"id": "ballista", 		"scene": preload("res://game/objects/items/scenes/tier 3/Ballista.tscn"), "tier": 3},
		{"id": "beaver_head", "scene": preload("res://game/objects/items/scenes/tier 3/BeaverHead.tscn"), "tier": 3},
		#{"id": "efirblade", 	"scene": preload("res://game/objects/items/scenes/tier 3/EfirBlade.tscn"), "tier": 3},
		#{"id": "necronomicon", 	"scene": preload("res://game/objects/items/scenes/tier 3/Necronomicon.tscn"), "tier": 3},
			{"id": "secondheart", 	"scene": preload("res://game/objects/items/scenes/tier 3/SecondHeart.tscn"), "tier": 3},
		
		#{"id": "card6", 		"scene": preload("res://game/objects/items/scenes/tier 4/Card6.tscn"), 		"tier": 4},
		#{"id": "card7", 		"scene": preload("res://game/objects/items/scenes/tier 4/Card7.tscn"), 		"tier": 4},
		#{"id": "card8", 		"scene": preload("res://game/objects/items/scenes/tier 4/Card8.tscn"), 		"tier": 4},
		#{"id": "card9", 		"scene": preload("res://game/objects/items/scenes/tier 4/Card9.tscn"), 		"tier": 4},
		#{"id": "card10", 	"scene": preload("res://game/objects/items/scenes/tier 4/Card10.tscn"), 		"tier": 4},
		#{"id": "cardjack", 	"scene": preload("res://game/objects/items/scenes/tier 4/CardJack.tscn"), 	"tier": 4},
		#{"id": "cardqueen", 	"scene": preload("res://game/objects/items/scenes/tier 4/CardQueen.tscn"), 	"tier": 4},
		#{"id": "cardking", 	"scene": preload("res://game/objects/items/scenes/tier 4/CardKing.tscn"), 	"tier": 4},
		#{"id": "cardace", 	"scene": preload("res://game/objects/items/scenes/tier 4/CardAce.tscn"), 	"tier": 4},
	
	],
	"chest": [
		{"id": "heal", 		"scene": preload("uid://baga6mxgrpf1s"), 	"tier": 0},
		{"id": "healalt", 	"scene": preload("uid://ujleakh3r3l0"), 		"tier": 0},
		{"id": "healblack", 	"scene": preload("uid://c83w3v5l3edwc"), 	"tier": 0},
		{"id": "healbig", 	"scene": preload("uid://bvy7i2nw65tyy"), 	"tier": 0},
		{"id": "shield", 	"scene": preload("uid://bpbfutvulj0wd"), 	"tier": 0},
		{"id": "heal", 		"scene": preload("uid://baga6mxgrpf1s"), 	"tier": 1},
		{"id": "healalt", 	"scene": preload("uid://ujleakh3r3l0"), 		"tier": 1},
		{"id": "healblack", 	"scene": preload("uid://c83w3v5l3edwc"), 	"tier": 1},
		{"id": "healbig", 	"scene": preload("uid://bvy7i2nw65tyy"), 	"tier": 1},
		{"id": "shield", 	"scene": preload("uid://bpbfutvulj0wd"), 	"tier": 1},
		
		#{"id": "homuncules", "scene": preload("uid://ho7q2b6ru1at8"), 	"tier": 1},
		{"id": "seed", 		"scene": preload("uid://ip8r3c7sv2bu9"), 	"tier": 1},
		#{"id": "shine", 		"scene": preload("uid://jq9s4d8tw3cv0"), 	"tier": 1},
		{"id": "bomb", 		"scene": preload("uid://ls1u6f0vy5ex2"), 	"tier": 1},
		{"id": "broom", 		"scene": preload("uid://nu3w8h2xa7gz4"), 	"tier": 1},
		{"id": "sandclock", 	"scene": preload("uid://ov4x9i3yb8ha5"), 	"tier": 1},
		#{"id": "cauldron", 	"scene": preload("uid://ry7a2l6be1kd8"), 	"tier": 1},
		{"id": "harmony", 	"scene": preload("uid://sz8b3m7cf2le9"), 	"tier": 1},
		{"id": "fountain", 	"scene": preload("uid://ta9c4n8dg3mf0"), 	"tier": 1},
		#{"id": "grail", 		"scene": preload("uid://ub0d5o9eh4ng1"), 	"tier": 1},
		{"id": "stardust", 	"scene": preload("uid://vc1e6p0fi5oh2"), 	"tier": 1},
		{"id": "sextant", 	"scene": preload("uid://wd2f7q1gj6pi3"), 	"tier": 1},
		#{"id": "exorcism", 	"scene": preload("uid://bspi32myt8j6q"), 	"tier": 1},
		{"id": "virus", 		"scene": preload("uid://dex02b4e0mukt"), 	"tier": 1},
		{"id": "guillotine", "scene": preload("res://game/objects/items/scenes/tier 1/Guillotine.tscn"), "tier": 1},
		#{"id": "wraith", 	"scene": preload("res://game/objects/items/scenes/tier 1/Wraith.tscn"), 	"tier": 1},
		{"id": "target", 	"scene": preload("res://game/objects/items/scenes/tier 1/Target.tscn"), 	"tier": 1},
		{"id": "radar", 		"scene": preload("res://game/objects/items/scenes/tier 1/Radar.tscn"), 	"tier": 1},
		{"id": "ez", 		"scene": preload("res://game/objects/items/scenes/tier 1/EZ.tscn"), 		"tier": 1},
		{"id": "torch", 		"scene": preload("uid://qx6z1k5ad0jc7"), 	"tier": 1},
		#{"id": "beard", 		"scene": preload("uid://gn6p1a5qt0zs7"), 	"tier": 1},
		{"id": "beaverleg", "scene": preload("res://game/objects/items/scenes/tier 1/ItemBeaverLeg.tscn"), "tier": 1},
		
		#{"id": "storybook", 	"scene": preload("uid://m6oyxodimxew"), 		"tier": 2},
		#{"id": "penetrating", 	"scene": preload("res://game/objects/items/scenes/tier 2/Penetrating.tscn"), "tier": 2},
		#{"id": "mimic", 			"scene": preload("res://game/objects/items/scenes/tier 2/Mimic_item.tscn"), "tier": 2},
		#{"id": "treasuremap", 	"scene": preload("res://game/objects/items/scenes/tier 2/TreasureMap.tscn"), "tier": 2},
		{"id": "opulence", 		"scene": preload("res://game/objects/items/scenes/tier 2/Opulence.tscn"), "tier": 2},
		#{"id": "guts", 			"scene": preload("res://game/objects/items/scenes/tier 2/Guts.tscn"), "tier": 2},
		{"id": "blackdeal", 		"scene": preload("res://game/objects/items/scenes/tier 2/BlackDeal.tscn"), "tier": 2},
		#{"id": "ouroboros", 	"scene": preload("res://game/objects/items/scenes/tier 2/Ouroboros.tscn"), "tier": 2},
		{"id": "fernlucky", 	"scene": preload("res://game/objects/items/scenes/tier 2/FernLucky.tscn"), "tier": 2},
		{"id": "clover", 		"scene": preload("res://game/objects/items/scenes/tier 2/Clover.tscn"), "tier": 2},
		#{"id": "magicgrimoire","scene": preload("res://game/objects/items/scenes/tier 2/MagicGrimoire.tscn"), "tier": 2},
		{"id": "manaflame", 		"scene": preload("res://game/objects/items/scenes/tier 2/ManaFlame.tscn"), "tier": 2},
		#{"id": "blackbrand", 	"scene": preload("res://game/objects/items/scenes/tier 2/BlackBrand.tscn"), "tier": 2},
		#{"id": "desperado", 	"scene": preload("res://game/objects/items/scenes/tier 2/Desperado.tscn"), "tier": 2},
		{"id": "wildwind", 		"scene": preload("res://game/objects/items/scenes/tier 2/WildWind.tscn"), "tier": 2},
		#{"id": "zerotohundred","scene": preload("res://game/objects/items/scenes/tier 2/ZeroToHundred.tscn"), "tier": 2},
		{"id": "salamandra", 	"scene": preload("res://game/objects/items/scenes/tier 2/Salamandra.tscn"), "tier": 2},
		{"id": "dragonheart", 	"scene": preload("res://game/objects/items/scenes/tier 2/DragonHeart.tscn"), "tier": 2},
		#{"id": "executionersaxe", "scene": preload("res://game/objects/items/scenes/tier 2/ExecutionersAxe.tscn"), "tier": 2},
		{"id": "eagleseye", 	"scene": preload("res://game/objects/items/scenes/tier 2/EaglesEye.tscn"), "tier": 2},
		#{"id": "laserscope", 	"scene": preload("res://game/objects/items/scenes/tier 2/LaserScope.tscn"), "tier": 2},
		{"id": "hunter", 		"scene": preload("res://game/objects/items/scenes/tier 2/Hunter.tscn"), "tier": 2},
		{"id": "astrolabia", 	"scene": preload("res://game/objects/items/scenes/tier 2/Astrolabia.tscn"), "tier": 2},
		#{"id": "planetary", 	"scene": preload("res://game/objects/items/scenes/tier 2/Planetary.tscn"), "tier": 2},
		#{"id": "telescope", 	"scene": preload("res://game/objects/items/scenes/tier 2/Telescope.tscn"), "tier": 2},
		#{"id": "lantern", 		"scene": preload("res://game/objects/items/scenes/tier 2/Lantern.tscn"), "tier": 2},
		{"id": "balllightning","scene": preload("res://game/objects/items/scenes/tier 2/BallLightning.tscn"), "tier": 2},
		#{"id": "waterelemental", "scene": preload("res://game/objects/items/scenes/tier 2/WaterElemental.tscn"), "tier": 2},
		{"id": "goldnugget", 	"scene": preload("res://game/objects/items/scenes/tier 2/GoldNugget.tscn"), "tier": 2},
		#{"id": "goldbar", 		"scene": preload("res://game/objects/items/scenes/tier 2/GoldBar.tscn"), "tier": 2},
		{"id": "well", 			"scene": preload("res://game/objects/items/scenes/tier 2/Well.tscn"), "tier": 2},
		{"id": "gigantring", 	"scene": preload("res://game/objects/items/scenes/tier 2/GigantRing.tscn"), "tier": 2},
		#{"id": "occult", 		"scene": preload("res://game/objects/items/scenes/tier 2/Occult.tscn"), "tier": 2},
		#{"id": "markoftenebris","scene": preload("res://game/objects/items/scenes/tier 2/MarkOfTenebris.tscn"), "tier": 2},
		#{"id": "genomemap", 	"scene": preload("res://game/objects/items/scenes/tier 2/GenomeMap.tscn"), "tier": 2},
		{"id": "ironmaiden", 	"scene": preload("res://game/objects/items/scenes/tier 2/IronMaiden.tscn"), "tier": 2},
		#{"id": "siegehammer", 	"scene": preload("res://game/objects/items/scenes/tier 2/SiegeHammer.tscn"), "tier": 2},
		#{"id": "criticalflower","scene": preload("res://game/objects/items/scenes/tier 2/CriticalFlower.tscn"), "tier": 2},
		#{"id": "mathcircle", 	"scene": preload("res://game/objects/items/scenes/tier 2/MathCircle.tscn"), "tier": 2},
		{"id": "ricochet", 		"scene": preload("res://game/objects/items/scenes/tier 2/Ricochet.tscn"), "tier": 2},
		{"id": "satellitebuff", "scene": preload("res://game/objects/items/scenes/tier 2/SatelliteBuff.tscn"), "tier": 2, "weight": 0.0},
			
		#{"id": "boomerang", 	"scene": preload("uid://duqt5c8r3bui4"), 	"tier": 3},
		{"id": "multricochet", 	"scene": preload("res://game/objects/items/scenes/tier 3/MultRicochet.tscn"), "tier": 3},
		#{"id": "spacetimecircuit", "scene": preload("res://game/objects/items/scenes/tier 3/SpaceTimeCircuit.tscn"), "tier": 3},
		{"id": "starfruit", 		"scene": preload("res://game/objects/items/scenes/tier 3/StarFruit.tscn"), "tier": 3},
		{"id": "assassination", "scene": preload("res://game/objects/items/scenes/tier 3/Assassination.tscn"), "tier": 3},
		{"id": "ballista", 		"scene": preload("res://game/objects/items/scenes/tier 3/Ballista.tscn"), "tier": 3},
		{"id": "beaver_head", "scene": preload("res://game/objects/items/scenes/tier 3/BeaverHead.tscn"), "tier": 3},
		#{"id": "efirblade", 	"scene": preload("res://game/objects/items/scenes/tier 3/EfirBlade.tscn"), "tier": 3},
		#{"id": "necronomicon", 	"scene": preload("res://game/objects/items/scenes/tier 3/Necronomicon.tscn"), "tier": 3},
		
		#{"id": "card6", 		"scene": preload("res://game/objects/items/scenes/tier 4/Card6.tscn"), 		"tier": 4},
		#{"id": "card7", 		"scene": preload("res://game/objects/items/scenes/tier 4/Card7.tscn"), 		"tier": 4},
		#{"id": "card8", 		"scene": preload("res://game/objects/items/scenes/tier 4/Card8.tscn"), 		"tier": 4},
		#{"id": "card9", 		"scene": preload("res://game/objects/items/scenes/tier 4/Card9.tscn"), 		"tier": 4},
		#{"id": "card10", 	"scene": preload("res://game/objects/items/scenes/tier 4/Card10.tscn"), 		"tier": 4},
		#{"id": "cardjack", 	"scene": preload("res://game/objects/items/scenes/tier 4/CardJack.tscn"), 	"tier": 4},
		#{"id": "cardqueen", 	"scene": preload("res://game/objects/items/scenes/tier 4/CardQueen.tscn"), 	"tier": 4},
		#{"id": "cardking", 	"scene": preload("res://game/objects/items/scenes/tier 4/CardKing.tscn"), 	"tier": 4},
		#{"id": "cardace", 	"scene": preload("res://game/objects/items/scenes/tier 4/CardAce.tscn"), 	"tier": 4},
		
	],
	"armory": [
	],
	## Предметы для прямого спавна вне обычных пулов.
	"all": [
		{"id": "lvlup", "scene": preload("uid://ywfb4cg1rk1u"), "tier": 0},
		{"id": "promotion", "scene": preload("res://game/objects/items/scenes/tier 3/Promotion.tscn"), "tier": 3, "weight": 0.0},
		{"id": "biology_genius", "scene": preload("res://game/objects/items/scenes/tier 3/Biology_genius.tscn"), "tier": 3, "weight": 0.0},
	],
}

var rng := RandomNumberGenerator.new()
var last_picked_item_id: String = ""
var _last_picked_scene_path := ""
var inventory_pickups: Array[Dictionary] = []
var reroll_active := false
var _next_pickup_serial := 0
var _rerolled_uniques := {}
var _legacy_inventory := false

func unlock_item(id: String) -> void:
	unlocked_items[id] = true
	save_config()

func mark_picked(id: String, scene_path := "") -> void:
	if GameState.in_tutorial:
		return
	if id != "blueprint":
		last_picked_item_id = id
		_last_picked_scene_path = scene_path
	if not unlocked_items.get(id):
		return
	run_picked_items[id] = true
	discovered_items[id] = true
	if id not in UNIQUE_ONCE_ITEMS:
		picked_items[id] = true
	save_config()

func reset_run() -> void:
	run_picked_items.clear()
	last_picked_item_id = ""
	_last_picked_scene_path = ""
	runtime_weight_add.clear()
	inventory_pickups.clear()
	_rerolled_uniques.clear()
	_next_pickup_serial = 0
	_legacy_inventory = false
	reroll_active = false


func capture_run_state() -> Dictionary:
	return {
		"picked": run_picked_items,
		"last_id": last_picked_item_id,
		"last_scene": _last_picked_scene_path,
		"weight_add": runtime_weight_add,
		"inventory_pickups": inventory_pickups,
		"next_pickup_serial": _next_pickup_serial,
		"rerolled_uniques": _rerolled_uniques,
		"legacy_inventory": _legacy_inventory,
	}


func restore_run_state(state: Dictionary) -> void:
	run_picked_items.assign(state.get("picked", {}))
	last_picked_item_id = str(state.get("last_id", ""))
	_last_picked_scene_path = str(state.get("last_scene", ""))
	runtime_weight_add.assign(state.get("weight_add", {}))
	inventory_pickups.assign(state.get("inventory_pickups", []))
	_next_pickup_serial = int(state.get("next_pickup_serial", 0))
	_rerolled_uniques.assign(state.get("rerolled_uniques", {}))
	_legacy_inventory = bool(state.get("legacy_inventory", not state.has("inventory_pickups")))


func restore_inventory_history(player: Node, hud: Node, floor: int) -> void:
	var counts := {}
	for pickup in inventory_pickups:
		counts[pickup.id] = int(counts.get(pickup.id, 0)) + 1
	var missing: Array[Dictionary] = []
	var stacks: Array[Dictionary] = hud.capture_inventory()
	stacks.reverse() # The HUD puts the newest distinct item first.
	for stack in stacks:
		for copy in maxi(0, stack.count - int(counts.get(stack.id, 0))):
			missing.append(stack)
	_legacy_inventory = false
	if missing.is_empty():
		return

	# Old checkpoints only stored stacks in first-pickup order and the latest
	# non-Blueprint pickup. Recover that last copy if there is no recorded suffix.
	if inventory_pickups.is_empty():
		for index in range(missing.size() - 1, -1, -1):
			if missing[index].id == last_picked_item_id:
				missing.append(missing.pop_at(index))
				break
	var old_pickups := PICKUP_EFFECTS.recover_legacy(player, missing, floor, _next_pickup_serial)
	_next_pickup_serial += old_pickups.size()
	old_pickups.append_array(inventory_pickups)
	inventory_pickups = old_pickups


func record_inventory_pickup(item: Item, before: Dictionary) -> void:
	var serial := _next_pickup_serial
	_next_pickup_serial += 1
	inventory_pickups.append({
		"id": item.item_id,
		"effect_id": last_picked_item_id if item.item_id == "blueprint" else item.item_id,
		"tier": item.get_loot_tier(),
		"scene": item.scene_file_path,
		"serial": serial,
		"changes": PICKUP_EFFECTS.record(item.player, before, serial),
	})


func remove_latest_inventory_pickup(player: Node) -> Dictionary:
	var index := inventory_pickups.size() - 1
	while index >= 0 and inventory_pickups[index].id in PERMANENT_ITEMS:
		index -= 1
	return remove_inventory_pickup_at(player, index)


func remove_inventory_pickup_at(player: Node, index: int) -> Dictionary:
	if index < 0 or index >= inventory_pickups.size() or inventory_pickups[index].id in PERMANENT_ITEMS:
		return {}
	var entry: Dictionary = inventory_pickups.pop_at(index)
	if index < inventory_pickups.size():
		PICKUP_EFFECTS.rebase_later_pickups(player, entry, inventory_pickups.slice(index))
	PICKUP_EFFECTS.remove(player, entry.changes, entry.serial)
	if entry.id == last_picked_item_id:
		last_picked_item_id = ""
		_last_picked_scene_path = ""
		for i in range(inventory_pickups.size() - 1, -1, -1):
			if inventory_pickups[i].id != "blueprint":
				last_picked_item_id = inventory_pickups[i].id
				_last_picked_scene_path = inventory_pickups[i].scene
				break
	return entry


func note_item_revival_spent(serial: int, hp_bonus_cost: int) -> void:
	if serial < 0 or hp_bonus_cost == 0:
		return
	for pickup in inventory_pickups:
		if pickup.serial == serial:
			var deltas: Dictionary = pickup.changes.player
			deltas["hp_bonus"] = int(deltas.get("hp_bonus", 0)) - hp_bonus_cost
			return


func prepare_inventory_reroll(hud: Node, trigger_item: Item) -> Array[Dictionary]:
	var displayed_count := 0
	for entry in hud.capture_inventory():
		displayed_count += entry.count
	if displayed_count != inventory_pickups.size():
		return []

	update_unlocks()
	var originals: Array[Dictionary] = inventory_pickups.filter(
		func(pickup): return pickup.id not in PERMANENT_ITEMS
	)
	originals.reverse()
	originals.push_front({"id": trigger_item.item_id, "tier": trigger_item.get_loot_tier()})
	var pools := _reroll_pools()
	var reserved := _rerolled_uniques.duplicate()
	var results: Array[Dictionary] = []
	for start in range(0, originals.size(), REROLL_BATCH_SIZE):
		var batch_uniques := {}
		for index in range(start, mini(start + REROLL_BATCH_SIZE, originals.size())):
			var source := originals[index]
			var tier: int = _reroll_card_tier(rng.randf()) if source.id in CARD_IDS else source.tier
			var rolled := _roll_replacement(pools.get(tier, {}).values(), source.id, reserved, tier)
			if rolled.is_empty():
				return []
			results.append(rolled)
			if rolled.id in UNIQUE_ONCE_ITEMS:
				batch_uniques[rolled.id] = true
		reserved.merge(batch_uniques)
	return results


func reserve_rerolled_uniques(results: Array[Dictionary]) -> void:
	for rolled in results:
		if rolled.id in UNIQUE_ONCE_ITEMS:
			_rerolled_uniques[rolled.id] = true


func _roll_replacement(pool: Array, source_id: String, reserved: Dictionary, tier: int) -> Dictionary:
	var eligible: Array = []
	var locked_fallback: Array = []
	for item in pool:
		if item.id == source_id or reserved.has(item.id):
			continue
		var weight := 1.0 if tier == 4 else get_spawn_weight(item, false, true)
		if weight <= 0.0:
			continue
		var candidate := {"item": item, "weight": weight}
		if tier == 4 or is_unlocked(item.id):
			eligible.append(candidate)
		else:
			locked_fallback.append(candidate)
	# A fresh profile can unlock Beaver Head before it has any other tier-3
	# drops. Keep this replacement in its tier without unlocking normal drops.
	return _weighted_pick(locked_fallback if eligible.is_empty() else eligible)


func _reroll_pools() -> Dictionary:
	var pools := {}
	for pool_name in ["treasure", "shop", "chest"]:
		for item in POOLS[pool_name]:
			if item.id == "beaver_head":
				continue
			if not pools.has(item.tier):
				pools[item.tier] = {}
			if not pools[item.tier].has(item.id):
				pools[item.tier][item.id] = item
	# Shops and chests also offer tier-0 consumables as tier-1 loot.
	# Keep those entries in ordinary loot, but only reroll into them at tier 0.
	var tier_zero: Dictionary = pools.get(0, {})
	for tier in pools:
		if tier == 0:
			continue
		for id in tier_zero:
			pools[tier].erase(id)
	# Cards are a distinct reroll pool; this does not add them to ordinary drops.
	pools[4] = _card_entries()
	return pools


func _card_entries() -> Dictionary:
	var cards := {}
	for i in CARD_IDS.size():
		var id: String = CARD_IDS[i]
		cards[id] = {"id": id, "tier": 4, "scene": REROLL_CARD_SCENES[i]}
	return cards


func _reroll_card_tier(roll: float) -> int:
	if roll < 0.20:
		return 1
	if roll < 0.25:
		return 2
	if roll < 0.26:
		return 3
	return 4


func _is_locked_secret(id: String) -> bool:
	return id in SECRET_ITEMS and not is_unlocked(id)


func get_item_scene(id: String, path: String = "") -> PackedScene:
	if path.begins_with("res://game/objects/items/") and ResourceLoader.exists(path, "PackedScene"):
		return load(path) as PackedScene
	if id in CARD_IDS:
		return REROLL_CARD_SCENES[CARD_IDS.find(id)]
	for pool in POOLS.values():
		for item in pool:
			if item.id == id:
				return item.scene
	return null


func add_runtime_weight(item_id: String, amount: float) -> void:
	if item_id.is_empty() or amount == 0.0:
		return
	runtime_weight_add[item_id] = float(runtime_weight_add.get(item_id, 0.0)) + amount

func apply_item_effect_by_id(id: String, player: Node) -> bool:
	if id.is_empty() or id == "blueprint":
		return false
	for pool in POOLS.values():
		for item in pool:
			if item.id == id:
				return _apply_item_scene(item.scene, player)
	return false

func apply_last_item_effect(player: Node) -> bool:
	if not _last_picked_scene_path.is_empty() and ResourceLoader.exists(_last_picked_scene_path, "PackedScene"):
		var scene := load(_last_picked_scene_path) as PackedScene
		if scene != null:
			return _apply_item_scene(scene, player)
	return apply_item_effect_by_id(last_picked_item_id, player)


func _apply_item_scene(scene: PackedScene, player: Node) -> bool:
	var item := scene.instantiate() as Item
	if item == null:
		return false
	item.player = player
	item.apply_effect()
	item.queue_free()
	return true

func recharge_floor_items(player: Node) -> void:
	if player.has_method("recharge_force_shield"):
		player.recharge_force_shield()

func is_unlocked(id: String) -> bool:
	return unlocked_items.get(id, false)

func is_picked(id: String) -> bool:
	return picked_items.get(id, false)

func is_discovered(id: String) -> bool:
	return discovered_items.get(id, false) or picked_items.get(id, false)

func is_picked_this_run(id: String) -> bool:
	return run_picked_items.get(id, false)

## Возвращает tier предмета из пулов, или -1 если id не найден.
func get_item_tier(id: String) -> int:
	if id in CARD_IDS:
		return 4
	var found := -1
	for pool in POOLS.values():
		for item in pool:
			if item.id == id:
				found = maxi(found, int(item.get("tier", -1)))
	return found

## Общий список для счётчика и коллекции. Повышения характеристик не коллекционируются.
func get_collection_entries() -> Dictionary:
	var entries := {}
	for pool in POOLS.values():
		for item in pool:
			if item.id in ["lvlup", "lvlup_def", "lvlup_atk"] or entries.has(item.id):
				continue
			entries[item.id] = item
	entries.merge(_card_entries(), true)
	return entries


func get_item_unlock_counts() -> String:
	update_unlocks()
	var ids := get_collection_entries().keys()
	return "%d/%d" % [ids.filter(is_unlocked).size(), ids.size()]

func save_config() -> void:
	var cfg := ConfigFile.new()
	for k in unlocked_items:
		cfg.set_value("unlocks", k, true)
	for k in picked_items:
		cfg.set_value("picked", k, true)
	for k in discovered_items:
		cfg.set_value("discovered", k, true)
	cfg.save(SAVE_PATH)

func load_config() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)

	# Дефолтные разблокированные всегда добавляем
	for id in DEFAULT_UNLOCKED:
		unlocked_items[id] = true
	for id in DEFAULT_PICK:
		picked_items[id] = true
		discovered_items[id] = true

	if err == OK:
		for sec in ["unlocks", "picked", "discovered"]:
			if not cfg.has_section(sec):
				continue
			for k in cfg.get_section_keys(sec):
				match sec:
					"unlocks":
						unlocked_items[k] = true
					"picked":
						picked_items[k] = true
						discovered_items[k] = true
					"discovered":
						discovered_items[k] = true
	else:
		save_config()

	var cleaned_unique := false
	for id in UNIQUE_ONCE_ITEMS:
		if picked_items.erase(id):
			cleaned_unique = true
	if cleaned_unique:
		save_config()

func _ready() -> void:
	load_config()
	update_unlocks()
	save_config()
	AchievementManager.achievement_unlocked.connect(_on_achievement_unlocked)

func _on_achievement_unlocked(_popup_path: String) -> void:
	update_unlocks()
	save_config()

func update_unlocks() -> void:
	## Собираем, какие гейтнутые предметы сейчас открыты хотя бы одной ачивкой.
	var gated_unlocked: Dictionary = {}
	var gated_ids: Dictionary = {}
	for ach_id in AchivStatsRegistry.ITEM_UNLOCKS.keys():
		var ach_ok := AchievementManager.is_unlocked(ach_id)
		for item_id in AchivStatsRegistry.ITEM_UNLOCKS[ach_id]:
			gated_ids[item_id] = true
			if ach_ok:
				gated_unlocked[item_id] = true
	for item_id in gated_ids.keys():
		if gated_unlocked.has(item_id):
			unlocked_items[item_id] = true
		else:
			# Снимаем с сейва, если предмет гейтится и ни одна ачивка ещё не открыта.
			unlocked_items.erase(item_id)

func get_spawn_weight(item: Dictionary, include_held_cards := true, allow_locked := false,
		allow_unique_repeat := false) -> float:
	if not DungeonManager.is_random_drop_allowed(item.id) or _is_locked_secret(item.id):
		return 0.0
	if not allow_locked and not is_unlocked(item.id):
		return 0.0

	if not allow_unique_repeat and item.id in UNIQUE_ONCE_ITEMS \
			and (is_picked_this_run(item.id) or _rerolled_uniques.has(item.id)):
		return 0.0

	var w := float(item.get("weight", 1.0))
	w += float(runtime_weight_add.get(item.id, 0.0))

	if is_picked(item.id) and item.id not in UNIQUE_ONCE_ITEMS:
		w += REPEAT_PICKED_BONUS

	for rule in WEIGHT_SYNERGIES:
		if not is_picked(rule.source):
			continue
		if item.id in rule.targets:
			w *= float(rule.get("multiplier", 1.0))
			w += float(rule.get("add", 0.0))

	if include_held_cards and item.id in CARD_IDS:
		var held_cards := {}
		for pickup in inventory_pickups:
			if pickup.id in CARD_SYNERGY_SOURCES:
				held_cards[pickup.id] = true
		for source_id in CARD_SYNERGY_SOURCES:
			if source_id == item.id:
				continue
			if held_cards.has(source_id) or (_legacy_inventory and is_picked_this_run(source_id)):
				w += CARD_PICK_SYNERGY_ADD

	return maxf(w, 0.0)

func random_pick(pool_type: String, tiers: Array) -> Dictionary:
	update_unlocks()
	var pool: Array = POOLS.get(pool_type, []).filter(
		func(i): return i.tier in tiers
	)
	if pool.is_empty():
		return {}

	var candidates: Array = []
	for item in pool:
		var w := get_spawn_weight(item)
		if w <= 0.0:
			continue
		candidates.append({"item": item, "weight": w})

	return _weighted_pick(candidates)


func _weighted_pick(candidates: Array) -> Dictionary:
	if candidates.is_empty():
		return {}

	var total := 0.0
	for c in candidates:
		total += c.weight

	var r := rng.randf() * total
	var acc := 0.0
	for c in candidates:
		acc += c.weight
		if r <= acc:
			return c.item

	return candidates[0].item

func pick_secret_item(tier: int, category := "", excluded: Array = [], allow_unique_repeat := false) -> String:
	if category == "statup":
		return "lvlup"
	var candidates := []
	var seen := {}
	for pool in POOLS.values():
		for item in pool:
			var id: String = item.id
			if item.tier != tier or seen.has(id) or id in excluded:
				continue
			if category == "heal" and not id.begins_with("heal") and id != "shield":
				continue
			var weight := get_spawn_weight(item, true, false, allow_unique_repeat)
			if weight > 0.0:
				seen[id] = true
				candidates.append({"item": item, "weight": weight})
	return _weighted_pick(candidates).get("id", "")


func secret_item_name(id: String) -> String:
	if id == "lvlup":
		return "Random Stat Up"
	var item := _secret_item(id)
	if item.is_empty():
		return id
	var pickup: Node = item.scene.instantiate()
	var title: String = pickup.item_name
	pickup.free()
	return title if not title.is_empty() else id


func _secret_item(id: String) -> Dictionary:
	for pool in POOLS.values():
		for item in pool:
			if item.id == id:
				return item
	return {}


func make_secret_item_preview(id: String) -> Node2D:
	var item := _secret_item(id)
	if item.is_empty():
		return null
	var pickup: Item = item.scene.instantiate()
	var preview := Node2D.new()
	preview.scale = pickup.scale
	# Display the same world art as a normal shop, without its pickup or collision logic.
	for child in pickup.get_children():
		if child.name in [&"Sprite2D", &"AnimatedSprite2D", &"Shadow", &"Backlight"]:
			pickup.remove_child(child)
			preview.add_child(child)
	if not preview.has_node("Sprite2D") and not preview.has_node("AnimatedSprite2D"):
		var sprite := Sprite2D.new()
		sprite.name = "Sprite2D"
		sprite.texture = pickup.item_icon
		preview.add_child(sprite)
	pickup.free()
	return preview


func spawn_secret_item(id: String, position: Vector2) -> void:
	var item := _secret_item(id)
	if item.is_empty():
		return
	var pickup: Node2D = item.scene.instantiate()
	pickup.position = position
	pickup.loot_tier = item.tier
	pickup.where = "secret_floor"
	pickup.cost = 0
	var dungeon := get_tree().current_scene
	if dungeon.has_method("mark_secret_reward"):
		dungeon.mark_secret_reward(pickup)
	dungeon.add_child.call_deferred(pickup)


func spawn(pool_type: String, tiers: Array, pos: Vector2, cost: int = -1, stock_room: Node = null) -> Node:
	var item := random_pick(pool_type, tiers)
	if item.is_empty():
		print("No unlocked items for pool:", pool_type, "tiers:", tiers)
		return null
	var inst = item.scene.instantiate()
	inst.position = pos
	inst.where = pool_type
	if is_instance_valid(stock_room):
		if pool_type == "shop":
			inst.shop_room = stock_room
		else:
			inst.set_meta(GameState.ARMORY_PRICE_SOURCE, stock_room)
	inst.loot_tier = item.tier
	if cost != -1:
		inst.cost = cost
	var scene := get_tree().current_scene
	if scene.has_method("mark_secret_reward"):
		scene.mark_secret_reward(inst)
	scene.add_child(inst)
	return inst

func certain_spawn(id: String, pos: Vector2) -> void:
	for pool in POOLS.values():
		for item in pool:
			if item.id == id:
				var inst = item.scene.instantiate()
				inst.position = pos
				inst.cost = 0
				get_tree().current_scene.add_child(inst)
				return
