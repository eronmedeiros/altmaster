-- AltMaster: "Rest & Buffs" tab: what each character has going for it right now. Experience and
-- rested XP, one column per world buff, and the icons of its other buffs.
local _, AM = ...

local ICON_W = 29
local ROW_H = AM.CHAR_ROW_HEIGHT
local BUFF_SIZE, BUFF_GAP = 20, 3

local owned = {}        -- [world buff key] = true when some character has it
local leveling = true   -- false when every character is at the maximum level

local function Option(key)
	return AltMasterDB.settings.characterColumns[key] ~= false
end

local function ShowXP() return leveling and Option("experience") end

local function RestTime(e)
	local r = e.rest
	if r.maxLevel or r.noData then return nil end
	return r.timeToFull
end

---------------------------------------------------------------------------
-- Cells
---------------------------------------------------------------------------
local function AddBuffLine(b)
	local name = "|T" .. (b.icon or 134400) .. ":16:16:0:0:64:64:5:59:5:59|t " .. b.name .. (b.count and (" (" .. b.count .. ")") or "")
	GameTooltip:AddDoubleLine(name, b.left and AM.BuffTimeText(b.left) or "|cff808080no time limit|r", 1, 1, 1, 1, 1, 1)
end

local function AddFooter(c)
	GameTooltip:AddLine(" ")
	if AM:IsCurrent(c) then
		GameTooltip:AddLine("Online now", 0.2, 1, 0.2)
	else
		GameTooltip:AddLine("Time left when it logged out: it stands still until the next login.", 0.6, 0.6, 0.6, true)
	end
	GameTooltip:AddLine("Click: every buff of this character", 0.5, 0.5, 0.5)
end

local function OpenBuffs(self) AM:ShowCharacterWindow(self.char, "buffs") end

local function CreateCell(row)
	local b = CreateFrame("Button", nil, row)
	b:SetHeight(ROW_H - 4)
	b.text = AM.CreateText(b, "GameFontHighlight", "CENTER")
	b.text:SetPoint("LEFT")
	b.text:SetPoint("RIGHT")
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	b:SetScript("OnClick", OpenBuffs)
	b:SetScript("OnLeave", GameTooltip_Hide)
	return b
end

local function LayoutCell(cell, width)
	cell:SetWidth(math.max(10, width - 6))
	if cell.Arrange then cell:Arrange() end
end

-- One world buff: the time left, the shortest one when the column groups several
local function CreateWorldCell(row, def)
	local b = CreateCell(row)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(def.label)
		if not self.recorded then
			GameTooltip:AddLine("Not recorded yet: log in once with this character.", 0.7, 0.7, 0.7, true)
		elseif #self.buffs == 0 then
			GameTooltip:AddLine("This character does not have it.", 0.7, 0.7, 0.7)
		else
			for _, buff in ipairs(self.buffs) do AddBuffLine(buff) end
		end
		AddFooter(self.char)
		GameTooltip:Show()
	end)
	AM.KeepRowHighlight(row, b)
	return b
end

