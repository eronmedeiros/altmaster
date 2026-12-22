-- AltMaster: "Guild Bank" tab (guild bank of the selected character's guild)
-- Left: characters. Right: the guild bank's items, in one grid or one section per bank tab.
local _, AM = ...

local LEFT_W = 190
local ITEM_SIZE = 36
local ITEM_GAP = 7 -- room for the slot frame around each item
local GRID_ROW_H = ITEM_SIZE + ITEM_GAP
local HEADER_H = 26
local FOOTER_H = 26
local MAX_TABS = 8
local GUILD_ICON = "Interface\\Icons\\INV_Misc_Bag_10_Green"

local state = { tab = 0, search = "" } -- tab 0 = all tabs
local CountOf, SortItems, AddItemRows = AM.CountItems, AM.SortItems, AM.AddItemRows

local function GuildOf(c)
	local key = AM.GuildKey(c)
	return key and AM:GetGuild(key), key
end

---------------------------------------------------------------------------
-- Character list (left)
---------------------------------------------------------------------------
local function CharInitRow(row)
	row.classIcon = row:CreateTexture(nil, "ARTWORK")
	row.classIcon:SetSize(16, 16)
	row.classIcon:SetPoint("LEFT", 3, 0)
	row.name = AM.CreateText(row, "GameFontHighlightSmall", "LEFT", LEFT_W - 30)
	row.name:SetPoint("TOPLEFT", row.classIcon, "TOPRIGHT", 5, 2)
	row.sub = AM.CreateText(row, "GameFontDisableSmall", "LEFT", LEFT_W - 30)
	row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -1)
	row:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			AM:ShowCharacterWindow(self.char)
		else
			AM.guildSelected = self.char.guid
			state.tab = 0
			AM:RefreshUI("guild")
		end
	end)
	row:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(AM.ColoredName(self.char))
		local c = self.char
		if c.guild then
			GameTooltip:AddLine("<" .. c.guild .. ">" .. (c.guildRank and ("  |cffb0b0b0" .. c.guildRank .. "|r") or ""), 0.25, 1, 0.25)
		end
		GameTooltip:AddLine("Left-click: show this character's guild bank", 1, 1, 1)
		GameTooltip:AddLine("Right-click: open Character Info", 1, 1, 1)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
end

local function CharFillRow(row, c)
	row.char = c
	AM.SetClassIcon(row.classIcon, c.class)
	row.name:SetText(AM.ColoredName(c) .. " |cff808080" .. (c.level or "") .. "|r")
	if c.guild then
		row.sub:SetText("|cff40c040<" .. c.guild .. ">|r" .. (c.guildRank and ("  " .. c.guildRank) or ""))
	else
		row.sub:SetText("No guild")
	end
	row.selected:SetShown(c.guid == AM.guildSelected)
end

---------------------------------------------------------------------------
-- Item grid: section headers, rows of item buttons, total footer
---------------------------------------------------------------------------
local function GridInitRow(row)
	row.buttons = {}
	row.highlight:SetAlpha(0)
	row.stripe:SetAlpha(0)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(18, 18)
	row.icon:SetPoint("BOTTOMLEFT", 2, 5)
	row.title = AM.CreateText(row, "GameFontNormal", "LEFT")
	row.title:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.detail = AM.CreateText(row, "GameFontDisableSmall", "LEFT")
	row.detail:SetPoint("LEFT", row.title, "RIGHT", 10, 0)
	row.detail:SetPoint("RIGHT", row, "RIGHT", -10, 0)
	row.line = row:CreateTexture(nil, "ARTWORK")
	row.line:SetColorTexture(1, 0.82, 0, 0.25)
	row.line:SetHeight(1)
	row.line:SetPoint("BOTTOMLEFT", 0, 2)
	row.line:SetPoint("BOTTOMRIGHT", 0, 2)
	row.footer = AM.CreateText(row, "GameFontNormal", "LEFT")
	row.footer:SetPoint("LEFT", 2, -3)
	row.topLine = row:CreateTexture(nil, "ARTWORK")
	row.topLine:SetColorTexture(1, 0.82, 0, 0.25)
	row.topLine:SetHeight(1)
	row.topLine:SetPoint("TOPLEFT", 0, -3)
	row.topLine:SetPoint("TOPRIGHT", 0, -3)
