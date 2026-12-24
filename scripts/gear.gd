extends RefCounted
## Everything a unit can wear or carry. To add something, add a row to ITEMS; the texts write themselves.
##
## Four slots: main (the weapon), off (the other hand), armor and trinket. A weapon that needs both hands leaves no off hand.
## Effects are the ones in perks.gd, plus phys, magic (resistance to physical and magical damage), tenacity
## (shortens everything that holds, slows or weakens) and hone (ignores that share of a foe's resistance).

const SLOTS := {"main": "Main hand", "off": "Off hand", "armor": "Armor", "trinket": "Trinket"}
const EMPTY := {"off": "Free hand", "trinket": "No trinket"}
const PHYSICAL := ["slash", "pierce", "crush"]
const TYPES := {"slash": "slashing", "pierce": "piercing", "crush": "crushing", "force": "force", "cold": "cold", "fire": "fire", "storm": "storm", "death": "death"}

# Plain, fine, masterwork: gold when the unit is recruited, and how much more each of its lessons costs.
const GRADES := ["Plain", "Fine", "Masterwork"]
const PRICE := [0, 50, 125]
const LESSONS := [0.0, 0.05, 0.1]

# Which classes can use each kind of thing.
const USERS := {
	"knife": ["barbarian", "bard", "druid", "fighter", "monk", "ranger", "rogue", "sorcerer", "warlock", "wizard"],
	"sword": ["barbarian", "bard", "druid", "fighter", "monk", "paladin", "ranger", "rogue"],
	"axe": ["barbarian", "fighter", "paladin", "ranger"],
	"mace": ["barbarian", "cleric", "druid", "fighter", "paladin"],
	"great": ["barbarian", "fighter", "paladin"],
	"spear": ["barbarian", "druid", "fighter", "monk", "paladin", "ranger"],
	"staff": ["bard", "cleric", "druid", "monk", "sorcerer", "warlock", "wizard"],
	"wand": ["bard", "cleric", "druid", "sorcerer", "warlock", "wizard"],
	"bow": ["bard", "fighter", "ranger", "rogue", "warlock"],
	"crossbow": ["cleric", "fighter", "ranger", "rogue", "warlock"],
	"thrown": ["barbarian", "fighter", "monk", "ranger", "rogue"],
	"fist": ["monk"],
	"shield": ["barbarian", "cleric", "druid", "fighter", "paladin"],
	"buckler": ["barbarian", "bard", "cleric", "druid", "fighter", "paladin", "ranger", "rogue", "warlock"],
	"second": ["barbarian", "bard", "fighter", "monk", "ranger", "rogue"],
	"focus": ["bard", "cleric", "druid", "sorcerer", "warlock", "wizard"],
	"quiver": ["bard", "cleric", "fighter", "ranger", "rogue", "warlock"],
	"robe": [], "charm": [],   # everyone
	"leather": ["barbarian", "bard", "cleric", "druid", "fighter", "paladin", "ranger", "rogue", "warlock"],
	"mail": ["barbarian", "cleric", "fighter", "paladin", "ranger"],
	"plate": ["cleric", "fighter", "paladin"],
}

