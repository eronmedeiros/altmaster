-- AltMaster: profession window for characters that are not logged in.
--
-- The game only shows a character's profession window while that character is online,
-- so this window rebuilds it from the recipes saved for the character. Layout, art and
-- recipe list follow the game's own World of Warcraft Forever profession window
-- (Blizzard_Professions "Camelot" variant):
--   * 673x594 portrait frame with side tabs: the Overview first (Windows/ProfessionOverview.lua),
--     then one tab per profession of the character, in the game's order
--   * rank bar at the top
--   * recipe list (304 wide): search box + filter dropdown (Has Skill Up, Have Materials,
--     Slots), collapsible categories/sub-categories, skill-up icons, [N] craftable count
--   * recipe form: circular output icon, name, description, reagents in two columns as
--     "have/need Name", then the same list counted over every saved character
--     ("Reagents from All Characters", Windows/ReagentSection.lua)
-- The list rows, output button and rank bar are the game's own templates
-- (Blizzard_ProfessionsTemplates, loaded on demand).
local _, AM = ...

local LIST_W = 304
local FORM_W, FORM_H = 360, 484

local frame
local state = {
	search = "",
	collapsed = {},  -- category key -> true
	selected = nil,  -- recipe ID
	overview = false, -- the Overview tab is selected
	skillUp = false, -- "Has Skill Up"
	makeable = false, -- "Have Materials"
	hiddenSlots = {}, -- slot name -> true when unchecked in "Slots"
}

-- Difficulty as stored by the scanner: 1 orange, 2 yellow, 3 green, 4 grey
local SKILL_UP_ATLAS = {
	[1] = "Professions-Icon-Skill-High",
	[2] = "Professions-Icon-Skill-Medium",
	[3] = "Professions-Icon-Skill-Low",
}
local SKILL_UP_COLOR = { [1] = DIFFICULT_DIFFICULTY_COLOR, [2] = FAIR_DIFFICULTY_COLOR, [3] = EASY_DIFFICULTY_COLOR }

local L = {
	hasSkillUp = TRADESKILL_FILTER_HAS_SKILL_UP or "Has Skill Up",
	haveMaterials = CRAFT_IS_MAKEABLE or "Have Materials",
	slots = TRADESKILL_FILTER_SLOTS or "Slots",
	checkAll = CHECK_ALL or "Check All",
	uncheckAll = UNCHECK_ALL or "Uncheck All",
	reagents = PROFESSIONS_RECIPE_REAGENTS or "Reagents",
	reagentsFrom = "Reagents from %s", -- this window shows another character: say whose reagents they are
	noResults = PROFESSIONS_NO_JOURNAL_ENTRIES or "No recipes found.",
}

local SetAtlasOr = AM.SetAtlasOr

