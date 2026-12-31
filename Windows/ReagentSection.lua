-- AltMaster: reagent sections for profession windows.
--
-- A reagent section is a label plus one slot per reagent, drawn like the game's own
-- reagent slots (Blizzard_ProfessionsTemplates): square item button, then "have/need Name",
-- white when there are enough and grey otherwise.
--
-- Used for:
--   * AltMaster's profession window (offline characters): "Reagents" (that character) and
--     "Reagents from All Characters" (every saved character).
--   * The game's own profession window: a "Reagents from All Characters" section is added
--     to its recipe form, below the game's "Reagents".
local _, AM = ...

AM.L_OTHER_REAGENTS = "Reagents from All Characters"

local SLOT_W, SLOT_H = 160, 50 -- Forever reagent slot (Camelot override: 160 wide)

-- Slot positions inside a section (both two slots per row)
--   rows:     AltMaster's window
--   gridRows: the game's profession window (the game's slot spacing)
-- nameCut leaves room for the form's scroll bar
local LAYOUTS = {
	rows = { x = 0, top = 16, stepX = SLOT_W + 5, stepY = SLOT_H, stride = 2, nameCut = 8 },
	gridRows = { labelHeight = 20, x = 1, top = 20, stepX = SLOT_W + 5, stepY = SLOT_H - 5, stride = 2, nameCut = 8 },
}

---------------------------------------------------------------------------
-- Counts
---------------------------------------------------------------------------
-- How many of an item all saved characters have together (bags + bank, plus mail unless
-- turned off in the options)
function AM:CountAllCharacters(itemID)
	local owners = self:GetItemOwners(itemID)
	local withMail = AltMasterDB.settings.reagentsIncludeMail ~= false
	local n = 0
	if owners then
		for _, o in pairs(owners) do n = n + o.bags + o.bank + (withMail and o.mail or 0) end
	end
	return n
end

---------------------------------------------------------------------------
-- Item buttons
---------------------------------------------------------------------------
-- Tooltip for buttons with self.amItem = { link=, id=, spellID= }. The item tooltip also
-- lists each character's count (Integrations/Tooltip.lua).
function AM.ItemButtonTooltip(self)
	local item = self.amItem
	if not item then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if item.link and item.link:find("|Hitem:") then
		GameTooltip:SetHyperlink(item.link)
	elseif item.id and item.id > 0 then
		GameTooltip:SetItemByID(item.id)
	elseif item.spellID then
		GameTooltip:SetSpellByID(item.spellID)
	end
	GameTooltip:Show()
end

function AM.ItemButtonClick(self)
	local item = self.amItem
	if item and item.link and IsModifiedClick() then HandleModifiedItemClick(item.link) end
end

-- Same square slot as the game (Blizzard_ProfessionsTemplates, loaded with either profession
-- window): slot background, icon and quality frame
local function CreateSlot(parent)
	local slot = CreateFrame("Frame", nil, parent)
	slot:SetSize(SLOT_W, SLOT_H)
	slot.Button = CreateFrame("ItemButton", nil, slot, "ProfessionsButtonTemplate")
	if slot.Button.Count then slot.Button.Count:SetText("") end
	slot.Button:SetPoint("LEFT")
	slot.Button:SetScript("OnEnter", AM.ItemButtonTooltip)
	slot.Button:SetScript("OnLeave", GameTooltip_Hide)
	slot.Button:SetScript("OnClick", AM.ItemButtonClick)
	slot.Name = slot:CreateFontString(nil, "BORDER", AM.FontOr("GameFontHighlight_NoShadow", "GameFontHighlight"))
	slot.Name:SetSize(SLOT_W - 52, 36)
	slot.Name:SetPoint("LEFT", 46, 0)
	slot.Name:SetJustifyH("LEFT")
	slot.Name:SetWordWrap(true)
	return slot
end

-- r = { id = itemID, have = n, need = n }
local function FillSlot(slot, r)
	local name, link, quality, icon = AM.ItemInfo(r.id)
	local b = slot.Button
	b.Icon:SetTexture(icon)
	b.Icon:Show()
	if b.SetSlotQuality then pcall(b.SetSlotQuality, b, quality or 1) end
	b.amItem = { link = link, id = r.id }
	local text = TRADESKILL_REAGENT_COUNT:format(r.have, r.need) .. " " .. (name or ("item:" .. r.id))
	local color = r.have >= r.need and HIGHLIGHT_FONT_COLOR or (DISABLED_REAGENT_COLOR or GRAY_FONT_COLOR)
	slot.Name:SetText(color:WrapTextInColorCode(text))
	slot:Show()