# Weapons:  [name, slot, kind, picture, grade, effects, damage type, damage, reach, needs both hands]
# The rest: [name, slot, kind, picture, grade, effects]
const ITEMS := {
	"dagger": ["Dagger", "main", "knife", "knife", 0, {"quick": 0.1}, "pierce", 3, 1.3, false],
	"serrated_knife": ["Serrated Knife", "main", "knife", "knife", 1, {"quick": 0.05, "burn": 0.12}, "slash", 3, 1.3, false],
	"thirsty_knife": ["Thirsty Knife", "main", "knife", "knife", 1, {"quick": 0.05, "drain": 0.1}, "slash", 3, 1.3, false],
	"stiletto": ["Whisper Stiletto", "main", "knife", "knife", 2, {"quick": 0.1, "opener": 0.4}, "pierce", 4, 1.3, false],

	"longsword": ["Longsword", "main", "sword", "sword", 0, {}, "slash", 5, 1.3, false],
	"rapier": ["Rapier", "main", "sword", "sword", 0, {"phys": 0.05}, "pierce", 5, 1.3, false],
	"scimitar": ["Scimitar", "main", "sword", "sword", 0, {"quick": 0.12}, "slash", 4, 1.3, false],
	"saber": ["Dueling Saber", "main", "sword", "sword", 1, {"quick": 0.15}, "slash", 5, 1.3, false],
	"knight_sword": ["Knight's Sword", "main", "sword", "sword", 1, {"power": 0.08}, "slash", 6, 1.3, false],
	"flamebrand": ["Flamebrand", "main", "sword", "sword", 2, {"burn": 0.22}, "slash", 6, 1.3, false],
	"frostbrand": ["Frostbrand", "main", "sword", "sword", 2, {"chill": 2.0, "power": 0.1}, "slash", 6, 1.3, false],

	"hand_axe": ["Hand Axe", "main", "axe", "axe", 0, {"finish": 0.15}, "slash", 5, 1.3, false],
	"war_axe": ["War Axe", "main", "axe", "axe", 1, {"finish": 0.3}, "slash", 6, 1.3, false],
	"wolf_axe": ["Wolf Axe", "main", "axe", "axe", 2, {"pack": 0.25, "quick": 0.05}, "slash", 6, 1.3, false],

	"club": ["Club", "main", "mace", "mace", 0, {"hp": 0.04}, "crush", 4, 1.3, false],
	"mace": ["Mace", "main", "mace", "mace", 0, {}, "crush", 5, 1.3, false],
	"flanged_mace": ["Flanged Mace", "main", "mace", "mace", 1, {"hone": 0.4}, "crush", 5, 1.3, false],
	"war_hammer": ["War Hammer", "main", "mace", "hammer", 1, {"power": 0.08}, "crush", 6, 1.3, false],
	"morning_mace": ["Morning Mace", "main", "mace", "mace", 2, {"mend": 1, "power": 0.05}, "crush", 6, 1.3, false],

	"greatsword": ["Greatsword", "main", "great", "greatsword", 0, {}, "slash", 8, 1.3, true],
	"greataxe": ["Greataxe", "main", "great", "greataxe", 0, {"splash": 0.15}, "slash", 7, 1.3, true],
	"maul": ["Maul", "main", "great", "hammer", 0, {}, "crush", 8, 1.3, true],
	"headsman": ["Headsman's Axe", "main", "great", "greataxe", 1, {"finish": 0.35}, "slash", 8, 1.3, true],
	"wall_breaker": ["Wall Breaker", "main", "great", "hammer", 1, {"hone": 0.4}, "crush", 9, 1.3, true],
	"storm_cleaver": ["Storm Cleaver", "main", "great", "greataxe", 2, {"splash": 0.35, "power": 0.05}, "slash", 8, 1.3, true],
	"giant_maul": ["Giant's Maul", "main", "great", "hammer", 2, {"giants": 0.2, "weaken": 3.0}, "crush", 9, 1.3, true],

	"spear": ["Spear", "main", "spear", "spear", 0, {"phys": 0.04}, "pierce", 7, 1.9, true],
	"halberd": ["Halberd", "main", "spear", "halberd", 1, {"splash": 0.25}, "slash", 8, 1.9, true],
	"wyrm_lance": ["Wyrm Lance", "main", "spear", "spear", 2, {"giants": 0.25}, "pierce", 9, 1.9, true],

	"oak_staff": ["Oak Staff", "main", "staff", "staff", 0, {"range": 1.0, "power": 0.06}, "crush", 6, 1.3, true],
	"iron_staff": ["Ironbound Staff", "main", "staff", "staff", 1, {"phys": 0.08, "quick": 0.1}, "crush", 8, 1.3, true],
	"crystal_staff": ["Crystal Staff", "main", "staff", "gemstaff", 1, {"range": 1.0, "power": 0.15}, "crush", 6, 1.3, true],
	"mender_staff": ["Mender's Staff", "main", "staff", "gemstaff", 1, {"range": 1.0, "mend": 1}, "crush", 6, 1.3, true],
	"ember_staff": ["Staff of Embers", "main", "staff", "gemstaff", 2, {"range": 1.0, "power": 0.1, "burn": 0.2}, "crush", 6, 1.3, true],
	"warding_staff": ["Warding Staff", "main", "staff", "gemstaff", 2, {"range": 1.0, "ward": 0.08, "magic": 0.1}, "crush", 6, 1.3, true],

	"ash_wand": ["Ash Wand", "main", "wand", "wand", 0, {"quick": 0.08}, "force", 3, 5.5, false],
	"quick_wand": ["Nimble Wand", "main", "wand", "wand", 1, {"quick": 0.17}, "force", 3, 5.5, false],
	"frost_wand": ["Icicle Wand", "main", "wand", "wand", 1, {"chill": 1.5, "power": 0.05}, "cold", 3, 5.5, false],
	"bone_wand": ["Bone Wand", "main", "wand", "wand", 2, {"power": 0.12, "drain": 0.1}, "death", 4, 5.5, false],
	"storm_rod": ["Storm Rod", "main", "wand", "wand", 2, {"splash": 0.25, "power": 0.05}, "storm", 4, 5.5, false],

	"shortbow": ["Shortbow", "main", "bow", "bow", 0, {}, "pierce", 4, 6.0, false],
	"longbow": ["Longbow", "main", "bow", "bow", 0, {}, "pierce", 5, 7.5, true],
	"recurve_bow": ["Recurve Bow", "main", "bow", "bow", 1, {"quick": 0.12, "range": 0.5}, "pierce", 4, 6.0, false],
	"hunter_bow": ["Hunter's Longbow", "main", "bow", "bow", 1, {"range": 0.5, "power": 0.1}, "pierce", 6, 7.5, true],
	"briar_bow": ["Briarwood Bow", "main", "bow", "bow", 2, {"root": 2.0, "power": 0.15}, "pierce", 6, 7.5, true],

	"hand_crossbow": ["Hand Crossbow", "main", "crossbow", "crossbow", 0, {}, "pierce", 4, 6.0, false],
	"heavy_crossbow": ["Heavy Crossbow", "main", "crossbow", "crossbow", 1, {"quick": -0.1, "hone": 0.4}, "pierce", 9, 7.0, true],
	"repeater": ["Repeating Crossbow", "main", "crossbow", "crossbow", 2, {"quick": 0.35}, "pierce", 5, 6.0, true],

	"throwing_knives": ["Throwing Knives", "main", "thrown", "knives", 0, {"quick": 0.1}, "pierce", 3, 4.5, false],
	"javelins": ["Javelins", "main", "thrown", "javelin", 0, {}, "pierce", 5, 5.0, false],
	"throwing_axes": ["Throwing Axes", "main", "thrown", "axe", 1, {"finish": 0.2}, "slash", 6, 4.5, false],

	"hand_wraps": ["Hand Wraps", "main", "fist", "fist", 0, {"quick": 0.06}, "crush", 5, 1.3, false],
	"iron_knuckles": ["Iron Knuckles", "main", "fist", "fist", 1, {"power": 0.12}, "crush", 6, 1.3, false],
	"tiger_claws": ["Tiger Claws", "main", "fist", "claws", 2, {"burn": 0.25, "quick": 0.05}, "slash", 6, 1.3, false],
	"stone_fists": ["Stone Fists", "main", "fist", "fist", 2, {"weaken": 3.0, "phys": 0.08}, "crush", 7, 1.3, false],

	"buckler": ["Buckler", "off", "buckler", "buckler", 0, {"phys": 0.05}],
	"wooden_shield": ["Wooden Shield", "off", "shield", "shield", 0, {"phys": 0.08}],
	"iron_shield": ["Iron Shield", "off", "shield", "shield", 1, {"phys": 0.13}],
	"spiked_shield": ["Spiked Shield", "off", "shield", "shield", 1, {"phys": 0.08, "thorns": 0.2}],
	"tower_shield": ["Tower Shield", "off", "shield", "tower", 2, {"phys": 0.2, "tenacity": 0.1, "speed": -0.08}],
	"mirror_shield": ["Mirror Shield", "off", "shield", "shield", 2, {"phys": 0.08, "magic": 0.18}],
	"parrying_dagger": ["Parrying Dagger", "off", "second", "knife", 0, {"phys": 0.04, "quick": 0.05}],
	"second_blade": ["Second Blade", "off", "second", "sword", 0, {"quick": 0.1}],
	"hooked_axe": ["Hooked Axe", "off", "second", "axe", 1, {"power": 0.08, "quick": 0.08}],
	"viper_fang": ["Viper Fang", "off", "second", "knife", 2, {"quick": 0.12, "burn": 0.15}],
	"spell_book": ["Spell Book", "off", "focus", "book", 0, {"power": 0.06}],
	"crystal_orb": ["Crystal Orb", "off", "focus", "orb", 1, {"power": 0.12}],
	"warding_tome": ["Warding Tome", "off", "focus", "book", 1, {"magic": 0.12, "tenacity": 0.15}],
	"far_glass": ["Farseeing Glass", "off", "focus", "orb", 1, {"range": 1.0, "power": 0.04}],
	"skull": ["Whispering Skull", "off", "focus", "skull", 2, {"power": 0.1, "drain": 0.12}],
	"hasty_grimoire": ["Hasty Grimoire", "off", "focus", "book", 2, {"quick": 0.2}],
	"quiver": ["Quiver", "off", "quiver", "quiver", 0, {"quick": 0.07}],
	"barbed_arrows": ["Barbed Arrows", "off", "quiver", "quiver", 1, {"burn": 0.18}],
	"steel_arrows": ["Steel Tips", "off", "quiver", "quiver", 1, {"hone": 0.5, "power": 0.04}],
	"frost_arrows": ["Frost Arrows", "off", "quiver", "quiver", 2, {"chill": 2.0, "power": 0.12}],

	"travel_clothes": ["Travel Clothes", "armor", "robe", "tunic", 0, {"speed": 0.06}],
	"padded_robe": ["Padded Robe", "armor", "robe", "robe", 0, {"phys": 0.05, "magic": 0.05}],
	"silk_wraps": ["Silk Wraps", "armor", "robe", "tunic", 1, {"speed": 0.1, "quick": 0.05, "phys": 0.04}],
	"rune_robe": ["Rune Robe", "armor", "robe", "robe", 1, {"magic": 0.18, "tenacity": 0.1}],
	"healer_vestments": ["Healer's Vestments", "armor", "robe", "robe", 1, {"magic": 0.1, "regen": 0.015}],
	"ember_robe": ["Emberweave Robe", "armor", "robe", "robe", 2, {"magic": 0.12, "power": 0.12}],
	"star_mantle": ["Star Mantle", "armor", "robe", "robe", 2, {"magic": 0.25, "phys": 0.08, "hp": 0.05}],
	"hide_jerkin": ["Hide Jerkin", "armor", "leather", "leather", 0, {"phys": 0.1}],
	"studded_leather": ["Studded Leather", "armor", "leather", "leather", 1, {"phys": 0.16, "tenacity": 0.05}],
	"scout_leathers": ["Scout's Leathers", "armor", "leather", "leather", 1, {"phys": 0.1, "speed": 0.1}],
	"spellskin": ["Spellskin Coat", "armor", "leather", "leather", 2, {"phys": 0.12, "magic": 0.2}],
	"night_leathers": ["Night Leathers", "armor", "leather", "leather", 2, {"phys": 0.12, "speed": 0.06, "opener": 0.25}],
	"chain_shirt": ["Chain Shirt", "armor", "mail", "mail", 0, {"phys": 0.2, "speed": -0.04}],
	"scale_coat": ["Scale Coat", "armor", "mail", "mail", 1, {"phys": 0.28, "speed": -0.05}],
	"bear_harness": ["Bear Harness", "armor", "mail", "mail", 1, {"phys": 0.18, "tenacity": 0.2, "hp": 0.05}],
	"thorn_mail": ["Thorned Mail", "armor", "mail", "mail", 2, {"phys": 0.25, "thorns": 0.25, "speed": -0.04}],
	"silver_mail": ["Silverlight Mail", "armor", "mail", "mail", 2, {"phys": 0.24, "magic": 0.12}],
	"breastplate": ["Iron Breastplate", "armor", "plate", "plate", 0, {"phys": 0.28, "speed": -0.1}],
	"full_plate": ["Full Plate", "armor", "plate", "plate", 1, {"phys": 0.38, "speed": -0.12}],
	"rune_plate": ["Rune Plate", "armor", "plate", "plate", 2, {"phys": 0.34, "magic": 0.15, "speed": -0.1}],
	"mountain_plate": ["Mountain Plate", "armor", "plate", "plate", 2, {"phys": 0.45, "tenacity": 0.2, "speed": -0.2}],

	"lucky_coin": ["Lucky Coin", "trinket", "charm", "coin", 0, {"gold": 2}],
	"iron_ring": ["Iron Ring", "trinket", "charm", "ring", 0, {"phys": 0.03}],
	"glass_bead": ["Glass Bead", "trinket", "charm", "gem", 0, {"magic": 0.04}],
	"stubborn_stone": ["Stubborn Stone", "trinket", "charm", "stone", 1, {"tenacity": 0.25}],
	"troll_tooth": ["Troll Tooth", "trinket", "charm", "tooth", 1, {"regen": 0.015}],
	"feather_charm": ["Feather Charm", "trinket", "charm", "feather", 1, {"speed": 0.12}],
	"student_medal": ["Student's Medal", "trinket", "charm", "coin", 1, {"study": 0.3}],
	"heart_stone": ["Heart Stone", "trinket", "charm", "heart", 1, {"hp": 0.12}],
	"warding_amulet": ["Warding Amulet", "trinket", "charm", "gem", 1, {"magic": 0.12}],
	"thorn_brooch": ["Thorn Brooch", "trinket", "charm", "ring", 1, {"thorns": 0.15}],
	"hunter_eye": ["Hunter's Eye", "trinket", "charm", "eye", 1, {"hone": 0.4}],
	"phoenix_feather": ["Phoenix Feather", "trinket", "charm", "feather", 2, {"undying": 0.25}],
	"war_drum": ["War Drum", "trinket", "charm", "drum", 2, {"might": 0.08}],
	"guardian_emblem": ["Guardian Emblem", "trinket", "charm", "buckler", 2, {"ward": 0.08}],
	"blood_ring": ["Blood Ring", "trinket", "charm", "ring", 2, {"drain": 0.12}],
	"ember_pendant": ["Ember Pendant", "trinket", "charm", "gem", 2, {"burn": 0.15}],
	"fury_stone": ["Fury Stone", "trinket", "charm", "stone", 2, {"rage": 0.4}],
	"giant_knuckle": ["Giant's Knuckle", "trinket", "charm", "tooth", 2, {"giants": 0.25}],
}

