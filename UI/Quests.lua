-- AltMaster: "Quests" tab: class quests and quests of each dungeon (rows) done by each character
-- (columns). The quests come from the Questie addon (Core/QuestData.lua).
local _, AM = ...

local TOP_H = 28      -- checkbox and which characters are shown, above the table
local BAR_H = 24      -- horizontal scroll bar, under the table
local HEADER_H = 50   -- first name, last name, level
local ROW_H = 26
local NAME_W = 216    -- column of the dungeons
local COL_MIN, COL_MAX = 70, 170 -- a column is never narrower than the longest first or last name
local COL_PADDING = 12

local rows, chars = {}, {} -- what is shown: see Refresh
local first = 1            -- first character shown, when they do not all fit
local shownCount, columnW = 0, COL_MIN
local neededW = COL_MIN    -- see NeededWidth

local COLORS = {
	done = "|cff20ff20", now = "|cffffd100", waiting = "|cffffffff", low = "|cff808080",
}

-- Color of a cell, and whether there is something to do now
local function CellState(s)
	if s.done == s.total then return "done" end
	if s.ready + s.log + s.available > 0 then return "now" end
	if s.locked > 0 then return "waiting" end
	return "low"
end

---------------------------------------------------------------------------
-- Cells
---------------------------------------------------------------------------
local LINES = {
	{ key = "done", label = "Done" },
	{ key = "ready", label = "Ready to turn in" },
	{ key = "log", label = "In progress" },
	{ key = "available", label = "Can be started now" },
	{ key = "locked", label = "Needs something first" },
	{ key = "level", label = "Level too low" },
}

local function CellTooltip(cell)
	local c, s = cell.char, cell.summary
	GameTooltip:SetOwner(cell, "ANCHOR_RIGHT")
	GameTooltip:AddLine(cell.group.name)
	GameTooltip:AddLine(AM.ColoredName(c))
	if s then
		for _, line in ipairs(LINES) do
			if s[line.key] > 0 then GameTooltip:AddDoubleLine(line.label, s[line.key], 1, 0.82, 0, 1, 1, 1) end
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Click: see the quests", 0.2, 1, 0.2)
	else
		GameTooltip:AddLine("Quests not recorded yet: log in once with this character.", 1, 0.5, 0.25, true)
	end
	GameTooltip:Show()
end

local function CreateCell(row)
	local cell = CreateFrame("Button", nil, row)
	cell:SetHeight(ROW_H - 2)
	cell.text = AM.CreateText(cell, "GameFontHighlight", "CENTER")
	cell.text:SetPoint("LEFT")
	cell.text:SetPoint("RIGHT")
	AM.AddCellHighlight(cell)
	cell:SetScript("OnEnter", CellTooltip)
	cell:SetScript("OnLeave", GameTooltip_Hide)
	cell:SetScript("OnClick", function(self)
		if self.summary then AM:ShowQuestWindow(self.char, self.group) end
	end)
	AM.KeepRowHighlight(row, cell)
	return cell
end

local function InitRow(row)
	row.name = AM.CreateText(row, "GameFontNormal", "LEFT")
	row.name:SetPoint("LEFT", 6, 0)
	row.level = AM.CreateText(row, "GameFontDisableSmall", "RIGHT", 34)
	row.level:SetPoint("RIGHT", row, "LEFT", NAME_W - 8, 0)
	row.name:SetPoint("RIGHT", row.level, "LEFT", -4, 0)
	row.cells = {}
end

