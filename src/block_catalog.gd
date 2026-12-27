class_name BlockCatalog
extends RefCounted
## Author-facing sentences over the engine's compilers. Never a second grammar:
## an entry only reads a line when the engine's first matching rule is the
## entry's rule and rendering the read slots gives the same line back.
##
## Row: [id, category, sentence, pattern, search words, context, help].
## The rule is the id up to its first dot. In a pattern, {name:kind=default}
## is a slot (kind defaults to the name) and [ ... ] is an optional part, left
## out when its slots are empty. Slots named _x keep a spelling (turn / turns)
## and are not shown. Kinds: a content type, who, word.<list>, int, amount,
## expr, exprs, text, quoted, value[.flag|number|text|time|states|list],
## script, phrase.<list>, ids.<type>, stage, result, state, option,
## a|b|c (choice), @table (choice with labels) and ?words (a switch).

const CATEGORY_ICONS := {
	"Memory": "🔢", "Items": "🎒", "Places": "📍", "People": "👤", "Companions": "🐾", "Health": "❤",
	"Events": "⚡", "Quests": "🏁", "Body": "🧬", "Creatures": "♞", "Fights": "⚔", "Intimacy": "♥",
	"Pregnancy": "🍼", "Time": "⏳", "Lists": "☰", "Ask": "✎", "Endings": "✦", "Chance": "🎲", "World": "🧭", "Supporters": "🔑",
}

const CONTEXT_REASONS := {
	"fight": "Fight actions only work in a creature's fight stories or inside a fight.",
	"item_use": "This only works in an item's use story.",
	"leaving": "This only works in an event found when leaving a place.",
	"encounter": "This only works in a creature's encounter story.",
	"event": "This only works in an event's story.",
	"companion": "This only works in a companion's summon or dismiss story.",
	"hidden": "Another spelling of an action offered above.",
}

const CHOICES := {
	"is": [["is", "is"], ["is not", "is not"]],
	"are": [["are", "are"], ["are not", "are not"]],
	"holds": [["is", "has"], ["is not", "does not have"]],
	"has": [["has", "has"], ["does not have", "does not have"]],
	"cmp": [[">=", "at least"], [">", "more than"], ["=", "exactly"], ["!=", "anything but"], ["<", "less than"], ["<=", "at most"]],
	"set_how": [["=", "becomes"], ["+", "goes up by"], ["-", "goes down by"]],
	"part": [["head", "head"], ["face", "face"], ["torso", "torso"], ["body", "body"], ["back", "back"], ["arms", "arms"], ["legs", "legs"], ["ass", "rear"], ["tail", "tail"], ["cock", "cock"], ["cunt", "cunt"], ["skin", "skin"]],
	"has_part": [["head", "head"], ["torso", "torso"], ["back", "back"], ["arms", "arms"], ["legs", "legs"], ["ass", "rear"], ["tail", "tail"], ["cock", "cock"], ["cunt", "cunt"], ["balls", "balls"], ["breasts", "breasts"]],
	"infect_part": [["head", "head"], ["torso", "torso"], ["body", "body"], ["skin", "skin"], ["tail", "tail"], ["cock", "cock"], ["cunt", "cunt"], ["face", "face"]],
	"wear_slot": [["head", "head"], ["hair", "hair"], ["eyes", "eyes"], ["face", "face"], ["neck", "neck"], ["back", "back"], ["body", "body"], ["chest", "chest"], ["breast", "breast"], ["stomach", "stomach"], ["arms", "arms"], ["hands", "hands"], ["legs", "legs"], ["waist", "waist"], ["crotch", "crotch"], ["feet", "feet"]],
	"attribute": [["strength", "strength"], ["dexterity", "dexterity"], ["stamina", "stamina"], ["perception", "perception"], ["intelligence", "intelligence"], ["charisma", "charisma"]],
	"creature_number": [["damage", "damage"], ["level", "level"], ["hp", "health"], ["libido", "libido"], ["hit bonus", "hit bonus"], ["dodge bonus", "dodge bonus"], ["scale", "size"], ["strength", "strength"], ["dexterity", "dexterity"], ["stamina", "stamina"], ["perception", "perception"], ["intelligence", "intelligence"], ["charisma", "charisma"]],
	"creature_field": [["found in", "is found in"], ["infectious", "is infectious"], ["gender", "has the gender"], ["variant", "uses the variant"], ["loot", "drops"], ["special", "has the special rule"], ["image", "uses the picture"], ["title", "is titled"], ["strike with", "strikes with"], ["name known", "has its name known"], ["unique", "is unique"]],
	"form_number": [["cock count", "number of cocks"], ["cock length", "cock length"], ["ball size", "ball size"], ["cunt count", "number of cunts"], ["cunt depth", "cunt depth"], ["cunt tightness", "cunt tightness"], ["breast size", "breast size"], ["male breast size", "male breast size"], ["nipple count", "number of nipples"]],
	"fight_result": [["won", "won"], ["lost", "lost"], ["fled", "fled from"], ["won by fighting", "won by fighting"], ["won by seduction", "won by seduction"], ["won by vore", "won by vore"], ["won by unbirth", "won by unbirth"], ["lost by injury", "lost by injury"], ["lost by lust", "lost by lust"], ["lost by submitting", "lost by submitting"]],
	"quest_rel": [["reached", "has reached"], ["is", "is exactly at"], ["is not", "is not at"], ["has not reached", "has not reached"], ["is before", "is before"]],
	"level_rel": [["is", "is"], ["is not", "is not"], ["is at least", "is at least"], ["is at most", "is at most"]],
	"wears": [["wears", "wears"], ["does not wear", "does not wear"], ["wields", "wields"], ["does not wield", "does not wield"]],
	"pregnancy": [["impregnation chance", "A chance of pregnancy"], ["impregnate", "A certain pregnancy"]],
	"end_state": [["dies", "dies"], ["is imprisoned", "is imprisoned"], ["leaves", "leaves the city"]],
	"captivity": [["end", "End"], ["escape", "Escape from"]],
	"vore": [["vore", "Swallow"], ["unbirth", "Unbirth"]],
	"armor": [["ignoring armor", "ignoring armor"], ["through half armor", "through half the armor"], ["without shield", "ignoring the shield"]],
	"player_move": [["attack enemy", "attacks the enemy"], ["try to flee", "tries to flee"]],
	"sort": [["random", "a shuffled"], ["reverse", "reverse"]],
	"tag_how": [["+", "gains"], ["-", "loses"]],
	"companions": [["each tamed companion", "each tamed companion"], ["all companions", "every character that can follow the player"]],
	"picked": [["an", "An"], ["no", "No"]],
	"creature_gender": [["neuter", "neuter"], ["male neuter", "male neuter"], ["female neuter", "female neuter"], ["male", "male"], ["female", "female"], ["herm", "herm"], ["shemale", "shemale"], ["male herm", "male herm"], ["cuntboy", "cuntboy"], ["variable", "variable"]],
}

## Suggestions for open words. The engine accepts any word here.
const WORDS := {
	"body_part": BodySystem.PARTS,
	"direction": ["north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest", "up", "down", "inside", "outside"],
	"act": ["vaginal", "anal", "oral_cock", "oral_pussy", "vaginal_toy", "anal_toy", "oral_toy", "stroking", "facial", "frottage", "grinding", "spanking", "other"],
	"stat": ["humanity", "libido", "morale", "score", "xp", "hunger", "thirst", "hp", "strength", "dexterity", "stamina", "charisma", "intelligence", "perception"],
	"adjective": ["male", "female", "herm", "neuter", "naked", "pure", "companion", "tamed", "here", "resolved", "active", "pregnant", "captive", "fighting", "in an event", "male preferred", "female preferred", "herm preferred", "barecrotch", "barechest", "barefoot", "virgin", "anal virgin", "oral virgin", "explorable", "locked", "unlocked", "dead", "imprisoned", "gone"],
	"cause": ["dead", "imprisoned", "left"],
}

## The times of day a condition can ask for: day, night and the engine's own
## times in the order of the day. The game's check refuses any other word.
static func time_words() -> Array:
	var out: Array = ["day", "night"]
	var times: Array = Game.TIME_SLOTS.duplicate()
	times.reverse()
	for time: String in times:
		if time not in out: out.append(time)
	return out