end

---------------------------------------------------------------------------
-- Section
---------------------------------------------------------------------------
local SectionMixin = {}
local NOTE_H = 14 -- line under the label, in the sections that have it

-- "Enough to create 12 items": what the listed reagents are enough for.
-- made: { min=, max=, item = whether an item is created } per craft (enchantments create none)
local function EnoughText(list, made)
	local times
	for _, r in ipairs(list) do
		local n = math.floor(r.have / math.max(1, r.need))
		if not times or n < times then times = n end
	end
	times = times or 0
	if not made.item then return string.format("Enough to craft %d %s", times, times == 1 and "time" or "times") end
	local low = times * math.max(1, made.min or 1)
	local high = times * math.max(1, made.max or made.min or 1)
	if high > low then return string.format("Enough to create %d-%d items", low, high) end
	return string.format("Enough to create %d %s", low, low == 1 and "item" or "items")
end

-- list: { { id=, have=, need= }, ... }. Hides the section when the list is empty.
-- made: for the note under the label (see EnoughText), in a section created with it
function SectionMixin:SetReagents(list, made)
	local l = self.layout
	local top = l.top + (self.Note and NOTE_H or 0)
	if self.Note then self.Note:SetText(made and EnoughText(list, made) or "") end
	for i, r in ipairs(list) do
		local slot = self.slots[i]
		if not slot then
			slot = CreateSlot(self)
			slot.Name:SetWidth(SLOT_W - 52 - (l.nameCut or 0))
			local row, col = math.floor((i - 1) / l.stride), (i - 1) % l.stride
			slot:SetPoint("TOPLEFT", l.x + col * l.stepX, -top - row * l.stepY)
			self.slots[i] = slot
		end
		FillSlot(slot, r)
	end
	for i = #list + 1, #self.slots do self.slots[i]:Hide() end

	local n = #list
	local columns = math.min(n, l.stride)
	self:SetSize(math.max(1, l.x + (columns - 1) * l.stepX + SLOT_W), top + math.ceil(n / l.stride) * l.stepY)
	self:SetShown(n > 0)
	return n
end

-- withNote: a small grey line under the label says how many items the reagents are enough for
function AM.CreateReagentSection(parent, labelText, layoutName, withNote)
	local s = CreateFrame("Frame", nil, parent)
	Mixin(s, SectionMixin)
	s.layout = LAYOUTS[layoutName] or LAYOUTS.rows
	s.slots = {}
	s.Label = s:CreateFontString(nil, "BACKGROUND", "GameFontNormalSmall")
	s.Label:SetPoint("TOPLEFT")
	s.Label:SetJustifyH("LEFT")
	if s.layout.labelHeight then s.Label:SetSize(180, s.layout.labelHeight) end
	s.Label:SetText(labelText)
	if withNote then
		s.Note = s:CreateFontString(nil, "BACKGROUND", "GameFontDisableSmall")
		s.Note:SetPoint("TOPLEFT", 0, -(s.layout.top - 2))
		s.Note:SetJustifyH("LEFT")
	end
	s:Hide()
	return s
end

-- Builds a section list from reagents { { id=, n= } } and a count function
function AM.ReagentList(reagents, count)
	local list = {}
	for _, r in ipairs(reagents or {}) do
		table.insert(list, { id = r.id, have = count(r.id) or 0, need = r.n or 1 })
	end
	return list
end

---------------------------------------------------------------------------
-- The game's profession window
---------------------------------------------------------------------------
local native, nativeForm, nativeBody, auctionatorHooked

-- Basic reagents shown by the game's form ({ id=, n= })
local function BasicReagents(recipeID)
	local ok, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
	if not ok or type(schematic) ~= "table" then return {} end
	local basic = Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
	local reagents = {}
	for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
		local first = slot.reagents and slot.reagents[1]
		if first and first.itemID and (basic == nil or slot.reagentType == basic) and not slot.hiddenInCraftingForm then
			table.insert(reagents, { id = first.itemID, n = slot.quantityRequired or 1 })
		end
	end
	return reagents
end

local function AuctionatorFrame()
	return _G.AuctionatorCraftingInfoProfessionsFrame
end

