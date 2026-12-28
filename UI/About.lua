-- AltMaster: "About" side tab of the main window (presents the addon)
local _, AM = ...

local GREY = { 0.6, 0.6, 0.6 }

-- What each module does (shown with its on/off state)
local MODULES = {
	{ key = "general", title = "General", tab = "Characters and Gold tabs", lines = {
		"Level, XP bar and rested XP, with the time until each character is fully rested.",
		"Gold, location, last login, mail waiting, talents and Legacy, and transmog.",
		"Gold earned and spent by each character per day, week or month, and where it came from.",
		"Talents and Legacy windows for any character, rebuilt from the saved data.",
		"The other characters' faces on the world map, where each one was last seen.",
	} },
	{ key = "professions", title = "Professions", tab = "Professions tab", lines = {
		"Profession levels of every character, primary and secondary.",
		"The profession window of offline characters, with their recipes, filters and reagents.",
		"Reagents from All Characters: how many of each reagent all your characters own.",
		"Recipe tooltips: which characters know a recipe or can learn it.",
	} },
	{ key = "inventory", title = "Inventory", tab = "Inventory tab", lines = {
		"Bags, bank, mail, auctions and equipped items of every character, with search.",
		"Character Info window with the saved equipment and 3D model.",
		"Item tooltips: how many of the item each character owns, and where.",
	} },
	{ key = "guild", title = "Guild Bank", tab = "Guild Bank tab", lines = {
		"Guild banks, tab by tab, as last seen by any character of the guild.",
		"Item tooltips: how many of the item each guild bank holds.",
	} },
}

local COMMANDS = {
	{ "/am", "open or close this window" },
	{ "/am xp  ·  /am prof  ·  /am inv  ·  /am guild  ·  /am gold", "open a tab" },
	{ "/am minimap", "show or hide the minimap button" },
	{ "/am options", "open the options in the game's Options window" },
}


local function Header(sp, text, gap)
	local fs = AM.CreateParagraph("GameFontNormalLarge", text)
	sp:Add(fs, { gap = gap or 18, fill = true })
	local line = sp.content:CreateTexture(nil, "ARTWORK")
	line:SetHeight(1)
	line:SetColorTexture(1, 0.82, 0, 0.25)
	sp:Add(line, { gap = 4, height = 1, fill = true })
end

local function Create(page)
	local sp = AM.CreateScrollPage(page)
	page.sp = sp

	-- Title: icon, name, version and summary
	local top = CreateFrame("Frame")
	top:SetHeight(64)
	local icon = top:CreateTexture(nil, "ARTWORK")
	icon:SetSize(56, 56)
	icon:SetPoint("LEFT")
	icon:SetTexture(AM.ICON)
	local mask = top:CreateMaskTexture()
	mask:SetAllPoints(icon)
	mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	icon:AddMaskTexture(mask)
	local name = top:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
	name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 14, -6)
	name:SetText("AltMaster")
	local version = top:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	version:SetPoint("LEFT", name, "RIGHT", 10, -2)
	page.version = version
	local summary = top:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	summary:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -8)
	summary:SetPoint("RIGHT", top, "RIGHT")
	summary:SetJustifyH("LEFT")
	summary:SetText("Track all your characters in one place: levels and rested XP, professions, bags, bank, auctions and guild bank.")
	sp:Add(top, { gap = 0, height = 64, fill = true })

	-- Modules
	Header(sp, "Modules")
	sp:Add(AM.CreateParagraph("GameFontHighlightSmall",
		"Each module can be turned on or off in the Settings tab (the gear on the right). A module that is off records nothing and its tabs are hidden.",
		unpack(GREY)), { gap = 8, fill = true })

	page.moduleStates = {}
	for _, m in ipairs(MODULES) do
		local title = AM.CreateParagraph("GameFontNormal", "")
		page.moduleStates[m.key] = { fs = title, module = m }
		sp:Add(title, { gap = 14, fill = true })
		for _, line in ipairs(m.lines) do
			sp:Add(AM.CreateParagraph("GameFontHighlight", "•  " .. line), { gap = 4, indent = 12, fill = true })
		end
	end

	-- Commands
	Header(sp, "Commands")
	for _, c in ipairs(COMMANDS) do
		sp:Add(AM.CreateParagraph("GameFontHighlight", string.format("|cffffd100%s|r  -  %s", c[1], c[2])),
			{ gap = 6, indent = 12, fill = true })
	end

	-- Good to know
	Header(sp, "Good to know")
	for _, line in ipairs({
		"Log in once with each character so it appears. Bank, mail, auctions and guild bank are recorded when you visit them.",
		"Data is saved per WoW account: characters of another account on the same Battle.net login (e.g. WoW1 and WoW2) are not shared.",
		"Hover the column titles, rows and icons for details; most lists can be sorted and searched.",
	}) do
		sp:Add(AM.CreateParagraph("GameFontHighlight", "•  " .. line), { gap = 6, indent = 12, fill = true })
	end

	-- Shortcut to the Settings tab
	local settings = AM.CreateButton(sp.content, "Open Settings", 160, function() AM:ShowSidePage("settings") end)
	sp:Add(settings, { gap = 20, height = 22 })
end

local function Refresh(page)
	page.version:SetText("Version " .. (AM.version or "?"))
	for key, state in pairs(page.moduleStates) do
		local on = AM:ModuleEnabled(key)
		state.fs:SetText(string.format("%s  |cff999999(%s)|r  %s", state.module.title, state.module.tab,
			on and "|cff20ff20On|r" or "|cffff4040Off|r"))
	end
	page.sp:Layout()
end

AM:RegisterSidePage({ key = "about", label = "About AltMaster", icon = AM.ICON,
	create = Create, refresh = Refresh })