const ACTIONS := [
	# Memory: flags, counters, texts, times, stages.
	["set.yes", "Memory", "Remember: {value}", "{value:value.flag} = yes", "remember flag yes true set mark met", "", "Remember something as yes. Conditions can check it later."],
	["set.no", "Memory", "No longer remember: {value}", "{value:value.flag} = no", "forget flag no false clear unset", "", "Set something remembered back to no."],
	["set.true", "Memory", "Remember: {value}", "{value:value.flag} = true", "", "hidden"],
	["set.false", "Memory", "No longer remember: {value}", "{value:value.flag} = false", "", "hidden"],
	["set.now", "Time", "Remember the time now in {value}", "{value:value.time} = now", "time now record cooldown last visit", "", "Record the current moment. \"Turns have passed since\" conditions read it."],
	["set.ago", "Time", "Set the time {value} to {turns} turns ago", "{value:value.time} = {turns:expr=8} {_s:turns|turn} ago", "time ago earlier past"],
	["set.ahead", "Time", "Set the time {value} to {turns} turns from now", "{value:value.time} = in {turns:expr=8} {_s:turns|turn}", "time later future"],
	["child_random", "Pregnancy", "Draw the child's {what} at random", "child.{what:gender|personality} = random", "child random gender personality"],
	["set.range", "Memory", "Set {value} to a random number from {low} to {high}", "{value:value.number} = {low:expr=1} to {high:expr=6}", "random roll dice range counter", "", "Pick a whole number in the range, both ends included."],
	["set.text", "Memory", "Set {value} to the text \"{text}\"", "{value:value.text} = \"{text:quoted}\"", "text name word write"],
	["set.number", "Memory", "Set {value} to {number}", "{value:value.number} = {number:int=1}", "set counter number value exact"],
	["set.state", "Memory", "Set {value} to {state}", "{value:value.states} = {state:state}", "stage mood state step set"],
	["set.calc", "Memory", "Set {value} to {to}", "{value:value} = {to:expr}", "calculate formula copy value", "", "Set a value from another value or a calculation."],
	["change.add", "Memory", "{value} goes up by {amount}", "{value:value.number} + {amount:amount=1}", "raise add increase counter trust romance love relationship plus more"],
	["change.sub", "Memory", "{value} goes down by {amount}", "{value:value.number} - {amount:amount=1}", "lower subtract decrease counter minus less"],
	["change.boost", "Memory", "{value} gets a boost of {amount}", "{value:value.number} boost {amount:amount=1}", "raise boost feat more less counter libido", "", "Like “goes up by”, but the value's own rule says what it comes to: a feat can make it more or less. For a value without such a rule it is the same."],
	["change.loss", "Memory", "{value} takes a loss of {amount}", "{value:value.number} loss {amount:amount=1}", "lower loss feat more less counter libido", "", "Like “goes down by”, but the value's own rule says what it comes to: a feat can make it more or less. For a value without such a rule it is the same."],
	["stat.boost", "Health", "The player's {stat} gets a boost of {amount}", "{stat:word.stat} boost {amount:amount=1}", "libido boost raise feat", "", "Like “goes up by”, but the value's own rule says what it comes to: a feat can make it more or less."],
	["stat.loss", "Health", "The player's {stat} takes a loss of {amount}", "{stat:word.stat} loss {amount:amount=1}", "libido loss lower feat", "", "Like “goes down by”, but the value's own rule says what it comes to: a feat can make it more or less."],
	["stat.add", "Health", "The player's {stat} goes up by {amount}", "{stat:word.stat} + {amount:amount=1}", "humanity libido morale score xp experience raise"],
	["stat.sub", "Health", "The player's {stat} goes down by {amount}", "{stat:word.stat} - {amount:amount=1}", "humanity libido morale score lower"],
	["shift_time", "Time", "Move the time {value} {direction} by {turns} turns", "{value:value.time} {direction:earlier|later} by {turns:expr=2} {_s:turns|turn}", "time shift earlier later"],
	["spend", "Time", "{turns} turns pass", "spend {turns:int=1} {_s:turn|turns}", "time pass wait turns hours spend"],
	["schedule", "Time", "Play {scene} after {actions} more player actions", "schedule {scene:script} after {actions:int=3} {_s:actions|action}", "later delay schedule timer"],
	["extend_game", "Time", "Extend the game by {turns} turns", "extend game by {turns:expr=24} {_s:turns|turn}", "extend deadline game length"],
	# Lists.
	["list_add", "Lists", "Add {items} to the list {list}[ ({absent})]", "add {items:exprs=1} to {list:value.list}[ {absent:?if absent}]", "list add append collect"],
	["list_remove_entry", "Lists", "Remove entry number {index} from the list {list}", "remove entry {index:expr=1} from {list:value.list}", "list remove entry position"],
	["list_remove", "Lists", "Remove {items} from the list {list}", "remove {items:exprs=1} from {list:value.list}", "list remove delete"],
	["list_clear", "Lists", "Empty the list {list}", "clear {list:value.list}", "list clear empty reset"],
	["list_sort", "Lists", "Put the list {list} in[ {order}] order", "sort {list:value.list}[ in {order:@sort} order]", "list sort shuffle random reverse"],
	# Items.
	["give_one", "Items", "Give one of these at random: {items}", "give one of {items:ids.item}", "give random item one of loot"],
	["give", "Items", "Give {item}[ × {amount}]", "give {item:item}[ {amount:amount}]", "give item add inventory reward loot find", "", "Put an item in the player's inventory."],
	["give.held", "Items", "Give the item named in {value}[ × {amount}]", "give {value:value}[ {amount:amount}]", "give chosen item value"],
	["take_all", "Items", "Take away every {item}", "take all {item:item}", "take all remove every item"],
	["take", "Items", "Take away {item}[ × {amount}]", "take {item:item}[ {amount:amount}]", "take remove item lose pay cost inventory"],
	["take.held", "Items", "Take away the item named in {value}[ × {amount}]", "take {value:value}[ {amount:amount}]", "take chosen item value"],
	["use_item", "Items", "Use {item} right away", "use {item:item}", "use eat drink item now"],
	["remove_slot", "Items", "Take off whatever is worn on the {slot}", "remove whatever is worn on {slot:@wear_slot}", "undress take off clothing slot"],
	["gear.wear", "Items", "Put on {item}", "wear {item:item}", "wear put on clothing equip"],
	["gear.remove", "Items", "Take off {item}", "remove {item:item}", "remove take off clothing unequip"],
	["gear.wield", "Items", "Wield {item}", "wield {item:item}", "wield weapon equip"],
	["unwield", "Items", "Put away the wielded weapon", "unwield", "unwield weapon put away"],
	["put", "Items", "Leave {item}[ × {count}] lying in {place}", "put {item:item}[ {count:int}] in {place:location}", "put drop leave item place ground"],
	["remove_from", "Items", "Remove [{count} of ]{item} lying in {place}", "remove {item:item}[ {count:int}] from {place:location}", "remove item from place ground"],
	["item_strain", "Items", "{item} now mutates toward {form}", "item {item:item} infects as {form:form}", "item infection strain food mutation"],
	["cancel_use", "Items", "Keep the item (it is not used up)", "cancel use", "keep item not consumed cancel use", "item_use", "The item stays in the inventory after this use."],
	# Places and the map.
	["go", "Places", "Move the player to {place}", "go to {place:location}", "teleport go move travel place send", "", "The player arrives at the place when this story ends."],
	["discover", "Places", "Discover {place} (it appears on the map)", "discover {place:location}", "discover reveal map travel unlock place"],
	["forget", "Places", "Forget {place} (it leaves the map)", "forget {place:location}", "forget hide map place"],
	["lock.unlock", "Places", "Unlock {door}", "unlock {door:door}", "unlock door open key"],
	["lock.lock", "Places", "Lock {door}", "lock {door:door}", "lock door close key"],
	["change_exit", "Places", "The {direction} exit of {place} now leads to {to}", "change {direction:word.direction} exit of {place:location} to {to:location}", "exit path change map connect block"],
	["continue_moving", "Places", "The player walks on (continue the move)", "continue moving", "leaving continue moving walk on", "leaving", "In an event found when leaving a place: let the player leave after all."],
	["move.player", "People", "{who} goes along with the player", "move {who:who} to player", "move follow along with player accompany join go", "", "From now on the character is wherever the player is, to talk to and look at, until it is moved elsewhere."],
	["move", "People", "Move {who} to {place}", "move {who:who} to {place:location}", "move person character place send"],
	["lives_at", "People", "{who} now lives at {place}", "{who:character} lives at {place:location}", "home lives move house character"],
	# People.
	["trait.add", "People", "{who} gains the trait {trait}", "{who:who} trait + {trait:word.trait}", "trait add personality mark character"],
	["trait.remove", "People", "{who} loses the trait {trait}", "{who:who} trait - {trait:word.trait}", "trait remove character"],
	["feat.add", "People", "The player gains the feat {feat}", "feat + {feat:feat}", "feat grant gain perk ability", "", "The feat's “gained” story plays, as for a feat chosen at a level-up; quietly only adds the feat."],
	["feat.remove", "People", "The player loses the feat {feat}", "feat - {feat:feat}", "feat remove lose perk"],
	["choose_feat", "People", "The player chooses a feat from {group}", "choose feat {group:word.feat_group}", "feat choose pick perk"],
	["character_image", "People", "{who}'s picture becomes {image}", "character {who:character} image {image:image}", "portrait picture image change character"],
	["place_image", "Places", "The picture of {place} becomes {image}", "place {place:location} image {image:image}", "place location picture image change"],
	["open_cheats", "World", "Open the Cheats window[ at the tab {tab}]", "open cheats[ at {tab:text}]", "cheats window open tab menu", "", "It opens once the story is over. Without a tab it opens at the first."],
	["character_pronouns", "People", "Refer to {who} as {pronouns}", "character {who:character} pronouns {pronouns:he|she|they|it|by body|default}", "pronouns he she they character"],
	["check_level", "People", "Check for a level up now", "check level", "level up experience"],
	["set_level", "World", "Set the content level {level} to {option}", "level {level:level} = {option:option}", "content level setting preference"],
	# Companions.
	["companion.add", "Companions", "{who} joins the party", "companion + {who:character}", "companion join party follow recruit"],
	["companion.remove", "Companions", "{who} leaves the party", "companion - {who:character}", "companion leave party dismiss"],
	["tame.tame", "Companions", "{who} can now be summoned", "tame {who:character}", "tame pet summon companion"],
	["tame.untame", "Companions", "{who} can no longer be summoned", "untame {who:character}", "untame release pet"],
	["summon.summon", "Companions", "Summon {who}", "summon {who:character}", "summon call companion pet"],
	["summon.dismiss", "Companions", "Dismiss {who}", "dismiss {who:character}", "dismiss send away companion"],
	["cancel_companion", "Companions", "Cancel this {what}", "cancel {what:summon|dismiss}", "cancel summon dismiss", "companion"],
	["companion_level", "Companions", "{who} gains a level", "level up {who:character}", "companion level up"],
	["send_children", "Pregnancy", "Send the children at {from} to {to}", "send children from {from:word.home} to {to:word.home}", "children send move home"],
	# Health and needs.
	["survival.heal", "Health", "Restore health by {amount}", "heal {amount:amount=10}", "heal health hp cure restore", "", "Restore health, up to the maximum."],
	["survival.hurt", "Health", "Deal {amount} damage to the player", "hurt {amount:amount=5}", "damage hurt harm injure health hp"],
	["survival.eat", "Health", "Restore hunger by {amount}", "eat {amount:amount=10}", "food eat hunger feed"],
	["survival.drink", "Health", "Restore thirst by {amount}", "drink {amount:amount=10}", "drink thirst water"],
	["condition", "Health", "Apply {condition} for {turns} {unit}", "condition {condition:condition} for {turns:int=3} {unit:turns|turn|hours|hour|rounds|round}", "condition bonus buff effect temporary duration rounds fight rage", "", "Turns and hours pass in the world; rounds are the player's turns in a fight, and such a condition ends with the fight."],
	["condition.enemy", "Fights", "Put {condition} on the enemy for {turns} rounds", "enemy condition {condition:condition} for {turns:int=3} {_u:rounds|round}", "enemy condition burning poison stun bleed weaken debuff rounds", "fight", "Lasts the enemy's next turns in this fight: the condition's each-round story plays at the start of each, and a condition that skips turns stuns it."],
	["end_condition", "Health", "End the condition {condition} now", "end condition {condition:condition}", "condition end stop remove cure buff", "", "Ends a condition at once and takes back what it gave while active; its ending story plays unless quietly."],
	["end_condition.enemy", "Fights", "End the enemy's condition {condition} now", "end enemy condition {condition:condition}", "enemy condition end stop remove cure", "fight", "Ends a condition on the enemy at once and takes back what it gave while active."],
	["meter.add", "Health", "The meter {meter} goes up by {amount}", "meter {meter:meter} + {amount:amount=1}", "meter raise gauge"],
	["meter.sub", "Health", "The meter {meter} goes down by {amount}", "meter {meter:meter} - {amount:amount=1}", "meter lower gauge"],
	["resize", "Body", "Resize the player to size {size}", "resize to {size:1|2|3|4|5}", "size scale grow shrink resize"],
	# Events and quests.
	["resolve", "Events", "Finish this event", "resolve", "finish resolve done event complete end", "event", "The event will not be found again."],
	["resolve.other", "Events", "Finish the event {event}", "resolve {event:event}", "finish resolve another event"],
	["unresolve", "Events", "Let the event {event} happen again", "unresolve {event:event}", "unresolve again repeat event reopen"],
	["outcome_of", "Events", "Record the result {result} for {event}", "outcome {result:result} of {event:event}", "outcome result record event"],
	["outcome", "Events", "Record the result {result}", "outcome {result:result}", "outcome result record this event", "event", "Later stories can check this event's result."],
	["activate.on", "Events", "Turn on the event {event}", "activate {event:event}", "activate enable turn on event"],
	["activate.off", "Events", "Turn off the event {event}", "deactivate {event:event}", "deactivate disable turn off event"],
	["quest", "Quests", "Set the quest {quest} to {stage}", "quest {quest:quest} = {stage:stage}", "quest stage progress advance journal"],
	# Body.
	["infect_part", "Body", "Spread the form of the player's {part}", "infect with player {part:@infect_part}", "infect spread own form part"],
	["infect_picked", "Body", "Mutate toward the picked creature[ ({keep})]", "infect picked creature[ {keep:?keeping sex}]", "infect mutate picked random creature"],
	["pick", "Body", "Pick a random [{infectious} ]creature[ tagged {tag}][ {where}][, favoring {favoring}][ ({meeting})]", "pick random [{infectious:?infectious} ]creature[ tagged {tag:word.tag}][ {where:nearby or outside|nearby|anywhere}][ favoring {favoring:ids.creature}][ {meeting:?as a meeting}]", "pick random creature choose infectious meeting", "", "Any creature of the zone, of any level and time of day; “infectious” leaves out creatures that never infect; “as a meeting” picks as a random meeting does (its level limit, time of day and kindred)."],
	["pick.zone", "Body", "Pick a random creature[ tagged {tag}] found in {zone}[, favoring {favoring}]", "pick random creature[ tagged {tag:word.tag}] in {zone:zone}[ favoring {favoring:ids.creature}]", "pick random creature area zone"],
	["infect", "Body", "Mutate toward {form}[, {times} times][ ({keep})][ ({anyway})]", "infect {form:form}[ {times:amount} {_s:times|time}][ {keep:?keeping sex}][ {anyway:?even if not infectious}]", "mutate infect transform body form change", "", "One step of gradual change toward a form. A creature that does not infect, or a banned one, changes nothing unless “even if not infectious” is on."],
	["infect.held", "Body", "Mutate toward the form kept in {value}[, {times} times][ ({keep})][ ({anyway})]", "infect {value:value.text}[ {times:amount} {_s:times|time}][ {keep:?keeping sex}][ {anyway:?even if not infectious}]", "mutate infect chosen kept form"],
	["transform", "Body", "Transform completely into {form}", "transform into {form:form}", "transform full body form become"],
	["transform_part", "Body", "The player's {part} becomes {form}", "transform {part:@part} into {form:form}", "transform part head tail skin body"],
	["transform_part.held", "Body", "The player's {part} becomes the form named in {value}", "transform {part:@part} into {value:value}", "transform part saved form"],
	["reset_human", "Body", "Reset the body to human", "reset to human", "human reset cure restore body"],
	["grow", "Body", "The player's {part} grows by {amount}", "grow {part:cock|balls|breasts} by {amount:amount=1}", "grow bigger size"],
	["sex_change", "Body", "Run the {what} change[ toward {form}][ ({keep})]", "{what:sex|breast} change[ toward {form:form}][ {keep:?keeping cock}]", "sex change gender breast"],
	["form_number", "Body", "The form {form}'s {what} becomes {to}", "form {form:form} {what:@form_number} = {to:expr}", "form size count length"],
	["form_sex", "Body", "The form {form} now gives the sex {sex}", "form {form:form} sex {sex:male|female|herm|neuter|unchanged}", "form sex gender"],
	# Creatures.
	["creature_number", "Creatures", "{creature}'s {field} {how} {amount}", "creature {creature:creature} {field:@creature_number} {how:@set_how} {amount:amount=1}", "creature stronger weaker damage health level"],
	["creature_change.found", "Creatures", "{creature} is now found in {zones}", "creature {creature:creature} found in {zones:ids.zone}", "creature area zone found roam move"],
	["creature_change.infectious", "Creatures", "{creature} is now infectious: {yes}", "creature {creature:creature} infectious {yes:yes|no}", "creature infectious"],
	["creature_change.known", "Creatures", "The name of {creature} is now known: {yes}", "creature {creature:creature} name known {yes:yes|no}", "creature name known"],
	["creature_change.unique", "Creatures", "{creature} is now unique: {yes}", "creature {creature:creature} unique {yes:yes|no}", "creature unique"],
	["creature_change.gender", "Creatures", "{creature} now has the gender {gender}", "creature {creature:creature} gender {gender:@creature_gender}", "creature gender sex"],
	["creature_change.variant", "Creatures", "{creature} now appears as its variant {variant}", "creature {creature:creature} variant {variant:word.variant}", "creature variant version"],
	["creature_change.loot", "Creatures", "{creature} now drops {item}[ ({chance}% of the time)]", "creature {creature:creature} loot {item:item}[ {chance:int}%]", "creature loot drop item"],
	["creature_change.image", "Creatures", "{creature}'s picture becomes {image}", "creature {creature:creature} image {image:image}", "creature picture image"],
	["creature_change.strike", "Creatures", "{creature} now strikes with {stat}", "creature {creature:creature} strike with {stat:@attribute}", "creature strike attribute"],
	["creature_change", "Creatures", "{creature} now {field} {value}", "creature {creature:creature} {field:@creature_field} {value:plain}", "creature title special change"],
	["hunt_extra", "Creatures", "{creature} may turn up in this hunt[, {times} times]", "hunt may meet {creature:creature}[ {times:amount} {_s:times|time}]", "hunt hunting join draw creature hunts the player", "", "In a story that plays when the player hunts: puts a creature into the draw of that hunt."],
	["meeting_extra", "Creatures", "{creature} may turn up in this random meeting[, {times} times]", "meeting may meet {creature:creature}[ {times:amount} {_s:times|time}]", "meeting random encounter join draw creature follows the player anywhere", "", "In a hook at the moment “random meeting”: puts a creature from anywhere into the draw of that meeting (something that follows the player wherever they go)."],
	# Intimacy and pregnancy.
	["sex", "Intimacy", "Record sex: {taker} receives {act} from {giver}", "sex {taker:who} receives {act:word.act} from {giver:who}", "sex intimacy virginity partner record", "", "Records the act for virginity, partners and pregnancy chances."],
	["impregnate", "Pregnancy", "{how}[ ({kind})][ by {father}][ ({eggs})]", "{how:@pregnancy}[ {kind:female|male|self}][ by {father:father}][ {eggs:?with eggs}]", "pregnancy impregnate chance father eggs"],
	["impregnate.held", "Pregnancy", "{how}[ ({kind})] by the creature kept in {value}[ ({eggs})]", "{how:@pregnancy}[ {kind:female|male|self}] by {value:value.text}[ {eggs:?with eggs}]", "pregnancy impregnate chance father chosen kept"],
	["pregnancy_step", "Pregnancy", "Pregnancy step: {step}", "{step:accept pregnancy|give birth|record child}", "pregnancy birth child record"],
	["each_child", "Pregnancy", "For each child[ at {home}], play {scene}", "for each child[ at {home:word.home}] play {scene:script}", "children each play"],
	["new_child", "Pregnancy", "Start a new story child", "new child", "child new story"],
	["end_pregnancy", "Pregnancy", "End the pregnancy without a birth", "end pregnancy", "pregnancy end stop"],
	["pregnancy_faster", "Pregnancy", "Speed up the pregnancy by {turns}", "pregnancy faster by {turns:int=1}", "pregnancy faster speed"],
	["vore", "Fights", "{kind} the enemy", "{kind:@vore} enemy", "vore swallow unbirth enemy", "fight"],
	["unbirth_of", "Pregnancy", "Start an unbirth pregnancy of {creature}", "unbirth pregnancy {_s:of|with} {creature:creature}", "unbirth pregnancy creature"],
	["vore_step", "Fights", "Vore step: {step}", "{step:absorb enemy stat|infect enemy|unbirth pregnancy}", "vore absorb infect", "fight"],
	["end_heat", "Body", "End heat now", "end heat", "heat end stop"],
	["reset_heat", "Body", "Reset the heat cycle", "reset heat", "heat reset cycle"],
	["drive_heat", "Body", "Bring heat on[ ({now})]", "drive heat[ {now:?now}]", "heat start sooner"],
	["extend_heat", "Body", "Extend heat by {turns} turns", "extend heat by {turns:int=3} {_s:turns|turn}", "heat longer extend"],
	["end_captivity", "World", "{how} captivity", "{how:@captivity} captivity", "captivity escape end free prison"],
	# Fights.
	["no_fight", "Fights", "End this encounter without a fight", "no fight", "cancel fight peaceful encounter leave", "encounter", "In a creature's encounter story: no fight follows."],
	["enemy_attack", "Fights", "The enemy attacks[ with {percent}% of its damage]", "enemy attack[ {percent:int}%]", "enemy attack hit", "fight"],
	["enemy_strike", "Fights", "The enemy strikes[ at {percent}% of its damage][, {armor}]", "enemy strike[ {percent:int}%][ {armor:@armor}]", "enemy strike hit damage armor", "fight"],
	["enemy_strike.for", "Fights", "The enemy strikes for {amount} damage[, {armor}]", "enemy strike for {amount:amount=5}[ {armor:@armor}]", "enemy strike fixed damage armor", "fight"],
	["fight_result.lose", "Fights", "The player loses the fight[ by {how}]", "lose fight[ by {how:lust|injury|submitting}]", "lose fight end defeat", "fight"],
	["fight_result.win", "Fights", "The player wins the fight[ by {how}]", "win fight[ by {how:seduction|fighting}]", "win fight end victory", "fight"],
	["player_move", "Fights", "The player {move}", "{move:@player_move}", "player attack flee move", "fight"],
	["infects_as", "Fights", "This fight infects as {creature}", "this fight infects as {creature:creature}", "fight infection strain", "fight"],
	["infects_as_part", "Fights", "This fight infects as the creature of the player's {part}", "this fight infects as player {part:@infect_part}", "fight infection strain part body own", "fight", "The strain the player's chosen body part already has decides what this fight, or a meal after it, infects with."],
	["no_infection", "Fights", "This fight does not infect", "this fight does not infect", "fight no infection safe", "fight"],
	["no_aftermath", "Fights", "Leave out the beaten creature's scene", "no aftermath", "skip after fight scene defeated aftermath control", "fight", "In the fight rules' story before the aftermath: the creature's scene after its defeat does not play."],
	# Lists, companions, moments, collections and gear in play.
	["list_set", "Lists", "Replace entry number {index} of the list {list} with {to}", "entry {index:expr=1} of {list:value.list} = {to:expr=1}", "list entry replace change position", "", "Puts another number or text in one place of a list. Entry 1 is the first."],
	["tame_all", "Companions", "Every companion can now be summoned", "tame all companions", "tame all companions pets summon everyone"],
	["each_companion", "Companions", "For each companion in the party, play {scene}", "for each companion play {scene:script}", "each every companion party play train", "", "Plays the story once for each party member, at once and without stopping for the player. In it, the companion's values are the one whose turn it is."],
	["each_companion_of", "Companions", "For {which}, play {scene}", "for {which:@companions} play {scene:script}", "each every tamed all companions play", "", "Plays the story once for each of them, at once and without stopping for the player: responses and fights do not work in it."],
	["moment", "Events", "Raise the moment {moment} (hooks that wait for it play here)", "moment {moment:phrase.moment}", "moment hook signal raise other packs add", "", "A moment is a named point in a story. Any pack can add a hook that plays when it is raised, so another author can add text or actions here without changing this story."],
	["random_loot.give", "Items", "Give the player the loot of a {which} creature", "give loot of {which:random|picked} creature", "loot random creature give drop reward"],
	["random_loot.keep", "Items", "Keep the loot of a {which} creature in {value}", "{value:value.text} = loot of {which:random|picked} creature", "loot random creature remember keep"],
	["collect", "Items", "Add [{count} of ]{thing} to the collection {collection}", "collect [{count:expr} of ]{thing:token} in {collection:collection}", "collect collection sample add vial"],
	["discard_everything", "Items", "Empty the collection {collection}", "discard everything from {collection:collection}", "collection empty clear discard all"],
	["discard", "Items", "Take [{count} of ]{thing} out of the collection {collection}", "discard [{count:expr} of ]{thing:token} from {collection:collection}", "collection discard remove take out"],
	["gear_number", "Items", "The item {item}'s {field} {how} {amount}", "item {item:item} {field:damage|hit bonus|armor|effectiveness} {how:@set_how} {amount:amount=1}", "item weapon armor damage stronger sharpen improve upgrade", "", "Changes a weapon's or armor's numbers from now on. It is saved with the game."],
	["gear_number.held", "Items", "The item kept in {value}: its {field} {how} {amount}", "item {value:value.text} {field:damage|hit bonus|armor|effectiveness} {how:@set_how} {amount:amount=1}", "item chosen weapon armor damage improve upgrade"],
	["ask_gear", "Ask", "Ask the player to choose a carried {kind}, kept in {value}: {prompt}", "ask {value:value.text} as {kind:weapon or armor|weapon|armor}: {prompt:text}", "ask choose weapon armor gear pick"],
	["world:ask_creature", "Ask", "Ask the player to choose a creature they have met, kept in {value}: {prompt}", "ask {value:value.text} as creature met: {prompt:text}", "ask choose creature met shift"],
	["world:cancel_pick_up", "Items", "The item stays on the ground (the pick-up is refused)", "cancel pick up", "cancel pick up refuse take ground", "", "For a hook that plays before an item is picked up."],
	# Fights and creatures in play.
	["fight:end", "Fights", "End the fight with no winner", "end fight", "end stop abort fight no winner", "fight", "The fight stops at once: no experience, loot or infection. The fight's \"ended\" part plays, else its \"fled\" part."],
	["fight:no_second", "Fights", "The second fight does not come", "no second fight", "second fight cancel another"],
	["fight:cancel_blow", "Fights", "This turn's blow does no damage", "cancel blow", "cancel blow damage block miss", "fight"],
	["fight:flee", "Fights", "This escape attempt {result} (no roll)", "flee {result:succeeds|fails}", "flee escape run away succeeds fails certain", "fight", "For the combat rules' part before an escape attempt. The usual words are not said, so say what happens."],
	["fight:counts_as", "Fights", "This fight counts as {result}", "this fight counts as {result:won by fighting|won by seduction|lost by injury|lost by lust|lost by submitting}", "fight result counts won lost outcome", "fight"],
	["fight:becomes", "Fights", "The enemy becomes {creature} (a second stage)", "enemy becomes {creature:creature}", "enemy becomes second stage transform boss phase", "fight"],
	["fight:tag.creature", "Creatures", "{creature} {how} the tags {tags}", "creature {creature:creature} tag {how:@tag_how} {tags:ids.tag}", "creature tag add remove label"],
	["fight:tag.creatures", "Creatures", "{creature} {how} the tags {tags}", "creature {creature:creature} tags {how:@tag_how} {tags:ids.tag}", "", "hidden"],
	["fight:tag.form", "Body", "The body form {form} {how} the tags {tags}", "form {form:form} tag {how:@tag_how} {tags:ids.tag}", "form tag add remove label"],
	["fight:tag.forms", "Body", "The body form {form} {how} the tags {tags}", "form {form:form} tags {how:@tag_how} {tags:ids.tag}", "", "hidden"],
	["fight:script", "Creatures", "{creature}'s {text} text becomes the story {scene}", "creature {creature:creature} {text:attack|miss|before attack|after attack|each round} -> {scene:script}", "creature attack text change words miss round", "", "From now on the creature's text of that moment is this story. Choose \"default\" to give it its own back."],
	["fight:loot", "Creatures", "{creature}'s chance to drop its loot {how} {amount}", "creature {creature:creature} loot chance {how:@set_how} {amount:amount=5}", "creature loot chance drop more often"],
	["each_creature", "Creatures", "For each creature, weakest first, play {scene}", "for each creature by level play {scene:script}", "each every creature level list play"],
	# Rest, events and places in bulk, characters renamed, shifting.
	["rest", "Health", "The player rests: healing and sleep, no time passes", "rest", "rest sleep heal bed nap", "", "The Rest button's healing and sleep, from a story. Add \"turns pass\" if time should go by."],
	["pick_event", "Events", "Pick a random event tagged {tag} that could be found now", "pick random event tagged {tag:word.tag}", "random event pick tagged dream kind", "", "The picked event is kept; \"An event is picked\" checks it, and playing the picked event plays it here."],
	["resolve_tagged", "Events", "Finish every event tagged {tag}", "resolve every event tagged {tag:word.tag}", "finish resolve all events tagged"],
	["discover_flagged", "Places", "Discover every place flagged {flag}[ but not {without}]", "discover every place flagged {flag:phrase.place_flag}[ but not {without:phrase.place_flag}]", "discover reveal all places flagged map"],
	["world:event_zones", "Events", "The event {event} is now found in {zones}", "event {event:event} found in {zones:ids.zone}", "event area zone move found elsewhere"],
	["world:event_level", "Events", "The event {event}'s level {how} {amount}", "event {event:event} level {how:@set_how} {amount:amount=1}", "event level harder later"],
	["world:character_name.default", "People", "{who} gets their own name back", "character {who:character} name default", "character name back original"],
	["world:character_name", "People", "{who} is now called \"{name}\"", "character {who:character} name \"{name:quoted}\"", "character rename name call title"],
	["world:character_text", "People", "{who}'s {text} becomes the story {scene}", "character {who:character} {text:presence|description} -> {scene:script}", "character presence description change words look", "", "From now on the character is described by this story. Choose \"default\" to give them their own back."],
	["world:shift", "Body", "The player shifts into {creature}", "shift into {creature:creature}", "shift shapeshift change into creature form", "", "Every body part that differs takes the creature's form, each with its change text."],
	["world:shift.held", "Body", "The player shifts into the creature kept in {value}", "shift into {value:value.text}", "shift shapeshift chosen creature"],
	["world:transform_held", "Body", "Transform fully into the creature kept in {value}", "transform into {value:value.text}", "transform fully chosen creature form"],
	["unborn_looks", "Pregnancy", "The unborn child looks like {strain}", "unborn child looks like {strain:token}", "unborn child baby looks strain form", "", "Sets what the child carried now will look like: a body form or creature, a text in quotes, or a value. Nothing happens when no child is carried."],
	["unborn_looks.parts", "Pregnancy", "The unborn child's {parts} look like {strain}", "unborn child {parts:plain=head, body and tail} look like {strain:token}", "unborn child head body tail looks strain"],
	["unborn_looks.part", "Pregnancy", "The unborn child's {parts} looks like {strain}", "unborn child {parts:plain=head} looks like {strain:token}", "", "hidden"],
	# Endings.
	["trigger_ending", "Endings", "Mark the ending {ending} for the end of the game", "trigger ending {ending:ending}", "ending epilogue mark later"],
	["ending", "Endings", "End the game now with {ending}", "ending {ending:ending}", "ending game over finish epilogue"],
	["end_state", "Endings", "The player {state}", "player {state:@end_state}", "die death imprisoned leave game over"],
	["ending_reason", "Endings", "Give the reason for the ending: {reason}", "ending reason {reason:text}", "ending reason cause"],
	["closing_line", "Endings", "The game's last line reads: {text}", "closing line: {text:text}", "ending closing last line game over words score", "", "Shown under the ending in place of the game's usual closing line. The last one set counts."],
	["ending_flag", "Endings", "Set the ending flag {flag}", "ending flag {flag:word.ending_flag}", "ending flag detail"],
	["exclude_endings", "Endings", "Skip the {type} endings", "exclude {type:word.ending_type} endings", "ending exclude skip"],
	# Ask the player.
	["ask_item", "Ask", "Ask the player to choose a carried item tagged {tag}, kept in {value}: {prompt}", "ask {value:value} as {_a:an item|a item|item} tagged {tag:word.tag}: {prompt:text}", "ask choose item gift"],
	["ask_number", "Ask", "Ask the player for a number[ from {low} to {high}], kept in {value}: {prompt}", "ask {value:value} as {_a:a number|number}[ from {low:expr} to {high:expr}]: {prompt:text}", "ask number type input"],
	["ask", "Ask", "Ask the player to type a text[ of up to {letters} letters], kept in {value}: {prompt}", "ask {value:value}[ up to {letters:int} letters]: {prompt:text}", "ask name type text input"],
]

