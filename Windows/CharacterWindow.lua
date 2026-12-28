-- AltMaster: character window (equipped items) for any saved character.
--
-- The game's Character window only shows the logged-in character (it reads everything from
-- the "player" unit), so this window rebuilds it from the saved equipment. Layout and art
-- follow the game's World of Warcraft Forever Character window (Blizzard_UIPanels_Game
-- "Camelot" variant):
--   * 631x484 portrait frame: left pane 398 wide (model and gear slots), right pane 233
--   * top strip with "Level N Class", race background behind the model
--   * slots: 8 down the left (Head..Wrist), 8 down the right (Hands..Trinket), weapons at
--     the bottom
--   * right pane: what is known about the character instead of live stats
local _, AM = ...

local FRAME_W, FRAME_H = 631, 484
local LEFT_W, RIGHT_W = 398, 233
local SLOT_GAP = 6

-- Slot names as the game uses them (C_PaperDollInfo.GetInventorySlotInfo); the ID comes from the game
local LEFT_SLOTS = { "HeadSlot", "NeckSlot", "ShoulderSlot", "BackSlot", "ChestSlot", "ShirtSlot", "TabardSlot", "WristSlot" }
local RIGHT_SLOTS = { "HandsSlot", "WaistSlot", "LegsSlot", "FeetSlot", "Finger0Slot", "Finger1Slot", "Trinket0Slot", "Trinket1Slot" }
local BOTTOM_SLOTS = { "MainHandSlot", "SecondaryHandSlot", "RangedSlot" }
-- Used when the game gives no ID for a slot name (C_PaperDollInfo.GetInventorySlotInfo may return nothing)
local SLOT_ID = {
	HeadSlot = 1, NeckSlot = 2, ShoulderSlot = 3, ShirtSlot = 4, ChestSlot = 5, WaistSlot = 6, LegsSlot = 7,
	FeetSlot = 8, WristSlot = 9, HandsSlot = 10, Finger0Slot = 11, Finger1Slot = 12, Trinket0Slot = 13,
	Trinket1Slot = 14, BackSlot = 15, MainHandSlot = 16, SecondaryHandSlot = 17, RangedSlot = 18, TabardSlot = 19,
}

