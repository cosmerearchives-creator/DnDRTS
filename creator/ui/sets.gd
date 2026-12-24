extends RefCounted

const Gear = preload("res://scripts/gear.gd")

# Each row stores the image, sole, crop boundaries, neck centers and hand locations.
const ART = {
	"clothed":[preload("res://creator/ui/clothed.png"),984,[0,380,737,1166,1536],[193,569,960,1344],[30,57,30,57],[42,429,802,1207],442],
	"light":[preload("res://creator/ui/light.png"),982,[0,385,740,1155,1536],[188,564,944,1342],[60,95,55,95],[45,426,788,1197],488],
	"medium":[preload("res://creator/ui/medium.png"),962,[0,389,746,1164,1536],[192,572,960,1344],[38,60,38,60],[44,429,795,1197],452],
	"heavy":[preload("res://creator/ui/heavy.png"),949,[0,398,753,1166,1536],[196,578,962,1348],[40,65,40,65],[45,436,800,1200],435]
}
const CAP = {"barbarian":2,"bard":1,"cleric":3,"druid":1,"fighter":3,"monk":0,"paladin":3,"ranger":2,"rogue":1,"sorcerer":0,"warlock":1,"wizard":0}
const SHAPES = {"hill":Vector2(1.15,0.75),"rock":Vector2(0.88,0.71),"lightfoot":Vector2(0.83,0.69),"dragonborn":Vector2(1.12,1.0),"half_orc":Vector2(1.1,1.0)}
const KIN = preload("res://creator/ui/kin.png")
const FACES = [
	[Rect2(0,0,562,724),Vector2(266,555)],
	[Rect2(580,0,551,724),Vector2(842,550)],
	[Rect2(1136,0,496,724),Vector2(1370,546)],
	[Rect2(1635,0,537,724),Vector2(1900,528)]
]
# Grip in the inventory atlas, draw scale and angle.
const GRIPS = {
	"barbarian":[150,346,1.48,-0.15],"bard":[385,66,1.37,0.16],
	"cleric":[647,390,1.12,-0.21],"druid":[900,285,2.36,-0.14],
	"fighter":[1152,63,1.52,0.16],"monk":[1409,262,2.55,-0.14],
	"paladin":[131,588,1.57,0.12],"ranger":[346,755,1.96,0.03],
	"rogue":[642,622,0.92,0.28],"sorcerer":[891,821,1.14,-0.22],
	"warlock":[1150,700,0.98,0.1],"wizard":[1408,799,2.52,-0.12]
}

# The painted weapon that goes with a shape from gear.gd. Shapes without one are not drawn on the figure.
const PAINTED = {"axe":"barbarian","greataxe":"barbarian","sword":"fighter","greatsword":"paladin","mace":"cleric","staff":"monk","gemstaff":"wizard",
	"wand":"sorcerer","bow":"ranger","knife":"rogue"}

static func painting(c):
	var main = c.gear.main if c.get("gear") is Dictionary else ""
	if main=="rapier":
		return "bard"
	return PAINTED.get(Gear.ITEMS[main][3],"") if Gear.ITEMS.has(main) else ""

static func arm(sprite,job,anchor,scale_factor):
	var grip = GRIPS[job]
	var origin = Vector2(floor(grip[0]/256.0)*256,floor(grip[1]/512.0)*512)
	sprite.region_rect = Rect2(origin+Vector2(4,4),Vector2(248,504))
	sprite.offset = sprite.region_rect.position - Vector2(grip[0],grip[1])
	sprite.position = anchor
	sprite.rotation = grip[3]
	sprite.scale = Vector2.ONE*grip[2]*scale_factor
