-- AltMaster: main window. Its tabs are one per kind of data (panels), then Settings and About
-- (side pages). They are on the right or left edge, with icons like the game's profession window,
-- or below the window, with text only (option "Tab position").
local _, AM = ...

AM.panels = {}
AM.panelOrder = {}
AM.sidePages = {}

-- Module (Options page) each tab belongs to
local PANEL_MODULE = { characters = "general", rest = "general", professions = "professions", inventory = "inventory", guild = "guild", gold = "gold", quests = "quests" }

-- Registers a tab with the characters' data, in the order of the .toc file.
-- def = { key=, label=, icon= texture or function returning it (or nil and a tabard design), create=function(panel), refresh=function(panel),
--   atlas= art of the game's own side tabs, instead of icon,
--   onOpen= optional function, called before the page is shown in place of another one }
function AM:RegisterPanel(def)
	def.module = def.module or PANEL_MODULE[def.key]
	table.insert(self.panelOrder, def)
	self.panels[def.key] = def
end

-- Registers a tab about AltMaster itself (Settings, About): always shown, after the panels.
-- Same def as RegisterPanel.
function AM:RegisterSidePage(def)
	def.side = true
	table.insert(self.sidePages, def)
end

local function SetTabIcon(def)
	local tab, icon, design = def.sideTab, def.icon, nil
	if def.atlas then
		-- Art made for these tabs (the world map's): in its own size, over the brown stone of the windows
		if not AM.SetAtlasOr(tab.Icon, "ui-background-rock-brown") then tab.Icon:SetColorTexture(0.17, 0.12, 0.08) end
		if not tab.Symbol then
			tab.Symbol = tab:CreateTexture(nil, "ARTWORK", nil, 1)
			tab.Symbol:SetPoint("CENTER", tab.Icon) -- moves with the icon when clicked
		end
		tab.Symbol:SetAtlas(def.atlas, true)
		return
	end
	if type(icon) == "function" then icon, design = icon() end
	if design then
		-- A guild's tabard (Core/Scanner.lua): its emblem over its background color
		if not tab.Emblem then
			tab.Emblem = tab:CreateTexture(nil, "ARTWORK", nil, 1)
			tab.Emblem:SetTexture("Interface\\GuildFrame\\GuildEmblemsLG_01")
			tab.Emblem:SetSize(44, 44)
			tab.Emblem:SetPoint("CENTER", tab.Icon) -- moves with the icon when clicked
			if tab.Mask then tab.Emblem:AddMaskTexture(tab.Mask) end
		end
		tab.Icon:SetColorTexture(unpack(design.background))
		tab.Emblem:SetVertexColor(unpack(design.emblem))
		local size = 64 / 1024 -- 16 emblems per row, 64 x 64 each
		local x, y = (design.style % 16) * size, math.floor(design.style / 16) * size
		tab.Emblem:SetTexCoord(x, x + size, y, y + size)
	else
		tab.Icon:SetTexture(icon)
	end
	if tab.Emblem then tab.Emblem:SetShown(design ~= nil) end
end

-- Called when the icon of a tab is changed in the options, and with each refresh of the window
function AM:UpdateTabIcons()
	for _, def in ipairs(self.panelOrder) do
		if def.sideTab then SetTabIcon(def) end
	end
end

local function PanelEnabled(def)
	return not def.module or AM:ModuleEnabled(def.module)
end

-- Each page has two tabs, an icon one (def.sideTab) and a text one (def.bottomTab): only those of
-- the chosen position are shown, but both are kept marked
local function MarkTab(def, selected)
	if not def.sideTab then return end
	def.sideTab:SetChecked(selected)
	if selected then PanelTemplates_SelectTab(def.bottomTab) else PanelTemplates_DeselectTab(def.bottomTab) end
end

-- Shows one page (a panel or a side page) and marks its tab
local function ShowPage(def)
	if def.onOpen and AM.currentPanel ~= def then def.onOpen() end
	for _, list in ipairs({ AM.panelOrder, AM.sidePages }) do
		for _, d in ipairs(list) do
			if d.frame then d.frame:SetShown(d == def) end
			MarkTab(d, d == def)
		end
	end
	AM.currentPanel = def
	AM:RefreshUI()
end

local function SidePage(key)
	for _, d in ipairs(AM.sidePages) do
		if d.key == key then return d end
	end
end

-- With no index (every module is off) the Settings page is shown
local function SelectTab(index)
	if index then
		ShowPage(AM.panelOrder[index])
	else
		local settings = SidePage("settings") or AM.sidePages[1]
		if settings and settings.frame then ShowPage(settings) end
	end
end

function AM:ShowSidePage(key)
	local def = SidePage(key)
	if not def then return end
	self:Show()
	if def.frame then ShowPage(def) end
end

local function FirstEnabledTab()
	for i, def in ipairs(AM.panelOrder) do
		if PanelEnabled(def) then return i end
	end
	return nil
end

-- Places the tabs at the chosen position, only those of the modules that are on: from top to bottom
-- on the sides, from left to right below the window. When the window is too small for all of them,
-- they shrink together.
local SIDE_TOP, SIDE_GAP = 60, 2
local BOTTOM_LEFT, BOTTOM_GAP, BOTTOM_OVERLAP = 12, 3, 2

local function LayoutTabs(f)
	local position = AltMasterDB.settings.tabPosition
	local bottom, left = position == "bottom", position == "left"
	local shown, needed = {}, 0
	for _, list in ipairs({ AM.panelOrder, AM.sidePages }) do
		for _, def in ipairs(list) do
			if def.sideTab then
				local enabled = PanelEnabled(def)
				def.sideTab:SetShown(enabled and not bottom)
				def.bottomTab:SetShown(enabled and bottom)
				if enabled then
					local tab = bottom and def.bottomTab or def.sideTab
					table.insert(shown, tab)
					needed = needed + (bottom and tab:GetWidth() + BOTTOM_GAP or tab:GetHeight() + SIDE_GAP)
				end
			end
		end
	end
	if #shown == 0 then return end
	local available = bottom and f:GetWidth() - 2 * BOTTOM_LEFT or f:GetHeight() - SIDE_TOP
	local scale = math.max(0.5, math.min(1, available / needed))
	for i, tab in ipairs(shown) do
		local previous = shown[i - 1]
		tab:SetScale(scale)
		tab:ClearAllPoints()
		if bottom then
			if previous then
				tab:SetPoint("TOPLEFT", previous, "TOPRIGHT", BOTTOM_GAP, 0)
			else
				tab:SetPoint("TOPLEFT", f, "BOTTOMLEFT", BOTTOM_LEFT / scale, BOTTOM_OVERLAP / scale)
			end
		else
			AM.SetSideTabMirrored(tab, left)
			if previous then
				tab:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -SIDE_GAP)
			elseif left then
				tab:SetPoint("TOPRIGHT", f, "TOPLEFT", 0, -SIDE_TOP / scale)
			else
				tab:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, -SIDE_TOP / scale)
			end
		end
	end
	-- The tabs stick out of the window: the room they take on each edge is kept on screen too
	local width, height = math.floor(shown[1]:GetWidth() * scale), math.floor(shown[1]:GetHeight() * scale)
	f.tabRoom = {
		left = left and width or 0,
		right = not left and not bottom and width or 0,
		bottom = bottom and height - BOTTOM_OVERLAP or 0,
	}
	f:SetClampRectInsets(-f.tabRoom.left, f.tabRoom.right, 0, -f.tabRoom.bottom)
