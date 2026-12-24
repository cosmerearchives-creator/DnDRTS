extends RefCounted
## Every map is one row. Lakes, gold, lights and camps stay where they are; trees and rocks change every game.
##
## home, lair: your hall and the warchief's. outpost: a goblin camp. starts: the hour of day when the match begins.
## lands: centres of each kind of land: x, y, 0 forest / 1 dead / 2 snow. borders: what the edges between them look like.
## lakes, gold: x, y, how wide. lights: x, y, what shines there; see LIGHTS.

const ALL := {
	"three_lands": {
		"name": "The Three Lands", "size": 128, "starts": 8.0,
		"home": Vector2i(14, 108), "lair": Vector2i(110, 14), "outpost": Vector2i(44, 36),
		"borders": 11,
		"lands": [[18, 104, 0], [58, 100, 0], [92, 96, 0], [116, 118, 0], [108, 18, 1], [94, 48, 1], [120, 60, 1], [24, 30, 2], [54, 28, 2], [26, 58, 2]],
		"lakes": [[38, 90, 6], [66, 78, 7], [73, 73, 5], [29, 52, 5], [93, 60, 6], [100, 112, 6], [60, 17, 5], [118, 72, 4]],
		"gold": [[24, 102, 4], [13, 94, 3], [52, 108, 4], [40, 70, 4], [84, 92, 4], [64, 56, 4], [50, 28, 4], [22, 28, 4], [104, 44, 4], [84, 20, 4], [114, 100, 4], [98, 7, 4], [119, 27, 3]],
		"lights": [[36, 106, "fireflies"], [52, 92, "fireflies"], [74, 100, "fireflies"], [98, 96, "fireflies"], [84, 116, "fireflies"],
			[92, 32, "lava"], [114, 42, "lava"], [96, 18, "lava"], [108, 60, "lava"],
			[34, 20, "crystals"], [58, 38, "crystals"], [16, 46, "crystals"], [22, 68, "crystals"],
			[56, 70, "torch"], [78, 62, "torch"], [72, 44, "torch"], [82, 80, "torch"]],
	},
}

# What gives light on the map. r: how far it shows the land to whoever has found it. wide: how much ground it takes up, 0 for none.
const LIGHTS := {
	"fireflies": {"r": 6.0, "wide": 0, "colour": Color("d6ff6a")},
	"lava": {"r": 6.5, "wide": 2, "colour": Color("ff6a1c")},
	"crystals": {"r": 6.0, "wide": 1, "colour": Color("6fc8ff")},
	"torch": {"r": 5.5, "wide": 1, "colour": Color("ff9a42")},
}
