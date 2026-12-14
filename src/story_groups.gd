class_name StoryGroups
extends RefCounted
## The stories of a large pack in groups, for the board of all stories: a group
## for each file, named by the file, with how many of its stories' ways lead
## into each other group. Nothing here changes a file.

## A pack with at most this many stories is drawn as a card for each story.
const SMALL := 40

## The groups, by name: [{key, title, rows, leads, led}]. `key` is the file,
## `rows` its stories in the file's order, `leads` the groups it leads to as
## [[their number, how many ways], …] with the most first, `led` how many ways
## lead into it from other groups.
static func build(workspace: PackWorkspace, stories: Array) -> Array[Dictionary]:
	var by_file: Dictionary = {}
	for row: Dictionary in stories:
		var path := str(row.doc.path)
		if not by_file.has(path): by_file[path] = {"key": path, "title": Wording.readable(path.get_file().get_basename()), "rows": [], "leads": [], "led": 0}
		by_file[path].rows.append(row)
	# Two files of one name, in two folders: the folder says which is which.
	var named: Dictionary = {}
	for path: String in by_file: named[by_file[path].title] = int(named.get(by_file[path].title, 0)) + 1
	for path: String in by_file:
		if int(named[by_file[path].title]) > 1: by_file[path].title += " (%s)" % path.get_base_dir().get_file()
	var out: Array[Dictionary] = []
	for path: String in by_file: out.append(by_file[path])
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.title).naturalnocasecmp_to(str(b.title)) < 0)
	var group_of_file: Dictionary = {}
	var group_of_story: Dictionary = {}
	for index in out.size():
		group_of_file[out[index].key] = index
		for row: Dictionary in out[index].rows:
			if not group_of_story.has(row.def.id): group_of_story[row.def.id] = index
	var counts: Array[Dictionary] = []
	for index in out.size(): counts.append({})
	for link: Dictionary in workspace.own_story_links():
		var from: int = group_of_file.get(str(link.from.doc.path), -1)
		var to: int = group_of_story.get(str(link.target), -1)
		if from < 0 or to < 0 or from == to: continue
		counts[from][to] = int(counts[from].get(to, 0)) + 1
		out[to].led = int(out[to].led) + 1
	for index in out.size():
		var leads: Array = []
		for to: int in counts[index]: leads.append([to, int(counts[index][to])])
		leads.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]) or (int(a[1]) == int(b[1]) and int(a[0]) < int(b[0])))
		out[index].leads = leads
	return out

## Which column each group stands in, from left to right as the groups lead to
## each other: [[numbers of the groups of the first column], …]. Groups that
## nothing leads to and that lead nowhere are not in it: see `alone`.
static func columns(groups: Array[Dictionary]) -> Array:
	var depth: Dictionary = {}
	var queue: Array[int] = []
	for index in groups.size():
		if int(groups[index].led) == 0 and not (groups[index].leads as Array).is_empty():
			depth[index] = 0
			queue.append(index)
	# A ring of groups that all lead to each other has no first one: the first by name starts it.
	var at := 0
	while true:
		while at < queue.size():
			var index := queue[at]
			at += 1
			for lead: Array in groups[index].leads:
				if depth.has(int(lead[0])): continue
				depth[int(lead[0])] = int(depth[index]) + 1
				queue.append(int(lead[0]))
		var left := -1
		for index in groups.size():
			if not depth.has(index) and (int(groups[index].led) > 0 or not (groups[index].leads as Array).is_empty()):
				left = index
				break
		if left < 0: break
		depth[left] = 0
		queue.append(left)
	var out: Array = []
	for index in groups.size():
		if not depth.has(index): continue
		while out.size() <= int(depth[index]): out.append([])
		out[int(depth[index])].append(index)
	return out

## The groups with no way to or from another group, by number.
static func alone(groups: Array[Dictionary]) -> Array:
	var out: Array = []
	for index in groups.size():
		if int(groups[index].led) == 0 and (groups[index].leads as Array).is_empty(): out.append(index)
	return out