end

local function GridFillRow(row, data)
	local header, footer = data.header, data.footer
	for _, region in ipairs({ row.icon, row.title, row.detail, row.line }) do region:SetShown(header ~= nil) end
	row.footer:SetShown(footer ~= nil)
	row.topLine:SetShown(footer ~= nil)
	if header then
		row.icon:SetTexture(data.icon or GUILD_ICON)
		row.title:SetText(header)
		row.detail:SetText(data.detail or "")
	end
	if footer then row.footer:SetText(footer) end

	local items = data.items or {}
	for i, item in ipairs(items) do
		local b = row.buttons[i]
		if not b then
			b = AM.CreateItemButton(row, ITEM_SIZE, true)
			b:SetPoint("TOPLEFT", row, "TOPLEFT", 4 + (i - 1) * (ITEM_SIZE + ITEM_GAP), -4)
			row.buttons[i] = b
		end
		b:SetItem(item)
	end
	for i = #items + 1, #row.buttons do
		row.buttons[i]:SetItem(nil)
	end
end

local function RowHeight(data)
	if data.header then return HEADER_H end
	if data.footer then return FOOTER_H end
	return GRID_ROW_H
end

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------
local function Matches(item)
	if state.search == "" then return true end
	local name = AM.ItemNameFromLink(item.link)
	return name and name:lower():find(state.search, 1, true)
end


local function TabItems(t)
	local out = {}
	for _, it in ipairs(t.items or {}) do
		if Matches(it) then table.insert(out, it) end
	end
	return SortItems(out)
end


local function TabName(t, i)
	return (t.name and t.name ~= "") and t.name or ("Tab " .. i)
end

local function TabDetail(t)
	if not t.scanned then
		if t.viewable == false then return "|cffff8040no access with the characters recorded so far|r" end
		return "|cffff8040not recorded yet: open the guild bank|r"
	end
	local parts = { string.format("%d of %d slots used", t.used or 0, t.slots or 98) }
	local by = t.scannedBy and AltMasterDB.chars[t.scannedBy]
	table.insert(parts, "seen " .. AM.FormatAgo(t.scanned) .. (by and (" by " .. AM.ColoredName(by)) or ""))
	return table.concat(parts, "  ·  ")
end

-- Tabs shown: all, or the selected one
local function ShownTabs(g)
	local out = {}
	for i = 1, g.numTabs or #g.tabs do
		local t = g.tabs[i]
		if t and (state.tab == 0 or state.tab == i) then table.insert(out, { index = i, tab = t }) end
	end
	return out
end

local function BuildRows(g, perRow, useSections)
	local rows, stacks, count = {}, 0, 0
	local all = {}
	for _, e in ipairs(ShownTabs(g)) do
		local items = TabItems(e.tab)
		stacks = stacks + #items
		count = count + CountOf(items)
		if useSections then
			if #items > 0 or state.search == "" then
				local detail = TabDetail(e.tab)
				if state.search ~= "" then
					detail = string.format("|cffffffff%s found|r  ·  %s", AM.FormatNumber(CountOf(items)), detail)
				end
				table.insert(rows, { header = TabName(e.tab, e.index), icon = e.tab.icon, detail = detail })
				AddItemRows(rows, items, perRow)
			end
		else
			for _, it in ipairs(items) do table.insert(all, it) end
		end
	end
	if not useSections then AddItemRows(rows, SortItems(all), perRow) end
	if state.search ~= "" and stacks > 0 then
		table.insert(rows, { footer = AM.TotalText(count, stacks) })
	end
	return rows, stacks
