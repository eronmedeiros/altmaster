-- AltMaster: shortcuts to open the window
--   * a floating button the player can turn on, resize and drag anywhere on the screen
--     (AltMasterDB.settings.floatButton);
--   * a key binding (Bindings.xml: Options > Keybindings > AddOns > AltMaster);
--   * an "AltMaster" macro that runs /am, put on the cursor to drop on an action bar
--     (addons cannot create spells, so a macro is the action bar "skill").
local _, AM = ...

AM.BINDING = "ALTMASTER_TOGGLE"
BINDING_HEADER_ALTMASTER = "AltMaster"
BINDING_NAME_ALTMASTER_TOGGLE = "Open or close AltMaster"

local ICON = AM.ICON
local BASE_SIZE = 31 -- drawn like a minimap button at this size, then scaled to the chosen size

---------------------------------------------------------------------------
-- Floating button
---------------------------------------------------------------------------
local button

local function Settings_()
	return AltMasterDB.settings.floatButton
end

local function SavePosition()
	local s, scale = Settings_(), button:GetScale()
	local x, y = button:GetCenter()
	if x and y then s.x, s.y = x * scale, y * scale end
end

local function ApplyPosition()
	local s, scale = Settings_(), button:GetScale()
	button:ClearAllPoints()
	if s.x and s.y then
		button:SetPoint("CENTER", UIParent, "BOTTOMLEFT", s.x / scale, s.y / scale)
	else
		button:SetPoint("CENTER", UIParent, "CENTER", 0, 200 / scale)
	end
end

local function CreateFloatingButton()
	local b = CreateFrame("Button", "AltMasterFloatingButton", UIParent)
	b:SetSize(BASE_SIZE, BASE_SIZE)
	b:SetFrameStrata("MEDIUM")
	b:SetMovable(true)
	b:SetClampedToScreen(true)
	b:SetDontSavePosition(true)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")

	-- Round icon in a gold ring: the same art and layout as the minimap button (Integrations/Minimap.lua)
	local background = b:CreateTexture(nil, "BACKGROUND")
	background:SetSize(20, 20)
	background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	background:SetPoint("TOPLEFT", 7, -5)

	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetSize(18, 18)
	icon:SetTexture(ICON)
	icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
	icon:SetPoint("TOPLEFT", 7, -6)
	local mask = b:CreateMaskTexture()
	mask:SetAllPoints(icon)
	mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	icon:AddMaskTexture(mask)

	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetPoint("TOPLEFT")

	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	-- Pressed: the icon moves down a little, like the game's buttons
	b:SetScript("OnMouseDown", function() icon:SetPoint("TOPLEFT", 8, -7) end)
	b:SetScript("OnMouseUp", function() icon:SetPoint("TOPLEFT", 7, -6) end)

	b:SetScript("OnClick", function(_, mouse)
		if mouse == "RightButton" then
			AM:ShowSidePage("settings")
		else
			AM:Toggle()
		end
	end)
	b:SetScript("OnDragStart", function(self)
		if not Settings_().locked then
			GameTooltip:Hide()
			self:StartMoving()
		end
	end)
	b:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if not Settings_().locked then SavePosition() end
	end)

	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("AltMaster")
		GameTooltip:AddLine("Click: open or close AltMaster", 1, 1, 1)
		GameTooltip:AddLine("Right-click: settings", 1, 1, 1)
		if not Settings_().locked then GameTooltip:AddLine("Drag to move", 0.6, 0.6, 0.6) end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	return b
end

-- Shows, sizes and places the button from the settings (called when an option changes)
function AM:UpdateFloatingButton()
	if not AltMasterDB then return end
	local s = Settings_()
	if not s.show then
		if button then button:Hide() end
		return
	end
	button = button or CreateFloatingButton()
	button:SetScale(math.max(0.2, (s.size or 40) / BASE_SIZE))
	ApplyPosition()
	button:Show()
end

function AM:ResetFloatingButton()
	local s = Settings_()
	s.x, s.y = nil, nil
	self:UpdateFloatingButton()
end

AM:On("PLAYER_LOGIN", function() AM:UpdateFloatingButton() end)