const CONDITIONS := [
	["since", "Time", "{cmp} {turns} turns have passed since {value}", "since {value:value.time} {cmp:@cmp} {turns:int=3} {_s:turns|turn}", "time since passed cooldown turns ago recently", "", "A time that was never recorded counts as long ago."],
	["truthy.supporter_not", "Supporters", "The player is not a supporter", "not supporter.active", "supporter patreon free player locked"],
	["truthy.supporter", "Supporters", "The player is a supporter", "supporter.active", "supporter patreon paying member locked gated"],
	["truthy.signed_in_not", "Supporters", "The player is not signed in with Patreon", "not supporter.signed_in", "supporter patreon sign in"],
	["truthy.signed_in", "Supporters", "The player is signed in with Patreon", "supporter.signed_in", "supporter patreon sign in"],
	["value_is.tier", "Supporters", "The supporter's tier {is} {tier}", "supporter.tier {is:@is} \"{tier:quoted}\"", "supporter patreon tier gold silver level", "", "The tier's name as it stands on Patreon. Of several tiers it is the one that costs most."],
	["listed.tier", "Supporters", "The supporter {holds} the tier {tier}", "\"{tier:quoted}\" {holds:@holds} listed in supporter.tiers", "supporter patreon tier gold silver"],
	["cmp.supporter_pays", "Supporters", "The supporter's tier costs {cmp} {cents} cents", "supporter.amount {cmp:@cmp} {cents:int=500}", "supporter patreon amount pays dollars month tier", "", "In cents of the money the tiers are priced in: 500 is five dollars."],
	["truthy.cheat_not", "World", "The cheat {cheat} is off", "not cheat.{cheat:cheat}.on", "cheat off switch"],
	["truthy.cheat", "World", "The cheat {cheat} is on", "cheat.{cheat:cheat}.on", "cheat on switch"],
	["truthy.not", "Memory", "{value} is not remembered", "not {value:value.flag}", "not remembered flag no false never"],
	["truthy", "Memory", "{value} is remembered", "{value:value.flag}", "remembered flag yes true met done"],
	["cmp", "Memory", "{counter} is {cmp} {number}", "{counter:expr} {cmp:@cmp} {number:expr=3}", "counter number compare at least more less equal trust level health"],
	["chance", "Chance", "With a {n} in {d} chance", "chance {n:int=1} in {d:int=3}", "chance random luck odds sometimes"],
	["percent", "Chance", "With a {percent}% chance", "chance {percent:int=50}%", "chance percent random luck"],
	["chance_expr", "Chance", "With a chance of {n} in {d}", "chance {n:expr} in {d:expr}", "chance calculated odds"],
	["check", "Chance", "A {stat} check against {target} succeeds", "check {stat:@attribute} vs {target:int=12}", "check roll skill attribute test dice"],
	["check_expr", "Chance", "A roll with the bonus {bonus} against {target} succeeds", "check {bonus:expr} vs {target:expr=12}", "check roll bonus calculated"],
	["quest", "Quests", "The quest {quest} {rel} {stage}", "quest {quest:quest} {rel:@quest_rel} {stage:stage}", "quest stage progress reached journal"],
	["outcome", "Events", "The result of {event} {is} {result}", "{event:event} outcome {is:@is} {result:result}", "outcome result event happened"],
	["time", "Time", "The time of day {is} {slot}", "time {is:@is} {slot:phrase.time_slot}", "time day night morning evening"],
	["filter", "World", "The content filter {filter} {is} {state}", "filter {filter:filter} {is:@is} {state:allowed|banned|warded}", "filter content banned warded allowed"],
	["level", "World", "The content level {level} {rel} {option}", "level {level:level} {rel:@level_rel} {option:option}", "content level setting preference"],
	["mode", "World", "The game mode {mode} is on", "mode {mode:word.mode}", "mode hard difficulty"],
	["scenario", "World", "The starting scenario {is} {scenario}", "scenario {is:@is} {scenario:scenario}", "scenario start"],
	["fight_result", "Fights", "The player {result} the last fight", "{result:@fight_result}", "fight won lost fled result victory defeat"],
	["can_vore", "Fights", "The player {can} {kind}", "player {can:can|cannot} {kind:vore|unbirth}", "vore unbirth can"],
	["enemy_tagged", "Fights", "The enemy {is} tagged {tag}", "{_the:enemy|the enemy} {is:@is} tagged {tag:word.tag}", "enemy tagged kind"],
	["listed", "Lists", "{item} {is} in the list {list}", "{item:expr} {is:@is} listed in {list:value.list}", "list contains listed in"],
	["empty", "Lists", "{list} {is} empty", "{list:value} {is:@is} empty", "list empty nothing"],
	["value_tagged", "Items", "The thing named in {value} {is} tagged {tag}", "{value:value} {is:@is} tagged {tag:word.tag}", "chosen item tagged"],
	["has_condition", "Health", "The player {has} the condition {condition}", "player {has:@has} condition {condition:condition}", "condition active bonus buff"],
	["has_condition.enemy", "Fights", "The enemy {has} the condition {condition}", "enemy {has:@has} condition {condition:condition}", "enemy condition burning stunned active"],
	["feat", "People", "{who} {has} the feat {feat}", "{who:who} {has:@has} feat {feat:feat}", "feat perk ability has"],
	["trait", "People", "{who} {has} the trait {trait}", "{who:who} {has:@has} trait {trait:word.trait}", "trait personality has"],
	["had_sex", "Intimacy", "{who} {has} sex", "{who:who} {has:has had|has not had} sex", "sex had virgin"],
	["picked", "Body", "{any} creature is picked", "{any:a|no} creature is picked", "picked creature random"],
	["ending_triggered", "Endings", "The ending {ending} {is} marked", "ending {ending:ending} {is:@is} triggered", "ending marked triggered"],
	["ending_flag", "Endings", "The ending flag {flag} {is} set", "ending flag {flag:word.ending_flag} {is:@is} set", "ending flag"],
	["endings_excluded", "Endings", "The {type} endings {are} skipped", "{type:word.ending_type} endings {are:@are} excluded", "ending excluded skipped"],
	["ended_by", "Endings", "The game {ended} by {cause}", "the game {ended:ended|did not end} by {cause:word.cause}", "ending cause death"],
	["enemy_hits", "Fights", "The enemy {hits}[ using {stat}]", "{_the:enemy|the enemy} {hits:hits|misses}[ using {stat:@attribute}]", "enemy hits misses roll", "fight"],
	["arrived", "Places", "The player {arrived} by {how}", "player {arrived:arrived|did not arrive} by {how:walking|travelling}", "arrived walking travelling fast travel"],
	["has_part", "Body", "{who} {has} a {part}", "{who:who} {has:@has} {part:@has_part}", "body part has tail cock"],
	["wears", "Items", "The player {wears} {item}", "player {wears:@wears} {item:item}", "wears wields clothing weapon equipped"],
	["has_tagged", "Items", "The player {has} an item tagged {tag}", "player {has:@has} {_a:an item|a item|any item} tagged {tag:word.tag}", "has item tagged kind carry"],
	["has_item", "Items", "{who} {has} {item}[ × {count}]", "{who:holder} {has:@has} {item:item}[ {count:int}]", "has item carries inventory owns"],
	["lives_at", "People", "{who} {lives} at {place}", "{who:character} {lives:lives|does not live} at {place:location}", "lives home"],
	["is_at", "Places", "{who} {is} at {place}", "{who:who} {is:@is} at {place:location}", "is at place where character"],
	["in_heat", "Body", "{who} {is} in heat", "{who:who} {is:@is} in heat", "heat"],
	["in", "Places", "The player {is} in {place}", "player {is:@is} in {place:location}", "player in place here location"],
	["knows", "Places", "The player {knows} {place}", "player {knows:knows|does not know} {place:location}", "knows discovered map place"],
	["visited", "Places", "The player {has} {place}", "player {has:has visited|has not visited} {place:location}", "visited been place"],
	["at_flagged", "Places", "{who} {is} at a place flagged {flag}", "{who:who} {is:@is} at a place flagged {flag:phrase.place_flag}", "place flag flagged"],
	["parts_all", "Body", "{who}'s body parts {are} all one of: {forms}", "{who:who} parts {are:@are} all {forms:ids.form}", "body all parts pure form"],
	["species_same", "Body", "{who}'s {part} {is} the same species as {other}'s {other_part}", "{who:who} {part:@part} species {is:@is} {other:who} {other_part:@part} species", "species same part"],
	["species_contains", "Body", "The species name of {who}'s {part} {contains} {text}", "{who:who} {part:@part} species {contains:contains|does not contain} {text:phrase.species}", "species name contains"],
	["part_tagged", "Body", "{who}'s {part} {is} tagged {tag}", "{who:who} {part:@part} {is:@is} tagged {tag:word.tag}", "body part tagged kind"],
	["part_is", "Body", "{who}'s {part} {is} the form {form}", "{who:who} {part:@part} {is:@is} {form:form}", "body part form species is"],
	["parity", "Memory", "{value} {is} {parity}", "{value:value.number} {is:@is} {parity:odd|even}", "odd even"],
	["at_least", "Memory", "{value} is {rel} {state}", "{value:value.states} is {rel:at least|at most} {state:state}", "stage mood at least reached"],
	["name_known", "Creatures", "The name of {creature} {is} known", "{creature:creature} name {is:@is} known", "name known creature unique"],
	["is.sex", "Body", "{who} {is} {sex}", "{who:who} {is:@is} {sex:male|female|herm|neuter}", "sex gender male female herm neuter"],
	["is.interested", "Body", "The player {is} interested in {what}", "player {is:@is} interested in {what:phrase.interest}", "interested attracted preference"],
	["is.flagged", "Places", "This place {is} flagged {flag}", "here {is:@is} flagged {flag:phrase.place_flag}", "here place flag"],
	["is.variant", "Creatures", "{who} {is} the variant {variant}", "{who:creature} {is:@is} variant {variant:word.variant}", "creature variant"],
	["is", "People", "{who} {is} {what}", "{who:who} {is:@is} {what:phrase.adjective}", "is state naked pure companion tamed resolved active"],
	["value_is", "Memory", "{value} {is} {to}", "{value:value} {is:@is} {to:expr}", "value is equal text stage mood"],
	["gear_held", "Items", "The player {wears} the item kept in {value}", "player {wears:@wears} {value:value.text}", "wears wields chosen item weapon armor kept"],
	["event_picked", "Events", "{which} event is picked", "{which:@picked} event is picked", "event picked random found none", "", "After \"Pick a random event tagged…\": whether one was found."],
	["world_banned", "Creatures", "The creature {creature} {is} banned by the player's content settings", "creature {creature:creature} {is:@is} banned", "creature banned filter content settings allowed"],
	["world_banned.held", "Creatures", "The creature kept in {value} {is} banned by the player's content settings", "creature {value:value.text} {is:@is} banned", "creature chosen banned filter"],
	["world_has_used_up", "Items", "The player {has} an item that is used up when used", "player {has:@has} an item used up by use", "has item used up consumable carried"],
]