-- How strongly the race art shows through (the game's PAPERDOLL_BACKGROUND_OVERLAY_ALPHA)
local OVERLAY_ALPHA = { HUMAN = 1, DWARF = 0.93, NIGHTELF = 0.5, TROLL = 0.85, ORC = 0.75, SCOURGE = 0.2 }

-- One window per character, so two characters can be compared side by side. Closed windows
-- are kept and reused for the next character.
local windows = {}

local SetAtlasOr = AM.SetAtlasOr

-- Slot ID and empty-slot texture. WoW Forever only has the C_PaperDollInfo version of
-- GetInventorySlotInfo (the global one does not exist there).
local function SlotInfo(slotName)
	local ok, id, texture = pcall(C_PaperDollInfo.GetInventorySlotInfo, slotName)
	if ok and id then return id, texture end
	return SLOT_ID[slotName], nil
end

---------------------------------------------------------------------------
-- Gear slots
---------------------------------------------------------------------------
local function SlotTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if self.amLink then
		GameTooltip:SetHyperlink(self.amLink)
	else
		GameTooltip:SetText(_G[self.amSlotName:upper()] or self.amSlotName)
	end
	GameTooltip:Show()
end

local function SlotClick(self)
	if self.amLink and IsModifiedClick() then HandleModifiedItemClick(self.amLink) end
end

-- AltMaster's item button (UI/Widgets.lua): WoW Forever has no "ItemButtonTemplate"
local function CreateSlot(parent, slotName)
	local b = AM.CreateItemButton(parent, 37)
	b.amSlotName = slotName
	b.amSlotID, b.amEmptyTexture = SlotInfo(slotName)

	-- The game's slot frame behind the button
	b.BorderArt = parent:CreateTexture(nil, "BACKGROUND")
	b.BorderArt:SetPoint("CENTER", b)
	if not SetAtlasOr(b.BorderArt, "UI-Character-Info-GearSlot", true) then b.BorderArt:Hide() end

	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:SetScript("OnClick", SlotClick)
	return b
end

local function FillSlot(b, item)
	b.amLink = item and item.link or nil
	if item then
		b:SetItem({ link = item.link, id = item.id, icon = item.icon, q = item.q })
	else
		b:SetItem({ icon = b.amEmptyTexture })
		b.item = nil
	end
	-- After SetItem: the slot's own tooltip (also for empty slots)
	b:SetScript("OnEnter", SlotTooltip)
end

---------------------------------------------------------------------------
-- Right pane rows (the game's stat category headers and stat lines)
---------------------------------------------------------------------------
local function CreateCategory(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(197, 40)
	f.Background = f:CreateTexture(nil, "BACKGROUND")
	f.Background:SetAllPoints()
	SetAtlasOr(f.Background, "UI-Character-Info-Title", false, function(t) t:SetColorTexture(0.2, 0.15, 0.05, 0.6) end)
	f.Title = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	f.Title:SetPoint("CENTER", 0, 1)
	return f
end

-- The game's stat line (CharacterStatFrameScrollBoxLabelElementTemplate): 187 x 23, its
-- background on every other line, an icon for the resistances
local function CreateLine(parent, index)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(187, 23)
	f.Background = f:CreateTexture(nil, "BACKGROUND")
	f.Background:SetPoint("CENTER")
	SetAtlasOr(f.Background, "UI-Character-Info-Line-Bounce2", true, function(t)
		SetAtlasOr(t, "UI-Character-Info-Line-Bounce", true, function()
			t:SetAllPoints()
			t:SetColorTexture(1, 1, 1, 0.05)
		end)
	end)
	f.Background:SetShown(index % 2 == 1)
	f.Icon = f:CreateTexture(nil, "ARTWORK")
	f.Icon:SetSize(32, 29)
	f.Icon:SetPoint("LEFT", 5, 0)
	f.Icon:Hide()
	f.Label = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	f.Label:SetPoint("LEFT", 11, 0)
	f.Value = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	f.Value:SetPoint("RIGHT", -8, 0)
	f.Value:SetPoint("LEFT", f.Label, "RIGHT", 6, 0)
	f.Value:SetJustifyH("RIGHT")
	f.Value:SetWordWrap(false)
	f:SetScript("OnEnter", function(self)
		local tip = self.tip
		if tip and (tip.tooltip or tip.tooltip2) then
			-- The game's own stat tooltip, as it was recorded
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(tip.tooltip or self.Label:GetText() or "", 1, 1, 1)
			if tip.tooltip2 then GameTooltip:AddLine(tip.tooltip2, nil, nil, nil, true) end
			if tip.tooltip3 then GameTooltip:AddLine(tip.tooltip3, nil, nil, nil, true) end
			GameTooltip:Show()
			return
		end
		if not self.Value:IsTruncated() then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.Value:GetText(), 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", GameTooltip_Hide)
	return f
end

-- sections: { { title = "...", lines = { { label, value, tip = { tooltip=, tooltip2=, tooltip3= } }, ... } }, ... }
-- Returns the height used (the pane scrolls when it is taller than the window).
local function FillStats(pane, sections)
	pane.categories = pane.categories or {}
	pane.lines = pane.lines or {}
	for _, c in ipairs(pane.categories) do c:Hide() end
	for _, l in ipairs(pane.lines) do l:Hide() end

	-- Like the game's list: no space between the sections
	local y, nCat, nLine = 0, 0, 0
	for _, section in ipairs(sections) do
		nCat = nCat + 1
		local cat = pane.categories[nCat] or CreateCategory(pane)
		pane.categories[nCat] = cat
		cat.Title:SetText(section.title)
		cat:ClearAllPoints()
		cat:SetPoint("TOP", 0, y)
		cat:Show()
		y = y - 40
		for i, line in ipairs(section.lines) do
			nLine = nLine + 1
			local row = pane.lines[nLine] or CreateLine(pane, i)
			pane.lines[nLine] = row
			row.Background:SetShown(i % 2 == 1)
			row.Label:ClearAllPoints()
			if line.atlas and pcall(row.Icon.SetAtlas, row.Icon, line.atlas, true) then
				row.Icon:Show()
				row.Label:SetPoint("LEFT", row.Icon, "RIGHT", 5, 0)
			else
				row.Icon:Hide()
				row.Label:SetPoint("LEFT", 11, 0)
			end
			row.Label:SetText(line[1])
			row.Value:SetText(line[2])
			row.tip = line.tip
			row:ClearAllPoints()
			row:SetPoint("TOP", 0, y)
			row:Show()
			y = y - 23
		end
	end
	local height = -y + 8 -- the game's bottom padding
	pane:SetHeight(height)
	if pane.amScroll then
		pane.amScroll:UpdateScrollChildRect()
		local range = pane.amScroll:GetVerticalScrollRange()
		if pane.amScroll:GetVerticalScroll() > range then pane.amScroll:SetVerticalScroll(range) end
		if pane.amScroll.bar then pane.amScroll.bar:SetShown(range > 0) end
	end
	return height
end

---------------------------------------------------------------------------
-- Model
---------------------------------------------------------------------------
-- Gear shown in the window: none while the Inventory module is off
local function ShownGear(c)
	return AM:ModuleEnabled("inventory") and c.equip or {}
end

-- The logged-in character is shown as it is. Other characters: their race and sex,
-- dressed in their saved gear (the game keeps no record of their face, hair or skin).
local function UpdateModel(frame, c)
	local model = frame.Model
	local current = AM:IsCurrent(c)
	local ok = pcall(model.SetUnit, model, "player")
	if ok and not current then
		local gender = c.sex and (c.sex - 2) or 0 -- UnitSex: 2 male, 3 female
		ok = c.raceID ~= nil and pcall(model.SetCustomRace, model, c.raceID, gender)
		if ok then
			pcall(model.Undress, model)
			for _, item in ipairs(ShownGear(c)) do
				if item.link then pcall(model.TryOn, model, item.link) end
			end
		end
	end
	model:SetShown(ok and true or false)
	frame.NoModel:SetShown(not ok)
	if ok then model:SetFacing(0) end
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function CreateCharacterWindow()
	-- AltMasterCharacterFrame, AltMasterCharacterFrame2...
	local name = "AltMasterCharacterFrame" .. (#windows == 0 and "" or tostring(#windows + 1))
	local f = AM.CreateChildWindow(name, FRAME_W, FRAME_H, "character")

	-- Left pane: background, top strip, model and gear
	local left = CreateFrame("Frame", nil, f)
	left:SetWidth(LEFT_W)
	left:SetPoint("TOPLEFT", 0, -20)
	left:SetPoint("BOTTOMLEFT")
	f.LeftPane = left
	left.Background = left:CreateTexture(nil, "BACKGROUND")
	left.Background:SetPoint("TOPLEFT")
	SetAtlasOr(left.Background, "UI-Character-Info-General-BG", true, function(t)
		t:SetAllPoints()
		t:SetColorTexture(0.05, 0.05, 0.05, 0.95)
	end)

	local strip = CreateFrame("Frame", nil, left)
	strip:SetPoint("TOPLEFT")
	strip:SetPoint("TOPRIGHT")
	strip:SetHeight(36)
	strip:SetFrameLevel(left:GetFrameLevel() + 5)
	strip.Rock = strip:CreateTexture(nil, "BACKGROUND")
	strip.Rock:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT")
	strip.Rock:SetHorizTile(true)
	strip.Rock:SetVertTile(true)
	strip.Rock:SetAllPoints()
	strip.Edge = strip:CreateTexture(nil, "BORDER")
	strip.Edge:SetPoint("BOTTOMLEFT")
	strip.Edge:SetPoint("BOTTOMRIGHT")
	if SetAtlasOr(strip.Edge, "_UI-Frame-InnerTopTile", true) then strip.Edge:SetHorizTile(true) end
	strip.Level = strip:CreateFontString(nil, "OVERLAY", AM.FontOr("GameFontNormalMed2Outline", "GameFontNormal"))
	strip.Level:SetPoint("CENTER", 0, -2)
	f.Strip = strip

	-- Model area: race background in four parts (like the game), then the model
	local scene = CreateFrame("Frame", nil, left)
	scene:SetPoint("TOPLEFT", strip, "BOTTOMLEFT")
	scene:SetPoint("TOPRIGHT", strip, "BOTTOMRIGHT")
	scene:SetPoint("BOTTOMRIGHT", left)
	scene:SetFrameLevel(left:GetFrameLevel() + 2)
	f.Scene = scene
	scene.TopLeft = scene:CreateTexture(nil, "BACKGROUND")
	scene.TopLeft:SetPoint("TOPLEFT")
	scene.TopLeft:SetPoint("BOTTOMRIGHT", -79, 129)
	scene.TopRight = scene:CreateTexture(nil, "BACKGROUND")
	scene.TopRight:SetWidth(80)
	scene.TopRight:SetPoint("TOPRIGHT")
	scene.TopRight:SetPoint("BOTTOMRIGHT", 0, 129)
	scene.BotLeft = scene:CreateTexture(nil, "BACKGROUND")
	scene.BotLeft:SetHeight(130)
	scene.BotLeft:SetPoint("BOTTOMLEFT")
	scene.BotLeft:SetPoint("BOTTOMRIGHT", -79, 0)
	scene.BotRight = scene:CreateTexture(nil, "BACKGROUND")
	scene.BotRight:SetSize(80, 130)
	scene.BotRight:SetPoint("BOTTOMRIGHT")
	scene.Overlay = scene:CreateTexture(nil, "BORDER")
	scene.Overlay:SetAllPoints()
	if not SetAtlasOr(scene.Overlay, "UI-Character-Info-RaceBG-Overlay", false) then scene.Overlay:Hide() end

	local model = CreateFrame("DressUpModel", nil, scene)
	model:SetAllPoints()
	model:EnableMouse(true)
	-- Drag to turn the model
	model:SetScript("OnMouseDown", function(self) self.amDragX = GetCursorPosition() end)
	model:SetScript("OnMouseUp", function(self) self.amDragX = nil end)
	model:SetScript("OnUpdate", function(self)
		if not self.amDragX then return end
		local x = GetCursorPosition()
		self:SetFacing((self:GetFacing() or 0) + (x - self.amDragX) * 0.02)
		self.amDragX = x
	end)
	f.Model = model

	f.NoModel = scene:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	f.NoModel:SetPoint("CENTER", 0, 20)
	f.NoModel:SetWidth(200)
	f.NoModel:SetText("The 3D model is only available\nfor the logged-in character.")
	f.NoModel:Hide()

	-- Gear slots, above the model
	local items = CreateFrame("Frame", nil, left)
	f.Items = items
	items:SetAllPoints()
	items:SetFrameLevel(scene:GetFrameLevel() + 10)
	f.slots = {}
	local function Column(names, point, x)
		local prev
		for _, name in ipairs(names) do
			local b = CreateSlot(items, name)
			if prev then
				b:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -SLOT_GAP)
			else
				b:SetPoint(point, left, point, x, -60)
			end
			table.insert(f.slots, b)
			prev = b
		end
	end
	Column(LEFT_SLOTS, "TOPLEFT", 24)
	Column(RIGHT_SLOTS, "TOPRIGHT", -20)

	local rangedShown = true
	local okRanged, shown = pcall(C_PaperDollInfo.IsRangedSlotShown)
	if okRanged then rangedShown = shown and true or false end
	local prev
	for _, name in ipairs(BOTTOM_SLOTS) do
		if name ~= "RangedSlot" or rangedShown then
			local b = CreateSlot(items, name)
			if prev then
				b:SetPoint("TOPLEFT", prev, "TOPRIGHT", SLOT_GAP, 0)
			else
				b:SetPoint("BOTTOM", left, "BOTTOM", -40, 30)
			end
			table.insert(f.slots, b)
			prev = b
		end
	end

	-- Right pane: stone header and the character's details
	local right = CreateFrame("Frame", nil, f)
	right:SetWidth(RIGHT_W)
	right:SetPoint("TOPLEFT", left, "TOPRIGHT")
	right:SetPoint("BOTTOMLEFT", left, "BOTTOMRIGHT")
	right.Background = right:CreateTexture(nil, "BACKGROUND")
	right.Background:SetPoint("TOPLEFT")
	SetAtlasOr(right.Background, "UI-Character-Info-Stat-BG", true, function(t)
		t:SetAllPoints()
		t:SetColorTexture(0.08, 0.07, 0.06, 0.95)
	end)
	right.Stone = right:CreateTexture(nil, "ARTWORK")
	right.Stone:SetPoint("TOPLEFT")
	if not SetAtlasOr(right.Stone, "UI-Character-Info-Stat-StoneBG3", true) then right.Stone:SetSize(RIGHT_W, 85) end
	local divider = CreateFrame("Frame", nil, right)
	divider:SetWidth(11)
	divider:SetPoint("TOPLEFT", 0, -1)
	divider:SetPoint("BOTTOMLEFT")
	divider:SetFrameLevel(items:GetFrameLevel() + 5)
	local dividerArt = divider:CreateTexture(nil, "OVERLAY")
	dividerArt:SetPoint("TOPLEFT", -6, 0)
	dividerArt:SetPoint("BOTTOMLEFT", -6, 0)
	SetAtlasOr(dividerArt, "common-framedivider", true)

	-- Name on the stone header, where the game has its side tabs
	right.Name = right:CreateFontString(nil, "OVERLAY", "GameFontNormalMed3")
	right.Name:SetPoint("CENTER", right.Stone, "CENTER", 0, 0)
	right.Name:SetWidth(RIGHT_W - 30)

	local stats = CreateFrame("Frame", nil, right)
	stats:SetPoint("TOPLEFT", right.Stone, "BOTTOMLEFT")
	stats:SetPoint("BOTTOMRIGHT")
	stats.Border = stats:CreateTexture(nil, "BORDER")
	stats.Border:SetPoint("TOPLEFT", 1, 1)
	stats.Border:SetPoint("BOTTOMRIGHT", -4, 2)
	SetAtlasOr(stats.Border, "common-insideframe", false)
	-- The class picture behind the stats (the game's ClassBackground)
	stats.ClassBackground = stats:CreateTexture(nil, "BACKGROUND")
	stats.ClassBackground:SetPoint("TOPLEFT", 0, 5)

	-- Same place as the game's stat list (CharacterStatsPaneScrollBoxTemplate)
	local scroll = CreateFrame("ScrollFrame", nil, stats)
	scroll:SetPoint("TOPLEFT", 10, -8)
	scroll:SetPoint("BOTTOMRIGHT", -30, 30)
	local scrollLine = stats:CreateTexture(nil, "BORDER")
	scrollLine:SetPoint("TOP", scroll, "BOTTOM")
	if not SetAtlasOr(scrollLine, "UI-Character-Info-ScrollLine", true) then scrollLine:Hide() end
	stats.Content = CreateFrame("Frame", nil, scroll)
	stats.Content:SetSize(RIGHT_W - 40, 10)
	scroll:SetScrollChild(stats.Content)
	stats.Content.amScroll = scroll
	-- The lines scroll with the mouse wheel (and the bar) when there are more than fit
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = self:GetVerticalScrollRange()
		self:SetVerticalScroll(math.max(0, math.min(range, self:GetVerticalScroll() - delta * 45)))
		if range > 0 then self.bar:SetScrollPercentage(self:GetVerticalScroll() / range) end
	end)
	local bar = CreateFrame("EventFrame", nil, stats, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 5, -12)
	bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 0, 0)
	ScrollUtil.InitScrollFrameWithScrollBar(scroll, bar)
	scroll.bar = bar
	f.Stats = stats
	f.RightPane = right

	-- Side tabs and the list page they show (Windows/CharacterTabs.lua)
	AM.CreateCharacterTabs(f)

	-- Only a fully built window is kept for reuse
	table.insert(windows, f)
	return f
end

-- "Level 15 Rogue", the class in its color (the game's PLAYER_LEVEL_NO_SPEC)
local function LevelText(c)
	local color = c.class and C_ClassColor.GetClassColor(c.class)
	local colorStr = color and color:GenerateHexColor() or "ffffffff"
	local ok, text = pcall(string.format, PLAYER_LEVEL_NO_SPEC, c.level or 0, colorStr, c.className or "")
	return ok and text or string.format("Level %d %s", c.level or 0, c.className or "")
end

-- The character's window if it is open (brought to the front), otherwise a new one, placed
-- a little below and right of the last opened one
function AM:ShowCharacterWindow(char)
	local frame, free, last
	for _, f in ipairs(windows) do
		if f:IsShown() then
			if f.char and f.char.guid == char.guid then frame = f end
			if not last or (f.openedAt or 0) > (last.openedAt or 0) then last = f end
		elseif not free then
			free = f
		end
	end
	if frame then
		frame:Raise()
		self:CharacterWindowRefresh(frame)
		return
	end
	frame = free or CreateCharacterWindow()
	frame.modelKey = nil
	frame.char = char
	frame:ClearAllPoints()
	if last then
		frame:SetPoint("TOPLEFT", last, "TOPLEFT", 40, -40)
		-- Turn into a plain position, so moving the last one does not move this one
		local left, top = frame:GetLeft(), frame:GetTop()
		if left and top then
			frame:ClearAllPoints()
			frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
		end
	else
		frame:SetPoint("CENTER", 0, 20)
	end
	frame.openedAt = GetTime()
	frame:Show()
	frame:Raise()
	self:CharacterWindowRefresh(frame)
end

-- One window, or every open one when frame is nil
function AM:CharacterWindowRefresh(frame)
	if not frame then
		for _, f in ipairs(windows) do
			if f:IsShown() then self:CharacterWindowRefresh(f) end
		end
		return
	end
	if not frame:IsShown() or not frame.char then return end
	local c = AltMasterDB.chars[frame.char.guid] or frame.char
	frame.char = c
	local current = self:IsCurrent(c)

	frame:SetTitle(AM.CharacterTabTitle(frame, c))
	local portrait = frame:GetPortrait()
	if current then
		SetPortraitTexture(portrait, "player")
		portrait:SetTexCoord(0, 1, 0, 1)
	else
		AM.SetClassIcon(portrait, c.class)
	end
	frame.Strip.Level:SetText(LevelText(c))
	frame.RightPane.Name:SetText(AM.ColoredName(c))
	local classBG = frame.Stats.ClassBackground
	classBG:SetShown(c.class ~= nil and SetAtlasOr(classBG, string.format("UI-Character-Info-%s-BG", c.class), true))

	-- Race background
	local raceFile = c.raceFile or "Human"
	local path = (DressUpTexturePath and DressUpTexturePath(raceFile)) or ("Interface\\DressUpFrame\\DressUpBackground-" .. raceFile)
	local scene = frame.Scene
	scene.TopLeft:SetTexture(path .. 1)
	scene.TopRight:SetTexture(path .. 2)
	scene.BotLeft:SetTexture(path .. 3)
	scene.BotRight:SetTexture(path .. 4)
	scene.Overlay:SetAlpha(OVERLAY_ALPHA[raceFile:upper()] or 0.85)

	-- Gear
	local bySlot = {}
	for _, item in ipairs(ShownGear(c)) do
		if item.slot then bySlot[item.slot] = item end
	end
	local key = {}
	for _, b in ipairs(frame.slots) do
		local item = b.amSlotID and bySlot[b.amSlotID]
		FillSlot(b, item)
		table.insert(key, item and item.link or "-")
	end

	-- The model is rebuilt only when the character or its gear changes (keeps the rotation)
	key = c.guid .. table.concat(key, ";")
	if frame.modelKey ~= key then
		frame.modelKey = key
		UpdateModel(frame, c)
	end

	-- Side tabs (Windows/CharacterTabs.lua): the recorded stats or equipment sets, or another tab's list
	AM.RefreshCharacterTab(frame, c, FillStats)
end
