extends RefCounted
## The mouse cursors that say what a click will do. Each has its own shape too, for those who cannot tell the colours apart.

const SIZE := 40
const COLOURS := {"attack": "ff3b30", "move": "3ddc5a", "amove": "ffd21f"}
const RING := "<circle cx='20' cy='20' r='11'/><path d='M20 3V13M20 27V37M3 20H13M27 20H37'/>"
const SHAPES := {
	"attack": RING,
	"move": "<path d='M13 11L20 4L27 11M13 29L20 36L27 29M11 13L4 20L11 27M29 13L36 20L29 27'/>",
	"amove": RING + "<path d='M15 23L20 17L25 23'/>",
}

static var made := {}


## Null for the ordinary cursor.
static func picture(id: String):
	if not SHAPES.has(id):
		return null
	if not made.has(id):
		var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 40 40'>" % [SIZE, SIZE]
		for line in [["101010", 6.0], [COLOURS[id], 3.0]]:
			svg += "<g fill='none' stroke-linecap='round' stroke-linejoin='round' stroke='#%s' stroke-width='%s'>%s</g>" % [line[0], line[1], SHAPES[id]]
		var image := Image.new()
		image.load_svg_from_string(svg + "</svg>")
		made[id] = ImageTexture.create_from_image(image)
	return made[id]
