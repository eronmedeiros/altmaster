-- AltMaster: extra item tooltip information
--   * Every item: each alt that owns it (bags, bank, mail, auctions) and each guild bank
--     that holds it. Alts that do not own the item are not listed.
--   * Recipes/patterns/plans/etc.: each alt that has the matching profession,
--     and whether they already know it or can still learn it.
--   * Class books and the Mages' untranslated scrolls: the same, for each alt of that class.
local _, AM = ...

local RECIPE_CLASS = Enum.ItemClass.Recipe

-- Secret values (e.g. unit tooltips in some situations) raise an error when addon code uses them
local function IsSecret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- tooltip -> the item data whose owner list can be expanded with Shift. Kept here and not in a
-- field of the tooltip, to not taint it; compared with the data on display, so it cannot go stale.
local collapsible = {}

---------------------------------------------------------------------------
-- Item index: itemID -> { [guid] = { char=, bags=n, bank=n, mail=n, ah=n } }
---------------------------------------------------------------------------
local itemIndex
local guildIndex -- itemID -> { [guildKey] = { guild=, n= } }

function AM:InvalidateItemIndex()
	itemIndex = nil
	guildIndex = nil
end

function AM:GetGuildItemCounts(itemID)
	if not guildIndex then
		guildIndex = {}
		for key, g in pairs(AltMasterDB.guilds) do
			for _, t in pairs(g.tabs or {}) do
				for _, it in ipairs(t.items or {}) do
					if it.id then
						local per = guildIndex[it.id]
						if not per then per = {}; guildIndex[it.id] = per end
						local e = per[key]
						if not e then e = { guild = g, n = 0 }; per[key] = e end
						e.n = e.n + (it.n or 1)
					end
				end
			end
		end
	end
	return guildIndex[itemID]
end

function AM:GetItemOwners(itemID)
	if not itemIndex then
		itemIndex = {}
		for guid, c in pairs(AltMasterDB.chars) do
			local function Count(list, field)
				for _, it in ipairs(list or {}) do
					if it.id then
						local owners = itemIndex[it.id]
						if not owners then owners = {}; itemIndex[it.id] = owners end
						local o = owners[guid]
						if not o then o = { char = c, bags = 0, bank = 0, mail = 0, ah = 0 }; owners[guid] = o end
						o[field] = o[field] + (it.n or 1)
					end
				end
			end
			Count(c.bags, "bags")
			Count(c.bank, "bank")
			Count(c.mail, "mail")
			Count(c.auctions, "ah")
		end
	end
	return itemIndex[itemID]
end

---------------------------------------------------------------------------
-- Recipe index: per character and profession, known recipe/item names, recipe IDs and created item IDs
---------------------------------------------------------------------------
local recipeIndex = {}

function AM:InvalidateRecipeIndex()
	recipeIndex = {}
end

local function KnownSet(char, prof)
	local key = char.guid .. ":" .. tostring(prof.skillLine)
	local set = recipeIndex[key]
	if not set then
		set = { names = {}, ids = {}, items = {} }
		for _, r in ipairs(prof.recipes or {}) do
			if r.id then set.ids[r.id] = true end
			if r.name then set.names[r.name:lower()] = true end
			local itemName = AM.ItemNameFromLink(r.itemLink)
			if itemName then set.names[itemName:lower()] = true end
			if r.itemID then set.items[r.itemID] = true end
		end
		recipeIndex[key] = set
	end
	return set
end

-- "Recipe: Elixir of Fortitude" -> "elixir of fortitude"
local function TaughtName(recipeItemName)
	if not recipeItemName then return nil end
	return (recipeItemName:match("^[^:]+:%s*(.+)$") or recipeItemName):lower()
end

-- Whether the character already has everything the recipe item teaches
local function KnowsRecipeItem(char, prof, itemID, taught)
	local set = KnownSet(char, prof)
	local spells = AM.RECIPE_SPELLS[itemID]
	if not spells then return taught ~= nil and set.names[taught] == true end
	for _, spellID in ipairs(spells) do
		if not set.ids[spellID] then return false end
	end
	return true
end

-- Builds a Lua pattern from ITEM_MIN_SKILL ("Requires %s (%d)"), handling positional args
local requiresPattern
local function RequiresPattern()
	if requiresPattern == nil then
		local fmt = ITEM_MIN_SKILL or "Requires %s (%d)"
		local p = fmt:gsub("%%%d%$", "%%")   -- "%1$s" -> "%s"
		p = p:gsub("([%(%)%.%[%]%+%-%*%?%^%$])", "%%%1")
		p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
		requiresPattern = "^" .. p .. "$"
	end
	return requiresPattern
end

local function RequiredSkill(lines)
	local pattern = RequiresPattern()
	for _, text in ipairs(lines) do
		local _, rank = text:match(pattern)
		if rank then return tonumber(rank) end
	end
end

