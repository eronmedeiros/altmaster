-- AltMaster: "Characters" tab (location, gold, mail, talents, Legacy, last login). Experience and
-- rested XP are hidden here by default: the Rest & Buffs tab (UI/Rest.lua) has them too.
local _, AM = ...

local ICON_W = 29
local ROW_H = AM.CHAR_ROW_HEIGHT -- two lines: name, then guild and rank

-- Column shown only while its General module option is on (Core/Options.lua)
local function Option(key)
	return function() return AltMasterDB.settings.characterColumns[key] ~= false end
end

-- Points spent in each Legacy tree, "12/5/0" (Professions/Adventure/Progression)
local function LegacyTreesText(legacy)
	local parts = {}
	for i = 1, 3 do
		local tree = legacy.trees and legacy.trees[i]
		parts[i] = tree and tree.total or 0
	end
	return table.concat(parts, "/")
end

-- Legacy cell: points spent per tree and the points waiting to be spent; click opens the Legacy window
local function CreateLegacyCell(row)
	local b = CreateFrame("Button", nil, row)
	b:SetHeight(22)
	b.text = AM.CreateText(b, "GameFontHighlight", "CENTER")
	b.text:SetAllPoints()
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	-- Green background when Legacy Points are waiting to be spent
	b.flag = b:CreateTexture(nil, "BACKGROUND")
	b.flag:SetAllPoints()
	b.flag:SetColorTexture(0.1, 1, 0.1, 0.12)
	b.flag:Hide()
	function b:SetChar(c)
		self.char = c
		local legacy = c.legacy
		if not legacy then self.text:SetText("|cff808080-|r"); self.flag:Hide(); return end
		local shield = CreateAtlasMarkup("UI-Legacy-Points-icon-c60", 11, 15)
		local text = LegacyTreesText(legacy)
		if AltMasterDB.settings.legacyIcon then text = shield .. " " .. text end
		local available = AM.LegacyPoints(c) or 0
		local waiting = available > 0
		if waiting then
			-- Points to spend: green "+N" and a green exclamation mark
			text = text .. " |cff20ff20+" .. available .. "|r |TInterface\\OptionsFrame\\UI-OptionsFrame-NewFeatureIcon:12:12|t"
		end
		self.text:SetText(text)
		self.flag:SetShown(waiting)
	end
	b:SetScript("OnClick", function(self) AM:OpenLegacy(self.char) end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(LEGACY_TREE_FRAME_TITLE or "Legacy")
		local legacy = self.char.legacy
		if legacy then
			local available, _, level = AM.LegacyPoints(self.char)
			if level then GameTooltip:AddDoubleLine("Legacy level", level, 1, 0.82, 0, 1, 1, 1) end
			GameTooltip:AddDoubleLine("Legacy Points spent", legacy.spent or 0, 1, 0.82, 0, 1, 1, 1)
			GameTooltip:AddDoubleLine("Legacy Points available", available or 0, 1, 0.82, 0, 0.2, 1, 0.2)
			local names = { LEGACY_TREE_PROFESSIONS or "Professions", LEGACY_TREE_ADVENTURE or "Adventure", LEGACY_TREE_PROGRESSION or "Progression" }
			for i, name in ipairs(names) do
				local tree = legacy.trees[i]
				if tree then GameTooltip:AddDoubleLine("  " .. name, tree.total or 0, 1, 1, 1, 1, 1, 1) end
			end
		else
			GameTooltip:AddLine("Not recorded yet: log in once with this character.", 0.7, 0.7, 0.7, true)
		end
		GameTooltip:AddLine("Click: open the Legacy window", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	AM.KeepRowHighlight(row, b)
	return b
end

-- Talents cell: tree icon and "31/20/0"; click opens the Talents window
local function CreateTalentCell(row)
	local b = CreateFrame("Button", nil, row)
	b:SetHeight(22)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(18, 18)
	b.icon:SetPoint("LEFT", 0, 0)
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b.text = AM.CreateText(b, "GameFontHighlight", "LEFT")
	b.text:SetPoint("RIGHT")
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints(b.icon)
	hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
	hl:SetBlendMode("ADD")
	-- Without the icon, the whole cell lights up, like the Legacy one
	local cellLight = b:CreateTexture(nil, "HIGHLIGHT")
	cellLight:SetAllPoints()
	cellLight:SetColorTexture(1, 1, 1, 0.08)
	function b:SetChar(c)
		self.char = c
		local shown = AltMasterDB.settings.talentIcon -- option
		self.icon:SetShown(shown)
		hl:SetShown(shown)
		cellLight:SetShown(not shown)
		self.text:SetPoint("LEFT", shown and 22 or 0, 0)
		self.text:SetJustifyH(shown and "LEFT" or "CENTER")
		local summary, best = AM.TalentSummary(c)
		if summary then
			self.icon:SetTexture(best and best.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			self.icon:SetDesaturated(best == nil)
			self.text:SetText(summary)
		else
			self.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
			self.icon:SetDesaturated(true)
			self.text:SetText("|cff808080?|r")
		end
	end
	b:SetScript("OnClick", function(self) AM:ShowTalentWindow(self.char) end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(TALENTS)
		local summary, _, spec, layout = AM.TalentSummary(self.char)
		if summary then
			for _, g in ipairs(layout.groups) do
				GameTooltip:AddDoubleLine("|T" .. (g.icon or "") .. ":14:14|t " .. (g.name or "?"), spec.spent[g.id] or 0, 1, 1, 1, 1, 1, 1)
			end
			if (spec.unspent or 0) > 0 then GameTooltip:AddDoubleLine(UNSPENT_POINTS, spec.unspent, 0.2, 1, 0.2, 0.2, 1, 0.2) end
		else
			GameTooltip:AddLine("Not recorded yet: log in once with this character.", 0.7, 0.7, 0.7, true)
		end
		GameTooltip:AddLine("Click: open the Talents window", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	AM.KeepRowHighlight(row, b)
	return b
end

-- Respec cell: gold the next respec costs ("~" = estimate); click opens the window it belongs to
local function RespecColumn(kind, title, open)
	return { key = kind .. "Respec", label = "Respec", title = title, width = 58, minWidth = 40, justify = "CENTER",
		shown = function() return Option(kind)() and Option("respec")() end,
		create = function(row)
			local b = CreateFrame("Button", nil, row)
			b:SetHeight(22)
			b.text = AM.CreateText(b, "GameFontHighlight", "CENTER")
			b.text:SetAllPoints()
			local hl = b:CreateTexture(nil, "HIGHLIGHT")
			hl:SetAllPoints()
			hl:SetColorTexture(1, 1, 1, 0.08)
			function b:SetChar(c)
				self.char = c
				self.text:SetText(AM.RespecText(c, kind) or "|cff808080-|r")
			end
			b:SetScript("OnClick", function(self) open(self.char) end)
			b:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddLine(title)
				AM.AddRespecTooltip(GameTooltip, self.char, kind)
				GameTooltip:Show()
			end)
			b:SetScript("OnLeave", GameTooltip_Hide)
			AM.KeepRowHighlight(row, b)
			return b
		end,
		layout = function(cell, width) cell:SetWidth(math.max(20, width - 6)) end }
end

-- A checkbox that only shows a value (cannot be clicked)
local function CreateReadOnlyCheck(row)
	local f = CreateFrame("Frame", nil, row)
	f:SetHeight(20)
	f.box = f:CreateTexture(nil, "ARTWORK")
	f.box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
	f.box:SetSize(20, 20)
	f.box:SetPoint("CENTER")
	f.check = f:CreateTexture(nil, "OVERLAY")
	f.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	f.check:SetSize(20, 20)
	f.check:SetPoint("CENTER")
	f.unknown = AM.CreateText(f, "GameFontDisable", "CENTER")
	f.unknown:SetPoint("CENTER")
	f.unknown:SetText("?")
	function f:SetValue(value)
		self.box:SetShown(value ~= nil)
		self.check:SetShown(value == true)
		self.unknown:SetShown(value == nil)
	end
	return f
end

-- Resting (inn or city)
local REST_ICON = "|TInterface\\CharacterFrame\\UI-StateIcon:16:16:0:0:64:64:0:32:0:32|t"

-- Where the character is and where its Hearthstone takes it: the place and its zone, or the city and
-- the zone around it (Core/ZoneData.lua)
local function LocationLines(c) return AM.PlaceLines(c.subZone, c.zone) end
local function HomeLines(c)
	if not c.home then return end
	return AM.PlaceLines(c.home, c.homeZone or AM.ZoneOfPlace(c.home))
end

-- Sorts by zone, then place
local function LinesValue(first, second)
	return first and (second or first) .. " " .. first
end

-- Location cell: the place and, under it, its zone; click opens the world map where the character was last seen
local function CreateLocationCell(row)
	local b = AM.CreateNameCell(row, "Button")
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	function b:SetChar(c, resting)
		self.char = c
		local place, zone = LocationLines(c)
		place = place or "?"
		AM.FillTwoLines(self, resting and (REST_ICON .. " " .. place) or ("|cffb0b0b0" .. place .. "|r"), zone)
	end
	b:SetScript("OnClick", function(self) AM:ShowOnMap(self.char) end)
	b:SetScript("OnEnter", function(self)
		local c = self.char
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(c.zone or "?")
		if c.subZone and c.subZone ~= "" and c.subZone ~= c.zone then GameTooltip:AddLine(AM.PlaceWithTown(c.subZone), 1, 1, 1) end
		if c.mapPos then
			GameTooltip:AddLine("Click: show this character on the world map", 0.7, 0.7, 0.7)
		else
			GameTooltip:AddLine("No place on the map recorded yet: log in once with this character, outside instances.", 0.7, 0.7, 0.7, true)
		end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	AM.KeepRowHighlight(row, b)
	return b
end

-- Experience, Rested and Full in: the same columns in this tab and in Rest & Buffs (UI/Rest.lua).
-- Each argument is the column's shown function.
function AM.RestTime(e)
	local r = e.rest
	if r.maxLevel or r.noData then return nil end
	return r.timeToFull
end

function AM.RestColumns(shownXP, shownRested, shownFullIn)
	return { key = "xp", label = "Experience", shown = shownXP, width = 105, minWidth = 50, descFirst = true,
			value = function(e)
				local c = e.char
				if e.rest.maxLevel then return math.huge end
				if not c.xpMax or c.xpMax <= 0 then return nil end
				return (c.level or 0) + (c.xp or 0) / c.xpMax
			end,
			create = function(row) return AM.CreateXPBar(row, 100, 16) end,
			layout = function(bar, width) bar:SetWidth(math.max(20, width - 10)) end,
			measure = function() return 95 end }, -- a bar: its text always fits
		{ key = "rested", label = "Rested", shown = shownRested, width = 90, justify = "CENTER", descFirst = true,
			value = function(e)
				if e.rest.maxLevel or e.rest.noData then return nil end
				return e.rest.levelPct
			end },
		{ key = "fullIn", label = "Full in", shown = shownFullIn, width = 85, justify = "CENTER", value = AM.RestTime }
end

function AM.FillRestCells(cells, c, r)
	if r.maxLevel or r.noData then
		cells.xp:SetXP(0, 0, 0)
		cells.xp.text:SetText(r.maxLevel and "Max level" or "No data")
		cells.rested:SetText("|cff808080-|r")
		cells.fullIn:SetText("|cff808080-|r")
	else
		cells.xp:SetXP(c.xp or 0, c.xpMax, r.rested)
		cells.xp.text:SetFormattedText("%.0f%%", 100 * (c.xp or 0) / c.xpMax)
		local pct = r.levelPct * 100
		local color = r.full and "|cff20ff20" or (pct >= 100 and "|cff66ccff" or "|cffffffff")
		cells.rested:SetText(string.format("%s%.0f%%|r |cff808080/ 150%%|r", color, pct))
		if r.full then
			cells.fullIn:SetText("|cff20ff20Fully rested|r")
		else
			cells.fullIn:SetText((r.resting and "|cffffffff" or "|cffff8040") .. AM.FormatDuration(r.timeToFull) .. "|r")
		end
	end
end

local xpCol, restedCol, fullInCol = AM.RestColumns(Option("xp"), Option("rested"), Option("fullIn"))

-- Talents, Legacy and their Respec columns have no value: clicking their titles does not sort
local COLS = {
	{ key = "name", label = "Character", width = 135, value = function(e) return e.char.name end,
		-- Name, with the guild and rank underneath (UI/Widgets.lua)
		create = AM.CreateNameCell,
		layout = AM.LayoutNameCell, measure = AM.MeasureNameCell },
	{ key = "level", label = "Lvl", width = 34, minWidth = 28, justify = "CENTER", descFirst = true,
		value = function(e) return e.char.level end },
	xpCol, restedCol, fullInCol, -- hidden by default
	{ key = "zone", label = "Location", shown = Option("location"), width = 105,
		value = function(e) return LinesValue(LocationLines(e.char)) end,
		create = CreateLocationCell,
		layout = AM.LayoutNameCell, measure = AM.MeasureNameCell },
	-- Where the Hearthstone takes the character, with the zone underneath
	{ key = "home", label = "Hearthstone", shown = Option("home"), width = 100,
		value = function(e) return LinesValue(HomeLines(e.char)) end,
		create = function(row) return AM.CreateNameCell(row) end,
		layout = AM.LayoutNameCell, measure = AM.MeasureNameCell },
	{ key = "gold", label = "Gold", shown = Option("gold"), width = 120, justify = "RIGHT", descFirst = true,
		value = function(e) return e.char.money or 0 end },
	-- Mail: dot colored by the letter that expires first, and the letter count
	{ key = "mail", label = "Mail", shown = Option("mail"), width = 62, minWidth = 40, justify = "CENTER",
		value = function(e)
			local c = e.char
			if (c.mailLetters or 0) == 0 or not c.mailExpires then return nil end
			return c.mailExpires
		end },
	-- Talents: icon of the tree with the most points, and the points per tree
	{ key = "talents", label = "Talents", shown = Option("talents"), width = 90, minWidth = 50,
		create = CreateTalentCell,
		measure = function(cell) return cell.text:GetUnboundedStringWidth() + (cell.icon:IsShown() and 22 or 0) end,
		layout = function(cell, width) cell:SetWidth(math.max(20, width - 6)) end },
	RespecColumn("talents", "Talent respec cost", function(c) AM:ShowTalentWindow(c) end),
	-- Legacy: points spent per tree ("12/5/0") and points waiting to be spent; click opens the Legacy window
	{ key = "legacy", label = "Legacy", shown = Option("legacy"), width = 90, minWidth = 50, justify = "CENTER",
		create = CreateLegacyCell,
		layout = function(cell, width) cell:SetWidth(math.max(20, width - 6)) end },
	RespecColumn("legacy", "Legacy respec cost", function(c) AM:ShowLegacyWindow(c) end),
	-- Read-only: recorded by the character itself (transmog NPC)
	{ key = "transmog", label = "Transmog", shown = Option("transmog"), width = 78, minWidth = 40, justify = "CENTER", descFirst = true,
		value = function(e)
			if e.char.transmogEnabled == nil then return nil end
			return e.char.transmogEnabled and 1 or 0
		end,
		create = CreateReadOnlyCheck,
		layout = function(cell, width) cell:SetWidth(math.max(20, width - 6)) end },
	{ key = "lastSeen", label = "Last login", shown = Option("lastSeen"), width = 105, justify = "RIGHT", descFirst = true,
		value = function(e) return AM:IsCurrent(e.char) and math.huge or (e.char.lastSeen or 0) end },
}

-- Equal values: level, then name
local function TieBreak(a, b)
	if (a.char.level or 0) ~= (b.char.level or 0) then return (a.char.level or 0) > (b.char.level or 0) end
	return (a.char.name or "") < (b.char.name or "")
end

-- Experience and rested XP in a tooltip (also the Rest & Buffs tab, UI/Rest.lua)
function AM.AddRestLines(c, r)
	if r.maxLevel then
		GameTooltip:AddLine("Max level - no rested XP.", 0.6, 0.6, 0.6)
	elseif r.noData then
		GameTooltip:AddLine("No XP data yet - log in with this character.", 0.6, 0.6, 0.6)
	else
		GameTooltip:AddDoubleLine("Experience", string.format("%s / %s (%.1f%%)",
			AM.FormatNumber(c.xp), AM.FormatNumber(c.xpMax), 100 * (c.xp or 0) / c.xpMax), 1, 0.82, 0, 1, 1, 1)
		GameTooltip:AddDoubleLine("Rested XP", string.format("%s / %s",
			AM.FormatNumber(r.rested), AM.FormatNumber(r.cap)), 1, 0.82, 0, 0.4, 0.6, 1)
		GameTooltip:AddDoubleLine("Equals", string.format("%.0f%% of a level (max 150%%)", r.levelPct * 100), 1, 0.82, 0, 1, 1, 1)
		if r.full then
			GameTooltip:AddLine("Fully rested - not gaining any more.", 0.2, 1, 0.2)
		else
			GameTooltip:AddDoubleLine("Full in", AM.FormatDuration(r.timeToFull), 1, 0.82, 0, 1, 1, 1)
		end
		if r.resting then
			GameTooltip:AddLine("In a rested area (inn/city).", 0.4, 0.8, 1)
		else
			GameTooltip:AddLine("Outside a rested area: gains rest 4x slower.", 1, 0.5, 0.25)
		end
		if c.xpDisabled then
			GameTooltip:AddLine("XP gain disabled.", 1, 0.2, 0.2)
		end
	end
end

local function ShowTooltip(row)
	local c, r = row.char, row.rest
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:AddLine(AM.ColoredName(c))
	GameTooltip:AddLine(string.format("Level %d %s %s", c.level or 0, c.race or "", c.className or ""), 1, 1, 1)
	if c.guild then
		GameTooltip:AddLine("<" .. c.guild .. ">" .. (c.guildRank and ("  |cffb0b0b0" .. c.guildRank .. "|r") or ""), 0.25, 1, 0.25)
	end
	GameTooltip:AddLine((c.realm or "") .. (c.faction and (" · " .. c.faction) or ""), 0.6, 0.6, 0.6)
	GameTooltip:AddLine(" ")

	AM.AddRestLines(c, r)
	GameTooltip:AddLine(" ")
	GameTooltip:AddDoubleLine("Gold", AM.FormatGoldCompact(c.money), 1, 0.82, 0, 1, 1, 1)
	if c.zone then
		GameTooltip:AddDoubleLine("Location", c.zone .. ((c.subZone and c.subZone ~= "") and (" - " .. AM.PlaceWithTown(c.subZone)) or ""), 1, 0.82, 0, 1, 1, 1)
	end
	local home, homeZone = HomeLines(c)
	GameTooltip:AddDoubleLine("Hearthstone", home and ((homeZone and homeZone .. " - " or "") .. home) or "not recorded yet: log in once", 1, 0.82, 0, c.home and 1 or 0.6, c.home and 1 or 0.6, c.home and 1 or 0.6)
	if (c.mailLetters or 0) > 0 then
		local left = c.mailExpires and (c.mailExpires - time())
		GameTooltip:AddDoubleLine("Mail", string.format("%d %s", c.mailLetters, c.mailLetters == 1 and "letter" or "letters")
			.. (left and ("  " .. AM.MailExpiryColor(left) .. "first expires in " .. (left > 0 and AM.FormatDuration(left) or "now") .. "|r") or ""),
			1, 0.82, 0, 1, 1, 1)
	end
	if c.transmogEnabled ~= nil then
		GameTooltip:AddDoubleLine("Transmog", (c.transmogEnabled and "Enabled" or "Disabled")
			.. (c.transmogScanned and ("  |cff808080(seen " .. AM.FormatAgo(c.transmogScanned) .. ")|r") or ""), 1, 0.82, 0, 1, 1, 1)
	else
		GameTooltip:AddDoubleLine("Transmog", "not recorded yet: talk to a transmog NPC", 1, 0.82, 0, 0.6, 0.6, 0.6)
	end
	if AM:IsCurrent(c) then
		GameTooltip:AddLine("Online now", 0.2, 1, 0.2)
	else
		GameTooltip:AddDoubleLine("Last login", date("%Y-%m-%d %H:%M", c.lastSeen or 0), 1, 0.82, 0, 1, 1, 1)
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Click: Character Info  ·  Right-click: inventory", 0.5, 0.5, 0.5)
	GameTooltip:AddLine("Shift-click: remove this character", 0.5, 0.5, 0.5)
	GameTooltip:Show()
end

local function InitRow(row)
	row.classIcon = row:CreateTexture(nil, "ARTWORK")
	row.classIcon:SetSize(AM.CHAR_ICON_SIZE, AM.CHAR_ICON_SIZE)
	row.classIcon:SetPoint("LEFT", 3, 0)

	row:SetScript("OnEnter", ShowTooltip)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			if AM:ModuleEnabled("inventory") then
				AM.inventorySelected = self.char.guid
				AM:ShowPanel("inventory")
			else
				AM.Print("The Inventory module is turned off.")
			end
		elseif IsShiftKeyDown() then
			AM:ConfirmDelete(self.char)
		else
			AM:ShowCharacterWindow(self.char)
		end
	end)
end

local function FillRow(row, entry)
	local c, r = entry.char, entry.rest
	row.char, row.rest = c, r
	local cells = row.cells
	AM.SetCharIcon(row.classIcon, c)

	AM.FillNameCell(cells.name, c)
	cells.level:SetText(c.level or "?")
	AM.FillRestCells(cells, c, r)

	cells.zone:SetChar(c, r.resting)
	local home, homeZone = HomeLines(c)
	AM.FillTwoLines(cells.home, home or "|cff808080?|r", homeZone)
	cells.gold:SetText(AM.FormatGoldAt("characters", c.money))
	cells.lastSeen:SetText(AM:IsCurrent(c) and "|cff20ff20online|r" or AM.FormatLastSeen(time() - (c.lastSeen or 0)))
	cells.transmog:SetValue(c.transmogEnabled)
	cells.talents:SetChar(c)
	cells.legacy:SetChar(c)
	cells.talentsRespec:SetChar(c)
	cells.legacyRespec:SetChar(c)
	local dot = AM.MailExpiryDot(c, 12)
	if dot then
		cells.mail:SetText(dot .. " " .. AM.MailExpiryColor(c.mailExpires - time()) .. c.mailLetters .. "|r")
	elseif c.mailScanned then
		cells.mail:SetText("|cff808080-|r")
	else
		cells.mail:SetText("|cff808080?|r")
	end
end

local function Create(panel)
	panel.table = AM.CreateTable(panel, {
		id = "characters",
		xOffset = ICON_W,
		rowHeight = ROW_H,
		columns = COLS,
		tieBreak = TieBreak,
		initRow = InitRow,
		fillRow = FillRow,
	})
	panel.table.header:SetPoint("TOPLEFT", 0, 0)
	panel.table.header:SetPoint("TOPRIGHT", -20, 0)
	panel.table.list:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -20, 18)

	local hint = AM.CreateText(panel, "GameFontDisable", "LEFT")
	hint:SetPoint("BOTTOMLEFT", 2, 0)
	hint:SetText("Click a column title to sort, drag its edge to resize, right-click the titles to reset. Click a location to see it on the world map.")
end

local function Refresh(panel)
	local entries = {}
	for _, c in ipairs(AM:IterateChars()) do
		table.insert(entries, { char = c, rest = AM:GetRestInfo(c) })
	end
	panel.table:SetData(entries)
end

AM:RegisterPanel({ key = "characters", label = "Characters", icon = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend",
	create = Create, refresh = Refresh })
