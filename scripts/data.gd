extends RefCounted
## All balance numbers live here.

const Skills = preload("res://scripts/skills.gd")

const PLAYER := 0
const ENEMY := 1
const MAX_LEVEL := 20
const ROUND := 2.0  # seconds per D&D "round" of attacks

const START_GOLD := 4000
const TIER_CAP := [0, 3, 6, 10, 15, 20]        # highest level each building tier can teach
const UPGRADE_COST := [0, 800, 1600, 3000, 5000]   # cost to leave tier 1, tier 2...
const UPGRADE_TIME := 15.0
const TRAIN_SLOTS := 5
const WAGON_LOAD := 400
const BUILD_RADIUS := 4                # new buildings must be this close to your base

# Positive housing is room for workers, negative is the workers a building needs.
const BUILDINGS := {
	"hall": {"name": "Town Hall", "size": 3, "hp": 600, "cost": 0, "time": 1.0, "housing": 10, "needs": [], "height": 100.0},
	"house": {"name": "Cottages", "size": 2, "hp": 200, "cost": 300, "time": 6.0, "housing": 20, "needs": ["hall"], "height": 50.0},
	"refinery": {"name": "Gold Refinery", "size": 3, "hp": 300, "cost": 1000, "time": 10.0, "housing": -6, "needs": ["house"], "height": 95.0},
	"barracks": {"name": "Barracks", "size": 2, "hp": 300, "cost": 500, "time": 8.0, "housing": -4, "needs": ["house"], "height": 62.0, "teaches": ["barbarian", "fighter", "monk", "paladin"]},
	"range": {"name": "Archery Range", "size": 2, "hp": 250, "cost": 600, "time": 9.0, "housing": -5, "needs": ["barracks"], "height": 52.0, "teaches": ["ranger", "rogue"]},
	"shrine": {"name": "Arcane Circle", "size": 2, "hp": 250, "cost": 800, "time": 12.0, "housing": -8, "needs": ["barracks"], "height": 62.0, "teaches": ["bard", "cleric", "druid", "sorcerer", "warlock", "wizard"]},
	"tower": {"name": "Ballista Tower", "size": 1, "hp": 200, "cost": 500, "time": 8.0, "housing": -3, "needs": ["barracks"], "height": 84.0, "weapon": {"hit": 6, "dice": [2, 8], "mod": 3, "range": 7.5}},
	"stronghold": {"name": "Warchief's Hall", "size": 3, "hp": 1500, "housing": 0, "height": 104.0},
	"hut": {"name": "War Hut", "size": 2, "hp": 350, "housing": 0, "height": 66.0},
}
const BUILD_MENU := ["house", "refinery", "barracks", "range", "shrine", "tower"]

