extends RefCounted
## All balance numbers live here.

const Skills = preload("res://scripts/skills.gd")

const PLAYER := 0
const ENEMY := 1    # the warchief. Rival players come after him: 2 and 3
const HOARD := 5000 # what whoever takes the Stronghold finds there, besides what he had
const MAX_LEVEL := 20
const ROUND := 2.0  # seconds per D&D "round" of attacks

const START_GOLD := 4000
const TIER_CAP := [0, 3, 6, 10, 15, 20]        # highest level each building tier can teach
const UPGRADE_COST := [0, 800, 1600, 3000, 5000]   # cost to leave tier 1, tier 2...
const UPGRADE_TIME := 15.0
const TRAIN_SLOTS := 5
const SCORCH := 5.0                   # the fire that a brazier keeps on foes: 2 damage each second
const BUILD_RADIUS := 4                # new buildings must be this close to your base

# Positive housing is room for workers, negative is the workers a building needs.
const BUILDINGS := {
	"hall": {"name": "Town Hall", "size": 3, "hp": 600, "cost": 0, "time": 1.0, "housing": 10, "needs": [], "height": 100.0},
	"house": {"name": "Cottages", "size": 2, "hp": 200, "cost": 300, "time": 6.0, "housing": 20, "needs": ["hall"], "height": 50.0},
	"refinery": {"name": "Gold Refinery", "size": 3, "hp": 300, "cost": 1000, "time": 10.0, "housing": -6, "needs": ["house"], "height": 95.0, "gathers": "wagon"},
	"barracks": {"name": "Barracks", "size": 2, "hp": 300, "cost": 500, "time": 8.0, "housing": -4, "needs": ["house"], "height": 62.0, "teaches": ["barbarian", "fighter", "monk", "paladin"]},
	"range": {"name": "Archery Range", "size": 2, "hp": 250, "cost": 600, "time": 9.0, "housing": -5, "needs": ["barracks"], "height": 52.0, "teaches": ["ranger", "rogue"]},
	"shrine": {"name": "Arcane Circle", "size": 2, "hp": 250, "cost": 800, "time": 12.0, "housing": -8, "needs": ["barracks"], "height": 62.0, "teaches": ["bard", "cleric", "druid", "sorcerer", "warlock", "wizard"]},
	"tower": {"name": "Ballista Tower", "size": 1, "hp": 200, "cost": 500, "time": 8.0, "housing": -3, "needs": ["barracks"], "height": 84.0, "weapon": {"type": "pierce", "dice": [2, 8], "mod": 3, "range": 7.5}},
	"gloom": {"name": "Gloom Tower", "size": 1, "hp": 250, "cost": 1000, "time": 12.0, "housing": -8, "needs": ["shrine"], "height": 84.0, "gloom": 9.0,
		"about": "Darkness lies around it. Foes in there see only what is right beside them. It goes out while you are short of housing."},
	# The Crown's own.
	"vault": {"name": "Sunlit Vault", "size": 3, "hp": 350, "cost": 1000, "time": 10.0, "housing": -6, "needs": ["house"], "height": 100.0, "gathers": "aurochs",
		"about": "A Gilded Aurochs carries gold here from the fallen hoards."},
	"forge": {"name": "Forge", "size": 2, "hp": 300, "cost": 700, "time": 10.0, "housing": -4, "needs": ["vault"], "height": 66.0, "crafts": true},
	"chapel": {"name": "Chapel", "size": 2, "hp": 280, "cost": 700, "time": 11.0, "housing": -6, "needs": ["vault"], "height": 82.0, "teaches": []},
	"crownyard": {"name": "Royal Shipyard", "size": 2, "hp": 300, "cost": 700, "time": 10.0, "housing": -5, "needs": ["barracks"], "height": 70.0, "shore": true, "reach": 14},
	"emberyard": {"name": "Ashen Docks", "size": 2, "hp": 300, "cost": 700, "time": 10.0, "housing": -5, "needs": ["brandyard"], "height": 70.0, "shore": true, "reach": 14},
	"hordeyard": {"name": "Raft Yard", "size": 2, "hp": 300, "cost": 700, "time": 10.0, "housing": -5, "needs": ["warcamp"], "height": 70.0, "shore": true, "reach": 14},
	"runeyard": {"name": "Dry Dock", "size": 2, "hp": 300, "cost": 700, "time": 10.0, "housing": -5, "needs": ["drillhall"], "height": 70.0, "shore": true, "reach": 14},
	"menagerie": {"name": "Menagerie", "size": 2, "hp": 300, "cost": 600, "time": 9.0, "housing": -5, "needs": ["barracks"], "height": 50.0,
		"about": "Tames beasts for war. They are at full strength at once and learn nothing more."},
	"roost": {"name": "Griffin Roost", "size": 2, "hp": 280, "cost": 900, "time": 12.0, "housing": -6, "needs": ["menagerie"], "height": 90.0, "map": true,
		"about": "Home of the griffins. Their eyes draw the map in the corner, as long as you have enough housing."},
	"citadel": {"name": "Citadel", "size": 3, "hp": 700, "cost": 2500, "time": 20.0, "housing": -10, "needs": ["roost", "chapel"], "height": 130.0,
		"about": "Opens Templars, the High Marshal, War Mammoths, Manors and Sunfire Towers, and lets schools teach beyond level 10."},
	"manor": {"name": "Manor", "size": 2, "hp": 400, "cost": 800, "time": 10.0, "housing": 60, "needs": ["citadel"], "height": 74.0},
	"wall": {"name": "Stone Wall", "size": 1, "hp": 300, "cost": 50, "time": 1.5, "housing": 0, "needs": ["house"], "height": 32.0, "wall": true,
		"about": "Set one in line with another and the gap between them fills up. Leave a way out for your own people."},
	"suntower": {"name": "Sunfire Tower", "size": 1, "hp": 350, "cost": 1200, "time": 12.0, "housing": -6, "needs": ["citadel"], "height": 88.0, "weapon": {"type": "holy", "dice": [4, 8], "mod": 10, "range": 8.5},
		"about": "Holy fire over a long reach."},
	"altar": {"name": "Dawn Altar", "size": 2, "hp": 600, "cost": 3000, "time": 25.0, "housing": -10, "needs": ["citadel"], "height": 96.0,
		"about": "Gathers light for Dawn's Mercy. If it falls, the light is lost. It gathers at half speed while you are short of housing."},
	# Light towers. light: how far it shines, day and night, and its colour. pierces: how far even inside a foe's darkness.
	# burns: foes this close catch fire. roams: it may stand this close to any of your troops, and is no part of the base.
	"beacon": {"name": "Dawn Beacon", "size": 1, "hp": 300, "cost": 700, "time": 10.0, "housing": -3, "needs": ["vault"], "height": 106.0, "light": [15.0, Color("ffcf6a")], "pierces": 9.0,
		"about": "Shines 15 cells far, day and night. Even in a gloom tower's darkness it shows everything within 9."},
	# The Ember Court's own.
	"brazier": {"name": "Hellfire Brazier", "size": 1, "hp": 320, "cost": 700, "time": 10.0, "housing": -3, "needs": ["furnace"], "height": 84.0, "light": [10.0, Color("ff4a22")], "burns": 6.0,
		"about": "Shines 10 cells far, day and night. Foes within 6 catch fire and burn until they leave. The fire is out while you are short of housing."},
	"quarters": {"name": "Bound Quarters", "size": 2, "hp": 200, "cost": 300, "time": 6.0, "housing": 20, "needs": ["hall"], "height": 60.0},
	"furnace": {"name": "Soul Furnace", "size": 3, "hp": 350, "cost": 1000, "time": 10.0, "housing": -6, "needs": ["quarters"], "height": 96.0, "gathers": "fiend",
		"about": "A living oven. A Hoard Fiend eats the gold of fallen hoards and spits it out here."},
	"brandyard": {"name": "Brand Yard", "size": 2, "hp": 300, "cost": 500, "time": 8.0, "housing": -4, "needs": ["quarters"], "height": 66.0, "teaches": []},
	"pact": {"name": "Pact Circle", "size": 2, "hp": 260, "cost": 700, "time": 11.0, "housing": -6, "needs": ["quarters"], "height": 66.0, "teaches": []},
	"brandforge": {"name": "Brand Forge", "size": 2, "hp": 300, "cost": 700, "time": 10.0, "housing": -4, "needs": ["furnace"], "height": 100.0, "crafts": true},
	"pit": {"name": "Hound Pit", "size": 2, "hp": 300, "cost": 600, "time": 9.0, "housing": -5, "needs": ["brandyard"], "height": 62.0,
		"about": "Calls beasts out of the fire. They are at full strength at once and learn nothing more."},
	"spire": {"name": "Wyvern Spire", "size": 2, "hp": 280, "cost": 900, "time": 12.0, "housing": -6, "needs": ["pit"], "height": 112.0, "map": true,
		"about": "Wyverns nest here. What they see draws the map in the corner, as long as you have enough housing."},
	"sanctum": {"name": "Infernal Sanctum", "size": 3, "hp": 700, "cost": 2500, "time": 20.0, "housing": -10, "needs": ["spire", "pact"], "height": 124.0,
		"about": "Opens Soulblades, the Ember Prophet, the Horned Colossus, Obsidian Houses and Pyre Towers, and lets schools teach beyond level 10."},
	"palace": {"name": "Obsidian House", "size": 2, "hp": 400, "cost": 800, "time": 10.0, "housing": 60, "needs": ["sanctum"], "height": 86.0},
	"bonewall": {"name": "Bone Wall", "size": 1, "hp": 300, "cost": 50, "time": 1.5, "housing": 0, "needs": ["brandyard"], "height": 40.0, "wall": true,
		"about": "Set one in line with another and the gap between them fills up. Leave a way out for your own people."},
	"spitter": {"name": "Fire Spitter", "size": 1, "hp": 200, "cost": 500, "time": 8.0, "housing": -3, "needs": ["brandyard"], "height": 84.0, "weapon": {"type": "fire", "dice": [2, 8], "mod": 5, "range": 6.5}},
	"pyre": {"name": "Pyre Tower", "size": 1, "hp": 320, "cost": 1200, "time": 12.0, "housing": -6, "needs": ["sanctum"], "height": 104.0, "weapon": {"type": "fire", "dice": [4, 8], "mod": 14, "range": 7.5},
		"about": "A fire that never goes out, and reaches far."},
	"idol": {"name": "Burning Idol", "size": 2, "hp": 600, "cost": 3000, "time": 25.0, "housing": -10, "needs": ["sanctum"], "height": 98.0,
		"about": "Gathers fire until the Burning God can send his Avatar. If it falls, the fire is lost. It gathers at half speed while you are short of housing."},
	# The goblins' own.
	"lantern": {"name": "Firefly Lantern", "size": 1, "hp": 90, "cost": 150, "time": 4.0, "housing": 0, "needs": ["warren"], "height": 66.0, "light": [8.0, Color("b8ff3a")], "roams": 6.0,
		"about": "Shines 8 cells far, day and night. Plant it anywhere your troops are. It breaks easily."},
	"warren": {"name": "Warrens", "size": 2, "hp": 180, "cost": 300, "time": 6.0, "housing": 20, "needs": ["hall"], "height": 52.0},
	"warcamp": {"name": "War Camp", "size": 2, "hp": 260, "cost": 450, "time": 7.0, "housing": -4, "needs": ["warren"], "height": 62.0, "teaches": []},
	"kennel": {"name": "Kennels", "size": 2, "hp": 260, "cost": 550, "time": 8.0, "housing": -5, "needs": ["warren"], "height": 48.0,
		"about": "Home of the hounds. They are at full strength at once and learn nothing more."},
	"loot": {"name": "Loot Pile", "size": 3, "hp": 320, "cost": 1000, "time": 10.0, "housing": -6, "needs": ["warren"], "height": 88.0, "gathers": "witch",
		"about": "Everything that shines ends up here. A Goblin Witch carries it over from the fallen hoards on a spell."},
	"bombshop": {"name": "Bomb Workshop", "size": 2, "hp": 260, "cost": 800, "time": 11.0, "housing": -5, "needs": ["loot"], "height": 84.0, "teaches": [], "crafts": true},
	"batroost": {"name": "Bat Roost", "size": 2, "hp": 260, "cost": 850, "time": 12.0, "housing": -6, "needs": ["kennel"], "height": 108.0, "map": true,
		"about": "Giant bats sleep here. What they hear draws the map in the corner, as long as you have enough housing."},
	"throne": {"name": "Galra's Throne", "size": 3, "hp": 650, "cost": 2400, "time": 20.0, "housing": -10, "needs": ["batroost", "bombshop"], "height": 118.0,
		"about": "The seat of the Goblin Queen. Opens Terazora, Great Warrens and the Great Tunnel, and lets schools teach beyond level 10."},
	"greatwarren": {"name": "Great Warren", "size": 2, "hp": 380, "cost": 800, "time": 10.0, "housing": 60, "needs": ["throne"], "height": 84.0},
	"palisade": {"name": "Spiked Palisade", "size": 1, "hp": 230, "cost": 35, "time": 1.2, "housing": 0, "needs": ["warren"], "height": 38.0, "wall": true,
		"about": "Set one in line with another and the gap between them fills up. Leave a way out for your own people."},
	"bombtower": {"name": "Bomb Tower", "size": 1, "hp": 180, "cost": 500, "time": 8.0, "housing": -3, "needs": ["warcamp"], "height": 96.0, "weapon": {"type": "crush", "dice": [2, 8], "mod": 4, "range": 6.5, "splash": 1.5, "throws": "bomb"},
		"about": "Its bombs hurt everyone close to where they land."},
	"tunnel": {"name": "Great Tunnel", "size": 2, "hp": 600, "cost": 3000, "time": 25.0, "housing": -10, "needs": ["throne"], "height": 60.0,
		"about": "The drums call them up from below until there are enough for Galra's Horde. If it falls, they go home. They gather at half speed while you are short of housing."},
	# The Runeforged's own. near: a weapon cannot hit what is closer than this.
	"boilerhouse": {"name": "Boiler House", "size": 2, "hp": 210, "cost": 300, "time": 6.0, "housing": 20, "needs": ["hall"], "height": 58.0},
	"drillhall": {"name": "Drill Hall", "size": 2, "hp": 300, "cost": 500, "time": 8.0, "housing": -4, "needs": ["boilerhouse"], "height": 64.0, "teaches": []},
	"skydock": {"name": "Skydock", "size": 2, "hp": 280, "cost": 800, "time": 11.0, "housing": -5, "needs": ["boilerhouse"], "height": 112.0, "map": true,
		"about": "Builds what flies. The view from the mast draws the map in the corner, as long as you have enough housing."},
	"foundry": {"name": "Rune Foundry", "size": 3, "hp": 350, "cost": 1000, "time": 10.0, "housing": -6, "needs": ["boilerhouse"], "height": 104.0, "gathers": "scarab",
		"about": "Melts gold and pours it into runes. A Brass Scarab carries it here from the fallen hoards."},
	"works": {"name": "Machine Works", "size": 2, "hp": 320, "cost": 700, "time": 10.0, "housing": -5, "needs": ["drillhall"], "height": 82.0,
		"about": "Builds machines for war. Each of them gets better with what it has been through, up to Mark III."},
	"scriptorium": {"name": "Rune Hall", "size": 2, "hp": 260, "cost": 700, "time": 11.0, "housing": -6, "needs": ["foundry"], "height": 88.0, "teaches": []},
	"lensworks": {"name": "Lens Works", "size": 2, "hp": 300, "cost": 700, "time": 10.0, "housing": -4, "needs": ["foundry"], "height": 66.0, "crafts": true},
	"grandworks": {"name": "Grand Works", "size": 3, "hp": 700, "cost": 2500, "time": 20.0, "housing": -10, "needs": ["skydock", "works", "scriptorium"], "height": 124.0,
		"about": "A rune engine as tall as a house. Opens Longeyes, the Grand Artificer, Spiders, the Sky Marauder, Gear Houses and Thunder Cannons, and lets schools teach beyond level 10."},
	"gearhouse": {"name": "Gear House", "size": 2, "hp": 400, "cost": 800, "time": 10.0, "housing": 60, "needs": ["grandworks"], "height": 86.0},
	"ironwall": {"name": "Riveted Wall", "size": 1, "hp": 360, "cost": 60, "time": 1.5, "housing": 0, "needs": ["drillhall"], "height": 36.0, "wall": true,
		"about": "Set one in line with another and the gap between them fills up. Leave a way out for your own people."},
	"boltcaster": {"name": "Boltcaster", "size": 1, "hp": 200, "cost": 600, "time": 9.0, "housing": -3, "needs": ["drillhall"], "height": 80.0, "weapon": {"type": "pierce", "dice": [3, 8], "mod": 2, "range": 9.0, "near": 2.5, "throws": "bullet"},
		"about": "Shoots far, on the ground and in the air. It cannot hit what stands right in front of it."},
	"searchlight": {"name": "Searchlight", "size": 1, "hp": 220, "cost": 650, "time": 10.0, "housing": -3, "needs": ["foundry"], "height": 98.0, "light": [18.0, Color("a8d4ff")],
		"about": "Shines 18 cells far, day and night. Guns that reach far need someone who sees far."},
	"thunder": {"name": "Thunder Cannon", "size": 1, "hp": 340, "cost": 1300, "time": 12.0, "housing": -6, "needs": ["grandworks"], "height": 96.0, "weapon": {"type": "storm", "dice": [4, 8], "mod": 12, "range": 11.0, "near": 3.5, "throws": "beam", "col": "storm", "splash": 1.2},
		"about": "Reaches farther than any other tower, and lightning jumps to those beside its target. It cannot hit what is close to it."},
	"skymast": {"name": "Sky Mast", "size": 2, "hp": 600, "cost": 3000, "time": 25.0, "housing": -10, "needs": ["grandworks"], "height": 112.0,
		"about": "Calls the Sky Armada. If it falls, nobody answers. It gathers at half speed while you are short of housing."},
	"stronghold": {"name": "Warchief's Hall", "size": 3, "hp": 1500, "housing": 20, "height": 104.0},
	"hut": {"name": "War Hut", "size": 2, "hp": 350, "housing": 0, "height": 66.0},
}