# What a new unit of each class starts with, all of it plain.
const START := {
	"barbarian": ["greataxe", "", "hide_jerkin"], "bard": ["rapier", "spell_book", "hide_jerkin"], "cleric": ["mace", "wooden_shield", "chain_shirt"],
	"druid": ["club", "wooden_shield", "hide_jerkin"], "fighter": ["longsword", "wooden_shield", "breastplate"], "monk": ["hand_wraps", "", "travel_clothes"],
	"paladin": ["longsword", "wooden_shield", "breastplate"], "ranger": ["longbow", "", "hide_jerkin"], "rogue": ["shortbow", "quiver", "hide_jerkin"],
	"sorcerer": ["ash_wand", "spell_book", "padded_robe"], "warlock": ["ash_wand", "spell_book", "hide_jerkin"], "wizard": ["oak_staff", "", "padded_robe"],
}
# The gear of units from before version 5: what it is called now, for both hands.
const BEFORE := {
	"blade": ["longsword", "wooden_shield"], "great": ["greatsword", ""], "bow": ["longbow", ""], "staff": ["oak_staff", ""], "knife": ["dagger", "spell_book"],
	"barbarian_kit0": ["greataxe", ""], "barbarian_kit1": ["hand_axe", "second_blade"], "bard_kit0": ["rapier", "spell_book"], "bard_kit1": ["shortbow", "quiver"],
	"cleric_kit0": ["mace", "wooden_shield"], "cleric_kit1": ["hand_crossbow", "quiver"], "druid_kit0": ["club", "wooden_shield"], "druid_kit1": ["scimitar", "spell_book"],
	"monk_kit0": ["oak_staff", ""], "monk_kit1": ["scimitar", "second_blade"], "paladin_kit0": ["longsword", "wooden_shield"], "paladin_kit1": ["maul", ""],
	"ranger_kit0": ["longbow", ""], "ranger_kit1": ["scimitar", "second_blade"], "rogue_kit0": ["rapier", "parrying_dagger"], "rogue_kit1": ["shortbow", "quiver"],
	"sorcerer_kit0": ["oak_staff", ""], "sorcerer_kit1": ["dagger", "spell_book"], "warlock_kit0": ["shortbow", "quiver"], "warlock_kit1": ["dagger", "spell_book"],
}

