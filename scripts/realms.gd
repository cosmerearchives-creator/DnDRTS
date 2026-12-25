extends RefCounted
## The fixed factions: what each one builds, trains and tames, and in which order it opens up.
##
## Every realm follows the same tree. Housing opens barracks and gold; barracks opens beasts, then flyers and the map;
## gold opens the forge and the casters; flyers and casters together open the last building and with it the elite.
## Each realm bends one branch of it ("needs" below).

const Data = preload("res://scripts/data.gd")
const Builds = preload("res://scripts/builds.gd")
const Gear = preload("res://scripts/gear.gd")
const Art = preload("res://scripts/art.gd")

const TABS := {"operational": "Operational", "tactical": "Tactical", "intelligent": "Intelligent", "monstrous": "Monstrous"}

# What a match offers without a realm.
const FREE := {"operational": ["house", "refinery", "barracks", "range", "shrine"], "tactical": ["tower", "gloom"], "intelligent": ["commoner"], "monstrous": ["wagon"]}

const ALL := {
	"crown": {
		"name": "The Crown", "colour": 0,
		"about": "Knights, priests and griffins. A safe start, then a slow and sturdy army.",
		"twist": "Towers and walls open with the first housing.",
		"needs": {"tower": ["house"]},
		"last": "citadel", "homes": ["house", "manor"], "hall": ["hall", "Town Hall"],
		"plan": ["vault", "barracks", "chapel", "tower", "menagerie", "vault", "crownyard", "tower", "beacon", "roost", "forge", "citadel", "tower", "suntower", "altar", "suntower"],
		"powers": ["rally", "mercy"],
		"menu": {"operational": ["house", "barracks", "vault", "menagerie", "chapel", "forge", "roost", "citadel", "manor", "crownyard"],
			"tactical": ["wall", "tower", "beacon", "suntower", "altar"], "intelligent": [], "monstrous": ["aurochs", "hound", "bear", "griffin", "mammoth", "serpent"]},
		"start": ["man_at_arms", "man_at_arms", "man_at_arms", "longbowman", "longbowman"],
		# plan: what the warchief builds, in this order, when he plays the realm. homes: housing, plain and better.
		# class, what they wear, extra effects. starts: the level they arrive with. most: how many at the same time. gloom: how far darkness reaches around them. sense: how they find their way at night.
		"people": {
			"man_at_arms": {"name": "Man-at-Arms", "class": "fighter", "cost": 80, "needs": ["barracks"], "gear": ["knight_sword", "iron_shield", "scale_coat"], "perks": {}, "about": "Holds the line behind shield and mail."},
			"longbowman": {"name": "Longbowman", "class": "ranger", "cost": 130, "needs": ["barracks"], "gear": ["longbow", "", "hide_jerkin"], "perks": {}, "about": "Shoots farther than anyone."},
			"priest": {"name": "Priest", "class": "cleric", "cost": 220, "needs": ["chapel"], "gear": ["mender_staff", "", "healer_vestments"], "perks": {}, "spells": [[1, "spell_guiding_bolt"]], "sense": "lantern", "about": "Mends the worst hurt nearby and burns foes with holy fire. Carries a light at night."},
			"templar": {"name": "Templar", "class": "paladin", "cost": 500, "needs": ["barracks", "citadel"], "gear": ["morning_mace", "mirror_shield", "silver_mail"], "perks": {"hp": 0.15, "power": 0.1}, "starts": 5, "about": "Elite. Holy blows, and healing hands for the dying."},
			"marshal": {"name": "High Marshal", "class": "fighter", "cost": 2000, "needs": ["barracks", "citadel"], "gear": ["flamebrand", "tower_shield", "rune_plate"], "perks": {"hp": 1.3, "power": 0.35, "might": 0.12, "ward": 0.08}, "starts": 10, "most": 1, "scale": 1.28, "about": "Hero, one at a time. Everyone nearby hits harder and takes less."},
			"leira": {"name": "Leira Battleforged", "class": "paladin", "look": "leira", "cost": 2500, "needs": ["barracks", "citadel"], "gear": ["greatsword", "", "rune_plate"], "perks": {"hp": 1.0, "power": 0.3, "splash": 0.4, "mend": 1}, "starts": 10, "most": 1, "scale": 1.12, "sense": "lantern", "about": "Hero, one at a time. Her great sword cuts through everyone close to her foe, and she heals the worst hurt beside her. Her light shows the way at night."},
		},
	},
	"ember": {
		"name": "The Ember Court", "colour": 3,
		"about": "Demon spawn, cultists and wyverns. Early magic that hits hard, and falls quickly.",
		"twist": "The caster school opens with the first housing.",
		"needs": {"gloom": ["pact"]},
		"last": "sanctum", "homes": ["quarters", "palace"], "hall": ["obsidian", "Obsidian Hall"],
		"plan": ["furnace", "brandyard", "pact", "spitter", "pit", "furnace", "emberyard", "spitter", "brazier", "spire", "brandforge", "sanctum", "spitter", "pyre", "gloom", "idol", "pyre"],
		"powers": ["wings", "avatar"],
		"menu": {"operational": ["quarters", "brandyard", "furnace", "pit", "pact", "brandforge", "spire", "sanctum", "palace", "emberyard"],
			"tactical": ["bonewall", "spitter", "brazier", "gloom", "pyre", "idol"], "intelligent": [], "monstrous": ["fiend", "witch", "hellhound", "imp", "wyvern", "colossus", "eel"]},
		"start": ["brandguard", "brandguard", "brandguard", "cultist", "cultist"],
		"people": {
			"brandguard": {"name": "Brandguard", "class": "barbarian", "look": "brandguard", "cost": 90, "needs": ["brandyard"], "gear": ["war_axe", "", "studded_leather"], "perks": {"hp": 0.1, "drain": 0.06}, "about": "Rages, drinks a little life with every blow, and hits hardest when a foe is nearly down."},
			"cultist": {"name": "Cultist", "class": "sorcerer", "look": "cultist", "cost": 110, "needs": ["brandyard"], "gear": ["oak_staff", "", "padded_robe"], "perks": {"hp": 0.4, "phys": 0.1}, "spells": [[1, "spell_hellish_rebuke"]], "about": "Cheap fire from a distance."},
			"demonlock": {"name": "Demon Spawn Warlock", "class": "warlock", "look": "demonlock", "cost": 240, "needs": ["pact"], "gear": ["bone_wand", "skull", "padded_robe"], "perks": {"hp": 0.15, "phys": 0.1}, "spells": [[1, "spell_scorching_ray"], [9, "spell_blight"]], "about": "Volleys of fire, and heals from the pain it causes. Learns to wither from level 9."},
			"soulblade": {"name": "Soulblade", "class": "fighter", "look": "soulblade", "cost": 520, "needs": ["brandyard", "sanctum"], "gear": ["thirsty_knife", "spiked_shield", "scale_coat"], "perks": {"hp": 0.1, "power": 0.35, "drain": 0.12}, "starts": 5, "about": "Elite. Its blade drinks life with every cut."},
			"prophet": {"name": "Ember Prophet", "class": "sorcerer", "look": "prophet", "cost": 2000, "needs": ["pact", "sanctum"], "gear": ["ember_staff", "", "ember_robe"], "perks": {"hp": 2.4, "phys": 0.3, "power": 0.1, "might": 0.15}, "spells": [[1, "spell_fireball"], [15, "spell_fire_storm"]], "starts": 10, "most": 1, "scale": 1.25, "about": "Hero, one at a time. Drops fire on whole groups, and everyone nearby hits harder."},
			"raven": {"name": "Raven, the Nightmother", "class": "warlock", "look": "raven", "cost": 2500, "needs": ["pact", "sanctum"], "gear": ["bone_wand", "skull", "ember_robe"], "perks": {"hp": 1.9, "phys": 0.25, "power": 0.15}, "spells": [[1, "spell_black_tentacles"], [15, "spell_circle_of_death"]], "starts": 10, "most": 1, "scale": 1.12, "gloom": 4.5, "sense": "night", "about": "Hero, one at a time. Night walks with her: those near her are only seen from close by. Holds groups fast in grasping shadows. Sees far at night."},
		},
	},
	"horde": {
		"name": "The Goblins of Galra", "colour": 1,
		"about": "Skirmishers, kobolds and bombs. Early, fast, and always more of them. Each one falls quickly.",
		"twist": "They come in groups for one price, and every one that falls makes the others faster.",
		# fury: its people run faster when one of them falls nearby. See Data.FURY.
		"fury": true,
		"needs": {"witch": ["loot"]},
		"last": "throne", "homes": ["warren", "greatwarren"], "hall": ["goblinhall", "Chieftain's Hall"],
		# crowd: how many more the warchief keeps than with other realms. worth: what one of them counts for in a raid.
		"crowd": 1.7, "worth": 0.55,
		"plan": ["loot", "warcamp", "kennel", "bombtower", "hordeyard", "lantern", "bombshop", "loot", "bombtower", "lantern", "batroost", "throne", "bombtower", "tunnel", "bombtower", "bombtower"],
		"powers": ["frenzy", "swarm"],
		"menu": {"operational": ["warren", "warcamp", "kennel", "loot", "bombshop", "batroost", "throne", "greatwarren", "hordeyard"],
			"tactical": ["palisade", "lantern", "bombtower", "tunnel"], "intelligent": [], "monstrous": ["witch", "gobhound", "gobbat", "turtle"]},
		"start": ["skirmisher", "skirmisher", "skirmisher", "skirmisher", "skirmisher", "skirmisher", "berserker", "berserker"],
		# count: how many come for the price. throws: what flies when they attack. kicks: how many attacks they take turns with.
		# blink: from how far away they teleport to whoever they attack. 6 is the reach of most casters.
		"people": {
			"skirmisher": {"name": "Goblin Skirmisher", "many": "Skirmishers x3", "count": 3, "class": "rogue", "look": "skirmisher", "cost": 150, "needs": ["warcamp"], "gear": ["dagger", "parrying_dagger", "hide_jerkin"], "perks": {"hp": 0.05, "magic": 0.15, "speed": 0.1, "study": 0.6, "thrift": 0.5}, "about": "Three at once. Fast, and far more dangerous when they gang up on someone."},
			"berserker": {"name": "Kobold Berserker", "many": "Berserkers x2", "count": 2, "class": "barbarian", "look": "kobold", "cost": 180, "needs": ["warcamp"], "gear": ["hand_axe", "", "hide_jerkin"], "perks": {"hp": 0.15, "magic": 0.15, "rage": 0.7, "power": 0.1, "study": 0.4, "thrift": 0.4}, "about": "Two at once. Hits far harder once badly hurt, and does not last long after that."},
			"bombardier": {"name": "Goblin Bombardier", "many": "Bombardiers x2", "count": 2, "class": "ranger", "look": "bombardier", "cost": 320, "needs": ["bombshop"], "gear": ["javelins", "", "hide_jerkin"], "weapon": ["Bomb", 7, 5.5, "crush"], "throws": "bomb", "perks": {"hp": 0.0, "magic": 0.15, "quick": -0.3, "splash": 0.6, "siege": 0.5, "study": 0.4, "thrift": 0.4}, "about": "Two at once. Slow, but the bombs hurt everyone near the target and crack buildings open."},
			"terazora": {"name": "Terazora, Assassin of Galra", "many": "Terazora", "class": "monk", "look": "terazora", "cost": 2500, "needs": ["warcamp", "throne"], "gear": ["iron_knuckles", "", "hide_jerkin"], "weapon": ["Four Kicks", 9, 1.3, "crush"], "kicks": 4, "blink": 6.0, "perks": {"hp": 1.6, "phys": 0.1, "power": 0.35, "speed": 0.2, "quick": 0.2}, "spells": [[1, "rts_whirling_kick"], [15, "rts_flying_kick"]], "starts": 10, "most": 1, "scale": 1.12, "about": "Hero, one at a time. The queen's own assassin: teleports to whoever comes within a caster's reach, and kicks whole groups off their feet."},
		},
	},
	"rune": {
		"name": "The Runeforged", "colour": 2,
		"about": "Riflemen, rockets and machines that learn. They reach farther than anyone, and hate company.",
		"twist": "The Skydock opens with the first housing, and machines get better by fighting, up to Mark III.",
		"needs": {},
		"shows": ["mechanist", "rhino", "cannon", "spider", "marauder"],
		"last": "grandworks", "homes": ["boilerhouse", "gearhouse"], "hall": ["coghall", "Cog Hall"],
		"plan": ["foundry", "drillhall", "skydock", "boltcaster", "runeyard", "works", "foundry", "scriptorium", "boltcaster", "searchlight", "lensworks", "grandworks", "boltcaster", "thunder", "skymast", "thunder"],
		"powers": ["repulse", "armada"],
		"menu": {"operational": ["boilerhouse", "drillhall", "foundry", "skydock", "works", "scriptorium", "lensworks", "grandworks", "gearhouse", "runeyard"],
			"tactical": ["ironwall", "boltcaster", "searchlight", "thunder", "skymast"], "intelligent": [], "monstrous": ["scarab", "skyeye", "falcon", "rhino", "mechanist", "cannon", "spider", "marauder", "sub"]},
		"start": ["rifleman", "rifleman", "rifleman", "rifleman", "rifleman"],
		# fixes: how much more they mend on machines.
		"people": {
			"rifleman": {"name": "Rifleman", "class": "ranger", "look": "rifleman", "cost": 130, "needs": ["drillhall"], "gear": ["longbow", "", "hide_jerkin"], "weapon": ["Long Rifle", 8, 8.5, "pierce"], "throws": "bullet", "perks": {"quick": -0.12}, "about": "Outranges every bow. Keep someone sturdy in front."},
			"tinker": {"name": "Runewright", "class": "cleric", "look": "tinker", "cost": 220, "needs": ["scriptorium"], "gear": ["mender_staff", "", "healer_vestments"], "weapon": ["Spark Wrench", 3, 4.5, "storm"], "throws": "shot", "fixes": 1.0, "perks": {"mend": 1, "phys": 0.1}, "sense": "lantern", "about": "Mends people, and machines twice as well. Carries a light at night."},
			"scribe": {"name": "Rune Scribe", "class": "wizard", "look": "scribe", "cost": 240, "needs": ["scriptorium"], "gear": ["oak_staff", "", "padded_robe"], "perks": {"hp": 0.2, "phys": 0.05}, "spells": [[1, "spell_magic_missile"], [5, "spell_lightning_bolt"], [12, "spell_chain_lightning"]], "about": "Writes with lightning. Learns the Storm Lance at level 5 and the Leaping Arc at level 12."},
			"longeye": {"name": "Longeye", "class": "ranger", "look": "longeye", "cost": 520, "needs": ["drillhall", "grandworks"], "gear": ["longbow", "", "studded_leather"], "weapon": ["Longeye Rifle", 16, 10.5, "pierce"], "throws": "bullet", "perks": {"quick": -0.3, "hone": 0.4, "giants": 0.3}, "starts": 5, "about": "Elite. One careful shot at a time, through armor, from farther than anyone on foot."},
			"artificer": {"name": "Grand Artificer", "class": "fighter", "look": "artificer", "cost": 2200, "needs": ["drillhall", "grandworks"], "gear": ["morning_mace", "tower_shield", "rune_plate"], "weapon": ["Storm Hammer", 12, 1.5, "storm"], "fixes": 2.0, "perks": {"hp": 1.2, "power": 0.3, "splash": 0.5, "ward": 0.12, "mend": 1}, "starts": 10, "most": 1, "scale": 1.24, "about": "Hero, one at a time. Everyone nearby takes less, and machines are as good as new in moments. The hammer's lightning jumps."},
		},
	},
}


