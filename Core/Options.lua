-- AltMaster: options. Every option is stored in AltMasterDB.settings (defaults in Core/Core.lua).
-- AM.OPTION_PAGES describes them once, split into pages; two places show them:
--   * the game's Options window (Options > AddOns > AltMaster), built here: the first page is
--     AltMaster's own, the others are under it;
--   * the Settings side tab of the AltMaster window (UI/Settings.lua).
-- Both read and write through AM.GetOption / AM.SetOption, so they always agree.
local _, AM = ...

local category

-- Scale of every AltMaster window (AM.windows), each from its own option
function AM:ApplyScale()
	for _, f in ipairs(AM.windows) do f:SetScale(AM.WindowScale(f.amScaleKey)) end
	AM:ApplyMainLayout()
end

-- Opens AltMaster's page in the game's Options window
function AM:OpenOptions()
	if category then Settings.OpenToCategory(category:GetID()) end
end

---------------------------------------------------------------------------
-- The options
---------------------------------------------------------------------------
-- Page: { key=, title=, items = { ... }, module = the module all of it belongs to (optional) }
-- Item kinds:
--   header:   label=
--   multi:    label=, items = { checkboxes }: which of them are on
--   checkbox: tbl = function returning the table that holds the value, key=, default=
--   slider:   key=, default=, min=, max=, step=, format = function(value) -> text
--   button:   text=, func=; inWindow = false hides it in the AltMaster window
--   keybind:  the key that opens AltMaster (Bindings.xml)
--   dropdown: tbl=, key=, default=, choices = function returning { { value=, label= }, ... }
-- Every item can have label=, tooltip=, onChange = function(value), and
-- dependsOn = module key (greyed out while that module is off), or parent = the id= of a
-- checkbox (greyed out while it is off). module = key marks the checkbox that turns that
-- module on or off. variable= names the game's setting (default "AltMaster_" .. key).
local function Settings_() return AltMasterDB.settings end
local function Modules() return AltMasterDB.settings.modules end
local function Minimap_() return AltMasterDB.settings.minimap end
local function Float() return AltMasterDB.settings.floatButton end
local function UpdateFloat() if AM.UpdateFloatingButton then AM:UpdateFloatingButton() end end

local function Scales() return AltMasterDB.settings.scales end
local function CharColumns() return AltMasterDB.settings.characterColumns end

-- Icons or list in the Inventory and Guild Bank tabs
local function ViewOption(module, key, default, label, what)
	return { kind = "dropdown", tbl = Settings_, key = key, default = default, label = label, dependsOn = module,
		choices = function()
			return {
				{ value = "icons", label = default == "icons" and "Icons (default)" or "Icons" },
				{ value = "list", label = default == "list" and "List (default)" or "List" },
			}
		end,
		tooltip = what .. ". Icons: item icons, like in the bags. List: one item per line, with its name. Same as the View as List checkbox in that tab.",
		onChange = function() AM:RefreshUI(module) end }
end

-- Shows or hides information in the Characters tab, or in the Rest & Buffs one (General module)
local function ColumnOption(key, label, what, panel, tab, default)
	return { kind = "checkbox", tbl = CharColumns, key = key, variable = "AltMaster_column_" .. key, default = default ~= false,
		dependsOn = "general", label = label,
		tooltip = "Shows " .. what .. " in the " .. (tab or "Characters") .. " tab.",
		onChange = function() AM:RefreshUI(panel or "characters") end }
end

-- Column a table is sorted by until the player clicks a title. id: the table's (UI/Widgets.lua), also
-- its tab's key; columns: { { value = column key, label= }, ... }
local function DefaultSorts() return AltMasterDB.settings.defaultSort end
local function SortOption(id, dependsOn, tab, default, columns)
	for _, column in ipairs(columns) do
		if column.value == default then column.label = column.label .. " (default)" end
	end
	return { kind = "dropdown", tbl = DefaultSorts, key = id, variable = "AltMaster_defaultSort_" .. id, default = default,
		dependsOn = dependsOn, label = "Default sort",
		choices = function() return columns end,
		tooltip = "Order of the characters in the " .. tab .. " tab. Clicking a column title there changes the order until you right-click the titles, which brings this one back. Choosing another order here also replaces the one you clicked.",
		onChange = function()
			AM.ResetTableSort(id)
			AM:RefreshUI(id)
		end }
end

-- Icons of the Rest & Buffs and Professions tabs
local function IconLabel(icon, text) return string.format("|T%s:16:16:0:0:64:64:5:59:5:59|t %s", tostring(icon), text) end