---------------------------------------------------------------------------
-- Data helpers
---------------------------------------------------------------------------
-- The game's professionInfo for a skill line (static data, also valid for professions the
-- logged-in character does not have), with the saved character's skill filled in.
-- This is what the game's profession book does for its rank bars.
local function ProfessionInfo(prof)
	local info
	if type(prof.skillLine) == "number" then
		local ok, result = pcall(C_TradeSkillUI.GetProfessionInfoBySkillLineID, prof.skillLine)
		if ok and type(result) == "table" then info = CopyTable(result) end
	end
	info = info or {}
	info.professionName = prof.name or info.professionName or ""
	info.skillLevel = prof.rank or 0
	info.maxSkillLevel = prof.maxRank or 0
	info.skillModifier = 0
	-- The rank bar only applies its fill art when "profession" changes, so it must never be
	-- nil (an unknown profession then gets the game's default blue fill)
	if info.profession == nil then info.profession = -1 end
	return info
end

-- itemID -> count in this character's bags + bank
local function OwnedCounts(c)
	local counts = {}
	for _, list in ipairs({ c.bags or {}, c.bank or {} }) do
		for _, it in ipairs(list) do
			if it.id then counts[it.id] = (counts[it.id] or 0) + (it.n or 1) end
		end
	end
	return counts
end

-- Reagents of a recipe; when the scan could not read them, they are read now and kept
local function Reagents(recipe)
	if not recipe.reagents then
		local schematic = AM.ReadSchematic(recipe.id)
		if schematic then
			recipe.reagents = schematic.reagents
			recipe.madeMin, recipe.madeMax = schematic.madeMin, schematic.madeMax
			if not recipe.itemID and schematic.outputItemID and schematic.outputItemID > 0 then
				recipe.itemID = schematic.outputItemID
			end
		end
	end
	return recipe.reagents
end

-- How many times the character can craft the recipe with its bags + bank
local function Craftable(recipe, owned)
	local reagents = Reagents(recipe)
	if not reagents or #reagents == 0 then return 0 end
	local best
	for _, r in ipairs(reagents) do
		local n = math.floor((owned[r.id] or 0) / r.n)
		if not best or n < best then best = n end
	end
	return best or 0
end

local function CanSkillUp(recipe)
	if recipe.canSkillUp ~= nil and not recipe.canSkillUp then return false end
	return recipe.difficulty ~= nil and recipe.difficulty <= 3
end

-- Equipment slot name of the created item ("Head", "Chest"...), nil if not equippable
local function SlotName(recipe)
	if not recipe.itemID or recipe.itemID <= 0 then return nil end
	local _, _, _, equipLoc = C_Item.GetItemInfoInstant(recipe.itemID)
	if not equipLoc or equipLoc == "" or equipLoc == "INVTYPE_NON_EQUIP_IGNORE" then return nil end
	local name = _G[equipLoc]
	return (name and name ~= "") and name or nil
end

local function RecipeLink(recipe)
	if recipe.itemLink and recipe.itemLink:find("|Hitem:") then return recipe.itemLink end
	return C_Spell.GetSpellLink(recipe.id) or recipe.itemLink
end

-- Same order as the game's list: difficulty, max trivial level (desc), item level (desc), name
local function CompareRecipes(a, b)
	local da, db = a.difficulty or 5, b.difficulty or 5
	if da ~= db then return da < db end
	local ta, tb = a.maxTrivialLevel or 0, b.maxTrivialLevel or 0
	if ta ~= tb then return ta > tb end
	local ia, ib = a.itemLevel or 0, b.itemLevel or 0
	if ia ~= ib then return ia > ib end
	return (a.name or "") < (b.name or "")
end

local function PassesFilters(recipe, owned)
	if state.search ~= "" and not (recipe.name and recipe.name:lower():find(state.search, 1, true)) then
		return false
	end
	if state.skillUp and not CanSkillUp(recipe) then return false end
	if state.makeable and Craftable(recipe, owned) < 1 then return false end
	if next(state.hiddenSlots) then
		local slot = SlotName(recipe)
		if slot and state.hiddenSlots[slot] then return false end
	end
	return true
end

---------------------------------------------------------------------------
-- Recipe list
---------------------------------------------------------------------------
-- Builds the tree: categories (with sub-categories) -> recipes
local function BuildTree(prof, owned)
	local provider = CreateTreeDataProvider()
	local root = provider:GetRootNode()
	local cats = prof.categories or {}
	local searching = state.search ~= ""

	-- Group the visible recipes by category key
	local byCat, firstRecipe, selectedRecipe = {}, nil, nil
	for _, r in ipairs(prof.recipes or {}) do
		if PassesFilters(r, owned) then
			local key = r.categoryID or r.category or "?"
			byCat[key] = byCat[key] or {}
			table.insert(byCat[key], r)
		end
	end

	-- Category info by key (a recipe with no category ID is grouped by its category name)
	local function Info(key)
		local ci = cats[key]
		if ci then return ci.name, ci.parent, ci.order or 0 end
		return tostring(key), nil, 0
	end

	-- Every category on the path to a category with recipes. Root categories without
	-- recipes of their own are dropped, as the game does.
	local children, used = {}, {}
	local function Use(key)
		if used[key] then return end
		used[key] = true
		local _, parent = Info(key)
		if parent and cats[parent] then
			local _, grandParent = Info(parent)
			if grandParent or byCat[parent] then
				Use(parent)
				children[parent] = children[parent] or {}
				table.insert(children[parent], key)
				return
			end
		end
		children.root = children.root or {}
		table.insert(children.root, key)
	end
	for key in pairs(byCat) do Use(key) end

	local function SortKeys(list)
		table.sort(list, function(a, b)
			local na, _, oa = Info(a)
			local nb, _, ob = Info(b)
			if oa ~= ob then return oa < ob end
			return (na or "") < (nb or "")
		end)
	end

	local function Attach(parentNode, key)
		local name = Info(key)
		local node = parentNode:Insert({ categoryInfo = { name = name }, key = key })
		if not searching and state.collapsed[key] then node:SetCollapsed(true) end
		local sub = children[key]
		if sub then
			SortKeys(sub)
			for _, childKey in ipairs(sub) do Attach(node, childKey) end
		end
		local recipes = byCat[key]
		if recipes then
			table.sort(recipes, CompareRecipes)
			node:Insert({ topPadding = true })
			for _, r in ipairs(recipes) do
				node:Insert({ recipeInfo = { recipeID = r.id, name = r.name, icon = r.icon }, recipe = r, craftable = Craftable(r, owned) })
				firstRecipe = firstRecipe or r
				if r.id == state.selected then selectedRecipe = r end
			end
			node:Insert({ bottomPadding = true })
		end
	end

	if children.root then
		SortKeys(children.root)
		for _, key in ipairs(children.root) do Attach(root, key) end
	end
	return provider, selectedRecipe or firstRecipe
end

local function InitCategory(button, node)
	local data = node:GetData()
	button:SetHeaderText(data.categoryInfo.name)
	if button.SetTitleColor then button:SetTitleColor(false, NORMAL_FONT_COLOR) end
	button:UpdateCollapsedState(node:IsCollapsed())
	if button.RankBar then button.RankBar:Hide() end

	button:SetScript("OnClick", function(self, mouseButton)
		if ListHeaderMixin and ListHeaderMixin.OnClick then ListHeaderMixin.OnClick(self, mouseButton) end
		node:ToggleCollapsed()
		state.collapsed[data.key] = node:IsCollapsed() or nil
		self:UpdateCollapsedState(node:IsCollapsed())
	end)
end

local function InitRecipe(button, node)
	local data = node:GetData()
	local r = data.recipe

	button.Label:SetText(r.name or "?")
	button.learned = true -- the game's row mixin picks the label color from this
	local color = PROFESSION_RECIPE_COLOR or HIGHLIGHT_FONT_COLOR
	button.Label:SetVertexColor(color:GetRGB())
	button.Count:SetVertexColor(color:GetRGB())
	if button.LockedIcon then button.LockedIcon:Hide() end

	-- Skill-up icon (orange/yellow/green); grey recipes have none
	local atlas = CanSkillUp(r) and SKILL_UP_ATLAS[r.difficulty]
	if atlas then
		button.SkillUps:ClearAllPoints()
		button.SkillUps:SetPoint("LEFT", button, "LEFT", -9, r.difficulty == 1 and 1 or 0)
		SetAtlasOr(button.SkillUps.Icon, atlas, true)
		local showText = r.difficulty == 1 and (r.skillUps or 0) > 1
		button.SkillUps.Text:SetShown(showText)
		if showText then
			button.SkillUps.Text:SetText(r.skillUps)
			button.SkillUps.Text:SetVertexColor(SKILL_UP_COLOR[1]:GetRGB())
		end
		button.SkillUps:Show()
	else
		button.SkillUps:Hide()
	end

	if data.craftable > 0 then
		button.Count:SetFormattedText(" [%d] ", data.craftable)
		button.Count:Show()
	else
		button.Count:Hide()
	end

	-- Label width like the game: never wider than the row allows
	local countWidth = data.craftable > 0 and button.Count:GetStringWidth() or 0
	local width = button:GetWidth() - (countWidth + 10 + button.SkillUps:GetWidth())
	button.Label:SetWidth(button:GetWidth())
	button.Label:SetWidth(math.max(10, math.min(width, button.Label:GetStringWidth())))

	local selected = r.id == state.selected
	button.SelectedOverlay:SetShown(selected)
	button.HighlightOverlay:SetShown(not selected)

	button:SetScript("OnClick", function(self, mouseButton)
		if mouseButton ~= "LeftButton" then return end
		if IsModifiedClick() then
			local link = RecipeLink(r)
			if link then HandleModifiedItemClick(link) end
			return
		end
		state.selected = r.id
		if SOUNDKIT.UI_90_BLACKSMITHING_TREEITEMCLICK then
			PlaySound(SOUNDKIT.UI_90_BLACKSMITHING_TREEITEMCLICK)
		end
		AM:ProfessionWindowRefresh()
	end)
	button:SetScript("OnEnter", function(self)
		self.Label:SetVertexColor(HIGHLIGHT_FONT_COLOR:GetRGB())
		self.Count:SetVertexColor(HIGHLIGHT_FONT_COLOR:GetRGB())
		if self.Label:IsTruncated() then
			GameTooltip:SetOwner(self.Label, "ANCHOR_RIGHT")
			GameTooltip_AddHighlightLine(GameTooltip, r.name, false)
			GameTooltip:Show()
		end
	end)
	button:SetScript("OnLeave", function(self)
		self.Label:SetVertexColor(color:GetRGB())
		self.Count:SetVertexColor(color:GetRGB())
		GameTooltip:Hide()
	end)
end

local function CreateRecipeList(parent)
	local list = CreateFrame("Frame", nil, parent)
	list:SetWidth(LIST_W)

	list.Background = list:CreateTexture(nil, "BACKGROUND")
	list.Background:SetAllPoints()
	SetAtlasOr(list.Background, "Professions-background-summarylist", false, function(t) t:SetColorTexture(0, 0, 0, 0.4) end)

	list.NineSlice = CreateFrame("Frame", nil, list, "NineSlicePanelTemplate")
	list.NineSlice:SetAllPoints()
	NineSliceUtil.ApplyLayoutByName(list.NineSlice, "InsetFrameTemplate")

	-- Filter dropdown (Has Skill Up, Have Materials, Slots)
	list.FilterDropdown = CreateFrame("DropdownButton", nil, list, "WowStyle1FilterDropdownTemplate")
	list.FilterDropdown:SetPoint("TOPRIGHT", -8, -9)

	list.SearchBox = AM.CreateSearchBox(list, 100, function(text)
		state.search = text:lower()
		AM:ProfessionWindowRefresh()
	end)
	list.SearchBox:SetPoint("TOPLEFT", 13, -8)
	list.SearchBox:SetPoint("RIGHT", list.FilterDropdown, "LEFT", -4, 0)

	list.ScrollBox = CreateFrame("Frame", nil, list, "WowScrollBoxList")
	list.ScrollBox:SetPoint("TOPLEFT", 8, -35)
	list.ScrollBox:SetPoint("BOTTOMRIGHT", -20, 5)
	list.ScrollBar = CreateFrame("EventFrame", nil, list, "MinimalScrollBar")
	list.ScrollBar:SetPoint("TOPLEFT", list.ScrollBox, "TOPRIGHT", 0, 0)
	list.ScrollBar:SetPoint("BOTTOMLEFT", list.ScrollBox, "BOTTOMRIGHT", 0, 0)

	list.NoResultsText = list:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	list.NoResultsText:SetSize(200, 0)
	list.NoResultsText:SetPoint("TOP", 0, -60)
	list.NoResultsText:SetText(L.noResults)
	list.NoResultsText:Hide()

	-- Same tree view settings as the game's recipe list
	local view = CreateScrollBoxListTreeListView(10, 5, 5, 0, 5, 1)
	view:SetElementFactory(function(factory, node)
		local data = node:GetData()
		if data.categoryInfo then
			factory("ProfessionsRecipeListCategoryTemplate", InitCategory)
		elseif data.recipeInfo then
			factory("ProfessionsRecipeListRecipeTemplate", InitRecipe)
		else
			factory("Frame")
		end
	end)
	view:SetElementExtentCalculator(function(_, node)
		local data = node:GetData()
		if data.recipeInfo then return 20 end
		if data.categoryInfo then return 25 end
		if data.topPadding then return 1 end
		if data.bottomPadding then return 10 end
		return 1
	end)
	ScrollUtil.InitScrollBoxListWithScrollBar(list.ScrollBox, list.ScrollBar, view)
	return list
end

local function SetupFilterMenu(dropdown)
	local function Refresh() AM:ProfessionWindowRefresh() end

	dropdown:SetupMenu(function(_, root)
		root:CreateCheckbox(L.hasSkillUp, function() return state.skillUp end, function()
			state.skillUp = not state.skillUp
			Refresh()
		end)
		root:CreateCheckbox(L.haveMaterials, function() return state.makeable end, function()
			state.makeable = not state.makeable
			Refresh()
		end)

		-- Slots: one checkbox per equipment slot created by this profession's recipes
		local slots, seen = {}, {}
		for _, r in ipairs(frame.prof and frame.prof.recipes or {}) do
			local slot = SlotName(r)
			if slot and not seen[slot] then
				seen[slot] = true
				table.insert(slots, slot)
			end
		end
		if #slots > 0 then
			table.sort(slots)
			local sub = root:CreateButton(L.slots)
			sub:CreateButton(L.checkAll, function()
				wipe(state.hiddenSlots)
				Refresh()
				return MenuResponse.Refresh
			end)
			sub:CreateButton(L.uncheckAll, function()
				for _, slot in ipairs(slots) do state.hiddenSlots[slot] = true end
				Refresh()
				return MenuResponse.Refresh
			end)
			for _, slot in ipairs(slots) do
				sub:CreateCheckbox(slot, function() return not state.hiddenSlots[slot] end, function()
					state.hiddenSlots[slot] = (not state.hiddenSlots[slot]) or nil
					Refresh()
				end)
			end
		end
	end)

	-- Reset button on the dropdown, like the game
	dropdown:SetDefaultCallback(function()
		state.skillUp, state.makeable = false, false
		wipe(state.hiddenSlots)
		Refresh()
	end)
	dropdown:SetIsDefaultCallback(function()
		return not state.skillUp and not state.makeable and next(state.hiddenSlots) == nil
	end)
end

---------------------------------------------------------------------------
-- Recipe form (right side)
---------------------------------------------------------------------------
local ItemTooltip, ItemClick = AM.ItemButtonTooltip, AM.ItemButtonClick

local function CreateOutputButton(parent)
	local b = CreateFrame("Button", nil, parent, "ProfessionsOutputButtonTemplate")
	b.amIcon = b.Icon or b.icon
	b.amIcon:SetSize(53, 53) -- Forever size
	b:SetScript("OnEnter", ItemTooltip)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:SetScript("OnClick", ItemClick)
	return b
end

local function CreateSchematicForm(parent)
	local form = CreateFrame("Frame", nil, parent)

	-- Per-profession recipe art, stretched over the whole form (Professions.GetProfessionBackgroundAtlas)
	form.Background = form:CreateTexture(nil, "BACKGROUND")
	form.Background:SetAllPoints()

	-- Inner frame border around the whole form (in the game this texture has no anchors, so it fills the form)
	form.Border = form:CreateTexture(nil, "BORDER")
	form.Border:SetAllPoints()
	SetAtlasOr(form.Border, "common-insideframe", false)

	-- Everything below is on the body, which scrolls when it does not fit in the form
	local body = AM.CreateFormBody(form)
	form.Body = body

	form.OutputIcon = CreateOutputButton(body)
	form.OutputIcon:SetPoint("TOPLEFT", 28, -33)

	form.OutputText = body:CreateFontString(nil, "OVERLAY", "GameFontHighlightMed2")
	form.OutputText:SetPoint("LEFT", form.OutputIcon, "RIGHT", 14, 17)
	form.OutputText:SetWidth(225)
	form.OutputText:SetJustifyH("LEFT")
	form.OutputText:SetJustifyV("TOP")

	form.OutputSubText = body:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	form.OutputSubText:SetPoint("TOPLEFT", form.OutputText, "BOTTOMLEFT", 0, -5)
	form.OutputSubText:SetWidth(240)
	form.OutputSubText:SetJustifyH("LEFT")

	form.Description = body:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall2")
	form.Description:SetPoint("TOPLEFT", form.OutputIcon, "BOTTOMLEFT", 0, -14)
	form.Description:SetWidth(305)
	form.Description:SetJustifyH("LEFT")
	form.Description:SetJustifyV("TOP")

	-- This character's reagents, then the same reagents counted over every saved character
	form.Reagents = AM.CreateReagentSection(body, L.reagents, "rows")
	form.OtherReagents = AM.CreateReagentSection(body, AM.L_OTHER_REAGENTS, "rows", true)

	-- Where the game has the Create buttons, under the form: what this character can do with its
	-- own bags + bank
	form.Craftable = form:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	form.Craftable:SetPoint("TOPLEFT", form, "BOTTOMLEFT", 10, -11)
	form.Craftable:SetWidth(FORM_W - 20)
	form.Craftable:SetWordWrap(false)
	form.Craftable:SetJustifyH("LEFT")

	-- "Track Recipe" (bottom right, like the game): adds the recipe's reagents to the objective tracker
	local track = CreateFrame("CheckButton", nil, body, "CheckboxWithLabelTemplate")
	track:SetSize(26, 26)
	track.Text:SetText(LIGHTGRAY_FONT_COLOR:WrapTextInColorCode(PROFESSIONS_TRACK_RECIPE))
	track:SetPoint("BOTTOMRIGHT", -(track.Text:GetStringWidth() + 20), 11)
	track:SetScript("OnClick", function(self)
		if self.amRecipeID then
			pcall(C_TradeSkillUI.SetRecipeTracked, self.amRecipeID, self:GetChecked(), false)
			PlaySound(SOUNDKIT.UI_PROFESSION_TRACK_RECIPE_CHECKBOX)
		end
		-- Show what the game actually did (it may refuse recipes this character does not know)
		C_Timer.After(0.2, function() AM:ProfessionWindowRefresh() end)
	end)
	form.TrackRecipe = track

	-- Auctionator's "To Craft" / "Profit" lines under the reagents (only when Auctionator is loaded)
	form.PriceInfo = body:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	form.PriceInfo:SetJustifyH("LEFT")
	form.PriceInfo:SetSpacing(1.5)

	form.Empty = form:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	form.Empty:SetPoint("CENTER")
	form.Empty:SetWidth(FORM_W - 60)
	return form
end

---------------------------------------------------------------------------
-- Auctionator prices (same numbers Auctionator shows in the game's profession window)
---------------------------------------------------------------------------
local AUCTIONATOR_CALLER = "AltMaster"

local function AuctionatorAPI()
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	return api and api.GetAuctionPriceByItemID and api or nil
end

local function AuctionatorOption(name)
	local config = Auctionator and Auctionator.Config
	if not (config and config.Get and config.Options and config.Options[name]) then return true end
	local ok, value = pcall(config.Get, config.Options[name])
	return not ok or value
end

-- Vendor price, or the auction price when that is cheaper (Auctionator's rule on Forever)
local function ReagentUnitPrice(api, itemID)
	local vendor = api.GetVendorPriceByItemID and api.GetVendorPriceByItemID(AUCTIONATOR_CALLER, itemID)
	local auction = api.GetAuctionPriceByItemID(AUCTIONATOR_CALLER, itemID)
	if vendor and auction and vendor > auction then return auction end
	return vendor or auction or 0
end

local function MoneyText(copper)
	if copper < 0 then
		return RED_FONT_COLOR:WrapTextInColorCode("-" .. GetMoneyString(-copper, true))
	end
	return WHITE_FONT_COLOR:WrapTextInColorCode(GetMoneyString(copper, true))
end

local function PriceText(recipe, reagents)
	local api = AuctionatorAPI()
	if not api or #reagents == 0 or not AuctionatorOption("CRAFTING_INFO_SHOW") then return nil end

	local toCraft = 0
	for _, r in ipairs(reagents) do
		toCraft = toCraft + ReagentUnitPrice(api, r.id) * r.n
	end

	local lines = {}
	if AuctionatorOption("CRAFTING_INFO_SHOW_COST") then
		table.insert(lines, (AUCTIONATOR_L_TO_CRAFT_COLON or "To Craft:") .. " " .. MoneyText(toCraft))
	end

	if AuctionatorOption("CRAFTING_INFO_SHOW_PROFIT") then
		-- Created item, or for enchantments the scroll Auctionator maps the spell to
		local outputID = recipe.itemID
		local isEnchant = not outputID or outputID <= 0
		if isEnchant then
			local map = Auctionator.CraftingInfo and Auctionator.CraftingInfo.EnchantSpellsToItems
			outputID = map and map[recipe.id] and map[recipe.id][1]
		end
		if outputID then
			local sell = api.GetAuctionPriceByItemID(AUCTIONATOR_CALLER, outputID) or 0
			local age = api.GetAuctionAgeByItemID and api.GetAuctionAgeByItemID(AUCTIONATOR_CALLER, outputID)
			local exact = not api.IsAuctionDataExactByItemID or api.IsAuctionDataExactByItemID(AUCTIONATOR_CALLER, outputID)
			local cost = toCraft
			local vellumID = isEnchant and Auctionator.Constants and Auctionator.Constants.EnchantingVellumID
			if vellumID and api.GetVendorPriceByItemID then
				cost = cost + (api.GetVendorPriceByItemID(AUCTIONATOR_CALLER, vellumID) or 0)
			end
			local cut = Auctionator.Constants and Auctionator.Constants.AfterAHCut or 0.95
			local profit = math.floor(sell * (recipe.madeMin or 1) * cut - cost)
			local warning = ""
			if Auctionator.CraftingInfo and Auctionator.CraftingInfo.GetProfitWarning then
				warning = Auctionator.CraftingInfo.GetProfitWarning(profit, age, sell ~= 0, exact) or ""
			end
			table.insert(lines, (AUCTIONATOR_L_PROFIT_COLON or "Profit:") .. " " .. MoneyText(profit) .. warning)
		end
	end
	return #lines > 0 and table.concat(lines, "\n") or nil
end

local function ShowRecipe(c, p, recipe, owned)
	local form = frame.form
	local visible = recipe ~= nil
	for _, region in ipairs({ form.OutputIcon, form.OutputText, form.OutputSubText, form.Description, form.Craftable }) do
		region:SetShown(visible)
	end
	form.Reagents:Hide()
	form.OtherReagents:Hide()
	form.PriceInfo:Hide()
	-- "Reagents from <character>": the counts are that character's, not the logged-in one's
	form.Reagents.Label:SetWidth(315)
	form.Reagents.Label:SetWordWrap(false)
	form.Reagents.Label:SetText(c and string.format(L.reagentsFrom, AM.ColoredName(c)) or L.reagents)
	form.TrackRecipe:Hide()
	if not visible then form.Body:SetContentHeight(0); return end

	-- Created item, or the recipe spell itself (enchantments)
	local itemName, itemLink, quality, itemIcon = AM.ItemInfo(recipe.itemID)
	local link = itemLink or (recipe.itemLink and recipe.itemLink:find("|Hitem:") and recipe.itemLink) or nil
	form.OutputIcon.amItem = { link = link, id = recipe.itemID, spellID = not link and recipe.id or nil }
	form.OutputIcon.amIcon:SetTexture(itemIcon or recipe.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
	if form.OutputIcon.Count then
		local made = recipe.madeMin or 1
		form.OutputIcon.Count:SetText(made > 1 and made or "")
		if form.OutputIcon.CountShadow then form.OutputIcon.CountShadow:SetShown(made > 1) end
	end
	-- Round quality frame around the icon (enchantments have no item: plain white frame)
	pcall(form.OutputIcon.SetItemButtonQuality, form.OutputIcon, quality or 1, link or recipe.itemID)

	form.OutputText:SetText(recipe.name or itemName or "?")
	local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
	if color then form.OutputText:SetTextColor(color.r, color.g, color.b) else form.OutputText:SetTextColor(1, 1, 1) end

	local sub = {}
	if recipe.madeMin and recipe.madeMax and recipe.madeMax > recipe.madeMin then
		table.insert(sub, string.format("%d-%d", recipe.madeMin, recipe.madeMax))
	end
	local slot = SlotName(recipe)
	if slot then table.insert(sub, slot) end
	form.OutputSubText:SetText(table.concat(sub, "  "))

	form.Description:SetText(recipe.description or "")
	local descHeight = (recipe.description and recipe.description ~= "") and form.Description:GetStringHeight() or 0
	form.Reagents:ClearAllPoints()
	form.Reagents:SetPoint("TOPLEFT", form.OutputIcon, "BOTTOMLEFT", 0, -(descHeight > 0 and descHeight + 28 or 24))

	-- Reagents: "have/need Name", white when there are enough, grey otherwise (like the game).
	-- First this character's bags + bank, then every saved character's bags + bank + mail.
	local reagents = Reagents(recipe) or {}
	local shown = form.Reagents:SetReagents(AM.ReagentList(reagents, function(id) return owned[id] end))
	form.OtherReagents:SetReagents(AM.ReagentList(reagents, function(id) return AM:CountAllCharacters(id) end),
		{ min = recipe.madeMin, max = recipe.madeMax, item = (recipe.itemID or 0) > 0 })

	-- Then Auctionator's lines
	local priceText = PriceText(recipe, reagents)
	form.PriceInfo:SetText(priceText or "")
	form.OtherReagents:ClearAllPoints()
	form.OtherReagents:SetPoint("TOPLEFT", form.Reagents, "BOTTOMLEFT", 0, -14)
	if priceText then
		form.PriceInfo:ClearAllPoints()
		form.PriceInfo:SetPoint("TOPLEFT", form.OtherReagents, "BOTTOMLEFT", 0, -5)
		form.PriceInfo:Show()
	end

	-- The form scrolls when the lists do not fit above Track Recipe, its last line
	local last = priceText and form.PriceInfo or form.OtherReagents
	local top, lowest = form.Body:GetTop(), last:GetBottom()
	form.Body:SetContentHeight(shown > 0 and top and lowest and top - lowest + 40 or 0, recipe.id)

	-- Track Recipe: only for recipes with reagents, like the game
	if #reagents > 0 then
		form.TrackRecipe.amRecipeID = recipe.id
		local ok, tracked = pcall(C_TradeSkillUI.IsRecipeTracked, recipe.id, false)
		form.TrackRecipe:SetChecked(ok and tracked or false)
		form.TrackRecipe:Show()
	end

	local n = Craftable(recipe, owned)
	form.Craftable:SetText(#reagents == 0 and ""
		or (n > 0 and string.format("%s can craft this |cff20ff20%d|r time(s).", AM.ColoredName(c), n)
		or string.format("%s does not have the reagents.", AM.ColoredName(c))))
end

---------------------------------------------------------------------------
-- Rank bar
---------------------------------------------------------------------------
-- The game's ProfessionsRankBarTemplate, driven like the game's profession book does it:
-- ownerManagesEvents = true (it must not follow the live profession) and Update() with the
-- saved character's professionInfo. That gives the per-profession fill art and animation.
function AM.CreateProfessionRankBar(parent)
	local bar = CreateFrame("Frame", nil, parent, "ProfessionsRankBarTemplate")
	bar.ownerManagesEvents = true -- set before it is first shown (the window starts hidden)
	-- The template is BACKGROUND strata; the game's crafting page puts it in HIGH like this window
	bar:SetFrameStrata(parent:GetFrameStrata())
	bar:SetFrameLevel(parent:GetFrameLevel() + 20)
	function bar:SetRank(prof)
		self:Update(ProfessionInfo(prof))
	end
	return bar
end
local CreateRankBar = AM.CreateProfessionRankBar

---------------------------------------------------------------------------
-- Side tabs
---------------------------------------------------------------------------
local OVERVIEW_ICON = AM.PROFESSIONS_ICON -- UI/Professions.lua

-- The character's professions in the order of the game's tabs: primary ones first
local SECONDARY_ORDER = { [AM.SKILL.FIRST_AID] = 3, [AM.SKILL.FISHING] = 4, [AM.SKILL.COOKING] = 5 }

function AM.SortedProfessions(c)
	local list = {}
	for _, p in pairs(c.profs or {}) do table.insert(list, p) end
	local function Order(p)
		-- slot: recorded since 2.3.0
		return p.slot or SECONDARY_ORDER[p.skillLine] or (p.kind == "primary" and 1 or 6)
	end
	table.sort(list, function(a, b)
		local oa, ob = Order(a), Order(b)
		if oa ~= ob then return oa < ob end
		return (a.name or "") < (b.name or "")
	end)
	return list
end

-- Another profession: the search and the slots checked belong to the one shown before
local function SelectProfession(prof)
	state.overview = false
	if frame.prof == prof then return end
	frame.prof = prof
	frame.scrollToTop = true
	state.selected = nil
	state.search = ""
	frame.list.SearchBox:SetText("")
	wipe(state.hiddenSlots)
end

local function AddTab(icon, label, onClick)
	local f = frame
	local tab = AM.CreateSideTab(f, icon, label, onClick)
	if #f.tabs == 0 then
		tab:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, -60)
	else
		tab:SetPoint("TOPLEFT", f.tabs[#f.tabs], "BOTTOMLEFT", 0, -2)
	end
	table.insert(f.tabs, tab)
	return tab
end

-- The first tab is the Overview, the others the professions that have a window
local function RefreshTabs(c)
	local shown = 1
	for _, prof in ipairs(AM.SortedProfessions(c)) do
		if AM.HasProfessionWindow(prof) then
			shown = shown + 1
			local tab = frame.tabs[shown] or AddTab(nil, nil, function(self) AM:SelectProfessionTab(self.prof) end)
			tab.prof, tab.tooltipText = prof, prof.name
			tab.Icon:SetTexture(prof.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			tab:SetChecked(not state.overview and prof == frame.prof)
			tab:Show()
		end
	end
	for i = shown + 1, #frame.tabs do frame.tabs[i]:Hide() end
	frame.tabs[1]:SetChecked(state.overview)
end

-- Shows another profession of the same character; nil = the Overview
function AM:SelectProfessionTab(prof)
	if prof then SelectProfession(prof) else state.overview = true end
	self:ProfessionWindowRefresh()
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function CreateProfessionWindow()
	C_AddOns.LoadAddOn("Blizzard_ProfessionsTemplates")
	local f = AM.CreateChildWindow("AltMasterProfessionFrame", 673, 594, "profession")
	frame = f

	f.tabs = {}
	local overviewTab = AddTab(OVERVIEW_ICON, TRADE_SKILLS or "Professions", function() AM:SelectProfessionTab(nil) end)
	f:SetClampRectInsets(0, -math.floor(overviewTab:GetWidth()), 0, 0)

	f.Background = f:CreateTexture(nil, "BACKGROUND", nil, -3)
	f.Background:SetPoint("TOPLEFT", 3, -21)
	f.Background:SetPoint("BOTTOMRIGHT", -3, 3)

	-- One page for the Overview, one for the selected profession
	f.overview = AM.CreateProfessionOverview(f)
	f.overview:SetAllPoints()
	local page = CreateFrame("Frame", nil, f)
	page:SetAllPoints()
	f.craftingPage = page

	f.RankBar = CreateRankBar(page)
	f.RankBar:SetPoint("TOPLEFT", 110, -40)

	f.list = CreateRecipeList(page)
	f.list:SetPoint("TOPLEFT", 5, -72)
	f.list:SetPoint("BOTTOMLEFT", 5, 5)
	SetupFilterMenu(f.list.FilterDropdown)

	f.form = CreateSchematicForm(page)
	f.form:SetPoint("TOPLEFT", f.list, "TOPRIGHT", 2, 0)
	f.form:SetSize(FORM_W, FORM_H)

	-- Same sounds as the game's window (option)
	local function Sound(id)
		if AltMasterDB.settings.professionSounds then PlaySound(id) end
	end
	f:HookScript("OnShow", function() Sound(SOUNDKIT.UI_PROFESSIONS_WINDOW_OPEN) end)
	f:HookScript("OnHide", function() Sound(SOUNDKIT.UI_PROFESSIONS_WINDOW_CLOSE) end)

	return f
end

-- recipeID (optional): the recipe to select and scroll to
function AM:ShowProfessionWindow(char, prof, recipeID)
	if not frame then CreateProfessionWindow() end
	frame.char = char
	SelectProfession(prof)
	frame:Show()
	frame:Raise()
	if recipeID then
		-- Nothing may hide the recipe: no search, filters or closed categories
		state.selected = recipeID
		state.search, state.skillUp, state.makeable = "", false, false
		frame.list.SearchBox:SetText("")
		wipe(state.hiddenSlots)
		wipe(state.collapsed)
	end
	self:ProfessionWindowRefresh()
	if recipeID then
		frame.list.ScrollBox:ScrollToElementDataByPredicate(function(node)
			local data = node:GetData()
			return data.recipe ~= nil and data.recipe.id == recipeID
		end, ScrollBoxConstants.AlignCenter)
	end
end

function AM:ProfessionWindowRefresh()
	if not frame or not frame:IsShown() then return end
	local c, p = frame.char, frame.prof
	if c.profs and c.profs[p.skillLine] then -- may have been rescanned
		p = c.profs[p.skillLine]
		frame.prof = p
	end

	RefreshTabs(c)
	frame.overview:SetShown(state.overview)
	frame.craftingPage:SetShown(not state.overview)
	SetAtlasOr(frame.Background, state.overview and "Profession-Background-Overview" or "Profession-Background-Template2", false,
		function(t) t:SetColorTexture(0.06, 0.05, 0.04, 0.95) end)
	if state.overview then
		frame:SetPortraitToAsset(OVERVIEW_ICON)
		frame:SetTitle(string.format("%s - %s", TRADE_SKILLS or "Professions", c.name or "?"))
		frame.overview:SetChar(c)
		return
	end
	frame:SetPortraitToAsset(p.icon or "Interface\\Icons\\INV_Misc_QuestionMark")

	-- "Alchemy - Name (recorded 20m ago)": when the saved recipes were last recorded
	local title = string.format("%s - %s", p.name or "?", c.name or "?")
	if p.recipesScanned then
		title = title .. " (recorded " .. AM.FormatAgo(p.recipesScanned) .. ")"
	end
	frame:SetTitle(title)
	frame.RankBar:SetRank(p)

	-- Per-profession recipe background, as the game's crafting page sets it
	local atlas = Professions.GetProfessionBackgroundAtlas(ProfessionInfo(p)) or "Professions-Recipe-Background"
	SetAtlasOr(frame.form.Background, atlas, false, function(t) t:SetColorTexture(0, 0, 0, 0.35) end)

	local owned = OwnedCounts(c)
	local provider, recipe = BuildTree(p, owned)
	if recipe then state.selected = recipe.id end
	frame.list.ScrollBox:SetDataProvider(provider, ScrollBoxConstants.RetainScrollPosition)
	if frame.scrollToTop then
		frame.scrollToTop = nil
		frame.list.ScrollBox:ScrollToBegin(ScrollBoxConstants.NoScrollInterpolation)
	end
	frame.list.NoResultsText:SetShown(p.recipes ~= nil and recipe == nil)
	frame.list.FilterDropdown:ValidateResetState()

	ShowRecipe(c, p, recipe, owned)
	if not p.recipes then
		frame.form.Empty:SetText("Recipes not recorded yet.\nLog in with " .. (c.name or "this character")
			.. " and open " .. (p.name or "this profession") .. " once.")
		frame.form.Empty:Show()
	else
		frame.form.Empty:Hide()
	end
end

-- Track Recipe changed (here or in the game's window)
AM:On("TRACKED_RECIPE_UPDATE", function() AM:ProfessionWindowRefresh() end)
-- Auctionator's prices changed
AM:On("PLAYER_LOGIN", function()
	local api = AuctionatorAPI()
	if api and api.RegisterForDBUpdate then
		pcall(api.RegisterForDBUpdate, AUCTIONATOR_CALLER, function() AM:ProfessionWindowRefresh() end)
	end
end)

-- Item names arrive asynchronously the first time they are seen (Core/Core.lua)
function AM:OnItemInfoReceived()
	self:RefreshReagentSections()
	if self.CharacterWindowRefresh then self:CharacterWindowRefresh() end
end