end

-- Called when the option "Tab position" changes
function AM:ApplyTabPosition()
	local f = self.frame
	if not f or not f.tabsReady then return end
	LayoutTabs(f)
	self:ApplyMainLayout() -- makes room for the tabs on the new edge
end

-- Called when a module is turned on or off
function AM:UpdateTabs()
	local f = self.frame
	if not f or not f.tabsReady then return end
	LayoutTabs(f)
	local current = self.currentPanel
	if not current or (not current.side and not PanelEnabled(current)) then
		SelectTab(FirstEnabledTab())
	end
end

function AM:ShowPanel(key)
	for i, def in ipairs(self.panelOrder) do
		if def.key == key then
			self:Show()
			if PanelEnabled(def) then
				SelectTab(i)
			else
				AM.Print(def.label .. " is turned off in the options (/am options).")
			end
			return
		end
	end
end

-- Window size and position.
-- Default width: the smallest one that shows every text of the Characters tab whole, up to 90% of the
-- screen with the tabs. Default height: 70% of the screen.
-- Smallest size: the texts of every tab must fit.
-- Default position: where the game opens its own windows (Character, Friends, Spellbook): the
-- top left corner of the screen, at UIParent's LEFT_OFFSET / TOP_OFFSET.
-- The size and the position are saved when the player changes them, unless the window is locked.
local MAX_WIDTH_FRACTION, HEIGHT_FRACTION = 0.9, 0.7
local TABLE_MARGINS = 48 -- from the window's edges to the Characters tab's table: inner frame, page and scroll bar
local MIN_W, MIN_H = 960, 420