# How an effect reads: percent and plain ones.
const SHARES := {"power": "damage", "quick": "attack speed", "speed": "movement", "hp": "health", "phys": "physical resistance", "magic": "magical resistance",
	"tenacity": "tenacity", "opener": "damage to unhurt foes", "finish": "damage to foes below half health", "rage": "damage while below half health",
	"giants": "damage to big foes", "pack": "damage beside an ally", "study": "training speed", "thrift": "cheaper training"}
const SAYS := {"hone": "ignores {n}% of resistance", "burn": "burns for {n}% more", "drain": "heals by {n}% of damage dealt", "splash": "{n}% to foes beside the target",
	"thorns": "hands back {n}% of close blows", "regen": "regrows {n}% health every 2 s", "undying": "survives a killing blow once a minute", "might": "allies nearby deal {n}% more",
	"ward": "allies nearby take {n}% less", "mend": "heals hurt allies", "chill": "slows foes for {n} s", "root": "roots a foe for {n} s", "weaken": "halves a foe's damage for {n} s",
	"range": "+{n} reach", "gold": "+{n} gold for each foe brought down"}


static func starter(kind: String) -> Dictionary:
	var s: Array = START[kind]
	return {"main": s[0], "off": s[1], "armor": s[2], "trinket": ""}


static func from_before(id: String, kind: String) -> Dictionary:
	var out := starter(kind)
	if BEFORE.has(id):
		out.main = BEFORE[id][0]
		out.off = BEFORE[id][1]
	return tidy(out, kind)


