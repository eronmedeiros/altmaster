-- AltMaster: Talents window (read-only)
-- The game's Talents window only shows the logged-in character, so AltMaster rebuilds it from
-- the saved data (see AM:ScanTalents), following the game's Forever ("Camelot") layout:
-- three talent trees side by side over the class background, tree headers with the points
-- spent in each tree, square talent buttons with their rank, arrows between talents,
-- Primary/Secondary tabs and the unspent points box.
local _, AM = ...

local FRAME_W, FRAME_H = 1218, 708     -- PlayerSpellsFrame talentsWidth / talentsHeight
local TALENTS_W, TALENTS_H = 1212, 681 -- its TalentsFrame
local BOTTOM_PADDING = 40
-- Base pan offset (49, 24) minus the class offset (60, 31), as in ClassTalentsFrameMixin
local PAN_X, PAN_Y = 49 - 60, 24 - 31
local BUTTON_SIZE, ICON_SIZE = 40, 36
local HEADER_X, HEADER_Y, HEADER_SPACING = 140, -100, 400

local ART = {
	shadow = "talents-node-square-shadow",
	maxed = "talents-node-square-yellow",
	selectable = "talents-node-square-green",
	disabled = "talents-node-square-gray",
}

local frame
local state = { group = nil }

local SetAtlasOr = AM.SetAtlasOr

---------------------------------------------------------------------------
-- Talent buttons
---------------------------------------------------------------------------
local function TalentTooltip(self)
	local node = self.node
	if not node then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if node.spell then
		GameTooltip:SetSpellByID(node.spell)
	else
		GameTooltip:AddLine(node.name or "?")
	end
	local rankFormat = TALENT_BUTTON_TOOLTIP_RANK_FORMAT or "Rank %s/%s"
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(rankFormat:format(self.rank or 0, node.max or 1), 1, 1, 1)
	GameTooltip:Show()
end

