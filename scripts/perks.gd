extends RefCounted
## What makes one saved unit fight differently from another: a specialty, a race and a background.
## The game and the unit builder both read this, so the text always says what the unit does.

# Fractions are shares (0.2 = 20%), anything from 1 up is a plain amount.
# hp, speed, quick (attack speed), range, phys and magic (resistance), tenacity: added to the unit's own numbers
# hone: ignores that share of the foe's resistance
# power, rage (below half health), finish (foe below half), opener (foe unhurt), giants (big foes), pack (an ally beside the foe): more damage
# might / ward: allies nearby deal more / take less. tough: takes less
# burn: that share again over a few seconds. splash: to foes beside the target, once an attack. drain: heals by that share
# chill: seconds. weaken / root: seconds, every TRICK seconds. mock: halves the foe's next blow, every TRICK seconds
# mend: heals allies. regen: share of health every round. thorns: share of a blow handed back
# raise: so many of the fallen get up. undying: survives a killing blow. gold: for each foe brought down
# study: trains faster. thrift: trains for less
const Gear = preload("res://scripts/gear.gd")
const TRICK := 6.0
const BIG := 50   # health of the smallest "big" foe, an ogre

# id: [class, name, picture sheet, place on it, effects, text]
const SPECIAL := {
	"red_fury": ["barbarian", "Red Fury", 0, 0, {"rage": 0.8}, "Pain is fuel. Deals {rage}% more damage while below half health."],
	"stonehide": ["barbarian", "Stonehide", 1, 0, {"tough": 0.2}, "Blades glance off. Takes {tough}% less damage from everything."],
	"earthshaker": ["barbarian", "Earthshaker", 1, 5, {"splash": 0.5}, "The first hit of every attack also deals {splash}% of its damage to foes beside the target."],
	"warhorn": ["bard", "Warhorn", 1, 1, {"might": 0.12}, "A call to battle. Allies nearby deal {might}% more damage."],
	"soothsinger": ["bard", "Soothsinger", 0, 1, {"mend": 1}, "A song that closes wounds. Heals the worst hurt ally nearby every few seconds."],
	"heckler": ["bard", "Heckler", 3, 1, {"weaken": 5.0}, "Finds the sore spot. Every 6 seconds a hit makes the foe deal half damage for {weaken} seconds."],
	"mender": ["cleric", "Mender", 0, 2, {"mend": 1, "hp": 0.1}, "Heals the worst hurt ally nearby every few seconds, and has {hp}% more health."],
	"sunpriest": ["cleric", "Sunpriest", 1, 3, {"burn": 0.3}, "Holy light clings. Foes burn for another {burn}% of every hit."],
	"wardkeeper": ["cleric", "Wardkeeper", 1, 2, {"ward": 0.12}, "Old words of safety. Allies nearby take {ward}% less damage."],
	"wildheart": ["druid", "Wildheart", 1, 8, {"regen": 0.02, "hp": 0.15}, "Has {hp}% more health and regrows {regen}% of it every 2 seconds."],
	"thornguard": ["druid", "Thornguard", 2, 1, {"thorns": 0.4, "phys": 0.05}, "Wears living briars. Foes who strike up close take {thorns}% of the blow themselves. +{phys}% physical resistance."],
	"rootcaller": ["druid", "Rootcaller", 0, 3, {"root": 4.0}, "Every 6 seconds a hit calls up roots that hold the foe in place for {root} seconds."],
	"bulwark": ["fighter", "Bulwark", 1, 7, {"phys": 0.1, "tough": 0.1}, "A wall with a sword. +{phys}% physical resistance, and takes {tough}% less damage from everything."],
	"duelist": ["fighter", "Duelist", 0, 4, {"quick": 0.35}, "No wasted motion. Attacks {quick}% faster."],
	"giantsbane": ["fighter", "Giantsbane", 1, 9, {"giants": 0.45}, "Trained on big game. Deals {giants}% more damage to ogres, trolls and anything tougher."],
	"windrunner": ["monk", "Windrunner", 0, 5, {"speed": 0.2, "quick": 0.1}, "Moves {speed}% faster and attacks {quick}% faster."],
	"iron_body": ["monk", "Iron Body", 2, 0, {"tough": 0.2}, "Years of cold water and hot coals. Takes {tough}% less damage."],
	"nerve_strike": ["monk", "Nerve Strike", 1, 11, {"weaken": 5.0}, "Every 6 seconds a hit numbs the foe, who deals half damage for {weaken} seconds."],
	"guardian": ["paladin", "Guardian", 0, 6, {"ward": 0.12}, "Stands where it matters. Allies nearby take {ward}% less damage."],
	"avenger": ["paladin", "Avenger", 2, 2, {"finish": 0.7}, "Ends what others began. Deals {finish}% more damage to foes below half health."],
	"stormblade": ["paladin", "Stormblade", 1, 10, {"splash": 0.5}, "Lightning runs off the blade. The first hit of every attack also deals {splash}% to foes beside the target."],
	"far_shot": ["ranger", "Far Shot", 0, 7, {"range": 2, "hone": 0.25}, "Bows reach {range} steps farther, and every attack ignores {hone}% of the foe's resistance."],
	"trapper": ["ranger", "Trapper", 1, 4, {"root": 4.0}, "Every 6 seconds a hit snares the foe, who cannot move for {root} seconds."],
	"packhunter": ["ranger", "Packhunter", 2, 3, {"pack": 0.4}, "Never hunts alone. Deals {pack}% more damage to a foe with an ally beside it."],
	"nightblade": ["rogue", "Nightblade", 0, 8, {"opener": 0.75}, "Best when unexpected. Deals {opener}% more damage to a foe who is not hurt yet."],
	"poisoner": ["rogue", "Poisoner", 2, 4, {"burn": 0.35}, "Every blade is wet. Venom deals another {burn}% of each hit over time."],
	"cutpurse": ["rogue", "Cutpurse", 2, 5, {"gold": 6, "speed": 0.1}, "Takes {gold} gold from every foe brought down. Moves {speed}% faster."],
	"firebrand": ["sorcerer", "Firebrand", 0, 9, {"burn": 0.3}, "Everything catches fire. Foes burn for another {burn}% of every hit."],
	"wildspark": ["sorcerer", "Wildspark", 2, 6, {"splash": 0.5}, "Magic spills over. The first hit of every attack also deals {splash}% to foes beside the target."],
	"lucky_star": ["sorcerer", "Lucky Star", 2, 7, {"phys": 0.12, "magic": 0.12, "hp": 0.1}, "Harm goes strangely wide. +{phys}% to both resistances and {hp}% more health."],
	"soul_eater": ["warlock", "Soul Eater", 0, 10, {"drain": 0.3}, "Feeds on the fight. Heals by {drain}% of all damage dealt."],
	"gravecaller": ["warlock", "Gravecaller", 3, 2, {"raise": 3}, "Every 8 seconds, up to {raise} who fell nearby get up as skeletons and fight for you for a while."],
	"doomspeaker": ["warlock", "Doomspeaker", 2, 8, {"finish": 0.7}, "Names the hour. Deals {finish}% more damage to foes below half health."],
	"pyromancer": ["wizard", "Pyromancer", 2, 10, {"burn": 0.3}, "Studies one thing only. Foes burn for another {burn}% of every hit."],
	"frost_mage": ["wizard", "Frost Mage", 0, 11, {"chill": 2.5, "power": 0.08}, "Every hit slows the foe for {chill} seconds. Deals {power}% more damage."],
	"warder": ["wizard", "Warder", 2, 9, {"ward": 0.12}, "Keeps a shimmering shield up. Allies nearby take {ward}% less damage."],
}

