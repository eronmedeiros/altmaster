-- AltMaster: "Professions" tab
local _, AM = ...

local S = AM.SKILL
local ICON_W = 24
-- Splits the character's professions into the 5 columns
local function Slots(c)
	local slots = {}
	local primaries = {}
	for key, p in pairs(c.profs or {}) do
		if key == S.COOKING then slots[3] = p
		elseif key == S.FIRST_AID then slots[4] = p
		elseif key == S.FISHING then slots[5] = p
		else table.insert(primaries, p) end
	end
	table.sort(primaries, function(a, b) return (a.name or "") < (b.name or "") end)
	slots[1], slots[2] = primaries[1], primaries[2]
	return slots
end

-- Rows are { char = c, slots = Slots(c) }. Profession columns sort by skill.
local function SkillOf(i)
	return function(e)
		local p = e.slots[i]
		return p and (p.rank or 0) or nil
	end
end

local CreateCell -- defined below

local function CellColumn(key, label, width, i)
	return { key = key, label = label, width = width, minWidth = 50, descFirst = true, value = SkillOf(i),
		create = function(row) return CreateCell(row) end,
		layout = function(cell, w)
			cell:SetWidth(math.max(10, w - 4))
			cell.text:SetWidth(math.max(10, w - 26))
		end }
end

local COLS = {
	{ key = "name", label = "Character", width = 130, value = function(e) return e.char.name end,
		-- Name, with the guild and rank underneath, like the Characters tab (UI/Widgets.lua)
		create = AM.CreateNameCell,
		layout = AM.LayoutNameCell },
	{ key = "level", label = "Lvl", width = 34, minWidth = 28, justify = "CENTER", descFirst = true,
		value = function(e) return e.char.level end },
	CellColumn("prof1", "Profession 1", 130, 1),
	CellColumn("prof2", "Profession 2", 130, 2),
	CellColumn("cooking", "Cooking", 120, 3),
	CellColumn("firstAid", "First Aid", 120, 4),
	CellColumn("fishing", "Fishing", 120, 5),
}
local CELL_KEYS = { "prof1", "prof2", "cooking", "firstAid", "fishing" }

local function TieBreak(a, b)
	if (a.char.level or 0) ~= (b.char.level or 0) then return (a.char.level or 0) > (b.char.level or 0) end
	return (a.char.name or "") < (b.char.name or "")
end

---------------------------------------------------------------------------
-- Game profession window
---------------------------------------------------------------------------
-- Logged-in character: the game's own profession window.
-- Any other character: AltMaster's profession window with the recipes saved for it
-- (the server only answers profession links of characters that are online).
function AM:OpenProfession(char, prof)
	if not prof or prof.gathering then return end
	if self:IsCurrent(char) and type(prof.skillLine) == "number" then
		C_TradeSkillUI.OpenTradeSkill(prof.skillLine)
	else
		self:ShowProfessionWindow(char, prof)
	end
end

-- Shift-click: put the profession link in the chat box
function AM:LinkProfession(prof)
	if prof and prof.link then
		ChatEdit_InsertLink(prof.link)
		return true
	end
end

