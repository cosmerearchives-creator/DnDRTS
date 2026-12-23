extends RefCounted

# Index class-specific primary attacks by the first level of each spell tier.
var tiers := {}
var attacks := {}

func _init(pack,items):
	var catalog = pack.unit_attacks
	for id in catalog.spells:
		attacks[id] = items[id]
	for entry in catalog.unit_only:
		attacks[entry.id] = entry
	for job in pack.entries:
		if job.kind != "class":
			continue
		var steps = []
		tiers[job.id] = steps
		var slots = job.get("slots",[])
		for i in slots.size():
			var tier = slots[i].size()
			if tier <= steps.size():
				continue
			var pool = attacks.values().filter(func(a): return job.id in a.classes and a.tier==tier)
			steps.append({"level":i+1,"tier":tier,"pool":pool})

func unlocked(c):
	return tiers[c["class"]].filter(func(step): return step.level<=c.level)

func selected(c,step):
	return c.attacks.get(c["class"],{}).get(str(step.level),"")

func assign(c,step,id):
	var job = c["class"]
	if step not in unlocked(c) or attacks.get(id) not in step.pool:
		return
	if not c.attacks.has(job):
		c.attacks[job] = {}
	c.attacks[job][str(step.level)] = id

func valid(c):
	if not c.get("attacks") is Dictionary or not c.cantrips.is_empty() or not c.prepared.is_empty():
		return false
	for job in c.attacks:
		var picks = c.attacks[job]
		if not tiers.has(job) or not picks is Dictionary:
			return false
		for key in picks:
			var id = picks[key]
			if not id is String or not tiers[job].any(func(step): return str(step.level)==key and attacks.get(id) in step.pool):
				return false
	return true

func schedule(c):
	var result = []
	for step in unlocked(c):
		var id = selected(c,step)
		if id:
			result.append({"level":step.level,"tier":step.tier,"attack":id})
	return result

func current(c):
	var rows = schedule(c)
	return rows.back().attack if rows.size() else ""

func lines(c):
	var rows = []
	for step in unlocked(c):
		var id = selected(c,step)
		rows.append("Level %d   ·   %s" % [step.level,attacks[id].name if id else "Choose attack"])
	return rows

func issues(c):
	var result = []
	if c.level<20:
		result.append("Reach level 20 to finish this unit.")
	var missing = unlocked(c).filter(func(step):return not selected(c,step))
	if missing.size():
		result.append("Choose primary attacks for levels " + ", ".join(missing.map(func(step):return str(step.level))) + ".")
	return result
