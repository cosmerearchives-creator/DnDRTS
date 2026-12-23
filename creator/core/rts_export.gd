extends RefCounted

# Standalone RTS bundle: rules JSON plus the existing 2D avatar and bust art.
const Heroes = preload("res://creator/core/heroes.gd")
const Avatar = preload("res://creator/ui/avatar.gd")
const MODEL_SIZE = Vector2i(512, 768)
const PORTRAIT_SIZE = Vector2i(512, 512)

static func package(record: Dictionary, pack: Dictionary) -> Dictionary:
	var rules = Heroes.restore(record, pack)
	if rules == null or not rules.unit:
		return {}
	var c = rules.c
	var calculated = rules.calculate(c)
	var data = Heroes.make(rules, record.id, record.get("status", "draft"))
	var asset = {
		"schema": 1,
		"format": "character-creator-rts-unit",
		"unit": data,
		"stats": calculated.stats,
		"model_type": "2d_layered_portrait",
		"model": "character.png",
		"portrait": "portrait.png",
		"look": Avatar.resolve(c),
		"notes": "Character art is a rendered 2D illustration, not a rigged 3D model. The image files preserve the appearance at export time."
	}
	return asset

static func render(c: Dictionary, dimensions: Vector2i, bust: bool) -> PackedByteArray:
	var viewport = SubViewport.new()
	viewport.size = dimensions
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var avatar = Avatar.new()
	avatar.bust = bust
	viewport.add_child(avatar)
	avatar.size = Vector2(dimensions)
	avatar.apply(c)
	# A viewport must enter the scene tree and render before pixels can be read.
	Engine.get_main_loop().root.add_child(viewport)
	await Engine.get_main_loop().process_frame
	await RenderingServer.frame_post_draw
	var image = viewport.get_texture().get_image()
	var bytes = image.save_png_to_buffer()
	viewport.queue_free()
	return bytes

static func write_zip(path: String, metadata: Dictionary, character_png: PackedByteArray, portrait_png: PackedByteArray) -> Error:
	if metadata.is_empty() or character_png.is_empty() or portrait_png.is_empty():
		return ERR_INVALID_DATA
	var zipper = ZIPPacker.new()
	var err = zipper.open(path)
	if err != OK:
		return err
	for file in ["unit.json", "character.png", "portrait.png"]:
		err = zipper.start_file(file)
		if err != OK:
			zipper.close()
			return err
		var contents: PackedByteArray
		match file:
			"unit.json":
				contents = JSON.stringify(metadata, "\t").to_utf8_buffer()
			"character.png":
				contents = character_png
			"portrait.png":
				contents = portrait_png
		err = zipper.write_file(contents)
		if err != OK:
			zipper.close()
			return err
		zipper.close_file()
	return zipper.close()