# id: [name of the bonus, effects, text, picture]
const RACES := {
	"human": ["Quick Study", {"study": 0.25}, "Trains {study}% faster.", "book"],
	"hill": ["Sturdy", {"hp": 0.08, "tenacity": 0.1}, "Has {hp}% more health and +{tenacity}% tenacity.", "stone"],
	"high": ["Sharp Eyes", {"hone": 0.25}, "Every attack ignores {hone}% of the foe's resistance.", "eye"],
	"lightfoot": ["Slippery", {"phys": 0.05, "tenacity": 0.05}, "+{phys}% physical resistance and tenacity.", "shield"],
	"dragonborn": ["Dragon Might", {"power": 0.08}, "Deals {power}% more damage.", "star"],
	"rock": ["Fast Hands", {"quick": 0.08}, "Attacks {quick}% faster.", "star"],
	"half_elf": ["Well Rounded", {"hp": 0.05, "power": 0.05}, "Has {hp}% more health and deals {power}% more damage.", "heart"],
	"half_orc": ["Too Stubborn to Die", {"undying": 0.2}, "Survives a killing blow with {undying}% of full health, once a minute.", "heart"],
	"tiefling": ["Hellfire Skin", {"thorns": 0.2}, "Foes who strike up close take {thorns}% of the blow themselves.", "star"],
}
const ORIGINS := {
	"acolyte": ["Devout", {"regen": 0.01}, "Regains {regen}% of full health every 2 seconds.", "heart"],
	"seeker": ["First Strike", {"opener": 0.25}, "Deals {opener}% more damage to a foe who is not hurt yet.", "eye"],
	"courier": ["Road Legs", {"speed": 0.1}, "Moves {speed}% faster.", "stone"],
	"scribe": ["Well Read", {"thrift": 0.2}, "Training costs {thrift}% less gold.", "book"],
	"trader": ["Finds a Price", {"gold": 3}, "Brings home {gold} gold from every foe brought down.", "star"],
	"busker": ["Distracting", {"mock": 1}, "Every 6 seconds a hit halves the foe's next blow.", "star"],
}