local function BuffIconChoices()
	local list = {}
	for _, group in ipairs(AM.CLASS_BUFF_ICONS) do -- Core/BuffData.lua
		local color = RAID_CLASS_COLORS[group.class]
		for _, id in ipairs(group.ids) do
			local info = C_Spell.GetSpellInfo(id)
			if info then
				local name = color and color:WrapTextInColorCode(info.name) or info.name
				table.insert(list, { value = id, label = IconLabel(info.iconID, name) .. (id == 1243 and " (default)" or "") })
			end
		end
	end
	return list
end

local function ProfessionIconChoices()
	local list = { { value = 0, label = IconLabel(AM.PROFESSIONS_ICON, "All professions (default)") } }
	for _, def in ipairs(AM.ProfessionIcons()) do -- UI/Professions.lua
		table.insert(list, { value = def.id, label = IconLabel(def.icon, def.label) })
	end
	return list
end

local function GuildIconChoices()
	local list = { { value = "", label = IconLabel("Interface\\Icons\\INV_Shirt_GuildTabard_01", "White tabard (default)") } }
	local chosen, found = AltMasterDB.settings.guildIcon, false
	for _, guild in ipairs(AM.CharacterGuilds()) do -- UI/Guild.lua
		found = found or guild.key == chosen
		local recorded = guild.bank and guild.bank.tabard
		table.insert(list, { value = guild.key, label = string.format("%s |cff808080%s|r%s", guild.name, guild.realm or "",
			recorded and "" or " |cff808080(tabard not recorded)|r") })
	end
	-- No character is in the chosen guild any more: the tab shows the white tabard
	if chosen ~= "" and not found then
		table.insert(list, { value = chosen, label = "White tabard |cff808080(left the chosen guild)|r" })
	end
	return list
end

-- Size of one kind of window, picked from a list: a slider resized the window under the mouse
-- while it was being dragged
local SCALE_CHOICES = {}
for n = 14, 30 do -- 70% to 150%, in steps of 5%
	table.insert(SCALE_CHOICES, { value = n / 20, label = string.format("%d%%", n * 5) .. (n == 20 and " (default)" or "") })
end
local function ScaleOption(key, label, what)
	return { kind = "dropdown", tbl = Scales, key = key, variable = "AltMaster_scale_" .. key, default = 1, label = label,
		choices = function() return SCALE_CHOICES end,
		tooltip = "Size of " .. what .. ".",
		onChange = function() AM:ApplyScale() end }
end

-- Smallest coin shown in one place of the window
local function GoldPrecision() return AltMasterDB.settings.goldPrecision end
local function PrecisionOption(key, dependsOn, label, what)
	return { kind = "dropdown", tbl = GoldPrecision, key = key, variable = "AltMaster_goldPrecision_" .. key, default = "copper",
		dependsOn = dependsOn, label = label,
		choices = function()
			return {
				{ value = "copper", label = "0g 0s 0c (default)" },
				{ value = "silver", label = "0g 0s" },
				{ value = "gold", label = "0g" },
			}
		end,
		tooltip = "Coins shown in " .. what .. ". Smaller coins are left out, not rounded; an amount too small for the choice shows its highest coin instead (62c, not 0g). Tooltips always show every coin.",
		onChange = function() AM:RefreshUI() end }
end

-- Periods in the chart of the Gold tab
local function GoldBars() return AltMasterDB.settings.goldBars end
local function BarsOption(key, label, default, min, max)
	return { kind = "slider", tbl = GoldBars, key = key, variable = "AltMaster_goldBars_" .. key, default = default,
		min = min, max = max, step = 1, dependsOn = "gold", label = label,
		format = function(value) return tostring(math.floor(value + 0.5)) end,
		tooltip = string.format("How many %ss the chart of the Gold tab shows when %s is selected (%d to %d).",
			key, key:gsub("^%l", string.upper), min, max),
		onChange = function() AM:RefreshUI("gold") end }
end

local OFF_NOTE = "\n\nTurning it off only hides this information. AltMaster keeps recording it, so nothing is missing when you turn it on again."

local function ModuleChanged() AM:OnModuleChanged() end

-- Saved in the character, not in the settings: each one has its own (Windows/PointsNotice.lua)
AM.POINTS_NOTICE_OPTION = { kind = "checkbox", tbl = function() return AM:GetChar() end, key = "pointsNotice", default = true,
	dependsOn = "general", label = "Points to spend notice (this character)",
	tooltip = "Shows a notice when the character you are playing has talent or Legacy points to spend, after you log in and whenever it gets more, with buttons that open the game's windows. Each character has its own choice." }