local function ProfessionName(skillLine, subClassID)
	for _, c in pairs(AltMasterDB.chars) do
		local p = c.profs and c.profs[skillLine]
		if p and p.name then return p.name end
	end
	local name = C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName and C_TradeSkillUI.GetTradeSkillDisplayName(skillLine)
	if name and name ~= "" then return name end
	return C_Item.GetItemSubClassInfo(RECIPE_CLASS, subClassID) or "?"
end

local KNOWN = "|cff20ff20Known|r"
local CAN_LEARN = "|cffffff00Can learn|r"
local NOT_SCANNED = "|cff999999not scanned (log in)|r"

local function AddHeader(tooltip, title)
	tooltip:AddLine(" ")
	tooltip:AddLine("|cff33ff99AltMaster|r — " .. title)
end

-- rows: { name=, rank=, status= }, highest rank first
local function AddRows(tooltip, rows, emptyText)
	if #rows == 0 then
		tooltip:AddLine(emptyText, 0.6, 0.6, 0.6)
		return
	end
	table.sort(rows, function(a, b) return a.rank > b.rank end)
	for _, r in ipairs(rows) do
		tooltip:AddDoubleLine(r.name .. " |cff808080(" .. r.rank .. ")|r", r.status)
	end
end

local function ClassName(classFile)
	return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[classFile] or classFile
end

-- Book that teaches a class spell: each alt of the class, with its level
local function AddClassBookInfo(tooltip, itemID)
	local book = AM.CLASS_BOOKS[itemID]
	if not book then return false end
	local minLevel = select(5, C_Item.GetItemInfo(itemID)) or 0
	local rows = {}
	for _, c in pairs(AltMasterDB.chars) do
		if c.class == book.class then
			local level = c.level or 0
			local status
			if c.taught and c.taught.spells[book.spell] then
				status = KNOWN
			elseif level < minLevel then
				status = string.format("|cffff8040Can learn at level %d|r", minLevel)
			elseif not c.taught then
				status = NOT_SCANNED
			else
				status = CAN_LEARN
			end
			table.insert(rows, { name = AM.ColoredName(c), status = status, rank = level })
		end
	end
	AddHeader(tooltip, ClassName(book.class))
	AddRows(tooltip, rows, "No alt of this class.")
	return true
end

-- Untranslated scroll: each Mage, with its Comprehension skill (0 = not learned)
local function AddScrollInfo(tooltip, itemID)
	local required = AM.COMPREHENSION_SCROLLS[itemID]
	if not required then return false end
	local rows, title = {}, nil
	for _, c in pairs(AltMasterDB.chars) do
		if c.class == "MAGE" then
			local rank = 0
			for _, s in ipairs(c.skills and c.skills.rows or {}) do
				if s.id == AM.COMPREHENSION and not s.header then
					rank, title = s.rank or 0, s.name
				end
			end
			local status
			if not c.skills then
				status = NOT_SCANNED
			elseif rank == 0 then
				status = "|cffff8040Comprehension not learned|r"
			elseif rank < required then
				status = string.format("|cffff8040Can decipher at %d (now %d)|r", required, rank)
			else
				status = "|cffffff00Can decipher|r"
			end
			table.insert(rows, { name = AM.ColoredName(c), status = status, rank = rank })
		end
	end
	AddHeader(tooltip, title or "Comprehension")
	AddRows(tooltip, rows, "No alt of this class.")
	return true
end

local function AddRecipeInfo(tooltip, itemID, itemName, lines)
	if AddScrollInfo(tooltip, itemID) or AddClassBookInfo(tooltip, itemID) then return true end
	local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(itemID)
	if classID ~= RECIPE_CLASS then return false end
	local blueprint = AM.BLUEPRINTS[itemID]
	local skillLine = blueprint and blueprint.skill or AM.RECIPE_SUBCLASS_SKILL[subClassID]
	if not skillLine then return false end

	local taught = TaughtName(itemName)
	local bookMaxRank = AM.RANK_BOOKS[itemID]
	local required = RequiredSkill(lines)
	local rows = {}

	for _, c in pairs(AltMasterDB.chars) do
		local p = c.profs and c.profs[skillLine]
		if p then
			local status
			if blueprint and not c.taught then
				status = NOT_SCANNED
			elseif not blueprint and not bookMaxRank and not p.recipes then
				status = "|cff999999not scanned (open profession)|r"
			else
				local known
				if blueprint then
					known = c.taught.spells[blueprint.spell]
				elseif bookMaxRank then
					known = (p.maxRank or 0) >= bookMaxRank
				else
					known = KnowsRecipeItem(c, p, itemID, taught)
				end
				if known then
					status = KNOWN
				elseif required and (p.rank or 0) < required then
					status = string.format("|cffff8040Can learn at %d (now %d)|r", required, p.rank or 0)
				else
					status = CAN_LEARN
				end
			end
			table.insert(rows, { name = AM.ColoredName(c), status = status, rank = p.rank or 0 })
		end
	end

	AddHeader(tooltip, ProfessionName(skillLine, subClassID))
	AddRows(tooltip, rows, "No alt has this profession.")
	return true
