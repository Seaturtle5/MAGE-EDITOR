class_name WindowsProgram
extends RefCounted
## Makes the engine's Windows program the game's own, on any system and with
## no Windows tools: its icon, and the name and version Windows shows for it
## (in a file's properties, in the task manager).
##
## A Windows program carries these inside itself, in a part called its
## resources: a small tree (kind, then name, then language) that leads to
## pieces of data. The part is written anew here, into the very room it has
## in the file: the icon as a group of pictures in the sizes Windows asks
## for (the game's own, or else the program's own icon again), the name and
## version, and whatever else was there (the program's manifest) as it was. Nothing else in the program moves or changes, so the
## program runs as before; the two places that say how long the part is are
## set to its new length.

const RT_ICON := 3
const RT_GROUP_ICON := 14
const RT_VERSION := 16
const LANGUAGE := 1033  ## US English, as the engine's own resources have it
## The sizes of an icon's pictures: the small ones stored unpacked, the large one as a PNG.
const SMALL := [16, 24, 32, 48, 64]
const LARGE := 256

## Gives the program at `path` the game's `name` and `version`, the `company`
## that made it (may be empty) and its icon (null: the icon it has stays).
## Returns what went wrong, or nothing; then the file is as it was.
static func dress(path: String, name: String, version: String, company: String = "", icon: Image = null) -> String:
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	if file == null: return "The Windows program could not be opened to give it the game's name and icon: " + path
	var place := resources_place(file)
	if place.is_empty(): return "The Windows program's own details are not where they are expected; it keeps the engine's name and icon."
	file.seek(int(place.at))
	var now := read(file.get_buffer(int(place.room)), int(place.address))
	if now.is_empty(): return "The Windows program's own details are written in a way this editor does not read; it keeps the engine's name and icon."
	# Without an icon of the game's, the program's own is written anew from its largest picture:
	# in the sizes Windows asks for it takes less room than it had, which the name and version need.
	var picture := icon if icon != null else largest_picture(now)
	var kept: Array = []  # [kind, name, data] of what stays as it was
	for entry: Array in now:
		if int(entry[0]) == RT_VERSION or (picture != null and int(entry[0]) in [RT_ICON, RT_GROUP_ICON]): continue
		kept.append(entry)
	var made := PackedByteArray()
	# The large picture is a PNG: with finer colours while it fits the part's room.
	for bits: int in ([8, 7, 6, 5, 4, 3, 2] if picture != null else [8]):
		var entries: Array = kept.duplicate()
		if picture != null: entries.append_array(icon_entries(picture, bits))
		entries.append([RT_VERSION, 1, version_info(name, version, company)])
		made = write(entries, int(place.address))
		if made.size() <= int(place.room): break
	if made.size() > int(place.room): return "The game's name and icon do not fit into the Windows program; it keeps the engine's."
	var length := made.size()
	made.resize(int(place.room))  # the rest of the room is left empty
	file.seek(int(place.at))
	file.store_buffer(made)
	file.seek(int(place.section_length_at))
	file.store_32(length)
	file.seek(int(place.listed_length_at))
	file.store_32(length)
	file.close()
	return ""

## The largest picture of the icon among some resources (those kept as PNG), or null.
static func largest_picture(entries: Array) -> Image:
	var best: Image = null
	for entry: Array in entries:
		var data: PackedByteArray = entry[2]
		if int(entry[0]) != RT_ICON or data.slice(0, 4) != PackedByteArray([0x89, 0x50, 0x4e, 0x47]): continue
		var image := Image.new()
		if image.load_png_from_buffer(data) != OK or image.is_empty(): continue
		if best == null or image.get_width() > best.get_width(): best = image
	if best != null: best.convert(Image.FORMAT_RGBA8)
	return best

