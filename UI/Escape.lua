-- AltMaster: ESC closes only the window in use (the last one opened or clicked), or every open window of its kind (option
-- "ESC closes all windows of the same kind").
--
-- The game closes with one ESC its own windows, the bags and then every frame named in
-- UISpecialFrames. AltMaster has a single invisible frame in that list: when the game hides it,
-- the window in front is closed. With the game's windows or the bags also open they would close
-- together with it, so the key is taken before the game gets it (not in combat, when addons
-- cannot: there the game's windows close first).
--
-- RegisterGameMenuEscHandler is not used: a handler added by an addon taints the game's list, and
-- with it what ESC does in combat (stop casting, clear the target).
local _, AM = ...

local windows = {} -- every AltMaster window that ESC closes

-- [window] = a number that grows with each window opened or clicked: the highest one is in use. Frame
-- levels do not tell it: a click that brings a game window to the front does not change them.
local order, last = setmetatable({}, { __mode = "k" }), 0
function AM.SetWindowInUse(f)
	last = last + 1
	order[f] = last
end
function AM.WindowOrder(f) return order[f] or 0 end
local Order = AM.WindowOrder

AM:On("GLOBAL_MOUSE_DOWN", function()
	local game = {}
	for f in AM.GameWindows() do game[f] = true end
	for _, region in ipairs(GetMouseFoci()) do
		local f = region
		while f and not f:IsForbidden() do
			if game[f] or tContains(windows, f) then
				AM.SetWindowInUse(f)
				-- The few game windows that a click does not bring to the front (world map)
				if game[f] and not f:IsToplevel() and not (InCombatLockdown() and f:IsProtected()) then f:Raise() end
				return
			end
			f = f:GetParent()
		end
	end
end)

local function TopWindow()
	local top
	for _, f in ipairs(windows) do
		if f:IsShown() and (not top or Order(f) > Order(top)) then top = f end
	end
	return top
end

-- Closes the window in front. Kind: the windows with the same scale option (UI/Widgets.lua)
local function CloseTop()
	local top = TopWindow()
	if not top then return end
	local kind = AltMasterDB.settings.escClosesKind and top.amScaleKey
	top:Hide()
	if not kind then return end
	for _, f in ipairs(windows) do
		if f.amScaleKey == kind and f:IsShown() then f:Hide() end
	end
end

---------------------------------------------------------------------------
-- The frame the game hides
---------------------------------------------------------------------------
local proxy = CreateFrame("Frame", "AltMasterEscape", UIParent)
proxy:Hide()
table.insert(UISpecialFrames, "AltMasterEscape")

---------------------------------------------------------------------------
-- The key, when something of the game would close too
---------------------------------------------------------------------------
local keys = CreateFrame("Frame", nil, UIParent)
keys:SetFrameStrata("BACKGROUND") -- anything else that listens to the keyboard comes first
keys:Hide()

-- What the game closes or cancels with ESC before any window
local function GameNeedsEscape()
	for i = 1, 4 do
		local popup = _G["StaticPopup" .. i]
		if popup and popup:IsShown() then return true end
	end
	if (GameMenuFrame and GameMenuFrame:IsShown()) or (SettingsPanel and SettingsPanel:IsShown()) then return true end
	if Menu and Menu.GetManager and Menu.GetManager():GetOpenMenu() then return true end
	return SpellIsTargeting() or UnitCastingInfo("player") ~= nil or UnitChannelInfo("player") ~= nil
end

local function WouldCloseMore(top)
	local others = false
	for f in AM.GameWindows() do
		if f:IsShown() then
			if Order(f) > Order(top) then return false end -- the game's is in front: it closes that one
			others = true
		end
	end
	return others or (IsAnyBagOpen and IsAnyBagOpen()) or false
end

local function KeyDown(self, key)
	if key ~= "ESCAPE" or InCombatLockdown() then return end
	local top = TopWindow()
	if not top or not WouldCloseMore(top) or GameNeedsEscape() then return end
	self:SetPropagateKeyboardInput(false)
	C_Timer.After(0, function()
		if not InCombatLockdown() then self:SetPropagateKeyboardInput(true) end
	end)
	CloseTop()
end

-- Without this the frame would keep every key from the game, and it cannot be set in combat
local function ListenToKeys()
	if keys.ready or InCombatLockdown() then return end
	keys.ready = true
	keys:SetPropagateKeyboardInput(true)
	keys:SetScript("OnKeyDown", KeyDown)
	keys:EnableKeyboard(true)
end
keys:EnableKeyboard(false)
AM:On("PLAYER_LOGIN", ListenToKeys)
AM:On("PLAYER_REGEN_ENABLED", ListenToKeys)
AM:On("PLAYER_REGEN_DISABLED", function() -- just before the restrictions start
	if keys.ready then keys:SetPropagateKeyboardInput(true) end
end)

---------------------------------------------------------------------------
-- Which windows are open
---------------------------------------------------------------------------
-- A moment later: the game is still going through its list while it closes windows
local updating = false
local function Update()
	AM:Debounce("escape", 0, function()
		local open = TopWindow() ~= nil
		updating = true
		proxy:SetShown(open)
		updating = false
		keys:SetShown(open)
	end)
end

proxy:SetScript("OnHide", function(self)
	-- Still shown: only the whole interface was hidden (Alt+Z)
	if updating or self:IsShown() then return end
	Update()
	-- The same key press already closed a window of the game
	for f in AM.GameWindows() do
		if not f:IsShown() then return end
	end
	CloseTop()
end)

-- ESC closes this window. Call it after the window's OnShow and OnHide are set.
function AM.ClosesOnEscape(f)
	table.insert(windows, f)
	f:HookScript("OnShow", function(self)
		AM.SetWindowInUse(self)
		Update()
	end)
	-- Asked for again while it is open. Not the main window: it is also raised to stay right behind a
	-- game window.
	if f.amScaleKey ~= "main" then hooksecurefunc(f, "Raise", AM.SetWindowInUse) end
	f:HookScript("OnHide", Update)
end
