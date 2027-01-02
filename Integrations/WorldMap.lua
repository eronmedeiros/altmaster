-- AltMaster: the other characters' faces on the world map, at the place where each one
-- was last seen (recorded by AM:ScanPosition in Core/Scanner.lua). A round button on the map
-- opens a menu to show or hide each character's icon (AltMasterDB.settings.mapHidden).
-- Templates: Integrations/WorldMap.xml (loaded after this file, so the mixins already exist).
local _, AM = ...

local PIN_TEMPLATE = "AltMasterCharacterPinTemplate"
local BUTTON_TEMPLATE = "AltMasterWorldMapButtonTemplate"
local NEARBY = 0.015 -- pins closer than this (map fraction) share one tooltip

local provider, button, buttonLib
local focus -- GUID of the character the map was opened for (AM:ShowOnMap): always shown, with a glow

local function Hidden()
	return AltMasterDB.settings.mapHidden
end

local function SortedOtherChars()
	local list = {}
	for _, c in ipairs(AM:IterateChars()) do
		if not AM:IsCurrent(c) then table.insert(list, c) end
	end
	table.sort(list, function(a, b) return (a.name or "") < (b.name or "") end)
	return list
end

-- Where the character stands on the map that is shown (x, y from 0 to 1), or nil
local function PositionOnMap(c, mapID)
	local p = c.mapPos
	if not p or not mapID then return nil end
	if p.mapID == mapID then return p.x, p.y end
	-- Another map (the continent, a neighbor zone): convert from the world position
	if p.continentID and p.worldX then
		local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, p.continentID, CreateVector2D(p.worldX, p.worldY), mapID)
		if ok and pos then
			local x, y = pos:GetXY()
			if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Face of a character
---------------------------------------------------------------------------
-- The race faces of the character creation screen ("raceicon-human-female")
local RACE_ART_BY_ID = { [95] = "skyborne", [96] = "skyborne" }
local RACE_ART_BY_FILE = { Scourge = "undead" }

local function RaceAtlas(c)
	local key = RACE_ART_BY_ID[c.raceID or 0] or RACE_ART_BY_FILE[c.raceFile or ""] or (c.raceFile and c.raceFile:lower())
	if not key then return nil end
	local atlas = "raceicon-" .. key .. "-" .. (c.sex == 3 and "female" or "male")
	if C_Texture.GetAtlasInfo(atlas) then return atlas end
	return nil
end

-- Race face when the client has one, otherwise the class icon
function AM.SetCharacterFace(texture, c)
	local atlas = RaceAtlas(c)
	if atlas then
		texture:SetTexCoord(0, 1, 0, 1)
		texture:SetAtlas(atlas)
	else
		AM.SetClassIcon(texture, c.class)
	end
end

---------------------------------------------------------------------------
-- Pin
---------------------------------------------------------------------------
AltMasterCharacterPinMixin = CreateFromMixins(MapCanvasPinMixin)

local function CircleMask(frame, inset)
	local mask = frame:CreateMaskTexture()
	mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetPoint("TOPLEFT", inset, -inset)
	mask:SetPoint("BOTTOMRIGHT", -inset, inset)
	return mask
end

function AltMasterCharacterPinMixin:OnLoad()
	self:UseFrameLevelType("PIN_FRAME_LEVEL_GROUP_MEMBER")
	self:SetScalingLimits(1, 1.0, 1.4)
	-- Hover shows a tooltip; clicks go through to the map
	self:SetMouseClickEnabled(false)
	self:SetMouseMotionEnabled(true)

	-- Ring in the class color, the face inside it
	self.Ring = self:CreateTexture(nil, "BORDER")
	self.Ring:SetAllPoints()
	self.Ring:SetColorTexture(1, 1, 1)
	self.Ring:AddMaskTexture(CircleMask(self, 0))

	self.Face = self:CreateTexture(nil, "ARTWORK")
	self.Face:SetPoint("TOPLEFT", 2, -2)
	self.Face:SetPoint("BOTTOMRIGHT", -2, 2)
	self.Face:AddMaskTexture(CircleMask(self, 2))

	-- Glow around the character the map was opened for
	self.Glow = self:CreateTexture(nil, "BACKGROUND")
	self.Glow:SetTexture("Interface\\minimap\\UI-Minimap-Ping-Expand")
	self.Glow:SetBlendMode("ADD")
	self.Glow:SetSize(64, 64)
	self.Glow:SetPoint("CENTER")
	self.Glow:Hide()
	self.Pulse = self.Glow:CreateAnimationGroup()
	self.Pulse:SetLooping("BOUNCE")
	local alpha = self.Pulse:CreateAnimation("Alpha")
	alpha:SetFromAlpha(1)
	alpha:SetToAlpha(0.2)
	alpha:SetDuration(0.6)
