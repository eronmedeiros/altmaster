# Changelog

## 2.6.0 - 2027-01-02

- New **Quests** tab: the class quests and the quests of each dungeon that every character has done, with one row per dungeon and one column per character. Each cell shows how many are done and the total for that character, and a yellow **!** when there is something to do now. It needs the [Questie](https://www.curseforge.com/wow/addons/questie) addon, where the quests are read from. Log in once with each character to record its quests.
- **Quests tab**: click a cell to see its quests in order, with the state of each one, what it requires, and where it starts and ends. **Show Start on Map** and **Show End on Map** open the world map there.
- **Quests tab**: options to show only the dungeons with quests to do now, the raids and the Dungeon Set 2 (Tier 0.5) quests. If you do not use Questie, hide the tab with its **Hide This Tab** button or by turning off the **Quests** module in the options.
- **Character Info window**: new **Enable 3D Models** button, under the message that says the 3D model of other characters is turned off.
- Fixed the AltMaster window coming in front of the other AltMaster windows that were open (Character Info, Talents...) after the world map, a profession or the Legacy window was opened from it.
- Fixed the icons of the tabs on the left side (**Tab position**: Left) being cut in the shape of the tabs on the right.

## 2.5.0 - 2027-01-02

- **Inventory tab**: items and gold you mail to another of your characters show up in its Mail as soon as they are sent, without opening its mailbox. Item tooltips, the Mail column and the reagent totals count them too.
- **Inventory tab**: **All Alts** also lists the gold waiting in the mail (transfers, auction house sales, refunded bids), with who it is for, the subject and the sender. Search for "gold" to see only it.
- **Inventory and Guild Bank tabs**: the **List** checkbox is now **View as List**, and **All Alts** / **All Guilds** is next to it.
- New **Maximize** button in the AltMaster window, next to the close button, like the one on the world map: the window fills the screen. The same button puts it back at its previous size and position.
- The default width of the AltMaster window is now the smallest one that shows every text of the Characters tab whole, up to 90% of the screen. It follows the columns shown. If you resized the window before, use **Reset window size and position** in the options to get it.
- **Characters tab**: new columns **Experience**, **Rested** and **Full in**, the same as in the Rest & Buffs tab. They are hidden by default: turn them on in Settings > Characters > Columns shown.
- **Characters tab**: the column titles have the same height as in the Rest & Buffs tab.
- **Characters tab**: clicking a Respec cost no longer opens the Talents or Legacy window; click the Talents or Legacy cell for that.
- Fixed some texts of a row changing color slightly while the mouse was over a cell that can be clicked (Talents, Legacy, Location...).
- **Characters**, **Rest & Buffs** and **Professions** tabs: the cells that can be clicked have a gold border under the mouse. So do the characters' names in Characters and Rest & Buffs, where a click opens the Character Info window.
- **Characters tab**: clicking the titles of the Talents, Legacy and Respec columns no longer sorts the list.

## 2.4.1 - 2027-01-01

- Fixed recipe tooltips showing **Can learn** for characters that already learned it: the books that raise a profession to Expert (Expert Cookbook, Expert First Aid, Expert Fishing), Carrie's Cookbook, and recipes not named exactly like what they teach (the Transmute recipes, Elixir of Giants, Enchant Bracer - Healing and others).

## 2.4.0 - 2027-01-01

- New **Points to spend** notice: when the character you are playing has talent or Legacy points to spend, a window says how many, with buttons that open the game's own windows. It is shown after you log in and whenever the character gets more points, never in combat. Check **Don't show this again** to turn it off for that character; the option **Points to spend notice** (Settings > Characters) turns it on again.
- **Characters tab**: new column **Hearthstone**, next to Location, with the place where each character's Hearthstone takes it and its zone underneath. It can be hidden in the options. Log in once with each character to record it.
- **Characters tab**: the **Location** column shows the place, with its zone underneath. In a capital city, both columns show the city and the zone around it (Orgrimmar, Durotar); a building inside a town has the town's name too ("Gallows' End Tavern, Brill").
- **Columns** of the Characters, Rest & Buffs, Professions and Gold tabs: each one is now as wide as its longest text, so names, guilds and ranks are no longer cut. When the window is too narrow for all of them, only the widest ones shrink. You can still drag the edge of a title to resize a column, and right-click the titles to go back to the automatic widths. Column widths chosen before this version are reset.
- **Gold tab**: new column **Lvl** with the level of each character, also in the **Default sort** option.
- **ESC** closes only the window in front, and no longer the others with it. New option **ESC closes all windows of the same kind** (on by default): with several Character Info windows open, one ESC closes them all.
- Fixed the game's windows (Character, Talents, Friends...) staying behind the AltMaster window, even when clicked: now the last one opened or clicked is in front.

## 2.3.0 - 2026-12-31

- **Profession window** of your other characters: side tabs like the game's own window. The first one is the **Overview**, with every profession of the character, its skill and its spells; the others are its professions, one tab each. The window also has the game's size now, and its sounds when it opens and closes. Log in once with each character to record the spells shown in the Overview.
- **Reagents from All Characters**: a line under the title says how many items those reagents are enough for, in the game's profession window too.
- The **Professions** tab has a new icon, the one of the Overview in the game's profession window. New option **Tab icon** to use the icon of a profession instead, and another one for the **Rest & Buffs** tab, with every buff the classes can cast. The **Guild Bank** tab can have the tabard of one of your guilds, and then opens with that guild selected. With the white tabard it opens with the first guild of the list.
- New option **Profession window sounds** (on by default).
- **Characters tab**: clicking the Legacy column of the logged-in character opens the game's own Legacy window.
- **Professions tab**: Herbalism, Mining, Skinning and Fishing can be clicked too, and their recipes are recorded (Smelting, camping items...). Open each one once with the character to record them: until then they have an orange `*`.
- **Characters tab**: sorted by level, highest first, instead of last login, until you pick another column.
- New option **Default sort** for the Characters, Rest & Buffs, Professions, Inventory and Gold tabs, each in its own page of the options. Right-click the column titles to go back to it.
- **Professions tab**: the row is now highlighted with the mouse anywhere on it, also over the professions. Those that can be hovered or clicked still light up on their own.

## 2.2.0 - 2026-12-30

- New tab **Rest & Buffs**: experience and rested XP, now together with the active buffs of every character. Each world buff that some character has gets its own column with the time left (Dragonslayer, Warchief's Blessing / Might of Stormwind, Spirit of Zandalar, Songflower, Dire Maul, Darkmoon Faire...), and the other buffs are shown as icons. Log in once with each character to record its buffs.
- The **Experience**, **Rested** and **Full in** columns moved from the Characters tab to the Rest & Buffs tab. They are hidden when every character is at the maximum level. The Characters tab is now sorted by last login until you pick another column.
- **Character Info window**: new side tab **Buffs** with every active buff and its time left, by kind: world buffs, consumables, class buffs and others. Click a character in the Rest & Buffs tab to open it.
- **Characters tab**: click a location to open the world map there, with the character's face glowing at the place where it was last seen.
- **Guild Bank tab**: the new **More Info** button opens a window with the selected guild's message of the day, information and news, and a second side tab with its roster. It looks like the game's Guild & Communities window, but works for the guilds of all your characters. Log in once with a character of each guild to record it.
- `/am xp` (also `/am rest` and `/am buffs`) opens the Rest & Buffs tab; the new `/am chars` opens the Characters tab.

## 2.1.0 - 2026-12-29

- **Character Info window**: new option **3D model of other characters** (Settings > Appearance, off by default), which shows a 3D model of the characters that are not logged in, with their race and the gear they are wearing (not their own face and hair: Blizzard has no addon API to draw those). It works for characters of the same sex as the one you are logged in with; for the others, the window says so. A yellow **i** next to the model reminds that it is a generic one.
- **Character Info window**: the mouse wheel zooms the 3D model, and right-drag moves it up or down.
- **Character Info window**: click an equipment set in the Equipment Manager list to see it on the gear slots and the 3D model (nothing is equipped). Click it again to go back to the worn gear. The list now looks like the game's, with large icons and name cards.
- Fixed the background of the **Character Info window**, which was too high and left a black band at the bottom, and the one of the right side, which left a gray band.

## 2.0.0 - 2026-12-29

The whole interface was redone. Your recorded characters and settings are kept.

- The tabs at the bottom of the window are now on its right side, with an icon each: Characters, Professions, Inventory, Guild Bank, Gold, Settings and About. Hover one to see its name. The new option **Tab position** puts them on the right (default), on the left, or at the bottom with their names only, as before.
- The tabs stay on screen when the window is moved to the edge.
- **Professions tab**: one column per profession, with its icon and the skill of each character: crafting first, then gathering, then secondary. The names of the professions can be shown under the icons (option **Show profession names in the columns**, off by default).
- **Professions tab**: a search box for the items your characters can craft. Each result shows the item and who crafts it; click it to open that character's profession window on the recipe.
- Removed **Shift-click** to link a profession in chat: the game only opens these links while the character is online, so they did not work for your other characters.
- Fixed equipped items shown as `[]`, without their name, in the Inventory tab with **All alts**. Items already recorded this way are repaired.
- **Guild Bank tab**: the list on the left shows each guild once, with its tabard, its gold and when its bank was last seen, instead of one row per character. The **+** under a guild shows your characters in it. Log in with a character of each guild to record its tabard.
- **Inventory and Guild Bank tabs**: click a section header to close or open the section, or close and open all of them with the **Collapse all** button. AltMaster remembers the closed ones. Empty sections, and those not recorded yet, take a single line at the end. The section headers look like those of the Character window.
- New look, closer to the WoW Forever windows: the background and inner frame of the profession window, and simpler check boxes.
- **Inventory and Guild Bank tabs**: a **Group by** menu replaces the Sections checkbox. Items can now also be grouped by type: equipment, consumables, materials, recipes, quest items...
- **Inventory tab**: the **By bag** and **By letter** switches are now called **Separate bags** and **Separate letters**.
- **Inventory tab**: a **Filter** menu replaces the All, Bags, Bank, Mail, Auctions and Equipped buttons. Check any combination of them, or use **Only Bags**, **Only Bank**... for a single one.
- **Inventory tab**: items can be shown as icons or as a list, with the new **List** checkbox or in the options. One character and **All alts** each have their own choice. As icons, **All alts** shows each item once, with the total of every character; hover it to see how many each one has.
- Gold amounts look the same everywhere, without leading zeros: "7s 62c" instead of "0g 07s 62c".
- **Gold tab**: the chart shows the last 30 days, 12 weeks or 12 months instead of always 14 periods. The numbers can be changed in the options: 7 to 90 days, 4 to 52 weeks, 3 to 60 months.
- New option **Character icon**: show the class (default), the race or the spec (the talent tree with the most points) of the characters in the Characters, Professions, Inventory and Gold tabs. The icons are a little larger.
- **Guild Bank tab**: laid out like the Inventory tab. A **Filter** menu replaces the bank tab icons, so several tabs can be shown together, and the new **List** checkbox shows one item per line.
- **Guild Bank tab**: the new **All guilds** checkbox shows and searches the items of every guild bank at once, with which guild has each one.
- **Settings split into pages**: AltMaster, Appearance, Characters, Professions, Inventory, Guild Bank, Gold, Tooltips and Shortcuts. In the game's Options window they are under AltMaster; in the Settings tab they are listed on the left, and the columns of the Characters tab are chosen in one menu. Your settings are kept.
- New options to hide the icons of the Talents and Legacy columns (Characters tab).
- New option **Gold precision**: show gold, silver and copper, only gold and silver, or only gold. Each tab has its own, and so does the total at the top of the window. Tooltips always show every coin.
- The texts of every tab now use the same font size as the menus and buttons; some used a smaller one. The smallest size of the window is a little larger (960 x 420).
- The search box is in the same place in every tab that has one: the top right corner.
- Fixed the sliders of the Settings tab, which jumped back while being moved and could keep an earlier value.
- Fixed the character list of the Inventory tab: **Sort by name** did not put the names in alphabetical order.

## 1.2.0 - 2026-12-28

- **Gold tab** (new): how much gold each character earned and spent per day, week or month, where it came from and went to (loot, quests, merchants, repairs, auction house, training, respecs, flights, mail, trades, guild bank), and a chart of the last periods. Gold moved between your own characters counts too, and has its own column; it can be left out in the options (**Count transfers between your characters**). The history starts with this version.
- **Gold tab**: the gold history of a character can be erased (right-click it, or select it and click **Reset history**).
- **Gold module**: the Gold tab can be turned off in the options, like the other modules.
- **Modules**: turning a module off now only hides its information. AltMaster keeps recording everything, so nothing is missing when the module is turned on again.
- **About tab**: a link to report bugs on GitHub, ready to copy.

## 1.1.1 - 2026-12-27

- Fixed a Lua error ("attempt to compare local 'numeric', a secret number value") in dungeons: while the game hides the character's stats from addons, the last recorded ones are kept, and they are recorded again afterwards.

## 1.1.0 - 2026-12-27

- **Reagents from All Characters** no longer becomes tiny on recipes with many reagents: it keeps its normal size, and the whole recipe panel scrolls when it does not fit (the game's window and AltMaster's).
- The reagents of the game's own profession window are now arranged two per row, like Reagents from All Characters (can be turned off in the options).
- **Legacy**: Legacy Points earned by the account now show as available on every character, including the ones that have not logged in since (Characters tab and Legacy window).
- **Legacy**: the Legacy level is recorded again (the Legacy window's shield showed `?`).
- **Item tooltips**: the untranslated scrolls that Mages decipher ("Scroll: CWAL") now list your Mages and whether their Comprehension skill is high enough.
- **Item tooltips**: class books (Tome, Codex, Libram, Grimoire...) list your characters of that class and whether they know the spell. Log in once with each character to record it.
- **Item tooltips**: blueprints of Mining, Herbalism and Skinning now show their status on each character, like the other recipes.

## 1.0.4 - 2026-12-25

- "Reagents from Other Characters" is now called **Reagents from All Characters**, since the totals include the logged-in character.
- Characters tab and window total: amounts start at the highest coin that is not zero (`11c` instead of `0g 00s 11c`) and no longer have leading zeros (`2g 0s 3c` instead of `2g 00s 03c`).

## 1.0.3 - 2026-12-24

- Fixed a Lua error ("attempt to index local 'color', a secret table value") when pressing Shift with a creature or map pin tooltip open.

## 1.0.2 - 2026-12-23

- **Respec cost**: the Talents and Legacy windows show how much gold the next respec will cost, and the Characters tab has a Respec column next to each of them (can be hidden in the options). Prices start as an estimate (`~`) and are corrected with the real price when the class trainer asks to confirm a respec.

## 1.0.1 - 2026-12-22

- **Mail**: an arrow in the "To:" box of the Send Mail tab lists your other characters of the same realm and faction, the last one you mailed first.
- Files reorganized into Core, UI, Windows and Integrations folders.

## 1.0.0 - 2026-12-21

First public release.

- **Characters**: level, XP and rested XP (time until fully rested), gold, location, last login, mail waiting, talents, Legacy and transmog for every character.
- **Professions**: profession levels, and the profession window of offline characters rebuilt from their saved recipes (filters, reagents, Track Recipe, Auctionator prices).
- **Reagents from Other Characters**: reagent totals over all characters, in AltMaster's and in the game's profession window.
- **Inventory**: bags, bank, mail, auctions and equipped items of every character, with search across all alts.
- **Guild Bank**: every tab, as last seen by any character of the guild.
- **Character Info, Talents and Legacy windows** for any character.
- **Tooltips**: who owns an item (the top owner and "+N"; hold Shift for the full list) and recipe status per character.
- **World map**: the other characters' faces where each one was last seen.
- Options in the game's Options window and in the Settings side tab: each module (General, Professions, Inventory, Guild Bank) can be turned off, each Characters tab column can be hidden, and each window has its own scale.