-- The other buffs: as many icons as fit, then "+N"
local function CreateOtherCell(row)
	local b = CreateCell(row)
	b.text:SetJustifyH("LEFT")
	b.icons, b.buffs = {}, {}
	function b:Arrange()
		local n = #self.buffs
		local step = BUFF_SIZE + BUFF_GAP
		local fit = math.floor((self:GetWidth() + BUFF_GAP) / step)
		if fit < n then fit = math.max(0, math.floor((self:GetWidth() - 28 + BUFF_GAP) / step)) end -- room for "+N"
		local shown = math.min(n, fit)
		for i = 1, math.max(shown, #self.icons) do
			local icon = self.icons[i]
			if i <= shown then
				if not icon then
					icon = self:CreateTexture(nil, "ARTWORK")
					icon:SetSize(BUFF_SIZE, BUFF_SIZE)
					icon:SetPoint("LEFT", (i - 1) * step, 0)
					icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
					self.icons[i] = icon
				end
				icon:SetTexture(self.buffs[i].icon or 134400)
				icon:Show()
			else
				icon:Hide()
			end
		end
		self.text:SetPoint("LEFT", shown * step, 0)
		if not self.recorded then
			self.text:SetText("|cff808080Not recorded yet|r")
		elseif n == 0 then
			self.text:SetText("|cff808080-|r")
		else
			self.text:SetText(n > shown and ("+" .. (n - shown)) or "")
		end
	end
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Other buffs")
		if not self.recorded then
			GameTooltip:AddLine("Not recorded yet: log in once with this character.", 0.7, 0.7, 0.7, true)
		elseif #self.buffs == 0 then
			GameTooltip:AddLine("No other buffs.", 0.7, 0.7, 0.7)
		else
			for _, buff in ipairs(self.buffs) do AddBuffLine(buff) end
		end
		AddFooter(self.char)
		GameTooltip:Show()
	end)
	AM.KeepRowHighlight(row, b)
	return b
end

---------------------------------------------------------------------------
-- Columns
---------------------------------------------------------------------------
local COLS = {
	{ key = "name", label = "Character", width = 135, value = function(e) return e.char.name end,
		create = AM.CreateNameCell,
		layout = AM.LayoutNameCell, measure = AM.MeasureNameCell },
	{ key = "level", label = "Lvl", width = 34, minWidth = 28, justify = "CENTER", descFirst = true,
		value = function(e) return e.char.level end },
	{ key = "xp", label = "Experience", shown = ShowXP, width = 105, minWidth = 50, descFirst = true,
		value = function(e)
			local c = e.char
			if e.rest.maxLevel then return math.huge end
			if not c.xpMax or c.xpMax <= 0 then return nil end
			return (c.level or 0) + (c.xp or 0) / c.xpMax
		end,
		create = function(row) return AM.CreateXPBar(row, 100, 16) end,
		layout = function(bar, width) bar:SetWidth(math.max(20, width - 10)) end,
		measure = function() return 95 end }, -- a bar: its text always fits
	{ key = "rested", label = "Rested", shown = ShowXP, width = 90, justify = "CENTER", descFirst = true,
		value = function(e)
			if e.rest.maxLevel or e.rest.noData then return nil end
			return e.rest.levelPct
		end },
	{ key = "fullIn", label = "Full in", shown = ShowXP, width = 85, justify = "CENTER", value = RestTime },
}

for _, def in ipairs(AM.WORLD_BUFFS) do
	table.insert(COLS, { key = def.key, label = "", title = def.label, icon = def.icon, width = 58, minWidth = 40,
		justify = "CENTER", descFirst = true,
		shown = function() return owned[def.key] and Option("worldBuffs") end,
		value = function(e) return e.world[def.key] and e.world[def.key].left end,
		create = function(row) return CreateWorldCell(row, def) end,
		layout = LayoutCell })
end

