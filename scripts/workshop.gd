extends CanvasLayer
## Shows the Character Creator (the creator folder) on top of the game, with the screen held upright.
## Finished units go into the same ZIP files that importing uses, so builds.gd reads both alike.

const Builds = preload("res://scripts/builds.gd")
const SHAPE := Vector2i(400, 720)   # the size the creator was drawn for

var main
var app
var frame := Control.new()
var game_shape: Vector2i


func open(game) -> void:
	main = game
	layer = 50
	process_mode = PROCESS_MODE_ALWAYS
	var window: Window = main.get_tree().root
	window.add_child(self)
	main.visible = false
	main.hud_layer.visible = false
	main.process_mode = PROCESS_MODE_DISABLED
	game_shape = window.content_scale_size
	window.content_scale_size = SHAPE
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_PORTRAIT)
	adopt()
	var back := ColorRect.new()
	back.color = Color("090a10")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app = load("res://creator/ui/main.tscn").instantiate()
	app.set_anchors_preset(Control.PRESET_TOP_LEFT)
	app.grow_horizontal = Control.GROW_DIRECTION_END
	app.grow_vertical = Control.GROW_DIRECTION_END
	app.recruit.connect(func(record): publish(main, record, app.catalog.packs["srd.2014"]))
	app.saved.connect(func(record):
		# A finished unit goes straight in; one already in the game takes every change.
		if record.status == "complete" or main.sim.builds.has(record.id):
			publish(main, record, app.catalog.packs["srd.2014"]))
	app.removed.connect(func(id):
		if main.sim.builds.has(id):
			main.remove_build(id))
	app.closed.connect(close)
	frame.add_child(app)
	frame.resized.connect(_fit)
	_fit()


## On a wide window, such as on a PC, the creator keeps to a tall strip in the middle.
func _fit() -> void:
	var room := frame.size
	app.size = Vector2(minf(room.x, room.y * 0.72), room.y)
	app.position = Vector2((room.x - app.size.x) * 0.5, 0)


func close() -> void:
	var window: Window = main.get_tree().root
	window.content_scale_size = game_shape
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	main.visible = true
	main.hud_layer.visible = true
	main.process_mode = PROCESS_MODE_INHERIT
	main.workshop = null
	queue_free()


## Puts every unit you can recruit into the library as well, so that imported ones can be changed there.
static func adopt() -> void:
	var store = load("res://creator/core/storage.gd").new("user://profiles/units")
	store.prepare()
	for f in DirAccess.get_files_at(Builds.FOLDER):
		var id := f.get_basename()
		if not f.ends_with(".zip") or FileAccess.file_exists("user://profiles/units/characters/%s.json" % id):
			continue
		var zip := ZIPReader.new()
		if zip.open(Builds.FOLDER + "/" + f) != OK:
			continue
		var parser := JSON.new()
		if parser.parse(zip.read_file("unit.json").get_string_from_utf8()) == OK and parser.data is Dictionary and parser.data.get("unit") is Dictionary:
			store.save_record(parser.data.unit)
		zip.close()


## Draws the unit's portrait and adds it to the Recruit page. Runs on after the creator has closed.
static func publish(game, record: Dictionary, pack: Dictionary) -> void:
	var maker = load("res://creator/core/rts_export.gd")
	var facts: Dictionary = maker.package(record, pack)
	var whole: PackedByteArray = await maker.render(record.choices, maker.MODEL_SIZE, false)
	var face: PackedByteArray = await maker.render(record.choices, maker.PORTRAIT_SIZE, true)
	var temp := "user://new_unit_%s.zip" % record.id
	if maker.write_zip(temp, facts, whole, face) == OK:
		game.import_build(temp)
	DirAccess.remove_absolute(temp)
