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

-- The game's equipment set button (GearSetButtonTemplate): a large icon and a card with the name,
-- which is red when items are missing, and a tick on the set being worn
local function CreateCard(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(193, 44)
	local function Bar(atlas, r, g, bl, a)
		local t = b:CreateTexture(nil, "BACKGROUND")
		t:SetPoint("TOPLEFT", 42, 0)
		SetAtlasOr(t, atlas, false, function() t:SetColorTexture(r, g, bl, a) end)
		t:SetSize(152, 49)
		return t
	end
	Bar("UI-Character-Info-OutfitCard", 0.15, 0.12, 0.08, 0.8)
	b.Hover = Bar("UI-Character-Info-OutfitCard-Hover", 1, 1, 1, 0.1)
	b.Hover:SetDrawLayer("BACKGROUND", 1)
	b.Hover:Hide()
	b.Selected = Bar("UI-Character-Info-OutfitCard-Selected", 1, 0.82, 0, 0.2)
	b.Selected:SetDrawLayer("BACKGROUND", 2)
	b.Check = b:CreateTexture(nil, "BORDER")
	b.Check:SetPoint("RIGHT", -13, 0)
	SetAtlasOr(b.Check, "UI-Character-Info-Icon-Tick", true, function(t)
		t:SetSize(16, 16)
		t:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	end)
	b.Icon = b:CreateTexture(nil, "ARTWORK", nil, -1)
	b.Icon:SetSize(36, 36)
	b.Icon:SetPoint("LEFT", 4, 0)
	local frame = b:CreateTexture(nil, "ARTWORK", nil, 0)
	frame:SetPoint("CENTER", b.Icon)
	if not SetAtlasOr(frame, "UI-Character-Info-OutfitIcon-Frame", true) then frame:Hide() end
	b.Name = b:CreateFontString(nil, "ARTWORK", "GameFontNormalLeft")
	b.Name:SetSize(106, 38)
	b.Name:SetPoint("LEFT", 55, 0)
	b:SetScript("OnEnter", function(self)
		self.Hover:Show()
		local card = self.card
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(card.name, 1, 1, 1)
		GameTooltip:AddLine(card.items, nil, nil, nil, true)
		if card.missing then GameTooltip:AddLine(card.missing, 1, 0.13, 0.13, true) end
		GameTooltip:AddLine(card.hint, 0.6, 0.8, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function(self)
		self.Hover:Hide()
		GameTooltip_Hide()
	end)
	b:SetScript("OnClick", function(self)
		self.card.onClick()
		if self:IsVisible() and self:IsMouseOver() then self:GetScript("OnEnter")(self) end -- the tooltip changed
	end)
	return b
end

local function FillCard(b, card)
	b.card = card
	b.Icon:SetTexture(card.icon)
	b.Name:SetText(card.name)
	b.Name:SetTextColor((card.missing and RED_FONT_COLOR or NORMAL_FONT_COLOR):GetRGB())
	b.Check:SetShown(card.equipped == true)
	b.Selected:SetShown(card.selected == true)
end

-- sections: { { title = "...", lines = { { label, value, tip = { tooltip=, tooltip2=, tooltip3= } }, ... } }, ... }
-- or, for the equipment sets, { cards = { { name=, icon=, equipped=, selected=, items=, missing=, hint=, onClick= }, ... } }
-- Returns the height used (the pane scrolls when it is taller than the window).
local function FillStats(pane, sections)
	pane.categories = pane.categories or {}
	pane.lines = pane.lines or {}
	for _, c in ipairs(pane.categories) do c:Hide() end
	for _, l in ipairs(pane.lines) do l:Hide() end
	pane.cards = pane.cards or {}
	for i = #(sections[1] and sections[1].cards or {}) + 1, #pane.cards do pane.cards[i]:Hide() end

	-- Like the game's list: no space between the sections
	local y, nCat, nLine = 0, 0, 0
	for i, card in ipairs(sections[1] and sections[1].cards or {}) do
		local b = pane.cards[i] or CreateCard(pane)
		pane.cards[i] = b
		FillCard(b, card)
		b:SetPoint("TOPLEFT", 0, y)
		b:Show()
		y = y - 46
	end
	for _, section in ipairs(sections[1] and sections[1].cards and {} or sections) do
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
-- The recorded item with this ID (its link has the enchants), or a plain one
local function FindItem(c, slot, itemID)
	local found
	for _, src in ipairs({ "equip", "bags", "bank" }) do
		for _, item in ipairs(c[src] or {}) do
			if item.id == itemID and item.link and (not found or src == "equip" and item.slot == slot) then found = item end
		end
	end
	if found then return { slot = slot, id = itemID, link = found.link, icon = found.icon, q = found.q } end
	local _, link, quality, icon = AM.ItemInfo(itemID)
	return { slot = slot, id = itemID, link = link or ("item:" .. itemID), icon = icon, q = quality }
end

-- Gear shown in the window: none while the Inventory module is off. In the Equipment Manager list,
-- the set that was clicked (second result: true); otherwise what the character wears.
local function ShownGear(frame, c)
	if not AM:ModuleEnabled("inventory") then return {}, false end
	local set
	if frame.sidebar == "sets" and frame.previewSet then
		for _, s in ipairs(c.equipSets and c.equipSets.sets or {}) do
			if s.name == frame.previewSet then set = s end
		end
	end
	if not set then return c.equip or {}, false end
	local worn, gear = {}, {}
	for _, item in ipairs(c.equip or {}) do worn[item.slot or 0] = item end
	for slot = 1, 19 do
		local itemID = set.items[slot]
		if itemID and itemID > 1 then
			table.insert(gear, FindItem(c, slot, itemID))
		elseif worn[slot] and (not set.ignored or set.ignored[slot]) then
			-- The set leaves this slot as it is (sets recorded before 2.1 do not say which ones)
			table.insert(gear, worn[slot])
		end
	end
	return gear, true
end

-- The logged-in character is shown as it is. The others are drawn from it with another race, dressed
-- in their saved gear.
-- This is the only way the client draws a whole player: models made from a display ID (which would
-- have the right sex) come out white, without textures. So it only works for characters of the
-- logged-in one's sex, and with default face and hair (those of the logged-in one for its race).
local MODEL_FOV = 0.8
local MODEL_HEIGHT, MODEL_WIDTH = 0.88, 0.85 -- most of the area the model takes, without zoom
local MODEL_FEET = 0.14 -- where the feet are, from the bottom: just above the weapon slots
local MODEL_MAX_ZOOM = 3

-- The models of overlapping windows share one depth buffer: a model hidden behind the front window
-- still cuts holes in the front one's. The near clip distance sets where a scene's depths fall, so
-- each window gets half of the one in front of it: all of its model is then behind that one's.
-- The first one is close to the camera: what is nearer than it is cut off (a tauren's muzzle).
local NEAR_CLIP = 0.1 -- of the camera's distance
local modelViews = {}

-- Raise() changes the raised level, not the one of GetFrameLevel
local function WindowLevel(window)
	return window.GetRaisedFrameLevel and window:GetRaisedFrameLevel() or window:GetFrameLevel()
end

local function SortDepths()
	local shown = {}
	for _, view in ipairs(modelViews) do
		if view:IsVisible() then
			view.level = WindowLevel(view.window)
			table.insert(shown, view)
		end
	end
	table.sort(shown, function(a, b) return a.level > b.level end)
	for i, view in ipairs(shown) do view:SetCameraNearClip(view.distance * NEAR_CLIP * 0.5 ^ (i - 1)) end
end

local function CreateModel(parent, window)
	local view = CreateFrame("ModelScene", nil, parent)
	view:SetAllPoints()
	view:SetCameraOrientationByYawPitchRoll(math.pi, 0, 0)
	view:SetCameraFieldOfView(MODEL_FOV)
	view:SetCameraFarClip(1000)
	if view.SetAllowOverlappedModels then view:SetAllowOverlappedModels(true) end
	view.window, view.distance = window, 5
	table.insert(modelViews, view)
	local actor = view:CreateActor(nil, "ModelSceneActorTemplate")
	view.actor = actor

	local box -- the model's size: bottom, top, front, width
	local zoom, lift = 1, 0 -- lift: how far the view was dragged up or down

	-- Zooming narrows the field of view. The camera itself stays: SortDepths counts on its distance
	local function PlaceCamera()
		if not box then return end
		local w, h = view:GetSize()
		if w <= 0 or h <= 0 then w, h = 1, 1 end
		-- The field of view is measured on the diagonal
		local perUnit = 2 * math.tan(MODEL_FOV / 2) / math.sqrt(w * w + h * h)
		local height = box.top - box.bottom
		view.distance = math.max(height / (h * perUnit * MODEL_HEIGHT), box.width / (w * perUnit * MODEL_WIDTH))
			+ math.max(0, box.front) / 2
		local whole = box.bottom + (0.5 - MODEL_FEET) * h * perUnit * view.distance
		-- Towards the chest and head while zooming in
		local near = (1 - 1 / zoom) / (1 - 1 / MODEL_MAX_ZOOM)
		local z = whole + (box.bottom + height * 0.7 - whole) * near + lift
		view:SetCameraFieldOfView(2 * math.atan(math.tan(MODEL_FOV / 2) / zoom))
		view:SetCameraPosition(view.distance, 0, math.max(box.bottom, math.min(box.top, z)))
		SortDepths()
	end

	-- Measures the model, so that all of it fits: a tauren is much larger than a gnome
	local function FitCamera()
		local x1, y1, z1, x2, y2, z2 = actor:GetActiveBoundingBox()
		if type(x1) == "table" then
			x1, y1, z1, x2, y2, z2 = x1.x, x1.y, x1.z, y1.x, y1.y, y1.z
		end
		if not z2 then y1, z1, x2, y2, z2 = -0.5, 0, 0.5, 0.5, 2.1 end
		box = { bottom = z1, top = z2, front = x2, width = y2 - y1 }
		PlaceCamera()
	end

	-- The gear goes on once the body is loaded, and the model is shown once it is dressed
	local function Step(self, elapsed)
		self.waited = self.waited + elapsed
		if self.waited < 0.2 or (not (actor:IsLoaded() and actor:IsGeoReady()) and self.waited < 3) then return end
		self.waited = 0
		if not self.dressed then
			self.dressed = true
			if self.links then -- the logged-in character already wears its gear
				actor:Undress()
				for _, link in ipairs(self.links) do pcall(actor.TryOn, actor, link) end
			end
		else
			self:SetScript("OnUpdate", nil)
			FitCamera()
			actor:SetAlpha(1)
		end
	end

	-- preview: the gear is not what the character wears. Returns false if the client cannot draw it
	function view:SetChar(c, gear, preview)
		-- The model holds either the melee weapons or the ranged one, whichever goes on last: the
		-- ranged one for hunters, the melee ones for the others
		local links, bySlot = {}, {}
		for _, item in ipairs(gear) do bySlot[item.slot or 0] = item.link end
		local ranged = bySlot[INVSLOT_RANGED] and (c.class == "HUNTER" or not bySlot[INVSLOT_MAINHAND])
		for _, item in ipairs(gear) do
			local skip = item.slot == INVSLOT_RANGED and not ranged
				or ranged and (item.slot == INVSLOT_MAINHAND or item.slot == INVSLOT_OFFHAND)
			if item.link and not skip then table.insert(links, item.link) end
		end
		local current = AM:IsCurrent(c)
		local key = c.guid .. table.concat(links)
		if key == self.key and not current then return true end -- already drawn
		self.key = nil
		self:SetScript("OnUpdate", nil)
		if not actor:SetModelByUnit("player", false, true, false, true, false, not current and c.raceID or nil) then return false end
		self.key, self.links, self.dressed, self.waited = key, (preview or not current) and links or nil, false, 0
		if self.guid ~= c.guid then
			self.guid = c.guid
			zoom, lift = 1, 0
		end
		actor:SetAlpha(0)
		actor:SetYaw(0)
		self:SetScript("OnUpdate", Step)
		return true
	end

	-- Left-drag turns the model, right-drag moves it up or down, the mouse wheel zooms
	view:EnableMouse(true)
	view:EnableMouseWheel(true)
	local dragButton, dragX, dragY
	view:SetScript("OnMouseDown", function(_, button)
		dragButton = button
		dragX, dragY = GetCursorPosition()
	end)
	view:SetScript("OnMouseUp", function() dragButton = nil end)
	view:SetScript("OnHide", function() dragButton = nil end)
	view:SetScript("OnMouseWheel", function(_, delta)
		zoom = math.max(1, math.min(MODEL_MAX_ZOOM, zoom * 1.15 ^ delta))
		if zoom == 1 then lift = 0 end -- the whole model again
		PlaceCamera()
	end)
	local turner = CreateFrame("Frame", nil, view)
	turner:SetScript("OnShow", SortDepths)
	turner:SetScript("OnUpdate", function()
		if view.level ~= WindowLevel(window) then SortDepths() end -- a window came to the front
		if not dragButton then return end
		local x, y = GetCursorPosition()
		if dragButton == "LeftButton" then
			actor:SetYaw((actor:GetYaw() or 0) + (x - dragX) * 0.02)
		elseif dragButton == "RightButton" and box then
			local limit = (box.top - box.bottom) / 2
			lift = math.max(-limit, math.min(limit, lift - (y - dragY) * 0.008 / zoom))
			PlaceCamera()
		end
		dragX, dragY = x, y
	end)
	return view
end

local function UpdateModel(frame, c, gear, preview)
	local ok = false
	local sex = c.sex == 2 and "male" or c.sex == 3 and "female"
	local sameSex = c.sex == UnitSex("player")
	-- The generic models of the other characters are an option, off by default
	local off = not AM:IsCurrent(c) and not AltMasterDB.settings.genericModels
	frame.EnableModels:SetShown(off)
	if off then
		if frame.Model then frame.Model:Hide() end
		frame.ModelInfo:Hide()
		frame.NoModel:SetText("The 3D model of other characters is turned off.\n\nYou can turn it on below, or off again with \"3D model of other characters\" in Settings > Appearance.\n\n"
			.. "It is a generic model, with the recorded race and gear but not the real face, hair and skin: Blizzard has no addon API to draw those for a character that is not logged in."
			.. (sex and not sameSex and "\n\nFor the same reason, this one also needs you to be logged in with a " .. sex .. " character." or ""))
		frame.NoModel:Show()
		return
	end
	if AM:IsCurrent(c) or (c.raceID and c.sex and sameSex) then
		if frame.Model == nil then
			local created, view = pcall(CreateModel, frame.Scene, frame)
			frame.Model = created and view or false
		end
		if frame.Model then
			local called, drawn = pcall(frame.Model.SetChar, frame.Model, c, gear, preview)
			ok = called and drawn
		end
	end
	if frame.Model then frame.Model:SetShown(ok) end
	frame.ModelInfo:SetShown(ok and not AM:IsCurrent(c))
	frame.NoModel:SetShown(not ok)
	if not ok then
		frame.NoModel:SetText(sex and not sameSex
			and "Blizzard's addon API can only draw this character while you are logged in with a " .. sex .. " character."
			or "The game cannot draw this character.")
	end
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
	-- The game's crop of the four images: the rest of them is an empty border
	scene.TopLeft:SetTexCoord(0.171875, 1, 0.0392156862745098, 1)
	scene.TopRight:SetTexCoord(0, 0.296875, 0.0392156862745098, 1)
	scene.BotLeft:SetTexCoord(0.171875, 1, 0, 0.62)
	scene.BotRight:SetTexCoord(0, 0.296875, 0, 0.62)
	scene.Overlay = scene:CreateTexture(nil, "BORDER")
	scene.Overlay:SetAllPoints()
	if not SetAtlasOr(scene.Overlay, "UI-Character-Info-RaceBG-Overlay", false) then scene.Overlay:Hide() end

	f.NoModel = scene:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	f.NoModel:SetPoint("CENTER", 0, 20)
	f.NoModel:SetWidth(230)
	f.NoModel:SetWordWrap(true)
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
	-- Under the message of the models turned off
	f.EnableModels = AM.CreateButton(items, "Enable 3D Models", 150, function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		AltMasterDB.settings.genericModels = true
		AM:CharacterWindowRefresh()
		AM:RefreshUI("settings") -- its checkbox, when that tab is open
	end)
	f.EnableModels:SetPoint("TOP", f.NoModel, "BOTTOM", 0, -14)
	f.EnableModels:Hide()

	Column(LEFT_SLOTS, "TOPLEFT", 24)
	Column(RIGHT_SLOTS, "TOPRIGHT", -20)

	-- The game's yellow "i", left of the gloves: why the model is not the character's real look
	local info = CreateFrame("Frame", nil, items)
	info:SetSize(24, 24)
	info:SetPoint("TOPRIGHT", left, "TOPRIGHT", -20 - f.slots[#f.slots]:GetWidth() - 8, -60)
	info:EnableMouse(true)
	local letter = info:CreateTexture(nil, "ARTWORK")
	letter:SetPoint("CENTER")
	letter:SetSize(40, 40) -- the texture has a wide empty border
	letter:SetTexture("Interface\\common\\help-i")
	info:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Generic model")
		GameTooltip:AddLine("This is not the character's exact look. The race and the gear are the recorded ones; the face, hair and skin are not.", 1, 1, 1, true)
		GameTooltip:AddLine("Blizzard has no addon API to draw a character that is not logged in as it really looks.", 1, 1, 1, true)
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Drag: turn  ·  Right-drag: move up or down  ·  Mouse wheel: zoom", 0.6, 0.8, 1, true)
		GameTooltip:Show()
	end)
	info:SetScript("OnLeave", GameTooltip_Hide)
	info:Hide()
	f.ModelInfo = info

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
	right.Background:SetAllPoints() -- stretched over the whole pane, like the game's
	SetAtlasOr(right.Background, "UI-Character-Info-Stat-BG", false, function(t)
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
-- mode (optional): the side tab to show ("buffs"...)
function AM:ShowCharacterWindow(char, mode)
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
		if mode then frame.mode = mode end
		frame:Raise()
		self:CharacterWindowRefresh(frame)
		return
	end
	frame = free or CreateCharacterWindow()
	frame.modelKey = nil
	frame.char = char
	frame.previewSet = nil
	if mode then frame.mode = mode end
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

-- The windows that show the Buffs tab: when the buffs change, and as their time runs
function AM:RefreshBuffWindows()
	for _, f in ipairs(windows) do
		if f:IsShown() and f.mode == "buffs" then self:CharacterWindowRefresh(f) end
	end
end
C_Timer.NewTicker(30, function() AM:RefreshBuffWindows() end)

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
	-- Like the game, not behind the equipment sets
	local setList = frame.mode == "character" and frame.sidebar == "sets"
	classBG:SetShown(not setList and c.class ~= nil and SetAtlasOr(classBG, string.format("UI-Character-Info-%s-BG", c.class), true))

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
	local gear, preview = ShownGear(frame, c)
	for _, item in ipairs(gear) do
		if item.slot then bySlot[item.slot] = item end
	end
	local key = {}
	for _, b in ipairs(frame.slots) do
		local item = b.amSlotID and bySlot[b.amSlotID]
		FillSlot(b, item)
		table.insert(key, item and item.link or "-")
	end

	-- The model is rebuilt only when the character or its gear changes (keeps the rotation)
	key = c.guid .. tostring(AltMasterDB.settings.genericModels) .. table.concat(key, ";")
	if frame.modelKey ~= key then
		frame.modelKey = key
		UpdateModel(frame, c, gear, preview)
	end

	-- Side tabs (Windows/CharacterTabs.lua): the recorded stats or equipment sets, or another tab's list
	AM.RefreshCharacterTab(frame, c, FillStats)
end