local function Maximized()
	return AltMasterDB.settings.mainMaximized
end

-- Whether the window cannot be moved or resized: locked by the player, or filling the screen
local function Fixed()
	return AltMasterDB.settings.lockWindow or Maximized()
end

-- tableWidth (optional): what the Characters tab's table needs, when it is already known
local function DefaultSize(f, tableWidth)
	local scale = f:GetScale()
	local room = f.tabRoom or { left = 0, right = 0 }
	local largest = UIParent:GetWidth() * MAX_WIDTH_FRACTION / scale - room.left - room.right
	tableWidth = tableWidth or AM:CharactersTableWidth()
	local width = tableWidth and math.ceil(tableWidth) + TABLE_MARGINS or MIN_W
	return math.min(largest, width), UIParent:GetHeight() * HEIGHT_FRACTION / scale
end

local function SaveSize(f)
	local s = AltMasterDB.settings
	s.mainWidth, s.mainHeight = math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5)
end

-- Saved in screen units (times the window scale), so a new scale keeps the window in place
local function SavePosition(f)
	local s = AltMasterDB.settings
	local left, top, scale = f:GetLeft(), f:GetTop(), f:GetScale()
	if left and top then s.mainLeft, s.mainTop = left * scale, top * scale end
end

-- Applies the saved size and position, or the defaults (also after the scale changes)
function AM:ApplyMainLayout()
	local f = self.frame
	if not f then return end
	local s = AltMasterDB.settings
	local scale = f:GetScale()
	local width, height = DefaultSize(f)
	-- Never bigger than the screen, tabs included (a size saved before could be)
	local room = f.tabRoom or { left = 0, right = 0, bottom = 0 }
	local screenW = UIParent:GetWidth() / scale - room.left - room.right
	local screenH = UIParent:GetHeight() / scale - room.bottom
	if Maximized() then
		-- The whole screen, less the tabs. The size and position saved are kept for when it is restored.
		f:SetSize(math.max(MIN_W, screenW), math.max(MIN_H, screenH))
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", room.left, 0)
		return
	end
	f:SetSize(math.max(MIN_W, math.min(screenW, s.mainWidth or width)), math.max(MIN_H, math.min(screenH, s.mainHeight or height)))
	f:ClearAllPoints()
	if s.mainLeft and s.mainTop then
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", math.max(room.left, s.mainLeft / scale), s.mainTop / scale)
	else
		local x = (UIParent:GetAttribute("LEFT_OFFSET") or 16) / scale
		local y = (UIParent:GetAttribute("TOP_OFFSET") or -104) / scale
		f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", math.max(room.left, x), y)
	end
end