-- The game's profession window must show above AltMaster, and ESC must close it first.
--
-- IMPORTANT: never call SetFrameStrata on the game's ProfessionsFrame. Changing a frame's
-- strata also moves all of its children, and that window has children that rely on their
-- own strata (RankBar = HIGH, search results and crafting log = DIALOG); restoring it
-- afterwards leaves them broken until /reload (also for the K window, which shares the
-- frame). Only AltMaster's own window changes layer here:
--   * while the game's profession window is open, AltMaster drops from HIGH to MEDIUM and
--     is raised to the top of MEDIUM (still above the action bars), then the game's window
--     is raised above it (Raise keeps its children's layers intact);
--   * when it closes, AltMaster goes back to HIGH.

AM:On("TRADE_SKILL_SHOW", function()
	AM.SetClosesOnEscape("AltMasterFrame", false)
	C_Timer.After(0, function()
		local main = AM.frame
		if main then
			main:SetFrameStrata("MEDIUM")
			if main:IsShown() then main:Raise() end
		end
		local f = ProfessionsFrame
		if f and f:IsShown() and not (InCombatLockdown() and f:IsProtected()) then
			f:Raise()
		end
	end)
end)

AM:On("TRADE_SKILL_CLOSE", function()
	C_Timer.After(0, function()
		-- Deferred so the same ESC key press does not also close AltMaster
		AM.SetClosesOnEscape("AltMasterFrame", true)
		if AM.frame then AM.frame:SetFrameStrata("HIGH") end
	end)
end)

---------------------------------------------------------------------------
-- Professions tab
---------------------------------------------------------------------------
local function CellTooltip(cell)
	local p = cell.prof
	if not p then return end
	GameTooltip:SetOwner(cell, "ANCHOR_RIGHT")
	GameTooltip:AddLine(p.name)
	GameTooltip:AddDoubleLine("Skill", string.format("%d / %d", p.rank or 0, p.maxRank or 0), 1, 0.82, 0, 1, 1, 1)
	if p.gathering then
		GameTooltip:AddLine("Gathering profession", 0.6, 0.6, 0.6)
	else
		if p.recipes then
			GameTooltip:AddDoubleLine("Known recipes", #p.recipes, 1, 0.82, 0, 1, 1, 1)
			GameTooltip:AddDoubleLine("Updated", AM.FormatAgo(p.recipesScanned), 1, 0.82, 0, 0.7, 0.7, 0.7)
		end
		GameTooltip:AddLine(" ")
		if p.recipes or AM:IsCurrent(cell.char) then
			GameTooltip:AddLine("Click: open the profession window.", 0.2, 1, 0.2)
		else
			GameTooltip:AddLine("Recipes not recorded yet: log in with this", 1, 0.5, 0.25)
			GameTooltip:AddLine("character and open this profession once.", 1, 0.5, 0.25)
		end
		if p.link then
			GameTooltip:AddLine("Shift-click: link in chat.", 0.6, 0.6, 0.6)
		end
	end
	GameTooltip:Show()
end

function CreateCell(row)
	local cell = CreateFrame("Button", nil, row)
	cell:SetSize(100, AM.CHAR_ROW_HEIGHT - 4)
	cell.icon = cell:CreateTexture(nil, "ARTWORK")
	cell.icon:SetSize(16, 16)
	cell.icon:SetPoint("LEFT", 2, 0)
	cell.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	cell.text = AM.CreateText(cell, "GameFontHighlightSmall", "LEFT", 80)
	cell.text:SetPoint("LEFT", cell.icon, "RIGHT", 4, 0)
	local hl = cell:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	cell:SetScript("OnEnter", CellTooltip)
	cell:SetScript("OnLeave", GameTooltip_Hide)
	cell:SetScript("OnClick", function(self)
		if not self.prof or self.prof.gathering then return end
		if IsShiftKeyDown() and AM:LinkProfession(self.prof) then return end
		AM:OpenProfession(self.char, self.prof)
	end)
	return cell
end

local function InitRow(row)
	row.classIcon = row:CreateTexture(nil, "ARTWORK")
	row.classIcon:SetSize(18, 18)
	row.classIcon:SetPoint("LEFT", 3, 0)
end

local function FillRow(row, entry)
	local c, slots = entry.char, entry.slots
	AM.SetClassIcon(row.classIcon, c.class)
	AM.FillNameCell(row.cells.name, c)
	row.cells.level:SetText(c.level or "?")
	for i, key in ipairs(CELL_KEYS) do
		local cell = row.cells[key]
		local p = slots[i]
		cell.prof, cell.char = p, c
		if p then
			cell.icon:SetTexture(p.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			cell.icon:Show()
			local maxed = p.maxRank and p.rank and p.rank >= p.maxRank
			local rankText = string.format("%s%d|r|cff808080/%d|r", maxed and "|cff20ff20" or "|cffffffff", p.rank or 0, p.maxRank or 0)
			local label = (i <= 2) and (p.name .. " ") or ""
			local mark = (not p.gathering and not p.recipes) and " |cffff8040*|r" or ""
			cell.text:SetText(label .. rankText .. mark)
			cell:Enable()
		else
			cell.icon:Hide()
			cell.text:SetText("|cff505050-|r")
			cell:Disable()
		end
	end
end

local function Create(panel)
	panel.table = AM.CreateTable(panel, {
		id = "professions",
		xOffset = ICON_W,
		columns = COLS,
		defaultSort = { key = "level", desc = true },
		rowHeight = AM.CHAR_ROW_HEIGHT, -- same height as the Characters tab (name, then guild and rank)
		tieBreak = TieBreak,
		initRow = InitRow,
		fillRow = FillRow,
	})
	panel.table.header:SetPoint("TOPLEFT", 0, 0)
	panel.table.header:SetPoint("TOPRIGHT", -20, 0)
	panel.table.list:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -20, 16)

	local hint = AM.CreateText(panel, "GameFontDisableSmall", "LEFT")
	hint:SetPoint("BOTTOMLEFT", 2, 0)
	hint:SetText("Click a crafting profession to open its window.  |cffff8040*|r = recipes not recorded yet.  Click a column title to sort, drag its edge to resize.")
end

local function Refresh(panel)
	local entries = {}
	for _, c in ipairs(AM:IterateChars()) do
		table.insert(entries, { char = c, slots = Slots(c) })
	end
	panel.table:SetData(entries)
end

AM:RegisterPanel({ key = "professions", label = "Professions", create = Create, refresh = Refresh })
