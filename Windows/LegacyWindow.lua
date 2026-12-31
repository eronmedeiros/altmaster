-- AltMaster: Legacy window (read-only)
-- Forever's Legacy trees (Professions, Adventure, Progression) are bought with Legacy Points.
-- The game's window only shows the logged-in character, so AltMaster rebuilds its "Legacy Tree"
-- page from the saved data (see AM:ScanLegacy): same size and art, the three tree cards on the
-- left, the Legacy Points bar and shield on top, the selected tree's big icon with the points
-- spent in it, and the tree itself.
local _, AM = ...

local FRAME_W, FRAME_H = 920, 575
local PANEL_W, PANEL_H = 775, 550
local PANEL_TOP_PADDING, PANEL_BOTTOM_PADDING = 54, 54

local frame
local state = { tree = 1 }

-- Names and icons of the three trees (LegacyTreeData in the game's Blizzard_LegacySystem)
local TREES = {
	{ name = function() return LEGACY_TREE_PROFESSIONS or "Professions" end, atlas = "UI-Legacy-Tree-Professions" },
	{ name = function() return LEGACY_TREE_ADVENTURE or "Adventure" end, atlas = "UI-Legacy-Tree-Adventure" },
	{ name = function() return LEGACY_TREE_PROGRESSION or "Progression" end, atlas = "UI-Legacy-Tree-Progression" },
}

local SetAtlasOr = AM.SetAtlasOr
local function UI() return AM.TalentUI end -- Windows/TalentWindow.lua, loaded after this file

-- Round icon with a ring (like the game's RingedMaskedButtonTemplate)
local function CreateRingedIcon(parent, size, ringAtlas, ringSize)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size, size)
	b.Icon = b:CreateTexture(nil, "ARTWORK")
	b.Icon:SetAllPoints()
	b.Mask = b:CreateMaskTexture()
	b.Mask:SetAllPoints(b.Icon)
	b.Mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	b.Icon:AddMaskTexture(b.Mask)
	b.Ring = b:CreateTexture(nil, "OVERLAY")
	b.Ring:SetSize(ringSize, ringSize)
	b.Ring:SetPoint("CENTER")
	SetAtlasOr(b.Ring, ringAtlas)
	return b
end

local function CreateLegacyWindow()
	local f = AM.CreateChildWindow("AltMasterLegacyFrame", FRAME_W, FRAME_H, "legacy")
	frame = f

	local page = CreateFrame("Frame", nil, f)
	page:SetAllPoints()
	f.Page = page
	page.Background = page:CreateTexture(nil, "BACKGROUND")
	page.Background:SetPoint("TOPLEFT", 1, -10)
	page.Background:SetPoint("BOTTOMRIGHT", -2, 4)
	if not SetAtlasOr(page.Background, "Legacy-Tree-Frame-background") then page.Background:SetColorTexture(0.06, 0.05, 0.04, 1) end

	-- Vertical divider between the tree cards and the tree
	page.Divider = page:CreateTexture(nil, "ARTWORK")
	page.Divider:SetSize(12, 503)
	page.Divider:SetPoint("TOPLEFT", 128, -72)
	SetAtlasOr(page.Divider, "Legacy-Tree-Frame-divider-Vertical")

	-- Tree cards (left)
	page.cards = {}
	local cardsTop = CreateFrame("Frame", nil, page)
	cardsTop:SetSize(142, 230)
	cardsTop:SetPoint("TOPLEFT", -2, -205)
	cardsTop:SetFrameLevel(page:GetFrameLevel() + 30)
	for i = 1, #TREES do
		local card = CreateRingedIcon(cardsTop, 67, "Legacy-Tree-Frame-Card-Ring", 70)
		card:SetPoint("TOP", 0, -(i - 1) * 80)
		card.Background = card:CreateTexture(nil, "BACKGROUND")
		card.Background:SetSize(142, 93)
		card.Background:SetPoint("CENTER")
		SetAtlasOr(card.Background, "Legacy-Tree-Frame-Card")
		card.SelectedGlow = card:CreateTexture(nil, "BACKGROUND", nil, 1)
		card.SelectedGlow:SetPoint("RIGHT", card.Background, "RIGHT", -10, 0)
		SetAtlasOr(card.SelectedGlow, "Legacy-Tree-Frame-Card-Glow", true)
		card:SetID(i)
		card:SetScript("OnClick", function(self)
			state.tree = self:GetID()
			AM:LegacyWindowRefresh()
		end)
		card:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT", 0, 10)
			GameTooltip:AddLine(TREES[self:GetID()].name())
			if self.spent then GameTooltip:AddLine(string.format("%d points spent", self.spent), 1, 1, 1) end
			GameTooltip:Show()
		end)
		card:SetScript("OnLeave", GameTooltip_Hide)
		page.cards[i] = card
	end

	-- Legacy Points bar (top) with the shield showing the Legacy level
	local summary = CreateFrame("Frame", nil, page)
	summary:SetSize(212, 36)
	summary:SetPoint("TOPLEFT", 155, -22)
	summary:SetFrameLevel(page:GetFrameLevel() + 30)
	summary.Label = summary:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	summary.Label:SetPoint("LEFT", 15, -6)
	summary.Border = summary:CreateTexture(nil, "BACKGROUND")
	summary.Border:SetHeight(37)
	summary.Border:SetPoint("LEFT", summary.Label, "LEFT", -15, -2)
	summary.Border:SetPoint("RIGHT", summary.Label, "RIGHT", 15, -2)
	SetAtlasOr(summary.Border, "Legacy-Tree-Frame-Points-Bar")
	summary.Shield = CreateFrame("Frame", nil, summary)
	summary.Shield:SetSize(46, 64)
	summary.Shield:SetPoint("RIGHT", summary, "LEFT", 18, 0)
	summary.Shield.Icon = summary.Shield:CreateTexture(nil, "ARTWORK")
	summary.Shield.Icon:SetSize(46, 66)
	summary.Shield.Icon:SetPoint("TOPRIGHT")
	SetAtlasOr(summary.Shield.Icon, "UI-Legacy-Points-icon-c60")
	summary.Shield.Points = summary.Shield:CreateFontString(nil, "OVERLAY", AM.FontOr("GameFontNormalMed3", "GameFontNormal"))
	summary.Shield.Points:SetSize(42, 16)
	summary.Shield.Points:SetPoint("TOPRIGHT", -2, -31)
	summary.Glow = summary:CreateTexture(nil, "BACKGROUND", nil, 1)
	summary.Glow:SetPoint("TOPLEFT", summary.Border, "TOPLEFT", -6, 6)
	summary.Glow:SetPoint("BOTTOMRIGHT", summary.Border, "BOTTOMRIGHT", 6, -6)
	summary.Glow:SetColorTexture(0.1, 1, 0.1, 0.18)
	summary.Glow:SetBlendMode("ADD")
	summary.Glow:Hide()
	local pulse = summary.Glow:CreateAnimationGroup()
	pulse:SetLooping("BOUNCE")
	local fade = pulse:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.2)
	fade:SetDuration(0.9)
	summary.Glow:SetScript("OnShow", function() pulse:Play() end)
	summary.Glow:SetScript("OnHide", function() pulse:Stop() end)
	summary.Note = summary:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	summary.Note:SetPoint("LEFT", summary.Border, "RIGHT", 12, 0)
	summary:EnableMouse(true)
	summary:SetScript("OnEnter", function(self)
		if not self.max then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT", -4, -10)
		GameTooltip:SetText(LEGACY_POINTS_SEASONAL_CAP and LEGACY_POINTS_SEASONAL_CAP:format(self.max) or ("Legacy Points cap: " .. self.max))
		GameTooltip:Show()
	end)
	summary:SetScript("OnLeave", GameTooltip_Hide)
	page.Summary = summary

	-- The tree (right): big icon with name and points spent, then the talents
	local panel = CreateFrame("Frame", nil, page)
	panel:SetSize(PANEL_W, PANEL_H)
	panel:SetPoint("BOTTOMRIGHT", -6, 8)
	page.Panel = panel
	local buttons = CreateFrame("Frame", nil, panel)
	buttons:SetPoint("TOPLEFT", 0, -PANEL_TOP_PADDING)
	buttons:SetPoint("BOTTOMRIGHT", 0, PANEL_BOTTOM_PADDING)
	buttons:SetFrameLevel(panel:GetFrameLevel() + 10)
	panel.ButtonsParent = buttons
	panel.talentButtons, panel.lines, panel.arrows = {}, {}, {}

	panel.SelectedTreeIcon = CreateRingedIcon(panel, 110, "Legacy-Tree-Frame-Ring-big", 130)
	panel.SelectedTreeIcon:SetPoint("LEFT", 55, 20)
	panel.SelectedTreeIcon:SetFrameLevel(panel:GetFrameLevel() + 20)
	panel.SelectedTreeLabel = panel.SelectedTreeIcon:CreateFontString(nil, "ARTWORK", AM.FontOr("SystemFont_Shadow_Huge1", "GameFontNormalHuge"))
	panel.SelectedTreeLabel:SetPoint("BOTTOM", panel.SelectedTreeIcon, "TOP", 0, 32)
	panel.SpentPoints = CreateFrame("Frame", nil, panel)
	panel.SpentPoints:SetSize(30, 30)
	panel.SpentPoints:SetPoint("CENTER", panel.SelectedTreeIcon, "BOTTOM", 0, -3)
	panel.SpentPoints:SetFrameLevel(panel:GetFrameLevel() + 25)
	panel.SpentPoints.Background = panel.SpentPoints:CreateTexture(nil, "BACKGROUND", nil, 1)
	panel.SpentPoints.Background:SetPoint("CENTER")
	SetAtlasOr(panel.SpentPoints.Background, "Legacy-Tree-Frame-level-circle", true)
	panel.SpentPoints.Text = panel.SpentPoints:CreateFontString(nil, "ARTWORK", AM.FontOr("SystemFont_Huge2", "GameFontHighlightHuge"))
	panel.SpentPoints.Text:SetPoint("CENTER", 0, -1)
	panel.SpentPoints.Text:SetTextColor(1, 1, 1)

	-- Bottom: whose data and when it was recorded (instead of the Apply button)
	panel.Status = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	panel.Status:SetPoint("BOTTOM", 0, 14)

	panel.Empty = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	panel.Empty:SetPoint("CENTER")
	panel.Empty:SetWidth(500)
