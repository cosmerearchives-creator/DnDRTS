extends CanvasLayer
## Shows the unit builder (the creator folder) on top of the game.
## Saved units go into the same ZIP files that importing uses, so builds.gd reads both alike.

const Builds = preload("res://scripts/builds.gd")

var main
var app


func open(game) -> void:
	main = game
	layer = 50
	process_mode = PROCESS_MODE_ALWAYS
	main.get_tree().root.add_child(self)
	main.visible = false
	main.hud_layer.visible = false
	main.process_mode = PROCESS_MODE_DISABLED
	adopt()
	app = load("res://creator/ui/main.tscn").instantiate()
	app.saved.connect(func(record): publish(main, record, app.pack))
	app.removed.connect(func(id):
		if main.library.has(id):
			main.remove_build(id))
	app.closed.connect(close)
	add_child(app)


func close() -> void:
	main.visible = true
	main.hud_layer.visible = true
	main.process_mode = PROCESS_MODE_INHERIT
	main.workshop = null
	queue_free()


## Puts every unit you can recruit into the library as well, so that imported ones can be changed there.
static func adopt() -> void:
	var store = load("res://creator/core/storage.gd").new()
	store.prepare()
	for f in DirAccess.get_files_at(Builds.FOLDER):
		var id := f.get_basename()
		if not f.ends_with(".zip"):
			continue
		var known: Dictionary = store.read(store.root + "/characters/%s.json" % id)
		if not known.is_empty():
			if known.get("status") != "complete":  # in the game, so no draft
				known.status = "complete"
				store.save_record(known)
			continue
		var zip := ZIPReader.new()
		if zip.open(Builds.FOLDER + "/" + f) != OK:
			continue
		var parser := JSON.new()
		if parser.parse(zip.read_file("unit.json").get_string_from_utf8()) == OK and parser.data is Dictionary and parser.data.get("unit") is Dictionary:
			parser.data.unit.status = "complete"
			store.save_record(parser.data.unit)
		zip.close()


## Draws the unit's portrait and adds it to the Recruit page. Runs on after the creator has closed.
static func publish(game, record: Dictionary, pack: Dictionary) -> void:
	var maker = load("res://creator/core/unit_file.gd")
	var facts: Dictionary = maker.package(record, pack)
	var whole: PackedByteArray = await maker.render(record.choices, maker.MODEL_SIZE, false)
	var face: PackedByteArray = await maker.render(record.choices, maker.PORTRAIT_SIZE, true)
	var temp := "user://new_unit_%s.zip" % record.id
	if maker.write_zip(temp, facts, whole, face) == OK:
		game.import_build(temp)
	DirAccess.remove_absolute(temp)