-- The Characters tab needs more room than the window has: a window in its default size grows. It only
-- shrinks back the next time it opens, to not move under the mouse.
function AM:GrowMainWindow(tableWidth)
	local f = self.frame
	if not f or Maximized() or AltMasterDB.settings.mainWidth or (f.ResizeGrip and f.ResizeGrip.sizing) then return end
	local width = DefaultSize(f, tableWidth)
	if width > f:GetWidth() + 0.5 then self:ApplyMainLayout() end
end

-- Restores every window's default scale (100%) and position, and the main window's default
-- size (Options page)
function AM:ResetWindowSize()
	local s = AltMasterDB.settings
	s.mainWidth, s.mainHeight, s.mainLeft, s.mainTop = nil, nil, nil, nil
	s.mainMaximized = false
	for key in pairs(s.scales) do s.scales[key] = 1 end
	for _, f in ipairs(AM.windows) do
		f:SetScale(1)
		if f ~= self.frame then
			f:ClearAllPoints()
			f:SetPoint("CENTER", 0, 20)
		end
	end
	if self.frame then
		self:UpdateMaximized()
		self:RefreshUI()
	end
	if self.RefreshSettingsPage then self:RefreshSettingsPage() end
end

-- Lock (Options page): a locked window cannot be moved or resized
function AM:ApplyWindowLock()
	local f = self.frame
	if f and f.ResizeGrip then f.ResizeGrip:SetShown(not Fixed()) end
end

-- Applies settings.mainMaximized: size, resize grip and which of the two buttons is shown
function AM:UpdateMaximized()
	local f = self.frame
	if not f then return end
	self:ApplyMainLayout()
	self:ApplyWindowLock()
	local button = f.MaximizeMinimizeFrame
	if Maximized() then button:Maximize(nil, true) else button:Minimize(nil, true) end -- true: only the look
end

-- The world map's maximize and restore buttons, next to the close button
local function CreateMaximizeButton(f)
	local button = CreateFrame("Frame", nil, f, "MaximizeMinimizeButtonFrameTemplate")
	button:SetPoint("RIGHT", f.CloseButton, "LEFT", 0, 0)
	f.MaximizeMinimizeFrame = button
	local function OnClick(maximized)
		return function()
			GameTooltip:Hide()
			AltMasterDB.settings.mainMaximized = maximized
			AM:UpdateMaximized()
		end
	end
	button:SetOnMaximizedCallback(OnClick(true))
	button:SetOnMinimizedCallback(OnClick(false))
	for key, text in pairs({ MaximizeButton = "Maximize", MinimizeButton = "Restore size" }) do
		button[key]:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(text)
			GameTooltip:Show()
		end)
		button[key]:SetScript("OnLeave", GameTooltip_Hide)
	end
end

