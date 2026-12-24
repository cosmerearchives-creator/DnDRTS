extends Control

const PARTS = preload("res://creator/ui/parts.png")
const HALL = preload("res://creator/ui/hall.png")
const DYE = preload("res://creator/ui/dye.gdshader")
# Atlas rectangles and pivots measured from the neck joint in source pixels.
const HEADS = {
	"crop":[Rect2(20,42,265,263),Vector2(171,274)],
	"bun":[Rect2(311,1,291,320),Vector2(456,271)],
	"swept":[Rect2(616,14,295,289),Vector2(791,270)],
	"braid":[Rect2(941,25,289,329),Vector2(1086,226)]
}
const STANDARD = preload("res://creator/ui/standard.png")
const Sets = preload("res://creator/ui/sets.gd")
const STANDARD_FEATURES = {"hill":"plain","rock":"ears","lightfoot":"plain","dragonborn":"plain","half_orc":"plain","human":"plain","high":"ears","half_elf":"ears","tiefling":"horns"}
const BODIES = preload("res://creator/ui/bodies.png")
# Atlas bounds, neck origin and sole line for each shared fit.
const FITS = {
	"practical_m":[Rect2(0,175,316,875),Vector2(159,198),1037],
	"practical_f":[Rect2(318,210,289,840),Vector2(468,230),1037],
	"fantasy_m":[Rect2(608,172,356,878),Vector2(785,194),1037],
	"fantasy_f":[Rect2(965,210,296,840),Vector2(1111,230),1037]
}
const GARMENT_FIT = {"phoenix":"fantasy_f","ranger":"practical_f"}
const BASE = FITS.practical_f
const LAYERS = {"clothed":"Clothed","light":"Light","medium":"Medium","heavy":"Heavy","base":"Base layer","ranger":"Leather","phoenix":"Phoenix Plate"}
const CLASS_FITS = {"phoenix":["paladin"],"ranger":["fighter","rogue","bard","ranger","barbarian","cleric","druid","paladin","warlock"]}

static func allowed(suit,job):
	if suit in Sets.ART:
		return Sets.ART.keys().find(suit)<=Sets.CAP.get(job,0)
	return not CLASS_FITS.has(suit) or job in CLASS_FITS[suit]

const SUITS = {"clothed":BASE,"light":BASE,"medium":BASE,"heavy":BASE,
	"phoenix":BASE,
	"base":BASE,"ranger":BASE,
	"knight":[Rect2(3,382,391,833),Vector2(197,424),1196],
	"mystic":[Rect2(395,383,400,831),Vector2(598,424),1196],
	"warden":[Rect2(796,371,450,840),Vector2(1026,414),1192]
}
const COLORS = {"copper":"db6430","gold":"f3c46a","raven":"3a3445","frost":"eee8dc","tide":"159eae","wine":"c81f36","pine":"209569","iris":"8758c9","royal":"346ad4"}
const SKINS = {"warm":"ffffff","bronze":"c88b69","deep":"815449","fair":"ffe3d2"}
const FIELDS = {"fit":FITS,"head":HEADS,"suit":SUITS,"hair":COLORS,"cloth":COLORS,"skin":SKINS}
var weapon = Sprite2D.new()
var phoenix = Sprite2D.new()
var tunic = Sprite2D.new()
var features = [Sprite2D.new(),Sprite2D.new()]
var rig = Skeleton2D.new()
var body = Sprite2D.new()
var head = Sprite2D.new()
var height_limit := 0.0
var dwarf := false
var full_height := 1000.0
var bust := false
var look := {}

