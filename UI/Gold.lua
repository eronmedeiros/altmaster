-- AltMaster: "Gold" tab: gold earned and spent by each character per day, week or month
-- (recorded by Core/Gold.lua). Left: one row per character. Right: where the gold came from
-- and went to, and a chart of the last periods, for the selected character or all of them.
local _, AM = ...

local ICON_W = 29
local DETAIL_W = 330
local KINDS = { { key = "day", label = "Day" }, { key = "week", label = "Week" }, { key = "month", label = "Month" } }
local LINE_H = 16
local GREY = "|cff808080"

local state = { offset = 0, selected = nil } -- selected: guid, or nil for all characters

local function Kind() return AltMasterDB.settings.goldPeriod or "day" end

-- Periods in the chart (option, one per kind of period)
local function BarCount() return math.floor(AltMasterDB.settings.goldBars[Kind()] + 0.5) end

-- Large amounts leave out the small coins, so they fit: 100g and up without copper, 10,000g and
-- up without silver (the tooltips show every coin)
local function Money(copper)
	copper = math.abs(copper)
	local precision = AltMasterDB.settings.goldPrecision.gold
	if precision ~= "copper" then return AM.FormatGoldCompact(copper, copper >= 1e8 and "gold" or precision) end
	local step = copper >= 1e8 and 10000 or copper >= 1e6 and 100 or 1
	copper = math.floor(copper / step) * step
	return step > 1 and AM.FormatGoldShort(copper) or AM.FormatGoldCompact(copper)
end

local function Signed(copper, format)
	if copper == 0 then return GREY .. "-|r" end
	return (copper > 0 and "|cff20ff20+" or "|cffff5050-") .. (format or Money)(math.abs(copper)) .. "|r"
end

local function Plain(copper, color)
	if not copper or copper == 0 then return GREY .. "-|r" end
	return color .. Money(copper) .. "|r"
end

local function Go(offset)
	state.offset = math.min(0, offset)
	AM:RefreshUI("gold")
end

---------------------------------------------------------------------------
-- Table
---------------------------------------------------------------------------
local COLS = {
	{ key = "name", label = "Character", width = 130, value = function(e) return e.char.name end,
		create = AM.CreateNameCell, layout = AM.LayoutNameCell, measure = AM.MeasureNameCell },
	{ key = "level", label = "Lvl", width = 34, minWidth = 28, justify = "CENTER", descFirst = true,
		value = function(e) return e.char.level end },
	{ key = "earned", label = "Earned", width = 95, justify = "RIGHT", descFirst = true, value = function(e) return e.totals.earned end },
	{ key = "spent", label = "Spent", width = 95, justify = "RIGHT", descFirst = true, value = function(e) return e.totals.spent end },
	{ key = "net", label = "Result", title = "Result: earned minus spent", width = 95, justify = "RIGHT", descFirst = true,
		value = function(e) return e.totals.net end },
	{ key = "transfers", label = "Transfers", width = 95,
		justify = "RIGHT", descFirst = true, value = function(e) return e.totals.transfers end },
	{ key = "balance", label = "Balance", title = "Gold at the end of the period", width = 100, justify = "RIGHT", descFirst = true,
		value = function(e) return e.balance end },
}

local function AddTotalsTooltip(totals)
	local function Line(label, copper) GameTooltip:AddDoubleLine(label, Signed(copper, AM.FormatGoldCompact), 1, 0.82, 0, 1, 1, 1) end
	Line("Earned", totals.earned)
	Line("Spent", -totals.spent)
	Line("Result", totals.net)
	if totals.untracked ~= 0 then Line("Not tracked", totals.untracked) end
end