AM.OPTION_PAGES = {
	{ key = "main", title = "AltMaster", items = {
		{ kind = "dropdown", tbl = Settings_, key = "startTab", default = "characters", label = "Opening tab",
			choices = function()
				local list = {}
				for _, t in ipairs(AM.START_TABS or {}) do table.insert(list, { value = t.key, label = t.label }) end
				return list
			end,
			tooltip = "The tab shown every time AltMaster is opened: with the AltMaster button, the minimap button, /am, the key binding or the action bar. \"Last tab used\" opens on the tab you left it on. A tab whose module is off opens the first tab that is on." },
		{ kind = "checkbox", tbl = Settings_, key = "lockWindow", default = false, label = "Lock AltMaster window",
			tooltip = "Keeps the AltMaster window where it is: it cannot be moved or resized. Turn it off to move the window (drag its title) or resize it (drag its bottom right corner).",
			onChange = function() if AM.ApplyWindowLock then AM:ApplyWindowLock() end end },
		{ kind = "checkbox", tbl = Settings_, key = "escClosesKind", default = true, label = "ESC closes all windows of the same kind",
			tooltip = "ESC closes the window in front. Turned on, it also closes the other AltMaster windows of the same kind: with several Character Info windows open, one ESC closes them all. Turned off, each ESC closes one window." },
		{ kind = "button", text = "Open AltMaster", inWindow = false, func = function() AM:Open() end,
			tooltip = "Opens the AltMaster window." },
		{ kind = "button", text = "Reset window size and position", func = function() AM:ResetWindowSize() end,
			tooltip = "Puts every AltMaster window back at its default scale (100%). The AltMaster window also gets back its default size (wide enough for every text of the Characters tab, up to 90% of the screen) and position (top left, where the game opens its own windows, like the Character window); the other windows go back to the center of the screen." },
		{ kind = "header", label = "Modules" },
		{ kind = "checkbox", tbl = Modules, key = "general", module = "general", default = true, label = "General (Characters, Rest & Buffs tabs)",
			tooltip = "Characters tab: gold, location, mail, talents, Legacy and transmog. Rest & Buffs tab: XP, rested XP and active buffs. Also the characters' faces on the world map." .. OFF_NOTE,
			onChange = ModuleChanged },
		{ kind = "checkbox", tbl = Modules, key = "professions", module = "professions", default = true, label = "Professions",
			tooltip = "Professions tab: profession levels and recipes, AltMaster's profession window for offline characters and recipe tooltips." .. OFF_NOTE,
			onChange = ModuleChanged },
		{ kind = "checkbox", tbl = Modules, key = "inventory", module = "inventory", default = true, label = "Inventory",
			tooltip = "Inventory tab: bags, bank, equipment, mail and auctions of every character, the Character Info window and item counts in tooltips." .. OFF_NOTE,
			onChange = ModuleChanged },
		{ kind = "checkbox", tbl = Modules, key = "guild", module = "guild", default = true, label = "Guild Bank",
			tooltip = "Guild Bank tab: every tab of your guild banks, as last seen by any of your characters, and guild bank counts in item tooltips." .. OFF_NOTE,
			onChange = ModuleChanged },
		{ kind = "checkbox", tbl = Modules, key = "gold", module = "gold", default = true, label = "Gold",
			tooltip = "Gold tab: gold earned and spent by each character per day, week or month, and where it came from." .. OFF_NOTE,
			onChange = ModuleChanged },
		{ kind = "checkbox", tbl = Modules, key = "quests", module = "quests", default = true, label = "Quests",
			tooltip = "Quests tab: class and dungeon quests done by each character, and their sequences. Needs the Questie addon: turn this off to hide the tab if you do not use it." .. OFF_NOTE,
			onChange = ModuleChanged },
	} },

	{ key = "appearance", title = "Appearance", items = {
		{ kind = "dropdown", tbl = Settings_, key = "tabPosition", default = "right", label = "Tab position",
			choices = function()
				return {
					{ value = "right", label = "Right (default)" },
					{ value = "left", label = "Left" },
					{ value = "bottom", label = "Bottom" },
				}
			end,
			tooltip = "Where the tabs of the AltMaster window are. Right and Left: one icon per tab, hover it to see its name. Bottom: the names only, without icons.",
			onChange = function() AM:ApplyTabPosition() end },
		{ kind = "dropdown", tbl = Settings_, key = "charIcon", default = "class", label = "Character icon",
			choices = function()
				return {
					{ value = "class", label = "Class (default)" },
					{ value = "race", label = "Race" },
					{ value = "spec", label = "Spec" },
				}
			end,
			tooltip = "Icon next to each character in the Characters, Rest & Buffs, Professions, Inventory and Gold tabs. Race: the face of the character's race and gender. Spec: the talent tree with the most points. The class icon is used when there is no race icon, no talent points spent or the talents are not recorded yet.",
			onChange = function() AM:RefreshUI() end },
		{ kind = "checkbox", tbl = Settings_, key = "genericModels", default = false, label = "3D model of other characters",
			tooltip = "Character Info window: shows a 3D model of the characters that are not logged in, with their race and gear. It is a generic one, without their real face, hair and skin: Blizzard has no addon API to draw those for a character that is not logged in. Turned off, only the logged-in character has a 3D model.",
			onChange = function() AM:CharacterWindowRefresh() end },
		{ kind = "header", label = "Gold precision" },
		PrecisionOption("total", nil, "Total at the top", "the total at the top of the AltMaster window"),
		PrecisionOption("characters", "general", "Characters tab", "the Gold column of the Characters tab"),
		PrecisionOption("inventory", "inventory", "Inventory tab", "the Inventory tab (character, mail and COD)"),
		PrecisionOption("guild", "guild", "Guild Bank tab", "the Guild Bank tab"),
		PrecisionOption("gold", "gold", "Gold tab", "the Gold tab. Large amounts always leave out the small coins, so they fit"),
		{ kind = "header", label = "Window scale" },
		ScaleOption("main", "AltMaster window", "the AltMaster window"),
		ScaleOption("profession", "Profession window", "the profession window of your characters"),
		ScaleOption("character", "Character Info window", "the Character Info windows"),
		ScaleOption("talents", "Talents window", "the Talents window"),
		ScaleOption("legacy", "Legacy window", "the Legacy window"),
		ScaleOption("guildInfo", "Guild window", "the guild window (More Info, in the Guild Bank tab)"),
		ScaleOption("quests", "Quests window", "the window with the sequence of the quests (Quests tab)"),
	} },

	{ key = "characters", title = "Characters", module = "general", items = {
		SortOption("characters", "general", "Characters", "level", {
			{ value = "name", label = "Name" },
			{ value = "level", label = "Level" },
			{ value = "zone", label = "Location" },
			{ value = "home", label = "Hearthstone" },
			{ value = "gold", label = "Gold" },
			{ value = "lastSeen", label = "Last login" },
		}),
		-- One menu in the AltMaster window; a header and a check box each in the game's Options window
		{ kind = "multi", label = "Columns shown", dependsOn = "general", items = {
			ColumnOption("xp", "Experience", "the Experience column (XP bar). Hidden by default: it is also in the Rest & Buffs tab", nil, nil, false),
			ColumnOption("rested", "Rested", "the Rested column (rested XP, as a part of a level). Hidden by default: it is also in the Rest & Buffs tab", nil, nil, false),
			ColumnOption("fullIn", "Full in", "the Full in column (time until fully rested). Hidden by default: it is also in the Rest & Buffs tab", nil, nil, false),
			ColumnOption("location", "Location", "the Location column (click it to see the character on the world map)"),
			ColumnOption("home", "Hearthstone", "the Hearthstone column (where the character's Hearthstone takes it)"),
			ColumnOption("gold", "Gold", "the Gold column"),
			ColumnOption("mail", "Mail", "the Mail column (letters waiting and when the first one expires)"),
			ColumnOption("talents", "Talents", "the Talents column (points per talent tree)"),
			ColumnOption("legacy", "Legacy points", "the Legacy column (Legacy points per tree, and points waiting to be spent)"),
			ColumnOption("respec", "Respec cost", "the Respec columns next to Talents and Legacy (gold the next respec will cost)"),
			ColumnOption("transmog", "Transmog", "the Transmog column"),
			ColumnOption("lastSeen", "Last login", "the Last login column"),
		}, tooltip = "Columns of the Characters tab. The Character and Lvl columns are always shown." },
		{ kind = "header", label = "Icons in the columns" },
		{ kind = "checkbox", tbl = Settings_, key = "talentIcon", default = true, dependsOn = "general", label = "Icon in the Talents column",
			tooltip = "Shows the icon of the talent tree with the most points next to the points. Turned off, only the points are shown.",
			onChange = function() AM:RefreshUI("characters") end },
		{ kind = "checkbox", tbl = Settings_, key = "legacyIcon", default = true, dependsOn = "general", label = "Icon in the Legacy column",
			tooltip = "Shows the Legacy shield next to the points. Turned off, only the points are shown.",
			onChange = function() AM:RefreshUI("characters") end },
		{ kind = "header", label = "Notices" },
		AM.POINTS_NOTICE_OPTION,
	} },

	{ key = "rest", title = "Rest & Buffs", module = "general", items = {
		{ kind = "dropdown", tbl = Settings_, key = "restIcon", default = 1243, label = "Tab icon", dependsOn = "general",
			choices = BuffIconChoices,
			tooltip = "Icon of the Rest & Buffs tab of the AltMaster window: any of the buffs the classes can cast, in the color of the class. Tabs at the bottom have no icon.",
			onChange = function() AM:UpdateTabIcons() end },
		SortOption("rest", "general", "Rest & Buffs", "fullIn", {
			{ value = "name", label = "Name" },
			{ value = "level", label = "Level" },
			{ value = "rested", label = "Rested" },
			{ value = "fullIn", label = "Full in" },
		}),
		{ kind = "multi", label = "Columns shown", dependsOn = "general", items = {
			ColumnOption("experience", "Experience", "the Experience, Rested and Full in columns (XP bar, rested XP and the time until fully rested). They are hidden when every character is at the maximum level", "rest", "Rest & Buffs"),
			ColumnOption("worldBuffs", "World buffs", "one column per world buff that some character has, with its time left", "rest", "Rest & Buffs"),
			ColumnOption("otherBuffs", "Other buffs", "the icons of the other buffs (class buffs, elixirs, food...)", "rest", "Rest & Buffs"),
		}, tooltip = "Columns of the Rest & Buffs tab. The Character and Lvl columns are always shown." },
	} },

	{ key = "professions", title = "Professions", module = "professions", items = {
		{ kind = "dropdown", tbl = Settings_, key = "professionsIcon", default = 0, label = "Tab icon", dependsOn = "professions",
			choices = ProfessionIconChoices,
			tooltip = "Icon of the Professions tab of the AltMaster window: the one of the Overview tab in the game's profession window, or the one of a profession. Tabs at the bottom have no icon.",
			onChange = function() AM:UpdateTabIcons() end },
		SortOption("professions", "professions", "Professions", "level", {
			{ value = "name", label = "Name" },
			{ value = "level", label = "Level" },
		}),
		{ kind = "checkbox", tbl = Settings_, key = "professionNames", default = false, dependsOn = "professions",
			label = "Show profession names in the columns",
			tooltip = "Professions tab: writes the name of each profession under its icon in the column titles. Turned off, hover an icon to see the name.",
			onChange = function() AM:RefreshUI("professions") end },
		{ kind = "header", label = "Profession window" },
		{ kind = "checkbox", tbl = Settings_, key = "professionSounds", default = true, dependsOn = "professions",
			label = "Profession window sounds",
			tooltip = "Plays the sounds of the game's profession window when the one of your other characters opens and closes. The game's own window is not changed." },
		{ kind = "checkbox", tbl = Settings_, key = "nativeOtherReagents", default = true, dependsOn = "professions",
			label = "Reagents from All Characters in the game's window",
			tooltip = "Adds the \"Reagents from All Characters\" list to the game's own profession window. Also needs the Inventory module, which records the items.",
			onChange = function() AM:RefreshReagentSections() end },
		{ kind = "checkbox", tbl = Settings_, key = "nativeTwoColumns", default = true, dependsOn = "professions",
			label = "Two reagents per row in the game's window",
			tooltip = "Arranges the reagents of the game's own profession window two per row, like Reagents from All Characters. Turned off, the game's layout is used: a column of up to 4 reagents, then a second one.",
			onChange = function() AM:RefreshReagentSections() end },
		{ kind = "checkbox", tbl = Settings_, key = "reagentsIncludeMail", default = true, dependsOn = "professions",
			label = "Count mail in Reagents from All Characters",
			tooltip = "Includes items waiting in each character's mailbox in the totals.",
			onChange = function() AM:RefreshReagentSections() end },
	} },

	{ key = "inventory", title = "Inventory", module = "inventory", items = {
		{ kind = "dropdown", tbl = Settings_, key = "inventoryCharSort", default = "name", label = "Default sort", dependsOn = "inventory",
			choices = function()
				return {
					{ value = "name", label = "Name (default)" },
					{ value = "level", label = "Level" },
					{ value = "free", label = "Free bag space" },
				}
			end,
			tooltip = "Order of the character list in the Inventory tab. Same as the menu above that list.",
			onChange = function() AM:RefreshUI("inventory") end },
		{ kind = "dropdown", tbl = Settings_, key = "inventoryGroup", default = "location", label = "Group items by", dependsOn = "inventory",
			choices = function()
				return {
					{ value = "location", label = "Location (default)" },
					{ value = "type", label = "Type" },
					{ value = "none", label = "None" },
				}
			end,
			tooltip = "Sections of the Inventory tab, also with All Alts. Location: Bags, Bank, Mail, Auctions and Equipped. Type: equipment, consumables, materials, recipes... None: every item together. Same as the Group by menu in the Inventory tab.",
			onChange = function() AM:RefreshUI("inventory") end },
		ViewOption("inventory", "inventoryView", "icons", "Item view: one character", "Inventory tab, with one character selected"),
		ViewOption("inventory", "inventoryViewAll", "list", "Item view: All Alts", "Inventory tab, with All Alts checked"),
		{ kind = "slider", tbl = Settings_, key = "itemColumns", default = 0, min = 0, max = 30, step = 1, dependsOn = "inventory",
			label = "Item columns",
			format = function(value)
				value = math.floor(value + 0.5)
				return value == 0 and "No limit" or tostring(value)
			end,
			tooltip = "Most items shown per row in the Inventory tab. A wider window shows more items per row, up to this number; a narrower one shows fewer. No limit: as many as fit.",
			onChange = function() AM:RefreshUI("inventory") end },
		{ kind = "header", label = "Mailbox" },
		{ kind = "checkbox", tbl = Settings_, key = "mailAltList", default = true, dependsOn = "inventory",
			label = "Character list in the mailbox",
			tooltip = "Adds an arrow to the \"To:\" box of the mailbox's Send Mail tab. It lists your other characters of the same realm and faction, the last one you mailed first.",
			onChange = function() AM:UpdateMailArrow() end },
	} },

	{ key = "guild", title = "Guild Bank", module = "guild", items = {
		{ kind = "dropdown", tbl = Settings_, key = "guildIcon", default = "", label = "Tab icon", dependsOn = "guild",
			choices = GuildIconChoices,
			tooltip = "Icon of the Guild Bank tab of the AltMaster window: a white tabard, or the tabard of one of your characters' guilds, which is then the one selected when the tab is opened (with the white tabard, the first of the list). It goes back to the white one when none of your characters is in that guild any more. A tabard is recorded when you log in with a character of the guild. Tabs at the bottom have no icon.",
			onChange = function() AM:UpdateTabIcons() end },
		{ kind = "dropdown", tbl = Settings_, key = "guildGroup", default = "tab", label = "Group items by", dependsOn = "guild",
			choices = function()
				return {
					{ value = "tab", label = "Bank tab (default)" },
					{ value = "type", label = "Type" },
					{ value = "none", label = "None" },
				}
			end,
			tooltip = "Sections of the Guild Bank tab. Bank tab: one per guild bank tab (one per guild with All Guilds). Type: equipment, consumables, materials, recipes... None: every item together. Same as the Group by menu in the Guild Bank tab.",
			onChange = function() AM:RefreshUI("guild") end },
		ViewOption("guild", "guildView", "icons", "Item view: one guild", "Guild Bank tab, with one guild selected"),
		ViewOption("guild", "guildViewAll", "list", "Item view: All Guilds", "Guild Bank tab, with All Guilds checked"),
		{ kind = "slider", tbl = Settings_, key = "guildItemColumns", default = 0, min = 0, max = 30, step = 1, dependsOn = "guild",
			label = "Item columns",
			format = function(value)
				value = math.floor(value + 0.5)
				return value == 0 and "No limit" or tostring(value)
			end,
			tooltip = "Most items shown per row in the Guild Bank tab. A wider window shows more items per row, up to this number; a narrower one shows fewer. No limit: as many as fit.",
			onChange = function() AM:RefreshUI("guild") end },
	} },

	{ key = "gold", title = "Gold", module = "gold", items = {
		SortOption("gold", "gold", "Gold", "net", {
			{ value = "name", label = "Name" },
			{ value = "level", label = "Level" },
			{ value = "earned", label = "Earned" },
			{ value = "spent", label = "Spent" },
			{ value = "net", label = "Result" },
			{ value = "transfers", label = "Transfers" },
			{ value = "balance", label = "Balance" },
		}),
		{ kind = "checkbox", tbl = Settings_, key = "goldTransfers", default = true, dependsOn = "gold",
			label = "Count transfers between your characters",
			tooltip = "Gold moved between your characters counts as spent by the one that sends it and as earned by the one that gets it. Turned off, it is only shown apart (Transfers column) and is not part of Earned, Spent and Result.",
			onChange = function() AM:RefreshUI("gold") end },
		{ kind = "header", label = "Chart" },
		BarsOption("day", "Days shown", 30, 7, 90),
		BarsOption("week", "Weeks shown", 12, 4, 52),
		BarsOption("month", "Months shown", 12, 3, 60),
	} },

	{ key = "quests", title = "Quests", module = "quests", items = {
		{ kind = "checkbox", tbl = Settings_, key = "questStartable", default = false, dependsOn = "quests",
			label = "Only dungeons with quests to do now",
			tooltip = "Quests tab: hides the dungeons where no character has a quest in progress or one it can start now. Same as the checkbox in that tab.",
			onChange = function() AM:RefreshUI("quests") end },
		{ kind = "checkbox", tbl = Settings_, key = "questRaids", default = false, dependsOn = "quests",
			label = "Show raids",
			tooltip = "Quests tab: adds a row for each raid (Onyxia's Lair, Hyjal Summit and The Barrow Deeps).",
			onChange = function() AM:RefreshUI("quests") end },
		{ kind = "checkbox", tbl = Settings_, key = "questSet2", default = false, dependsOn = "quests",
			label = "Show Dungeon Set 2 (Tier 0.5)",
			tooltip = "Quests tab: adds a row for the sequence that upgrades the level 60 dungeon armor sets. It goes through several dungeons, so it is not counted in any of them.",
			onChange = function() AM:RefreshUI("quests") end },
	} },

	{ key = "tooltips", title = "Tooltips", items = {
		{ kind = "checkbox", tbl = Settings_, key = "tooltipOwners", default = true, dependsOn = "inventory",
			label = "Items: counts on alts",
			tooltip = "Item tooltips list each character that owns the item, with the count in bags, bank and mail." },
		{ kind = "checkbox", tbl = Settings_, key = "tooltipGuild", default = true, dependsOn = "guild",
			label = "Items: guild bank counts",
			tooltip = "Item tooltips show how many of the item each of your guild banks holds." },
		{ kind = "checkbox", tbl = Settings_, key = "tooltipRecipes", default = true, dependsOn = "professions",
			label = "Recipes: status on alts",
			tooltip = "Recipe tooltips list each character with the matching profession and whether it knows the recipe or can learn it. Class books and the Mages' untranslated scrolls list the characters of that class." },
	} },

	{ key = "shortcuts", title = "Shortcuts", items = {
		{ kind = "checkbox", tbl = Minimap_, key = "hide", default = false, label = "Hide minimap button",
			tooltip = "Hides AltMaster's minimap button. You can still open AltMaster with /am.",
			onChange = function() if AM.UpdateMinimapButton then AM:UpdateMinimapButton() end end },
		{ kind = "keybind", label = "Key to open AltMaster",
			tooltip = "A key (or key combination, like Ctrl+A) that opens or closes AltMaster. It is also in Options > Keybindings > AddOns > AltMaster." },
		{ kind = "button", text = "Put AltMaster on an action bar", label = "Action bar",
			func = function() AM:PickupMacro() end,
			tooltip = "Puts an AltMaster icon on your cursor: click an action bar slot to place it there. Pressing it opens or closes AltMaster, like a skill.\n\nIt is a macro called \"AltMaster\" (addons cannot add spells), so it uses one of your macro slots (Esc > Macros)." },
		{ kind = "header", label = "AltMaster button" },
		{ kind = "checkbox", id = "floatShow", tbl = Float, key = "show", variable = "AltMaster_floatShow", default = false,
			label = "Show AltMaster button",
			tooltip = "A round AltMaster button you can place anywhere on the screen: drag it to move it. Click it to open or close AltMaster, right-click it for the settings.",
			onChange = UpdateFloat },
		{ kind = "slider", tbl = Float, key = "size", variable = "AltMaster_floatSize", default = 40, min = 24, max = 80, step = 2,
			parent = "floatShow", label = "Button size",
			format = function(value) return string.format("%d px", math.floor(value + 0.5)) end,
			tooltip = "Size of the AltMaster button on the screen.",
			onChange = UpdateFloat },
		{ kind = "checkbox", tbl = Float, key = "locked", variable = "AltMaster_floatLocked", default = false,
			parent = "floatShow", label = "Lock button position",
			tooltip = "Keeps the AltMaster button where it is, so it cannot be dragged by accident." },
		{ kind = "button", text = "Reset button position", parent = "floatShow", label = "Button position",
			func = function() AM:ResetFloatingButton() end,
			tooltip = "Puts the AltMaster button back at its default place, near the middle of the screen." },
	} },
}