## Ready-made units in the same form as those from the unit builder, by id.
static func people(realm: Dictionary) -> Dictionary:
	var out := {}
	for id in realm.get("people", {}):
		var p: Dictionary = realm.people[id]
		var kind: String = p.class
		var gear := {"main": p.gear[0], "off": p.gear[1], "armor": p.gear[2], "trinket": ""}
		var perks := Gear.bonus(gear)
		for key in p.perks:
			perks[key] = perks.get(key, 0.0) + p.perks[key]
		var die: int = Builds.DIE[kind]
		var row: Array = Gear.ITEMS[gear.main]
		out[id] = {"id": id, "name": p.name, "kind": kind, "special": "", "perks": perks, "max_level": Data.MAX_LEVEL,
			"die": die, "average": floori(die / 2.0) + 1, "hp_level": 2.0, "guard": Data.CLASSES[kind].nature.duplicate(), "mod": 3, "speed": 30.0,
			"weapon": p.get("weapon", [row[0], row[7], row[8], row[6]]), "gear": gear, "plan": p.get("spells", []).map(func(s): return {"level": s[0], "skill": s[1]}), "unknown": [],
			"look": p.get("look", kind), "portrait": face(p.get("look", kind)), "cost": p.cost, "needs": p.needs, "starts": p.get("starts", 0), "most": p.get("most", 0), "scale": p.get("scale", 1.0), "gloom": p.get("gloom", 0.0), "sense": p.get("sense", ""), "about": p.about,
			"many": p.get("many", p.name), "count": p.get("count", 1), "throws": p.get("throws", ""), "kicks": p.get("kicks", 0), "blink": p.get("blink", 0.0), "fury": realm.get("fury", false), "fixes": p.get("fixes", 0.0)}
	return out


## A picture of a unit for a button, cut out of the sprites.
static func face(kind: String) -> AtlasTexture:
	return _cut(kind + "1" if Data.BEASTS.get(kind, {}).has("marks") else kind)


static func building(kind: String) -> AtlasTexture:
	return _cut(kind)


static func _cut(what: String) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = Art.FACE_SHEET
	t.region = Art.FACES[what]
	t.filter_clip = true
	return t


## The big pictures a match between these realms draws with. The rest need not be in memory.
static func sheets(ids: Array) -> Array:
	var out := {}
	for i in Art.EVERYONE:
		out[i] = true
	for id in ids:
		if not ALL.has(id):
			continue
		var realm: Dictionary = ALL[id]
		for kind in realm.menu.operational + realm.menu.tactical + [realm.hall[0]]:
			out[Art.SPRITES[kind][3]] = true
			out[Art.SPRITES[kind + "_snow"][3]] = true
		for look in realm.menu.monstrous + realm.people.keys().map(func(k): return realm.people[k].get("look", realm.people[k].class)):
			for name in [look, look + "1", look + "2", look + "3"]:
				for row in Art.UNITS.get(name, []):
					out[row[3]] = true
	return out.keys()