## The actions that only read the value they name. Every other one changes it, so what the
## game alone says (the player's sign-in, whether a cheat is on) is not offered there.
const READS := ["give.held", "take.held", "infect.held", "transform_part.held", "impregnate.held", "gear_number.held", "world:shift.held", "world:transform_held"]
static var _built: Dictionary = {}
static var _rule_cache: Dictionary = {}
static var _read_cache: Dictionary = {}

## Entries of one kind ("action" or "condition"), in reading order.
static func all(kind: String = "action") -> Array[Dictionary]:
	if _built.has(kind): return _built[kind]
	var result: Array[Dictionary] = []
	for raw: Array in (ACTIONS if kind == "action" else CONDITIONS):
		var row := {"id": raw[0], "rule": str(raw[0]).get_slice(".", 0), "kind": kind, "category": raw[1], "sentence": raw[2], "pattern": raw[3],
			"words": raw[4] if raw.size() > 4 else "", "context": raw[5] if raw.size() > 5 else "", "help": raw[6] if raw.size() > 6 else "", "slots": []}
		row.regex = _compile(row)
		if kind == "action" and row.id not in READS:
			for slot: Dictionary in row.slots:
				if str(slot.kind).begins_with("value"): slot.writes = true
		row.icon = CATEGORY_ICONS.get(row.category, "◇")
		result.append(row)
	_built[kind] = result
	return result