local function FillRow(row, entry)
	row.name:SetText(entry.group.name)
	row.level:SetText(entry.level and entry.level > 0 and entry.level .. "+" or "")
	for i = 1, math.max(shownCount, #row.cells) do
		local cell = row.cells[i]
		local index = first + i - 1
		local char = i <= shownCount and chars[index]
		if char then
			if not cell then cell = CreateCell(row); row.cells[i] = cell end
			cell:ClearAllPoints()
			cell:SetPoint("LEFT", NAME_W + (i - 1) * columnW, 0)
			cell:SetWidth(columnW)
			local s = entry.summaries[index]
			cell.char, cell.group, cell.summary = char, entry.group, s or nil
			if not s then
				cell.text:SetText("|cffff8040*|r")
			elseif s.total == 0 then
				cell.text:SetText("|cff505050-|r")
			else
				local state = CellState(s)
				cell.text:SetText(string.format("%s%d/%d%s|r", COLORS[state], s.done, s.total, state == "now" and " !" or ""))
			end
			cell:EnableMouse(not s or s.total > 0) -- an empty cell has nothing to tell
			cell:Show()
		elseif cell then
			cell:Hide()
		end
	end
end

---------------------------------------------------------------------------
-- Titles: one per character
---------------------------------------------------------------------------
local function HeaderTooltip(self)
	local c = self.char
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:AddLine(AM.ColoredName(c))
	GameTooltip:AddLine(string.format("Level %s %s", c.level or "?", c.className or ""), 1, 1, 1)
	if c.realm then GameTooltip:AddLine(c.realm, 0.7, 0.7, 0.7) end
	if c.quests and c.quests.scanned then
		GameTooltip:AddDoubleLine("Quests recorded", AM.FormatAgo(c.quests.scanned), 1, 0.82, 0, 1, 1, 1)
	else
		GameTooltip:AddLine("Quests not recorded yet: log in once with this character.", 1, 0.5, 0.25, true)
	end
	GameTooltip:Show()
end

local function CreateTitle(header)
	local title = CreateFrame("Frame", nil, header)
	title:SetHeight(HEADER_H)
	title:EnableMouse(true)
	-- One text per line: a text that does not wrap only shows its first line. From the bottom up, so
	-- that a single name is right above the level.
	title.level = AM.CreateText(title, "GameFontDisableSmall", "CENTER")
	title.level:SetPoint("BOTTOMLEFT", 2, 5)
	title.level:SetPoint("BOTTOMRIGHT", -2, 5)
	title.last = AM.CreateText(title, "GameFontHighlight", "CENTER")
	title.last:SetPoint("BOTTOMLEFT", title.level, "TOPLEFT", 0, 2)
	title.last:SetPoint("BOTTOMRIGHT", title.level, "TOPRIGHT", 0, 2)
	title.first = AM.CreateText(title, "GameFontHighlight", "CENTER")
	title.first:SetPoint("BOTTOMLEFT", title.last, "TOPLEFT", 0, 1)
	title.first:SetPoint("BOTTOMRIGHT", title.last, "TOPRIGHT", 0, 1)
	title:SetScript("OnEnter", HeaderTooltip)
	title:SetScript("OnLeave", GameTooltip_Hide)
	return title
end

-- First and last name, in the color of the class; no first name when there is a single one
local function TitleNames(c)
	local given, last = (c.name or "?"):match("^(%S+)%s+(.+)$")
	local r, g, b = AM.ClassColor(c.class)
	local color = string.format("|cff%02x%02x%02x", r * 255, g * 255, b * 255)
	last = color .. (last or c.name or "?") .. "|r"
	if AM:IsCurrent(c) then last = last .. " |cff20ff20•|r" end
	return given and color .. given .. "|r", last
end

local function FillTitle(title, c)
	title.char = c
	local given, last = TitleNames(c)
	title.first:SetText(given or "")
	title.last:SetText(last)
	title.level:SetText("Lvl " .. (c.level or "?"))
end

-- Width of a column that shows every first and last name whole
local function NeededWidth(panel)
	local needed = COL_MIN
	for _, c in ipairs(chars) do
		local given, last = TitleNames(c)
		for _, text in ipairs({ last, given }) do
			panel.ruler:SetText(text)
			needed = math.max(needed, math.ceil(panel.ruler:GetUnboundedStringWidth()) + COL_PADDING)
		end
	end
	return needed
end

---------------------------------------------------------------------------
-- Tab
---------------------------------------------------------------------------
-- Columns that fit in the panel, and their titles. fromBar: called by the scroll bar, which is already
-- in its place.
local function Layout(panel, fromBar)
	local header = panel.header
	local width = math.max(0, header:GetWidth() - NAME_W)
	shownCount = math.min(#chars, math.max(1, math.floor(width / neededW)))
	columnW = math.min(math.max(COL_MAX, neededW), math.floor(width / math.max(1, shownCount)))
	first = math.max(1, math.min(first, #chars - shownCount + 1))
	for i = 1, math.max(shownCount, #header.titles) do
		local title = header.titles[i]
		local char = i <= shownCount and chars[first + i - 1]
		if char then
			if not title then title = CreateTitle(header); header.titles[i] = title end
			title:ClearAllPoints()
			title:SetPoint("BOTTOMLEFT", NAME_W + (i - 1) * columnW, 0)
			title:SetWidth(columnW)
			FillTitle(title, char)
			title:Show()
		elseif title then
			title:Hide()
		end
	end
	local hidden = #chars - shownCount
	panel.bar:SetShown(hidden > 0)
	panel.range:SetShown(hidden > 0)
	panel.list:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -20, hidden > 0 and 18 + BAR_H or 18)
	if hidden > 0 and not fromBar then
		panel.bar:SetPanExtentPercentage(1 / hidden) -- its arrows move one character
		panel.bar:SetVisibleExtentPercentage(shownCount / #chars)
		panel.bar:SetScrollPercentage((first - 1) / hidden)
	end
	panel.range:SetText(string.format("Characters %d-%d of %d", first, first + shownCount - 1, #chars))
	panel.list:SetList(rows)
end

-- The horizontal scroll bar. It moves by whole columns: only the ones shown exist.
local function CreateBar(panel)
	local bar = AM.CreateHorizontalScrollBar(panel)
	bar:SetPoint("BOTTOMLEFT", NAME_W, 20)
	bar:SetPoint("BOTTOMRIGHT", -20, 20)
	bar:RegisterCallback("OnScroll", function(_, position)
		local index = math.floor(position * math.max(0, #chars - shownCount) + 0.5) + 1
		if index == first then return end
		first = index
		Layout(panel, true)
	end, panel)
	bar:Hide()
	return bar
end

local function Create(panel)
	local check = AM.CreateCheckBox(panel, 18)
	check:SetPoint("TOPLEFT", 6, -4)
	check:SetScript("OnClick", function(self)
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		AltMasterDB.settings.questStartable = self:GetChecked() and true or false
		AM:RefreshUI("quests")
	end)
	check.label = AM.CreateText(check, "GameFontHighlight", "LEFT")
	check.label:SetPoint("LEFT", check, "RIGHT", 5, 0)
	check.label:SetText("Only dungeons with quests to do now")
	check:SetHitRectInsets(0, -check.label:GetStringWidth() - 5, 0, 0)
	panel.check = check

	panel.bar = CreateBar(panel)
	panel.range = AM.CreateText(panel, "GameFontHighlightSmall", "RIGHT")
	panel.range:SetPoint("TOPRIGHT", -20, -8)

	local header = CreateFrame("Frame", nil, panel)
	header:SetHeight(HEADER_H)
	header:SetPoint("TOPLEFT", 0, -TOP_H)
	header:SetPoint("TOPRIGHT", -20, -TOP_H)
	header.titles = {}
	header.line = header:CreateTexture(nil, "ARTWORK")
	header.line:SetColorTexture(1, 0.82, 0, 0.25)
	header.line:SetHeight(1)
	header.line:SetPoint("BOTTOMLEFT")
	header.line:SetPoint("BOTTOMRIGHT")
	panel.header = header
	panel.ruler = AM.CreateText(header, "GameFontHighlight") -- measures the names (NeededWidth)
	panel.ruler:Hide()

	panel.list = AM.CreateScrollList(panel, ROW_H, InitRow, FillRow)
	panel.list:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
	panel.list:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -20, 18)
	-- Shift + wheel goes through the characters, the wheel alone through the dungeons
	local Wheel = panel.list:GetScript("OnMouseWheel")
	panel.list:EnableMouseWheel(true)
	panel.list:SetScript("OnMouseWheel", function(self, delta, ...)
		if IsShiftKeyDown() then
			if shownCount < #chars then
				first = first - delta
				Layout(panel)
			end
		elseif Wheel then
			Wheel(self, delta, ...)
		end
	end)
	header:SetScript("OnSizeChanged", function()
		if panel:IsVisible() and header:IsShown() then Layout(panel) end
	end)

	panel.empty = AM.CreateText(panel, "GameFontNormal", "CENTER", 520)
	panel.empty:SetWordWrap(true)
	panel.empty:SetPoint("CENTER", 0, 30)
	-- For players who do not want Questie: turns the Quests module off
	panel.hide = AM.CreateButton(panel, "Hide This Tab", 160, function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		AltMasterDB.settings.modules.quests = false
		AM:OnModuleChanged()
		AM.Print("Quests tab hidden. To show it again, turn on the Quests module in AltMaster's Settings tab.")
	end)
	panel.hide:SetPoint("TOP", panel.empty, "BOTTOM", 0, -16)
	panel.hide:Hide()

	panel.hint = AM.CreateText(panel, "GameFontDisable", "LEFT")
	panel.hint:SetPoint("BOTTOMLEFT", 2, 0)
	panel.hint:SetText("Click a cell to see the quests.  |cff20ff20Green|r = all done  |cffffd100Yellow !|r = something to do now  |cffffffffWhite|r = waiting for another quest  |cff808080Grey|r = level too low  |cffff8040*|r = log in once.")
end

local MESSAGES = {
	missing = "This tab needs the Questie addon.\n\n|cffffffffThe quests, their order and their places are read from it. Install it, or turn it on in the AddOns list, and reload the interface.\n\nThe quests your characters complete are recorded meanwhile.\n\nIf you do not want to use Questie, you can hide this tab. The Quests module in the Settings tab shows it again.|r",
	old = "The installed version of Questie or QuestieDB does not work with this tab.\n\n|cffffffffUpdate Questie, QuestieDB and AltMaster, then reload the interface.|r",
	waiting = "Waiting for Questie to finish loading...",
	error = "The quests could not be read from Questie.\n\n|cffffffffUpdate Questie, QuestieDB and AltMaster, then reload the interface.|r",
}

local function ByName(a, b)
	local nameA, nameB = (a.name or ""):lower(), (b.name or ""):lower()
	if nameA ~= nameB then
		-- Accents in their place, when the client can compare them
		if strcmputf8i then
			local order = strcmputf8i(nameA, nameB)
			if order ~= 0 then return order < 0 end
		end
		return nameA < nameB
	end
	if (a.realm or "") ~= (b.realm or "") then return (a.realm or "") < (b.realm or "") end
	return (a.guid or "") < (b.guid or "")
end

local function Refresh(panel)
	AM:LoadQuestData()
	local status, progress = AM.QuestDataStatus()
	local ready = status == "ready"
	for _, part in ipairs({ "check", "header", "list", "hint" }) do panel[part]:SetShown(ready) end
	panel.empty:SetShown(not ready)
	panel.hide:SetShown(status == "missing")
	if not ready then
		panel.bar:Hide()
		panel.range:Hide()
		panel.empty:SetText(MESSAGES[status] or string.format("Reading the quests from Questie... %d%%", (progress or 0) * 100))
		return
	end

	local only = AltMasterDB.settings.questStartable
	panel.check:SetChecked(only)
	chars = AM:IterateChars()
	table.sort(chars, ByName)
	local contexts = {}
	for i, c in ipairs(chars) do contexts[i] = AM.QuestContext(c) or false end
	rows = {}
	for _, group in ipairs(AM.QuestGroups()) do
		local entry = { group = group, level = not group.class and AM.QuestGroupLevel(group.key), summaries = {} }
		local now = false
		for i, ctx in ipairs(contexts) do
			local s = ctx and AM.QuestSummary(ctx, group.key) or false
			entry.summaries[i] = s
			now = now or (s and s.total > 0 and CellState(s) == "now")
		end
		if now or not only or group.class then table.insert(rows, entry) end
	end
	neededW = NeededWidth(panel)
	Layout(panel)
end

AM:RegisterPanel({ key = "quests", label = "Quests", atlas = "questlog-tab-icon-quest",
	create = Create, refresh = Refresh })
