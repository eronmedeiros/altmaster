-- AltMaster: core (saved variables, events, utilities)
local ADDON, AM = ...
_G.AltMaster = AM

AM.version = C_AddOns.GetAddOnMetadata(ADDON, "Version") -- single source: the .toc file
AM.ICON = "Interface\\AddOns\\AltMaster\\Media\\Icon" -- addon logo (Media\Icon.tga)

-- Rested XP rules (Classic):
-- 8 hours in a rested area = 5% of a level; outside a rested area, 1/4 of that.
-- The cap is 1.5 levels (150% of the current level's XP bar).
AM.REST_BUBBLE_SECONDS = 8 * 3600
AM.REST_CAP_LEVELS = 1.5
AM.REST_OUTSIDE_FACTOR = 0.25

-- Profession skill line IDs
AM.SKILL = {
	ALCHEMY = 171, BLACKSMITHING = 164, ENCHANTING = 333, ENGINEERING = 202,
	LEATHERWORKING = 165, TAILORING = 197, JEWELCRAFTING = 755, INSCRIPTION = 773,
	COOKING = 185, FIRST_AID = 129, FISHING = 356,
	HERBALISM = 182, MINING = 186, SKINNING = 393,
}
local S = AM.SKILL

-- Fallback when the client gives no skill line ID: match localized names (enUS / ptBR)
AM.PROFESSION_NAMES = {
	["Herbalism"] = S.HERBALISM, ["Herborismo"] = S.HERBALISM,
	["Mining"] = S.MINING, ["Mineração"] = S.MINING,
	["Skinning"] = S.SKINNING, ["Esfolamento"] = S.SKINNING,
	["Fishing"] = S.FISHING, ["Pesca"] = S.FISHING,
	["Cooking"] = S.COOKING, ["Culinária"] = S.COOKING,
	["First Aid"] = S.FIRST_AID, ["Primeiros Socorros"] = S.FIRST_AID,
}

-- Recipe item subclass (Enum.ItemRecipeSubclass) -> profession skill line
AM.RECIPE_SUBCLASS_SKILL = {
	[1] = S.LEATHERWORKING, [2] = S.TAILORING, [3] = S.ENGINEERING, [4] = S.BLACKSMITHING,
	[5] = S.COOKING, [6] = S.ALCHEMY, [7] = S.FIRST_AID, [8] = S.ENCHANTING,
	[9] = S.FISHING, [10] = S.JEWELCRAFTING, [11] = S.INSCRIPTION,
}

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}

function AM:On(event, fn)
	-- Events that do not exist in this client version are silently ignored
	if not handlers[event] then
		if not pcall(eventFrame.RegisterEvent, eventFrame, event) then return end
		handlers[event] = {}
	end
	table.insert(handlers[event], fn)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if not list then return end
	for _, fn in ipairs(list) do
		local ok, err = pcall(fn, event, ...)
		if not ok then
			geterrorhandler()(err)
		end
	end
end)

-- Runs fn once after "delay" seconds, collapsing repeated calls with the same key.
local pending = {}
function AM:Debounce(key, delay, fn)
	if pending[key] then return end
	pending[key] = true
	C_Timer.After(delay, function()
		pending[key] = nil
		local ok, err = pcall(fn)
		if not ok then geterrorhandler()(err) end
	end)
end