# Which attacks hurt buildings. Anything not named here does its plain damage.
const WALLS := {"crush": 1.5, "force": 1.5, "pierce": 0.5, "cold": 0.5, "holy": 0.5, "poison": 0.25, "death": 0.25, "mind": 0.25}
const MOST_RESIST := 0.75

# hp: at level 1, then per level. style: how the attack looks. type: what its damage counts as.
# guard: the share of physical and magical damage it shrugs off, and its tenacity, in everyday gear. nature: the same without gear, for saved units.
# attacks: at levels 1 and 5. grows: the damage dice double at level 5, as cantrips do.
const CLASSES := {
	"barbarian": {"name": "Barbarian", "hp": [14, 9], "guard": [0.25, 0.0, 0.35], "nature": [0.15, 0.0, 0.35], "type": "slash", "dice": [1, 12], "bonus": 0, "attacks": [1, 2], "range": 1.3, "speed": 2.6, "style": "melee",
		"weapon": "Greataxe", "about": "Rage: takes half damage and hits harder."},
	"bard": {"name": "Bard", "hp": [10, 7], "guard": [0.15, 0.15, 0.1], "nature": [0.05, 0.15, 0.1], "type": "mind", "dice": [1, 6], "grows": true, "attacks": [1, 1], "range": 6.0, "speed": 2.3, "style": "shot",
		"weapon": "Biting Verse", "about": "Mocked foes strike at half strength. Inspires nearby allies to hit harder."},
	"cleric": {"name": "Cleric", "hp": [10, 7], "guard": [0.35, 0.15, 0.2], "nature": [0.07, 0.15, 0.2], "type": "holy", "dice": [1, 8], "grows": true, "attacks": [1, 1], "range": 5.5, "speed": 2.2, "style": "shot",
		"weapon": "Holy Fire", "about": "Kind Word: mends the worst hurt ally nearby."},
	"druid": {"name": "Druid", "hp": [10, 7], "guard": [0.2, 0.2, 0.2], "nature": [0.05, 0.2, 0.2], "type": "fire", "dice": [1, 8], "grows": true, "attacks": [1, 1], "range": 5.5, "speed": 2.2, "style": "shot",
		"weapon": "Ember Toss", "about": "Snaring Roots holds groups. Level 5: Skybrand."},
	"fighter": {"name": "Fighter", "hp": [12, 8], "guard": [0.45, 0.0, 0.2], "nature": [0.1, 0.0, 0.2], "type": "slash", "dice": [1, 8], "bonus": 2, "attacks": [1, 2], "range": 1.3, "speed": 2.2, "style": "melee",
		"weapon": "Longsword", "about": "Dig Deep: heals when badly hurt."},
	"monk": {"name": "Monk", "hp": [10, 7], "guard": [0.2, 0.2, 0.35], "nature": [0.2, 0.2, 0.35], "type": "crush", "dice": [1, 6], "bonus": 0, "attacks": [2, 3], "range": 1.3, "speed": 3.0, "style": "melee",
		"weapon": "Bare hands", "about": "Many blows. Level 5: some of them stun."},
	"paladin": {"name": "Paladin", "hp": [12, 8], "guard": [0.42, 0.12, 0.2], "nature": [0.06, 0.12, 0.2], "type": "slash", "dice": [1, 8], "bonus": 0, "attacks": [1, 2], "range": 1.3, "speed": 2.1, "style": "melee",
		"weapon": "Holy blade", "about": "Holy blows from level 2. Healing Hands saves the dying."},
	"ranger": {"name": "Ranger", "hp": [12, 8], "guard": [0.15, 0.05, 0.1], "nature": [0.05, 0.05, 0.1], "type": "pierce", "dice": [1, 8], "bonus": 0, "attacks": [1, 2], "range": 7.5, "speed": 2.4, "style": "arrow",
		"weapon": "Longbow", "about": "Longest reach. Marked Prey adds 4 damage from level 2."},
	"rogue": {"name": "Rogue", "hp": [10, 7], "guard": [0.15, 0.05, 0.1], "nature": [0.05, 0.05, 0.1], "type": "pierce", "dice": [1, 6], "bonus": 0, "attacks": [1, 1], "range": 6.0, "speed": 2.7, "style": "arrow",
		"weapon": "Hand crossbow", "about": "Backstab: far more damage to a foe already fighting an ally."},
	"sorcerer": {"name": "Sorcerer", "hp": [8, 6], "guard": [0.05, 0.3, 0.1], "nature": [0.0, 0.25, 0.1], "type": "fire", "dice": [1, 10], "grows": true, "attacks": [1, 1], "range": 6.0, "speed": 2.2, "style": "shot",
		"weapon": "Flame Dart", "about": "Level 3: Ember Volley, a burst of fire rays."},
	"warlock": {"name": "Warlock", "hp": [10, 7], "guard": [0.1, 0.25, 0.15], "nature": [0.0, 0.25, 0.15], "type": "force", "dice": [1, 10], "bonus": 0, "attacks": [1, 2], "range": 6.0, "speed": 2.2, "style": "eldritch",
		"weapon": "Void Bolt", "about": "Steady, heavy damage every round."},
	"wizard": {"name": "Wizard", "hp": [8, 6], "guard": [0.05, 0.35, 0.1], "nature": [0.0, 0.3, 0.1], "type": "cold", "dice": [1, 8], "grows": true, "attacks": [1, 1], "range": 6.5, "speed": 2.1, "style": "shot",
		"weapon": "Frost Shard", "about": "Seeking Motes never miss. Level 5: Cinderburst."},
}