# What a unit trains for most: name, effects, text.
const FOCUS := {
	"balanced": ["Balanced", {"hp": 0.1, "power": 0.1}, "{hp}% more health and {power}% more damage."],
	"tough": ["Tough", {"hp": 0.22, "phys": 0.05, "magic": 0.05}, "{hp}% more health and +{phys}% to both resistances."],
	"deadly": ["Deadly", {"power": 0.22, "hone": 0.15}, "{power}% more damage, and ignores {hone}% of resistance."],
	"swift": ["Swift", {"speed": 0.15, "quick": 0.15}, "Moves {speed}% faster and attacks {quick}% faster."],
}
# What the gear of units from before version 5 does beyond its own damage and armor.
const KIT := {
	"staff": {"range": 1.0}, "knife": {"quick": 0.1}, "sorcerer_kit0": {"range": 1.0}, "sorcerer_kit1": {"quick": 0.1},
	"warlock_kit0": {"range": 1.0}, "warlock_kit1": {"quick": 0.1}, "bard_kit0": {"phys": 0.05}, "bard_kit1": {"range": 1.0},
	"cleric_kit1": {"range": 1.0, "quick": 0.15}, "druid_kit1": {"quick": 0.15}, "barbarian_kit1": {"quick": 0.3},
	"monk_kit1": {"quick": 0.12}, "ranger_kit1": {"quick": 0.25},
}


## Every effect of a unit added up. Units from before focuses existed have none, and nothing from their gear.
static func of(special: String, race: String, origin: String, focus := "", gear = "") -> Dictionary:
	var out := {}
	for part in [FOCUS[focus][1] if FOCUS.has(focus) else {}, Gear.bonus(gear) if gear is Dictionary else (KIT[gear] if FOCUS.has(focus) and KIT.has(gear) else {}), SPECIAL[special][4] if SPECIAL.has(special) else {}, RACES[race][1] if RACES.has(race) else {}, ORIGINS[origin][1] if ORIGINS.has(origin) else {}]:
		for key in part:
			out[key] = out.get(key, 0.0) + part[key]
	return out


static func fill(text: String, effects: Dictionary) -> String:
	var shown := {}
	for key in effects:
		var v: float = effects[key]
		shown[key] = str(roundi(v * 100)) if v < 1.0 else ("%.1f" % v).trim_suffix(".0")
	return text.format(shown)


static func title(special: String) -> String:
	return SPECIAL[special][1] if SPECIAL.has(special) else ""


static func about(special: String) -> String:
	return fill(SPECIAL[special][5], SPECIAL[special][4])


## The bonus of a race or background as {"name", "text", "icon"}.
static func bonus(id: String) -> Dictionary:
	var row: Array = RACES.get(id, ORIGINS.get(id, []))
	return {"name": row[0], "text": fill(row[2], row[1]), "icon": row[3]} if not row.is_empty() else {}


static func for_class(kind: String) -> Array:
	return SPECIAL.keys().filter(func(id): return SPECIAL[id][0] == kind)