-- The game's form scrolls as a whole when our section does not fit under its reagents: its
-- content becomes the body's (the game's code reaches it by key, not by parent)
local CONTENT = { "OutputIcon", "FavoriteButton", "TrackRecipeCheckbox", "Reagents", "OptionalReagents", "FinishingReagents",
	"Concentrate", "Stars", "RecipeLevelBar", "RecipeLevelDropdown", "RecipeSourceButton", "FirstCraftBonus", "recraftSlot",
	"OutputText", "RecraftingOutputText", "RecraftingDescription", "OutputSubText", "RequiredTools", "RecraftingRequiredTools",
	"Cooldown", "MinimizedCooldown", "Description" }

-- The few regions everything else is anchored to were anchored to the form: move them too
local function AnchorToBody()
	for _, key in ipairs({ "OutputIcon", "RecraftingOutputText", "TrackRecipeCheckbox" }) do
		local region = nativeForm[key]
		if region then
			local point, relativeTo, relativePoint, x, y = region:GetPoint(1)
			if point and relativeTo == nativeForm then region:SetPoint(point, nativeBody, relativePoint, x, y) end
		end
	end
end

local FOOTER = 45 -- room for Track Recipe, at the end of the content

-- Auctionator's frame has to stay a child of the form (its code uses its parent), so nothing
-- clips it: it is only visible while it is entirely inside the form's border
local function OnNativeMoved(body)
	local a = AuctionatorFrame()
	if not a then return end
	local inside = body.range == 0 or not body.auctionatorTop
		or (body.auctionatorTop >= body.offset + AM.FORM_INSET
			and body.auctionatorBottom <= body.offset + nativeForm:GetHeight() - AM.FORM_INSET)
	a:SetAlpha(inside and 1 or 0)
	if a.SearchButton then a.SearchButton:EnableMouse(inside) end
end

local function UpdateNativeScroll()
	if not (native and nativeBody) then return end
	local auctionator = AuctionatorFrame()
	local top, lowest = nativeBody:GetTop(), native:IsShown() and native:GetBottom()
	nativeBody.auctionatorTop, nativeBody.auctionatorBottom = nil, nil
	if not (top and lowest) then nativeBody:SetContentHeight(0); return end
	if auctionator and auctionator:IsShown() and auctionator:GetBottom() then
		nativeBody.auctionatorTop, nativeBody.auctionatorBottom = top - auctionator:GetTop(), top - auctionator:GetBottom()
		lowest = math.min(lowest, auctionator:GetBottom())
	end
	local recipe = nativeForm.currentRecipeInfo
	nativeBody:SetContentHeight(top - lowest + FOOTER, recipe and recipe.recipeID, auctionator and auctionator:GetFrameLevel())
end