static func by_id(id: String, kind: String = "action") -> Dictionary:
	for candidate: Dictionary in all(kind):
		if candidate.id == id: return candidate
	return {}

## Entries offered in a chooser; `query` matches everyday words.
static func entries(query: String = "", kind: String = "action") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var words := query.to_lower().split(" ", false)
	for candidate: Dictionary in all(kind):
		if candidate.context == "hidden": continue
		var haystack := (plain(candidate) + " " + str(candidate.words) + " " + str(candidate.category)).to_lower()
		var found := true
		for word: String in words:
			if word not in haystack: found = false
		if found: result.append(candidate)
	return result

static func categories(kind: String = "action") -> Array[String]:
	var result: Array[String] = []
	for candidate: Dictionary in all(kind):
		if candidate.category not in result: result.append(candidate.category)
	return result

## The sentence with slot names in place of values, for lists and search.
static func plain(candidate: Dictionary) -> String:
	return _fill(candidate, candidate.sentence, {}, func(spec: Dictionary, _value: String) -> String:
		if spec.has("options") and not str(spec.default).is_empty(): return str(spec.labels[spec.options.find(spec.default)])
		if spec.kind in ["int", "amount"] and not str(spec.default).is_empty(): return str(spec.default)
		return "[" + slot_title(spec) + "]")

