-- AltMaster: what the Character Info window's side tabs show for any character, recorded
-- while the character is played (the game only gives this data for the logged-in one):
--   c.reputation = { scanned=, rows = { { name=, header=, child=, reaction=, min=, max=, value=, atWar=, hasRep= } } }
--   c.skills     = { scanned=, rows = { { name=, header=, rank=, max=, modifier= } } }
--   c.currency   = { scanned=, rows = { { name=, header=, depth=, quantity=, max=, icon=, id= } } }
--   c.pvp        = { scanned=, rank=, title=, earned=, threshold=, maxRank=, season=, kills=, dishonorable= }
--   c.statistics = { scanned=, cats = { { name=, child=, rows = { { name, value } } } } }
--   c.stats      = { scanned=, cats = { { name=, lines = { { label=, value=, tooltip=, tooltip2= } } } } }
--   c.equipSets  = { scanned=, sets = { { name=, icon=, equipped=, numItems=, numLost=, items = { [slot] = itemID },
--                   ignored = { [slot] = true } } } } -- ignored: slots the set leaves as they are
-- Part of the General module. The lists follow the game's own windows (Forever "Camelot"
-- ReputationFrame, SkillsFrame, TokenFrame, PVPRankFrame and StatisticsFrame).
local _, AM = ...

local function Ready()
	return AM.playerGUID and AM:GetChar()
end

-- The game's Character window shows these lists too: while it is open, wait
local function GameWindowOpen()
	return CharacterFrame and CharacterFrame:IsShown()
end

---------------------------------------------------------------------------
-- Collapsed headers hide their entries from the game's list functions. To read every
-- entry, the collapsed headers are opened, the list is read, and they are closed again.
-- This changes the list, so the game sends its "changed" event: those are ignored for a
-- moment (quiet[kind]).
---------------------------------------------------------------------------
local quiet = {}

local function ReadWholeList(kind, api)
	quiet[kind] = GetTime() + 2
	local opened = {}
	local i = 1
	while i <= api.count() do
		local info = api.get(i)
		if info and api.isHeader(info) and api.isCollapsed(info) then
			api.expand(i)
			opened[api.key(info)] = true
		end
		i = i + 1
	end

	local rows = {}
	for index = 1, api.count() do
		local info = api.get(index)
		if info then
			local row = api.read(info)
			if row then table.insert(rows, row) end
		end
	end

	-- Close them again from the bottom (closing one only moves the entries after it)
	for index = api.count(), 1, -1 do
		local info = api.get(index)
		if info and api.isHeader(info) and opened[api.key(info)] then api.collapse(index) end
	end
	quiet[kind] = GetTime() + 2
	return rows
end

local function IsQuiet(kind)
	return quiet[kind] and GetTime() < quiet[kind]
end

---------------------------------------------------------------------------
-- Reputation
---------------------------------------------------------------------------
function AM:ScanReputation()
	if not Ready() or not (C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex) then return end
	local rows = ReadWholeList("reputation", {
		count = C_Reputation.GetNumFactions,
		get = C_Reputation.GetFactionDataByIndex,
		isHeader = function(f) return f.isHeader end,
		isCollapsed = function(f) return f.isCollapsed end,
		key = function(f) return f.factionID or f.name end,
		expand = C_Reputation.ExpandFactionHeader,
		collapse = C_Reputation.CollapseFactionHeader,
		read = function(f)
			if not f.name or f.name == "" then return nil end
			return {
				name = f.name, header = f.isHeader or nil, child = f.isChild or nil, hasRep = f.isHeaderWithRep or nil,
				reaction = f.reaction, min = f.currentReactionThreshold, max = f.nextReactionThreshold,
				value = f.currentStanding, atWar = f.atWarWith or nil, id = f.factionID,
			}
		end,
	})
	self:GetChar().reputation = { scanned = time(), rows = rows }
end

