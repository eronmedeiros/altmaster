-- AltMaster: "Professions" tab: one column per profession with the skill of each character, and a
-- search for what the characters can craft
local _, AM = ...

local S = AM.SKILL
local ICON_W = 29
local SEARCH_H = 28 -- space of the search box, above the table

-- The columns, by group; each group is sorted by name. optional: shown only when a character has it
local GROUPS = {
	{ -- crafting
		{ id = S.ALCHEMY, label = "Alchemy", icon = "Trade_Alchemy" },
		{ id = S.BLACKSMITHING, label = "Blacksmithing", icon = "Trade_BlackSmithing" },
		{ id = S.ENCHANTING, label = "Enchanting", icon = "Trade_Engraving" },
		{ id = S.ENGINEERING, label = "Engineering", icon = "Trade_Engineering" },
		{ id = S.INSCRIPTION, label = "Inscription", icon = "INV_Inscription_Tradeskill01", optional = true },
		{ id = S.JEWELCRAFTING, label = "Jewelcrafting", icon = "INV_Misc_Gem_01", optional = true },
		{ id = S.LEATHERWORKING, label = "Leatherworking", icon = "Trade_LeatherWorking" },
		{ id = S.TAILORING, label = "Tailoring", icon = "Trade_Tailoring" },
	},
	{ -- gathering
		{ id = S.HERBALISM, label = "Herbalism", icon = "Trade_Herbalism" },
		{ id = S.MINING, label = "Mining", icon = "Trade_Mining" },
		{ id = S.SKINNING, label = "Skinning", icon = "INV_Misc_Pelt_Wolf_01" },
	},
	{ -- secondary
		{ id = S.COOKING, label = "Cooking", icon = "INV_Misc_Food_15" },
		{ id = S.FIRST_AID, label = "First Aid", icon = "Spell_Holy_SealOfSacrifice" },
		{ id = S.FISHING, label = "Fishing", icon = "Trade_Fishing" },
	},
}

-- Icon of the Overview tab in the game's profession window
AM.PROFESSIONS_ICON = "Interface\\ICONS\\INV_SideTab_Professions_c60"

local PROFESSIONS = {} -- the ones above in column order, each with its column's key
local owned = {}       -- [skill line] = true when some character has the profession

local function FindProf(c, id)
	return c.profs and c.profs[id]
end

local CreateCell -- defined below

local function ProfessionColumn(def)
	return { key = def.key, label = def.label, icon = "Interface\\Icons\\" .. def.icon, width = 72, minWidth = 40,
		justify = "CENTER", descFirst = true,
		shown = def.optional and function() return owned[def.id] end or nil,
		value = function(e)
			local p = FindProf(e.char, def.id)
			return p and (p.rank or 0) or nil
		end,
		create = function(row) return CreateCell(row) end,
		layout = function(cell, w) cell:SetWidth(math.max(10, w - 6)) end }
end

local COLS = {
	{ key = "name", label = "Character", width = 130, value = function(e) return e.char.name end,
		-- Name, with the guild and rank underneath, like the Characters tab (UI/Widgets.lua)
		create = AM.CreateNameCell,
		layout = AM.LayoutNameCell },
	{ key = "level", label = "Lvl", width = 34, minWidth = 28, justify = "CENTER", descFirst = true,
		value = function(e) return e.char.level end },
}

for _, group in ipairs(GROUPS) do
	table.sort(group, function(a, b) return a.label < b.label end)
	for _, def in ipairs(group) do
		def.key = "skill" .. def.id
		table.insert(PROFESSIONS, def)
		table.insert(COLS, ProfessionColumn(def))
	end
end

-- The icons to choose from for this tab (Core/Options.lua): { { id = skill line, label=, icon= }, ... }
function AM.ProfessionIcons()
	local list = {}
	for _, def in ipairs(PROFESSIONS) do
		if not def.optional then
			table.insert(list, { id = def.id, label = def.label, icon = "Interface\\Icons\\" .. def.icon })
		end
	end
	return list
end

local function TabIcon()
	local id = AltMasterDB.settings.professionsIcon
	for _, def in ipairs(AM.ProfessionIcons()) do
		if def.id == id then return def.icon end
	end
	return AM.PROFESSIONS_ICON
end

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
	if not AM.HasProfessionWindow(prof) then return end
	if self:IsCurrent(char) and type(prof.skillLine) == "number" then
		C_TradeSkillUI.OpenTradeSkill(prof.skillLine)
	else
		self:ShowProfessionWindow(char, prof)
	end
end

-- Same, on one recipe
function AM:OpenRecipe(char, prof, recipeID)
	if self:IsCurrent(char) and C_TradeSkillUI.OpenRecipe then
		-- The game's window has to be loaded to answer the event that selects the recipe
		C_AddOns.LoadAddOn("Blizzard_Professions")
		C_TradeSkillUI.OpenRecipe(recipeID)
	else
		self:ShowProfessionWindow(char, prof, recipeID)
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
		AM.SetGameWindowAbove("profession", true)
		local main = AM.frame
		if main and main:IsShown() then main:Raise() end
		local f = ProfessionsFrame
		if f and f:IsShown() and not (InCombatLockdown() and f:IsProtected()) then
			f:Raise()
		end
	end)
