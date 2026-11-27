class_name AttributeBonusRow
extends VBoxContainer
## Named controls for the reversible attribute changes supported by conditions:
## the player's attributes, and for a condition in a fight the enemy's numbers
## and the player's fight bonuses.

signal edited

## What a row can change: [path, label], in the order offered.
static func targets() -> Array:
	var out: Array = []
	for stat: String in Game.ATTRIBUTES: out.append(["player." + stat, stat.capitalize()])
	for n: String in CombatSystem.ENEMY_NUMBERS: out.append(["enemy." + n, "In a fight: the enemy's " + n.replace("_", " ")])
	for n: String in CombatSystem.PLAYER_BONUSES: out.append(["fight." + n, "In a fight: the player's " + n.replace("_", " ")])
	return out

var attribute: OptionButton
var amount: SpinBox
var original := ""
var touched := false

func configure(source: String, writable: bool) -> void:
	original = source
	var effect := Effect.compile(source) if not source.is_empty() else {}
	var value: Dictionary = effect.get("amount", {})
	var paths: Array = targets().map(func(t: Array) -> String: return t[0])
	var simple: bool = source.is_empty() or (effect.get("op", "") == "change" and str(effect.get("path", "")) in paths and value.size() == 1 and value.get("value", {}).get("op", "") == "num")
	if simple and not source.is_empty():
		simple = absf(float(value.value.v)) <= 1000000 and float(value.value.v) == int(value.value.v)
	if not simple:
		add_child(AuthoringLayout.label(AuthoringCatalog.effect_label(source), 16))
		add_child(AuthoringLayout.label("Existing advanced effect · preserved unchanged", 13, true))
		return
	add_child(AuthoringLayout.label("What changes", 13, true))
	attribute = OptionButton.new()
	for t: Array in targets(): attribute.add_item(str(t[1]))
	attribute.select(paths.find(str(effect.path)) if not effect.is_empty() else 0)
	attribute.disabled = not writable
	add_child(attribute)
	add_child(AuthoringLayout.label("Change while active (negative numbers reduce it)", 13, true))
	amount = SpinBox.new()
	amount.min_value = -1000000
	amount.max_value = 1000000
	amount.value = int(effect.sign) * int(value.value.v) if not effect.is_empty() else 1
	amount.editable = writable
	add_child(amount)
	attribute.item_selected.connect(func(_index: int) -> void: touched = true; edited.emit())
	amount.value_changed.connect(func(_value: float) -> void: touched = true; edited.emit())
	var hint := AuthoringLayout.label("Stamina also changes health according to the game’s level and stamina rules.", 13, true)
	add_child(hint)
	hint.visible = paths[attribute.selected] == "player.stamina"
	attribute.item_selected.connect(func(index: int) -> void: hint.visible = paths[index] == "player.stamina")

func declaration() -> Dictionary:
	if not touched and not original.is_empty(): return {"spec": original}
	if amount == null: return {"spec": original}
	if int(amount.value) == 0: return {"error": "Choose a nonzero change."}
	var result := "%s %s %d" % [targets()[attribute.selected][0], "+" if amount.value > 0 else "-", absi(int(amount.value))]
	if Effect.compile(original).get("quiet", false): result += " quietly"
	return {"spec": result}
