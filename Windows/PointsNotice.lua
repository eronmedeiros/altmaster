-- AltMaster: notice shown when the logged-in character has talent or Legacy points to spend, with
-- buttons that open the game's own windows. Shown after login and whenever there are more points
-- than the last time; each character can turn it off (c.pointsNotice = false).
local _, AM = ...

local WIDTH = 400
local LEFT = 20        -- texts and check box
local FIRST_ROW = -70  -- below the portrait
local ROW_HEIGHT = 32

local KINDS = { "talents", "legacy" }
local frame
local sessionStart           -- older records are from another session: the points may have changed
local known = { talents = 0, legacy = 0 } -- points the player was already told about
local hooked = {}

-- Points the character can spend now: { talents = n, legacy = n }. Talents: the active
-- specialization. Legacy: only when they are enough for some talent.
local function PointsToSpend(c)
	local points = { talents = 0, legacy = 0 }
	local talents = c.talents
	if talents and (talents.scanned or 0) >= sessionStart then
		local spec = talents.specs and talents.specs[talents.active]
		points.talents = spec and spec.unspent or 0
	end
	local legacy = c.legacy
	if legacy and (legacy.scanned or 0) >= sessionStart then
		for _, tree in pairs(legacy.trees) do
			if tree.canSpend then points.legacy = legacy.available or 0 end
		end
	end
	return points
end

---------------------------------------------------------------------------
-- The game's windows
---------------------------------------------------------------------------
local function GameTalents() return PlayerSpellsFrame and PlayerSpellsFrame.TalentsFrame end

-- While the player is choosing talents the points change with every click: the notice waits for
-- the window to close. Both windows are loaded by the game the first time they are opened.
local function GameWindowOpen()
	local open = false
	for key, f in pairs({ talents = GameTalents(), legacy = LegacySystemFrame }) do
		if not hooked[key] then
			hooked[key] = true
			f:HookScript("OnHide", function() AM:CheckPointsSoon() end)
		end
		if f:IsVisible() then open = true end
	end
	return open
end

-- After one of the buttons: the notice comes back when that window closes, if the other kind of
-- points is still there
local function Opened(kind)
	for _, other in ipairs(KINDS) do
		if other ~= kind then known[other] = 0 end
	end
	frame:Hide()
	GameWindowOpen() -- hooks the window that was just loaded
end

---------------------------------------------------------------------------
-- The notice
---------------------------------------------------------------------------
local function CreateRow(kind, button)
	local row = { button = button }
	row.text = AM.CreateText(frame, "GameFontHighlight", "LEFT")
	button:SetSize(130, 24)
	row.text:SetPoint("RIGHT", button, "LEFT", -10, 0)
	frame.rows[kind] = row
end

