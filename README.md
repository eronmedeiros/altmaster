<p align="center"><img src="AltMaster.png" alt="AltMaster" width="256"></p>

# AltMaster

A World of Warcraft **Forever** addon (client 1.60.x, `## Interface: 16001`) to keep track of all your characters in one window styled like the native game UI.

## Usage

| Command | Action |
|---|---|
| `/am` or `/altmaster` | Toggle the main window |
| `/am chars` · `/am rest` (or `xp`, `buffs`) · `/am prof` · `/am inv` · `/am guild` · `/am gold` · `/am quests` | Open a specific tab |
| `/am minimap` | Show/hide the minimap button |
| `/am options` | Open AltMaster's options |
| `/am help` | List the commands |

Minimap button: left-click toggles the window, right-click opens the inventory, drag to move it.

AltMaster always opens on the **Opening tab** chosen in the options (Characters by default), whichever way it is opened: AltMaster button, minimap button, `/am`, key binding or action bar. Choose **Last tab used** to open it where you left it. If the chosen tab's module is off, it opens on the first tab that is on.

Other ways to open AltMaster (options section **Shortcuts**):
- **AltMaster button**: a round button you can turn on, resize (24–80 px) and drag anywhere on the screen. Click it to open or close AltMaster, right-click it for the settings. **Lock button position** keeps it from being dragged by accident; **Reset button position** puts it back near the middle of the screen.
- **Key binding**: set it in the Shortcuts page (click, then press a key or combination; right-click removes it) or in Options > Keybindings > AddOns > AltMaster.
- **Action bar**: **Put AltMaster on an action bar** puts an AltMaster icon on the cursor; click an action bar slot to drop it there. It is a macro called "AltMaster" that runs `/am` (addons cannot add spells), so it uses one macro slot (account-wide, or character-specific when the account slots are full).