---------------------------------------------------------------------------
-- Skills (weapon skills, languages, armor...; class skills are hidden like the game)
---------------------------------------------------------------------------
local HIDDEN_SKILL_CATEGORY = { [7] = true } -- Class Skills

function AM:ScanSkills()
	if not Ready() or not (C_SkillInfo and C_SkillInfo.GetNumSkillLines and C_SkillInfo.GetSkillLineInfo) then return end
	local rows = ReadWholeList("skills", {
		count = C_SkillInfo.GetNumSkillLines,
		get = C_SkillInfo.GetSkillLineInfo,
		isHeader = function(s) return s.isHeader end,
		isCollapsed = function(s) return s.isCollapsed end,
		key = function(s) return s.skillID or s.name end,
		expand = C_SkillInfo.ExpandSkillHeader,
		collapse = C_SkillInfo.CollapseSkillHeader,
		read = function(s)
			if (s.parentSkillLineID or 0) ~= 0 then return nil end
			if s.isHeader then
				if HIDDEN_SKILL_CATEGORY[s.skillID] then return nil end
				return { name = s.name, header = true, id = s.skillID }
			end
			if HIDDEN_SKILL_CATEGORY[s.skillLineCategoryID] then return nil end
			return { name = s.name, rank = s.rank, max = s.maxRank, modifier = (s.modifier ~= 0) and s.modifier or nil, id = s.skillID }
		end,
	})
	-- A header whose skills are all hidden is left out
	local kept = {}
	for i, row in ipairs(rows) do
		local nextRow = rows[i + 1]
		if not row.header or (nextRow and not nextRow.header) then table.insert(kept, row) end
	end
	self:GetChar().skills = { scanned = time(), rows = kept }
end

---------------------------------------------------------------------------
-- Currency
---------------------------------------------------------------------------
function AM:ScanCurrency()
	if not Ready() or not (C_CurrencyInfo and C_CurrencyInfo.GetCurrencyListSize and C_CurrencyInfo.GetCurrencyListInfo) then return end
	local rows = ReadWholeList("currency", {
		count = C_CurrencyInfo.GetCurrencyListSize,
		get = C_CurrencyInfo.GetCurrencyListInfo,
		isHeader = function(c) return c.isHeader end,
		isCollapsed = function(c) return not c.isHeaderExpanded end,
		key = function(c) return c.name end,
		expand = function(index) C_CurrencyInfo.ExpandCurrencyList(index, true) end,
		collapse = function(index) C_CurrencyInfo.ExpandCurrencyList(index, false) end,
		read = function(c)
			if not c.name or c.name == "" then return nil end
			if c.isHeader then return { name = c.name, header = true, depth = c.currencyListDepth } end
			return { name = c.name, depth = c.currencyListDepth, quantity = c.quantity,
				max = (c.maxQuantity or 0) > 0 and c.maxQuantity or nil, icon = c.iconFileID, id = c.currencyID }
		end,
	})
	self:GetChar().currency = { scanned = time(), rows = rows }
end

---------------------------------------------------------------------------
-- PvP rank (Forever: a renown track, faction 2800, like the game's PVPRankFrame)
---------------------------------------------------------------------------
local PVP_RANK_FACTION = 2800

-- "Private", "Knight"... in the character's faction and sex (the game's GetPVPRankText)
function AM.PvPRankTitle(rank, faction, sex)
	if not rank or rank <= 0 then return PVP_RANK_0_NAME or "Unranked" end
	local first = (Enum and Enum.PvPRanks and Enum.PvPRanks.Rank_1) or 5
	local key = "PVP_RANK_" .. (first + rank - 1) .. "_" .. ((faction == "Alliance") and 1 or 0)
	local ok, text = pcall(GetText, key, sex)
	return (ok and text) or _G[key] or ("Rank " .. rank)
end