## Where the program's resources are: {"at": where in the file, "room": how
## many bytes they may take there, "address": where they lie when the program
## runs, "section_length_at" and "listed_length_at": the two places that say
## how long they are}. Empty when the file is not a Windows program with resources.
static func resources_place(file: FileAccess) -> Dictionary:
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
	file.seek(pe + 24)
	var kind := file.get_16()  # 0x20b: a 64-bit program, 0x10b: a 32-bit one
	var listed := pe + 24 + (112 if kind == 0x20b else 96) + 2 * 8  # the third entry of the list of the program's parts
	if listed + 8 > pe + 24 + optional: return {}
	var table := pe + 24 + optional
	for index in sections:
		file.seek(table + index * 40)
		if file.get_buffer(8).get_string_from_ascii() != ".rsrc": continue
		file.seek(table + index * 40 + 12)
		var address := file.get_32()
		var room := file.get_32()
		var at := file.get_32()
		if room <= 0 or at + room > file.get_length(): return {}
		file.seek(listed)
		if file.get_32() != address: return {}  # the list names another place: not as expected
		return {"at": at, "room": room, "address": address, "section_length_at": table + index * 40 + 8, "listed_length_at": listed + 4}
	return {}

## The resources in `data` (which lies at `address` when the program runs):
## [[kind, name, the data's bytes]], in the order they are listed. A name
## written in letters reads as its place in that order (from 1). Empty when
## the tree is not as expected.
static func read(data: PackedByteArray, address: int) -> Array:
	var out: Array = []
	if data.size() < 16: return out
	var kinds := data.decode_u16(12) + data.decode_u16(14)
	for k in kinds:
		var kind_entry := 16 + k * 8
		if kind_entry + 8 > data.size(): return []
		var kind := data.decode_u32(kind_entry)
		var names_at := data.decode_u32(kind_entry + 4)
		if kind & 0x80000000 != 0 or names_at & 0x80000000 == 0: return []  # a kind named in letters, or no names under it
		names_at &= 0x7fffffff
		if names_at + 16 > data.size(): return []
		for n in data.decode_u16(names_at + 12) + data.decode_u16(names_at + 14):
			var name_entry := names_at + 16 + n * 8
			if name_entry + 8 > data.size(): return []
			var name := data.decode_u32(name_entry)
			if name & 0x80000000 != 0: name = n + 1
			var languages_at := data.decode_u32(name_entry + 4)
			if languages_at & 0x80000000 == 0: return []
			languages_at &= 0x7fffffff
			if languages_at + 24 > data.size() or data.decode_u16(languages_at + 12) + data.decode_u16(languages_at + 14) < 1: return []
			var leaf := data.decode_u32(languages_at + 20)  # the first language is taken
			if leaf & 0x80000000 != 0 or leaf + 16 > data.size(): return []
			var from := data.decode_u32(leaf) - address
			var length := data.decode_u32(leaf + 4)
			if from < 0 or from + length > data.size(): return []
			out.append([kind, name, data.slice(from, from + length)])
	return out

## The resources as the program holds them: the tree, then the data.
## `entries` is [[kind, name, bytes]]; `address` is where the part lies when
## the program runs (the tree names its data by that).
static func write(entries: Array, address: int) -> PackedByteArray:
	var by_kind: Dictionary = {}
	for entry: Array in entries:
		if not by_kind.has(int(entry[0])): by_kind[int(entry[0])] = []
		(by_kind[int(entry[0])] as Array).append(entry)
	var kinds: Array = by_kind.keys()
	kinds.sort()
	# How long the tree is: one table of kinds, one of names for each kind, and for
	# each piece of data a table of one language and the note of where the data is.
	var tree := 16 + kinds.size() * 8
	for kind: int in kinds: tree += 16 + (by_kind[kind] as Array).size() * 8
	var languages_at := tree
	tree += entries.size() * 24
	var leaves_at := tree
	tree += entries.size() * 16
	var out := PackedByteArray()
	out.resize(tree)
	out.encode_u16(14, kinds.size())
	var names_at := 16 + kinds.size() * 8
	var number := 0
	for k in kinds.size():
		var listed: Array = by_kind[kinds[k]]
		listed.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) < int(b[1]))
		out.encode_u32(16 + k * 8, int(kinds[k]))
		out.encode_u32(16 + k * 8 + 4, 0x80000000 | names_at)
		out.encode_u16(names_at + 14, listed.size())
		for n in listed.size():
			var languages := languages_at + number * 24
			var leaf := leaves_at + number * 16
			out.encode_u32(names_at + 16 + n * 8, int(listed[n][1]))
			out.encode_u32(names_at + 16 + n * 8 + 4, 0x80000000 | languages)
			out.encode_u16(languages + 14, 1)
			out.encode_u32(languages + 16, LANGUAGE)
			out.encode_u32(languages + 20, leaf)
			var data: PackedByteArray = listed[n][2]
			while out.size() % 8 != 0: out.append(0)
			out.encode_u32(leaf, address + out.size())
			out.encode_u32(leaf + 4, data.size())
			out.append_array(data)
			number += 1
		names_at += 16 + listed.size() * 8
	while out.size() % 8 != 0: out.append(0)
	return out

