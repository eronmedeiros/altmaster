-- AltMaster: Overview tab of the profession window (Windows/ProfessionWindow.lua).
--
-- Drawn like the book page of the game's World of Warcraft Forever profession window
-- (Blizzard_ProfessionsBook, "Camelot" variant): a wide card for each of the two primary
-- professions, then Cooking, Fishing and First Aid side by side, each card with its rank bar and
-- spells. The game's templates are not used for the cards: their buttons cast the logged-in
-- character's spells. Here the first spell opens the profession's tab, and the others only show
-- their tooltip. There is no Unlearn button either.
local _, AM = ...

local S = AM.SKILL
local SetAtlasOr = AM.SetAtlasOr
local QUESTION_MARK = "Interface\\Icons\\INV_Misc_QuestionMark"

-- The cards of the secondary professions, left to right
local SECONDARY = {
	{ id = S.COOKING, atlas = "Profession-overview-card-generic-cooking",
		title = PROFESSIONS_COOKING or "Cooking", missing = PROFESSIONS_COOKING_MISSING },
	{ id = S.FISHING, atlas = "Profession-overview-card-generic-fishing",
		title = PROFESSIONS_FISHING or "Fishing", missing = PROFESSIONS_FISHING_MISSING },
	{ id = S.FIRST_AID, atlas = "Profession-overview-card-generic-firstaid",
		title = PROFESSIONS_FIRST_AID or "First Aid", missing = PROFESSIONS_FIRST_AID_MISSING },
}

---------------------------------------------------------------------------
-- Spell buttons
---------------------------------------------------------------------------
local function SpellTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if self.spellID then
		GameTooltip:SetSpellByID(self.spellID)
	else
		GameTooltip:AddLine(self.prof.name)
	end
	if self.opens then GameTooltip:AddLine("Click: open the profession", 0.2, 1, 0.2) end
	GameTooltip:Show()
end

local function CreateSpellButton(card)
	local b = CreateFrame("Button", nil, card)
	b:SetSize(40, 40)
	b.Icon = b:CreateTexture(nil, "BORDER")
	b.Icon:SetAllPoints()
	local mask = b:CreateMaskTexture()
	mask:SetAtlas("SquareMask")
	mask:SetPoint("TOPLEFT", 3, -3)
	mask:SetPoint("BOTTOMRIGHT", -3, 3)
	b.Icon:AddMaskTexture(mask)
	b.Border = b:CreateTexture(nil, "OVERLAY")
	b.Border:SetPoint("CENTER")
	SetAtlasOr(b.Border, "Profession-square-frame", true)
	b.Name = b:CreateFontString(nil, "BORDER", "GameFontNormal")
	b.Name:SetWidth(100)
	b.Name:SetMaxLines(2)
	b.Name:SetJustifyH("LEFT")
	b.Name:SetPoint("LEFT", b, "RIGHT", 5, 7)
	b.SubName = b:CreateFontString(nil, "BORDER", AM.FontOr("NewSubSpellFont", "GameFontHighlightSmall"))
	b.SubName:SetSize(95, 28)
	b.SubName:SetJustifyH("LEFT")
	b.SubName:SetJustifyV("TOP")
	b.SubName:SetPoint("TOPLEFT", b.Name, "BOTTOMLEFT", 0, -1)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:SetScript("OnEnter", SpellTooltip)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:SetScript("OnClick", function(self)
		if IsModifiedClick() then
			local link = self.spellID and C_Spell.GetSpellLink(self.spellID)
			if link then HandleModifiedItemClick(link) end
		elseif self.opens then
			PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
			AM:SelectProfessionTab(self.prof)
		end
	end)
	return b
end

-- spellID nil: the spells are not recorded yet, the button stands for the profession itself
local function FillSpellButton(b, prof, spellID, opens)
	b.prof, b.spellID, b.opens = prof, spellID, opens
	local info = spellID and C_Spell.GetSpellInfo(spellID)
	b.Icon:SetTexture(info and info.iconID or prof.icon or QUESTION_MARK)
	b.Name:SetText(info and info.name or prof.name or "?")
	b.SubName:SetText("")
	if spellID then
		-- The rank ("Apprentice") arrives later the first time
		Spell:CreateFromSpellID(spellID):ContinueOnSpellLoad(function()
			if b.spellID == spellID then b.SubName:SetText(C_Spell.GetSpellSubtext(spellID) or "") end
		end)
	end
	b:Show()
end