static func two_handed(id: String) -> bool:
	return ITEMS.has(id) and ITEMS[id].size() > 9 and ITEMS[id][9]


static func can_use(id: String, kind: String) -> bool:
	return ITEMS.has(id) and (USERS[ITEMS[id][2]].is_empty() or kind in USERS[ITEMS[id][2]])


## Whether this fits in the off hand beside that weapon.
static func beside(id: String, main: String) -> bool:
	if id == "":
		return true
	if two_handed(main):
		return false
	match ITEMS[id][2]:
		"quiver": return ITEMS[main][2] in ["bow", "crossbow"]
		"second": return ITEMS[main][8] < 2.0
	return true


## Ids for one slot, with "" first where it may stay empty.
static func options(slot: String, kind: String, main: String) -> Array:
	var out: Array = [""] if EMPTY.has(slot) else []
	return out + ITEMS.keys().filter(func(id): return ITEMS[id][1] == slot and can_use(id, kind) and (slot != "off" or beside(id, main)))


## The same gear with anything this class cannot use replaced, and nothing in a hand that is not free.
static func tidy(gear: Dictionary, kind: String) -> Dictionary:
	var out := starter(kind)
	for slot in SLOTS:
		var id = gear.get(slot)
		if id is String and (can_use(id, kind) and ITEMS[id][1] == slot or id == "" and EMPTY.has(slot)):
			out[slot] = id
	if not beside(out.off, out.main):
		out.off = ""
	return out


