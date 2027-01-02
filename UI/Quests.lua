-- AltMaster: "Quests" tab: class quests and quests of each dungeon (rows) done by each character
-- (columns). The quests come from the Questie addon (Core/QuestData.lua).
local _, AM = ...

local TOP_H = 28      -- checkbox and arrows, above the table
local HEADER_H = 48   -- name, last name of the long ones, level
local ROW_H = 26
local NAME_W = 216    -- column of the dungeons
local COL_MIN, COL_MAX = 108, 170
local LONG_NAME = 15  -- characters: a longer name has its last name in a line of its own

local rows, chars = {}, {} -- what is shown: see Refresh
local first = 1            -- first character shown, when they do not all fit
local shownCount, columnW = 0, COL_MIN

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
	local hl = cell:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.1)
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
	title.text = title:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	title.text:SetPoint("BOTTOMLEFT", 2, 5)
	title.text:SetPoint("BOTTOMRIGHT", -2, 5)
	title.text:SetJustifyH("CENTER")
	title.text:SetJustifyV("BOTTOM")
	title.text:SetWordWrap(false)
	title:SetScript("OnEnter", HeaderTooltip)
	title:SetScript("OnLeave", GameTooltip_Hide)
	return title
end

-- The name in the color of the class, in two lines when it is long, and the level under it
local function TitleText(c)
	local name = c.name or "?"
	local given, last = name:match("^(%S+)%s+(.+)$")
	if last and strlenutf8(name) > LONG_NAME then name = given .. "\n" .. last end
	local r, g, b = AM.ClassColor(c.class)
	local text = string.format("|cff%02x%02x%02x%s|r", r * 255, g * 255, b * 255, name)
	-- A color code does not go on to the next line in every client
	if last then text = text:gsub("\n", string.format("|r\n|cff%02x%02x%02x", r * 255, g * 255, b * 255)) end
	if AM:IsCurrent(c) then text = text .. " |cff20ff20•|r" end
	return text .. "\n|cffb0b0b0Lvl " .. (c.level or "?") .. "|r"
end

---------------------------------------------------------------------------
-- Tab
---------------------------------------------------------------------------
-- Columns that fit in the panel, and their titles
local function Layout(panel)
	local header = panel.header
	local width = math.max(0, header:GetWidth() - NAME_W)
	shownCount = math.min(#chars, math.max(1, math.floor(width / COL_MIN)))
	columnW = math.min(COL_MAX, math.floor(width / math.max(1, shownCount)))
	first = math.max(1, math.min(first, #chars - shownCount + 1))
	for i = 1, math.max(shownCount, #header.titles) do
		local title = header.titles[i]
		local char = i <= shownCount and chars[first + i - 1]
		if char then
			if not title then title = CreateTitle(header); header.titles[i] = title end
			title.char = char
			title:ClearAllPoints()
			title:SetPoint("BOTTOMLEFT", NAME_W + (i - 1) * columnW, 0)
			title:SetWidth(columnW)
			title.text:SetText(TitleText(char))
			title:Show()
		elseif title then
			title:Hide()
		end
	end
	local scrolls = shownCount < #chars
	panel.left:SetShown(scrolls)
	panel.right:SetShown(scrolls)
	panel.range:SetShown(scrolls)
	panel.left:SetEnabled(first > 1)
	panel.right:SetEnabled(first + shownCount <= #chars)
	panel.range:SetText(string.format("Characters %d-%d of %d", first, first + shownCount - 1, #chars))
	panel.list:SetList(rows)
end

local function CreateArrow(panel, direction, step)
	local b = CreateFrame("Button", nil, panel)
	b:SetSize(26, 26)
	local path = "Interface\\Buttons\\UI-SpellbookIcon-" .. direction .. "Page-"
	b:SetNormalTexture(path .. "Up")
	b:SetPushedTexture(path .. "Down")
	b:SetDisabledTexture(path .. "Disabled")
	b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	b:SetScript("OnClick", function()
		first = first + step * math.max(1, shownCount - 1)
		Layout(panel)
	end)
	return b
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

	panel.right = CreateArrow(panel, "Next", 1)
	panel.right:SetPoint("TOPRIGHT", -18, 0)
	panel.left = CreateArrow(panel, "Prev", -1)
	panel.left:SetPoint("RIGHT", panel.right, "LEFT", -2, 0)
	panel.range = AM.CreateText(panel, "GameFontHighlightSmall", "RIGHT")
	panel.range:SetPoint("RIGHT", panel.left, "LEFT", -6, 0)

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
	panel.empty:SetPoint("CENTER")

	panel.hint = AM.CreateText(panel, "GameFontDisable", "LEFT")
	panel.hint:SetPoint("BOTTOMLEFT", 2, 0)
	panel.hint:SetText("Click a cell to see the quests.  |cff20ff20Green|r = all done  |cffffd100Yellow !|r = something to do now  |cffffffffWhite|r = waiting for another quest  |cff808080Grey|r = level too low  |cffff8040*|r = log in once.")
end

local MESSAGES = {
	missing = "This tab needs the Questie addon.\n\n|cffffffffThe quests, their order and their places are read from it. Install it, or turn it on in the AddOns list, and reload the interface.\n\nThe quests your characters complete are recorded meanwhile.|r",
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
	if not ready then
		panel.left:Hide()
		panel.right:Hide()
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
	Layout(panel)
end

AM:RegisterPanel({ key = "quests", label = "Quests", icon = "Interface\\Icons\\INV_Misc_Book_08",
	create = Create, refresh = Refresh })
