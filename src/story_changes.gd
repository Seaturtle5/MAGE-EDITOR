class_name StoryChanges
extends RefCounted
## What of a story is not saved yet: its block as it is now against the block of
## the same story in the file as it was read or saved last. The board marks the
## changed parts with it, the open stories' tabs the changed stories. Nothing
## here changes a file.

## Above this many pairs of lines the lines between the first and the last change all count as changed.
const PAIRS := 160000
const NONE := {"changed": false, "fresh": false, "lines": []}

## What was found last for each story: its key -> {doc, version, result}.
static var _known: Dictionary = {}
## The saved block of each story looked at: its key -> {doc, saves, block}.
static var _saved: Dictionary = {}

## The lines of `after` (counted from 0) that are new or changed against
## `before`. Where lines were only taken away, the line now standing there is named.
static func lines(before: PackedStringArray, after: PackedStringArray) -> Array[int]:
	var out: Array[int] = []
	if after.is_empty(): return out
	var most := mini(before.size(), after.size())
	var head := 0
	while head < most and before[head] == after[head]: head += 1
	var tail := 0
	while tail < most - head and before[before.size() - 1 - tail] == after[after.size() - 1 - tail]: tail += 1
	var old := before.size() - head - tail
	var new := after.size() - head - tail
	if old == 0 and new == 0: return out
	if new == 0:
		out.append(mini(head, after.size() - 1))
		return out
	if old == 0 or old * new > PAIRS:
		for index in new: out.append(head + index)
		return out
	# The longest run of lines both have in common, between the first and the last change.
	var table: Array[PackedInt32Array] = []
	for row in old + 1:
		var cells := PackedInt32Array()
		cells.resize(new + 1)
		table.append(cells)
	for a in range(old - 1, -1, -1):
		var above := table[a + 1]
		var here := table[a]
		var line := before[head + a]
		for b in range(new - 1, -1, -1):
			here[b] = above[b + 1] + 1 if line == after[head + b] else maxi(above[b], here[b + 1])
		table[a] = here
	var seen: Dictionary = {}
	var a := 0
	var b := 0
	while a < old and b < new:
		if before[head + a] == after[head + b]:
			a += 1
			b += 1
		elif table[a + 1][b] >= table[a][b + 1]:
			seen[head + b] = true
			a += 1
		else:
			seen[head + b] = true
			b += 1
	while b < new:
		seen[head + b] = true
		b += 1
	if a < old: seen[mini(head + new, after.size() - 1)] = true
	for index: int in seen: out.append(index)
	out.sort()
	return out

## The story's block as the file holds it on disk, or null when the file as
## saved has no such story (a new one, or one whose first line changed). Only
## the stretch of the saved text around the story is read, not the whole file.
static func saved_block(row: Dictionary) -> Variant:
	var doc: PackDocument = row.doc
	var definition: FscParser.Definition = row.def
	# The saved text changes only when the file is saved: what was found in it is kept till then.
	var key := "%s|%s|%s|%s|%d|%s" % [doc.path, definition.type, definition.id, definition.mode, int(row.get("ordinal", 0)), doc.lines()[definition.line - 1] if definition.line >= 1 and definition.line <= doc.lines().size() else ""]
	var kept: Dictionary = _saved.get(key, {})
	if kept.get("doc", 0) == doc.get_instance_id() and kept.get("saves", -1) == doc.saves: return kept.block
	var block: Variant = _read_saved(row)
	if _saved.size() > 400: _saved.clear()
	_saved[key] = {"doc": doc.get_instance_id(), "saves": doc.saves, "block": block}
	return block

static func _read_saved(row: Dictionary) -> Variant:
	var doc: PackDocument = row.doc
	var definition: FscParser.Definition = row.def
	var all := doc.lines()
	if definition.line < 1 or definition.line > all.size(): return null
	var first := all[definition.line - 1]
	var saved := doc.original
	# The same first line, as often down the file as this story is among those of its name.
	var at := -1
	var from := 0
	for _time in int(row.get("ordinal", 0)) + 1:
		at = _line_start(saved, first, from)
		if at < 0: return null
		from = at + first.length()
	var reach := maxi(doc.block(definition).length() * 2, 4000)
	while true:
		var end := saved.length() if at + reach >= saved.length() else saved.find("\n", at + reach)
		if end < 0: end = saved.length()
		var piece := PackDocument.new(doc.path, false, saved.substr(at, end - at))
		# Reading a piece of the saved text is not a parse of the file: the count of those stays as it was.
		var counted := PackDocument.whole_parses
		var found := piece.definitions()
		PackDocument.whole_parses = counted
		if found.is_empty() or found[0].type != definition.type or found[0].id != definition.id or found[0].mode != definition.mode: return null
		# The story ends where the next one starts: a piece that holds only this one may have cut it short.
		if found.size() > 1 or end >= saved.length(): return piece.block(found[0])
		reach *= 4
	return null

## Where a line with exactly this text starts in `text`, at or after `from`, or -1.
static func _line_start(text: String, line: String, from: int) -> int:
	if from == 0 and (text == line or text.begins_with(line + "\n")): return 0
	var at := maxi(from - 1, 0)
	while true:
		at = text.find("\n" + line, at)
		if at < 0: return -1
		var after := at + 1 + line.length()
		if after >= text.length() or text[after] == "\n": return at + 1
		at += 1
	return -1

## What of a story is not saved: {changed, fresh, lines}. `fresh` says the saved
## file has no such story; `lines` are the lines of the file (counted from 1)
## that are new or changed, none for a fresh story (all of it is).
static func of(row: Dictionary) -> Dictionary:
	if row.is_empty(): return NONE
	var doc: PackDocument = row.doc
	if not doc.writable or not doc.dirty(): return NONE
	var definition: FscParser.Definition = row.def
	var key := "%s|%s|%s|%s|%d" % [doc.path, definition.type, definition.id, definition.mode, int(row.get("ordinal", 0))]
	var known: Dictionary = _known.get(key, {})
	if known.get("doc", 0) == doc.get_instance_id() and known.get("version", -1) == doc.version: return known.result
	var result := NONE
	var was: Variant = saved_block(row)
	if was == null: result = {"changed": true, "fresh": true, "lines": []}
	else:
		var now := doc.block(definition)
		if now != was:
			var changed: Array = []
			for index: int in lines(str(was).split("\n"), now.split("\n")): changed.append(definition.line + index)
			result = {"changed": true, "fresh": false, "lines": changed}
	if _known.size() > 400: _known.clear()
	_known[key] = {"doc": doc.get_instance_id(), "version": doc.version, "result": result}
	return result
