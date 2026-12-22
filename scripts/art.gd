extends RefCounted
## Made by tools/make_atlas.py. Do not edit by hand.

const ATLAS = preload("res://art/atlas.png")
const SCALE := 0.333333

# name: [region in the atlas, point that sits on the map position]
const SPRITES := {
	"hall": [Rect2(0, 0, 600, 420), Vector2(300, 270)],
	"refinery": [Rect2(600, 0, 600, 420), Vector2(300, 270)],
	"stronghold": [Rect2(1200, 0, 600, 420), Vector2(300, 282)],
	"well": [Rect2(0, 420, 410, 340), Vector2(205, 230)],
	"barracks": [Rect2(410, 420, 410, 340), Vector2(205, 230)],
	"shrine": [Rect2(820, 420, 410, 340), Vector2(205, 230)],
	"hut": [Rect2(1230, 420, 410, 340), Vector2(205, 230)],
	"tower": [Rect2(1640, 420, 220, 340), Vector2(110, 280)],
	"warlock": [Rect2(0, 760, 160, 160), Vector2(80, 130)],
	"fighter": [Rect2(160, 760, 160, 160), Vector2(80, 130)],
	"commoner": [Rect2(320, 760, 160, 160), Vector2(80, 130)],
	"goblin": [Rect2(480, 760, 160, 160), Vector2(80, 130)],
	"orc": [Rect2(640, 760, 160, 160), Vector2(80, 130)],
	"ogre": [Rect2(800, 760, 240, 220), Vector2(120, 180)],
	"wagon": [Rect2(1040, 760, 220, 160), Vector2(110, 130)],
	"wagon_full": [Rect2(1260, 760, 220, 160), Vector2(110, 130)],
	"tree0": [Rect2(0, 980, 200, 260), Vector2(100, 226)],
	"tree1": [Rect2(200, 980, 200, 260), Vector2(100, 226)],
	"rock0": [Rect2(400, 980, 240, 200), Vector2(120, 142)],
	"rock1": [Rect2(640, 980, 240, 200), Vector2(120, 142)],
	"gold0": [Rect2(880, 980, 200, 130), Vector2(100, 80)],
	"gold1": [Rect2(1080, 980, 200, 130), Vector2(100, 80)],
	"gold2": [Rect2(1280, 980, 200, 130), Vector2(100, 80)],
	"glow": [Rect2(1500, 780, 256, 256), Vector2(128, 128)],
}