---------------------------------------------------------------------------
-- Key binding
---------------------------------------------------------------------------
-- Text of the keys bound to opening AltMaster ("Not bound" when there is none)
function AM.BindingText()
	local k1, k2 = GetBindingKey(AM.BINDING)
	if not k1 then return nil end
	local text = GetBindingText(k1)
	if k2 then text = text .. ", " .. GetBindingText(k2) end
	return text
end

-- Binds "key" (e.g. "CTRL-A") to opening AltMaster; nil removes every key. Returns false in combat.
function AM.SetBindingKey(key)
	if InCombatLockdown() then
		AM.Print("Key bindings cannot be changed in combat.")
		return false
	end
	local k1, k2 = GetBindingKey(AM.BINDING)
	if k1 then SetBinding(k1) end
	if k2 then SetBinding(k2) end
	if key then SetBinding(key, AM.BINDING) end
	SaveBindings(GetCurrentBindingSet())
	return true
end

-- Readable name of a binding action: "Toggle Backpack", "Spell: Fireball", "Macro: Mount"...
local function ActionName(action)
	local name = _G["BINDING_NAME_" .. action]
	if name then return name end
	local kind, rest = action:match("^(%u+) (.+)$")
	if kind == "SPELL" then return "Spell: " .. rest end
	if kind == "MACRO" then return "Macro: " .. rest end
	if kind == "ITEM" then return "Item: " .. rest end
	return action
end

StaticPopupDialogs["ALTMASTER_REBIND"] = {
	text = "%s is already used for \"%s\".\n\nUse it to open AltMaster instead?\nThat action will no longer have this key.",
	button1 = YES,
	button2 = NO,
	OnAccept = function(_, data)
		if AM.SetBindingKey(data.key) and data.onDone then data.onDone() end
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

-- Binds "key" to opening AltMaster from the Settings tab. A key that already does something
-- else is only taken after the player confirms. onDone runs once the key is bound.
function AM.RequestBindingKey(key, onDone)
	local action = GetBindingAction(key)
	if action and action ~= "" and action ~= AM.BINDING then
		StaticPopup_Show("ALTMASTER_REBIND", GetBindingText(key), ActionName(action), { key = key, onDone = onDone })
		return
	end
	if AM.SetBindingKey(key) and onDone then onDone() end
end

-- Index of AltMaster's binding in the game's list (for the game's Options window)
function AM.BindingIndex()
	for i = 1, GetNumBindings() do
		if GetBinding(i) == AM.BINDING then return i end
	end
	return nil
end

---------------------------------------------------------------------------
-- Action bar "skill": the AltMaster macro
---------------------------------------------------------------------------
local MACRO_NAME = "AltMaster"
local MACRO_BODY = "/am"
local MACRO_ICON = "INV_Misc_GroupLooking"

-- Creates (or updates) the macro and puts it on the cursor: click an action bar slot to place it
function AM:PickupMacro()
	if InCombatLockdown() then
		AM.Print("Macros cannot be created in combat.")
		return
	end
	local index = GetMacroIndexByName(MACRO_NAME)
	if index and index > 0 then
		EditMacro(index, MACRO_NAME, MACRO_ICON, MACRO_BODY)
	else
		local numAccount, numCharacter = GetNumMacros()
		local maxAccount = MAX_ACCOUNT_MACROS or 120
		local maxCharacter = MAX_CHARACTER_MACROS or 18
		local ok, created
		if numAccount < maxAccount then
			ok, created = pcall(CreateMacro, MACRO_NAME, MACRO_ICON, MACRO_BODY)
		elseif numCharacter < maxCharacter then
			ok, created = pcall(CreateMacro, MACRO_NAME, MACRO_ICON, MACRO_BODY, true)
		end
		if not ok or not created then
			AM.Print("Could not create the AltMaster macro: every macro slot is used. Delete a macro (Esc > Macros) and try again.")
			return
		end
		index = created
	end
	PickupMacro(index)
	AM.Print("Click an action bar slot to place AltMaster there. The macro is called \"AltMaster\" (Esc > Macros).")
end