function AM:ScanPvP()
	if not Ready() then return end
	local c = self:GetChar()
	local p = { scanned = time() }
	if C_MajorFactions and C_MajorFactions.GetMajorFactionProgressionInfo then
		local ok, info = pcall(C_MajorFactions.GetMajorFactionProgressionInfo, PVP_RANK_FACTION)
		if ok and info then
			p.rank = info.renownLevel or 0
			p.earned = info.renownReputationEarned
			p.threshold = info.renownLevelThreshold
			p.maxRank = info.maxLevel
		end
	end
	if GetCurrentArenaSeason then
		local ok, season = pcall(GetCurrentArenaSeason)
		if ok then p.season = season end
	end
	if GetPVPLifetimeStats then
		local ok, kills, dishonorable = pcall(GetPVPLifetimeStats)
		if ok then p.kills, p.dishonorable = kills, dishonorable end
	end
	p.title = AM.PvPRankTitle(p.rank, c.faction, c.sex)
	c.pvp = p
end

---------------------------------------------------------------------------
-- Statistics (the achievement statistics, by category)
---------------------------------------------------------------------------
function AM:ScanStatistics()
	if not Ready() or not (GetStatisticsCategoryList and GetCategoryNumAchievements and GetStatistic) then return end
	local list = GetStatisticsCategoryList() or {}
	-- Parents first, each followed by its sub-categories (like the game)
	local roots, children, known = {}, {}, {}
	for _, id in ipairs(list) do known[id] = true end
	for _, id in ipairs(list) do
		local _, parent = GetCategoryInfo(id)
		if parent and known[parent] then
			children[parent] = children[parent] or {}
			table.insert(children[parent], id)
		else
			table.insert(roots, id)
		end
	end

	local cats = {}
	local function Add(id, child)
		local name = GetCategoryInfo(id)
		local rows = {}
		for i = 1, GetCategoryNumAchievements(id) or 0 do
			local quantity, skip, statID = GetStatistic(id, i)
			if not skip and statID then
				local statName = select(2, GetAchievementInfo(statID))
				-- Numbers (0 is shown as "--", like the game); some statistics are text (money, "x / y")
				local number = tonumber(quantity)
				local value
				if number then value = number > 0 and number or nil else value = quantity end
				table.insert(rows, { statName or "?", value })
			end
		end
		table.insert(cats, { name = name or "?", child = child or nil, rows = rows })
		for _, sub in ipairs(children[id] or {}) do Add(sub, true) end
	end
	for _, id in ipairs(roots) do Add(id, false) end
	self:GetChar().statistics = { scanned = time(), cats = cats }
end