# hp: at level 1, then per level. ac: at levels 1, 4 and 8. style: how the attack looks.
# attacks: at levels 1 and 5. grows: the damage dice double at level 5, as cantrips do.
const CLASSES := {
	"barbarian": {"name": "Barbarian", "hp": [14, 9], "ac": [14, 14, 15], "dice": [1, 12], "bonus": 0, "attacks": [1, 2], "range": 1.3, "speed": 2.6, "style": "melee",
		"weapon": "Greataxe", "about": "Rage: takes half damage and hits harder."},
	"bard": {"name": "Bard", "hp": [10, 7], "ac": [14, 14, 15], "dice": [1, 6], "grows": true, "attacks": [1, 1], "range": 6.0, "speed": 2.3, "style": "shot",
		"weapon": "Vicious Mockery", "about": "Mocked foes miss more. Inspires nearby allies to hit more."},
	"cleric": {"name": "Cleric", "hp": [10, 7], "ac": [17, 17, 18], "dice": [1, 8], "grows": true, "attacks": [1, 1], "range": 5.5, "speed": 2.2, "style": "shot",
		"weapon": "Sacred Flame", "about": "Healing Word: mends the worst hurt ally nearby."},
	"druid": {"name": "Druid", "hp": [10, 7], "ac": [14, 14, 15], "dice": [1, 8], "grows": true, "attacks": [1, 1], "range": 5.5, "speed": 2.2, "style": "shot",
		"weapon": "Produce Flame", "about": "Entangle roots groups. Level 5: Call Lightning."},
	"fighter": {"name": "Fighter", "hp": [12, 8], "ac": [18, 18, 18], "dice": [1, 8], "bonus": 2, "attacks": [1, 2], "range": 1.3, "speed": 2.2, "style": "melee",
		"weapon": "Longsword", "about": "Second Wind: heals when badly hurt."},
	"monk": {"name": "Monk", "hp": [10, 7], "ac": [15, 16, 17], "dice": [1, 6], "bonus": 0, "attacks": [2, 3], "range": 1.3, "speed": 3.0, "style": "melee",
		"weapon": "Martial arts", "about": "Many blows. Level 5: Stunning Strike."},
	"paladin": {"name": "Paladin", "hp": [12, 8], "ac": [18, 18, 19], "dice": [1, 8], "bonus": 0, "attacks": [1, 2], "range": 1.3, "speed": 2.1, "style": "melee",
		"weapon": "Holy blade", "about": "Divine Smite from level 2. Lay on Hands heals the dying."},
	"ranger": {"name": "Ranger", "hp": [12, 8], "ac": [15, 15, 16], "dice": [1, 8], "bonus": 0, "attacks": [1, 2], "range": 7.5, "speed": 2.4, "style": "arrow",
		"weapon": "Longbow", "about": "Longest reach. Hunter's Mark adds 1d6 from level 2."},
	"rogue": {"name": "Rogue", "hp": [10, 7], "ac": [14, 15, 16], "dice": [1, 6], "bonus": 0, "attacks": [1, 1], "range": 6.0, "speed": 2.7, "style": "arrow",
		"weapon": "Hand crossbow", "about": "Sneak Attack: far more damage to a foe already fighting an ally."},
	"sorcerer": {"name": "Sorcerer", "hp": [8, 6], "ac": [13, 13, 14], "dice": [1, 10], "grows": true, "attacks": [1, 1], "range": 6.0, "speed": 2.2, "style": "shot",
		"weapon": "Fire Bolt", "about": "Level 3: Scorching Ray, a burst of fire rays."},
	"warlock": {"name": "Warlock", "hp": [10, 7], "ac": [13, 13, 13], "dice": [1, 10], "bonus": 0, "attacks": [1, 2], "range": 6.0, "speed": 2.2, "style": "eldritch",
		"weapon": "Eldritch Blast", "about": "Steady, heavy damage every round."},
	"wizard": {"name": "Wizard", "hp": [8, 6], "ac": [13, 13, 14], "dice": [1, 8], "grows": true, "attacks": [1, 1], "range": 6.5, "speed": 2.1, "style": "shot",
		"weapon": "Ray of Frost", "about": "Magic Missile never misses. Level 5: Fireball."},
}

const RECRUITS := {
	"commoner": {"name": "Commoner", "cost": 50, "time": 2.5, "needs": "hall"},
	"wagon": {"name": "Gold Wagon", "cost": 700, "time": 10.0, "needs": "refinery"},
}

