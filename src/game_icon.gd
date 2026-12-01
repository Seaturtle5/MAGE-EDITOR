class_name GameIcon
extends RefCounted
## A game's own icon, made from one picture (the game pack's `icon:`), in the
## form each system wants: PNG files for a web page, a Mac's icon file (.icns),
## the pictures of an Android app's icon. Windows keeps its icon inside the
## program (a build changes it there, see WindowsProgram); a Linux program has
## none of its own, and the game shows the icon on its window when it runs.

## A Mac icon's pictures: their names in the file and their sizes.
const ICNS := [["ic11", 32], ["ic12", 64], ["ic07", 128], ["ic13", 256], ["ic08", 256], ["ic14", 512], ["ic09", 512], ["ic10", 1024]]
## How much of an Android icon's front layer is always seen (the rest is cut to the launcher's shape).
const ANDROID_SAFE := 0.6
## How much of an Android icon's layers a launcher shows at all (72 of 108 parts).
const ANDROID_SHOWN := 72.0 / 108.0

## The picture as an image with see-through parts, or null when it cannot be read.
static func read(path: String) -> Image:
	if path.is_empty() or not FileAccess.file_exists(path): return null
	var image := Image.load_from_file(path)
	if image == null or image.is_empty(): return null
	image.convert(Image.FORMAT_RGBA8)
	return image

## The picture on a see-through square of `size`, as large as fits, keeping
## its shape; `fill` (0 to 1) is how much of the square it may take.
static func square(image: Image, size: int, fill: float = 1.0) -> Image:
	var out := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var room := maxf(1.0, size * fill)
	var scale := minf(room / image.get_width(), room / image.get_height())
	var fitted: Image = image.duplicate()
	fitted.resize(maxi(1, roundi(image.get_width() * scale)), maxi(1, roundi(image.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
	out.blit_rect(fitted, Rect2i(Vector2i.ZERO, fitted.get_size()), Vector2i((size - fitted.get_width()) / 2, (size - fitted.get_height()) / 2))
	return out

static func png(image: Image, size: int) -> PackedByteArray:
	return square(image, size).save_png_to_buffer()

## A Mac's icon file with the picture in every size it asks for.
static func icns(image: Image) -> PackedByteArray:
	var body := PackedByteArray()
	for entry: Array in ICNS:
		var picture := png(image, int(entry[1]))
		body.append_array(str(entry[0]).to_ascii_buffer() + _big(picture.size() + 8) + picture)
	return "icns".to_ascii_buffer() + _big(body.size() + 8) + body

## Whether a picture fills its whole square (nothing see-through at its corners).
static func fills_square(image: Image) -> bool:
	if image.get_width() != image.get_height(): return false
	var last := image.get_width() - 1
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(last, 0), Vector2i(0, last), Vector2i(last, last)]:
		if image.get_pixelv(corner).a < 0.98: return false
	return true

## The colour a picture has along its edges, taken together.
static func edge_colour(image: Image) -> Color:
	var small: Image = image.duplicate()
	small.resize(16, 16, Image.INTERPOLATE_BILINEAR)
	var sum := Color(0, 0, 0, 0)
	var count := 0
	for index in 16:
		for point: Vector2i in [Vector2i(index, 0), Vector2i(index, 15), Vector2i(0, index), Vector2i(15, index)]:
			sum += small.get_pixelv(point)
			count += 1
	return Color(sum.r / count, sum.g / count, sum.b / count, 1.0)

## A plain colour to stand behind a picture with see-through parts: light
## behind a dark picture, dark behind a light one, so it shows either way.
static func backing(image: Image) -> Color:
	var small: Image = image.duplicate()
	small.resize(16, 16, Image.INTERPOLATE_BILINEAR)
	var light := 0.0
	var weight := 0.0
	for y in 16:
		for x in 16:
			var colour := small.get_pixel(x, y)
			light += colour.get_luminance() * colour.a
			weight += colour.a
	return Color(0.96, 0.95, 0.93) if weight > 0.0 and light / weight < 0.5 else Color(0.11, 0.11, 0.13)

## The pictures of an Android app's icon, for the files of the engine's
## package that hold them (`files`: name -> its bytes now): the plain icon,
## the two layers of the shaped icon and the one-colour icon (the picture's
## outline in white). A launcher cuts the shaped icon to its own shape and
## always shows the middle of it: a picture with see-through parts goes on
## the front layer, inside that middle, over a plain colour that sets it off;
## a picture that fills its square goes whole into the part a launcher
## shows, on the back layer, with its own edge colour around it.
## Returns name -> new bytes; a file that is not such a picture is left out.
static func android(image: Image, files: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var whole := fills_square(image)
	for name: String in files:
		var kind := name.get_file().get_basename()
		if not name.begins_with("res/mipmap") or name.get_extension() != "webp" or kind not in ["icon", "icon_foreground", "icon_background", "icon_monochrome"]: continue
		var now := Image.new()
		if now.load_webp_from_buffer(files[name]) != OK or now.is_empty(): continue
		var size := maxi(now.get_width(), now.get_height())
		var made: Image
		match kind:
			"icon": made = square(image, size)
			"icon_background":
				made = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
				made.fill(edge_colour(image) if whole else backing(image))
				if whole:
					# The whole picture inside the part a launcher shows; its own edge colour goes on around it.
					var shown := square(image, maxi(1, roundi(size * ANDROID_SHOWN)))
					made.blit_rect(shown, Rect2i(Vector2i.ZERO, shown.get_size()), Vector2i((size - shown.get_width()) / 2, (size - shown.get_height()) / 2))
			"icon_foreground": made = Image.create_empty(size, size, false, Image.FORMAT_RGBA8) if whole else square(image, size, ANDROID_SAFE)
			_:
				made = square(image, size, ANDROID_SAFE)
				for y in size:
					for x in size: made.set_pixel(x, y, Color(1, 1, 1, made.get_pixel(x, y).a))
		out[name] = made.save_webp_to_buffer(false)
	return out

static func _big(value: int) -> PackedByteArray:
	return PackedByteArray([(value >> 24) & 255, (value >> 16) & 255, (value >> 8) & 255, value & 255])