end

-- showChars: count on each character (Inventory module); showGuilds: count in each guild bank
-- (Guild Bank module). Returns true if the list changes with Shift.
local function AddOwners(tooltip, itemID, hasHeader, showChars, showGuilds)
	local owners = showChars and AM:GetItemOwners(itemID) or {}
	local rows, total = {}, 0
	-- Guild banks
	for _, e in pairs(showGuilds and AM:GetGuildItemCounts(itemID) or {}) do
		if e.n > 0 then
			total = total + e.n
			table.insert(rows, { name = "|cff40c040<" .. (e.guild.name or "?") .. ">|r", n = e.n, detail = "Guild bank" })
		end
	end
	for _, o in pairs(owners) do
		local n = o.bags + o.bank + o.mail + o.ah
		if n > 0 then
			total = total + n
			local detail = string.format("Bags %d, Bank %d", o.bags, o.bank)
			if o.mail > 0 then detail = detail .. string.format(", Mail %d", o.mail) end
			if o.ah > 0 then detail = detail .. string.format(", Auctions %d", o.ah) end
			table.insert(rows, {
				name = AM.ColoredName(o.char),
				n = n,
				detail = detail,
			})
		end
	end
	if #rows == 0 then return end
	table.sort(rows, function(a, b) return a.n > b.n end)
	tooltip:AddLine(" ")
	if not hasHeader then
		tooltip:AddLine("|cff33ff99AltMaster|r")
	end
	-- Short list: only the owner with the most, and how many others own it. Holding Shift shows them all.
	local expanded = IsShiftKeyDown()
	for i, r in ipairs(rows) do
		if expanded or i == 1 then
			local name = r.name
			if not expanded and #rows > 1 then name = name .. " |cff999999+" .. (#rows - 1) .. "|r" end
			tooltip:AddDoubleLine(name, "|cffffffff" .. r.n .. "|r |cff999999(" .. r.detail .. ")|r")
		end
	end
	if #rows > 1 then
		tooltip:AddDoubleLine("Total", "|cffffffff" .. total .. "|r", 0.2, 1, 0.6)
		if not expanded then tooltip:AddLine("Hold Shift to see every owner", 0.5, 0.5, 0.5) end
	end
	return #rows > 1
end

-- Returns true if the tooltip changes with Shift
local function Decorate(tooltip, itemID, itemName, lines)
	if not itemID or not AltMasterDB then return end
	local settings = AltMasterDB.settings
	local hasHeader = settings.tooltipRecipes and AM:ModuleEnabled("professions") and AddRecipeInfo(tooltip, itemID, itemName, lines)
	local showChars = settings.tooltipOwners and AM:ModuleEnabled("inventory")
	local showGuilds = settings.tooltipGuild and AM:ModuleEnabled("guild")
	local canExpand = (showChars or showGuilds) and AddOwners(tooltip, itemID, hasHeader, showChars, showGuilds)
	tooltip:Show() -- resize to fit the new lines
	return canExpand
end

---------------------------------------------------------------------------
-- Hook
---------------------------------------------------------------------------
TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
	if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
	collapsible[tooltip] = nil
	if IsSecret(data) or not data then return end
	if IsSecret(data.id) or IsSecret(data.lines) or not data.id then return end
	local lines, hasSecret = {}, false
	for _, line in ipairs(data.lines or {}) do
		if IsSecret(line) or IsSecret(line.leftText) or IsSecret(line.leftColor)
			or IsSecret(line.rightText) or IsSecret(line.rightColor) then
			hasSecret = true
		elseif line.leftText then
			table.insert(lines, line.leftText)
		end
	end
	local canExpand = Decorate(tooltip, data.id, lines[1], lines)
	-- Rebuilding a tooltip with secret lines from addon code would raise an error
	if canExpand and not hasSecret then collapsible[tooltip] = data end
end)

-- True if the item decorated last is still what the tooltip shows (the same tooltip is reused
-- for units, map pins, etc., and those must not be rebuilt from here)
local function ShowsCollapsibleItem(tooltip)
	local item = collapsible[tooltip]
	if not item or not tooltip:IsShown() or not tooltip.RefreshData or not tooltip.GetPrimaryTooltipData then return false end
	local current = tooltip:GetPrimaryTooltipData()
	return not IsSecret(current) and current == item
end

-- Pressing or releasing Shift over an item rebuilds its tooltip: the short owner list
-- becomes the full one, and back
AM:On("MODIFIER_STATE_CHANGED", function(_, key)
	if key ~= "LSHIFT" and key ~= "RSHIFT" then return end
	for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
		if ShowsCollapsibleItem(tooltip) then tooltip:RefreshData() end
	end
end)
