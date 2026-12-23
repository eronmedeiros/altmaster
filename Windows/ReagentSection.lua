-- AltMaster: reagent sections for profession windows.
--
-- A reagent section is a label plus one slot per reagent, drawn like the game's own
-- reagent slots (Blizzard_ProfessionsTemplates): square item button, then "have/need Name",
-- white when there are enough and grey otherwise.
--
-- Used for:
--   * AltMaster's profession window (offline characters): "Reagents" (that character) and
--     "Reagents from Other Characters" (every saved character).
--   * The game's own profession window: a "Reagents from Other Characters" section is added
--     to its recipe form, below the game's "Reagents".
local _, AM = ...

AM.L_OTHER_REAGENTS = "Reagents from Other Characters"

local SLOT_W, SLOT_H = 160, 50 -- Forever reagent slot (Camelot override: 160 wide)

-- Slot positions inside a section (both two slots per row)
--   rows:     AltMaster's window
--   gridRows: the game's profession window (the game's slot spacing)
local LAYOUTS = {
	rows = { x = 0, y = -16, stepX = SLOT_W + 10, stepY = SLOT_H, stride = 2, vertical = false, bottom = 0 },
	-- The game's spacing, two slots per row (keeps the list short under the game's reagents)
	gridRows = { labelHeight = 20, x = 1, y = -20, stepX = SLOT_W + 5, stepY = SLOT_H - 5, stride = 2, vertical = false, bottom = 5 },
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

-- Height of the section for n reagents, at scale 1
function SectionMixin:NaturalHeight(n)
	local l = self.layout
	local rows = l.vertical and math.min(n, l.stride) or math.ceil(n / l.stride)
	return -l.y + rows * l.stepY + l.bottom
end

-- list: { { id=, have=, need= }, ... }. Hides the section when the list is empty.
function SectionMixin:SetReagents(list)
	local l = self.layout
	for i, r in ipairs(list) do
		local slot = self.slots[i]
		if not slot then
			slot = CreateSlot(self)
			self.slots[i] = slot
		end
		local major, minor = math.floor((i - 1) / l.stride), (i - 1) % l.stride
		local col, row
		if l.vertical then col, row = major, minor else col, row = minor, major end
		slot:ClearAllPoints()
		slot:SetPoint("TOPLEFT", l.x + col * l.stepX, l.y - row * l.stepY)
		FillSlot(slot, r)
	end
	for i = #list + 1, #self.slots do self.slots[i]:Hide() end

	local n = #list
	local columns = l.vertical and math.ceil(n / l.stride) or math.min(n, l.stride)
	self:SetSize(math.max(1, l.x + (columns - 1) * l.stepX + SLOT_W), math.max(1, self:NaturalHeight(n)))
	self:SetShown(n > 0)
	return n
end

-- Anchors the section's top left corner (offsets in the parent's units) at the given scale
function SectionMixin:Place(scale, point, relativeTo, relativePoint, x, y)
	scale = math.max(0.01, scale or 1)
	self:SetScale(scale)
	self:ClearAllPoints()
	self:SetPoint(point, relativeTo, relativePoint, (x or 0) / scale, (y or 0) / scale)
end

-- Scale that makes n reagents fit in "available" units of height (never above 1)
function SectionMixin:FitScale(n, available)
	local natural = self:NaturalHeight(n)
	if not available or natural <= 0 or available >= natural then return 1 end
	return math.max(0.1, available / natural)
end

function AM.CreateReagentSection(parent, labelText, layoutName)
	local s = CreateFrame("Frame", nil, parent)
	Mixin(s, SectionMixin)
	s.layout = LAYOUTS[layoutName] or LAYOUTS.rows
	s.slots = {}
	s.Label = s:CreateFontString(nil, "BACKGROUND", "GameFontNormalSmall")
	s.Label:SetPoint("TOPLEFT")
	s.Label:SetJustifyH("LEFT")
	if s.layout.labelHeight then s.Label:SetSize(180, s.layout.labelHeight) end
	s.Label:SetText(labelText)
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
local native, nativeForm, auctionatorHooked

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

-- Auctionator puts its "To Craft" / "Profit" lines under the game's reagents. When our
-- section is below them too, its lines go below our section instead.
local function PlaceAuctionator()
	local a = AuctionatorFrame()
	if not (a and a:IsShown() and native and native:IsShown() and native.below) then return end
	a:ClearAllPoints()
	a:SetPoint("LEFT", nativeForm.Reagents, "LEFT", 0, -10)
	a:SetPoint("TOP", native, "BOTTOM", 0, -5)
end

local function HookAuctionator()
	local a = AuctionatorFrame()
	if auctionatorHooked or not (a and a.ShowIfRelevant) then return end
	auctionatorHooked = true
	hooksecurefunc(a, "ShowIfRelevant", PlaceAuctionator)
end

local function UpdateNative()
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
	local n = s:SetReagents(list)
	if n == 0 then return end

	-- Below the game's reagents, shrunk if needed to stay inside the form
	-- (above Track Recipe and, when shown, Auctionator's lines)
	local above = (form.OptionalReagents and form.OptionalReagents:IsShown()) and form.OptionalReagents or form.Reagents
	local gap = 20
	local reserve = 40 + (AuctionatorFrame() and 40 or 0)
	local top, bottom = above:GetBottom(), form:GetBottom()
	local scale = 1
	if top and bottom then scale = s:FitScale(n, top - bottom - gap - reserve) end
	s.below = true
	s:Place(scale, "TOPLEFT", above, "BOTTOMLEFT", 0, -gap)
	PlaceAuctionator()
end

local function SetupNative()
	if native then return end
	local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	local form = page and page.SchematicForm
	if not (form and form.Init) then return end
	nativeForm = form
	native = AM.CreateReagentSection(form, AM.L_OTHER_REAGENTS, "gridRows")
	-- Runs after the game has laid out its own reagents for the selected recipe
	hooksecurefunc(form, "Init", UpdateNative)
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
