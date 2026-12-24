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
		"last": "citadel",
		"menu": {"operational": ["house", "barracks", "vault", "menagerie", "chapel", "forge", "roost", "citadel", "manor"],
			"tactical": ["wall", "tower", "suntower"], "intelligent": [], "monstrous": ["aurochs", "hound", "bear", "griffin", "mammoth"]},
		"start": ["man_at_arms", "man_at_arms", "man_at_arms", "longbowman", "longbowman"],
		# class, what they wear, extra effects. starts: the level they arrive with. most: how many at the same time.
		"people": {
			"man_at_arms": {"name": "Man-at-Arms", "class": "fighter", "cost": 80, "needs": ["barracks"], "gear": ["knight_sword", "iron_shield", "scale_coat"], "perks": {}, "about": "Holds the line behind shield and mail."},
			"longbowman": {"name": "Longbowman", "class": "ranger", "cost": 130, "needs": ["barracks"], "gear": ["longbow", "", "hide_jerkin"], "perks": {}, "about": "Shoots farther than anyone."},
			"priest": {"name": "Priest", "class": "cleric", "cost": 220, "needs": ["chapel"], "gear": ["mender_staff", "", "healer_vestments"], "perks": {}, "spell": "spell_guiding_bolt", "about": "Mends the worst hurt nearby and burns foes with holy fire."},
			"templar": {"name": "Templar", "class": "paladin", "cost": 500, "needs": ["barracks", "citadel"], "gear": ["morning_mace", "mirror_shield", "silver_mail"], "perks": {"hp": 0.15, "power": 0.1}, "starts": 5, "about": "Elite. Holy blows, and healing hands for the dying."},
			"marshal": {"name": "High Marshal", "class": "fighter", "cost": 2000, "needs": ["barracks", "citadel"], "gear": ["flamebrand", "tower_shield", "rune_plate"], "perks": {"hp": 1.3, "power": 0.35, "might": 0.12, "ward": 0.08}, "starts": 10, "most": 1, "scale": 1.28, "about": "Hero, one at a time. Everyone nearby hits harder and takes less."},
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
			"weapon": [row[0], row[7], row[8], row[6]], "gear": gear, "plan": [{"level": 1, "skill": p.spell}] if p.has("spell") else [], "unknown": [],
			"portrait": face(kind), "cost": p.cost, "needs": p.needs, "starts": p.get("starts", 0), "most": p.get("most", 0), "scale": p.get("scale", 1.0), "about": p.about}
	return out


## A picture of a unit for a button, cut out of the sprites.
static func face(kind: String) -> AtlasTexture:
	return _cut(Art.UNITS[kind][4 if kind in Data.GATHERERS else 0 if kind in Data.BEASTS else 11])


static func building(kind: String) -> AtlasTexture:
	return _cut(Art.SPRITES[kind])


static func _cut(row: Array) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = Art.SHEETS[row[3]]
	t.region = row[0]
	t.filter_clip = true
	return t