-- The screen or the game's UI scale changed: a maximized window still fills it
for _, event in ipairs({ "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do
	AM:On(event, function()
		if AM.frame and Maximized() then C_Timer.After(0, function() AM:ApplyMainLayout() end) end
	end)
end

-- Resize grip in the bottom right corner (drag to change the window size)
local function CreateResizeGrip(f)
	f:SetResizable(true)
	f:SetResizeBounds(MIN_W, MIN_H, 10000, 10000)

	local grip = CreateFrame("Button", nil, f)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -4, 4)
	grip:SetFrameLevel(f:GetFrameLevel() + 20)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	-- Sized by hand from the cursor, not with the game's StartSizing: StartSizing measured from
	-- the old anchor (the window was just re-anchored) and with the window's scale and the
	-- screen clamp (which includes the tabs), so the window jumped to a huge size and then
	-- shrank as the mouse moved. Here the new size is always the size at the click plus how
	-- far the cursor moved.
	local function CursorPosition()
		local x, y = GetCursorPosition()
		local scale = f:GetEffectiveScale()
		return x / scale, y / scale
	end
	local function StopSizing()
		if not grip.sizing then return end
		grip.sizing = nil
		grip:SetScript("OnUpdate", nil)
		SaveSize(f)
		SavePosition(f)
		AM:RefreshUI()
	end
	grip:SetScript("OnMouseDown", function(_, button)
		if button ~= "LeftButton" or Fixed() then return end
		local left, top = f:GetLeft(), f:GetTop()
		if not left or not top then return end
		-- Keep the top left corner in place: only the right and bottom edges move
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
		local x, y = CursorPosition()
		grip.sizing = { x = x, y = y, width = f:GetWidth(), height = f:GetHeight(), left = left, top = top }
		grip:SetScript("OnUpdate", function()
			local start = grip.sizing
			if not start then return end
			if not IsMouseButtonDown("LeftButton") then StopSizing() return end
			local cx, cy = CursorPosition()
			-- Never past the screen's right or bottom edge (the tabs stay visible)
			local screenW = UIParent:GetWidth() * UIParent:GetEffectiveScale() / f:GetEffectiveScale()
			local maxW = math.max(MIN_W, screenW - start.left - f.tabRoom.right)
			local maxH = math.max(MIN_H, start.top - f.tabRoom.bottom)
			local width = math.min(maxW, math.max(MIN_W, start.width + (cx - start.x)))
			local height = math.min(maxH, math.max(MIN_H, start.height - (cy - start.y)))
			if math.abs(width - f:GetWidth()) >= 0.5 or math.abs(height - f:GetHeight()) >= 0.5 then
				f:SetSize(width, height)
			end
		end)
	end)
	grip:SetScript("OnMouseUp", StopSizing)
	grip:SetScript("OnHide", StopSizing)
	grip:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Drag to resize the window")
		GameTooltip:AddLine("Lock the window or restore its default size: Options > AddOns > AltMaster", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	grip:SetScript("OnLeave", GameTooltip_Hide)
	f.ResizeGrip = grip

	-- Lists that depend on the width (the inventory grid) follow the new size
	f:HookScript("OnSizeChanged", function()
		AM:Debounce("mainResize", 0.15, function() AM:RefreshUI() end)
	end)
end

-- Creates the tabs (icon and text, see MarkTab) and the page of each def
local function CreatePages(f, list)
	for _, def in ipairs(list) do
		def.sideTab = AM.CreateSideTab(f, nil, def.label, function()
			ShowPage(def) -- the tab plays the game's tab sound
		end)
		SetTabIcon(def)
		def.bottomTab = CreateFrame("Button", nil, f, "PanelTabButtonTemplate")
		def.bottomTab:SetText(def.label)
		PanelTemplates_TabResize(def.bottomTab, 0)
		def.bottomTab:SetScript("OnClick", function()
			PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
			ShowPage(def)
		end)
		local page = CreateFrame("Frame", nil, f.Inset)
		page:SetPoint("TOPLEFT", 9, -9) -- inside the inner frame
		page:SetPoint("BOTTOMRIGHT", -9, 9)
		page:Hide()
		def.frame = page
		local ok, err = pcall(def.create, page)
		if not ok then
			def.broken = true
			geterrorhandler()(err)
		end
	end
end

function AM:CreateMainFrame()
	if self.frame then return self.frame end
	local f = AM.CreateWindow("AltMasterFrame", MIN_W, MIN_H, "AltMaster", AM.ICON)
	self.frame = f
	f:SetDontSavePosition(true) -- AltMaster saves it, not the game's layout cache
	self:ApplyMainLayout()
	CreateResizeGrip(f)
	CreateMaximizeButton(f)

	-- Drag the title area to move the window (not while it is locked or maximized)
	f:SetScript("OnDragStart", function(self)
		if not Fixed() then self:StartMoving() end
	end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if not Fixed() then SavePosition(self) end
	end)

	f.subtitle = AM.CreateText(f, "GameFontNormal", "RIGHT", 480)
	f.subtitle:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -38)

	CreatePages(f, self.panelOrder)
	CreatePages(f, self.sidePages)
	f.tabsReady = true
	f:HookScript("OnSizeChanged", LayoutTabs)

	-- Keep the timers up to date while the window is open
	f:SetScript("OnShow", function()
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
		f:Raise() -- in front of a game window that is already open
		if Maximized() or not AltMasterDB.settings.mainWidth then AM:ApplyMainLayout() end -- the texts may have changed
		AM:RefreshUI()
		f.ticker = C_Timer.NewTicker(30, function() AM:RefreshUI("characters"); AM:RefreshUI("rest") end)
	end)
	f:SetScript("OnHide", function()
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
		if f.ticker then f.ticker:Cancel(); f.ticker = nil end
	end)

	AM.ClosesOnEscape(f) -- UI/Escape.lua

	SelectTab(FirstEnabledTab())
	self:UpdateTabs()
	self:UpdateMaximized() -- the layout again, now that the room the tabs take is known
	return f
end

function AM:Show()
	self:CreateMainFrame():Show()
end

-- Tabs the window can open on (Options: "Opening tab")
AM.START_TABS = {
	{ key = "characters", label = "Characters" },
	{ key = "rest", label = "Rest & Buffs" },
	{ key = "professions", label = "Professions" },
	{ key = "inventory", label = "Inventory" },
	{ key = "guild", label = "Guild Bank" },
	{ key = "gold", label = "Gold" },
	{ key = "quests", label = "Quests" },
	{ key = "settings", label = "Settings" },
	{ key = "about", label = "About AltMaster" },
	{ key = "last", label = "Last tab used" },
}

-- Opens the window on the tab chosen in the options (the first tab that is on when that
-- tab's module is off)
function AM:Open()
	local f = self:CreateMainFrame()
	local key = AltMasterDB.settings.startTab or "characters"
	if key ~= "last" then
		local index
		for i, def in ipairs(self.panelOrder) do
			if def.key == key and PanelEnabled(def) then index = i end
		end
		if index then
			SelectTab(index)
		elseif SidePage(key) and SidePage(key).frame then
			ShowPage(SidePage(key))
		elseif not self.panels[key] or not PanelEnabled(self.panels[key]) then
			SelectTab(FirstEnabledTab())
		end
	end
	f:Show()
end

function AM:Toggle()
	local f = self:CreateMainFrame()
	if f:IsShown() then
		f:Hide()
	else
		self:Open()
	end
end

-- AltMaster's windows are in the HIGH layer, above most of the game's. While a game window is open
-- they go down to MEDIUM, the game's layer: the last one opened or clicked is in front.
-- (Never change the layer of a game window instead: see UI/Professions.lua.)
local above = {} -- [key or frame] = true: game windows that are open now
function AM.SetGameWindowAbove(key, shown)
	above[key] = shown or nil
	local strata = AM.WindowStrata()
	for _, f in ipairs(AM.windows) do
		if f:GetFrameStrata() ~= strata then f:SetFrameStrata(strata) end
	end
end

function AM.WindowStrata() return next(above) ~= nil and "MEDIUM" or "HIGH" end

-- for f in AM.GameWindows(): the game windows that are open, or were closed just now
function AM.GameWindows()
	local key
	return function()
		repeat key = next(above, key) until key == nil or type(key) == "table"
		return key
	end
end

-- Puts a game window that was just opened in front of AltMaster's, which keep their order
local function PutInFront(f)
	local windows = {}
	for _, w in ipairs(AM.windows) do
		if w:IsShown() then table.insert(windows, w) end
	end
	if #windows == 0 then return end
	table.sort(windows, function(a, b) return AM.WindowOrder(a) < AM.WindowOrder(b) end)
	if InCombatLockdown() and f:IsProtected() then
		-- The game's window cannot be moved now: AltMaster's go to the back instead
		for i = #windows, 1, -1 do windows[i]:Lower() end
		return
	end
	for _, w in ipairs(windows) do w:Raise() end
	f:Raise()
end

-- For a game window opened from AltMaster, or that is not opened as a panel. key: see SetGameWindowAbove;
-- who calls this also has to take it away when the window closes.
function AM.GameWindowInFront(key, f)
	AM.SetGameWindowAbove(key, true)
	if not (f and f:IsShown()) then return end
	PutInFront(f)
	AM.SetWindowInUse(f) -- UI/Escape.lua
end

-- Every window the game opens as a panel: character, talents and spellbook, friends, world map...
local watched = {}
local function Opened(f)
	if not f or f:IsForbidden() or not f:IsShown() or f:GetParent() ~= UIParent then return end
	if not watched[f] then
		watched[f] = true
		f:HookScript("OnHide", function()
			-- Deferred: UI/Escape.lua has to know that this key press already closed it
			C_Timer.After(0, function()
				if not f:IsShown() then AM.SetGameWindowAbove(f, false) end
			end)
		end)
	end
	AM.GameWindowInFront(f, f)
end
hooksecurefunc("ShowUIPanel", Opened)
hooksecurefunc("ToggleFrame", Opened) -- Legacy, guild...

-- Refreshes the visible tab. "only" restricts the refresh to a specific tab.
function AM:RefreshUI(only)
	local f = self.frame
	if not f or not f:IsShown() then return end
	self:UpdateTabIcons()
	if not self.currentPanel then return end
	if only and self.currentPanel.key ~= only then return end

	local total, count = 0, 0
	for _, c in pairs(AltMasterDB.chars) do
		total = total + (c.money or 0)
		count = count + 1
	end
	f.subtitle:SetText(string.format("%d characters  ·  Total: %s", count, AM.FormatGoldAt("total", total)))

	if self.currentPanel.broken or not PanelEnabled(self.currentPanel) then return end
	local ok, err = pcall(self.currentPanel.refresh, self.currentPanel.frame)
	if not ok then geterrorhandler()(err) end
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_ALTMASTER1 = "/altmaster"
SLASH_ALTMASTER2 = "/am"
SlashCmdList.ALTMASTER = function(msg)
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	if msg == "minimap" then
		local s = AltMasterDB.settings.minimap
		s.hide = not s.hide
		AM:UpdateMinimapButton()
		AM.Print(s.hide and "Minimap button hidden." or "Minimap button shown.")
	elseif msg == "chars" or msg == "characters" then
		AM:ShowPanel("characters")
	elseif msg == "xp" or msg == "rest" or msg == "buffs" then
		AM:ShowPanel("rest")
	elseif msg == "prof" or msg == "professions" then
		AM:ShowPanel("professions")
	elseif msg == "inv" or msg == "inventory" then
		AM:ShowPanel("inventory")
	elseif msg == "guild" or msg == "gbank" then
		AM:ShowPanel("guild")
	elseif msg == "gold" then
		AM:ShowPanel("gold")
	elseif msg == "quest" or msg == "quests" then
		AM:ShowPanel("quests")
	elseif msg == "options" or msg == "config" then
		AM:OpenOptions()
	elseif msg == "help" then
		AM.Print("/am - toggle the window")
		AM.Print("/am chars | rest | prof | inv | guild | gold | quests - open a specific tab")
		AM.Print("/am minimap - show/hide the minimap button")
		AM.Print("/am options - open AltMaster's options")
	else
		AM:Toggle()
	end
end

-- Remove a character (right-click in the lists)
StaticPopupDialogs["ALTMASTER_DELETE_CHAR"] = {
	text = "Remove %s from AltMaster?\nThe data comes back the next time you log in with this character, except its gold history.",
	button1 = YES,
	button2 = NO,
	OnAccept = function(_, guid) AM:DeleteChar(guid) end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

function AM:ConfirmDelete(char)
	if self:IsCurrent(char) then
		AM.Print("You cannot remove the character you are logged in with.")
		return
	end
	local dialog = StaticPopup_Show("ALTMASTER_DELETE_CHAR", AM.ColoredName(char))
	if dialog then dialog.data = char.guid end
end
