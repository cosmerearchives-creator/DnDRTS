extends RefCounted

const Rules = preload("res://creator/core/five.gd")
const FIRST = ["Mira","Kael","Orin","Vey","Nessa","Bryn","Eris","Tarin"]
const LAST = ["Ashford","Vale","Stonebrook","Dusk","Reed","Stormwatch","Calder"]

static func new_id():
	return "hero_" + Crypto.new().generate_random_bytes(10).hex_encode()

static func roll_name():
	return FIRST.pick_random() + " " + LAST.pick_random()

static func roll(rules,category):
	var c = rules.c
	var all = category == "all"
	for key in ["race","background","class","subclass","style","gear"]:
		if all or category == key:
			var pool = rules.options(key,c)
			if pool.size():
				c[key] = pool.pick_random().id
	if all or category == "scores":
		c.scores.shuffle()
	rules.settle_skills(c)
	if all or category=="attacks":
		for step in rules.unit.unlocked(c):
			rules.unit.assign(c,step,step.pool.pick_random().id)
	if all or category == "choices":
		c.picks = {}
		for group in rules.pack.get("choices",[]):
			if group.id=="style" or group not in rules.groups(c):
				continue
			var pool = rules.choice_ids(c,group).filter(func(id):return rules.choice_block(c,group,id).is_empty())
			pool.shuffle()
			c.picks[group.id] = pool.slice(0,rules.quota(c,group))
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
	var record = {"schema":1,"ruleset":rules.pack.id,"version":rules.pack.version,"id":id,
		"choices":c.duplicate(true),"name":c.name.strip_edges() if c.name.strip_edges() else "Unnamed unit",
		"tags":rules.tag_ids(c),"status":status,"modified":int(Time.get_unix_time_from_system()),
		"mode":"rts","progression":rules.unit.schedule(c),"primary_attack":rules.unit.current(c)}
	return record

static func restore(record,pack):
	if pack.is_empty() or record.get("schema") != 1 or record.get("ruleset") != pack.id:
		return null
	if record.get("mode") != "rts":
		return null
	var rules = Rules.new(pack)
	if not rules.compatible(record):
		return null
	var c = record.choices
	if c.name.length() > 12000 or c.skills.size() > 4:
		return null
	rules.c = c.duplicate(true)
	rules.c.level = int(c.level)
	rules.c.scores = c.scores.map(func(n):return int(n))
	return rules

static func sections(rules):
	var c = rules.c
	var r = rules.calculate(c)
	var s = r.stats
	var job = rules.items[c["class"]]
	var race = rules.items[c.race]
	var origin = rules.items[c.background]
	var current = rules.active_path(c)
	var job_name = job.name + (" (%s)" % current.name if current.size() else "")
	var groups = {}
	groups["Profile"] = ["Level %d · %s · %s · %s" % [c.level,race.name,job_name,origin.name],
		"HP %d   ·   AC %d   ·   Speed %d ft" % [s.HP,s.AC,s.Speed],
		"Initiative %+d   ·   Proficiency %+d" % [s.Initiative,s.Proficiency],
		"Passive perception %d   ·   Carry %d lb" % [s.Passive,s.Capacity]]
	groups["Attributes"] = []
	for key in rules.pack.attributes:
		groups.Attributes.append("%s   %d (%+d)     Save %+d%s" % [key,s[key],r.mods[key],s[key+" save"],"  •" if s[key+" save"]!=r.mods[key] else ""])
	groups.Traits = [race.name + " · " + race.detail,origin.name + " · " + origin.detail] + r.features
	groups["Path & feats"] = rules.choice_lines(c)
	groups.Tags = ["  •  ".join(rules.tag_names(c))]
	groups.Training = [job.training]
	if race.has("training"):
		groups.Training.append(race.training)
	groups.Equipment = ["Select compatible gear."]
	if s.has("Attack"):
		var gear = rules.items[c.gear]
		groups.Equipment = [gear.name,"Attack %+d   ·   %s" % [s.Attack,r.damage],gear.detail]
	var id = rules.unit.current(c)
	if id:
		groups.Profile.append("Primary attack · " + rules.unit.attacks[id].name)
	if rules.unit.tiers[job.id].size():
		groups.Attacks = rules.unit.lines(c)
	return groups