local function InitRow(row)
	row.classIcon = row:CreateTexture(nil, "ARTWORK")
	row.classIcon:SetSize(AM.CHAR_ICON_SIZE, AM.CHAR_ICON_SIZE)
	row.classIcon:SetPoint("LEFT", 3, 0)
	row:SetScript("OnEnter", function(self)
		local e = self.entry
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(AM.ColoredName(e.char))
		if e.totals.any then
			AddTotalsTooltip(e.totals)
		else
			GameTooltip:AddLine("Nothing recorded in this period.", 0.7, 0.7, 0.7)
		end
		if e.balance then GameTooltip:AddDoubleLine("Balance", AM.FormatGoldCompact(e.balance), 1, 0.82, 0, 1, 1, 1) end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Click: details of this character (click outside the list: all characters)", 0.5, 0.5, 0.5)
		GameTooltip:AddLine("Right-click: reset its gold history", 0.5, 0.5, 0.5)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function(self, button)
		local c = self.entry.char
		if button == "RightButton" then
			AM:ConfirmGoldReset(c)
			return
		end
		state.selected = state.selected ~= c.guid and c.guid or nil
		AM:RefreshUI("gold")
	end)
end

local function FillRow(row, e)
	row.entry = e
	AM.SetCharIcon(row.classIcon, e.char)
	AM.FillNameCell(row.cells.name, e.char)
	row.cells.level:SetText(e.char.level or "?")
	row.cells.earned:SetText(Plain(e.totals.earned, "|cff20ff20"))
	row.cells.spent:SetText(Plain(e.totals.spent, "|cffff5050"))
	row.cells.net:SetText(Signed(e.totals.net))
	row.cells.transfers:SetText(Signed(e.totals.transfers))
	row.cells.balance:SetText(e.balance and AM.FormatGoldAt("gold", e.balance) or (GREY .. "-|r"))
	row.selected:SetShown(state.selected == e.char.guid)
end