const RECRUITS := {
	"commoner": {"name": "Commoner", "cost": 50, "time": 2.5, "needs": "hall"},
	"wagon": {"name": "Gold Wagon", "cost": 700, "time": 10.0, "needs": "refinery"},
}

# Those who fetch gold. load: how much at a time. digs: seconds to pick it up, 4 if not given.
# home: the places to take it to, if no building brings one along. bolt: what they throw at foes who come near.
const GATHERERS := {
	"wagon": {"hp": 80, "guard": [0.1, 0.1, 0.0], "speed": 2.0, "load": 400},
	"fiend": {"hp": 95, "guard": [0.15, 0.25, 0.3], "speed": 2.2, "load": 370, "perks": {"thorns": 0.35}, "bursts": 26},
	"witch": {"hp": 130, "guard": [0.15, 0.35, 0.35], "speed": 2.0, "load": 340, "digs": 5.5, "home": ["furnace", "loot"],
		"bolt": {"type": "death", "dice": [2, 6], "mod": 5, "range": 5.0, "every": 1.6}},
	"scarab": {"hp": 125, "guard": [0.35, 0.1, 0.4], "speed": 1.95, "load": 390},
	"aurochs": {"hp": 170, "guard": [0.3, 0.2, 0.5], "speed": 1.65, "load": 480},
}

