extends RefCounted
## Every map is one row. Lakes, gold, lights and camps stay where they are; trees and rocks change every game.
##
## home, lair: your hall and the warchief's. homes: the halls of rivals. outpost: a goblin camp, on maps that have one. starts: the hour of day when the match begins.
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
	# For you and up to two rivals, with the warchief in the middle: one third, turned three times, so that nobody has it better.
	"ring": {
		"name": "The Ring", "size": 160, "starts": 8.0,
		"home": Vector2i(26, 109), "homes": [Vector2i(132, 109), Vector2i(79, 18)], "lair": Vector2i(78, 78),
		"borders": 11,
		"lands": [[32, 108, 0], [128, 108, 0], [80, 150, 0], [80, 25, 2], [30, 20, 2], [130, 20, 2], [80, 80, 1]],
		"lakes": [[53, 108, 5], [47, 61, 5], [25, 48, 4], [118, 89, 5], [80, 118, 5], [80, 144, 4], [69, 43, 5], [113, 61, 5], [135, 48, 4]],
		"gold": [[80, 95, 3], [67, 72, 3], [93, 72, 3], [18, 101, 4], [35, 122, 3], [40, 86, 4], [59, 68, 3], [35, 54, 4], [129, 123, 4], [139, 98, 3], [105, 112, 4], [80, 104, 3], [80, 132, 4], [93, 16, 4], [66, 20, 3], [95, 42, 4], [101, 68, 3], [125, 54, 4]],
		"lights": [[36, 101, "fireflies"], [46, 49, "fireflies"], [36, 66, "fireflies"], [57, 93, "lava"], [50, 73, "torch"], [120, 107, "fireflies"], [70, 125, "fireflies"], [90, 125, "fireflies"], [103, 93, "lava"], [89, 110, "torch"], [84, 32, "crystals"], [124, 66, "crystals"], [114, 49, "crystals"], [80, 54, "lava"], [101, 57, "torch"]],
	},
	# A sea in the middle with everyone around it, an arm of it reaching toward each hall.
	"sunken": {
		"name": "The Sunken Sea", "size": 144, "starts": 8.0, "sea": true,
		"home": Vector2i(43, 100), "homes": [Vector2i(100, 100), Vector2i(43, 43)], "lair": Vector2i(106, 37),
		"borders": 11,
		"lands": [[30, 112, 0], [112, 112, 0], [24, 72, 0], [72, 130, 0], [32, 30, 2], [72, 16, 2], [114, 30, 1], [126, 70, 1]],
		"lakes": [[72, 72, 29], [53, 91, 8], [91, 91, 8], [53, 53, 8], [91, 53, 8], [72, 46, 9], [46, 72, 8], [99, 72, 8], [72, 98, 9], [96, 48, 7]],
		"gold": [[34, 110, 4], [28, 98, 3], [52, 116, 4], [110, 110, 4], [116, 98, 3], [92, 116, 4], [34, 34, 4], [28, 46, 3], [52, 28, 4], [116, 30, 4], [120, 46, 3], [98, 22, 4],
			[72, 118, 4], [72, 26, 4], [22, 72, 4], [122, 72, 4]],
		"lights": [[38, 92, "fireflies"], [106, 92, "fireflies"], [38, 52, "fireflies"], [112, 50, "lava"], [72, 112, "torch"], [72, 30, "crystals"], [28, 72, "torch"], [116, 72, "lava"]],
	},
}

# What gives light on the map. r: how far it shows the land to whoever has found it. wide: how much ground it takes up, 0 for none.
const LIGHTS := {
	"fireflies": {"r": 6.0, "wide": 0, "colour": Color("d6ff6a")},
	"lava": {"r": 6.5, "wide": 2, "colour": Color("ff6a1c")},
	"crystals": {"r": 6.0, "wide": 1, "colour": Color("6fc8ff")},
	"torch": {"r": 5.5, "wide": 1, "colour": Color("ff9a42")},
}