---------------------------------------------------------------------------
-- Period bar
---------------------------------------------------------------------------
local function CreateArrow(parent, direction, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(24, 24)
	local path = "Interface\\Buttons\\UI-SpellbookIcon-" .. direction .. "Page-"
	b:SetNormalTexture(path .. "Up")
	b:SetPushedTexture(path .. "Down")
	b:SetDisabledTexture(path .. "Disabled")
	b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	b:SetScript("OnClick", onClick)
	return b
end

local function CreatePeriodBar(panel)
	panel.kinds = {}
	local previous
	for _, def in ipairs(KINDS) do
		local b = AM.CreateFilterButton(panel, def.label, 64, function()
			AltMasterDB.settings.goldPeriod = def.key
			Go(0)
		end)
		if previous then b:SetPoint("LEFT", previous, "RIGHT", 2, 0) else b:SetPoint("TOPLEFT", 0, 0) end
		panel.kinds[def.key] = b
		previous = b
	end
	panel.prev = CreateArrow(panel, "Prev", function() Go(state.offset - 1) end)
	panel.prev:SetPoint("LEFT", previous, "RIGHT", 14, 0)
	panel.period = AM.CreateText(panel, "GameFontNormal", "CENTER", 190)
	panel.period:SetPoint("LEFT", panel.prev, "RIGHT", 2, 0)
	panel.next = CreateArrow(panel, "Next", function() Go(state.offset + 1) end)
	panel.next:SetPoint("LEFT", panel.period, "RIGHT", 2, 0)
	panel.now = AM.CreateButton(panel, "Current", 74, function() Go(0) end)
	panel.now:SetPoint("LEFT", panel.next, "RIGHT", 8, 0)
end

---------------------------------------------------------------------------
-- Details: categories and chart
---------------------------------------------------------------------------
local function CreateBar(chart, index)
	local b = CreateFrame("Button", nil, chart)
	b.index = index
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.1)
	b.current = b:CreateTexture(nil, "BACKGROUND")
	b.current:SetAllPoints()
	b.current:SetColorTexture(1, 0.82, 0, 0.15)
	b.fill = b:CreateTexture(nil, "ARTWORK")
	b:SetScript("OnClick", function(self) Go(self.offset) end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(self.period.label)
		if self.totals.any then
			AddTotalsTooltip(self.totals)
		else
			GameTooltip:AddLine("Nothing recorded in this period.", 0.7, 0.7, 0.7)
		end
		GameTooltip:AddLine("Click: show this period", 0.5, 0.5, 0.5)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	return b
end

-- Bars up (green) for a positive result, down (red) for a negative one
local function LayoutChart(chart)
	local width, height = chart:GetWidth(), chart:GetHeight()
	if width <= 0 or height <= 0 or not chart.count then return end
	local up, down = 0, 0
	for i = 1, chart.count do
		local b = chart.bars[i]
		up, down = math.max(up, b.totals.net), math.max(down, -b.totals.net)
	end
	local range = up + down
	local usable = height - 4
	local zero = range > 0 and 2 + usable * down / range or height / 2
	chart.zero:ClearAllPoints()
	chart.zero:SetPoint("LEFT", chart, "BOTTOMLEFT", 0, zero)
	chart.zero:SetPoint("RIGHT", chart, "BOTTOMRIGHT", 0, zero)
	local slot = width / chart.count
	local gap = slot >= 12 and 4 or slot >= 6 and 2 or 1
	for i = 1, chart.count do
		local b = chart.bars[i]
		b:ClearAllPoints()
		b:SetPoint("BOTTOMLEFT", (i - 1) * slot, 0)
		b:SetSize(slot, height)
		local net = b.totals.net
		b.fill:SetShown(net ~= 0)
		b.fill:ClearAllPoints()
		if net ~= 0 then
			b.fill:SetSize(math.max(1, slot - gap), math.max(1, usable * math.abs(net) / range))
			b.fill:SetPoint(net > 0 and "BOTTOM" or "TOP", b, "BOTTOM", 0, zero)
			if net > 0 then b.fill:SetColorTexture(0.15, 0.8, 0.15, 0.9) else b.fill:SetColorTexture(0.9, 0.25, 0.25, 0.9) end
		end
	end
end

local function CreateDetail(panel)
	local d = CreateFrame("Frame", nil, panel)
	d:SetWidth(DETAIL_W)
	d:SetPoint("TOPRIGHT", 0, -30)
	d:SetPoint("BOTTOMRIGHT", 0, 18)
	local bg = d:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.25)

	d.title = AM.CreateText(d, "GameFontNormal", "LEFT", DETAIL_W - 136)
	d.title:SetPoint("TOPLEFT", 8, -8)

	local function Line(y, template)
		local line = {}
		function line:SetY(newY)
			self.label:SetPoint("TOPLEFT", 8, newY)
			self.inc:SetPoint("TOPLEFT", 158, newY)
			self.out:SetPoint("TOPLEFT", 242, newY)
		end
		line.label = AM.CreateText(d, template, "LEFT", 150)
		line.inc = AM.CreateText(d, template, "RIGHT", 80)
		line.out = AM.CreateText(d, template, "RIGHT", 80)
		line:SetY(y)
		return line
	end
	local head = Line(-28, "GameFontDisable")
	head.label:SetText("Category")
	head.inc:SetText("In")
	head.out:SetText("Out")
	d.lines = {}
	for i, def in ipairs(AM.GOLD_CATEGORIES) do
		d.lines[i] = Line(0, "GameFontHighlight")
		d.lines[i].label:SetText(def.label)
	end
	d.total = Line(0, "GameFontNormal")
	d.total.label:SetText("Total")
	d.rule = d:CreateTexture(nil, "ARTWORK")
	d.rule:SetColorTexture(1, 0.82, 0, 0.25)
	d.rule:SetHeight(1)
	-- The total goes after the categories that count as earned or spent, before the others
	-- (transfers move with their option)
	function d:PlaceLines()
		local y = -28
		local function Place(line)
			y = y - LINE_H
			line:SetY(y)
		end
		local totalPlaced = false
		for i, def in ipairs(AM.GOLD_CATEGORIES) do
			local apart = def.untracked or (def.transfer and not AM.GoldTransfersCount())
			if apart and not totalPlaced then
				totalPlaced = true
				Place(self.total)
				self.rule:SetPoint("TOPLEFT", 8, y + 2)
				self.rule:SetPoint("TOPRIGHT", -8, y + 2)
			end
			Place(self.lines[i])
			local shade = apart and 0.6 or 1
			self.lines[i].label:SetTextColor(shade, shade, shade)
		end
	end
	local bottom = -28 - (#AM.GOLD_CATEGORIES + 2) * LINE_H
	d.chartTop = 24 - bottom

	d.chartTitle = AM.CreateText(d, "GameFontDisable", "LEFT", DETAIL_W - 16)
	d.chartTitle:SetPoint("TOPLEFT", 8, bottom - 8)
	local chart = CreateFrame("Frame", nil, d)
	chart:SetPoint("TOPLEFT", 8, bottom - 24)
	chart:SetPoint("BOTTOMRIGHT", -8, 8)
	chart.zero = chart:CreateTexture(nil, "OVERLAY")
	chart.zero:SetHeight(1)
	chart.zero:SetColorTexture(1, 1, 1, 0.3)
	chart.bars = {} -- created as needed; chart.count: how many are shown
	chart:SetScript("OnSizeChanged", LayoutChart)
	d.chart = chart

	d.reset = AM.CreateButton(d, "Reset history", 112, function()
		local c = state.selected and AM:GetChar(state.selected)
		if c then AM:ConfirmGoldReset(c) end
	end)
	d.reset:SetPoint("TOPRIGHT", -6, -4)
	d.reset:SetMotionScriptsWhileDisabled(true)
	d.reset:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("Reset gold history")
		GameTooltip:AddLine(state.selected and "Erases all the gold history of the selected character (asks first)."
			or "Select a character in the list to reset its history.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	d.reset:SetScript("OnLeave", GameTooltip_Hide)
	panel.detail = d
end

local function RefreshDetail(d, chars, period)
	local selected = state.selected and AM:GetChar(state.selected)
	local shown = selected and { selected } or chars
	d.title:SetText(selected and AM.ColoredName(selected) or "All characters")
	local totals = AM.GoldTotals(shown, period)
	for i, def in ipairs(AM.GOLD_CATEGORIES) do
		d.lines[i].inc:SetText(Plain(totals.inc[def.key], "|cff20ff20"))
		d.lines[i].out:SetText(Plain(totals.out[def.key], "|cffff5050"))
	end
	d:PlaceLines()
	d.total.inc:SetText(Plain(totals.earned, "|cff20ff20"))
	d.total.out:SetText(Plain(totals.spent, "|cffff5050"))
	d.reset:SetEnabled(selected ~= nil)

	local count = BarCount()
	d.chartTitle:SetText(string.format("Result of the last %d %ss", count, Kind()))
	-- The chart ends at the current period, or further back so the one shown is in it
	local last = state.offset > -count and 0 or state.offset
	local bars, periods = d.chart.bars, {}
	for i = 1, count do periods[i] = AM.GoldPeriod(Kind(), last - count + i) end
	local barTotals = AM.GoldTotalsList(shown, periods)
	for i = 1, math.max(count, #bars) do
		local b = bars[i]
		if not b then b = CreateBar(d.chart, i); bars[i] = b end
		b:SetShown(i <= count)
		if i <= count then
			b.offset, b.period, b.totals = last - count + i, periods[i], barTotals[i]
			b.current:SetShown(b.offset == state.offset)
		end
	end
	d.chart.count = count
	if last < 0 then d.chartTitle:SetText(string.format("Result of %d %ss", count, Kind())) end
	-- A small window has room for the categories only
	local fits = d:GetHeight() - d.chartTop >= 45
	d.chart:SetShown(fits)
	d.chartTitle:SetShown(fits)
	LayoutChart(d.chart)
end

-- A click on the tab, outside the characters and the controls, shows all characters again.
-- The game's global mouse event is used because a frame that takes the clicks would keep the
-- window from being dragged there.
local function IsBackgroundClick(panel)
	if not panel:IsMouseOver() then return false end
	if panel.table.header:IsMouseOver() or panel.table.list.scrollBar:IsMouseOver() then return false end
	for _, focus in ipairs(GetMouseFoci()) do
		-- Rows, buttons and chart bars are buttons; anything outside AltMaster's window is on top of it
		if focus:IsObjectType("Button") then return false end
		if focus ~= AM.frame and not DoesAncestryInclude(AM.frame, focus) then return false end
	end
	return true
end

local function WatchBackgroundClicks(panel)
	local watcher = CreateFrame("Frame", nil, panel)
	watcher:SetScript("OnEvent", function(_, _, button)
		if button == "LeftButton" and state.selected and IsBackgroundClick(panel) then
			state.selected = nil
			AM:RefreshUI("gold")
		end
	end)
	panel:HookScript("OnShow", function() watcher:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
	panel:HookScript("OnHide", function() watcher:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
	if panel:IsVisible() then watcher:RegisterEvent("GLOBAL_MOUSE_DOWN") end
end

---------------------------------------------------------------------------
-- Tab
---------------------------------------------------------------------------
local function Create(panel)
	CreatePeriodBar(panel)
	CreateDetail(panel)
	panel.table = AM.CreateTable(panel, {
		id = "gold",
		xOffset = ICON_W,
		rowHeight = AM.CHAR_ROW_HEIGHT,
		columns = COLS,
		tieBreak = function(a, b) return (a.char.name or "") < (b.char.name or "") end,
		initRow = InitRow,
		fillRow = FillRow,
	})
	panel.table.header:SetPoint("TOPLEFT", 0, -30)
	panel.table.header:SetPoint("TOPRIGHT", -(DETAIL_W + 28), -30)
	panel.table.list:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -(DETAIL_W + 28), 38)

	WatchBackgroundClicks(panel)

	panel.total = AM.CreateText(panel, "GameFontHighlight", "LEFT")
	panel.total:SetPoint("BOTTOMLEFT", 4, 20)
	panel.total:SetPoint("RIGHT", panel.detail, "LEFT", -8, 0)
	panel.hint = AM.CreateText(panel, "GameFontDisable", "LEFT")
	panel.hint:SetPoint("BOTTOMLEFT", 2, 0)
end

local function Refresh(panel)
	local period = AM.GoldPeriod(Kind(), state.offset)
	if state.selected and not AM:GetChar(state.selected) then state.selected = nil end
	for key, b in pairs(panel.kinds) do b:SetSelected(key == Kind()) end
	panel.period:SetText(period.label)
	panel.next:SetEnabled(state.offset < 0)
	panel.now:SetShown(state.offset < 0)

	local counted = AM.GoldTransfersCount()
	panel.hint:SetText("Recorded while each character is played. Gold moved between your characters is "
		.. (counted and "included" or "not included") .. " in Earned, Spent and Result (see Settings).")
	for _, col in ipairs(COLS) do
		if col.key == "transfers" then
			col.title = "Transfers between your characters (" .. (counted and "included" or "not included") .. " in the result)"
		end
	end

	local chars, entries = AM:IterateChars(), {}
	for _, c in ipairs(chars) do
		table.insert(entries, { char = c, totals = AM.GoldTotals({ c }, period), balance = AM.GoldBalance(c, period) })
	end
	panel.table:SetData(entries)

	local all = AM.GoldTotals(chars, period)
	panel.total:SetText(string.format("|cffffd100All characters:|r  earned %s   spent %s   result %s",
		Plain(all.earned, "|cff20ff20"), Plain(all.spent, "|cffff5050"), Signed(all.net)))
	RefreshDetail(panel.detail, chars, period)
end

AM:RegisterPanel({ key = "gold", label = "Gold", icon = "Interface\\Icons\\INV_Misc_Coin_01",
	create = Create, refresh = Refresh })