-- After texts that arrive or change later (description, Auctionator's prices)
local function UpdateNativeScrollSoon()
	AM:Debounce("nativeFormScroll", 0, UpdateNativeScroll)
end

-- Auctionator puts its "To Craft" / "Profit" lines under the game's reagents. When our
-- section is below them too, its lines go below our section instead.
local function PlaceAuctionator()
	local a = AuctionatorFrame()
	if not (a and a:IsShown() and native and native:IsShown() and native.below) then return end
	a:ClearAllPoints()
	a:SetPoint("LEFT", nativeForm.Reagents, "LEFT", 0, -10)
	a:SetPoint("TOP", native, "BOTTOM", 0, -5)
	UpdateNativeScrollSoon()
end

local function HookAuctionator()
	local a = AuctionatorFrame()
	if auctionatorHooked or not (a and a.ShowIfRelevant) then return end
	auctionatorHooked = true
	hooksecurefunc(a, "ShowIfRelevant", PlaceAuctionator)
	if a.UpdateTotal then hooksecurefunc(a, "UpdateTotal", UpdateNativeScrollSoon) end
end

-- The game fills a column of 4 reagents before starting the second one. Two per row instead,
-- like our section, is shorter and matches it. Only positions and sizes are changed: the
-- container's own Layout() would write to the game's tables.
local GAME_STRIDE = 4
local rearranged -- the current recipe's slots are not where the game put them

local function ArrangeNativeReagents()
	local form, l = nativeForm, LAYOUTS.gridRows
	local recipeInfo = form.currentRecipeInfo
	if not recipeInfo or form.isRecraft or ProfessionsUtil.IsCraftingMinimized() or not form.Reagents:IsShown() then return end
	if form.salvageSlot and form.salvageSlot:IsShown() then return end
	local slots = form.reagentSlots and form.reagentSlots[Enum.CraftingReagentType.Basic]
	local n = slots and #slots or 0
	local twoColumns = AltMasterDB.settings.nativeTwoColumns and AM:ModuleEnabled("professions")
	if n < 2 or not (twoColumns or rearranged) then return end
	rearranged = twoColumns

	local rows, columns = 0, 0
	for i, slot in ipairs(slots) do
		local row, col
		if twoColumns then
			row, col = math.floor((i - 1) / l.stride), (i - 1) % l.stride
		else
			row, col = (i - 1) % GAME_STRIDE, math.floor((i - 1) / GAME_STRIDE)
		end
		rows, columns = math.max(rows, row + 1), math.max(columns, col + 1)
		slot:ClearAllPoints()
		slot:SetPoint("TOPLEFT", form.Reagents, "TOPLEFT", l.x + col * l.stepX, -l.top - row * l.stepY)
	end
	form.Reagents:SetSize(l.x + (columns - 1) * l.stepX + SLOT_W, l.top + (rows - 1) * l.stepY + SLOT_H)
end

local function UpdateNativeSection()
	local form, s = nativeForm, native
	if not (form and s) then return end
	s:Hide()
	s.below = nil
	HookAuctionator()

	local recipeInfo = form.currentRecipeInfo
	local minimized = ProfessionsUtil.IsCraftingMinimized()
	-- Needs both modules: the professions, and the items recorded by the Inventory module
	local enabled = AltMasterDB.settings.nativeOtherReagents and AM:ModuleEnabled("professions") and AM:ModuleEnabled("inventory")
	if not enabled or not recipeInfo or recipeInfo.isRecraft or minimized or not (form.Reagents and form.Reagents:IsShown()) then
		return
	end

	local list = AM.ReagentList(BasicReagents(recipeInfo.recipeID), function(id) return AM:CountAllCharacters(id) end)
	local schematic = AM.ReadSchematic(recipeInfo.recipeID)
	local n = s:SetReagents(list, schematic and { min = schematic.madeMin, max = schematic.madeMax,
		item = (schematic.outputItemID or 0) > 0 })
	if n == 0 then return end

	-- Below the game's reagents (Auctionator's lines go below it)
	local above = (form.OptionalReagents and form.OptionalReagents:IsShown()) and form.OptionalReagents or form.Reagents
	s.below = true
	s:ClearAllPoints()
	s:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -20)
	PlaceAuctionator()
end

local function UpdateNative()
	if not (nativeForm and native) then return end
	AnchorToBody()
	ArrangeNativeReagents()
	UpdateNativeSection()
	UpdateNativeScroll()
end

local function SetupNative()
	if native then return end
	local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	local form = page and page.SchematicForm
	if not (form and form.Init) then return end
	nativeForm = form
	nativeBody = AM.CreateFormBody(form)
	nativeBody.OnMoved = OnNativeMoved
	native = AM.CreateReagentSection(nativeBody, AM.L_OTHER_REAGENTS, "gridRows", true)
	for _, key in ipairs(CONTENT) do
		if form[key] then form[key]:SetParent(nativeBody) end
	end
	-- The required tools are links with a tooltip, handled by the texts' parent
	nativeBody:SetHyperlinksEnabled(true)
	nativeBody:SetScript("OnHyperlinkEnter", function(_, ...) form:OnHyperlinkEnter(...) end)
	nativeBody:SetScript("OnHyperlinkLeave", GameTooltip_Hide)
	-- Runs after the game has laid out its own reagents for the selected recipe
	hooksecurefunc(form, "Init", function()
		rearranged = false
		UpdateNative()
	end)
	if form.UpdateOutputItem then hooksecurefunc(form, "UpdateOutputItem", UpdateNativeScrollSoon) end
	if form:IsVisible() then UpdateNative() end
end

AM:On("ADDON_LOADED", function(_, name)
	if name == "Blizzard_Professions" then SetupNative() end
end)
AM:On("PLAYER_LOGIN", SetupNative)

---------------------------------------------------------------------------
-- Refresh when saved items change or item names arrive
---------------------------------------------------------------------------
function AM:RefreshReagentSections()
	if native and nativeForm:IsVisible() then UpdateNative() end
	if self.ProfessionWindowRefresh then self:ProfessionWindowRefresh() end
end

local invalidateItemIndex = AM.InvalidateItemIndex
function AM:InvalidateItemIndex()
	invalidateItemIndex(self)
	if AltMasterDB and self.playerGUID then
		self:Debounce("reagentSections", 0.3, function()
			AM:RefreshReagentSections()
			if AM.CharacterWindowRefresh then AM:CharacterWindowRefresh() end
		end)
	end
end