-- Links each item with parent= to the checkbox it depends on
for _, page in ipairs(AM.OPTION_PAGES) do
	local byId = {}
	for _, item in ipairs(page.items) do
		if item.id then byId[item.id] = item end
		if item.parent then item.parentItem = byId[item.parent] end
	end
end

-- Shown on the page of a module that is off
AM.MODULE_OFF_NOTE = "This module is turned off. Turn it on in the first page (Modules)."

-- Whether an item can be changed now (its module and its parent checkbox are on)
function AM.OptionEnabled(item)
	if item.dependsOn and not AM:ModuleEnabled(item.dependsOn) then return false end
	if item.parentItem and not AM.GetOption(item.parentItem) then return false end
	return true
end

-- Value of an option (through the game's setting object when it is registered)
function AM.GetOption(item)
	if item.setting then return item.setting:GetValue() end
	local value = item.tbl()[item.key]
	if value == nil then return item.default end
	return value
end

-- Changes an option. The game's setting object calls onChange (its value-changed callback);
-- without it the value is written directly.
function AM.SetOption(item, value)
	if item.setting then
		item.setting:SetValue(value)
	else
		item.tbl()[item.key] = value
		if item.onChange then item.onChange(value) end
	end
	if AM.RefreshSettingsPage then AM:RefreshSettingsPage() end
end

---------------------------------------------------------------------------
-- The game's Options window
---------------------------------------------------------------------------
local function Register()
	if category then return end
	local layout
	category, layout = Settings.RegisterVerticalLayoutCategory("AltMaster")

	local function Setting(item)
		local setting = Settings.RegisterAddOnSetting(category, item.variable or ("AltMaster_" .. item.key), item.key, item.tbl(), type(item.default), item.label, item.default)
		setting:SetValueChangedCallback(function(_, value)
			if item.onChange then item.onChange(value) end
			if AM.RefreshSettingsPage then AM:RefreshSettingsPage() end
		end)
		item.setting = setting
		return setting
	end

	local moduleItems, byId = {}, {}
	local function AddHeader(layout, text)
		local init = CreateSettingsListSectionHeaderInitializer(text)
		layout:AddInitializer(init)
		return init
	end

	local AddItem
	function AddItem(category, layout, item)
		if item.kind == "header" then
			AddHeader(layout, item.label)
			return
		elseif item.kind == "multi" then
			AddHeader(layout, item.label)
			for _, child in ipairs(item.items) do AddItem(category, layout, child) end
			return
		end
		local init
		if item.kind == "checkbox" then
			init = Settings.CreateCheckbox(category, Setting(item), item.tooltip)
		elseif item.kind == "slider" then
			local options = Settings.CreateSliderOptions(item.min, item.max, item.step)
			if item.format then options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, item.format) end
			init = Settings.CreateSlider(category, Setting(item), options, item.tooltip)
		elseif item.kind == "button" then
			init = CreateSettingsButtonInitializer(item.label or "", item.text, item.func, item.tooltip, false)
			layout:AddInitializer(init)
		elseif item.kind == "dropdown" then
			local function Options()
				local container = Settings.CreateControlTextContainer()
				for _, choice in ipairs(item.choices()) do container:Add(choice.value, choice.label) end
				return container:GetData()
			end
			init = Settings.CreateDropdown(category, Setting(item), Options, item.tooltip)
		elseif item.kind == "keybind" then
			-- The game's own key binding row; a button to AltMaster's Settings tab if it is not available
			local index = AM.BindingIndex()
			local ok, keyInit = false, nil
			if index and CreateKeybindingEntryInitializer then
				ok, keyInit = pcall(CreateKeybindingEntryInitializer, index, true)
			end
			if ok and keyInit then
				init = keyInit
			else
				init = CreateSettingsButtonInitializer(item.label, "Set key", function() AM:ShowSidePage("settings") end, item.tooltip, false)
			end
			layout:AddInitializer(init)
		end
		if item.module then moduleItems[item.module] = { init = init, item = item } end
		if item.id then byId[item.id] = { init = init, item = item } end
		-- Greyed out while its module (or its parent checkbox) is off
		local parent = (item.dependsOn and moduleItems[item.dependsOn]) or (item.parent and byId[item.parent])
		if parent and parent.init then
			init:SetParentInitializer(parent.init, function() return AM.GetOption(parent.item) end)
		end
	end

	for index, page in ipairs(AM.OPTION_PAGES) do
		local pageCategory, pageLayout = category, layout
		if index > 1 then pageCategory, pageLayout = Settings.RegisterVerticalLayoutSubcategory(category, page.title) end
		if page.module then
			local note = AddHeader(pageLayout, "|cffff8040" .. AM.MODULE_OFF_NOTE .. "|r")
			if note.AddShownPredicate then note:AddShownPredicate(function() return not AM:ModuleEnabled(page.module) end) end
		end
		for _, item in ipairs(page.items) do AddItem(pageCategory, pageLayout, item) end
	end

	Settings.RegisterAddOnCategory(category)
end

AM:On("PLAYER_LOGIN", function()
	local ok, err = pcall(Register)
	if not ok then geterrorhandler()(err) end
end)