static func resolve(c):
	var hill = c.race == "hill"
	var mage = c["class"] == "wizard"
	var data = {"fit":"practical_m" if hill else "practical_f","head":"braid" if hill else "bun","suit":Sets.ART.keys()[Sets.CAP.get(c["class"],0)],
		"hair":"copper","cloth":"royal" if mage else "wine","skin":"warm"}
	var saved = c.get("look",{})
	if saved is Dictionary:
		for key in FIELDS:
			if saved.get(key) is String and FIELDS[key].has(saved[key]):
				data[key] = saved[key]
	if data.suit in GARMENT_FIT:
		data.fit = GARMENT_FIT[data.suit]
	if data.fit.ends_with("_m") and data.suit in LAYERS and not (saved is Dictionary and HEADS.has(saved.get("head"))):
		data.head = "braid" if hill else "swept"
	if data.suit in LAYERS and not STANDARD_FEATURES.has(c.race):
		data.suit = "warden" if hill else "knight"
	if not allowed(data.suit,c["class"]):
		data.suit = Sets.ART.keys()[Sets.CAP.get(c["class"],0)]
	return data

func joint(parent,title,part):
	var bone = Bone2D.new()
	bone.name = title
	bone.set_autocalculate_length_and_angle(false)
	bone.length = 60
	bone.rest = Transform2D.IDENTITY
	parent.add_child(bone)
	bone.add_child(part)
	part.texture = PARTS
	part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	part.region_enabled = true
	part.centered = false
	part.material = ShaderMaterial.new()
	part.material.shader = DYE
	return bone

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	add_child(rig)
	var torso = joint(rig,"Torso",body)
	joint(torso,"Neck",head)
	for layer in [tunic]+features:
		rig.add_child(layer)
		layer.texture = STANDARD
		layer.texture_filter = body.texture_filter
		layer.region_enabled = true
		layer.hide()
	tunic.material = body.material.duplicate()
	tunic.region_rect = Rect2(538,23,437,775)
	tunic.scale = Vector2(0.92,0.81)
	tunic.position = Vector2(0,291)
	tunic.z_index = 1
	rig.add_child(phoenix)
	phoenix.texture = preload("res://creator/ui/phoenix.png")
	phoenix.texture_filter = body.texture_filter
	phoenix.material = tunic.material
	phoenix.z_index = 1
	phoenix.scale = Vector2(0.74,0.89)
	phoenix.position = Vector2(0,552)
	phoenix.hide()
	rig.add_child(weapon)
	weapon.texture = preload("res://creator/ui/arms.png")
	weapon.material = ShaderMaterial.new()
	weapon.material.shader = preload("res://creator/ui/weapon.gdshader")
	weapon.texture_filter = body.texture_filter
	weapon.centered = false
	weapon.region_enabled = true
	weapon.z_index = 4
	head.z_index = 2
	resized.connect(fit)

func dress(race):
	var shared = look.suit in LAYERS
	body.texture = BODIES if shared else PARTS
	body.material.set_shader_parameter("exposed_skin",shared)
	body.material.set_shader_parameter("skin",Color(SKINS[look.skin]))
	body.material.set_shader_parameter("lighten",look.skin=="fair")
	phoenix.visible = look.suit=="phoenix"
	body.material.set_shader_parameter("plate",phoenix.visible)
	tunic.visible = look.suit=="ranger"
	body.material.set_shader_parameter("leggings",tunic.visible)
	tunic.material.set_shader_parameter("pigment",Color(COLORS[look.cloth]))
	for part in features:
		part.hide()
	if not shared:
		return
	body.scale = Vector2.ONE * (1211.0/(FITS[look.fit][2]-FITS[look.fit][1].y))
	head.scale = Vector2.ONE*0.96
	head.position.y = 27 if look.head=="swept" else 1
	var feature = STANDARD_FEATURES[race]
	if feature=="plain":
		return
	var ears = feature=="ears"
	for i in 2:
		var part = features[i]
		var side = 2*i-1
		part.show()
		part.region_rect = Rect2(1045,146,170,211) if ears else Rect2(990,420,251,330)
		part.material = body.material if ears else null
		part.scale = Vector2(side,1)*(0.36 if ears else 0.49)
		part.position = Vector2(side*108,-79) if ears else Vector2(side*103,-164)
		part.z_index = 1 if ears else 3