local function CreateTalentButton(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(BUTTON_SIZE, BUTTON_SIZE)
	b.Shadow = b:CreateTexture(nil, "BACKGROUND")
	b.Shadow:SetPoint("CENTER")
	SetAtlasOr(b.Shadow, ART.shadow, true)
	b.Icon = b:CreateTexture(nil, "ARTWORK")
	b.Icon:SetSize(ICON_SIZE, ICON_SIZE)
	b.Icon:SetPoint("CENTER")
	b.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b.DisabledOverlay = b:CreateTexture(nil, "ARTWORK", nil, 1)
	b.DisabledOverlay:SetSize(ICON_SIZE, ICON_SIZE)
	b.DisabledOverlay:SetPoint("CENTER")
	b.DisabledOverlay:SetColorTexture(0, 0, 0, 1)
	b.StateBorder = b:CreateTexture(nil, "OVERLAY")
	b.StateBorder:SetPoint("CENTER")
	b.SpendText = b:CreateFontString(nil, "OVERLAY", AM.FontOr("SystemFont16_Shadow_ThickOutline", "NumberFontNormal"))
	b.SpendText:SetPoint("BOTTOM", 11, 4)
	b.SpendText:SetJustifyH("CENTER")
	b:SetScript("OnEnter", TalentTooltip)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:SetScript("OnClick", function(self)
		if self.node and self.node.spell and IsModifiedClick("CHATLINK") then
			local link = C_Spell.GetSpellLink(self.node.spell)
			if link then ChatEdit_InsertLink(link) end
		end
	end)
	return b
end

-- Visual state: maxed = yellow, partly spent = green, no points in it = grey and dimmed.
-- (A saved copy: talents that could be bought are not shown green; points left to spend
-- are shown by the unspent points box instead.)
local function ApplyState(b, rank, max, available)
	local border, r, g, bl, dimmed
	if rank >= max then
		border, r, g, bl = ART.maxed, 1, 0.82, 0
	elseif rank > 0 or available then
		border, r, g, bl = ART.selectable, 0.1, 1, 0.1
	else
		border, r, g, bl, dimmed = ART.disabled, 0.5, 0.5, 0.5, true
	end
	SetAtlasOr(b.StateBorder, border, true)
	b.SpendText:SetTextColor(r, g, bl)
	b.SpendText:SetText(rank)
	b.Icon:SetDesaturated(dimmed and true or false)
	b.DisabledOverlay:SetAlpha(0.25)
	b.DisabledOverlay:SetShown(dimmed and true or false)
end

---------------------------------------------------------------------------
-- Tree headers (icon in a ring, points spent, tree name)
---------------------------------------------------------------------------
local function CreateTreeHeader(parent)
	local h = CreateFrame("Frame", nil, parent)
	h:SetSize(48, 48)
	h.Icon = h:CreateTexture(nil, "BACKGROUND")
	h.Icon:SetSize(36, 36)
	h.Icon:SetPoint("CENTER", -3, 3)
	h.IconMask = h:CreateMaskTexture()
	h.IconMask:SetSize(40, 40)
	h.IconMask:SetPoint("CENTER", -2, 2)
	h.IconMask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	h.Icon:AddMaskTexture(h.IconMask)
	h.MainRing = h:CreateTexture(nil, "ARTWORK")
	h.MainRing:SetPoint("CENTER", h.Icon, "CENTER")
	SetAtlasOr(h.MainRing, "Talents-Main-Ring-c60", true)
	h.TextBackground = h:CreateTexture(nil, "ARTWORK", nil, 1)
	h.TextBackground:SetPoint("CENTER", 14, -12)
	SetAtlasOr(h.TextBackground, "talents-main-ring-box-c60", true)
	h.Text = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	h.Text:SetPoint("CENTER", h.TextBackground, "CENTER")
	h.Name = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	h.Name:SetPoint("LEFT", 54, 2)
	h.Divider = h:CreateTexture(nil, "ARTWORK")
	h.Divider:SetPoint("BOTTOM", 60, -20)
	SetAtlasOr(h.Divider, "Talents-small-divider-c60", true)
	return h
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function CreateSpecTab(parent, index, label)
	local tab = CreateFrame("Button", nil, parent, "PanelTopTabButtonTemplate")
	tab:SetID(index)
	tab.label = label
	tab:SetScript("OnClick", function(self)
		if not self.locked then
			state.group = self:GetID()
			AM:TalentWindowRefresh()
		end
	end)
	tab:SetScript("OnEnter", function(self)
		if not self.locked then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(TALENT_SPEC_LOCKED or "Dual specialization not learned")
		GameTooltip:Show()
	end)
	tab:SetScript("OnLeave", GameTooltip_Hide)
	return tab
end

local function ShowExport(text)
	StaticPopupDialogs.ALTMASTER_TALENT_EXPORT = StaticPopupDialogs.ALTMASTER_TALENT_EXPORT or {
		text = "Talent loadout (Ctrl+C to copy):",
		button1 = CLOSE or "Close",
		hasEditBox = true,
		editBoxWidth = 350,
		OnShow = function(self, data)
			local box = self.editBox or self.EditBox
			box:SetText(data or "")
			box:HighlightText()
			box:SetFocus()
		end,
		EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
	StaticPopup_Show("ALTMASTER_TALENT_EXPORT", nil, nil, text)
end

local function CreateTalentWindow()
	local f = AM.CreateChildWindow("AltMasterTalentFrame", FRAME_W, FRAME_H, "talents")
	frame = f

	local tf = CreateFrame("Frame", nil, f)
	tf:SetSize(TALENTS_W, TALENTS_H)
	tf:SetPoint("BOTTOM", 0, 4)
	f.TalentsFrame = tf

	tf.Background = tf:CreateTexture(nil, "BACKGROUND")
	tf.Background:SetHeight(701)
	tf.Background:SetPoint("BOTTOMLEFT")
	tf.Background:SetPoint("BOTTOMRIGHT")
	if not SetAtlasOr(tf.Background, "Talents-Background-c60") then tf.Background:SetColorTexture(0.05, 0.05, 0.05, 1) end

	tf.ClassBackground = tf:CreateTexture(nil, "BACKGROUND", nil, 1)
	tf.ClassBackground:SetPoint("TOPLEFT", tf.Background, "TOPLEFT", 0, -70)
	tf.ClassBackground:SetPoint("BOTTOMRIGHT", tf.Background, "BOTTOMRIGHT", 0, 36)

	tf.BackgroundBorder = tf:CreateTexture(nil, "BORDER")
	tf.BackgroundBorder:SetPoint("TOPLEFT", tf.ClassBackground, "TOPLEFT", -2, 4)
	tf.BackgroundBorder:SetPoint("BOTTOMRIGHT", tf.ClassBackground, "BOTTOMRIGHT", 2, -4)
	SetAtlasOr(tf.BackgroundBorder, "Talents-inner-frame-c60")

	tf.DividerHorizontalLeft = tf:CreateTexture(nil, "BORDER", nil, 1)
	SetAtlasOr(tf.DividerHorizontalLeft, "Talents-divider-left-c60", true)
	tf.DividerHorizontalLeft:SetPoint("RIGHT", tf.BackgroundBorder, "CENTER")
	tf.DividerHorizontalLeft:SetPoint("TOP", tf.BackgroundBorder, "TOP", 0, -4)
	tf.DividerHorizontalRight = tf:CreateTexture(nil, "BORDER", nil, 1)
	SetAtlasOr(tf.DividerHorizontalRight, "Talents-divider-right-c60", true)
	tf.DividerHorizontalRight:SetPoint("LEFT", tf.BackgroundBorder, "CENTER")
	tf.DividerHorizontalRight:SetPoint("TOP", tf.BackgroundBorder, "TOP", 0, -4)
	tf.DividerVerticalLeft = tf:CreateTexture(nil, "BORDER", nil, 1)
	SetAtlasOr(tf.DividerVerticalLeft, "Talents-divider-vertical-c60", true)
	tf.DividerVerticalLeft:SetPoint("TOP", tf.DividerHorizontalLeft, "CENTER", 95, -60)
	tf.DividerVerticalRight = tf:CreateTexture(nil, "BORDER", nil, 1)
	SetAtlasOr(tf.DividerVerticalRight, "Talents-divider-vertical-c60", true)
	tf.DividerVerticalRight:SetPoint("TOP", tf.DividerHorizontalRight, "CENTER", -95, -60)

	-- Talent buttons and arrows
	local buttons = CreateFrame("Frame", nil, tf)
	buttons:SetPoint("TOPLEFT", 0, 0)
	buttons:SetPoint("BOTTOMRIGHT", 0, BOTTOM_PADDING)
	buttons:SetFrameLevel(tf:GetFrameLevel() + 10)
	tf.ButtonsParent = buttons
	tf.talentButtons, tf.lines, tf.arrows, tf.headers = {}, {}, {}, {}

	-- Primary / Secondary tabs above the border
	tf.tabs = {
		CreateSpecTab(tf, 1, DUAL_SPEC_PRIMARY or "Primary"),
		CreateSpecTab(tf, 2, DUAL_SPEC_SECONDARY or "Secondary"),
	}
	tf.tabs[1]:SetPoint("BOTTOMLEFT", tf.BackgroundBorder, "TOPLEFT", 70, -4)
	tf.tabs[2]:SetPoint("LEFT", tf.tabs[1], "RIGHT", 4, 0)
	for _, tab in ipairs(tf.tabs) do tab:SetFrameLevel(buttons:GetFrameLevel() + 20) end

	-- "Active" label (top center), unspent points box (top right)
	local top = CreateFrame("Frame", nil, tf)
	top:SetAllPoints()
	top:SetFrameLevel(buttons:GetFrameLevel() + 20)
	tf.ActiveLabel = top:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	tf.ActiveLabel:SetPoint("TOP", tf.BackgroundBorder, "TOP", 0, -24)
	tf.CurrencyBorder = top:CreateTexture(nil, "ARTWORK")
	tf.CurrencyBorder:SetPoint("TOPRIGHT", tf.BackgroundBorder, "TOPRIGHT", -20, -6)
	if not SetAtlasOr(tf.CurrencyBorder, "Talents-Square-Box-c60", true) then tf.CurrencyBorder:SetSize(48, 36) end
	tf.UnspentLabel = top:CreateFontString(nil, "OVERLAY", AM.FontOr("SystemFont_Shadow_Med1", "GameFontNormal"))
	tf.UnspentLabel:SetPoint("RIGHT", tf.CurrencyBorder, "LEFT", -6, 0)
	tf.UnspentLabel:SetText(UNSPENT_POINTS or "Unspent Points")
	tf.UnspentLabel:SetTextColor(1, 0.82, 0)
	tf.CurrencyAmount = top:CreateFontString(nil, "OVERLAY", AM.FontOr("Game32Font_Shadow2", "GameFontNormalHuge"))
	tf.CurrencyAmount:SetPoint("CENTER", tf.CurrencyBorder, "CENTER")

	-- Bottom: what is shown and when it was recorded (instead of the Apply button)
	tf.Status = top:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	tf.Status:SetPoint("BOTTOM", tf.Background, "BOTTOM", 0, 12)
	tf.ExportButton = AM.CreateButton(top, "Copy loadout", 120, function()
		if tf.export then ShowExport(tf.export) end
	end)
	tf.ExportButton:SetPoint("BOTTOMRIGHT", tf.Background, "BOTTOMRIGHT", -40, 8)
	tf.ExportButton:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("Copy loadout")
		GameTooltip:AddLine("Shows this talent loadout as text, ready to copy and import in the game's Talents window.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	tf.ExportButton:SetScript("OnLeave", GameTooltip_Hide)

	-- Opens the same character's Legacy trees
	tf.LegacyButton = AM.CreateButton(top, LEGACY_TREE_FRAME_TITLE or "Legacy Points", 120, function()
		AM:ShowLegacyWindow(frame.char)
	end)
	tf.LegacyButton:SetPoint("BOTTOMLEFT", tf.Background, "BOTTOMLEFT", 40, 8)

	tf.Empty = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	tf.Empty:SetPoint("CENTER", tf.ClassBackground, "CENTER")
	tf.Empty:SetWidth(600)
end

-- Arrow from one talent to another, stopping at the edge of the target's square
local function DrawArrow(tf, index, x1, y1, x2, y2, active)
	local line = tf.lines[index]
	if not line then
		line = tf.ButtonsParent:CreateLine(nil, "ARTWORK")
		line:SetThickness(6)
		tf.lines[index] = line
		local head = tf.ButtonsParent:CreateTexture(nil, "ARTWORK", nil, 2)
		tf.arrows[index] = head
	end
	local head = tf.arrows[index]
	local angle = math.atan2(y1 - y2, x1 - x2)
	local c, s = math.cos(angle), math.sin(angle)
	local reach = (BUTTON_SIZE / 2) / math.max(math.abs(c), math.abs(s), 0.01) + 2
	local ex, ey = x2 + c * reach, y2 + s * reach
	if not SetAtlasOr(line, active and "talents-arrow-line-yellow" or "talents-arrow-line-gray") then
		line:SetColorTexture(active and 1 or 0.5, active and 0.82 or 0.5, active and 0 or 0.5, 1)
	end
	SetAtlasOr(head, active and "talents-arrow-head-yellow" or "talents-arrow-head-gray", true)
	line:SetStartPoint("TOPLEFT", tf.ButtonsParent, x1, y1)
	line:SetEndPoint("TOPLEFT", tf.ButtonsParent, ex, ey)
	head:ClearAllPoints()
	head:SetPoint("CENTER", tf.ButtonsParent, "TOPLEFT", ex, ey)
	head:SetRotation(angle - math.pi / 2)
	line:Show()
	head:Show()
end

local function NodePosition(node)
	return (node.x or 0) / 10 - PAN_X, -(node.y or 0) / 10 + PAN_Y
end

function AM:TalentWindowRefresh()
	if not frame or not frame:IsShown() then return end
	local c = AltMasterDB.chars[frame.char.guid] or frame.char
	frame.char = c
	local tf = frame.TalentsFrame
	local talents = c.talents
	local layout = talents and AltMasterDB.talentTrees[talents.treeID]

	frame:SetTitle(TALENTS .. " - " .. (c.name or "?"))
	AM.SetClassIcon(frame:GetPortrait(), c.class)

	local classFile = (c.class or ""):lower()
	if not SetAtlasOr(tf.ClassBackground, "talent-background-" .. classFile) then
		tf.ClassBackground:SetColorTexture(0.08, 0.08, 0.1, 1)
	end

	for _, b in ipairs(tf.talentButtons) do b:Hide() end
	for _, l in ipairs(tf.lines) do l:Hide() end
	for _, a in ipairs(tf.arrows) do a:Hide() end
	for _, h in ipairs(tf.headers) do h:Hide() end

	if not layout then
		for _, tab in ipairs(tf.tabs) do tab:Hide() end
		tf.ActiveLabel:Hide()
		tf.CurrencyAmount:SetText("")
		tf.ExportButton:Hide()
		tf.Status:SetText("")
		tf.Empty:SetText("Talents not recorded yet.\nLog in once with " .. AM.ColoredName(c) .. ".")
		tf.Empty:Show()
		return
	end
	tf.Empty:Hide()

	local numGroups = talents.numGroups or 1
	local group = state.group or talents.active or 1
	if not talents.specs[group] then group = talents.active or 1 end
	state.group = group
	local spec = talents.specs[group] or { ranks = {}, avail = {}, spent = {} }

	-- Tabs: checkmark on the active one, lock when dual spec is not learned
	local check = CreateAtlasMarkup("Talents-Checkmark-c60", 20, 15)
	local lock = CreateAtlasMarkup("Talents-lock-c60", 10, 14)
	for i, tab in ipairs(tf.tabs) do
		tab.locked = i > numGroups or not talents.specs[i]
		local text = tab.label
		if i == talents.active then text = text .. " " .. check elseif tab.locked then text = text .. " " .. lock end
		tab:SetText(text)
		PanelTemplates_TabResize(tab, 20)
		if i == group then PanelTemplates_SelectTab(tab) else PanelTemplates_DeselectTab(tab) end
		tab:SetEnabled(not tab.locked)
		tab:Show()
	end
	tf.ActiveLabel:SetShown(numGroups > 1)
	tf.ActiveLabel:SetText(group == talents.active and (TALENT_SPEC_ACTIVE or "Active") or "|cff808080Inactive|r")

	-- Tree headers
	for i, g in ipairs(layout.groups) do
		local h = tf.headers[i]
		if not h then
			h = CreateTreeHeader(tf.ButtonsParent)
			h:SetFrameLevel(tf.ButtonsParent:GetFrameLevel() + 15)
			tf.headers[i] = h
		end
		h:ClearAllPoints()
		h:SetPoint("CENTER", tf.BackgroundBorder, "TOPLEFT", HEADER_X + (i - 1) * HEADER_SPACING, HEADER_Y)
		h.Icon:SetTexture(g.icon)
		h.Name:SetText(g.name or "")
		h.Text:SetText(spec.spent[g.id] or 0)
		h:Show()
	end

	-- Talents
	local byID, pos = {}, {}
	for _, node in ipairs(layout.nodes) do
		byID[node.id] = node
		local x, y = NodePosition(node)
		pos[node.id] = { x, y }
	end
	for i, node in ipairs(layout.nodes) do
		local b = tf.talentButtons[i]
		if not b then
			b = CreateTalentButton(tf.ButtonsParent)
			b:SetFrameLevel(tf.ButtonsParent:GetFrameLevel() + 5)
			tf.talentButtons[i] = b
		end
		b.node = node
		b.rank = spec.ranks[node.id] or 0
		b:ClearAllPoints()
		b:SetPoint("CENTER", tf.ButtonsParent, "TOPLEFT", pos[node.id][1], pos[node.id][2])
		b.Icon:SetTexture(node.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
		ApplyState(b, b.rank, node.max or 1, false)
		b:Show()
	end

	-- Arrows: yellow once the talent they start from is maxed
	local n = 0
	for _, node in ipairs(layout.nodes) do
		for _, target in ipairs(node.edges or {}) do
			if byID[target] then
				n = n + 1
				local from, to = pos[node.id], pos[target]
				local active = (spec.ranks[node.id] or 0) >= (node.max or 1)
				DrawArrow(tf, n, from[1], from[2], to[1], to[2], active)
			end
		end
	end

	tf.CurrencyAmount:SetText(spec.unspent or 0)
	if (spec.unspent or 0) > 0 then tf.CurrencyAmount:SetTextColor(0.1, 1, 0.1) else tf.CurrencyAmount:SetTextColor(1, 1, 1) end
	tf.export = spec.export
	tf.ExportButton:SetShown(spec.export ~= nil)
	local status = AM:IsCurrent(c) and "|cff20ff20Online|r" or ("Recorded " .. AM.FormatAgo(talents.scanned))
	tf.Status:SetText(string.format("%s   ·   %d points spent   ·   %s", AM.ColoredName(c), spec.total or 0, status) .. AM.RespecStatus(c, "talents"))
end

-- Shared with the Legacy window (Windows/LegacyWindow.lua)
AM.TalentUI = {
	CreateTalentButton = CreateTalentButton,
	ApplyState = ApplyState,
	DrawArrow = DrawArrow,
	BUTTON_SIZE = BUTTON_SIZE,
}

function AM:ShowTalentWindow(char)
	if not frame then CreateTalentWindow() end
	if frame.char ~= char then state.group = nil end
	frame.char = char
	frame:Show()
	frame:Raise()
	self:TalentWindowRefresh()
end

-- Points per tree, e.g. "31/20/0", and the tree with the most points
function AM.TalentSummary(c)
	local talents = c and c.talents
	local layout = talents and AltMasterDB.talentTrees[talents.treeID]
	local spec = talents and talents.specs and talents.specs[talents.active or 1]
	if not layout or not spec then return nil end
	local parts, best, bestN = {}, nil, -1
	for _, g in ipairs(layout.groups) do
		local n = spec.spent[g.id] or 0
		table.insert(parts, n)
		if n > bestN then best, bestN = g, n end
	end
	return table.concat(parts, "/"), (bestN > 0) and best or nil, spec, layout
end