---------------------------------------------------------------------------
-- Character stats (the right pane of the game's Character window)
---------------------------------------------------------------------------
-- Every line is computed by the game's own functions (PAPERDOLL_STATINFO), the way its
-- Character window does, on a hidden stat line: the text and tooltips are exactly the
-- game's. Values include the buffs active when they are recorded.
local statLine

local function IsSecret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- In some situations (e.g. in a dungeon while the group fights, even when the player is not
-- in combat) the game hides the stats from addons: they come as secret values, which raise
-- an error when compared and must not be saved.
local function StatsAreSecret()
	local secrets = C_Secrets
	if not secrets then return false end
	return (secrets.ShouldUnitStatsBeSecret and secrets.ShouldUnitStatsBeSecret())
		or (secrets.ShouldUnitHealthMaxBeSecret and secrets.ShouldUnitHealthMaxBeSecret("player"))
		or (secrets.ShouldUnitPowerMaxBeSecret and secrets.ShouldUnitPowerMaxBeSecret("player"))
		or false
end

-- Returns the number and the line; the third value is true when the game hid any of it
local function ReadStatLine(info, unit, id)
	local f = statLine
	f.tooltip, f.tooltip2, f.tooltip3, f.onEnterFunc, f.numericValue = nil, nil, nil, nil, nil
	if f.Label then f.Label:SetText("") end
	if f.Value then f.Value:SetText("") end
	local ok, numeric = pcall(info.updateFunc, f, unit, id)
	if not ok then return nil end
	local label = f.Label and f.Label:GetText()
	local value = f.Value and f.Value:GetText()
	if IsSecret(numeric) or IsSecret(label) or IsSecret(value)
		or IsSecret(f.tooltip) or IsSecret(f.tooltip2) or IsSecret(f.tooltip3) then
		return nil, nil, true
	end
	if label then label = label:gsub(":%s*$", "") end
	return numeric, {
		label = label, value = value,
		tooltip = f.tooltip, tooltip2 = f.tooltip2, tooltip3 = f.tooltip3,
	}
end

local RESISTANCES = {
	{ "DAMAGE_SCHOOL7", 6, "UI-Character-Info-Resistance-Arcane" },
	{ "DAMAGE_SCHOOL3", 2, "UI-Character-Info-Resistance-Fire" },
	{ "DAMAGE_SCHOOL5", 4, "UI-Character-Info-Resistance-Frost" },
	{ "DAMAGE_SCHOOL4", 3, "UI-Character-Info-Resistance-Nature" },
	{ "DAMAGE_SCHOOL6", 5, "UI-Character-Info-Resistance-Shadow" },
}

-- Returns true when the game hides the stats at the moment: the last recorded ones are kept
function AM:ScanStats()
	if not Ready() or not (PAPERDOLL_STATCATEGORIES and PAPERDOLL_STATINFO) then return end
	if StatsAreSecret() then return true end
	if not statLine then
		local ok, f = pcall(CreateFrame, "Frame", nil, UIParent, "CharacterStatFrameTemplate")
		if not ok or not f or not f.Label then return end
		f:Hide()
		statLine = f
	end
	local cats = {}
	for _, category in ipairs(PAPERDOLL_STATCATEGORIES) do
		if (category.unit or "player") == "player" then
			local lines = {}
			for _, stat in ipairs(category.stats or {}) do
				local info = PAPERDOLL_STATINFO[stat.stat]
				local show = info ~= nil
				if show and stat.showFunc then
					local ok, result = pcall(stat.showFunc)
					show = ok and result
				end
				if show then
					local numeric, line, secret = ReadStatLine(info, "player", stat.id)
					if secret then
						-- A text that held a secret value may stay secret: use a new line next time
						statLine = nil
						return true
					end
					if line and line.label and line.label ~= "" and not (stat.hideAt ~= nil and numeric == stat.hideAt) then
						table.insert(lines, line)
					end
				end
			end
			if #lines > 0 then table.insert(cats, { name = category.categoryName, lines = lines }) end
		end
	end

	-- Resistances, like the game (UnitResistance and its tooltips)
	if UnitResistance then
		local lines = {}
		for _, r in ipairs(RESISTANCES) do
			local name = _G[r[1]] or r[1]
			local school = r[2] -- Enum.Damageclass: Fire 2, Nature 3, Frost 4, Shadow 5, Arcane 6
			local ok, _, _, effective, bonus = pcall(UnitResistance, "player", school)
			if ok and (IsSecret(effective) or IsSecret(bonus)) then return true end
			if ok and effective then
				local tips = {}
				if PaperDollFrame_SetResistanceTooltips then
					pcall(PaperDollFrame_SetResistanceTooltips, tips, name, effective, "player", school)
				end
				local value = AM.FormatNumber(effective)
				if PaperDollFrame_FormatBonusValue then
					local okFormat, formatted = pcall(PaperDollFrame_FormatBonusValue, value, bonus)
					if okFormat and formatted then value = formatted end
				end
				table.insert(lines, { label = name, value = value, atlas = r[3], tooltip = tips.tooltip, tooltip2 = tips.tooltip2, tooltip3 = tips.tooltip3 })
			end
		end
		if #lines > 0 then table.insert(cats, { name = STAT_CATEGORY_RESISTANCE or "Resistance", lines = lines }) end
	end
	self:GetChar().stats = { scanned = time(), cats = cats }
end

---------------------------------------------------------------------------
-- Equipment Manager sets (Inventory module, with the equipment)
---------------------------------------------------------------------------
function AM:ScanEquipmentSets()
	if not Ready() then return end
	if not (C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs) then return end
	local sets = {}
	for _, id in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
		local name, icon, setID, equipped, numItems, _, _, numLost = C_EquipmentSet.GetEquipmentSetInfo(id)
		if name then
			local items = {}
			local okItems, ids = pcall(C_EquipmentSet.GetItemIDs, setID or id)
			if okItems and type(ids) == "table" then
				for slot, itemID in pairs(ids) do
					-- 0: empty slot, 1: ignored slot
					if type(itemID) == "number" and itemID > 1 then items[slot] = itemID end
				end
			end
			local ignored
			local okIgnored, slots = pcall(C_EquipmentSet.GetIgnoredSlots, setID or id)
			if okIgnored and type(slots) == "table" then
				ignored = {}
				for slot, isIgnored in pairs(slots) do ignored[slot] = isIgnored or nil end
			end
			table.insert(sets, { name = name, icon = icon, equipped = equipped or nil, numItems = numItems,
				numLost = (numLost or 0) > 0 and numLost or nil, items = items, ignored = ignored })
		end
	end
	self:GetChar().equipSets = { scanned = time(), sets = sets }
end

---------------------------------------------------------------------------
-- When to record
---------------------------------------------------------------------------
local SCANS = {
	reputation = function() AM:ScanReputation(); AM:ScanPvP() end,
	skills = function() AM:ScanSkills() end,
	currency = function() AM:ScanCurrency() end,
	pvp = function() AM:ScanPvP() end,
	statistics = function() AM:ScanStatistics() end,
	stats = function() return AM:ScanStats() end,
	sets = function() AM:ScanEquipmentSets() end,
}

local function Schedule(kind, delay)
	if not AM.playerGUID or not AM:GetChar() then return end
	AM:Debounce("charData_" .. kind, delay or 2, function()
		if kind == "stats" and InCombatLockdown() then
			-- Combat changes the stats for a moment: record them afterwards
			Schedule(kind, 5)
			return
		end
		if GameWindowOpen() and (kind == "reputation" or kind == "skills" or kind == "currency") then
			-- Try again once the game's Character window is closed
			Schedule(kind, 3)
			return
		end
		if SCANS[kind]() then
			-- Hidden by the game for now: try again later
			Schedule(kind, 30)
			return
		end
		if AM.CharacterWindowRefresh then AM:CharacterWindowRefresh() end
	end)
end

function AM:ScanCharacterData()
	for kind in pairs(SCANS) do Schedule(kind, 1) end
end

AM:On("PLAYER_LOGIN", function()
	C_Timer.After(6, function() AM:ScanCharacterData() end)
end)

local function OnChange(kind, delay)
	return function()
		if IsQuiet(kind == "pvp" and "reputation" or kind) then return end
		Schedule(kind, delay)
	end
end

AM:On("UPDATE_FACTION", OnChange("reputation", 3))
AM:On("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", OnChange("pvp", 2))
AM:On("PLAYER_PVP_KILLS_CHANGED", OnChange("pvp", 5))
AM:On("SKILL_LINES_CHANGED", OnChange("skills", 3))
AM:On("CURRENCY_DISPLAY_UPDATE", OnChange("currency", 3))
AM:On("CRITERIA_UPDATE", OnChange("statistics", 20))
for _, ev in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "CHARACTER_POINTS_CHANGED", "UNIT_INVENTORY_CHANGED" }) do
	AM:On(ev, OnChange("stats", 3))
end
for _, ev in ipairs({ "UNIT_STATS", "UNIT_RESISTANCES", "UNIT_MAXHEALTH", "UNIT_MAXPOWER", "UNIT_ATTACK_POWER", "UNIT_DAMAGE" }) do
	AM:On(ev, function(_, unit) if unit == "player" then OnChange("stats", 5)() end end)
end
for _, ev in ipairs({ "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED", "PLAYER_EQUIPMENT_CHANGED" }) do
	AM:On(ev, OnChange("sets", 2))
end