end

function AltMasterCharacterPinMixin:OnAcquired(c, x, y)
	self.char = c
	self:SetPosition(x, y)
	self.Ring:SetVertexColor(AM.ClassColor(c.class))
	AM.SetCharacterFace(self.Face, c)
	local focused = c.guid == focus
	self.Glow:SetShown(focused)
	if focused then self.Pulse:Play() else self.Pulse:Stop() end
end

local function AddCharacterLines(c)
	GameTooltip:AddLine(AM.ColoredName(c))
	GameTooltip:AddLine(string.format("Level %s %s %s", c.level or "?", c.race or "", c.className or ""), 1, 1, 1)
	local place = c.zone or ""
	if c.subZone and c.subZone ~= "" and c.subZone ~= place then place = place .. " - " .. AM.PlaceWithTown(c.subZone) end
	if place ~= "" then GameTooltip:AddLine(place, 1, 0.82, 0) end
	GameTooltip:AddLine("Last seen: " .. AM.FormatAgo(c.lastSeen), 0.6, 0.6, 0.6)
end

function AltMasterCharacterPinMixin:OnMouseEnter()
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	AddCharacterLines(self.char)
	-- Other characters standing at the same place (their icons are on top of each other)
	local x, y = self:GetPosition()
	for pin in self:GetMap():EnumeratePinsByTemplate(PIN_TEMPLATE) do
		if pin ~= self and pin.char then
			local px, py = pin:GetPosition()
			if math.abs(px - x) < NEARBY and math.abs(py - y) < NEARBY then
				GameTooltip:AddLine(" ")
				AddCharacterLines(pin.char)
			end
		end
	end
	GameTooltip:Show()
end

function AltMasterCharacterPinMixin:OnMouseLeave()
	GameTooltip:Hide()
end

---------------------------------------------------------------------------
-- Data provider
---------------------------------------------------------------------------
local function CreateProvider()
	local p = CreateFromMixins(MapCanvasDataProviderMixin)

	function p:RemoveAllData()
		self:GetMap():RemoveAllPinsByTemplate(PIN_TEMPLATE)
	end

	function p:RefreshAllData()
		self:RemoveAllData()
		local map = self:GetMap()
		local mapID = map:GetMapID()
		if not mapID or not AM:ModuleEnabled("general") then return end
		local hidden, all = Hidden(), AltMasterDB.settings.mapShowPins
		for _, c in ipairs(SortedOtherChars()) do
			if c.guid == focus or (all and not hidden[c.guid]) then
				local x, y = PositionOnMap(c, mapID)
				if x then map:AcquirePin(PIN_TEMPLATE, c, x, y) end
			end
		end
	end

	return p
end

function AM:RefreshWorldMapPins()
	if provider and provider:GetMap() and WorldMapFrame:IsShown() then
		provider:RefreshAllData()
	end
end

-- Opens the world map where the character was last seen, with its face glowing there (even when the
-- faces are hidden). For the logged-in character, the game's own arrow shows the place.
function AM:ShowOnMap(c)
	local p = c.mapPos
	if not p or not p.mapID then
		AM.Print("No place on the map recorded yet for " .. AM.ColoredName(c) .. ".")
		return
	end
	-- The game does not let addons open its windows in combat
	if InCombatLockdown() then
		AM.Print("The world map cannot be opened from here in combat.")
		return
	end
	if not (OpenWorldMap and WorldMapFrame) then return end
	focus = c.guid
	OpenWorldMap(p.mapID)
	if not WorldMapFrame:IsShown() then focus = nil return end
	self:RefreshWorldMapPins() -- the map may already have been open on this zone
	AM.SetGameWindowAbove("map", true)
	if self.frame then self.frame:Raise() end
	WorldMapFrame:Raise()
end

-- Opens the world map on a place (x, y: 0 to 100), with the game's own map pin there when it allows one
function AM:ShowPlaceOnMap(mapID, x, y)
	if InCombatLockdown() then
		AM.Print("The world map cannot be opened from here in combat.")
		return
	end
	if not (OpenWorldMap and WorldMapFrame) then return end
	if C_Map.SetUserWaypoint and UiMapPoint and C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(mapID) then
		C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, x / 100, y / 100))
	end
	OpenWorldMap(mapID)
	if not WorldMapFrame:IsShown() then return end
	AM.SetGameWindowAbove("map", true)
	if self.frame then self.frame:Raise() end
	WorldMapFrame:Raise()
end

-- The map button and the faces belong to the General module
function AM:UpdateWorldMap()
	if button then
		button:SetShown(self:ModuleEnabled("general"))
		button:Refresh()
		if buttonLib and buttonLib.SetPoints then buttonLib.SetPoints() end
	end
	self:RefreshWorldMapPins()
end

