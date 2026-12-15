# MAGE:EDITOR

The editor for games made with [MAGE](https://github.com/Seaturtle5/MAGE), the Modular Adventure Game Engine. You make a whole game here without learning the engine's content format: write stories, build what happens from plain sentences, draw the map, try the result in the real game, and build the finished game for Windows, Linux, macOS, Android and the web. The editor writes ordinary pack files and checks them with the game engine itself.

![A story drawn as a flow from left to right: what starts it, its actions, a check with a way out for each answer; the chosen check is listed alone in the blocks on the right](docs/images/board.png)

**It is young.** Every kind of content the engine runs can be made and changed here, and it has been tried on a game of sixty packs, but few authors have used it yet. It has been run on Linux; the Windows program is built on Linux and has not been tried by us on Windows. What is still missing is listed under [Not finished](#not-finished).

**The guide.** [Using the editor](docs/MAGE-using-the-editor-1.0.3.3.pdf) is a PDF of 52 pages with pictures: the window, the way of working from an empty pack to a built game, and tips. It is made for version 1.0.3.3, the editor as it is in this repository; the 1.0.3.2 download is older, and its story board works differently.

## Contents

- [What it does](#what-it-does)
- [Getting started](#getting-started)
- [The window](#the-window)
- [The board](#the-board)
- [Stories as blocks](#stories-as-blocks)
- [The map](#the-map)
- [Trying it in the game](#trying-it-in-the-game)
- [Building the game](#building-the-game)
- [Working beside other packs](#working-beside-other-packs)
- [Finding and changing across the pack](#finding-and-changing-across-the-pack)
- [Safety](#safety)
- [Keys](#keys)
- [Not finished](#not-finished)
- [For developers](#for-developers)
- [License](#license)

## What it does

### Start from a task, not from an empty file

Home offers the things an author wants to make: talk to a character, something happens at a place, a creature to fight, make an item, start a quest, add a place, open a shop, a way to start the game, write an ending, a fight ability, a lasting effect in fights. A task asks a few questions page by page, shows what it will make, and creates everything connected, as one step you can undo.

![Home: task cards, what you worked on, and the check of the pack](docs/images/home.png)

![A guided task: the responses of a new character, page three of four](docs/images/task.png)

### See a story as a flow

The story you open is drawn from left to right, in the same order as its blocks: a part that names it and says what starts it, then a one-line node for each run of text and actions, a **Check** for each "only if" with a way out for every answer, **The player chooses** with a row for each response, fights, and where it ends. What follows a part stands to its right, and a long story goes on on the next line, as text does; what a check's answer or a response leads to stands beside it, one under the other. The lines run straight and turn at right angles, each in a lane of its own, and bubbles float along them the way they lead.

Choose a node and the side editor lists its blocks alone, ready to change; **Whole story** lists every block again. New parts are dragged in from the list of parts above the library, onto a node or onto a line. A story this one leads to is a node where the line to it leaves, and the stories that lead here are named in the story's own part: click either to open that story.

![A conversation: the player's responses, each leading to its reply or to the story it goes on with](docs/images/conversation.png)

### Build what happens from sentences

Every action is a sentence with the changeable parts as chips. **What should happen?** finds actions by everyday words (heal, trust, give), and you fill in the sentence by choosing from lists. There is a sentence for every action and condition the engine knows.

![What should happen? A search for "give", the matching actions, and the chosen one to fill in](docs/images/chooser.png)

Conditions are built the same way, in groups: all of these, any of these, none of these. The condition is read back to you in words.

![The condition builder: two groups of conditions, and the whole condition in words underneath](docs/images/condition.png)

### Write in a large window

Text is written in a window that fills the editor. Its toolbar covers what the game understands inside text: bold and italic, names and "he or she" that follow the character, words about the player's body, several versions the game chooses between, words shown only under a condition. Beside your writing the same text is shown as a sample player reads it, and the editor says so when the game cannot read something.

![The writing window: text with a name, variations and conditional words, and the reading beside it](docs/images/writing.png)

### Draw the map as the game draws it

The map uses the game's own layout, one part of the world at a time, so a place is where the player will see it. Click a place to see what happens there and where its ways lead. Drag from one place to another to connect them, with or without a door.

![The map: places and the ways between them, with the overview of the chosen place](docs/images/map.png)

### Change everything about a piece of content

Details has a page for every kind of content: characters, creatures, items, places, events, quests, shops, endings and the game's rules. Other content is chosen by name, numbers have number boxes, conditions are read in words. The game's own lines in the rules (what is said when something is put on, dropped or junked, a creature's special attacks, a lost virginity and so on) are each named by when they are said, with a sentence on what the line can mention; lines that differ by size are rows.

![Details of a character: name, description, pronouns, home, and the sections of the page](docs/images/details.png)

### And also

- **Try it in the game.** One click starts the real game on your pack as it is now, unsaved changes included, with its own saves.
- **Work beside other packs.** The packs your pack uses load by themselves; their content can be used but never changed.
- **Change safely.** Every change is a named undo step. Renaming shows every line it will touch; deleting shows what uses the content.
- **Two themes**, dark and light, and an interface size from 90 to 150 %.

![The light theme](docs/images/light.png)

## Getting started

### From the downloads

Take the editor from [Releases](https://github.com/Seaturtle5/MAGE-EDITOR/releases) and the engine of the same version from [MAGE's Releases](https://github.com/Seaturtle5/MAGE/releases), and unpack both into one folder:

```
MAGE Editor.exe      or MAGE Editor.x86_64 on Linux
MAGE.exe             or MAGE.x86_64: the engine
packs/               your packs; the engine's example game is here
```

Start `MAGE Editor`. Nothing else is needed: no Godot and no other tool. **Play** starts the engine beside the editor, and **Pack › Build the game** makes the finished game with it.

### From this repository

You need:

- [Godot 4.7](https://godotengine.org/download)
- Python 3
- a checkout of [MAGE](https://github.com/Seaturtle5/MAGE), on its current `main` branch (the editor uses the engine's own reader and checker, and needs the same version of it)

Then, in this folder:

```sh
./run.sh --engine /path/to/MAGE
```

`--engine` points to the MAGE checkout (the folder that contains `engine/`). You can set `MAGE_ENGINE` instead; the launcher also looks for an engine folder beside this one. To use another Godot program, set `GODOT` or pass `--godot /path/to/godot`.

The first launch opens a working copy of the engine's example adventure, so you can look around and change things freely. To work on your own pack, choose **Pack → Open pack…** and pick its folder (**Open a recent pack** lists the last eight), or **Pack → New pack…**: give it a name and say what it is. A game of its own gets a title, a first place and a starting point, so **Play** starts it at once; more content for a game names the packs it builds on; a pack of pictures says whether its pictures fill in or replace. Leaving a pack with unsaved changes asks whether to save them.

The editor does not change the engine checkout. It keeps its preferences, recovery drafts and the saves of test plays in its own folder.

## The window

| Where | What |
|---|---|
| Top bar | **Pack** (new, open, recent packs, add another pack, import pictures, build the game), **Undo / Redo**, **Find anything**, **Create**, **Play**, the check result, and **Save**. The gear holds the theme, the interface size and Reduce motion. |
| Library (left) | Everything in your pack by kind, and the other loaded packs folded away. Choose an entry to open it, or drag it into a story, onto the map or onto a matching picker. |
| Home | Guided tasks, what you worked on with hints about what it still needs, and problems. |
| Stories | The board: the opened story as a flow, the stories around it as cards. |
| Map | The map as the game draws it, with the overview of the chosen place. |
| Details | Everything about the selected content. The small buttons beside its name show where it is used, rename it everywhere, duplicate it and delete it. |
| Side editor (right) | The selected story as blocks, with a preview underneath. |
| Status line | What just happened, with **Undo**, and where you are. |

**‹ ›** beside Home go back and forward through what you looked at. The **☰** button opens the lists of saved values and problems: choose a value to see every story that changes it and every story that reads it.

## The board

Opening a story (from the library, from Home, from another story's card) draws it on the board:

| Node | What it shows |
|---|---|
| ▶ The story's own part | Its name, and under it what starts it: an event's trigger, condition and how often it happens; "When the player talks to Wren" for a story inside other content; a row for each story that leads to it (click one to open it); or a warning that nothing leads there yet. Double-click it for its **Details**. |
| ❝ Text, ⚙ Actions | A run of text and actions in order, as one line: its first words, and "+3" for how many more blocks it holds. Rest the pointer on it to read them. |
| ◇ Check | An "only if": a row with a way out for each condition, and one for when none holds. |
| ☰ The player chooses | A row with a way out for each response. A ◈ marks a response that is only offered under a condition. |
| ⚔ Fight | The creature, and a row with a way out for each result that has its own part. |
| ■ Ends here, ↩ Goes back | Where the story stops. The ending's orange dot sends it on to another story. |
| ↗ Another story | A story this one leads to. Click it to open that story. |

The story reads from left to right. When it reaches the edge of the board it goes on on the next line, and the board breaks it again when you change the window's width. What a way out leads to stands to the right of its row.

- Click a node and the side editor lists the blocks it stands for, and nothing else: **This part**. A line above them says where the part stands ("Inside “Ask about the knife”"), the responses, answers and results it holds start folded as on the board, and the row under them adds a block after the part. **Whole story** lists every block with the part's blocks outlined; the editor remembers which of the two you use. It works the other way too: choose a block and its node is outlined.
- A node is worked on where it stands. Double-click it to change it: a text opens to write, an action or a check opens its window. Right-click it for the menu its blocks have. `Delete`, `Ctrl+C`, `Ctrl+X`, `Ctrl+V` and `Ctrl+D` work on the chosen nodes as on blocks.
- **Parts**, above the library, lists what a story is built from: Text, Action, Check, Response, Fight, Pause, Picture, Go on and Play, and the three actions you used last. Drag one onto a node and it lands after that node's blocks; drag it onto a line and it is put in there (the line is marked while you hold it over it); or drop it between the blocks on the right. A click on a part adds it after the chosen node, or at the story's end when none is chosen.
- A library entry is dropped the same way: on a node, or on a line.
- Drag a node onto a line to move its blocks there. Let go anywhere else and it goes back to its place.
- Drag a way out (a dot on the right of a node) onto the empty board to choose what should happen there: the list of parts opens for the start of that way.
- **Make it a story of its own…** in a node's or a block's menu takes the chosen blocks out into a new story, written after this one in the same file, and plays it where they stood; other stories can then lead to it too. Blocks that lead on to another story themselves can only be taken from the end of a story: there the story goes on with the new one instead.
- A problem the check finds is marked on the node it is in, with ⚠ and a red edge; rest the pointer on it to read it.
- Bubbles float along every line the way it leads. With **Reduce motion** in the settings the lines carry arrowheads instead.
- Orange dots are ways you can lead elsewhere: drag one to another story's card (a response, the ending, a played story). Right-click a line to remove the link. Blue lines follow from the blocks themselves.
- A very long story draws its first sixty parts and says how many blocks are further in.
- **The stories you open are tabs** above the board. A story opened from the library, from a line of the board or from a card gets a tab; click a tab to go back to that story. The × closes the tab (so do the wheel button and `Ctrl+W`), and right-click offers **Close the others** and **Close all**. Closing a tab closes nothing but the tab: the story and its changes stay in the pack. The editor remembers the open stories of a pack, and keeps at most twelve open: the one you looked at longest ago gives up its tab.
- **A blue dot marks what is not saved:** on the tab of a story with changes, and on each node whose blocks changed since you saved. **Save** takes the dots away.
- **All stories**, the first tab, shows the stories of your pack as cards, without a flow. Click a card to see its blocks, double-click it to open the story in a tab of its own.
- **A pack with more than forty stories shows them in groups,** one for each file, named by the file, with the number of its stories. A line between two groups says that stories of the one lead to stories of the other, and the row it starts from says how many ways. ▸ on a group lists its stories (click one to open it); ▦ shows the group's stories as cards with the lines between them, and **‹ Groups** leads back. The editor remembers which groups you opened.
- **After Play, the board shows where the game went:** the lines it took are drawn broad in green and the nodes it played have a green frame. **Last play** above the board hides it. It is shown until the file changes, since the game's lines are then no longer the ones on the board.
- **Focus only** leaves out the cards around the story. **Tidy up** puts everything back in its place after you moved it.

## Stories as blocks

Each block in the side editor is a sentence. The highlighted parts are chips: choose one to change it, or drop a library entry on it.

| To | Do |
|---|---|
| Add | **+ Text**, **+ Action** or **+ More** (at the story's own level it is named for what it holds: **+ Condition, response, fight…**) at the place you want it. Action opens "What should happen?": search with everyday words, fill in the sentence, **Add** or **Add & next**. You can also type a line you know. |
| Write | Double-click a text block, or choose **+ Text**, to open the writing window. Its toolbar has undo, **B**old and *I*talic, **Insert** (a name, he or she, a counter's number, a text kept for reuse), **Body** (words about the player's body), **Vary** (several versions, and how the game goes through them), **Only if…** and **Style** (a roll, a warning). Select words first to change those words. Long text fields on the Details page open the same window from **⤢ Write in a large window**. |
| Make it conditional | **⋯ → Only if…** puts the block (or all selected blocks) inside a condition. Add **Otherwise, if…** and **Otherwise** from the condition's own menu. |
| Move | Drag the handle; hold Ctrl to copy. Or use **⋯ → Move up / Move down**, or cut and paste. Shift-click and Ctrl-click select several blocks. |
| Copy between stories | Copy and paste work as lines of the content format, also to and from a text editor. |
| Work something out | Where a block takes an amount, choose **a calculation** and put it together from chips: numbers, counters, the signs, brackets, a random span, the smaller or larger of two numbers, a square root, a list's size or one of its entries. |
| Understand | **⋯ → Explain** says what a block does. **Show the line** shows the content format's line under every block. |
| Preview | The strip under the blocks shows the text as a sample player reads it. Conditions are marked taken or skipped for that sample. Actions are not applied; the preview stops at responses, pauses, links and fights. |

Some actions only work in certain stories (a fight action, "keep the item"). They are hidden elsewhere; **Show all** lists them greyed out with the reason.

Lists of responses that belong to other content open the same way: what the player can do at a place, a character's own actions, a creature's attacks.

## The map

A place stands where the game's own layout puts it: north is up, places joined by compass ways stand beside each other, ways up, down, inside and outside step off to the side. A ◆ is a fast-travel point, a small door on a path is a door, an arrow is a way that only leads one way, and a short dashed stub is a way that leaves this part of the map. Your own places are bright; places of other packs are outlined.

| To | Do |
|---|---|
| See another part of the world | Choose it in the list beside **MAP**: the game shows one region at a time, or the places of an area that belong to no region. |
| See what happens at a place | Click it. On the right, in this order: its ways out, what happens there (one line for each event: when, how often and what holds it back), who and what is there, and last its area, region and position. Double-click opens its details. |
| Add a door to a way | **+ Door on a way…** under the ways out: it asks which way when several have none, and adds the door on both sides. |
| Make something happen at a place | **+ Something happens here** under the place's events. |
| Connect two places | Drag from one to the other. The direction offered is the one the second place lies in; choose a door if the way goes through one. Hold Shift for a way that only leads one way. |
| Remove a way | Right-click its path, or use the ✕ beside it in the place's list of ways out. |
| Put a place somewhere of your own choosing | Hold Ctrl and drag it. The game then keeps it there, and the places joined to it by compass ways follow. **Let the game place it** on the right gives the position back. |
| Move around | Drag the background, turn the mouse wheel, or use **−**, **+** and **Fit**. The arrow keys go from place to place. |

## Trying it in the game

**▶ Play** in the top bar starts the real game on your pack as it is now, unsaved changes included, in its own window: from a starting point of the game, at the selected place, or straight into the story you are working on (**▶ Try it** above the blocks does the same). The story plays for the sample player chosen in the preview: its sex, its body form, its level and the values set for it. The game uses its own saves and settings for this; your own saves and the other packs are not touched. A pack with problems is not started; the first problem is shown instead.

**The way back.** While you play, the game notes the passages it shows. Open **▶ Play** again and it lists the last ones, the newest first; choose one and the editor opens its block, ready to change. Back in the editor, the board draws the way the game took through the story that is open (see the story board above). With a whole game beside your pack, the game checks only your pack when it starts, so a try-out starts in seconds. Play uses the engine beside the editor; if you keep the engine in a folder of its own, choose that folder once in **Pack → Build the game** (**Another…**) and Play uses it too.

The game is taken from the engine checkout the editor was started with. A built editor uses the MAGE engine's program lying in the same folder as its own (`MAGE.exe`, `MAGE.x86_64`); an `editor.cfg` beside the editor can name another game program (`program=` under `[game]`).

## Building the game

**Pack → Build the game…** makes the finished game from your pack. Unsaved changes are saved first.

![Build the game: the game's name and version, the packs in it, the engine and the systems it is made for, what goes with it, and where](docs/images/build.png)

| In the window | What it is for |
|---|---|
| **The game** | The game's name (the pack's title is offered) and its version. A version changed here is written into your pack and saved. |
| **Packs in the game** | Your pack and the packs it needs are ticked. Ticking a pack ticks what it needs; **All**, **None** and **Needed** tick many at once (with something typed in the search box, the packs shown). A pack left out that another needs is said, and **Add them** ticks it. |
| **Made for** | The engine to build with: the one beside the editor, or another version in a folder of its own (**Another…**; engines used before stay in the list). Tick the systems to make; a system whose engine file is not in that folder cannot be ticked and says which file is missing. |
| **With it** | An archive for each system; whether the game's folder stays beside the archives; starting the game when it is built; files to put beside the game's program (a licence, a manual). The game's icon is the picture chosen as **The game's icon** on your pack's page. |
| **Where** | The folder the game is made in. |

A bar shows how far the build is, and **Stop** ends it. What you chose is offered again at the next build of the same pack.

The editor asks the MAGE engine to check the packs and pack them into one content file, `content.mage`, which players cannot open to read or change. A game with problems is not built: the problems are listed, and a double-click on one opens it. Then the editor makes, each on a processor of its own:

- a folder under the game's name with `content.mage`, the engine's programs under the game's name and a `README.txt` for players
- one zip for each system to hand out (`My Game-windows.zip`, `My Game-linux.zip`), each with that system's program, `content.mage` and its README
- for macOS, `My Game-macos.zip` with `My Game.app` (for Macs with Intel and with Apple chips) and a README; the content file is inside the app, and the app's seal is made whole again, so it is as openable as the engine's own app (it is not checked by Apple: players confirm the first start)
- for Android, `My Game.apk`: the app with `content.mage` inside, the game's name, an ID of its own, signed with your key. The editor makes that key the first time and keeps it in its own folder (`android-key`); keep a copy, because an update of a game must be signed with the same key
- for the web, a folder `My Game-web` with the game's page and `My Game-web.zip` with the page at its top, ready to upload to a web host (on itch.io, as a game played in the browser); a browser cannot open the game from a folder

**The game's icon.** Your pack's own page (the pack's name in the library, or **Pack's page** in the build window) holds what the game shows of itself: its title, the line under it, who made it, its logo and background, and **The game's icon**. Choose a picture there (a square PNG of 512 pixels or more is best). The running game shows it on its window, and the build puts it into the Windows program, the Mac app, the Android app and the web page, in the sizes each wants. A Linux program has no icon of its own. The Windows program also carries the game's name, its version and the pack's authors, which Windows shows in the program's properties and in the task manager. The Android app carries the game's version too: the words Android shows, and the number it compares at an update (1.2.3 becomes 1020300, so a higher version installs over a lower one, and not the other way). On Android a launcher cuts every icon to its own shape: a picture with see-through parts is set inside the part that is always shown, on a plain light or dark colour that sets it off, and a picture that fills its square is kept whole inside that part, with its own edge colour around it.

Nothing else is needed: no Godot and no other tool. The engine's files are `MAGE.exe` for Windows, `MAGE.x86_64` for Linux, `MAGE-macos.zip` for macOS, `MAGE-android.apk` for Android and the folder `MAGE-web` for the web.

## Working beside other packs

A pack rarely stands alone: it uses the base pack's items, another author's places. When you open a pack, the editor looks in the folder it sits in and loads the packs that belong with it: the packs it needs, the packs that need it, and the other packs that need the same base pack. With a whole game this can be sixty packs.

- Your own pack opens at once. The others are read behind the scenes, and the check mark in the top bar says **Loading packs…** until they are in. You can already write.
- The other packs cannot be changed here. Using something of theirs adds the pack to the ones yours needs.
- After every change the editor checks the changed file at once, and then checks your whole pack against the others behind the scenes; problems appear on their blocks when it is done, usually within a second or two.
- **Check** in the top bar checks every loaded pack's stories again. With a whole game loaded this takes a quarter of a minute; you can keep working meanwhile.

Without the packs it uses, a pack shows a problem for everything it takes from them. If your packs are not kept side by side, add them with **Pack → Add another pack**.

![Importing six pictures at once: each gets its name from its file, and four are matched to the creatures of the same name](docs/images/pictures.png)

**A pack of pictures.** A pack can hold pictures for other packs' content. On the pack's own page, **Art** says how they count: **Replaces** puts them in place of the content's own pictures, **Fallback** only fills gaps. Import the pictures (**Pack → Import pictures**, or drop the files on the window): many can come in at once, with one artist for all, and a picture named like a piece of content (`forest_fox.png` for the creature `forest_fox`) is given to that content in the same step. For the others, open the other pack's character, place, creature or item from the library and choose the small **🖼** beside its name. Either way your pack adds the picture to that content, and the other pack's files stay as they are. **Pack → Content without a picture** lists the characters, creatures, places and items that still show none, in your pack or in every loaded pack; a row opens its content, and the list can be copied as text for an artist.

## Finding and changing across the pack

| To | Use |
|---|---|
| Jump anywhere | **Find anything**: content by name, your own stories by their text, values and commands. |
| Change a word in the story text | **Pack → Find and replace in story text**. Only the words players read are searched; every line is listed before anything changes. |
| See what moves a quest | Open the quest and choose **What moves it?**: each stage with the stories that set it, and a button to set it from another story. |
| See how packs depend on each other | **Pack → How the packs depend on each other**. |
| Go back in time | **Pack → History of changes** lists every change; choose one to go back to just after it. |

## Safety

- Every change is one step in Undo, named after what it did. Save is separate and explicit.
- Unsaved changes are copied to a recovery draft every 30 seconds and offered after a crash.
- **Rename** lists every line that will change before anything changes. Story text is not touched; a rename that would break something is taken back.
- **Delete** shows what uses the content and can remove the actions and links that use it.
- Saving stops if a file changed on disk since it was opened. Other packs are never changed.
- Content the editor cannot show as a control is kept exactly as it is in the file.

## Keys

| Key | Does |
|---|---|
| Ctrl+K | Find anything |
| Ctrl+S | Save all |
| Ctrl+Z, Ctrl+Shift+Z or Ctrl+Y | Undo, redo |
| Ctrl+H | Find and replace in story text |
| Alt+←, Alt+→ | Back and forward through what you looked at |
| Enter on a text block | Write it |
| Ctrl+Enter, Esc in the writing window | Keep the text, leave it |
| Ctrl+B, Ctrl+I in the writing window | Bold, italic |
| Alt+↑, Alt+↓ on a block | Move it up or down |
| ←, → on a block with parts | Fold it, unfold it |
| Shift+F10 or the Menu key on a block | Its menu |
| Ctrl+C, Ctrl+X, Ctrl+V, Delete on a block | Copy, cut, paste below, remove |
| Arrow keys on the map, Enter | Go from place to place, open the place |

Every drag has a menu or a key that does the same.

## Not finished

- There is no installer and no program for macOS: the downloads are a program for Windows and one for Linux. It has been run on Linux only.
- Games built for macOS, Android and the web are made on your own system from the engine's files; we have not yet run them on a Mac, a phone or a web server.
- The roles and change texts of saved values cannot be changed.
- In the writing window, variations and conditional words are written as marked text, not as panels; there is no spell check.
- The map does not set a region's travel order or map grid; a door that leads into an area is set in the door's details. Exits that stories make in play are placed by the game's layout but not drawn as paths.
- The board draws the flow of one story at a time and lays it out by itself: a node cannot be given a place of its own. Inside a story a line cannot be led to another node: the lines follow the order of the blocks, and a node is moved by dragging it onto a line. To lead a way to blocks further up, make those blocks a story of their own.
- The way of the last Play is worked out from the texts the game showed: between two nodes played one after the other the shortest way is drawn, which can be the wrong one where two ways are equally short. It is not drawn at all once the file has changed.
- On All stories of a large pack the groups are the pack's files, a group lists its first eighty stories, and the lines between groups are not sorted to keep them from crossing. Stories of the other packs are not on this board.
- With very many packs loaded (several thousand pieces of content), the preview under the blocks updates when you ask. A check of your own pack does not look again at the other packs' stories: a problem your change causes in another pack's story shows after **Check**.
- A board of every story of a large game is not drawn: beyond 150 cards the board shows the first ones and says how many are left out.

## For developers

The editor is a Godot 4.7 project in statically typed GDScript. `launch.py` stages it in a temporary project together with the content library of the MAGE checkout it is given, so it reads, compiles and checks content with the engine's own code and has no second grammar of its own. It changes pack files as text, within the exact lines an operation is about, so comments, attribution and anything unfamiliar stay as written.

## License

MAGE:EDITOR is licensed under [CC BY-NC-ND 4.0](https://creativecommons.org/licenses/by-nc-nd/4.0/), like MAGE itself. You may copy and share it unchanged, for non-commercial purposes, as long as you credit it. Selling it or sharing modified versions requires permission. Packs you make with it are your own work and belong to you. See [LICENSE](LICENSE) for the full terms.
