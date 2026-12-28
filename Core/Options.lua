-- AltMaster: options. Every option is stored in AltMasterDB.settings (defaults in Core/Core.lua).
-- AM.OPTION_SECTIONS describes them once; two places show them:
--   * the game's Options window (Options > AddOns > AltMaster), built here;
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
-- Section: { title=, items = { ... } }
-- Item kinds:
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

-- Shows or hides information in the Characters tab (General module)
local function ColumnOption(key, label, what)
	return { kind = "checkbox", tbl = CharColumns, key = key, variable = "AltMaster_column_" .. key, default = true,
		dependsOn = "general", label = label,
		tooltip = "Shows " .. what .. " in the Characters tab.",
		onChange = function() AM:RefreshUI("characters") end }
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

local OFF_NOTE = "\n\nWhen it is off, nothing is recorded and its tabs are hidden. What was recorded before is kept."

local function ModuleChanged(key)
	return function() AM:OnModuleChanged(key) end
end

AM.OPTION_SECTIONS = {
	{ title = "Window", items = {
		{ kind = "checkbox", tbl = Settings_, key = "lockWindow", default = false, label = "Lock AltMaster window",
			tooltip = "Keeps the AltMaster window where it is: it cannot be moved or resized. Turn it off to move the window (drag its title) or resize it (drag its bottom right corner).",
			onChange = function() if AM.ApplyWindowLock then AM:ApplyWindowLock() end end },
		ScaleOption("main", "Main window scale", "the AltMaster window"),
		ScaleOption("profession", "Profession window scale", "the profession window of your characters"),
		ScaleOption("character", "Character Info window scale", "the Character Info windows"),
		ScaleOption("talents", "Talents window scale", "the Talents window"),
		ScaleOption("legacy", "Legacy window scale", "the Legacy window"),
		{ kind = "dropdown", tbl = Settings_, key = "startTab", default = "characters", label = "Opening tab",
			choices = function()
				local list = {}
				for _, t in ipairs(AM.START_TABS or {}) do table.insert(list, { value = t.key, label = t.label }) end
				return list
			end,
			tooltip = "The tab shown every time AltMaster is opened: with the AltMaster button, the minimap button, /am, the key binding or the action bar. \"Last tab used\" opens on the tab you left it on. A tab whose module is off opens the first tab that is on." },
		{ kind = "button", text = "Open AltMaster", inWindow = false, func = function() AM:Open() end,
			tooltip = "Opens the AltMaster window." },
		{ kind = "button", text = "Reset window size and position", func = function() AM:ResetWindowSize() end,
			tooltip = "Puts every AltMaster window back at its default scale (100%). The AltMaster window also gets back its default size (70% of the screen) and position (top left, where the game opens its own windows, like the Character window); the other windows go back to the center of the screen." },
	} },

	{ title = "Shortcuts", items = {
		{ kind = "checkbox", tbl = Minimap_, key = "hide", default = false, label = "Hide minimap button",
			tooltip = "Hides AltMaster's minimap button. You can still open AltMaster with /am.",
			onChange = function() if AM.UpdateMinimapButton then AM:UpdateMinimapButton() end end },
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
		{ kind = "keybind", label = "Key to open AltMaster",
			tooltip = "A key (or key combination, like Ctrl+A) that opens or closes AltMaster. It is also in Options > Keybindings > AddOns > AltMaster." },
		{ kind = "button", text = "Put AltMaster on an action bar", label = "Action bar",
			func = function() AM:PickupMacro() end,
			tooltip = "Puts an AltMaster icon on your cursor: click an action bar slot to place it there. Pressing it opens or closes AltMaster, like a skill.\n\nIt is a macro called \"AltMaster\" (addons cannot add spells), so it uses one of your macro slots (Esc > Macros)." },
	} },

	{ title = "General module", items = {
		{ kind = "checkbox", tbl = Modules, key = "general", module = "general", default = true, label = "Enable General module",
			tooltip = "Characters tab: XP and rested XP, gold, location, talents, Legacy and transmog, plus the characters' faces on the world map." .. OFF_NOTE,
			onChange = ModuleChanged("general") },
		ColumnOption("experience", "Show experience", "the Experience, Rested and Full in columns (XP bar, rested XP and the time until fully rested)"),
		ColumnOption("location", "Show location", "the Location column"),
		ColumnOption("gold", "Show gold", "the Gold column"),
		ColumnOption("mail", "Show mail", "the Mail column (letters waiting and when the first one expires)"),
		ColumnOption("talents", "Show talents", "the Talents column (points per talent tree)"),
		ColumnOption("legacy", "Show Legacy points", "the Legacy column (Legacy points per tree, and points waiting to be spent)"),
		ColumnOption("respec", "Show respec cost", "the Respec columns next to Talents and Legacy (gold the next respec will cost)"),
		ColumnOption("transmog", "Show transmog", "the Transmog column"),
		ColumnOption("lastSeen", "Show last login", "the Last login column"),
	} },

	{ title = "Professions module", items = {
		{ kind = "checkbox", tbl = Modules, key = "professions", module = "professions", default = true, label = "Enable Professions module",
			tooltip = "Professions tab: profession levels and recipes, AltMaster's profession window for offline characters and recipe tooltips." .. OFF_NOTE,
			onChange = ModuleChanged("professions") },
		{ kind = "checkbox", tbl = Settings_, key = "tooltipRecipes", default = true, dependsOn = "professions",
			label = "Show recipe status for alts",
			tooltip = "Recipe tooltips list each character with the matching profession and whether it knows the recipe or can learn it. Class books and the Mages' untranslated scrolls list the characters of that class." },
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

	{ title = "Inventory module", items = {
		{ kind = "checkbox", tbl = Modules, key = "inventory", module = "inventory", default = true, label = "Enable Inventory module",
			tooltip = "Inventory tab: bags, bank, equipment, mail and auctions of every character, the Character Info window and item counts in tooltips." .. OFF_NOTE,
			onChange = ModuleChanged("inventory") },
		{ kind = "checkbox", tbl = Settings_, key = "tooltipOwners", default = true, dependsOn = "inventory",
			label = "Show item counts on alts",
			tooltip = "Item tooltips list each character that owns the item, with the count in bags, bank and mail." },
		{ kind = "checkbox", tbl = Settings_, key = "mailAltList", default = true, dependsOn = "inventory",
			label = "Character list in the mailbox",
			tooltip = "Adds an arrow to the \"To:\" box of the mailbox's Send Mail tab. It lists your other characters of the same realm and faction, the last one you mailed first.",
			onChange = function() AM:UpdateMailArrow() end },
		{ kind = "checkbox", tbl = Settings_, key = "inventorySections", default = true, dependsOn = "inventory",
			label = "Show items in sections",
			tooltip = "Splits the Inventory tab into Bags, Bank, Mail and Equipped sections, also in search results. Same as the Sections checkbox in the Inventory tab.",
			onChange = function() AM:RefreshUI("inventory") end },
		{ kind = "slider", tbl = Settings_, key = "itemColumns", default = 0, min = 0, max = 30, step = 1, dependsOn = "inventory",
			label = "Item columns",
			format = function(value)
				value = math.floor(value + 0.5)
				return value == 0 and "No limit" or tostring(value)
			end,
			tooltip = "Most items shown per row in the Inventory tab. A wider window shows more items per row, up to this number; a narrower one shows fewer. No limit: as many as fit.",
			onChange = function() AM:RefreshUI("inventory") end },
	} },
	{ title = "Guild Bank module", items = {
		{ kind = "checkbox", tbl = Modules, key = "guild", module = "guild", default = true, label = "Enable Guild Bank module",
			tooltip = "Guild Bank tab: every tab of your guild banks, as last seen by any of your characters, and guild bank counts in item tooltips." .. OFF_NOTE,
			onChange = ModuleChanged("guild") },
		{ kind = "checkbox", tbl = Settings_, key = "tooltipGuild", default = true, dependsOn = "guild",
			label = "Show guild bank counts",
			tooltip = "Item tooltips show how many of the item each of your guild banks holds." },
		{ kind = "slider", tbl = Settings_, key = "guildItemColumns", default = 0, min = 0, max = 30, step = 1, dependsOn = "guild",
			label = "Item columns",
			format = function(value)
				value = math.floor(value + 0.5)
				return value == 0 and "No limit" or tostring(value)
			end,
			tooltip = "Most items shown per row in the Guild Bank tab. A wider window shows more items per row, up to this number; a narrower one shows fewer. No limit: as many as fit.",
			onChange = function() AM:RefreshUI("guild") end },
	} },
	{ title = "Gold module", items = {
		{ kind = "checkbox", tbl = Modules, key = "gold", module = "gold", default = true, label = "Enable Gold module",
			tooltip = "Gold tab: gold earned and spent by each character per day, week or month, and where it came from." .. OFF_NOTE
				.. " Gold that changes in the meantime shows as \"Not tracked\" when the module is turned on again.",
			onChange = ModuleChanged("gold") },
		{ kind = "checkbox", tbl = Settings_, key = "goldTransfers", default = true, dependsOn = "gold",
			label = "Count transfers between your characters",
			tooltip = "Gold moved between your characters counts as spent by the one that sends it and as earned by the one that gets it. Turned off, it is only shown apart (Transfers column) and is not part of Earned, Spent and Result.",
			onChange = function() AM:RefreshUI("gold") end },
	} },
}

-- Links each item with parent= to the checkbox it depends on
do
	local byId = {}
	for _, section in ipairs(AM.OPTION_SECTIONS) do
		for _, item in ipairs(section.items) do
			if item.id then byId[item.id] = item end
		end
	end
	for _, section in ipairs(AM.OPTION_SECTIONS) do
		for _, item in ipairs(section.items) do
			if item.parent then item.parentItem = byId[item.parent] end
		end
	end
end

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
	for _, section in ipairs(AM.OPTION_SECTIONS) do
		layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(section.title))
		for _, item in ipairs(section.items) do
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
	end

	Settings.RegisterAddOnCategory(category)
end

AM:On("PLAYER_LOGIN", function()
	local ok, err = pcall(Register)
	if not ok then geterrorhandler()(err) end
end)