# Beasts an army can tame, bought ready to fight. sense: how they find their way at night, see sight.gd. The rest is as for the monsters below.
const BEASTS := {
	"aurochs": {"name": "Gilded Aurochs", "cost": 700, "time": 10.0, "needs": ["vault"], "about": "Fetches gold. Very tough, but slow. The shrine on its back glows when it is full."},
	"serpent": {"name": "Sea Serpent", "cost": 900, "time": 12.0, "needs": ["crownyard"], "about": "Swims. Guards your coast and finds what hides under the water.",
		"hp": 135, "guard": [0.25, 0.25, 0.35], "type": "cold", "dice": [3, 8], "mod": 9, "attacks": 1, "range": 5.0, "speed": 2.8, "xp": 450, "swims": true, "detects": 9.0, "style": "shot", "col": "cold", "perks": {"sea": 1.0}},
	"eel": {"name": "Magma Eel", "cost": 850, "time": 12.0, "needs": ["emberyard"], "about": "Swims, and spits fire. Finds what hides under the water. Falls quicker than other sea beasts.",
		"hp": 100, "guard": [0.2, 0.25, 0.25], "type": "fire", "dice": [3, 10], "mod": 10, "attacks": 1, "range": 5.5, "speed": 3.0, "xp": 450, "swims": true, "detects": 9.0, "style": "shot", "col": "fire", "perks": {"sea": 0.8}},
	"turtle": {"name": "Snapping Turtle", "cost": 800, "time": 11.0, "needs": ["hordeyard"], "about": "Swims. Slow and very hard to kill. Finds what hides under the water, and bites it to bits.",
		"hp": 240, "guard": [0.5, 0.2, 0.5], "type": "crush", "dice": [3, 8], "mod": 8, "attacks": 1, "range": 3.0, "speed": 1.8, "xp": 450, "swims": true, "detects": 9.0, "perks": {"sea": 1.2}},
	"sub": {"name": "Deep Sea Sub", "cost": 1500, "time": 15.0, "needs": ["runeyard"], "marks": true, "about": "Hides under the water until it fires. Torpedoes for whatever swims, and a long shot at targets ashore. Cannot hit what flies.",
		"hp": 130, "guard": [0.35, 0.15, 0.4], "type": "crush", "dice": [4, 10], "mod": 26, "attacks": 1, "every": 5.0, "range": 11.0, "sees": 8.0, "speed": 2.2, "xp": 700, "swims": true, "dives": true, "detects": 9.0, "no_air": true, "style": "shell", "perks": {"siege": 0.5}},
	"hound": {"name": "War Hound", "cost": 250, "time": 5.0, "needs": ["menagerie"], "about": "The fastest thing on four legs: a scout, and a bane of archers.",
		"hp": 26, "guard": [0.1, 0.0, 0.1], "type": "pierce", "dice": [1, 8], "mod": 4, "attacks": 1, "every": 1.4, "range": 1.3, "speed": 3.6, "xp": 100},
	"bear": {"name": "Armored Bear", "cost": 600, "time": 9.0, "needs": ["menagerie"], "about": "Walks in front and takes the blows.",
		"hp": 95, "guard": [0.4, 0.1, 0.35], "type": "slash", "dice": [2, 6], "mod": 5, "attacks": 2, "range": 1.5, "speed": 2.2, "xp": 350},
	"griffin": {"name": "Griffin", "cost": 900, "time": 12.0, "needs": ["roost"], "about": "Flies over woods, water and walls, and sees far at night.",
		"sense": "night", "hp": 105, "guard": [0.3, 0.15, 0.25], "type": "slash", "dice": [2, 8], "mod": 7, "attacks": 2, "range": 1.6, "speed": 3.4, "xp": 450, "flies": true},
	"mammoth": {"name": "War Mammoth", "cost": 1900, "time": 18.0, "needs": ["menagerie", "citadel"], "about": "Tramples whatever stands close, and breaks walls and buildings.",
		"hp": 330, "guard": [0.4, 0.15, 0.6], "type": "crush", "dice": [4, 10], "mod": 12, "attacks": 1, "range": 1.8, "speed": 1.7, "xp": 1200, "powers": ["stomp"]},
	"fiend": {"name": "Hoard Fiend", "cost": 700, "time": 10.0, "needs": ["furnace"], "about": "Fetches gold. Quick, claws back at whoever strikes it, and bursts into flame when it dies."},
	"witch": {"name": "Goblin Witch", "cost": 800, "time": 11.0, "needs": ["furnace"], "about": "Fetches gold. She and her load float on a spell. She digs slowly, but is tough and throws dark bolts at foes who come near."},
	"hellhound": {"name": "Hellhound", "cost": 270, "time": 5.0, "needs": ["pit"], "about": "Its bite sets foes on fire. Fast, but it falls quickly. Sees far at night.",
		"sense": "night", "hp": 27, "guard": [0.05, 0.1, 0.1], "type": "fire", "dice": [1, 8], "mod": 4, "attacks": 1, "every": 1.4, "range": 1.3, "speed": 3.5, "xp": 100, "perks": {"burn": 0.35}},
	"imp": {"name": "Imp Swarm", "one": "Imp", "count": 3, "cost": 480, "time": 9.0, "needs": ["pit"], "about": "Three at once. They fly, and throw fire from a distance.",
		"hp": 18, "guard": [0.0, 0.2, 0.0], "type": "fire", "dice": [1, 6], "mod": 3, "attacks": 1, "range": 4.5, "speed": 3.0, "xp": 60, "flies": true, "style": "shot", "col": "fire"},
	"wyvern": {"name": "Wyvern", "cost": 950, "time": 12.0, "needs": ["spire"], "about": "Flies over woods, water and walls, and spits fire from above.",
		"hp": 98, "guard": [0.2, 0.2, 0.25], "type": "fire", "dice": [3, 8], "mod": 9, "attacks": 1, "range": 4.0, "speed": 3.3, "xp": 450, "flies": true, "style": "shot", "col": "fire"},
	"colossus": {"name": "Horned Colossus", "cost": 2000, "time": 18.0, "needs": ["pit", "sanctum"], "about": "Burns whole groups when it stamps the ground.",
		"hp": 235, "guard": [0.35, 0.3, 0.6], "type": "fire", "dice": [4, 10], "mod": 12, "attacks": 1, "range": 1.8, "speed": 1.8, "xp": 1200, "powers": ["fire_stomp"]},
	"gobhound": {"name": "Goblin Hounds", "one": "Goblin Hound", "count": 2, "cost": 360, "time": 6.0, "needs": ["kennel"], "about": "Two at once. Mostly teeth. Worse still when an ally bites the same foe.",
		"hp": 22, "guard": [0.05, 0.0, 0.1], "type": "pierce", "dice": [1, 8], "mod": 3, "attacks": 1, "every": 1.4, "range": 1.3, "speed": 3.5, "xp": 80, "perks": {"burn": 0.2}},
	"gobbat": {"name": "Giant Bats", "one": "Giant Bat", "count": 2, "cost": 700, "time": 10.0, "needs": ["batroost"], "about": "Two at once. They fly over woods, water and walls, and drink a little life with every bite. They hear foes far off, even in magical darkness.",
		"sense": "sonar", "hp": 48, "guard": [0.15, 0.1, 0.15], "type": "pierce", "dice": [2, 6], "mod": 4, "attacks": 1, "every": 1.5, "range": 1.5, "speed": 3.6, "xp": 200, "flies": true, "perks": {"drain": 0.25}},
	# The Runeforged's machines. marks: they get better twice by what they have been through; see MARKS. near: cannot hit what is closer.
	# sees: how far, when that is not as far as they shoot. rockets: how many in a row, see ROCKET. climbs: rocks and trees do not stop it.
	"scarab": {"name": "Brass Scarab", "cost": 700, "time": 10.0, "needs": ["foundry"], "about": "Fetches gold under its wings. Blades mostly slide off it."},
	"skyeye": {"name": "Sky Eye", "cost": 220, "time": 5.0, "needs": ["skydock"], "marks": true, "about": "A flying lens that finds targets for the big guns. Sees far, even at night. Stings a little.",
		"sense": "night", "sees": 13.0, "hp": 26, "guard": [0.1, 0.1, 0.2], "type": "storm", "dice": [1, 6], "mod": 1, "attacks": 1, "range": 4.0, "speed": 3.6, "xp": 60, "flies": true, "style": "shot", "col": "storm"},
	"falcon": {"name": "Clockwork Falcon", "cost": 600, "time": 9.0, "needs": ["skydock"], "marks": true, "about": "Hunts whatever flies: three times the damage in the air. Poor against the ground.",
		"hp": 62, "guard": [0.2, 0.1, 0.25], "type": "pierce", "dice": [1, 8], "mod": 3, "attacks": 1, "every": 1.0, "range": 4.5, "speed": 4.0, "xp": 250, "flies": true, "style": "bullet", "perks": {"air": 2.0}},
	"rhino": {"name": "Clockwork Rhino", "cost": 750, "time": 10.0, "needs": ["works"], "marks": true, "about": "Bodyguard and battering ram. Shoves foes back and tears buildings down, but does little to troops.",
		"hp": 185, "guard": [0.45, 0.2, 0.5], "type": "crush", "dice": [2, 6], "mod": 5, "attacks": 1, "range": 1.6, "speed": 2.4, "xp": 350, "perks": {"siege": 2.0, "shove": 1.2}},
	"mechanist": {"name": "Mechanist", "cost": 800, "time": 10.0, "needs": ["works"], "marks": true, "about": "A walking gatling gun. Shoots far, on the ground and in the air.",
		"hp": 105, "guard": [0.35, 0.1, 0.3], "type": "pierce", "dice": [1, 6], "mod": 2, "attacks": 5, "range": 7.0, "speed": 1.9, "xp": 400, "style": "bullet"},
	"cannon": {"name": "Siege Cannon", "cost": 1000, "time": 13.0, "needs": ["works", "skydock"], "marks": true, "about": "Fires a Skylance 14 cells far at the spot where its target stands: heavy damage, but slow, and it can be shot down on the way. Helpless when foes get close.",
		"hp": 62, "guard": [0.2, 0.05, 0.2], "type": "crush", "dice": [0, 0], "mod": 70, "attacks": 1, "every": 6.5, "range": 14.0, "near": 5.0, "sees": 8.0, "speed": 1.6, "xp": 500, "rockets": 1},
	"spider": {"name": "Rune Spider", "cost": 2100, "time": 18.0, "needs": ["works", "grandworks"], "marks": true, "about": "Walks over rocks and trees, and fires three Skylances in a row, 11 cells far. Cannot hit what stands under it.",
		"hp": 240, "guard": [0.35, 0.15, 0.45], "type": "crush", "dice": [0, 0], "mod": 52, "attacks": 1, "every": 9.0, "range": 11.0, "near": 4.0, "sees": 8.0, "speed": 1.9, "xp": 1200, "rockets": 3, "climbs": true},
	"marauder": {"name": "Sky Marauder", "cost": 1800, "time": 17.0, "needs": ["skydock", "grandworks"], "marks": true, "about": "A flying fortress. Its shells hurt everyone near the target. Slow for something that flies.",
		"hp": 270, "guard": [0.35, 0.15, 0.4], "type": "crush", "dice": [4, 8], "mod": 14, "attacks": 1, "range": 5.5, "speed": 2.3, "xp": 1100, "flies": true, "style": "shell", "perks": {"splash": 0.5}},
	# Never bought: see POWERS.
	"avatar": {"name": "Avatar of the Burning God", "cost": 0, "time": 1.0, "needs": ["idol"], "about": "It burns out after 45 seconds.",
		"hp": 900, "guard": [0.45, 0.4, 1.0], "type": "fire", "dice": [6, 10], "mod": 25, "attacks": 1, "range": 2.4, "speed": 2.6, "xp": 1500, "boss": true, "powers": ["fire_storm_stomp"]},
}