---------------------------------------------------------------------------
-- Map button and its menu
---------------------------------------------------------------------------
AltMasterWorldMapButtonMixin = {}

function AltMasterWorldMapButtonMixin:OnLoad()
	self:RegisterForClicks("LeftButtonUp", "RightButtonUp")
end

-- Dimmed icon while the faces are hidden (also called by Krowi_WorldMapButtons on map change)
function AltMasterWorldMapButtonMixin:Refresh()
	local shown = AltMasterDB.settings.mapShowPins
	self.Icon:SetDesaturated(not shown)
	self.Icon:SetAlpha(shown and 1 or 0.6)
end

local function BuildMenu(_, root)
	local hidden = Hidden()
	local chars = SortedOtherChars()
	root:CreateTitle("AltMaster: characters on the map")

	if #chars == 0 then
		root:CreateTitle("|cff999999No other characters recorded yet|r")
		return
	end

	for _, c in ipairs(chars) do
		local guid = c.guid
		local text = string.format("%s |cff999999(%s)|r", AM.ColoredName(c), c.level or "?")
		local item = root:CreateCheckbox(text, function() return not hidden[guid] end, function()
			hidden[guid] = (not hidden[guid]) or nil
			AM:RefreshWorldMapPins()
		end)
		if not c.mapPos then
			item:SetEnabled(false)
			item:SetTooltip(function(tooltip)
				GameTooltip_SetTitle(tooltip, "No location yet")
				GameTooltip_AddNormalLine(tooltip, "Log in with this character once to record where it is.")
			end)
		end
	end

	root:CreateDivider()
	root:CreateButton("Show all", function()
		wipe(hidden)
		AM:RefreshWorldMapPins()
		return MenuResponse.Refresh
	end)
	root:CreateButton("Hide all", function()
		for _, c in ipairs(chars) do hidden[c.guid] = true end
		AM:RefreshWorldMapPins()
		return MenuResponse.Refresh
	end)
end

-- Left click: show or hide every face at once. Right click: the menu (one checkbox per character)
function AltMasterWorldMapButtonMixin:OnClick(mouse)
	if mouse == "RightButton" then
		GameTooltip:Hide()
		MenuUtil.CreateContextMenu(self, BuildMenu)
		return
	end
	local settings = AltMasterDB.settings
	settings.mapShowPins = not settings.mapShowPins
	PlaySound(settings.mapShowPins and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
		or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
	self:Refresh()
	AM:RefreshWorldMapPins()
	if GameTooltip:GetOwner() == self then self:OnEnter() end
end

function AltMasterWorldMapButtonMixin:OnEnter()
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip_SetTitle(GameTooltip, "AltMaster")
	local shown = AltMasterDB.settings.mapShowPins
	GameTooltip:AddLine(shown and "Characters are shown on the map" or "Characters are hidden on the map",
		shown and 0.2 or 1, shown and 1 or 0.4, shown and 0.2 or 0.4)
	GameTooltip:AddLine(" ")
	GameTooltip:AddDoubleLine("Left-click", shown and "Hide characters" or "Show characters", 0.4, 0.8, 1, 1, 1, 1)
	GameTooltip:AddDoubleLine("Right-click", "Choose characters", 0.4, 0.8, 1, 1, 1, 1)
	GameTooltip:Show()
end

local function CreateButton()
	-- Stack with the other addons' map buttons (Questie, RareScanner...) when their library is loaded
	local lib = LibStub and LibStub("Krowi_WorldMapButtons-1.4", true)
	if lib then
		buttonLib = lib
		return lib:Add(BUTTON_TEMPLATE, "BUTTON")
	end
	-- Otherwise below the game's map pin button, in the top left corner of the map
	local b = CreateFrame("Button", "AltMasterWorldMapButton", WorldMapFrame, BUTTON_TEMPLATE)
	b:SetPoint("TOPLEFT", WorldMapFrame:GetCanvasContainer(), "TOPLEFT", 3, WorldMapFrame.WorldMapTrackingPinButton and -32 or 0)
	return b
end

local function Setup()
	if provider or not (WorldMapFrame and WorldMapFrame.AddDataProvider and MapCanvasDataProviderMixin) then return end
	provider = CreateProvider()
	WorldMapFrame:AddDataProvider(provider)
	button = CreateButton()
	WorldMapFrame:HookScript("OnHide", function()
		if not focus then return end
		focus = nil
		C_Timer.After(0, function()
			if not focus then AM.SetGameWindowAbove("map", false) end
		end)
	end)
	AM:UpdateWorldMap()
end

AM:On("PLAYER_LOGIN", function()
	if WorldMapFrame then Setup() end
end)

AM:On("ADDON_LOADED", function(_, name)
	if name == "Blizzard_WorldMap" and AM.playerGUID then Setup() end
end)
