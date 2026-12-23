extends RefCounted

const Rules = preload("res://creator/core/rules.gd")
const FIRST = ["Mira","Kael","Orin","Vey","Nessa","Bryn","Eris","Tarin"]
const LAST = ["Ashford","Vale","Stonebrook","Dusk","Reed","Stormwatch","Calder"]

static func new_id():
	return "hero_" + Crypto.new().generate_random_bytes(10).hex_encode()

static func roll_name():
	return FIRST.pick_random() + " " + LAST.pick_random()

static func roll(rules,category):
	var c = rules.c
	var all = category == "all"
	for key in ["race","background","class","specialty","gear"]:
		if all or category == key:
			c[key] = rules.options(key,c).pick_random().id
	if all or category == "scores":
		c.scores.shuffle()
	rules.settle(c)
	if all or category=="attacks":
		for step in rules.unit.unlocked(c):
			rules.unit.assign(c,step,step.pool.pick_random().id)
	if all or category == "points":
		c.increases = []
		while c.increases.size()<rules.point_budget(c):
			var open = rules.pack.attributes.filter(func(key): return rules.allocations(with_point(c,key)).size()>c.increases.size())
			if open.is_empty():
				break
			c.increases.append(open.pick_random())
	if all or category == "name":
		c.name = roll_name()

static func with_point(c,key):
	var trial = c.duplicate()
	trial.increases = c.increases + [key]
	return trial

# status: "complete" once Save unit was pressed, "draft" when only kept on leaving.
static func make(rules,id,status):
	var c = rules.c
	rules.settle(c)
	return {"schema":1,"ruleset":rules.pack.id,"version":rules.pack.version,"id":id,
		"choices":c.duplicate(true),"name":c.name.strip_edges() if c.name.strip_edges() else "Unnamed unit",
		"status":status,"modified":int(Time.get_unix_time_from_system()),
		"mode":"rts","progression":rules.unit.schedule(c),"primary_attack":rules.unit.current(c)}

## The rules with a saved unit's choices in them, or null when it cannot be read.
static func restore(record,pack):
	if pack.is_empty() or record.get("schema") != 1 or record.get("mode") != "rts":
		return null
	var rules = Rules.new(pack)
	if not rules.compatible(record):
		return null
	for key in Rules.KEYS:
		if record.choices.has(key):
			rules.c[key] = record.choices[key].duplicate(true) if record.choices[key] is Array or record.choices[key] is Dictionary else record.choices[key]
	rules.c.level = int(rules.c.level)
	rules.c.scores = rules.c.scores.map(func(n):return int(n))
	rules.settle(rules.c)
	return rules

static func sections(rules):
	var c = rules.c
	var r = rules.calculate(c)
	var job = rules.items[c["class"]]
	var special = rules.specialty(c.specialty)
	var gear = rules.items[c.gear]
	var groups = {}
	groups.Profile = ["Level %d · %s · %s · %s" % [c.level,rules.items[c.race].name,job.name,special.name],
		"Health %d   ·   Armor %d   ·   Speed %s" % [r.shown.HP,r.shown.AC,r.shown.Speed],
		"Damage %d   ·   To hit %s" % [r.shown.Damage,r.shown["To hit"]]]
	var id = rules.unit.current(c)
	if id:
		groups.Profile.append("Primary attack · " + rules.unit.attacks[id].name)
	groups.Specialty = [special.name + " · " + special.detail]
	groups.Traits = []
	for key in ["race","background","class"]:
		var entry = rules.items[c[key]]
		for one in rules.traits(entry):
			groups.Traits.append("%s · %s · %s" % [entry.name,one.name,one.text])
	groups.Equipment = [gear.name + " · " + gear.detail]
	if rules.unit.tiers[job.id].size():
		groups.Attacks = rules.unit.lines(c)
	return groups