# Abilities and superpowers. needs: the building that gives it. every: seconds between uses. r: how far around the spot it reaches.
# lasts: seconds. super: has to gather strength from nothing first, and both sides are told.
const POWERS := {
	"rally": {"name": "Rally", "needs": ["roost"], "every": 90.0, "r": 4.0, "lasts": 10.0, "about": "Your troops around the spot take 40% less damage for 10 seconds."},
	"mercy": {"name": "Dawn's Mercy", "needs": ["altar"], "every": 300.0, "r": 5.0, "lasts": 10.0, "super": true, "about": "Heals your troops around the spot completely. For 10 seconds nothing can kill them."},
	"wings": {"name": "Wings of Ash", "needs": ["spire"], "every": 120.0, "r": 3.5, "lasts": 20.0, "about": "Your people around the spot fly for 20 seconds, over woods, water and walls."},
	"avatar": {"name": "Avatar of the Burning God", "short": "The Avatar", "needs": ["idol"], "every": 300.0, "r": 3.0, "lasts": 45.0, "super": true, "about": "Lands where you can see, burns everyone there and fights for you for 45 seconds."},
	"frenzy": {"name": "Frenzy", "needs": ["batroost"], "every": 90.0, "r": 4.0, "lasts": 10.0, "about": "Your troops around the spot move and attack 40% faster for 10 seconds."},
	"swarm": {"name": "Galra's Horde", "needs": ["tunnel"], "every": 300.0, "r": 2.6, "lasts": 60.0, "super": true, "about": "Tunnels open where you can see, and 12 skirmishers of level 8 pour out. They fight for you for 60 seconds."},
	"repulse": {"name": "Repulse", "needs": ["scriptorium"], "every": 90.0, "r": 4.5, "lasts": 3.0, "about": "Throws all foes away from the spot and slows them for 3 seconds. You have to see it."},
	"armada": {"name": "Sky Armada", "needs": ["skymast"], "every": 300.0, "r": 3.0, "lasts": 45.0, "super": true, "about": "Two Sky Marauders and four Falcons of Mark II arrive where you can see, and fight for you for 45 seconds."},
}
# How machines get better. A Mark comes once they have earned as much experience as they themselves are worth, times "after".
# Experience is the share of the damage they did to someone, times what that one is worth; for a building a share of its price.
const MARKS := {"after": [0.8, 2.5], "hp": 0.25, "power": 0.2, "mends": 0.02, "building": 0.25, "names": ["Mark I", "Mark II", "Mark III"]}
# What cannons and spiders fire. It flies to a spot, not after anyone. r: everyone that near takes full damage, up to twice as far 60%.
const ROCKET := {"hp": 55, "speed": 3.0, "r": 1.0, "again": 0.7}
const ARMADA := {"marauder": 2, "falcon": 4}
# Goblins get furious when one of their own falls: each death nearby adds this much speed, up to so many times.
const FURY := {"each": 0.2, "most": 5, "r": 6.0, "lasts": 8.0}
# Whoever attacks from this far away, or further, shows itself to everyone for so many seconds, even in fog and darkness.
const LONG := 7.0
const EXPOSED := 3.0
const FRENZY := 0.4        # how much faster a frenzied unit is
const SWARM := [12, 8]     # how many come out of the tunnels, and their level
const BLINK := 3.0         # seconds between two teleports of someone who can
const RALLY := 0.4         # the damage a rallied unit shrugs off