## All effects of a set of gear added up.
static func bonus(gear: Dictionary) -> Dictionary:
	var out := {}
	for slot in SLOTS:
		if ITEMS.has(gear.get(slot, "")):
			var more: Dictionary = ITEMS[gear[slot]][5]
			for key in more:
				out[key] = out.get(key, 0.0) + more[key]
	return out


## Gold to pay when the unit is recruited, on top of what anyone costs.
static func price(gear: Dictionary) -> int:
	var sum := 0
	for slot in SLOTS:
		if ITEMS.has(gear.get(slot, "")):
			sum += PRICE[ITEMS[gear[slot]][4]]
	return sum


## The share that every lesson costs more.
static func lessons(gear: Dictionary) -> float:
	var sum := 0.0
	for slot in SLOTS:
		if ITEMS.has(gear.get(slot, "")):
			sum += LESSONS[ITEMS[gear[slot]][4]]
	return sum


static func title(id: String, slot := "main") -> String:
	return ITEMS[id][0] if ITEMS.has(id) else EMPTY.get(slot, "")


## What it does, in words. Spellcasters never swing their weapon, so for them its own damage is left out.
static func about(id: String, armed := true) -> String:
	if not ITEMS.has(id):
		return ""
	var row: Array = ITEMS[id]
	var parts: Array = []
	if row.size() > 9:
		if armed:
			parts.append("%d %s" % [row[7], TYPES[row[6]]])
		if row[9]:
			parts.append("both hands")
		if armed and row[8] > 1.3:
			parts.append("reach " + ("%.1f" % row[8]).trim_suffix(".0"))
	for key in row[5]:
		var v: float = row[5][key]
		if SHARES.has(key):
			parts.append("%+d%% %s" % [roundi(v * 100), SHARES[key]])
		else:
			parts.append(SAYS[key].format({"n": ("%.1f" % (v * 100 if v < 1.0 and key != "range" else v)).trim_suffix(".0")}))
	var text := ", ".join(parts) if not parts.is_empty() else "no bonus"
	return text.left(1).to_upper() + text.substr(1)


static func physical(type: String) -> bool:
	return type in PHYSICAL