static func slot_title(slot: Dictionary) -> String:
	var kind: String = slot.kind
	if kind.begins_with("value"): return {"value.flag": "something to remember", "value.number": "counter", "value.time": "time", "value.list": "list", "value.text": "text value", "value.states": "stage or mood"}.get(kind, "value")
	if kind == "script": return "story"
	if kind in ["amount", "int", "expr", "exprs", "text", "quoted", "stage", "result", "state", "option", "plain"] or kind.begins_with("word") or kind.begins_with("phrase") or kind.begins_with("ids") or slot.has("options"):
		return str(slot.name).replace("_", " ")
	return Wording.name(kind) if kind not in ["who", "holder", "father"] else "who"

static func _slot(spec: String) -> Dictionary:
	var default := ""
	var at := spec.find("=")
	# A choice may list "=" itself; only @tables do, and they never carry "=" in the spec.
	if at > 0:
		default = spec.substr(at + 1)
		spec = spec.left(at)
	var name := spec.get_slice(":", 0)
	var kind := spec.substr(name.length() + 1) if ":" in spec else name
	var slot := {"name": name, "kind": kind, "default": default, "hidden": name.begins_with("_")}
	if kind.begins_with("@"):
		slot.options = []
		slot.labels = []
		for pair: Array in CHOICES[kind.substr(1)]:
			slot.options.append(pair[0])
			slot.labels.append(pair[1])
		slot.kind = "choice"
	elif kind.begins_with("?"):
		slot.options = ["", kind.substr(1)]
		slot.labels = ["", kind.substr(1)]
		slot.kind = "switch"
	elif "|" in kind:
		slot.options = Array(kind.split("|"))
		slot.labels = slot.options.map(func(option: String) -> String: return option.replace("_", " "))
		slot.kind = "choice"
	return slot

