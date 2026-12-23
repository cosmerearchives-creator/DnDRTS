extends RefCounted
## All balance numbers live here.

const PLAYER := 0
const ENEMY := 1
const MAX_LEVEL := 10
const ROUND := 2.0  # seconds per D&D "round" of attacks

const START_GOLD := 4000
const TIER_CAP := [0, 3, 6, 10]        # highest level each building tier can teach
const UPGRADE_COST := [0, 800, 1600]   # cost to leave tier 1, tier 2
const UPGRADE_TIME := 15.0
const TRAIN_SLOTS := 5
const WAGON_LOAD := 400
const BUILD_RADIUS := 4                # new buildings must be this close to your base

const BUILDINGS := {
	"hall": {"name": "Town Hall", "size": 3, "hp": 600, "cost": 0, "time": 1.0, "mana": 50, "needs": [], "height": 100.0, "color": Color("8d99ae")},
	"well": {"name": "Mana Well", "size": 2, "hp": 200, "cost": 300, "time": 6.0, "mana": 100, "needs": ["hall"], "height": 52.0, "color": Color("5f7fa8")},
	"refinery": {"name": "Gold Refinery", "size": 3, "hp": 300, "cost": 1000, "time": 10.0, "mana": -30, "needs": ["well"], "height": 95.0, "color": Color("a58a56")},
	"barracks": {"name": "Barracks", "size": 2, "hp": 300, "cost": 500, "time": 8.0, "mana": -20, "needs": ["well"], "height": 62.0, "color": Color("9c6644"), "teaches": "fighter"},
	"shrine": {"name": "Pact Shrine", "size": 2, "hp": 250, "cost": 800, "time": 12.0, "mana": -40, "needs": ["barracks"], "height": 62.0, "color": Color("5a4080"), "teaches": "warlock"},
	"tower": {"name": "Ballista Tower", "size": 1, "hp": 200, "cost": 500, "time": 8.0, "mana": -15, "needs": ["barracks"], "height": 84.0, "color": Color("8a8478"), "weapon": {"hit": 6, "dice": [2, 8], "mod": 3, "range": 7.5}},
	"stronghold": {"name": "Warchief's Hall", "size": 3, "hp": 500, "mana": 0, "height": 104.0, "color": Color("6b4a35")},
	"hut": {"name": "War Hut", "size": 2, "hp": 220, "mana": 0, "height": 66.0, "color": Color("7a5a3c")},
}
const BUILD_MENU := ["well", "refinery", "barracks", "shrine", "tower"]

const RECRUITS := {
	"commoner": {"name": "Commoner", "cost": 50, "time": 2.5, "needs": "hall"},
	"wagon": {"name": "Gold Wagon", "cost": 700, "time": 10.0, "needs": "refinery"},
}

const MONSTERS := {
	"goblin": {"hp": 7, "ac": 15, "hit": 4, "dice": [1, 6], "mod": 2, "range": 1.3, "speed": 2.4, "xp": 50},
	"orc": {"hp": 15, "ac": 13, "hit": 5, "dice": [1, 12], "mod": 3, "range": 1.3, "speed": 2.2, "xp": 100},
	"ogre": {"hp": 59, "ac": 11, "hit": 6, "dice": [2, 8], "mod": 4, "range": 1.5, "speed": 1.8, "xp": 450},
}


static func train_cost(to_level: int) -> int:
	return 30 * to_level


static func train_time(to_level: int) -> float:
	return 3.0 + to_level


static func xp_needed(level: int) -> int:
	return 100 * level


static func beams(level: int) -> int:
	if level >= 17:
		return 4
	if level >= 11:
		return 3
	return 2 if level >= 5 else 1


## Combat stats for any unit kind at a given class level.
static func stats(kind: String, level: int) -> Dictionary:
	var prof: int = 2 + floori((maxi(level, 1) - 1) / 4.0)
	var ability: int = 3 + (1 if level >= 4 else 0) + (1 if level >= 8 else 0)
	match kind:
		"fighter":
			return {"hp": 12 + 8 * (level - 1), "ac": 18, "hit": prof + ability, "dice": [1, 8], "mod": ability + 2,
				"attacks": 2 if level >= 5 else 1, "range": 1.3, "speed": 2.2, "xp": 50 * level}
		"warlock":
			# Agonizing Blast adds Charisma to every beam from level 2.
			return {"hp": 10 + 7 * (level - 1), "ac": 13, "hit": prof + ability, "dice": [1, 10], "mod": ability if level >= 2 else 0,
				"attacks": beams(level), "range": 6.0, "speed": 2.2, "xp": 50 * level}
		"commoner":
			return {"hp": 4, "ac": 10, "hit": 2, "dice": [1, 4], "mod": 0, "attacks": 1, "range": 1.3, "speed": 2.3, "xp": 10}
		"wagon":
			return {"hp": 80, "ac": 12, "hit": 0, "dice": [0, 0], "mod": 0, "attacks": 0, "range": 0.0, "speed": 2.0, "xp": 50}
	var m: Dictionary = MONSTERS[kind].duplicate()
	m["attacks"] = 1
	return m
