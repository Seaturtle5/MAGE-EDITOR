class_name WindowsIcon
extends RefCounted
## Gives a Windows program the game's icon, on any system and with no Windows
## tools. A Windows program carries its icon inside itself, as a group of
## pictures in several sizes. Each picture of the engine's program is written
## over, in place, with the game's picture in the same size and kind: nothing
## in the program moves, so nothing else in it has to change. A small picture
## is stored unpacked and takes exactly the room the old one had; the largest
## is a PNG, which must not be longer than the old one, so its colours are
## made a little coarser until it fits.

const RT_ICON := 3
const RT_GROUP_ICON := 14

## Writes the icon into the program at `path`. Returns what went wrong, or nothing.
static func apply(path: String, image: Image) -> String:
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	if file == null: return "The Windows program could not be opened to give it the game's icon: " + path
	var found := pictures(file)
	if found.is_empty(): return "The Windows program's icon is not where it is expected; it keeps the engine's icon."
	var sizes: Dictionary = {}  # the picture's number -> its new length
	for entry: Dictionary in found.icons:
		var made := picture(image, entry)
		if made.is_empty(): continue  # no room for it: this size keeps the engine's picture
		file.seek(int(entry.at))
		file.store_buffer(made)
		for index in int(entry.size) - made.size(): file.store_8(0)
		file.seek(int(entry.size_at))
		file.store_32(made.size())
		sizes[int(entry.id)] = made.size()
	# The group names each picture's length too.
	for group: Dictionary in found.groups:
		file.seek(int(group.at))
		var head := file.get_buffer(int(group.size))
		if head.size() < 6: continue
		for index in head.decode_u16(4):
			var at := 6 + index * 14
			if at + 14 > head.size(): break
			var id := head.decode_u16(at + 12)
			if sizes.has(id):
				file.seek(int(group.at) + at + 8)
				file.store_32(int(sizes[id]))
	file.close()
	return ""

## The game's picture for one place in the program: as long as the old one at
## most, in the old one's size and kind. Empty when it cannot be made to fit.
static func picture(image: Image, entry: Dictionary) -> PackedByteArray:
	var side := int(entry.side)
	if str(entry.kind) == "bmp":
		var made := bitmap(GameIcon.square(image, side))
		return made if made.size() == int(entry.size) else PackedByteArray()
	var square := GameIcon.square(image, side)
	for bits: int in [8, 7, 6, 5, 4, 3, 2]:
		var made := coarser(square, bits).save_png_to_buffer()
		if made.size() <= int(entry.size): return made
	return PackedByteArray()

## The picture with `bits` of every colour kept (8 keeps all): fewer colours pack smaller.
static func coarser(image: Image, bits: int) -> Image:
	if bits >= 8: return image
	var out: Image = image.duplicate()
	var data := out.get_data()
	var mask := (0xff << (8 - bits)) & 0xff
	for index in data.size():
		# What is see-through stays exactly so; colours lose their finest steps.
		if index % 4 != 3: data[index] = data[index] & mask
	out.set_data(out.get_width(), out.get_height(), false, Image.FORMAT_RGBA8, data)
	return out

## A picture as an icon holds it unpacked: a header, the colours from the
## bottom row up (blue, green, red, see-through), then one bit a pixel that
## says where nothing is drawn.
static func bitmap(image: Image) -> PackedByteArray:
	var w := image.get_width()
	var h := image.get_height()
	var row := ((w + 31) / 32) * 4
	var out := PackedByteArray()
	out.resize(40 + w * h * 4 + row * h)
	out.encode_u32(0, 40)
	out.encode_s32(4, w)
	out.encode_s32(8, h * 2)  # the colours and the bits, one above the other
	out.encode_u16(12, 1)
	out.encode_u16(14, 32)
	out.encode_u32(20, w * h * 4 + row * h)
	var data := image.get_data()
	for y in h:
		var from := (h - 1 - y) * w * 4
		var to := 40 + y * w * 4
		var bits := 40 + w * h * 4 + y * row
		for x in w:
			out[to + x * 4] = data[from + x * 4 + 2]
			out[to + x * 4 + 1] = data[from + x * 4 + 1]
			out[to + x * 4 + 2] = data[from + x * 4]
			out[to + x * 4 + 3] = data[from + x * 4 + 3]
			if data[from + x * 4 + 3] == 0: out[bits + x / 8] = out[bits + x / 8] | (0x80 >> (x % 8))
	return out