The AltMaster window opens just wide enough to show every text of the Characters tab whole (up to 90% of the screen's width) and at 70% of the screen's height, in the top left corner where the game opens its own windows (Character, Friends, Spellbook). Move it by dragging its title and resize it by dragging the grip in its bottom right corner; the size and position are saved. The button next to the close button, like the one on the world map, makes the window fill the screen; the same button puts it back at its previous size and position. **Lock AltMaster window** in the options keeps it where it is (no moving, no resizing); **Reset window size and position** restores the defaults.

**Tabs** on the right edge of the window, drawn like the game's profession window tabs (hover one to see its name). The **Tab position** option moves them to the left edge, or below the window with their names instead of icons. They shrink when the window is too small for all of them:
- **Characters**, **Rest & Buffs**, **Professions**, **Inventory**, **Guild Bank** and **Gold**: the characters' data. The tabs of a module that is off are hidden.
- **Settings** (gear): the same options as Options > AddOns > AltMaster, in the same pages (listed on the left). A change made in one place shows in the other. Options of a module that is off are greyed out. If every module is off, the window opens on this tab.
- **About AltMaster** (AltMaster's icon): what the addon does, each module and whether it is on, the commands, a few tips and the link to report a bug.

ESC closes only the window in use (the last one opened or clicked), of AltMaster or of the game. With the option **ESC closes all windows of the same kind** (on by default), it also closes the other AltMaster windows of that kind: with several Character Info windows open, one ESC closes them all. In combat addons cannot take the key, so the game's own windows and the bags close first.

AltMaster's windows are above the game's. While a window of the game is open (character, talents, friends, world map...), the last one opened or clicked is in front.

## Features

### Columns (Characters, Rest & Buffs, Professions and Gold tabs)
- Each column is as wide as its longest text, counting every character (the Character column: the name, or the guild and rank under it).
- **Click** a column title to sort by it; click again to reverse. An arrow marks the sorted column.
- **Drag** the right edge of a column title to move the border with the next column (one grows, the other shrinks). Both keep the width you gave them.
- The columns always fill the table: the space left over is shared by the columns you did not resize. When the window is too narrow for every text, the widest columns shrink first and the others stay whole: make the window wider, or hide columns in the options.
- **Right-click** the titles to restore the default widths and order. The default order of each tab is chosen in the options (**Default sort**).
- Widths and sort order are saved per tab.

### Characters tab
- Guild name and rank under each character's name (recorded at login and when the guild or rank changes).
- Level, location (with an icon in a rested area), gold (starting at the highest coin that is not zero: `2g 0s 11c`, `3s 0c`, `11c`), and time since last login (`2mo 3d 4h 15m`).
- **Location** shows the place with its zone underneath. A building inside a town has the town's name too, also in Hearthstone ("Gallows' End Tavern, Brill"). In a capital city, Location and Hearthstone show the city and the zone around it (Orgrimmar, Durotar); the tooltip of the location has the district. Location and Hearthstone are sorted by zone.
- **Experience**, **Rested** and **Full in**: the same columns as in the Rest & Buffs tab, each with its own option. Hidden by default.
- Click a **location** to open the world map there: the character's face glows at the place where it was last seen (the last place outdoors, if it is in an instance), even when the faces are hidden on the map. Not available in combat.
- **Hearthstone**: the place where the character's Hearthstone takes it, with its zone underneath (`?` = not recorded yet: log in once).
- Sorted by level, highest first, until you pick another column (or another **Default sort** in the options). Talents, Legacy and Respec do not sort.
- **Mail**: number of letters waiting, with a dot colored by the letter that expires first: **red** under 3 days, **yellow** up to 14 days, **green** after that (`-` = empty mailbox, `?` = mailbox not opened yet). The tooltip shows when it expires; sorting puts the most urgent first. The Inventory tab's mail badge uses the same colors.
- **Talents**: icon of the tree with the most points and the points per tree (e.g. `31/20/0`). Click it to open the Talents window.
- **Legacy**: points spent in each Legacy tree (e.g. `2/7/0`). Characters with Legacy Points waiting to be spent are flagged: green background, `+N` and a mark. Points are earned by the whole account, so a new one shows on every character, even those that have not logged in since. The tooltip shows the Legacy level and the points spent in each Legacy tree. Click it to open the Legacy window (the game's own window for the logged-in character).
- **Transmog**: read-only checkbox, checked when transmog is enabled for that character (`?` until recorded). The game has no way for addons to ask for it, so it is read from the transmog NPC: talking to it with the character records the state (the NPC offers "enable" while it is off and "disable" while it is on), and picking either option updates it right away.
- Click a row to open that character's **Character Info** window; right-click to open its inventory; **Shift-click** to remove the character (asks first; the logged-in character cannot be removed).

### Rest & Buffs tab
- XP bar with a rested XP overlay, and rested XP shown as a % of a level (cap 150%). These columns are hidden when every character is at the maximum level.
- **Full in**: time until the character is fully rested, projected from the last XP snapshot; shows **Fully rested** once the cap is reached. Orange means outside a rested area (rest builds 4x slower).
- **No data** means the character's XP has not been recorded yet: log in with it once.
- **World buffs**: one column, with its icon, for each world buff that some character has: Rallying Cry of the Dragonslayer, Warchief's Blessing / Might of Stormwind, Spirit of Zandalar, Songflower Serenade, the Dire Maul tribute buffs, Sayge's Dark Fortune, Boon of Blackfathom and Traces of Silithyst. It shows the time left (the shortest one when a column has several buffs): yellow under 30 minutes, red under 10 (`-` = does not have it, `?` = not recorded yet).
- **Other buffs**: the icons of the other buffs, with `+N` when they do not all fit. Hover them for the names and times.
- Buff times stand still while a character is logged out, so they are shown as they were when it logged out.
- Sorted by who becomes fully rested first (max-level characters last) until you pick another column.
- Click a character to open the **Buffs** tab of its Character Info window.

### Professions tab
- Guild name and rank under each character's name, like the Characters tab (same row height).
- One column per profession, with its icon: crafting professions first, then gathering, then secondary, each group in alphabetical order. Hover an icon to see the name, or turn on **Show profession names in the columns** in the options. Characters that have the profession show their skill level / max.
- **Search** (top right, like in the Inventory and Guild Bank tabs): type the name of an item to see which characters can craft it. Each result shows the item, the character and its skill; click it to open that character's profession window on the recipe (the game's own window for the logged-in character). Only recorded recipes are found (see `*` below).
- **Click** a profession, gathering ones included (they have recipes too, like Smelting or the Fish Bowl):
  - logged-in character: opens the game's own profession window, shown above AltMaster;
  - other characters: opens AltMaster's profession window, rebuilt from the saved recipes (the server only answers profession links of online characters). It follows the game's Forever profession window: same size and art, side tabs (**Overview** with every profession of the character, then one tab per profession, so you can go from one to another without leaving the window), rank bar, recipe list with search and the **Filter** dropdown (**Has Skill Up**, **Have Materials**, **Slots**), collapsible categories and sub-categories in the game's order, skill-up icons and `[N]` craftable count, and a recipe form with the created item, description and reagents shown as `have/need Name` under **Reagents from <character>** (the character whose profession is shown, so the counts are clearly its own), followed by **Reagents from All Characters** (see below). The form also has **Track Recipe**, and with [Auctionator](https://www.curseforge.com/wow/addons/auctionator) installed it shows the same **To Craft** / **Profit** lines Auctionator adds to the game's window, from Auctionator's price data. "Have Materials" and the counts use that character's bags + bank; difficulty and skill-up icons are as of the last time the profession was opened on that character.
- **Reagents from All Characters**: a second reagent list, drawn exactly like the game's **Reagents**, where `have` is the total of every saved character (bags + bank + mail, the logged-in character included). Hover a reagent to see each character's count. A small grey line under the title says how many items they are enough for ("Enough to create 12 items"). It is shown in two places:
  - the game's own profession window: below the game's reagents, two per row (the game's reagents are arranged the same way, unless turned off in the options) (Auctionator's lines move below it). When it does not fit, the whole recipe panel scrolls (scroll bar or mouse wheel);
  - AltMaster's profession window: below the character's own reagents (the recipe panel scrolls too).
- An orange `*` means the recipes are not recorded yet: log in with that character and open the profession once.

### Inventory tab
- Character list with used/total bag and bank slots. **Left-click** a character to show its items; **right-click** to open its **Character Info** window (hover for a reminder).
- Item grid with search and a **Filter** menu: check any combination of Bags, Bank, Mail, Auctions and Equipped, or use **Only Bags**, **Only Bank**... for a single one. The locations shown are named on the line below; the button's reset icon shows everything again.
- **View as List** checkbox: checked, one item per line with its name, count and location; unchecked, item icons like in the bags. One character and **All Alts** each keep their own choice (icons and list by default). With **All Alts** in icons, each item has a single icon with the total of every character (one per section when grouped by location); hover it to see how many each character has.
- **Group by** menu: **Location** splits the items into **Bags**, **Bank**, **Mail**, **Auctions** and **Equipped** sections, each with its details (free slots, when it was recorded, letters); **Type** into Equipment, Consumables, Materials, Recipes, Quest items, Bags and ammunition, Other and Junk (poor quality); **None** shows everything together. While searching, sections without matches are hidden and each section header shows how many were found. The choice is saved, and it also applies to the **All Alts** results.
- Click a section header to close or open it, or use **Collapse all** / **Expand all**. Closed sections are remembered, and **Collapse all** / **Expand all** also applies to the other **Group by** choices. Locations with nothing in them, or not recorded yet, are only named in a line at the end. Searches show the matches of every section, closed or not.
- **Separate bags** / **Separate letters** switch on the Bags, Bank and Mail section headers: checked, the section is split into one group per bag (name, icon, free slots) or per letter (sender, subject, expiration, money, COD); unchecked, all its items are shown together. Each switch is saved.
- Searches end with a **Total** line: items found and stacks (plus how many characters, with **All Alts**).
- **Mail** shows the items waiting in the mailbox, letter count, money attached, and when the first mail expires (red when under 3 days). Item tooltips show sender, expiration and COD. A mail icon next to each character shows how many letters are waiting. Items and gold you mail to another of your characters show up there as soon as they are sent, without opening its mailbox; they are marked as sent since it was last seen.
- **Auctions** shows the character's own auctions, recorded every time it opens the auction house (and after posting or cancelling there). Item tooltips show time left, buyout and current bid. Sold auctions, and auctions past their end, are shown in grey; the section header counts them. Opening the auction house again replaces the list. Opening a mailbox also removes the auctions whose letter is waiting there ("Auction successful", "Auction expired" or "Auction cancelled").
- **All Alts** checkbox: lists the items of every character, with who owns each one and where (sorted by name, limited to the locations checked in the Filter menu). Type an item name to search them. Gold waiting in the mail (transfers, auction house sales, refunded bids) is listed too, one line per letter, or as a single icon whose tooltip has every letter; search for "gold", the subject or the sender to find it.

### Guild Bank tab
- Left: every guild your characters are in, with its tabard, its gold and when its bank was last recorded. The **+** under a guild shows those characters with their level (AltMaster remembers which guilds are open). Click a guild to show its bank; hover it to see the rank of each character. Characters without a guild are not listed. The game only gives the tabard of the logged-in character's guild: log in once with a character of each guild to record it.
- Right: the selected guild's bank, with search, guild money and when it was recorded and by whom.
- **Filter** menu: check the bank tabs to show, or use **Only ...** for a single one (dimmed icon = not recorded yet). The x on the button shows all of them again; so does choosing another guild.
- **View as List**: one item per line, with its name, count and bank tab, instead of icons. One guild and **All Guilds** each keep their own choice (icons and list by default).
- **All Guilds** checkbox: the items of every guild bank, with which guild has each one. Type an item name to search them. The Filter menu then lists the guilds, and Group by has **Guild** instead of Bank tab. As icons, each item is shown once, with the total of every guild. Click a line of the list, or a guild on the left, to go back to that guild's bank.
- **Group by** menu: **Bank tab** (name, slots used, when it was recorded), **Type** (as in the Inventory tab) or **None**. Sections close and open like in the Inventory tab. While searching, a total is shown under the items.
- The bank belongs to the guild: all characters of the same guild show the same data. It is recorded when a character opens the guild bank: AltMaster asks the server for each tab the character can view, one at a time, and reads it again when items move. Tabs the character cannot view keep what another character recorded.
- **More Info** button: opens the guild window of the selected guild (hidden with **All Guilds**). It is read-only and laid out like the game's Guild & Communities window, with two side tabs:
  - **Info**: message of the day, guild information and guild news (hover an item to see it, Shift-click to link it).
  - **Roster**: level, class, name, rank and note, with the number of members above. Click a column title to sort, again to reverse. Your own characters are highlighted.
  - The game only gives this for the logged-in character's guild, which is shown live. Other guilds are shown as last recorded, and the bottom of the window says when and by whom. Who is online and officer notes are not recorded.
- Item tooltips also list the guild banks that hold the item.

### Gold tab
- Gold earned and spent by each character per **Day**, **Week** (Monday to Sunday) or **Month**; the arrows go to earlier periods. Days follow the computer's clock.
- Columns: **Lvl** (the character's level), **Earned**, **Spent**, **Result** (earned minus spent), **Transfers** (gold moved between your characters) and **Balance** (gold at the end of the period).
- Right side: the gold in and out by category with the total (the same as Earned and Spent), and a chart with the result of the last 30 days, 12 weeks or 12 months (the numbers can be changed in the options) (hover a bar for its numbers, click it to show that period). It shows every character together; click a character to see only that one; click it again, or anywhere on the tab outside the list's characters and the controls, to go back to all of them. The chart is hidden when the window is too short for it.
- Categories: loot, quests, merchants, repairs, auction house, training, respecs, flights, mail (postage included), trades, guild bank and other. The game does not say why the gold changed: AltMaster goes by the window that is open and the letters taken or sent, so a few changes can land in the wrong category. The totals are always right.
- **Between your characters** (mail between them, account bank) counts as spent by the character that sends the gold and earned by the one that gets it. Turn off **Count transfers between your characters** in the options (Gold module) to leave it out of Earned, Spent and Result.
- **Not tracked** (changed while AltMaster was not running, e.g. the addon was disabled) is never part of the result.
- **Reset history**: right-click a character, or select it and use the button. It asks first, and erases everything recorded for that character. Removing a character from AltMaster erases it too.

### Quests tab
- Needs the [Questie](https://www.curseforge.com/wow/addons/questie) addon: the quests are read from it every session, so they follow its updates. Without it only this tab is empty: **Hide This Tab** there, or the **Quests** module in the options, removes it.
- One row for the class quests and one for each dungeon, by level; one column per character, in alphabetical order, with the first name above the last name and the level under them. When they do not all fit, use the scroll bar under the table or Shift + mouse wheel.
- Each cell shows the quests done and the total for that character (faction, race, class and professions): green = all done, yellow with `!` = there is something to do now, white = waiting for another quest, grey = level too low, `-` = no quests, `*` = log in once with the character.
- Not counted: repeatable and holiday quests, and optional ones that only lead to another quest. Of quests that exclude each other, one is enough.
- Click a cell to open a window with the sequences, the state of each quest, its requirements, where it starts and ends, and **Show on Map**.

### Talents window
- Opened from the Talents column of the Characters tab. The game's Talents window only shows the logged-in character, so AltMaster rebuilds it from the saved talents, following the game's Forever Talents window: same size and art, class background, the three trees side by side with their header (icon, name, points spent), square talent buttons with their rank (yellow = maxed, green = partly spent, grey = no points in it; unspent points are shown in green in the unspent points box), arrows between talents, the unspent points box and the Primary/Secondary tabs (checkmark on the active one).
- Read-only: talent tooltips show the spell and the rank; shift-click links the spell. **Copy loadout** shows the loadout as text, ready to import in the game.
- Recorded at login and whenever talents change. The tree layout is saved once per class.

### Legacy window
- Opened from the Legacy column of the Characters tab, or with the **Legacy** button of the Talents window. A read-only copy of the game's Legacy Tree page: same size and art, the Professions, Adventure and Progression cards on the left (click one to show it), the Legacy Points bar with the Legacy level shield on top, the selected tree's big icon with the points spent in it, and its talents with their rank (`rank/max`) and arrows, colored like the Talents window. When Legacy Points are waiting to be spent, the points bar glows and says how many.
- Recorded at login and whenever talents change, like the class talents.

### Points to spend notice
- When the logged-in character has talent points (active specialization) or Legacy Points to spend, a small window says how many, with a button for each that opens the game's own window. Legacy Points only count when they are enough to buy something.
- Shown a few seconds after login or `/reload`, and again whenever the character has more points than before (level up, respec...). In combat, or while the game's Talents or Legacy window is open, it waits.
- **Don't show this again for <character>** turns it off for that character only. The option **Points to spend notice (this character)** turns it on again. It is part of the General module.

### Respec cost
- The bottom line of the Talents and Legacy windows, and the **Respec** columns next to Talents and Legacy in the Characters tab, show the gold the next respec will cost.
- `~` marks an estimate: the game only tells the price at the class trainer. When the trainer asks to confirm a respec, AltMaster records the real price, even if you cancel. After you pay for one, it estimates the next price.
- Estimates use prices reported by players, not published by Blizzard: talents 1g, 5g, 10g and up to 50g, one step less per week without a respec; Legacy 10g, 20g, 40g (`+` = may be higher), with no known price drop. A character that already had a respec before this was recorded starts at the first price until it visits the trainer.

### Character Info window
- **One window per character**: opening another character opens a second window (a little below and to the right of the last one) instead of replacing the first, so characters can be compared side by side. Opening a character whose window is already open brings it to the front. Each window keeps its own selected tab and open/closed categories; ESC closes them all at once, or one at a time (option).
- Opened by right-clicking a character in the Inventory tab. The game's Character window only shows the logged-in character, so AltMaster rebuilds it from the saved equipment, following the game's Forever Character window: same size and art, race background, gear slots in the game's places (left, right and weapons at the bottom) with item tooltips (shift-click links the item).
- The 3D model: the logged-in character as it is; other characters, when the option **3D model of other characters** is on (off by default; the **Enable 3D Models** button in the window turns it on), with their race and saved gear, but not their own face, hair and skin (Blizzard has no addon API to draw those for a character that is not logged in). The API also only draws characters of the same sex as the logged-in one: for the others, a note is shown instead. A yellow **i** next to the model says that it is a generic one. Drag the model to turn it, right-drag to move it up or down, and use the mouse wheel to zoom.
- The two small tabs on top of the right side, like the game's:
  - **Character Stats**: the stats as the game's Character window showed them the last time the character was played — General (Health, Mana/Rage/Energy, Movement Speed), Primary Attributes (Strength, Agility, Stamina, Intellect, Spirit), Weapons, Modifiers, Defense and Resistance, with the game's own tooltips. They include the buffs that were active when they were recorded (never during combat). The list scrolls with the mouse wheel.
  - **Equipment Manager**: the character's saved equipment sets, like the game's list: a large icon and the name, a tick on the one being worn, and the name in red when items are missing (hover a set for its items). Click a set to see it in the window, on the gear slots and the 3D model; click it again to go back to the worn gear. Nothing is equipped.
- The title bar (right, next to the close button) says when what is shown was recorded ("Recorded 2 h ago"; "Live" for the logged-in character): the stats, the equipment sets or the selected side tab's list.
- **Side tabs** on the right edge, like the game's Character window: **Character** (the gear), **Buffs** (every active buff with its time left, by kind: world buffs, consumables, class buffs and others), **Reputation** (factions by group, with standing bars), **Skills** (weapon skills, armor, languages... with their levels), **Player vs. Player** (PvP rank and progress, season, honorable kills), **Currency** and **Statistics** (by category). The lists look like the game's: categories with the +/- button and sub-categories with the open/closed arrow, which open and close them (kept while the game runs), the game's bars for reputation and skills. Every list is what the character had the last time it was played: log in once with each character to record it.

### World map
- The other characters are shown on the world map with their race's face (the class icon when the client has no face for the race), in a ring of their class color, at the place where each one was last seen. They also appear on the continent map. Hover a face for the character's name, level, race, class, zone and last login (characters standing at the same place are listed together).
- The round **AltMaster** button in the map's top left corner (stacked with other addons' map buttons, e.g. Questie's):
  - **Left-click** shows or hides every character's face at once (the button's icon is dimmed while they are hidden).
  - **Right-click** opens a menu with one checkbox per character to show or hide its face, plus **Show all** and **Hide all**. Characters with no recorded location yet are greyed out.
  - Both choices are saved.
- The logged-in character is not listed: the game's own arrow already shows it.

### Options
Options > AddOns > **AltMaster** (or `/am options`), or the **Settings** side tab of the AltMaster window. Both show the same options, split into the same pages: in the game's Options window the pages are under **AltMaster** (its + button); in the Settings tab they are listed on the left.

| Page | Option | Default |
|---|---|---|
| AltMaster ("General" in the Settings tab) | Opening tab: the tab shown every time AltMaster is opened (Characters, Rest & Buffs, Professions, Inventory, Guild Bank, Gold, Settings, About or Last tab used) | Characters |
| AltMaster | Lock AltMaster window (no moving, no resizing) | off |
| AltMaster | ESC closes all windows of the same kind (off = one window per ESC) | on |
| AltMaster | Modules: General (Characters and Rest & Buffs tabs), Professions, Inventory, Guild Bank, Gold, Quests | on |
| Appearance | Tab position: Right, Left (icons) or Bottom (names only) | Right |
| Appearance | Character icon in the tabs: Class, Race or Spec (the talent tree with the most points) | Class |
| Appearance | 3D model of other characters (Character Info window; off = only the logged-in character has one; the model is a generic one) | off |
| Appearance | Gold precision: smallest coin shown (0g 0s 0c, 0g 0s or 0g), one option each for the total at the top and the Characters, Inventory, Guild Bank and Gold tabs | 0g 0s 0c |
| Appearance | Window scale (70%–150%), one option per window: AltMaster, Profession, Character Info, Talents, Legacy, Guild and Quests | 100% |
| Characters | Default sort: Name, Level, Location, Hearthstone, Gold or Last login | Level |
| Characters | Columns shown: Experience, Rested, Full in, Location, Hearthstone, Gold, Mail, Talents, Legacy points, Respec cost, Transmog, Last login | all but Experience, Rested and Full in |
| Rest & Buffs | Tab icon: any buff the classes can cast | Power Word: Fortitude |
| Rest & Buffs | Default sort: Name, Level, Rested or Full in | Full in |
| Rest & Buffs | Columns shown: Experience, World buffs, Other buffs | all |
| Characters | Icon in the Talents column | on |
| Characters | Icon in the Legacy column | on |
| Characters | Points to spend notice (this character): each character has its own choice | on |
| Professions | Tab icon: the Overview icon of the game's profession window, or a profession | Overview |
| Professions | Profession window sounds (window of your other characters) | on |
| Professions | Default sort: Name or Level | Level |
| Professions | Show profession names in the columns | off |
| Professions | Reagents from All Characters in the game's profession window | on |
| Professions | Two reagents per row in the game's profession window (off = the game's layout) | on |
| Professions | Count mail in Reagents from All Characters | on |
| Inventory | Default sort of the character list: Name, Level or Free bag space (same as the menu above the list) | Name |
| Inventory | Group items by: Location, Type or None (same as the tab's Group by menu) | Location |
| Inventory | Item view: one character (Icons or List) | Icons |
| Inventory | Item view: All Alts (Icons or List) | List |
| Inventory | Item columns: most items per row (0–30; a wider window shows more, up to this number) | No limit |
| Inventory | Character list in the mailbox (arrow in the "To:" box, last mailed first) | on |
| Guild Bank | Tab icon: white tabard, or the tabard of one of your characters' guilds (the tab opens with that guild selected, or with the first of the list for the white tabard; white again when no character is in it any more) | White tabard |
| Guild Bank | Group items by: Bank tab, Type or None (same as the tab's Group by menu) | Bank tab |
| Guild Bank | Item view: one guild (Icons or List) | Icons |
| Guild Bank | Item view: All Guilds (Icons or List) | List |
| Guild Bank | Item columns: most items per row (0–30) | No limit |
| Gold | Default sort: Name, Level, Earned, Spent, Result, Transfers or Balance | Result |
| Gold | Count transfers between your characters (part of Earned, Spent and Result) | on |
| Gold | Chart: days shown (7–90) | 30 |
| Gold | Chart: weeks shown (4–52) | 12 |
| Gold | Chart: months shown (3–60) | 12 |
| Quests | Only dungeons with quests to do now | off |
| Quests | Show raids | off |
| Quests | Show Dungeon Set 2 (Tier 0.5) | off |
| Tooltips | Items: counts on alts | on |
| Tooltips | Items: guild bank counts | on |
| Tooltips | Recipes: status on alts | on |
| Shortcuts | Hide minimap button | off |
| Shortcuts | Key to open AltMaster | none |
| Shortcuts | Show AltMaster button | off |
| Shortcuts | Button size (24–80 px) | 40 px |
| Shortcuts | Lock button position | off |

The first page also has the **Reset window size and position** button (every window back to 100% and its default place) and, in the game's Options window, **Open AltMaster**. The Shortcuts page has **Put AltMaster on an action bar** and **Reset button position**.

#### Modules
Each module can be turned off. A module that is off only hides its information (tabs, tooltip lines, its part of the Character Info window), and its other options are greyed out. AltMaster keeps recording everything, so nothing is missing when the module is turned on again.

| Module | What it covers |
|---|---|
| General | Characters tab: gold, location, talents and Legacy, transmog; Rest & Buffs tab: XP, rested XP, active buffs; the characters' faces on the world map; the stats, buffs, reputation, skills, PvP, currency and statistics of the Character Info window |
| Professions | Professions tab: profession levels, recipes, AltMaster's profession window, recipe tooltips, Reagents from All Characters |
| Inventory | Inventory tab: bags, bank, equipment and equipment sets, mail, auctions, the Character Info window, item count tooltips |
| Guild Bank | Guild Bank tab: guild banks, guild bank counts in item tooltips |
| Gold | Gold tab: gold earned and spent by each character |
| Quests | Quests tab: class and dungeon quests of each character (needs Questie) |

Reagents from All Characters needs both the Professions and the Inventory modules. If every module is off, the AltMaster window opens on its Settings tab.

### Item tooltips
- Every item lists each alt that owns it, with the count in **bags + bank** (plus **mail** when some are waiting in the mailbox). Alts that do not own the item are not listed.
- Recipes, patterns, plans, formulas, schematics and manuals list every alt that has the matching profession, with its skill and status:
  - **Known**: the alt has already learned it.
  - **Can learn**: the alt can learn it now.
  - **Can learn at N (now X)**: the alt needs more skill.
  - **not scanned**: open the profession window on that alt once.
- Books that raise a profession to Expert (Expert Cookbook...) show **Known** when the alt's maximum skill is already 225 or more.
- Blueprints of the gathering professions (Mining, Herbalism, Skinning) work the same way; **not scanned** there means that the alt has to log in once.
- Class books (Tome, Codex, Libram, Grimoire...) list every alt of that class, with its level: **Known**, **Can learn**, **Can learn at level N** or **not scanned** (log in once).
- Untranslated scrolls ("Scroll: CWAL") list every Mage, with its Comprehension skill: **Can decipher**, **Can decipher at N (now X)** or **Comprehension not learned**.

## How data is collected

Data is saved per character when you play it:

| Data | When it is recorded |
|---|---|
| Level, XP, rested XP, gold, location | Login and on change (logout only saves the timestamp: the client reports 0 for XP and gold while logging out) |
| Hearthstone location | Login, zone change and when it is set at an innkeeper |
| Gold history | Every time the gold changes (starts with the first login with this version) |
| Active buffs | Login and on change; the time left is saved at logout. While the game hides buffs from addons, the last ones recorded are kept |
| Position on the world map | Login, zone change and every 10 seconds (not inside instances: the last outdoor position is kept) |
| Profession levels | Login and on skill change |
| Transmog on/off | When talking to a transmog NPC |
| Known recipes | When you open the profession window (each profession once) |
| Class books and gathering blueprints already learned | Login and whenever a spell or recipe is learned |
| Comprehension skill (untranslated scrolls) | Login and on skill change, with the other skills (General module) |
| Bags and equipment | Login and on change |
| Bank | When you open the bank |
| Mailbox | When you open a mailbox (mail is not marked as read), and when another of your characters sends it a letter |
| Auctions | When you open the auction house; sold/returned ones are also removed when their letter is seen in the mailbox |
| Guild bank | When you open the guild bank (every tab the character can view) |
| Guild message of the day, information, news, roster | Login and on change, for the logged-in character's guild |
| Talents, Legacy trees | Login and whenever talents or the active specialization change |
| Respec cost | When the class trainer asks to confirm a talent or Legacy respec (it can be canceled), and when a respec is paid |

## Reporting bugs

Open an issue at https://github.com/eronmedeiros/altmaster/issues/new with what you were doing, what happened and the error message, if there was one. You can also add screenshots. The link is also in the About tab, ready to copy.

## Limitations

- Each character must log in at least once to appear.
- SavedVariables are per WoW account (`WTF\Account\<ACCOUNT>`), so characters from another WoW account (e.g. `#1` vs `#2`) are not shared.
- Rested XP uses the Classic rules: 5% of a level per 8 hours in a rested area, 1/4 of that outside, cap 1.5 levels.
- Recipe "Known" status is matched by name (recipe item name without its `Recipe:`/`Pattern:` prefix against known recipe and crafted item names).

## Files

| File | Purpose |
|---|---|
| `AltMaster.toc` | Addon manifest (lists every file, in load order) |
| `Bindings.xml` | Key binding that opens AltMaster |
| `Media/Icon.tga` | Addon icon |
| **Core/** | **Data, recording and options** |
| `Core/Core.lua` | Saved variables, event dispatcher, modules, formatting helpers, rested XP math |
| `Core/Scanner.lua` | Records character, XP, talent, Legacy, profession, recipe, bag, bank, mail, auction, equipment and guild bank data |
| `Core/CharacterData.lua` | Records the stats, equipment sets, reputation, skills, currency, PvP rank and statistics of the logged-in character |
| `Core/Buffs.lua` | Records the active buffs and their time left; the list of world buffs |
| `Core/GuildInfo.lua` | Records the message of the day, information, news and roster of the logged-in character's guild |
| `Core/BuffData.lua` | Spell IDs of consumables and class buffs (generated from the game's data) |
| `Core/ZoneData.lua` | Area IDs of the places of each zone (generated from the game's data), to show the zone of a Hearthstone |
| `Core/Learnables.lua` | Class books, gathering blueprints and untranslated scrolls, and which of them each character learned |
| `Core/QuestLog.lua` | Completed quests and quest log of each character |
| `Core/QuestData.lua` | Class and dungeon quests, read from Questie, and their state for each character |
| `Core/Options.lua` | The options (one list for both places) and the page in the game's Options window |
| **UI/** | **Main window and its tabs** |
| `UI/Widgets.lua` | Reusable UI widgets and helpers (windows, scroll list, sortable table, XP bar, item button, search box, side tab, item grid, character sort) |
| `UI/Escape.lua` | What ESC closes: the window in front |
| `UI/Main.lua` | Main window, tabs and slash commands |
| `UI/Characters.lua` | Characters tab |
| `UI/Rest.lua` | Rest & Buffs tab |
| `UI/Professions.lua` | Professions tab; opens the game's profession window above AltMaster |
| `UI/Inventory.lua` | Inventory tab |
| `UI/Guild.lua` | Guild Bank tab |
| `UI/Quests.lua` | Quests tab |
| `UI/About.lua` | About side tab |
| `UI/Settings.lua` | Settings side tab (same options as the game's Options window) |
| **Windows/** | **Windows opened above the main one** |
| `Windows/QuestWindow.lua` | Sequences of the quests of a cell of the Quests tab |
| `Windows/ProfessionWindow.lua` | Profession window for offline characters, modeled on the game's Forever profession window |
| `Windows/ProfessionOverview.lua` | Overview tab of that window: a card per profession, with its rank bar and spells |
| `Windows/ReagentSection.lua` | Reagent lists drawn like the game's; adds "Reagents from All Characters" to the game's profession window |
| `Windows/CharacterWindow.lua` | Character Info window (equipped items) for any character, modeled on the game's Forever Character window |
| `Windows/CharacterTabs.lua` | The Character Info window's side tabs (Buffs, Reputation, Skills, PvP, Currency, Statistics) and its Stats / Equipment Manager tabs |
| `Windows/TalentWindow.lua` | Talents window (read-only copy of the game's) |
| `Core/Respec.lua` | Price of the next talent and Legacy respec |
| `Windows/LegacyWindow.lua` | Legacy window (Legacy Points trees, read-only) |
| `Windows/PointsNotice.lua` | Notice of talent and Legacy points to spend, with buttons that open the game's windows |
| `Windows/GuildWindow.lua` | Guild window (Info and Roster, read-only), modeled on the game's Guild & Communities window |
| **Integrations/** | **Additions to the game's own UI** |
| `Integrations/Tooltip.lua` | Item tooltip additions (owner counts, recipe status) |
| `Integrations/Minimap.lua` | Minimap button |
| `Integrations/Shortcuts.lua` | Floating AltMaster button, key binding and the action bar macro |
| `Integrations/Mail.lua` | Mailbox additions: the list of your characters in the "To:" box |
| `Integrations/WorldMap.lua`, `Integrations/WorldMap.xml` | Characters' faces on the world map and the map button that shows/hides them |

## Installation

Copy the `AltMaster` folder into `World of Warcraft\_forever_\Interface\AddOns\` (or install it from CurseForge), then restart the game or run `/reload`.

## Development

For development, the `AltMaster` folder can be linked into the game's AddOns folder instead of copied (on Windows: `mklink /J "<WoW>\_forever_\Interface\AddOns\AltMaster" "<repo>\AltMaster"`). Edit the files and run `/reload` in game.

## Support

AltMaster is free and always will be. If it saves you time and you want to say thanks, you can buy me a coffee on [Ko-fi](https://ko-fi.com/eronmedeiros).

## License

MIT. See [LICENSE](LICENSE). Copyright (c) 2026 Eron Medeiros.