func apply(c):
	look = resolve(c)
	dwarf = c.race == "hill"
	var suit = FITS[look.fit] if look.suit in LAYERS else SUITS[look.suit]
	var face = HEADS[look.head]
	body.region_rect = suit[0]
	body.offset = suit[0].position - suit[1]
	head.region_rect = face[0]
	head.offset = face[0].position - face[1]
	var wide = look.suit == "warden"
	head.scale = Vector2.ONE * (0.79 if wide else 0.69) * (1.15 if dwarf else 1.0)
	head.position.y = 4 if look.head != "braid" else 8
	body.scale = Vector2(1.08,0.79) if dwarf else Vector2.ONE
	body.material.set_shader_parameter("pigment",Color(COLORS[look.cloth]))
	head.material.set_shader_parameter("face",true)
	head.material.set_shader_parameter("pigment",Color(COLORS[look.hair]))
	head.material.set_shader_parameter("skin",Color(SKINS[look.skin]))
	head.material.set_shader_parameter("lighten",look.skin=="fair")
	head.texture = PARTS
	dress(c.race)
	var shape = Sets.SHAPES.get(c.race,Vector2.ONE)
	var outfit = look.suit in Sets.ART
	body.material.set_shader_parameter("outfit",outfit)
	var anchor = Vector2(-196,516)
	if outfit:
		var row = Sets.ART[look.suit]
		var i = FITS.keys().find(look.fit)
		var neck = Vector2(row[3][i],row[4][i])
		body.texture = row[0]
		body.region_rect = Rect2(row[2][i],0,row[2][i+1]-row[2][i],1024)
		body.offset = body.region_rect.position-neck
		body.scale = Vector2.ONE*(1211.0/(row[1]-neck.y))
		anchor = (Vector2(row[5][i],row[6])-neck)*body.scale
		body.material.set_shader_parameter("exposed_skin",false)
	if look.suit in LAYERS:
		body.scale *= shape
		tunic.scale = Vector2(0.92,0.81)*shape
		tunic.position = Vector2(0,291)*shape
		phoenix.scale = Vector2(0.74,0.89)*shape
		phoenix.position = Vector2(0,552)*shape
		full_height = 1211*shape.y
	else:
		full_height = (suit[2]-suit[1].y)*body.scale.y
	if c.race in ["dragonborn","half_orc"]:
		var index = (2 if c.race=="half_orc" else 0)+(1 if look.fit.ends_with("_f") else 0)
		var entry = Sets.FACES[index]
		head.texture = Sets.KIN
		head.region_rect = entry[0]
		head.offset = entry[0].position-entry[1]
		head.scale = Vector2.ONE*(0.54 if index<2 else 0.46)
		head.position.y = 0
		var shade = Color("92bd68") if index>=2 else (Color("d56147") if index==1 else Color("cb9153"))
		body.material.set_shader_parameter("skin",Color(SKINS[look.skin])*shade)
	weapon.visible = not bust and look.suit in LAYERS and look.suit!="base" and c.get("show_weapon",true)!=false and Sets.painting(c)!=""
	if weapon.visible:
		Sets.arm(weapon,Sets.painting(c),anchor*shape,shape.y)
	fit()

func fit():
	if look.is_empty() or not size.x or not size.y:
		return
	var top = -head.offset.y * head.scale.y
	var feet = size.y * 0.84
	var factor = minf(size.y*0.81/(full_height+top),size.x/((880.0 if weapon.visible else 742.0) if phoenix.visible or weapon.visible else 610.0))
	if dwarf:
		factor *= 0.87
	if height_limit > 0:
		feet = size.y - 4
		factor = minf(height_limit/(full_height+top),size.x/490.0)
	if bust:
		factor = minf(size.x/(head.scale.x*334),size.y/(top+64))
	rig.scale = Vector2.ONE*factor
	rig.position = Vector2(size.x*0.5,top*factor+2 if bust else feet-full_height*factor)
	queue_redraw()

func _draw():
	if not bust:
		var radius = 182*rig.scale.x
		draw_set_transform(Vector2(size.x/2,rig.position.y+full_height*rig.scale.y-2),0,Vector2(1,0.17))
		draw_circle(Vector2.ZERO,radius,Color("10132199"))
		draw_set_transform(Vector2.ZERO)