## Where the program keeps its icon: {"icons": [{"id", "at", "size", "size_at"
## (where its length is written), "kind": "bmp" or "png", "side"}], "groups":
## [{"at", "size"}]}; empty when the file is not a Windows program with an icon.
static func pictures(file: FileAccess) -> Dictionary:
	if file.get_length() < 0x40: return {}
	file.seek(0)
	if file.get_buffer(2).get_string_from_ascii() != "MZ": return {}
	file.seek(0x3c)
	var pe := file.get_32()
	if pe + 24 > file.get_length(): return {}
	file.seek(pe)
	if file.get_32() != 0x4550: return {}
	file.seek(pe + 6)
	var sections := file.get_16()
	file.seek(pe + 20)
	var optional := file.get_16()
	var table := pe + 24 + optional
	var resources: Array = []  # [where the section is in memory, where it is in the file, how long]
	for index in sections:
		file.seek(table + index * 40)
		var name := file.get_buffer(8).get_string_from_ascii()
		file.seek(table + index * 40 + 12)
		var address := file.get_32()
		var length := file.get_32()
		var at := file.get_32()
		if name == ".rsrc": resources = [address, at, length]
	if resources.is_empty() or int(resources[1]) + int(resources[2]) > file.get_length(): return {}
	file.seek(int(resources[1]))
	var data := file.get_buffer(int(resources[2]))
	var out := {"icons": [], "groups": []}
	_walk(data, 0, [], int(resources[0]), int(resources[1]), out)
	for entry: Dictionary in out.icons:
		var inside := int(entry.at) - int(resources[1])
		if data.slice(inside, inside + 4) == PackedByteArray([0x89, 0x50, 0x4e, 0x47]):
			entry["kind"] = "png"
			entry["side"] = (data[inside + 16] << 24) | (data[inside + 17] << 16) | (data[inside + 18] << 8) | data[inside + 19]
		else:
			entry["kind"] = "bmp"
			entry["side"] = data.decode_s32(inside + 4)
	out.icons = (out.icons as Array).filter(func(entry: Dictionary) -> bool: return int(entry.side) > 0 and int(entry.side) <= 1024)
	return out if not out.icons.is_empty() else {}

## Reads one level of the program's tree of resources (kind, then name, then language).
static func _walk(data: PackedByteArray, at: int, path: Array, address: int, in_file: int, out: Dictionary) -> void:
	if at + 16 > data.size() or path.size() > 3: return
	var count := data.decode_u16(at + 12) + data.decode_u16(at + 14)
	for index in count:
		var entry := at + 16 + index * 8
		if entry + 8 > data.size(): return
		var id := data.decode_u32(entry)
		var where := data.decode_u32(entry + 4)
		if where & 0x80000000 != 0:
			_walk(data, where & 0x7fffffff, path + [id], address, in_file, out)
		elif where + 16 <= data.size() and not path.is_empty():
			var found := {"id": int(path[1]) if path.size() > 1 else 0, "at": in_file + data.decode_u32(where) - address, "size": data.decode_u32(where + 4), "size_at": in_file + where + 4}
			if int(found.at) < in_file or int(found.at) + int(found.size) > in_file + data.size(): continue
			if int(path[0]) == RT_ICON: out.icons.append(found)
			elif int(path[0]) == RT_GROUP_ICON: out.groups.append(found)