end

---------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------
local function CreateTabButton(parent, index)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(24, 24)
	b.index = index
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b.border = b:CreateTexture(nil, "OVERLAY")
	b.border:SetTexture("Interface\\Buttons\\CheckButtonHilight")
	b.border:SetBlendMode("ADD")
	b.border:SetAllPoints()
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
	hl:SetBlendMode("ADD")
	b:SetScript("OnClick", function(self)
		state.tab = (state.tab == self.index) and 0 or self.index
		AM:RefreshUI("guild")
	end)
	b:SetScript("OnEnter", function(self)
		if not self.tab then return end
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine(TabName(self.tab, self.index))
		GameTooltip:AddLine(TabDetail(self.tab), 1, 1, 1, true)
		GameTooltip:AddLine(state.tab == self.index and "Click: show all tabs" or "Click: show only this tab", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	return b
end

local function Create(panel)
	-- Left: characters
	local left = CreateFrame("Frame", nil, panel)
	left:SetPoint("TOPLEFT", 0, 0)
	left:SetPoint("BOTTOMLEFT", 0, 0)
	left:SetWidth(LEFT_W)
	local sort = AM.CreateCharSortDropdown(left, "guildCharSort", { "name", "level" },
		function() AM:RefreshUI("guild") end)
	sort:SetPoint("TOPLEFT", 0, 0)
	sort:SetPoint("TOPRIGHT", -14, 0)
	panel.charList = AM.CreateScrollList(left, 32, CharInitRow, CharFillRow)
	panel.charList:SetPoint("TOPLEFT", 0, -30)
	panel.charList:SetPoint("BOTTOMRIGHT", -14, 0)

	local divider = panel:CreateTexture(nil, "ARTWORK")
	divider:SetColorTexture(1, 0.82, 0, 0.2)
	divider:SetWidth(1)
	divider:SetPoint("TOPLEFT", left, "TOPRIGHT", 4, 0)
	divider:SetPoint("BOTTOMLEFT", left, "BOTTOMRIGHT", 4, 0)

	-- Right: bank tabs, search and items
	local right = CreateFrame("Frame", nil, panel)
	right:SetPoint("TOPLEFT", left, "TOPRIGHT", 14, 0)
	right:SetPoint("BOTTOMRIGHT", 0, 0)

	panel.allButton = AM.CreateButton(right, "Guild Bank", 84, function()
		state.tab = 0
		AM:RefreshUI("guild")
	end)
	panel.allButton:SetPoint("TOPLEFT", 0, 0)

	panel.tabButtons = {}
	for i = 1, MAX_TABS do
		local b = CreateTabButton(right, i)
		b:SetPoint("LEFT", i == 1 and panel.allButton or panel.tabButtons[i - 1], "RIGHT", i == 1 and 8 or 4, 0)
		panel.tabButtons[i] = b
	end

	panel.search = AM.CreateSearchBox(right, 150, function(text)
		state.search = text:lower()
		AM:RefreshUI("guild")
	end)
	panel.search:SetPoint("LEFT", panel.tabButtons[MAX_TABS], "RIGHT", 16, 0)

	-- One grid, or one section per bank tab
	local sections = CreateFrame("CheckButton", nil, right, "UICheckButtonTemplate")
	sections:SetSize(24, 24)
	sections.label = AM.CreateText(sections, "GameFontNormalSmall", "LEFT")
	sections.label:SetPoint("LEFT", sections, "RIGHT", 0, 1)
	sections.label:SetText("Sections")
	sections:SetPoint("TOPRIGHT", right, "TOPRIGHT", -24 - sections.label:GetStringWidth(), -26)
	sections:SetScript("OnClick", function(self)
		AltMasterDB.settings.guildSections = self:GetChecked() and true or false
		AM:RefreshUI("guild")
	end)
	sections:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Sections")
		GameTooltip:AddLine("Checked: one section per guild bank tab.", 1, 1, 1, true)
		GameTooltip:AddLine("Unchecked: every item in one grid.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	sections:SetScript("OnLeave", GameTooltip_Hide)
	panel.sectionsCheck = sections

	panel.info = AM.CreateText(right, "GameFontNormalSmall", "LEFT")
	panel.info:SetPoint("TOPLEFT", 2, -30)
	panel.info:SetPoint("RIGHT", sections, "LEFT", -8, 0)
	panel.info:SetWordWrap(false)

	panel.grid = AM.CreateScrollList(right, GRID_ROW_H, GridInitRow, GridFillRow, RowHeight)
	panel.grid:SetPoint("TOPLEFT", 0, -48)
	panel.grid:SetPoint("BOTTOMRIGHT", -20, 0)

	panel.empty = AM.CreateText(right, "GameFontDisable", "CENTER", 500)
	panel.empty:SetWordWrap(true)
	panel.empty:SetPoint("CENTER", 0, -20)
end

local function Refresh(panel)
	local chars = AM.SortChars(AM:IterateChars(), AltMasterDB.settings.guildCharSort)
	if not AM.guildSelected or not AltMasterDB.chars[AM.guildSelected] then
		AM.guildSelected = AM.playerGUID
	end
	panel.charList:SetList(chars)

	panel.empty:Hide()
	local c = AltMasterDB.chars[AM.guildSelected]
	local g = c and GuildOf(c)

	if state.tab > 0 and not (g and g.tabs[state.tab]) then state.tab = 0 end

	-- Bank tab buttons
	for i, b in ipairs(panel.tabButtons) do
		local t = g and g.tabs[i]
		b.tab = t
		if t and i <= (g.numTabs or #g.tabs) then
			b.icon:SetTexture(t.icon or GUILD_ICON)
			b.icon:SetDesaturated(not t.scanned)
			b.border:SetShown(state.tab == i)
			b:Show()
		else
			b:Hide()
		end
	end
	panel.allButton:SetEnabled(state.tab ~= 0)

	local useSections = AltMasterDB.settings.guildSections
	panel.sectionsCheck:SetChecked(useSections)

	if not c then panel.grid:SetList({}); panel.info:SetText(""); return end
	if not c.guild then
		panel.grid:SetList({})
		panel.info:SetText(AM.ColoredName(c))
		panel.empty:SetText(AM.ColoredName(c) .. " is not in a guild.")
		panel.empty:Show()
		return
	end

	local parts = { AM.ColoredName(c), "|cff40c040<" .. c.guild .. ">|r" }
	if g and g.money then table.insert(parts, "Money: " .. AM.FormatGold(g.money)) end
	if g and g.scanned then
		local by = g.scannedBy and AltMasterDB.chars[g.scannedBy]
		table.insert(parts, "seen " .. AM.FormatAgo(g.scanned) .. (by and (" by " .. AM.ColoredName(by)) or ""))
	end
	panel.info:SetText(table.concat(parts, "   ·   "))

	if not g or not g.scanned then
		panel.grid:SetList({})
		panel.empty:SetText("Guild bank not recorded yet.\nOpen the guild bank once with a character of this guild.")
		panel.empty:Show()
		return
	end

	local width = panel.grid:GetWidth()
	local perRow = AM.ItemsPerRow(width, ITEM_SIZE, ITEM_GAP, "guildItemColumns")
	local rows, stacks = BuildRows(g, perRow, useSections)
	panel.grid:SetList(rows)

	if stacks == 0 and not (useSections and state.search == "") then
		panel.empty:SetText(state.search ~= "" and "No items found." or "The guild bank is empty.")
		panel.empty:Show()
	end
end

AM:RegisterPanel({ key = "guild", label = "Guild Bank", create = Create, refresh = Refresh })