static func _slot_regex(slot: Dictionary) -> String:
	var kind: String = slot.kind
	if kind == "switch": return _escape(slot.options[1])
	if kind == "choice":
		var options: Array = slot.options.duplicate()
		options.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
		return "|".join(options.map(func(option: String) -> String: return _escape(option)))
	if kind.begins_with("value"): return "[a-z0-9_]+\\.[a-z0-9_.]+"
	if kind.begins_with("phrase"): return "[a-z][a-z0-9_ ]*?"
	if kind.begins_with("ids"): return "[a-z0-9_]+(?:, ?[a-z0-9_]+)*"
	match kind:
		"int": return "-?\\d+"
		"amount", "expr", "exprs": return ".+?"
		"text": return ".+"
		"quoted": return "[^\"]*"
		"script": return "[a-z0-9_.]+"
		"father": return "random creature|\\w+"
		"plain": return "[a-z0-9_,% ]+"
		"token": return "\"[^\"]*\"|[a-z0-9_.]+"
		"word.stat": return "[a-z_]+"
	return "\\w+"

static func _escape(text: String) -> String:
	var result := ""
	for character: String in text:
		result += ("\\" + character) if character in "\\^$.|?*+()[]{}" else character
	return result

static func _compile(candidate: Dictionary) -> RegEx:
	var pattern: String = candidate.pattern
	var source := "^"
	var index := 0
	var group := -1
	var groups: Array = []
	while index < pattern.length():
		var character := pattern[index]
		if character == "{":
			var close := pattern.find("}", index)
			var slot := _slot(pattern.substr(index + 1, close - index - 1))
			slot.optional = group >= 0
			if slot.kind == "choice" and str(slot.default).is_empty() and (group < 0 or slot.hidden): slot.default = slot.options[0]
			candidate.slots.append(slot)
			source += "(" + _slot_regex(slot) + ")"
			index = close + 1
			continue
		if character == "[":
			group = groups.size()
			groups.append(true)
			source += "(?:"
		elif character == "]":
			group = -1
			source += ")?"
		else: source += _escape(character)
		index += 1
	return RegEx.create_from_string(source + "$")

## The line for an entry and slot values; missing slots use their defaults.
static func render(candidate: Dictionary, slots: Dictionary) -> String:
	return _fill(candidate, candidate.pattern, slots, func(_slot_spec: Dictionary, value: String) -> String: return value)

static func _fill(candidate: Dictionary, template: String, slots: Dictionary, show: Callable) -> String:
	var result := ""
	var index := 0
	var optional_start := -1
	var optional_filled := false
	while index < template.length():
		var character := template[index]
		if character == "{":
			var close := template.find("}", index)
			var name := template.substr(index + 1, close - index - 1).get_slice(":", 0).get_slice("=", 0)
			var spec := slot_spec(candidate, name)
			var inside := optional_start >= 0
			var value := str(slots.get(name, "" if inside and not spec.get("hidden", false) else spec.get("default", "")))
			if value.is_empty() and spec.get("hidden", false): value = spec.get("default", "")
			if not value.is_empty() and not spec.get("hidden", false): optional_filled = true
			result += str(show.call(spec, value))
			index = close + 1
			continue
		if character == "[":
			optional_start = result.length()
			optional_filled = false
		elif character == "]":
			if not optional_filled: result = result.left(optional_start)
			optional_start = -1
		else: result += character
		index += 1
	return result

static func slot_spec(candidate: Dictionary, name: String) -> Dictionary:
	for slot: Dictionary in candidate.slots:
		if slot.name == name: return slot
	return {}

## The engine rule that reads an action line (without `~` and `quietly`).
static func action_rule(text: String) -> String:
	if _rule_cache.has(text): return _rule_cache[text]
	var name := ""
	for rule: Array in Effect._rules:
		if rule[1].search(text) != null:
			name = rule[0]
			break
	_rule_cache[text] = name
	return name

## The engine rule that reads one condition part, given as spaced words.
static func condition_rule(text: String) -> String:
	var words := Condition._words(text)
	if words.is_empty(): return ""
	if words[0] != "since":
		for word: String in words:
			if word in Condition.COMPARATORS: return "cmp"
	for rule: Array in Condition._rules:
		if rule[1].search(text) != null: return rule[0]
	return "truthy" if words.size() == 1 and "." in words[0] else ""

static func _read(text: String, kind: String) -> Dictionary:
	var rule := action_rule(text) if kind == "action" else condition_rule(text.trim_prefix("not ")) if text.begins_with("not ") else condition_rule(text)
	if rule.is_empty(): return {}
	for candidate: Dictionary in all(kind):
		if candidate.rule != rule: continue
		var matched: RegExMatch = candidate.regex.search(text)
		if matched == null: continue
		var slots: Dictionary = {}
		for index in candidate.slots.size(): slots[candidate.slots[index].name] = matched.get_string(index + 1)
		if render(candidate, slots) == text: return {"entry": candidate, "slots": slots}
	return {}

## Reads an action line (without `~`). Empty when no entry describes it.
static func read_line(line: String) -> Dictionary:
	var key := line.strip_edges()
	if _read_cache.has(key): return _read_cache[key]
	var text := key
	var quiet := text.ends_with(" quietly")
	if quiet: text = text.left(-8).strip_edges()
	var result: Dictionary = {}
	if not Effect.compile(key).has("error"):
		result = _read(text, "action")
		if not result.is_empty():
			result.quiet = quiet
			result.line = key
	_read_cache[key] = result
	return result

static func action_line(candidate: Dictionary, slots: Dictionary, quiet: bool = false) -> String:
	return render(candidate, slots) + (" quietly" if quiet else "")

## Reads one condition part ("player has feat brave", "not adam.met").
static func read_predicate(text: String) -> Dictionary:
	var normal := " ".join(Condition._words(text))
	if normal.begins_with("not ") and condition_rule(normal.trim_prefix("not ")) != "truthy": return {}
	var result := _read(normal, "condition")
	if not result.is_empty(): result.line = normal
	return result

## A condition as a tree: {op: all|any, items} · {op: not, item} · {op: is, text}.
static func condition_tree(text: String) -> Dictionary:
	if Condition.compile(text).has("error"): return {"op": "kept", "text": text}
	var parser := _ConditionReader.new()
	parser.words = Condition._words(text)
	var tree := parser.any_of()
	return tree if parser.ok and parser.index >= parser.words.size() else {"op": "kept", "text": text}

class _ConditionReader:
	var words: PackedStringArray
	var index := 0
	var ok := true

	func any_of() -> Dictionary:
		var items: Array = [all_of()]
		while ok and index < words.size() and words[index] == "or":
			index += 1
			items.append(all_of())
		return items[0] if items.size() == 1 else {"op": "any", "items": items}

	func all_of() -> Dictionary:
		var items: Array = [negation()]
		while ok and index < words.size() and words[index] == "and":
			index += 1
			items.append(negation())
		return items[0] if items.size() == 1 else {"op": "all", "items": items}

	func negation() -> Dictionary:
		if index < words.size() and words[index] == "not":
			index += 1
			var inner := negation()
			if inner.op == "is" and BlockCatalog.condition_rule(inner.text) == "truthy": return {"op": "is", "text": "not " + str(inner.text)}
			return {"op": "not", "item": inner}
		if index < words.size() and words[index] == "(":
			var close := _matching(index)
			if close > 0 and (close + 1 >= words.size() or words[close + 1] in ["and", "or", ")"]):
				index += 1
				var inner := any_of()
				if index >= words.size() or words[index] != ")":
					ok = false
					return {"op": "is", "text": ""}
				index += 1
				return inner
		return predicate()

	func _matching(open: int) -> int:
		var depth := 0
		for at in range(open, words.size()):
			if words[at] == "(": depth += 1
			elif words[at] == ")":
				depth -= 1
				if depth == 0: return at
		return -1

	func predicate() -> Dictionary:
		var start := index
		var depth := 0
		while index < words.size():
			if words[index] == "(": depth += 1
			elif words[index] == ")":
				if depth == 0: break
				depth -= 1
			elif depth == 0 and words[index] in ["and", "or"]: break
			index += 1
		if index == start: ok = false
		return {"op": "is", "text": " ".join(words.slice(start, index))}