## An icon's pictures and the group that names them, as resources. `bits` is
## how fine the large picture's colours are (8: as they are).
static func icon_entries(icon: Image, bits: int = 8) -> Array:
	var out: Array = []
	var group := PackedByteArray()
	group.resize(6)
	group.encode_u16(2, 1)
	group.encode_u16(4, SMALL.size() + 1)
	var id := 1
	for side: int in SMALL + [LARGE]:
		var picture := bitmap(GameIcon.square(icon, side)) if side != LARGE else coarser(GameIcon.square(icon, side), bits).save_png_to_buffer()
		out.append([RT_ICON, id, picture])
		var line := PackedByteArray()
		line.resize(14)
		line[0] = side if side < 256 else 0  # 0 stands for 256
		line[1] = side if side < 256 else 0
		line.encode_u16(4, 1)
		line.encode_u16(6, 32)
		line.encode_u32(8, picture.size())
		line.encode_u16(12, id)
		group.append_array(line)
		id += 1
	out.append([RT_GROUP_ICON, 1, group])
	return out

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

## A version's first four numbers ("1.2.3" is 1, 2, 3, 0), each one Windows can hold.
static func version_numbers(version: String) -> Array:
	var out: Array = []
	for found: RegExMatch in RegEx.create_from_string("\\d+").search_all(version):
		if out.size() < 4: out.append(mini(int(found.get_string()), 65535))
	while out.size() < 4: out.append(0)
	return out

## The name and version Windows shows for a program, in its own layout: a
## block of numbers, then the words under their names.
static func version_info(name: String, version: String, company: String) -> PackedByteArray:
	var numbers := version_numbers(version)
	var fixed := PackedByteArray()
	fixed.resize(52)
	fixed.encode_u32(0, 0xfeef04bd)
	fixed.encode_u32(4, 0x00010000)
	for at: int in [8, 16]:  # the file's version, then the product's
		fixed.encode_u32(at, (int(numbers[0]) << 16) | int(numbers[1]))
		fixed.encode_u32(at + 4, (int(numbers[2]) << 16) | int(numbers[3]))
	fixed.encode_u32(24, 0x3f)
	fixed.encode_u32(32, 0x00040004)  # made for Windows
	fixed.encode_u32(36, 1)  # a program
	var words: Array = [["FileDescription", name], ["ProductName", name], ["FileVersion", version], ["ProductVersion", version]]
	if not company.strip_edges().is_empty(): words.append(["CompanyName", company.strip_edges()])
	var lines := PackedByteArray()
	for pair: Array in words:
		if str(pair[1]).is_empty(): continue
		var value := str(pair[1]).to_utf16_buffer() + PackedByteArray([0, 0])  # the words, then the two bytes that end them
		lines.append_array(_block(str(pair[0]), value, true, value.size() / 2))
	var table := _block("040904b0", lines, true, 0)  # US English, Unicode
	var strings := _block("StringFileInfo", table, true, 0)
	var language := PackedByteArray([0x09, 0x04, 0xb0, 0x04])
	var listed := _block("VarFileInfo", _block("Translation", language, false, language.size()), true, 0)
	return _block("VS_VERSION_INFO", fixed + strings + listed, false, fixed.size())

## One block of the version layout: its length, its value's length, whether
## the value is words, its name, then what it holds, everything on a multiple
## of four bytes.
static func _block(key: String, body: PackedByteArray, words: bool, value_length: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(6)
	out.append_array(key.to_utf16_buffer() + PackedByteArray([0, 0]))
	while out.size() % 4 != 0: out.append(0)
	out.append_array(body)
	out.encode_u16(0, out.size())
	out.encode_u16(2, value_length)
	out.encode_u16(4, 1 if words else 0)
	while out.size() % 4 != 0: out.append(0)
	return out
