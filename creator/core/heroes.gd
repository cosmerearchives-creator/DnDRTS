extends RefCounted

const Rules = preload("res://creator/core/five.gd")
const BIO = ["name","alignment","personality","ideals","bonds","flaws","story","appearance"]
const ALIGNMENTS = ["Lawful good","Neutral good","Chaotic good","Lawful neutral","True neutral","Chaotic neutral","Lawful evil","Neutral evil","Chaotic evil"]
const PROMPTS = {
	"personality":["I make a map of every place I visit.","I always offer the first share of a meal.","I collect songs in languages I barely speak."],
	"ideals":["A promise is worth more than gold.","Knowledge belongs to everyone.","No one should face the dark alone."],
	"bonds":["I owe my life to a retired ferryman.","I guard the last key to my old home.","My sister still waits for word from me."],
	"flaws":["I take every dare personally.","I hide my mistakes until they catch up with me.","I assume a stranger knows more than they admit."],
	"story":["A letter arrived bearing my own seal. I have never written it.","The river uncovered a road that vanished three centuries ago. My family crest is carved into its first stone.","I left home carrying a broken compass. At dusk it points to a different star."]
}

static func new_id():
	return "hero_" + Crypto.new().generate_random_bytes(10).hex_encode()

static func roll_text(key):
	if key == "name":
		return ["Mira","Kael","Orin","Vey","Nessa","Bryn","Eris","Tarin"].pick_random() + " " + ["Ashford","Vale","Stonebrook","Dusk","Reed","Stormwatch","Calder"].pick_random()
	if key == "alignment":
		return ALIGNMENTS.pick_random()
	return PROMPTS[key].pick_random()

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
	if all or category == "skills":
		var skills = rules.skills_for(c)
		skills.shuffle()
		c.skills = skills.slice(0,rules.skill_count(c))
	if rules.unit and (all or category=="attacks"):
		for step in rules.unit.unlocked(c):
			rules.unit.assign(c,step,step.pool.pick_random().id)
	elif not rules.unit and (all or category == "spells") and rules.casting(c):
		var cantrips = rules.options("spell",c).filter(func(e):return e.tier == 0)
		var book = rules.book(c.level)
		cantrips.shuffle()
		book.shuffle()
		c.cantrips = cantrips.slice(0,rules.cantrip_count(c)).map(func(e):return e.id)
		c.prepared = book.slice(0,rules.calculate(c).stats.Prepared).map(func(e):return e.id)
	if all or category == "choices":
		c.picks = {}
		for group in rules.pack.get("choices",[]):
			if group.id=="style" or group not in rules.groups(c):
				continue
			var pool = rules.choice_ids(c,group).filter(func(id):return rules.choice_block(c,group,id).is_empty())
			pool.shuffle()
			c.picks[group.id] = pool.slice(0,rules.quota(c,group))
	if all or category == "identity":
		for key in BIO:
			if key != "appearance":
				c[key] = roll_text(key)

static func make(rules,id,status):
	var c = rules.c
	var record = {"schema":1,"ruleset":rules.pack.id,"version":rules.pack.version,"id":id,
		"choices":c.duplicate(true),"name":c.name.strip_edges() if c.name.strip_edges() else "Unnamed draft",
		"tags":rules.tag_ids(c),"status":status,"modified":int(Time.get_unix_time_from_system())}

	if rules.unit:
		record.mode = "rts"
		record.progression = rules.unit.schedule(c)
		record.primary_attack = rules.unit.current(c)
		if not rules.calculate(c).issues.is_empty():
			record.status = "draft"
	return record

static func restore(record,pack):
	if pack.is_empty() or record.get("schema") != 1 or record.get("ruleset") != pack.id:
		return null
	if record.get("mode","character") not in ["character","rts"]:
		return null
	var rules = Rules.new(pack,record.get("mode")=="rts")
	if not rules.compatible(record):
		return null
	var c = record.choices
	for key in BIO:
		if c.get(key,"").length() > 12000:
			return null
	if c.skills.size() > 4 or c.cantrips.size() > 6:
		return null
	rules.c = c.duplicate(true)
	rules.c.level = int(c.level)
	rules.c.scores = c.scores.map(func(n):return int(n))
	return rules

static func decode(raw,pack):
	if raw.length() > 300000:
		return {}
	var parser = JSON.new()
	if parser.parse(raw) != OK or not parser.data is Dictionary:
		return {}
	var rules = restore(parser.data,pack)
	if not rules:
		return {}
	var complete = parser.data.get("status") == "complete" and rules.calculate(rules.c).issues.is_empty()
	return make(rules,new_id(),"complete" if complete else "draft")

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
		"Passive perception %d   ·   Carry %d lb" % [s.Passive,s.Capacity],
		"Languages · " + ", ".join(rules.languages(c))]
	groups["Attributes"] = []
	for key in rules.pack.attributes:
		groups.Attributes.append("%s   %d (%+d)     Save %+d%s" % [key,s[key],r.mods[key],s[key+" save"],"  •" if s[key+" save"]!=r.mods[key] else ""])
	groups.Skills = []
	for key in rules.pack.skills:
		groups.Skills.append("%s  %+d   ·   %s" % [key,s[key],r.sources[key]])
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
	if rules.unit:
		var id = rules.unit.current(c)
		if id:
			groups.Profile.append("Primary attack · " + rules.unit.attacks[id].name)
		groups.Attacks = rules.unit.lines(c)
		if groups.Attacks.is_empty():
			groups.erase("Attacks")
	elif rules.casting(c):
		groups.Spells = ["Attack %+d   ·   Save DC %d" % [s["Spell attack"],s["Save DC"]],"Slots by tier · " + str(job.slots[c.level-1])]
		for key in ["cantrips","prepared"]:
			if key == "cantrips" and not rules.cantrip_count(c):
				continue
			groups.Spells.append(("Cantrips" if key=="cantrips" else rules.spell_label(c)) + " · " + ", ".join(c[key].map(func(id):return rules.items[id].name)))
		if job.id == "wizard":
			groups.Spells.append("Spellbook · " + ", ".join(rules.book(c.level).map(func(entry):return entry.name)))
	groups.Story = []
	for key in BIO.slice(1):
		if c.get(key,"").strip_edges():
			groups.Story.append(key.capitalize() + " · " + c[key])
	return groups

static func printable(rules,html):
	var title = rules.c.name if rules.c.name else "Unnamed hero"
	var output = title + "\n"
	if html:
		output = "<!doctype html><meta charset='utf-8'><title>" + title.xml_escape() + "</title><style>body{font:11pt Georgia,serif;max-width:800px;margin:auto;padding:1em;overflow-wrap:anywhere}section{break-inside:avoid}h2{font-size:14pt;border-bottom:1px solid #98753e}p{white-space:pre-wrap;margin:.35em 0}@media print{button{display:none}main{columns:2;column-gap:2em}}</style><button onclick='window.print()'>Print</button><h1>" + title.xml_escape() + "</h1><main>"
	var groups = sections(rules)
	for key in groups:
		if groups[key].is_empty():
			continue
		output += "<section><h2>" + key + "</h2>" if html else "\n" + key.to_upper() + "\n"
		for line in groups[key]:
			output += "<p>" + line.xml_escape() + "</p>" if html else line + "\n"
		if html:
			output += "</section>"
	return output + ("</main>" if html else "")