# powers: rows of BEASTS in skills.gd, at most two. save: added to its saving throws. boss: shrugs off most conditions.
# wave: the first raid it can join. cost: how much of a raid it uses up. most: how many of them in one raid.
const MONSTERS := {
	"goblin": {"hp": 7, "ac": 15, "hit": 4, "dice": [1, 6], "mod": 2, "range": 1.3, "speed": 2.4, "xp": 50, "wave": 1, "cost": 1.0},
	"orc": {"hp": 15, "ac": 13, "hit": 5, "dice": [1, 12], "mod": 3, "range": 1.3, "speed": 2.2, "xp": 100, "wave": 2, "cost": 2.0},
	"ogre": {"hp": 59, "ac": 11, "hit": 6, "dice": [2, 8], "mod": 4, "range": 1.5, "speed": 1.8, "xp": 450, "wave": 4, "cost": 5.0},
	"skeleton": {"hp": 13, "ac": 13, "hit": 4, "dice": [1, 6], "mod": 2, "range": 6.5, "speed": 2.2, "xp": 50, "wave": 3, "cost": 2.0, "style": "arrow"},
	"shaman": {"hp": 45, "ac": 13, "hit": 6, "dice": [2, 8], "mod": 0, "range": 5.5, "speed": 2.1, "xp": 300, "wave": 5, "cost": 6.0, "most": 3, "style": "shot", "col": "storm",
		"powers": ["chain_lightning"], "spell_hit": 6, "save": 2},
	"troll": {"hp": 84, "ac": 15, "hit": 7, "dice": [2, 6], "mod": 4, "attacks": 3, "range": 1.5, "speed": 2.3, "xp": 600, "wave": 6, "cost": 11.0, "save": 3, "regrows": 10},
	"giant": {"hp": 138, "ac": 15, "hit": 9, "dice": [3, 12], "mod": 6, "attacks": 2, "range": 1.8, "speed": 2.0, "xp": 1500, "wave": 9, "cost": 24.0, "save": 5,
		"powers": ["stomp"], "spell_hit": 8},
	"lich": {"hp": 135, "ac": 17, "hit": 12, "dice": [4, 8], "mod": 5, "range": 6.5, "speed": 2.0, "xp": 2000, "wave": 11, "cost": 40.0, "most": 2, "style": "shot", "col": "death",
		"powers": ["death_wave", "raise_dead"], "spell_hit": 12, "save": 9, "boss": true},
	"dragon": {"hp": 256, "ac": 19, "hit": 14, "dice": [2, 10], "mod": 8, "attacks": 3, "range": 2.0, "speed": 3.2, "xp": 5000, "wave": 13, "cost": 70.0, "most": 3, "col": "fire",
		"powers": ["fire_breath"], "spell_hit": 13, "save": 9, "boss": true, "flies": true},
}


## How big a raid is. The early ones stay small; the late ones are meant for level 15 and up.
static func raid_strength(wave: int) -> float:
	return 2.0 + 2.0 * wave + 0.7 * wave * wave


static func train_cost(to_level: int) -> int:
	return 30 * to_level


static func train_time(to_level: int) -> float:
	return 3.0 + to_level


static func xp_needed(level: int) -> int:
	return 100 * level


static func proficiency(level: int) -> int:
	return 2 + floori((maxi(level, 1) - 1) / 4.0)


static func ability(level: int) -> int:
	return 3 + (1 if level >= 4 else 0) + (1 if level >= 8 else 0)


## Cantrips roll more dice at levels 5, 11 and 17.
static func growth(level: int) -> int:
	return 1 + (1 if level >= 5 else 0) + (1 if level >= 11 else 0) + (1 if level >= 17 else 0)


static func attacks(kind: String, level: int) -> int:
	if kind == "warlock":
		return growth(level)
	var n: int = CLASSES[kind].attacks[1 if level >= 5 else 0]
	if kind == "fighter":
		n += (1 if level >= 11 else 0) + (1 if level >= 20 else 0)
	return n


## The building that teaches a class.
static func school_of(kind: String) -> String:
	for b in BUILDINGS:
		if kind in BUILDINGS[b].get("teaches", []):
			return b
	return ""


## Combat stats for any unit kind at a given class level.
static func stats(kind: String, level: int) -> Dictionary:
	if CLASSES.has(kind):
		var c: Dictionary = CLASSES[kind]
		var step := 2 if level >= 8 else (1 if level >= 4 else 0)
		var mod: int = 0 if c.has("grows") else ability(level) + c.bonus
		if kind == "warlock" and level < 2:
			mod = 0  # Agonizing Blast adds Charisma to every beam from level 2
		return {"hp": c.hp[0] + c.hp[1] * (level - 1), "ac": c.ac[step], "hit": proficiency(level) + ability(level),
			"dice": [c.dice[0] * growth(level), c.dice[1]] if c.has("grows") else c.dice, "mod": mod,
			"attacks": attacks(kind, level), "range": c.range, "speed": c.speed, "xp": 50 * level, "technique": Skills.technique(kind, level)}
	match kind:
		"commoner":
			return {"hp": 4, "ac": 10, "hit": 2, "dice": [1, 4], "mod": 0, "attacks": 1, "range": 1.3, "speed": 2.3, "xp": 10}
		"wagon":
			return {"hp": 80, "ac": 12, "hit": 0, "dice": [0, 0], "mod": 0, "attacks": 0, "range": 0.0, "speed": 2.0, "xp": 50}
	var m: Dictionary = MONSTERS[kind].duplicate()
	if not m.has("attacks"):
		m["attacks"] = 1
	return m