end

function AM:LegacyWindowRefresh()
	if not frame or not frame:IsShown() then return end
	local c = AltMasterDB.chars[frame.char.guid] or frame.char
	frame.char = c
	local page, panel = frame.Page, frame.Page.Panel
	local legacy = c.legacy
	local ui = UI()

	frame:SetTitle((LEGACY_TREE_FRAME_TITLE or "Legacy") .. " - " .. (c.name or "?"))
	AM.SetClassIcon(frame:GetPortrait(), c.class)

	for _, b in ipairs(panel.talentButtons) do b:Hide() end
	for _, l in ipairs(panel.lines) do l:Hide() end
	for _, a in ipairs(panel.arrows) do a:Hide() end

	-- Legacy Points available and level
	local available, cap, level = AM.LegacyPoints(c)
	available = available or 0
	page.Summary.max = cap
	local amount = LEGACY_POINTS_AMOUNT and LEGACY_POINTS_AMOUNT:format(available) or tostring(available)
	if available > 0 then amount = "|cff20ff20" .. amount .. "|r" end
	page.Summary.Label:SetText(LEGACY_POINTS_AVAILABLE and LEGACY_POINTS_AVAILABLE:format(amount) or ("Legacy Points available: " .. amount))
	-- Points left to spend: glowing bar and a note under it
	page.Summary.Glow:SetShown(available > 0)
	page.Summary.Note:SetText(available > 0 and string.format("|cff20ff20%d %s to spend|r", available, available == 1 and "point" or "points") or "")
	page.Summary.Shield.Points:SetText(level or "?")

	-- Tree cards
	if not (legacy and legacy.trees[state.tree]) then state.tree = 1 end
	for i, card in ipairs(page.cards) do
		SetAtlasOr(card.Icon, TREES[i].atlas)
		local tree = legacy and legacy.trees[i]
		card.spent = tree and tree.total
		card.SelectedGlow:SetShown(i == state.tree)
		card.Icon:SetDesaturated(tree == nil)
	end

	local tree = legacy and legacy.trees[state.tree]
	local layout = tree and AltMasterDB.talentTrees[tree.treeID]
	SetAtlasOr(panel.SelectedTreeIcon.Icon, TREES[state.tree].atlas)
	panel.SelectedTreeLabel:SetText(TREES[state.tree].name())
	panel.SpentPoints.Text:SetText(tree and tree.total or 0)

	if not layout then
		panel.Status:SetText("")
		panel.Empty:SetText("Legacy trees not recorded yet.\nLog in once with " .. AM.ColoredName(c) .. ".")
		panel.Empty:Show()
		return
	end
	panel.Empty:Hide()

	local byID, pos = {}, {}
	for _, node in ipairs(layout.nodes) do
		byID[node.id] = node
		pos[node.id] = { (node.x or 0) / 10, -(node.y or 0) / 10 }
	end
	for i, node in ipairs(layout.nodes) do
		local b = panel.talentButtons[i]
		if not b then
			b = ui.CreateTalentButton(panel.ButtonsParent)
			b:SetFrameLevel(panel.ButtonsParent:GetFrameLevel() + 5)
			-- Legacy talents show "rank/max" in white at the bottom right corner
			b.SpendText:ClearAllPoints()
			b.SpendText:SetPoint("CENTER", b, "BOTTOMRIGHT", 0, 0)
			b.SpendBox = b:CreateTexture(nil, "OVERLAY", nil, -1)
			b.SpendBox:SetSize(36, 18)
			b.SpendBox:SetPoint("CENTER", b.SpendText, "CENTER")
			b.SpendBox:SetColorTexture(0, 0, 0, 0.75)
			panel.talentButtons[i] = b
		end
		b.node = node
		b.rank = tree.ranks[node.id] or 0
		b:ClearAllPoints()
		b:SetPoint("CENTER", panel.ButtonsParent, "TOPLEFT", pos[node.id][1], pos[node.id][2])
		b.Icon:SetTexture(node.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
		-- Same rule as the Talents window: only talents with points in them are colored
		ui.ApplyState(b, b.rank, node.max or 1, false)
		b.SpendText:SetText(string.format("%d/%d", b.rank, node.max or 1))
		b.SpendText:SetTextColor(1, 1, 1)
		b:Show()
	end

	local n = 0
	for _, node in ipairs(layout.nodes) do
		for _, target in ipairs(node.edges or {}) do
			if byID[target] then
				n = n + 1
				local from, to = pos[node.id], pos[target]
				ui.DrawArrow(panel, n, from[1], from[2], to[1], to[2], (tree.ranks[node.id] or 0) >= (node.max or 1))
			end
		end
	end

	local status = AM:IsCurrent(c) and "|cff20ff20Online|r" or ("Recorded " .. AM.FormatAgo(legacy.scanned))
	panel.Status:SetText(string.format("%s   ·   %d Legacy Points spent   ·   %s", AM.ColoredName(c), legacy.spent or 0, status) .. AM.RespecStatus(c, "legacy"))
end

function AM:ShowLegacyWindow(char)
	if not frame then CreateLegacyWindow() end
	frame.char = char
	frame:Show()
	frame:Raise()
	self:LegacyWindowRefresh()
end

---------------------------------------------------------------------------
-- The game's Legacy window (Blizzard_LegacySystem), for the logged-in character
---------------------------------------------------------------------------
local TREE_PAGE = 3 -- its tabs: rewards, challenges, tree
local hooked

-- Shows it on the Legacy Tree page, above AltMaster. Returns false when it cannot be opened: in
-- combat, or before the character has the Legacy system.
local function ShowGameWindow()
	if InCombatLockdown() or not ToggleLegacySystemUI then return false end
	if not (LegacySystemFrame and LegacySystemFrame:IsShown()) then ToggleLegacySystemUI() end
	local f = LegacySystemFrame
	if not (f and f:IsShown()) then return false end
	EventRegistry:TriggerEvent("Legacy.SelectPage", TREE_PAGE)
	if not hooked then
		hooked = true
		f:HookScript("OnHide", function()
			-- Deferred so the same ESC key press does not also close AltMaster
			C_Timer.After(0, function()
				if not f:IsShown() then AM.SetGameWindowAbove("legacy", false) end
			end)
		end)
	end
	AM.SetGameWindowAbove("legacy", true)
	if AM.frame then AM.frame:Raise() end
	f:Raise()
	return true
end

-- Logged-in character: the game's own window. Any other one: AltMaster's, from the saved data.
function AM:OpenLegacy(char)
	if self:IsCurrent(char) and ShowGameWindow() then return end
	self:ShowLegacyWindow(char)
end