## The condition text for a tree, with brackets only where they are needed.
static func condition_text(tree: Dictionary) -> String:
	match str(tree.op):
		"all":
			return " and ".join(tree.items.map(func(item: Dictionary) -> String: return "(" + condition_text(item) + ")" if item.op == "any" else condition_text(item)))
		"any": return " or ".join(tree.items.map(func(item: Dictionary) -> String: return condition_text(item)))
		"not": return "not " + condition_text(tree.item) if tree.item.op == "is" else "not (" + condition_text(tree.item) + ")"
	return str(tree.text)

## Sentence pieces for display: {text} and {slot, value, label, spec}.
static func pieces(candidate: Dictionary, slots: Dictionary, workspace: PackWorkspace = null) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var marked := _fill(candidate, candidate.sentence, slots, func(spec: Dictionary, value: String) -> String:
		return "\u0001" + str(spec.name) + "\u0002" + value + "\u0003")
	for part: String in marked.split("\u0001"):
		if "\u0003" not in part:
			if not part.is_empty(): result.append({"text": part})
			continue
		var name := part.get_slice("\u0002", 0)
		var value := part.get_slice("\u0002", 1).get_slice("\u0003", 0)
		var spec := slot_spec(candidate, name)
		result.append({"slot": name, "value": value, "label": label(spec, value, workspace), "spec": spec})
		var rest := part.get_slice("\u0003", 1)
		if not rest.is_empty(): result.append({"text": rest})
	return result

static func describe(candidate: Dictionary, slots: Dictionary, workspace: PackWorkspace = null) -> String:
	var text := ""
	for piece: Dictionary in pieces(candidate, slots, workspace): text += str(piece.get("text", piece.get("label", "")))
	return text.left(1).to_upper() + text.substr(1)

## An action line (without `~`) in plain words.
static func sentence(line: String, workspace: PackWorkspace = null) -> String:
	var read := read_line(line)
	if read.is_empty(): return "Kept action · " + AuthoringCatalog.effect_label(line)
	return describe(read.entry, read.slots, workspace) + (" (without telling the player)" if read.quiet else "")

## A whole condition in plain words.
static func condition_sentence(text: String, workspace: PackWorkspace = null) -> String:
	return _tree_sentence(condition_tree(text), workspace, true)

static func _tree_sentence(tree: Dictionary, workspace: PackWorkspace, top: bool) -> String:
	match str(tree.op):
		"all", "any":
			var joined := (" and " if tree.op == "all" else " or ").join(tree.items.map(func(item: Dictionary) -> String: return _tree_sentence(item, workspace, false)))
			return joined.left(1).to_upper() + joined.substr(1) if top else "(" + joined + ")"
		"not": return "not (" + _tree_sentence(tree.item, workspace, true) + ")"
		"kept": return str(tree.text)
	var read := read_predicate(tree.text)
	if read.is_empty(): return str(tree.text)
	var text := describe(read.entry, read.slots, workspace)
	return text if top else text.left(1).to_lower() + text.substr(1)

## How a slot value reads to an author.
static func label(spec: Dictionary, value: String, workspace: PackWorkspace = null) -> String:
	if spec.is_empty(): return value
	var kind: String = spec.kind
	if value.is_empty(): return "…" if kind != "switch" else ""
	if spec.has("options"):
		var at: int = spec.options.find(value)
		return str(spec.labels[at]) if at >= 0 else value
	if kind.begins_with("value"): return value_label(value, workspace)
	if kind in ["amount", "expr"]: return amount_label(value, workspace)
	if kind in ["int", "text", "quoted", "script", "plain", "token"] or kind.begins_with("phrase"): return value
	if kind == "exprs":
		var shown: Array[String] = []
		for part: String in Effect._split_top(value): shown.append(amount_label(str(part), workspace))
		return ", ".join(shown)
	if kind == "father": return content_label("creature", value, workspace)
	if kind.begins_with("ids"):
		var names: Array[String] = []
		for id: String in value.split(","): names.append(content_label(kind.get_slice(".", 1), id.strip_edges(), workspace))
		return ", ".join(names)
	if kind.begins_with("word") or kind in ["stage", "result", "state", "option"]: return value.replace("_", " ")
	return content_label(kind, value, workspace)

static func content_label(kind: String, id: String, workspace: PackWorkspace = null) -> String:
	if id in ["player", "enemy", "here", "nothing", "anything", "default", "outside", "nowhere", "none", "random creature"]:
		return {"player": "the player", "enemy": "the enemy", "here": "this place", "random creature": "a random creature"}.get(id, id)
	if workspace != null:
		var title := workspace.title_of(kind, id)
		if not title.is_empty(): return title
	return Wording.readable(id)

## "adam.trust" reads "Adam's trust"; "player.hp" reads "the player's hp".
## What the player's sign-in with Patreon says.
const SUPPORTER_WORDS := {"supporter.signed_in": "whether the player is signed in with Patreon", "supporter.active": "whether the player is a supporter",
	"supporter.tier": "the supporter's tier", "supporter.tiers": "the supporter's tiers (a list)", "supporter.amount": "what the supporter's tier costs, in cents",
	"supporter.lifetime": "what the supporter has paid in all, in cents"}

static func value_label(path: String, workspace: PackWorkspace = null) -> String:
	var owner := path.get_slice(".", 0)
	var key := path.substr(owner.length() + 1).replace("_", " ").replace(".", " ")
	if owner == "player": return "the player's " + key
	if owner == "picked": return "the picked " + key
	if SUPPORTER_WORDS.has(path): return str(SUPPORTER_WORDS[path])
	if owner == "cheat" and path.get_slice_count(".") == 3: return "whether the cheat %s is on" % content_label("cheat", path.get_slice(".", 1), workspace) if path.ends_with(".on") else "how often the cheat %s was used" % content_label("cheat", path.get_slice(".", 1), workspace)
	# Values the game itself keeps, named by what they are about.
	var game_owners := {"check": "the last check's", "rescue": "the rescue's", "game": "the game's", "fight": "this fight's", "examined": "the examined weapon's",
		"extend": "the extension's", "hunt": "the hunt's", "use": "the item use's", "vore": "the meal's", "shop": "the trade's",
		"date": "the date's", "note": "the note's", "notes": "the notes'", "party": "the party's", "storage": "the storage's", "smell": "the smell's",
		"gift": "the gift's", "infection": "the infection's", "part": "the body part's", "pregnancy": "the pregnancy's", "captivity": "the captivity's",
		"play": "the repetition's", "change": "the change's", "sex": "the last sex's", "arrival": "the arrival's", "picking": "the pick-up's"}
	if workspace == null or workspace.rows_with_id(owner).is_empty():
		# A few read better whole than as "the owner's key".
		if owner == "worn": return "something worn on the " + key
		if owner == "places": return "places " + ("the player knows" if key == "known" else "in all") + " (how many)"
		if owner == "offspring": return "children " + ("in all" if key == "total" else key) + " (how many)"
		if game_owners.has(owner): return str(game_owners[owner]) + " " + key
	if owner in ["event", "child", "fights", "enemy", "here", "quest"]: return ("the " if owner != "here" else "") + owner.replace("here", "this place's") + ("'s " if owner != "here" else " ") + key
	return content_label("", owner, workspace) + "'s " + key

static func amount_label(value: String, workspace: PackWorkspace = null) -> String:
	var limit := Effect._limit_re.search(value)
	if limit != null: return amount_label(limit.get_string(1), workspace) + (", up to " if limit.get_string(2) == "up to" else ", down to ") + limit.get_string(3)
	var bounds := Effect._range_re.search(value)
	if bounds != null: return bounds.get_string(1) + " to " + bounds.get_string(2) + " (random)"
	var result := value
	for matched: RegExMatch in RegEx.create_from_string("[a-z0-9_]+\\.[a-z0-9_.]+").search_all(value):
		result = result.replace(matched.get_string(), value_label(matched.get_string(), workspace))
	return result

## Slot values for a test or a preview: every slot filled.
static func sample(candidate: Dictionary) -> Dictionary:
	var slots: Dictionary = {}
	for slot: Dictionary in candidate.slots:
		var value: String = slot.default
		if value.is_empty():
			var kind: String = slot.kind
			if slot.has("options"): value = slot.options[-1]
			elif kind.begins_with("value"): value = "friend.trust"
			elif kind.begins_with("ids"): value = "first, second"
			elif kind in ["int", "amount"]: value = "2"
			elif kind == "expr": value = "player.level + 1"
			elif kind == "exprs": value = "1, 2"
			elif kind == "father": value = "wolf"
			elif kind == "text": value = "Which one?"
			elif kind == "quoted": value = "hello"
			else: value = "sample"
		slots[slot.name] = value
	return slots

## Whether an entry fits the story being edited. `context` lists what applies
## here ("fight", "item_use", "leaving", "encounter", "event", "companion").
static func applies(candidate: Dictionary, context: Array) -> bool:
	return str(candidate.context).is_empty() or candidate.context in context