# What a forge can make, twice each. The second time needs the building that opens the strongest things.
const CRAFTS := {
	"blades": {"name": "Sharper blades", "about": "+%d%% damage", "each": 0.08, "cost": [800, 1800]},
	"armor": {"name": "Stronger armor", "about": "%d%% less damage taken", "each": 0.06, "cost": [800, 1800]},
}
const CRAFT_TIME := 30.0
const WALL_REACH := 6   # how far apart two pieces of wall may be for the gap to fill

# powers: rows of BEASTS in skills.gd, at most two. guard: physical, magical, tenacity. boss: held for a moment at most.
# wave: the first raid it can join. cost: how much of a raid it uses up. most: how many of them in one raid.
const MONSTERS := {
	"goblin": {"hp": 7, "guard": [0.15, 0.0, 0.0], "type": "slash", "dice": [1, 6], "mod": 2, "range": 1.3, "speed": 2.4, "xp": 50, "wave": 1, "cost": 1.0},
	"orc": {"hp": 15, "guard": [0.12, 0.0, 0.1], "type": "slash", "dice": [1, 12], "mod": 3, "range": 1.3, "speed": 2.2, "xp": 100, "wave": 2, "cost": 2.0},
	"ogre": {"hp": 59, "guard": [0.1, 0.0, 0.2], "type": "crush", "dice": [2, 8], "mod": 4, "range": 1.5, "speed": 1.8, "xp": 450, "wave": 4, "cost": 5.0},
	"skeleton": {"hp": 13, "guard": [0.2, 0.0, 0.1], "type": "pierce", "dice": [1, 6], "mod": 2, "range": 6.5, "speed": 2.2, "xp": 50, "wave": 3, "cost": 2.0, "style": "arrow"},
	"shaman": {"hp": 45, "guard": [0.1, 0.25, 0.2], "type": "storm", "dice": [2, 8], "mod": 0, "range": 5.5, "speed": 2.1, "xp": 300, "wave": 5, "cost": 6.0, "most": 3, "style": "shot", "col": "storm",
		"powers": ["chain_lightning"]},
	"troll": {"hp": 84, "guard": [0.2, 0.0, 0.25], "type": "slash", "dice": [2, 6], "mod": 4, "attacks": 3, "range": 1.5, "speed": 2.3, "xp": 600, "wave": 6, "cost": 11.0, "regrows": 10},
	"giant": {"hp": 138, "guard": [0.2, 0.1, 0.4], "type": "crush", "dice": [3, 12], "mod": 6, "attacks": 2, "range": 1.8, "speed": 2.0, "xp": 1500, "wave": 9, "cost": 24.0,
		"powers": ["stomp"]},
	"lich": {"hp": 135, "guard": [0.2, 0.45, 0.8], "type": "death", "dice": [4, 8], "mod": 5, "range": 6.5, "speed": 2.0, "xp": 2000, "wave": 11, "cost": 40.0, "most": 2, "style": "shot", "col": "death",
		"powers": ["death_wave", "raise_dead"], "boss": true},
	"dragon": {"hp": 256, "guard": [0.35, 0.35, 0.8], "type": "slash", "dice": [2, 10], "mod": 8, "attacks": 3, "range": 2.0, "speed": 3.2, "xp": 5000, "wave": 13, "cost": 70.0, "most": 3, "col": "fire",
		"powers": ["fire_breath"], "boss": true, "flies": true},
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
		var mod: int = 0 if c.has("grows") else ability(level) + c.bonus
		if kind == "warlock" and level < 2:
			mod = 0  # Agonizing Blast adds Charisma to every beam from level 2
		return {"hp": c.hp[0] + c.hp[1] * (level - 1), "guard": c.guard, "type": c.type,
			"dice": [c.dice[0] * growth(level), c.dice[1]] if c.has("grows") else c.dice, "mod": mod,
			"attacks": attacks(kind, level), "range": c.range, "speed": c.speed, "xp": 50 * level, "technique": Skills.technique(kind, level)}
	match kind:
		"commoner":
			return {"hp": 4, "guard": [0.0, 0.0, 0.0], "type": "crush", "dice": [1, 4], "mod": 0, "attacks": 1, "range": 1.3, "speed": 2.3, "xp": 10}
	if kind == "skylance":
		return {"hp": ROCKET.hp, "guard": [0.2, 0.2, 1.0], "type": "crush", "dice": [0, 0], "mod": 0, "attacks": 0, "range": 0.0, "speed": ROCKET.speed, "xp": 0, "flies": true}
	if GATHERERS.has(kind):
		var g: Dictionary = GATHERERS[kind].duplicate()
		g.merge({"type": "crush", "dice": [0, 0], "mod": 0, "attacks": 0, "range": 0.0, "xp": 50})
		return g
	var m: Dictionary = (BEASTS if BEASTS.has(kind) else MONSTERS)[kind].duplicate()
	if not m.has("attacks"):
		m["attacks"] = 1
	return m
