extends "res://tests/run.gd"
## Numbers for the Runeforged: rockets against archers, and machines against troops of the same price.
const FOES := {"crown": ["man_at_arms", "longbowman", "templar"], "horde": ["skirmisher", "kobold"], "ember": ["soulblade", "cultist"]}

func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for who in [["ranger", 5]] if "rockets" in only else []:
		for n in [1, 2, 3, 4, 5, 6]:
			var stopped := 0
			for sd in 6:
				var a := a_battery("giant", 12.0)
				var s = a[0]
				s.rng.seed = sd
				for i in n:
					s.add_unit(who[0], who[1], 1, Vector2(31, 28 + i)).guard = true
				run(s, 6.0, func(): return s.units.any(func(u): return u.rocket))
				var r = s.units.filter(func(u): return u.rocket)[0]
				run(s, 9.0, func(): return not r.alive)
				stopped += 1 if r.hp <= 0 else 0
			print("%d %s of level 5 stop %d of 6 rockets" % [n, who[0], stopped])
	# A mixed army of either side for 6000 gold, from 16 cells apart. "screen" has rifles and rhinos in front.
	var mixes := {"guns only": {"cannon": 6}, "screen": {"cannon": 2, "rhino": 2, "rifleman": 9, "skyeye": 1, "mechanist": 1}, "rifles": {"rifleman": 20, "tinker": 5}, "air": {"marauder": 2, "falcon": 4}, "yardstick": {"man_at_arms": 8, "longbowman": 5, "priest": 3}, "spiders": {"spider": 2, "rhino": 1, "rifleman": 7}}
	for mix in mixes:
		if not mix in only:
			continue
		for id in FOES:
			var left := [0.0, 0.0]
			var price := 0
			for sd in 3:
				price = 0
				var s = arena()
				s.rng.seed = sd
				var sides := [[], []]
				var mine := Realms.people(Realms.ALL["crown" if mix == "yardstick" else "rune"])
				for kind in mixes[mix]:
					for i in mixes[mix][kind]:
						var row: int = sides[0].size()
						var back: float = {"rhino": 27, "man_at_arms": 27, "rifleman": 25, "mechanist": 25, "tinker": 24}.get(kind, 21)
						var u = s.add_unit("commoner" if mine.has(kind) else kind, 0, 0, Vector2(back - row % 2, 24 + row % 12))
						if mine.has(kind):
							s._enlist(u, mine[kind], 5)
						sides[0].append(u)
						price += worth(mine[kind]) if mine.has(kind) else Data.BEASTS[kind].cost
				var folk := Realms.people(Realms.ALL[id])
				var gold := price
				var k := 0
				while gold > 300:
					var who: String = folk.keys()[[0, 1, 0, 2][k % 4]]
					gold -= worth(folk[who])
					for one in folk[who].get("count", 1):
						var u = s.add_unit("commoner", 0, 1, Vector2(40 + floori(k / 12.0), 24 + k % 12))
						s._enlist(u, folk[who], 5)
						sides[1].append(u)
					k += 1
				if not "hold" in only:
					s.order_move(sides[0], Vector2(34, 30), true)
				s.order_move(sides[1], Vector2(24, 30), true)
				run(s, 75.0, func(): return sides.any(func(side): return side.all(func(u): return not u.alive)))
				for t in 2:
					left[t] += sides[t].reduce(func(n, u): return n + float(maxi(0, u.hp)) / u.max_hp, 0.0) / sides[t].size() * 100.0 / 3.0
			print("%s against %s for %d gold: %d%% and %d%% left" % [mix, id, price, left[0], left[1]])
	quit()


## What somebody of level 5 has cost, lessons included.
func worth(p: Dictionary) -> int:
	return p.cost + range(p.get("starts", 1) + 1, 6).reduce(func(sum, l): return sum + roundi(Data.train_cost(l) * (1.0 - p.perks.get("thrift", 0.0))), 0) * p.get("count", 1)