table.insert(COLS, { key = "otherBuffs", label = "Other buffs", width = 170, minWidth = 60, descFirst = true,
	shown = function() return Option("otherBuffs") end,
	value = function(e) return e.recorded and #e.others or nil end,
	create = CreateOtherCell,
	-- Every icon up to 8; the cell shows more when there is room, or "+N"
	measure = function(cell)
		if not cell.recorded then return cell.text:GetUnboundedStringWidth() end
		return math.min(#cell.buffs, 8) * (BUFF_SIZE + BUFF_GAP) + (#cell.buffs > 8 and 28 or 0)
	end,
	layout = LayoutCell })

-- Equal values: closest to fully rested first, then level, then name
local function TieBreak(a, b)
	local ta, tb = RestTime(a) or math.huge, RestTime(b) or math.huge
	if ta ~= tb then return ta < tb end
	if (a.char.level or 0) ~= (b.char.level or 0) then return (a.char.level or 0) > (b.char.level or 0) end
	return (a.char.name or "") < (b.char.name or "")
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function ShowTooltip(row)
	local c = row.char
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:AddLine(AM.ColoredName(c))
	GameTooltip:AddLine(string.format("Level %d %s %s", c.level or 0, c.race or "", c.className or ""), 1, 1, 1)
	GameTooltip:AddLine(" ")
	AM.AddRestLines(c, row.rest) -- UI/Characters.lua
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Click: every buff of this character", 0.5, 0.5, 0.5)
	GameTooltip:Show()
end

local function InitRow(row)
	row.classIcon = row:CreateTexture(nil, "ARTWORK")
	row.classIcon:SetSize(AM.CHAR_ICON_SIZE, AM.CHAR_ICON_SIZE)
	row.classIcon:SetPoint("LEFT", 3, 0)
	row:SetScript("OnEnter", ShowTooltip)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function(self, button)
		if button == "LeftButton" then OpenBuffs(self) end
	end)
end

local function FillRow(row, entry)
	local c, r = entry.char, entry.rest
	row.char, row.rest = c, r
	local cells = row.cells
	AM.SetCharIcon(row.classIcon, c)
	AM.FillNameCell(cells.name, c)
	cells.level:SetText(c.level or "?")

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

	for _, def in ipairs(AM.WORLD_BUFFS) do
		local cell, world = cells[def.key], entry.world[def.key]
		cell.char, cell.recorded, cell.buffs = c, entry.recorded, world and world.list or {}
		if not entry.recorded then
			cell.text:SetText("|cff808080?|r")
		elseif world then
			cell.text:SetText(AM.BuffTimeText(world.left))
		else
			cell.text:SetText("|cff808080-|r")
		end
	end
	local other = cells.otherBuffs
	other.char, other.recorded, other.buffs = c, entry.recorded, entry.others
	other:Arrange()
end

---------------------------------------------------------------------------
-- Tab
---------------------------------------------------------------------------
local function Create(panel)
	panel.table = AM.CreateTable(panel, {
		id = "rest",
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

	panel.hint = AM.CreateText(panel, "GameFontDisable", "LEFT")
	panel.hint:SetPoint("BOTTOMLEFT", 2, 0)
	panel.hint:SetPoint("BOTTOMRIGHT", -20, 0)
end

local function Refresh(panel)
	wipe(owned)
	leveling = false
	local entries = {}
	for _, c in ipairs(AM:IterateChars()) do
		local buffs = AM.CharBuffs(c)
		local entry = { char = c, rest = AM:GetRestInfo(c), recorded = buffs ~= nil, world = {}, others = {} }
		if not entry.rest.maxLevel then leveling = true end
		for _, b in ipairs(buffs or {}) do
			if b.world then
				owned[b.world] = true
				local world = entry.world[b.world]
				if not world then world = { list = {} }; entry.world[b.world] = world end
				table.insert(world.list, b)
				if b.left and (not world.left or b.left < world.left) then world.left = b.left end
			else
				table.insert(entry.others, b)
			end
		end
		table.insert(entries, entry)
	end
	panel.table:SetIconTitles(false, next(owned) and Option("worldBuffs") and 28 or 20)
	panel.table:SetData(entries)
	panel.hint:SetText((next(owned) or not Option("worldBuffs"))
		and "Buff times stand still while a character is logged out. Orange = outside a rested area (4x slower). Click a character for all its buffs."
		or "No character has a world buff: each one gets its own column here. Orange = outside a rested area (4x slower).")
end

AM:RegisterPanel({ key = "rest", label = "Rest & Buffs", icon = function() return C_Spell.GetSpellTexture(AltMasterDB.settings.restIcon) or "Interface\\Icons\\Spell_Holy_WordFortitude" end,
	create = Create, refresh = Refresh })