---------------------------------------------------------------------------
-- Cards
---------------------------------------------------------------------------
-- The rank bar with the thinner frame the game gives it in this page
local function CreateBar(card, width, maskOffset)
	local bar = AM.CreateProfessionRankBar(card)
	bar.overrideBorderAtlas = "Profession-ProgressBar-frame"
	bar.overrideBackgroundAtlas = "Profession-ProgressBar-BG"
	bar.overrideWidth = width
	bar.overrideFillAnchorLeft = 2
	bar.overrideMaskRightOffset = maskOffset
	bar:OnLoad() -- the template reads these values here, and it already ran without them
	if bar.ExpansionDropdownButton then bar.ExpansionDropdownButton:Hide() end
	return bar
end

local function CreateCard(parent, width, height, title, missing)
	local card = CreateFrame("Frame", nil, parent)
	card:SetSize(width, height)
	card.Background = card:CreateTexture(nil, "BACKGROUND")
	card.Background:SetAllPoints()
	card.Name = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	card.Missing = card:CreateFontString(nil, "OVERLAY", AM.FontOr("GameFontHighlightSmall2", "GameFontHighlightSmall"))
	card.Missing:SetJustifyH("LEFT")
	card.Missing:SetText(missing or "")
	card.title = title
	card.spells = {}
	return card
end

local function CreatePrimaryCard(parent, title)
	local card = CreateCard(parent, 664, 142, title, PROFESSIONS_MISSING_PROFESSION)
	card.primary = true
	card.maxSpells = 2
	card.Name:SetPoint("TOPLEFT", 20, -24)
	card.Missing:SetWidth(485)
	card.Missing:SetPoint("CENTER")
	card.Bar = CreateBar(card, 441, -7)
	card.Bar:SetPoint("RIGHT", -40, 0)
	return card
end

local function CreateSecondaryCard(parent, def)
	local card = CreateCard(parent, 225, 275, def.title, def.missing)
	card.maxSpells = 4
	SetAtlasOr(card.Background, def.atlas)
	card.Name:SetPoint("TOP", 0, -25)
	card.Missing:SetWidth(175)
	card.Missing:SetJustifyV("TOP")
	card.Missing:SetPoint("TOP", card.Name, "BOTTOM", 5, -13)
	card.Bar = CreateBar(card, 190, -5)
	card.Bar:SetPoint("TOP", 0, -47)
	return card
end

local function PlaceSpell(card, b, i, count)
	b:ClearAllPoints()
	if not card.primary then
		b:SetPoint("BOTTOMLEFT", 20, 25 + (i - 1) * 40)
	elseif count == 1 then
		b:SetPoint("BOTTOMLEFT", 15, 46)
	else
		b:SetPoint("BOTTOMLEFT", 15, i == 1 and 60 or 10)
	end
end

local function FillCard(card, prof)
	card.Name:SetText(prof and prof.name or card.title)
	card.Missing:SetShown(prof == nil)
	card.Bar:SetShown(prof ~= nil)
	if card.primary and not (prof and SetAtlasOr(card.Background, "Profession-overview-Card-" .. (prof.name or ""))) then
		SetAtlasOr(card.Background, "Profession-overview-Card")
	end

	local count = 0
	if prof then
		card.Bar:SetRank(prof)
		local opens = AM.HasProfessionWindow(prof)
		count = prof.spells and math.min(#prof.spells, card.maxSpells) or 1
		for i = 1, count do
			local b = card.spells[i]
			if not b then b = CreateSpellButton(card); card.spells[i] = b end
			PlaceSpell(card, b, i, count)
			FillSpellButton(b, prof, prof.spells and prof.spells[i], opens and i == 1)
		end
	end
	for i = count + 1, #card.spells do card.spells[i]:Hide() end
end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
function AM.CreateProfessionOverview(parent)
	local page = CreateFrame("Frame", nil, parent)
	page:Hide()
	local first = CreatePrimaryCard(page, PROFESSIONS_FIRST_PROFESSION or "First Profession")
	first:SetPoint("TOPLEFT", 5, -41)
	local second = CreatePrimaryCard(page, PROFESSIONS_SECOND_PROFESSION or "Second Profession")
	second:SetPoint("TOPLEFT", first, "BOTTOMLEFT", 0, 5)
	local secondary = {}
	for i, def in ipairs(SECONDARY) do
		local card = CreateSecondaryCard(page, def)
		if i == 1 then
			card:SetPoint("TOPLEFT", second, "BOTTOMLEFT", 0, 4)
		else
			card:SetPoint("TOPLEFT", secondary[i - 1], "TOPRIGHT", -6, 0)
		end
		secondary[i] = card
	end

	function page:SetChar(c)
		local primary = {}
		for _, prof in ipairs(AM.SortedProfessions(c)) do
			if prof.kind == "primary" then table.insert(primary, prof) end
		end
		FillCard(first, primary[1])
		FillCard(second, primary[2])
		for i, def in ipairs(SECONDARY) do FillCard(secondary[i], c.profs and c.profs[def.id]) end
	end
	return page
end