end)

AM:On("TRADE_SKILL_CLOSE", function()
	C_Timer.After(0, function()
		-- Deferred so the same ESC key press does not also close AltMaster
		AM.SetGameWindowAbove("profession", false)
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
	if AM.HasProfessionWindow(p) then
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
	end
	GameTooltip:Show()
end

function CreateCell(row)
	local cell = CreateFrame("Button", nil, row)
	cell:SetSize(100, AM.CHAR_ROW_HEIGHT - 4)
	cell.text = AM.CreateText(cell, "GameFontHighlight", "CENTER")
	cell.text:SetPoint("LEFT")
	cell.text:SetPoint("RIGHT")
	local hl = cell:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	-- The row stays highlighted under the cell's own light
	cell:SetScript("OnEnter", function(self)
		row.cellHover:Show()
		CellTooltip(self)
	end)
	cell:SetScript("OnLeave", function()
		row.cellHover:Hide()
		GameTooltip_Hide()
	end)
	cell:SetScript("OnClick", function(self)
		AM:OpenProfession(self.char, self.prof)
	end)
	return cell
end

local function InitRow(row)
	row.classIcon = row:CreateTexture(nil, "ARTWORK")
	row.classIcon:SetSize(AM.CHAR_ICON_SIZE, AM.CHAR_ICON_SIZE)
	row.classIcon:SetPoint("LEFT", 3, 0)
	-- The game turns the row's highlight off while the mouse is over a cell, which is a button of its
	-- own: this copy of it (AM.CreateScrollList) is shown meanwhile
	row.cellHover = row:CreateTexture(nil, "OVERLAY", nil, 7)
	row.cellHover:SetAllPoints()
	row.cellHover:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
	row.cellHover:SetBlendMode("ADD")
	row.cellHover:SetAlpha(0.5)
	row.cellHover:Hide()
end

local function FillRow(row, entry)
	local c = entry.char
	AM.SetCharIcon(row.classIcon, c)
	AM.FillNameCell(row.cells.name, c)
	row.cells.level:SetText(c.level or "?")
	for _, def in ipairs(PROFESSIONS) do
		local cell = row.cells[def.key]
		local p = FindProf(c, def.id)
		cell.prof, cell.char = p, c
		if p then
			local maxed = p.maxRank and p.rank and p.rank >= p.maxRank
			local mark = (AM.HasProfessionWindow(p) and not p.recipes) and "|cffff8040*|r" or ""
			cell.text:SetText(string.format("%s%d|r|cff808080/%d|r%s", maxed and "|cff20ff20" or "|cffffffff", p.rank or 0, p.maxRank or 0, mark))
		else
			cell.text:SetText("")
		end
		-- An empty cell lets the mouse through, so the row under it is highlighted
		cell:EnableMouse(p ~= nil)
	end
end

---------------------------------------------------------------------------
-- Search: what the characters can craft
---------------------------------------------------------------------------
local RESULT_H = 26
local search = ""

-- One result per character and recipe whose item or recipe name has the text
local function FindRecipes(text)
	local results = {}
	for _, c in ipairs(AM:IterateChars()) do
		for _, p in pairs(c.profs or {}) do
			for _, r in ipairs(p.recipes or {}) do
				local item = AM.ItemNameFromLink(r.itemLink) or r.name or "?"
				if item:lower():find(text, 1, true) or (r.name and r.name:lower():find(text, 1, true)) then
					table.insert(results, { char = c, prof = p, recipe = r, name = item })
				end
			end
		end
	end
	table.sort(results, function(a, b)
		if a.name ~= b.name then return a.name < b.name end
		if a.char.name ~= b.char.name then return (a.char.name or "") < (b.char.name or "") end
		return a.recipe.id < b.recipe.id
	end)
	return results
end

local function ResultLink(recipe)
	return recipe.itemLink or C_Spell.GetSpellLink(recipe.id)
end

local function InitResult(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(20, 20)
	row.icon:SetPoint("LEFT", 3, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.name = AM.CreateText(row, "GameFontHighlight", "LEFT", 320)
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.classIcon = row:CreateTexture(nil, "ARTWORK")
	row.classIcon:SetSize(AM.CHAR_ICON_SIZE, AM.CHAR_ICON_SIZE)
	row.classIcon:SetPoint("LEFT", row.name, "RIGHT", 10, 0)
	row.char = AM.CreateText(row, "GameFontHighlight", "LEFT", 150)
	row.char:SetPoint("LEFT", row.classIcon, "RIGHT", 5, 0)
	row.profIcon = row:CreateTexture(nil, "ARTWORK")
	row.profIcon:SetSize(16, 16)
	row.profIcon:SetPoint("LEFT", row.char, "RIGHT", 10, 0)
	row.profIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.prof = AM.CreateText(row, "GameFontDisable", "LEFT")
	row.prof:SetPoint("LEFT", row.profIcon, "RIGHT", 5, 0)
	row.prof:SetPoint("RIGHT", -6, 0)
	row:SetScript("OnEnter", function(self)
		local link = ResultLink(self.data.recipe)
		GameTooltip:SetOwner(self, "ANCHOR_CURSOR_RIGHT")
		if link then GameTooltip:SetHyperlink(link) else GameTooltip:AddLine(self.data.name) end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Click: open this recipe in " .. (self.data.char.name or "?") .. "'s profession window", 0.2, 1, 0.2, true)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function(self, button)
		if button ~= "LeftButton" then return end
		local d = self.data
		if IsModifiedClick() then
			local link = ResultLink(d.recipe)
			if link then HandleModifiedItemClick(link) end
			return
		end
		AM:OpenRecipe(d.char, d.prof, d.recipe.id)
	end)
end

local function FillResult(row, d)
	row.data = d
	local _, _, quality, icon = AM.ItemInfo(d.recipe.itemID)
	local color = quality and ITEM_QUALITY_COLORS[quality]
	row.icon:SetTexture(d.recipe.icon or icon or "Interface\\Icons\\INV_Misc_QuestionMark")
	row.name:SetText(color and (color.hex .. d.name .. "|r") or d.name)
	AM.SetCharIcon(row.classIcon, d.char)
	row.char:SetText(AM.ColoredName(d.char))
	row.profIcon:SetTexture(d.prof.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
	row.prof:SetText(string.format("%s %d", d.prof.name or "?", d.prof.rank or 0))
end

---------------------------------------------------------------------------
-- Tab
---------------------------------------------------------------------------
local function Create(panel)
	local box = AM.CreatePanelSearchBox(panel, function(text)
		text = text:lower():match("^%s*(.-)%s*$")
		if text == search then return end
		search = text
		AM:RefreshUI("professions")
	end)
	if box.Instructions then box.Instructions:SetText("Search craftable items") end
	panel.info = AM.CreateText(panel, "GameFontNormal", "LEFT")
	panel.info:SetPoint("TOPLEFT", 4, -6)
	panel.info:SetPoint("RIGHT", box, "LEFT", -12, 0)

	panel.table = AM.CreateTable(panel, {
		id = "professions",
		xOffset = ICON_W,
		columns = COLS,
		rowHeight = AM.CHAR_ROW_HEIGHT, -- same height as the Characters tab (name, then guild and rank)
		tieBreak = TieBreak,
		initRow = InitRow,
		fillRow = FillRow,
	})
	panel.table.header:SetPoint("TOPLEFT", 0, -SEARCH_H)
	panel.table.header:SetPoint("TOPRIGHT", -20, -SEARCH_H)
	panel.table.list:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -20, 18)

	panel.results = AM.CreateScrollList(panel, RESULT_H, InitResult, FillResult)
	panel.results:SetPoint("TOPLEFT", 0, -SEARCH_H)
	panel.results:SetPoint("BOTTOMRIGHT", -20, 18)

	panel.empty = AM.CreateText(panel, "GameFontDisable", "CENTER", 500)
	panel.empty:SetWordWrap(true)
	panel.empty:SetPoint("CENTER")
	panel.empty:SetText("No character can craft this.\nRecipes are recorded when each character opens its profession window (|cffff8040*|r in the table = not recorded yet).")

	panel.hint = AM.CreateText(panel, "GameFontDisable", "LEFT")
	panel.hint:SetPoint("BOTTOMLEFT", 2, 0)
end

local function Refresh(panel)
	local searching = search ~= ""
	panel.table.header:SetShown(not searching)
	panel.table.list:SetShown(not searching)
	panel.results:SetShown(searching)

	if searching then
		local results = FindRecipes(search)
		panel.results:SetList(results)
		panel.info:SetText(#results == 1 and "1 result" or #results .. " results")
		panel.empty:SetShown(#results == 0)
		panel.hint:SetText("Click a result to open the recipe in that character's profession window. Shift-click links it in chat.")
		return
	end

	panel.info:SetText("")
	panel.empty:Hide()
	panel.hint:SetText("Click a profession to open its window.  |cffff8040*|r = recipes not recorded yet.  Click a column title to sort, drag its edge to resize.")
	-- Icons only, or with the name under them (option)
	local names = AltMasterDB.settings.professionNames and true or false
	panel.table:SetIconTitles(names, names and 42 or 28)
	wipe(owned)
	local entries = {}
	for _, c in ipairs(AM:IterateChars()) do
		table.insert(entries, { char = c })
		for _, def in ipairs(PROFESSIONS) do
			local p = FindProf(c, def.id)
			if p then
				owned[def.id] = true
				if p.icon then panel.table:SetColumnIcon(def.key, p.icon) end -- the game's own icon
			end
		end
	end
	panel.table:SetData(entries)
end

AM:RegisterPanel({ key = "professions", label = "Professions", icon = TabIcon,
	create = Create, refresh = Refresh })