local function CreateNotice()
	-- Not one of AM.windows: the secure button makes this window protected, so it cannot be
	-- changed in combat (it is hidden when a fight starts)
	frame = CreateFrame("Frame", "AltMasterPointsNotice", UIParent, "PortraitFrameTemplate")
	frame:SetSize(WIDTH, 200)
	frame:SetPoint("CENTER", 0, 160)
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self) if not InCombatLockdown() then self:StartMoving() end end)
	frame:SetScript("OnDragStop", function(self) if not InCombatLockdown() then self:StopMovingOrSizing() end end)
	frame:SetPortraitToAsset(AM.ICON)
	frame:SetTitle("Points to spend")
	frame:Hide()
	AM.ClosesOnEscape(frame) -- UI/Escape.lua

	frame.intro = AM.CreateText(frame, "GameFontNormal", "LEFT")
	frame.intro:SetPoint("TOPLEFT", 70, -36)
	frame.intro:SetPoint("RIGHT", -LEFT, 0)

	frame.rows = {}
	-- Talents: a secure click on the game's own menu button. Opened by addon code instead, the
	-- window (which is also the spellbook) could have its spells blocked.
	local talents = CreateFrame("Button", nil, frame, "SecureActionButtonTemplate, UIPanelButtonTemplate")
	talents:SetText("Open Talents")
	talents:RegisterForClicks("AnyUp")
	talents:SetAttribute("useOnKeyDown", false)
	talents:SetAttribute("type", "click")
	talents:SetAttribute("clickbutton", TalentMicroButton)
	talents:HookScript("OnClick", function()
		local f = GameTalents()
		if f and f:IsVisible() and not InCombatLockdown() then Opened("talents") end
	end)
	CreateRow("talents", talents)

	CreateRow("legacy", AM.CreateButton(frame, "Open Legacy", 130, function()
		AM:OpenLegacy(AM:GetChar()) -- the game's window (Windows/LegacyWindow.lua)
		Opened("legacy")
	end))

	local check = AM.CreateCheckBox(frame, 20)
	check:SetPoint("BOTTOMLEFT", LEFT, 16)
	check:SetScript("OnClick", function(self)
		PlaySound(self:GetChecked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
			or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		AM.SetOption(AM.POINTS_NOTICE_OPTION, not self:GetChecked())
	end)
	check.label = AM.CreateText(frame, "GameFontHighlight", "LEFT")
	check.label:SetPoint("LEFT", check, "RIGHT", 6, 0)
	check.label:SetPoint("RIGHT", frame, "RIGHT", -LEFT, 0)
	check:SetHitRectInsets(0, -(WIDTH - 2 * LEFT - 20), 0, 0) -- the text can be clicked too
	frame.check = check
end

local function FillNotice(c, points)
	frame.intro:SetText(AM.ColoredName(c) .. " has points to spend:")
	local y = FIRST_ROW
	for _, kind in ipairs(KINDS) do
		local row, n = frame.rows[kind], points[kind]
		row.text:SetShown(n > 0)
		row.button:SetShown(n > 0)
		if n > 0 then
			row.button:ClearAllPoints()
			row.button:SetPoint("TOPRIGHT", -LEFT, y)
			row.text:SetPoint("LEFT", frame, "TOPLEFT", LEFT, y - 12)
			row.text:SetText(string.format("|cff20ff20%d|r %s %s", n, kind == "talents" and "talent" or "Legacy", n == 1 and "point" or "points"))
			y = y - ROW_HEIGHT
		end
	end
	frame.check.label:SetText("Don't show this again for " .. AM.ColoredName(c))
	frame.check:SetChecked(c.pointsNotice == false)
	frame:SetHeight(-y + 50)
end

-- Shows, updates or hides the notice. Called after the talents or the Legacy trees are recorded.
local function CheckPoints()
	local c = sessionStart and AM:GetChar()
	if not c or InCombatLockdown() or GameWindowOpen() then return end -- checked again afterwards
	local points = PointsToSpend(c)
	local any, more = false, false
	for _, kind in ipairs(KINDS) do
		if points[kind] > 0 then any = true end
		if points[kind] > known[kind] then more = true end
	end
	local shown = frame and frame:IsShown()
	if not any or not AM:ModuleEnabled("general") then
		if shown then frame:Hide() end
	elseif shown or (more and c.pointsNotice ~= false) then
		if not frame then CreateNotice() end
		FillNotice(c, points)
		frame:Show()
	end
	known = points
end

-- A moment later, so the talents and the Legacy trees, recorded one after the other, come together
function AM:CheckPointsSoon()
	AM:Debounce("pointsNotice", 1, CheckPoints)
end

AM:On("PLAYER_LOGIN", function() sessionStart = time() end)

-- Combat: the notice goes away and comes back after the fight
AM:On("PLAYER_REGEN_DISABLED", function()
	if not (frame and frame:IsShown()) then return end
	frame:StopMovingOrSizing()
	frame:Hide()
	known = { talents = 0, legacy = 0 }
end)
AM:On("PLAYER_REGEN_ENABLED", function() AM:CheckPointsSoon() end)
