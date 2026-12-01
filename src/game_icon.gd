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

## The pictures of an Android app's icon, for the files of the engine's
## package that hold them (`files`: name -> its bytes now): the plain icon,
## the front layer of the shaped icon (the picture inside the part every
## launcher shows) and the one-colour icon (the picture's outline in white).
## Returns name -> new bytes; a file that is not such a picture is left out.
static func android(image: Image, files: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for name: String in files:
		var kind := name.get_file().get_basename()
		if not name.begins_with("res/mipmap") or name.get_extension() != "webp" or kind not in ["icon", "icon_foreground", "icon_monochrome"]: continue
		var now := Image.new()
		if now.load_webp_from_buffer(files[name]) != OK or now.is_empty(): continue
		var size := maxi(now.get_width(), now.get_height())
		var made := square(image, size, 1.0 if kind == "icon" else ANDROID_SAFE)
		if kind == "icon_monochrome":
			for y in size:
				for x in size: made.set_pixel(x, y, Color(1, 1, 1, made.get_pixel(x, y).a))
		out[name] = made.save_webp_to_buffer(false)
	return out

static func _big(value: int) -> PackedByteArray:
	return PackedByteArray([(value >> 24) & 255, (value >> 16) & 255, (value >> 8) & 255, value & 255])