---------------------------------------------------------------------------
-- Saved variables
---------------------------------------------------------------------------
local DEFAULTS = {
	chars = {},
	guilds = {}, -- guild banks (Core/Scanner.lua)
	talentTrees = {}, -- talent tree layouts per class (Core/Scanner.lua)
	settings = {
		minimap = { angle = 215, hide = false },
		-- Options page (Core/Options.lua)
		-- Characters tab: information shown (General module options)
		characterColumns = { experience = true, location = true, home = true, gold = true, lastSeen = true,
			mail = true, talents = true, legacy = true, respec = true, transmog = true,
			xp = false, rested = false, fullIn = false,
			worldBuffs = true, otherBuffs = true }, -- Rest & Buffs tab, like experience (its XP, Rested and Full in)
		-- Scale of each kind of window (UI/Widgets.lua, AM.WindowScale)
		scales = { main = 1, profession = 1, character = 1, talents = 1, legacy = 1, guildInfo = 1, quests = 1 },
		floatButton = { show = false, size = 40, locked = false }, -- floating button to open AltMaster (Integrations/Shortcuts.lua)
		startTab = "characters",    -- tab shown when AltMaster is opened ("last": the last one used)
		tabPosition = "right",       -- main window: tabs on the "right", "left" (icons) or "bottom" (text)
		talentIcon = true,           -- Characters tab: tree icon in the Talents column
		legacyIcon = true,           -- Characters tab: shield icon in the Legacy column
		genericModels = false,       -- Character Info window: generic 3D model of the characters not logged in
		charIcon = "class",          -- icon of the characters in the tabs: "class", "race" or "spec"
		escClosesKind = true,        -- ESC closes every AltMaster window of the same kind as the one in front
		mainMaximized = false,       -- main window: fills the screen (button next to the close one)
		lockWindow = false,          -- main window: locked where the player left it (no moving, no resizing)
		tooltipOwners = true,        -- item tooltips: count on each alt
		restIcon = 1243,             -- Rest & Buffs tab: its icon is this spell's (Power Word: Fortitude)
		professionsIcon = 0,         -- Professions tab: skill line of the profession whose icon it has (0 = the game's Overview icon)
		professionSounds = true,     -- profession window of the other characters: sounds when it opens and closes
		professionNames = false,     -- Professions tab: names under the icons of the columns
		tooltipRecipes = true,       -- recipe tooltips: status on each alt
		inventoryGroup = "location", -- Inventory tab: sections by "location", by "type", or "none"
		inventoryView = "icons",     -- Inventory tab, one character: "icons" or "list"
		inventoryViewAll = "list",   -- the same, with All Alts
		itemColumns = 0,             -- Inventory tab: most items per row (0 = as many as fit)
		guildItemColumns = 0,        -- Guild Bank tab: most items per row (0 = as many as fit)
		tooltipGuild = true,         -- item tooltips: count in each guild bank
		mailAltList = true,          -- mailbox: arrow in the "To:" box that lists your characters
		-- Column each table is sorted by until a title is clicked: [table id] = column key (UI/Widgets.lua)
		defaultSort = { characters = "level", rest = "fullIn", professions = "level", gold = "net" },
		inventoryCharSort = "name",  -- Inventory tab: character list order (name, level, free)
		goldPeriod = "day",          -- Gold tab: day, week or month
		goldBars = { day = 30, week = 12, month = 12 }, -- Gold tab: periods in the chart
		-- Smallest coin shown in each place: "copper", "silver" or "gold" (AM.FormatGoldAt)
		goldPrecision = { characters = "copper", inventory = "copper", guild = "copper", gold = "copper", total = "copper" },
		goldTransfers = true,        -- Gold tab: gold moved between the player's characters counts as earned and spent
		inventorySplit = { bags = false, bank = false, mail = false }, -- sections split per bag/letter
		collapsedAll = { inventory = false, guild = false }, -- the last "Collapse all" (true) or "Expand all" of each tab
		guildCharsOpen = {},         -- Guild tab: [guild key] = true while its characters are shown in the list
		collapsedSections = {},      -- [section key] = closed (true) or open (false) by itself since then
		guildView = "icons",         -- Guild tab: "icons" or "list"
		guildViewAll = "list",       -- the same, with All Guilds
		guildIcon = "",              -- Guild Bank tab: key of the guild whose tabard is its icon ("" = white tabard)
		guildGroup = "tab",          -- Guild tab: sections by bank "tab", by "type", or "none"
		nativeOtherReagents = true,  -- "Reagents from All Characters" in the game's profession window
		nativeTwoColumns = true,     -- the game's own reagents two per row, like that list
		reagentsIncludeMail = true,  -- count mail in that list
		mapShowPins = true,          -- world map: faces shown (left-click on the map button)
		mapHidden = {},              -- world map: [guid] = true for characters whose icon is hidden (Integrations/WorldMap.lua)
		questRaids = false,          -- Quests tab: a row for each raid
		questSet2 = false,           -- Quests tab: a row for Dungeon Set 2 (Tier 0.5)
		questStartable = false,      -- Quests tab: only the dungeons with quests some character can do now
		-- Modules the player can turn off (Options page). A module that is off only hides its tabs,
		-- tooltip lines and windows' information; its data is still recorded.
		modules = {
			general = true,      -- XP, rested XP, gold, location, talents, Legacy, transmog, world map
			professions = true,  -- profession levels, recipes, profession windows, recipe tooltips
			inventory = true,    -- bags, bank, equipment, mail, auctions, item count tooltips
			guild = true,        -- guild banks, guild bank counts in item tooltips
			gold = true,         -- gold history (Gold tab)
			quests = true,       -- class and dungeon quests (Quests tab)
		},
	},
}

local function ApplyDefaults(dst, src)
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then dst[k] = {} end
			ApplyDefaults(dst[k], v)
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
end

---------------------------------------------------------------------------
-- Modules
---------------------------------------------------------------------------
-- A module that is off only hides its information: everything is recorded all the time, so
-- nothing is missing when the module is turned on again. Ask this before showing, never
-- before recording.
function AM:ModuleEnabled(key)
	local modules = AltMasterDB and AltMasterDB.settings and AltMasterDB.settings.modules
	return not modules or modules[key] ~= false
end

-- Called by the Options page after a module is turned on or off
function AM:OnModuleChanged()
	if self.InvalidateItemIndex then self:InvalidateItemIndex() end
	if self.UpdateTabs then self:UpdateTabs() end
	if self.RefreshReagentSections then self:RefreshReagentSections() end
	if self.UpdateWorldMap then self:UpdateWorldMap() end
	if self.CharacterWindowRefresh then self:CharacterWindowRefresh() end
	if self.GuildWindowRefresh then self:GuildWindowRefresh() end
	if self.QuestWindowRefresh then self:QuestWindowRefresh() end
	self:RefreshUI()
end

function AM:GetChar(guid)
	return AltMasterDB.chars[guid or self.playerGUID]
end

function AM:IsCurrent(char)
	return char and char.guid == self.playerGUID
end

function AM:IterateChars()
	local list = {}
	for _, c in pairs(AltMasterDB.chars) do
		table.insert(list, c)
	end
	return list
end

-- The saved character with this name, "Name" or "Name-Realm" (no realm: the logged-in one's)
function AM:FindChar(fullName)
	local name, realm = (fullName or ""):match("^([^%-]+)%-?(.*)$")
	if not name then return nil end
	local me = self:GetChar()
	realm = (realm ~= "" and realm) or (me and me.realm)
	name = name:lower()
	for _, c in pairs(AltMasterDB.chars) do
		if c.name and c.name:lower() == name and (c.realm or ""):gsub("%s", "") == (realm or ""):gsub("%s", "") then
			return c
		end
	end
end

function AM:DeleteChar(guid)
	if guid == self.playerGUID then return end
	AltMasterDB.chars[guid] = nil
	self:InvalidateItemIndex()
	self:RefreshUI()
end

AM:On("ADDON_LOADED", function(_, name)
	if name ~= ADDON then return end
	AltMasterDB = AltMasterDB or {}
	local settings = AltMasterDB.settings
	-- One scale for every window (before 1.0.0): becomes the scale of each window
	if settings and settings.scale and not settings.scales then
		settings.scales = {}
		for key in pairs(DEFAULTS.settings.scales) do settings.scales[key] = settings.scale end
	end
	if settings then settings.scale = nil end
	-- Guild Bank was part of the Inventory module (before 1.0.0): starts with the same state
	if settings and settings.modules and settings.modules.guild == nil and settings.modules.inventory == false then
		settings.modules.guild = false
	end
	if settings and settings.itemColumns and not settings.guildItemColumns then
		settings.guildItemColumns = settings.itemColumns
	end
	-- "Sections" check boxes (before 2.0.0): unchecked becomes "Group by: None"
	if settings then
		if settings.inventorySections == false then settings.inventoryGroup = "none" end
		if settings.guildSections == false then settings.guildGroup = "none" end
		settings.inventorySections, settings.guildSections = nil, nil
	end
	-- Experience, Rested and Full in were columns of the Characters tab (before 2.2.0): a sort order
	-- chosen by one of them goes with them to the Rest & Buffs tab. Not once the Characters tab has them
	-- again (characterColumns.xp, since 2.5.0): then the order belongs there.
	local columns = settings and settings.columns
	local old = columns and columns.characters
	if old and not (settings.characterColumns and settings.characterColumns.xp ~= nil)
		and (old.sort == "xp" or old.sort == "rested" or old.sort == "fullIn") then
		columns.rest = columns.rest or { widths = {}, sort = old.sort, desc = old.desc }
		old.sort, old.desc = nil, nil
	end
	ApplyDefaults(AltMasterDB, DEFAULTS)
	-- Scales are chosen from a list in steps of 5% (70% to 150%): round anything else
	local scales = AltMasterDB.settings.scales
	for key, value in pairs(scales) do
		scales[key] = math.min(1.5, math.max(0.7, math.floor((tonumber(value) or 1) * 20 + 0.5) / 20))
	end
end)

AM:On("PLAYER_LOGIN", function()
	AM.playerGUID = UnitGUID("player")
	if AM.OnLogin then AM:OnLogin() end
	if AM.CreateMinimapButton then AM:CreateMinimapButton() end
end)

---------------------------------------------------------------------------
-- Utilities
---------------------------------------------------------------------------
function AM.FormatDuration(seconds)
	seconds = math.max(0, math.floor(seconds or 0))
	local d = math.floor(seconds / 86400)
	local h = math.floor((seconds % 86400) / 3600)
	local m = math.floor((seconds % 3600) / 60)
	if d > 0 then
		return string.format("%dd %dh", d, h)
	elseif h > 0 then
		return string.format("%dh %02dm", h, m)
	else
		return string.format("%dm", m)
	end
end

function AM.FormatAgo(timestamp)
	if not timestamp then return "?" end
	local diff = time() - timestamp
	if diff < 60 then return "just now" end
	return AM.FormatDuration(diff) .. " ago"
end

-- Coin icons
local GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t"
local SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:2:0|t"
local COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:2:0|t"
-- Starts at the highest coin that is not zero: "2g 0s 11c", "3s 0c", "11c".
-- precision (optional): the smallest coin shown, "gold", "silver" or "copper". The other coins are
-- left out, not rounded; an amount with nothing left shows its highest coin ("62c", never "0g").
function AM.FormatGoldCompact(copper, precision)
	copper = math.floor(copper or 0)
	local parts = {}
	local g, s, c = math.floor(copper / 10000), math.floor((copper % 10000) / 100), copper % 100
	if precision == "gold" and (g > 0 or copper == 0) then return AM.FormatNumber(g) .. GOLD end
	if (precision == "gold" or precision == "silver") and (g > 0 or s > 0 or copper == 0) then
		return (g > 0 and (AM.FormatNumber(g) .. GOLD .. " ") or "") .. s .. SILVER
	end
	if g > 0 then table.insert(parts, AM.FormatNumber(g) .. GOLD) end
	if g > 0 or s > 0 then table.insert(parts, s .. SILVER) end
	table.insert(parts, c .. COPPER)
	return table.concat(parts, " ")
end

-- With the "Gold precision" option of a place: "characters", "inventory", "guild", "gold" or "total"
function AM.FormatGoldAt(place, copper)
	return AM.FormatGoldCompact(copper, AltMasterDB.settings.goldPrecision[place])
end

-- Only the coins that are not zero: "5g", "1g 50s" (with coin icons)
function AM.FormatGoldShort(copper)
	copper = math.floor(copper or 0)
	local parts = {}
	local g, s, c = math.floor(copper / 10000), math.floor((copper % 10000) / 100), copper % 100
	if g > 0 or copper == 0 then table.insert(parts, AM.FormatNumber(g) .. GOLD) end
	if s > 0 then table.insert(parts, s .. SILVER) end
	if c > 0 then table.insert(parts, c .. COPPER) end
	return table.concat(parts, " ")
end

-- Time since last login: months, days, hours and minutes ("2mo 3d 4h 15m").
-- Leading zero units are omitted; a month is counted as 30 days.
function AM.FormatLastSeen(seconds)
	seconds = math.max(0, math.floor(seconds or 0))
	local mo = math.floor(seconds / (30 * 86400))
	local d = math.floor((seconds % (30 * 86400)) / 86400)
	local h = math.floor((seconds % 86400) / 3600)
	local m = math.floor((seconds % 3600) / 60)
	if mo > 0 then
		return string.format("%dmo %dd %dh %dm", mo, d, h, m)
	elseif d > 0 then
		return string.format("%dd %dh %dm", d, h, m)
	elseif h > 0 then
		return string.format("%dh %dm", h, m)
	end
	return string.format("%dm", m)
end

function AM.FormatNumber(n)
	return BreakUpLargeNumbers(math.floor(n or 0))
end

function AM.ClassColor(classFile)
	local c = classFile and C_ClassColor.GetClassColor(classFile)
	if c then return c.r, c.g, c.b end
	return 1, 1, 1
end

function AM.ColoredName(char)
	local r, g, b = AM.ClassColor(char.class)
	return string.format("|cff%02x%02x%02x%s|r", r * 255, g * 255, b * 255, char.name or "?")
end

function AM.SetClassIcon(texture, classFile)
	local coords = CLASS_ICON_TCOORDS[classFile or ""]
	if coords then
		texture:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
		texture:SetTexCoord(unpack(coords))
	else
		texture:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
		texture:SetTexCoord(0, 1, 0, 1)
	end
end

-- Icon of a character in the lists of the main window: its class, race or spec (option)
AM.CHAR_ICON_SIZE = 22
function AM.SetCharIcon(texture, c)
	local kind = AltMasterDB.settings.charIcon
	if kind == "race" then
		AM.SetCharacterFace(texture, c) -- Integrations/WorldMap.lua; the class when there is no race icon
		return
	end
	if kind == "spec" then
		local _, tree = AM.TalentSummary(c) -- the talent tree with the most points (Windows/TalentWindow.lua)
		if tree and tree.icon then
			texture:SetTexture(tree.icon)
			texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			return
		end
	end
	AM.SetClassIcon(texture, c.class)
end

-- Mail expiration warning: red under 3 days, yellow up to 14 days, green after that
local MAIL_RED, MAIL_YELLOW = 3 * 86400, 14 * 86400
local MAIL_DOTS = {
	red = "Interface\\COMMON\\Indicator-Red",
	yellow = "Interface\\COMMON\\Indicator-Yellow",
	green = "Interface\\COMMON\\Indicator-Green",
}
local MAIL_COLORS = { red = "|cffff3030", yellow = "|cffffd100", green = "|cff20ff20" }

function AM.MailExpiryLevel(secondsLeft)
	if not secondsLeft then return nil end
	if secondsLeft < MAIL_RED then return "red" end
	if secondsLeft <= MAIL_YELLOW then return "yellow" end
	return "green"
end

function AM.MailExpiryColor(secondsLeft)
	return MAIL_COLORS[AM.MailExpiryLevel(secondsLeft) or "green"]
end

-- Colored dot for the character's mail that expires first (nil when there is no mail)
function AM.MailExpiryDot(c, size)
	if (c.mailLetters or 0) == 0 or not c.mailExpires then return nil end
	local level = AM.MailExpiryLevel(c.mailExpires - time())
	return string.format("|T%s:%d:%d|t", MAIL_DOTS[level], size or 14, size or 14), level
end

-- nil for a link without a name ("[]"), which the game gives while the item is not loaded
function AM.ItemNameFromLink(link)
	return link and link:match("%[(.+)%]")
end

-- Item name/link/quality/icon by ID. Items not in the client cache yet are requested,
-- and AM:OnItemInfoReceived() is called when they arrive.
function AM.ItemInfo(itemID)
	if not itemID or itemID <= 0 then return nil end
	local name, link, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(itemID)
	if not icon then icon = C_Item.GetItemIconByID(itemID) end
	if not name then C_Item.RequestLoadItemDataByID(itemID) end
	return name, link, quality, icon
end

AM:On("GET_ITEM_INFO_RECEIVED", function()
	if AM.OnItemInfoReceived then
		AM:Debounce("iteminfo", 0.3, function() AM:OnItemInfoReceived() end)
	end
end)

function AM.Print(msg)
	print("|cff33ff99AltMaster|r: " .. tostring(msg))
end

---------------------------------------------------------------------------
-- Rested XP
---------------------------------------------------------------------------
-- Returns the rested state of a character, projected to "now".
function AM:GetRestInfo(char)
	local info = {}
	local maxLevel = AltMasterDB.maxLevel or 60
	if (char.level or 0) >= maxLevel then
		info.maxLevel = true
		return info
	end
	if not char.xpMax or char.xpMax <= 0 then
		info.noData = true   -- not scanned yet (or corrupted by an older version)
		return info
	end

	local cap = char.xpMax * AM.REST_CAP_LEVELS
	local bubble = char.xpMax * 0.05
	local fullRate = bubble / AM.REST_BUBBLE_SECONDS -- XP per second while in a rested area

	local rested, resting
	if self:IsCurrent(char) then
		rested = GetXPExhaustion() or 0
		resting = IsResting() and true or false
	else
		rested = char.restXP or 0
		resting = char.isResting and true or false
		local elapsed = math.max(0, time() - (char.xpScanned or char.lastSeen or time()))
		rested = rested + elapsed * fullRate * (resting and 1 or AM.REST_OUTSIDE_FACTOR)
	end
	if rested > cap then rested = cap end

	local rate = fullRate * (resting and 1 or AM.REST_OUTSIDE_FACTOR)
	local remaining = cap - rested

	info.rested = rested
	info.cap = cap
	info.pct = rested / cap                -- 0..1 of the rested cap
	info.levelPct = rested / char.xpMax    -- in "levels" (0..1.5)
	info.resting = resting
	info.full = remaining <= 0.5
	info.timeToFull = info.full and 0 or (remaining / rate)
	return info
end
