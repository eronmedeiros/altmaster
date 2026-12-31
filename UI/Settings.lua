-- AltMaster: "Settings" side tab of the main window. It shows the same options as
-- Options > AddOns > AltMaster, built from AM.OPTION_PAGES (Core/Options.lua), and changes
-- them through AM.SetOption, so both places always show the same values. The pages are listed on
-- the left; the right side shows the options of the selected one.
local _, AM = ...

local ROW_HEIGHT = 30
local LABEL_INDENT = 16
local LIST_W, LIST_ROW_H = 170, 24
local page -- the page frame, once created

local function ShowTooltip(owner, item)
	if not item.tooltip then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip_SetTitle(GameTooltip, item.label or item.text)
	GameTooltip:AddLine(item.tooltip, 1, 1, 1, true)
	GameTooltip:Show()
end

-- Row with the option's name on the left and its control in the right half
local function CreateRow(item)
	local row = CreateFrame("Frame")
	row:SetHeight(ROW_HEIGHT)
	row:EnableMouse(true)
	row:SetScript("OnEnter", function(self) ShowTooltip(self, item) end)
	row:SetScript("OnLeave", GameTooltip_Hide)

	local hover = row:CreateTexture(nil, "BACKGROUND")
	hover:SetAllPoints()
	hover:SetColorTexture(1, 1, 1, 0.05)
	hover:Hide()
	row:HookScript("OnEnter", function() hover:Show() end)
	row:HookScript("OnLeave", function() hover:Hide() end)

	if item.label then
		row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		row.label:SetPoint("LEFT", LABEL_INDENT + (item.parent and 16 or 0), 0)
		row.label:SetPoint("RIGHT", row, "CENTER", -20, 0)
		row.label:SetJustifyH("LEFT")
		row.label:SetWordWrap(false)
		row.label:SetText(item.label)
	end
	return row
end

local function CreateCheckboxRow(item)
	local row = CreateRow(item)
	local check = AM.CreateCheckBox(row, 22)
	check:SetPoint("LEFT", row, "CENTER", -6, 0)
	check:SetScript("OnClick", function(self)
		PlaySound(self:GetChecked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
			or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		AM.SetOption(item, self:GetChecked() and true or false)
	end)
	check:SetScript("OnEnter", function() ShowTooltip(row, item) end)
	check:SetScript("OnLeave", GameTooltip_Hide)
	check:SetMotionScriptsWhileDisabled(true)
	row.check = check

	function row:Update()
		check:SetChecked(AM.GetOption(item) and true or false)
	end
	function row:SetEnabled(enabled)
		check:SetEnabled(enabled)
	end
	return row
end

local function CreateSliderRow(item)
	local row = CreateRow(item)
	local slider = CreateFrame("Frame", nil, row, "MinimalSliderWithSteppersTemplate")
	local steps = math.floor((item.max - item.min) / item.step + 0.5)
	slider:SetWidth(250)
	slider:SetPoint("LEFT", row, "CENTER", -6, 0)
	local labels = MinimalSliderWithSteppersMixin.Label
	slider:Init(AM.GetOption(item), item.min, item.max, steps, item.format and { [labels.Right] = item.format } or nil)
	-- The value is applied once the player stops moving the slider
	local changes = 0
	slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
		if row.updating then return end
		changes = changes + 1
		local change = changes
		row.moving = true
		C_Timer.After(0.3, function()
			if change ~= changes then return end -- moved again since then
			row.moving = false
			AM.SetOption(item, value)
		end)
	end, row)

	function row:Update()
		if row.moving then return end -- the slider is ahead of the saved value
		row.updating = true
		slider:SetValue(AM.GetOption(item))
		row.updating = false
	end
	function row:SetEnabled(enabled) slider:SetEnabled(enabled) end
	return row
end

local function CreateButtonRow(item)
	local row = CreateRow(item)
	local button = AM.CreateButton(row, item.text, 240, item.func)
	button:SetPoint("LEFT", row, "CENTER", -6, 0)
	button:SetMotionScriptsWhileDisabled(true)
	button:HookScript("OnEnter", function() ShowTooltip(row, item) end)
	button:HookScript("OnLeave", GameTooltip_Hide)
	function row:Update() end
	function row:SetEnabled(enabled) button:SetEnabled(enabled) end
	return row
end

-- Key binding: click the button, then press a key (Esc cancels); right-click removes the key
local MODIFIER_KEYS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
	LMETA = true, RMETA = true, UNKNOWN = true }

local function CreateKeybindRow(item)
	local row = CreateRow(item)
	local button = AM.CreateButton(row, "", 240, nil)
	button:SetPoint("LEFT", row, "CENTER", -6, 0)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local listening = false

	local function Stop()
		listening = false
		button:EnableKeyboard(false)
		button:SetScript("OnKeyDown", nil)
		row:Update()
	end

	button:SetScript("OnClick", function(_, mouse)
		if mouse == "RightButton" then
			if listening then Stop() end
			if AM.SetBindingKey(nil) then row:Update() end
			return
		end
		if listening then Stop() return end
		if InCombatLockdown() then
			AM.Print("Key bindings cannot be changed in combat.")
			return
		end
		listening = true
		button:SetText("|cff20ff20Press a key...|r  (Esc: cancel)")
		button:EnableKeyboard(true)
		button:SetPropagateKeyboardInput(false)
		button:SetScript("OnKeyDown", function(_, key)
			if MODIFIER_KEYS[key] then return end
			Stop()
			if key ~= "ESCAPE" then
				local combo = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
					.. (IsShiftKeyDown() and "SHIFT-" or "") .. key
				-- A key used by another action asks first (Integrations/Shortcuts.lua)
				AM.RequestBindingKey(combo, function() row:Update() end)
			end
		end)
	end)
	button:SetScript("OnHide", function() if listening then Stop() end end)
	button:HookScript("OnEnter", function()
		ShowTooltip(row, item)
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Click: set the key  ·  Right-click: remove it", 0.6, 0.8, 1)
		GameTooltip:Show()
	end)
	button:HookScript("OnLeave", GameTooltip_Hide)

	function row:Update()
		if listening then return end
		local text = AM.BindingText()
		button:SetText(text and ("|cffffffff" .. text .. "|r") or "|cff999999Not bound|r")
	end
	function row:SetEnabled(enabled) button:SetEnabled(enabled) end
	return row
end

-- Dropdown (the game's style) with one radio option per choice
local function CreateDropdownRow(item)
	local row = CreateRow(item)
	local dropdown = CreateFrame("DropdownButton", nil, row, "WowStyle1DropdownTemplate")
	dropdown:SetWidth(240)
	dropdown:SetPoint("LEFT", row, "CENTER", -6, 0)
	dropdown:SetupMenu(function(_, root)
		root:SetScrollMode(400) -- long lists scroll
		for _, choice in ipairs(item.choices()) do
			root:CreateRadio(choice.label, function() return AM.GetOption(item) == choice.value end,
				function() AM.SetOption(item, choice.value) end)
		end
	end)
	function row:Update() dropdown:GenerateMenu() end
	function row:SetEnabled(enabled) dropdown:SetEnabled(enabled) end
	return row
end

-- Dropdown with one check box per item (which of them are on); it stays open while choosing
local function CreateMultiRow(item)
	local row = CreateRow(item)
	local dropdown = CreateFrame("DropdownButton", nil, row, "WowStyle1DropdownTemplate")
	dropdown:SetWidth(240)
	dropdown:SetPoint("LEFT", row, "CENTER", -6, 0)
	dropdown:SetSelectionText(function()
		local on = 0
		for _, child in ipairs(item.items) do
			if AM.GetOption(child) then on = on + 1 end
		end
		return on == #item.items and "All" or string.format("%d of %d", on, #item.items)
	end)
	dropdown:SetupMenu(function(_, root)
		for _, child in ipairs(item.items) do
			local check = root:CreateCheckbox(child.label, function() return AM.GetOption(child) end,
				function() AM.SetOption(child, not AM.GetOption(child)) end)
			check:SetTooltip(function(tooltip)
				GameTooltip_SetTitle(tooltip, child.label)
				GameTooltip_AddNormalLine(tooltip, child.tooltip)
			end)
		end
	end)
	function row:Update()
		if not dropdown:IsMenuOpen() then dropdown:GenerateMenu() end -- an open menu updates itself
	end
	function row:SetEnabled(enabled) dropdown:SetEnabled(enabled) end
	return row
end

local CREATORS = { multi = CreateMultiRow, dropdown = CreateDropdownRow, checkbox = CreateCheckboxRow, slider = CreateSliderRow, button = CreateButtonRow, keybind = CreateKeybindRow }

local function Header(sp, text, first)
	local fs = AM.CreateParagraph("GameFontHighlightLarge", text)
	sp:Add(fs, { gap = first and 4 or 22, fill = true })
	local line = sp.content:CreateTexture(nil, "ARTWORK")
	line:SetHeight(1)
	line:SetColorTexture(1, 1, 1, 0.15)
	sp:Add(line, { gap = 6, height = 1, fill = true })
end

-- Name of an option page in the list on the left
local function CreateListButton(parent, text, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(LIST_W - 8, LIST_ROW_H)
	b.selected = b:CreateTexture(nil, "BACKGROUND")
	b.selected:SetAllPoints()
	b.selected:SetAtlas("Options_List_Active")
	local hover = b:CreateTexture(nil, "HIGHLIGHT")
	hover:SetAllPoints()
	hover:SetAtlas("Options_List_Hover")
	b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	b.text:SetPoint("LEFT", 12, 0)
	b.text:SetPoint("RIGHT", -4, 0)
	b.text:SetJustifyH("LEFT")
	b.text:SetWordWrap(false)
	b.text:SetText(text)
	b:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		onClick()
	end)
	return b
end

-- The options of one page, in a scrolling frame of their own
local function CreateOptionPage(parent, def)
	local view = CreateFrame("Frame", nil, parent)
	view:SetPoint("TOPLEFT", LIST_W + 8, 0)
	view:SetPoint("BOTTOMRIGHT")
	local sp = AM.CreateScrollPage(view)
	view.sp, view.rows = sp, {}
	Header(sp, def.key == "main" and "General" or def.title, true)
	if def.module then
		sp:Add(AM.CreateParagraph("GameFontNormal", AM.MODULE_OFF_NOTE, 1, 0.5, 0.25),
			{ gap = 8, fill = true, shown = function() return not AM:ModuleEnabled(def.module) end })
	end
	for _, item in ipairs(def.items) do
		local create = CREATORS[item.kind]
		if item.kind == "header" then
			Header(sp, item.label, false)
		elseif create and item.inWindow ~= false then
			local row = create(item)
			row.item = item
			table.insert(view.rows, row)
			sp:Add(row, { gap = 2, height = ROW_HEIGHT, fill = true })
		end
	end
	return view
end

local function RefreshOptionPage(view)
	for _, row in ipairs(view.rows) do
		local enabled = AM.OptionEnabled(row.item)
		row:Update()
		row:SetEnabled(enabled)
		if row.label then
			if enabled then row.label:SetTextColor(1, 0.82, 0) else row.label:SetTextColor(0.5, 0.5, 0.5) end
		end
	end
	view.sp:Layout()
end

local function Refresh(p)
	for _, def in ipairs(AM.OPTION_PAGES) do
		local selected = def.key == p.selected
		local button = p.buttons[def.key]
		button.selected:SetShown(selected)
		-- The page of a module that is off is greyed out in the list too
		if def.module and not AM:ModuleEnabled(def.module) then
			button.text:SetTextColor(0.5, 0.5, 0.5)
		elseif selected then
			button.text:SetTextColor(1, 1, 1)
		else
			button.text:SetTextColor(1, 0.82, 0)
		end
		-- Each page is created the first time it is shown
		if selected and not p.views[def.key] then p.views[def.key] = CreateOptionPage(p, def) end
		local view = p.views[def.key]
		if view then view:SetShown(selected) end
	end
	RefreshOptionPage(p.views[p.selected])
end

local function Create(p)
	page = p
	p.buttons, p.views = {}, {}
	p.selected = AM.OPTION_PAGES[1].key

	for i, def in ipairs(AM.OPTION_PAGES) do
		local button = CreateListButton(p, def.key == "main" and "General" or def.title, function()
			p.selected = def.key
			Refresh(p)
		end)
		button:SetPoint("TOPLEFT", 4, -8 - (i - 1) * (LIST_ROW_H + 2))
		p.buttons[def.key] = button
	end
	local line = p:CreateTexture(nil, "ARTWORK")
	line:SetWidth(1)
	line:SetPoint("TOPLEFT", LIST_W + 4, -4)
	line:SetPoint("BOTTOMLEFT", LIST_W + 4, 4)
	line:SetColorTexture(1, 1, 1, 0.15)

	local open = AM.CreateButton(p, "Game Options", LIST_W - 8, function() AM:OpenOptions() end)
	open:SetPoint("BOTTOMLEFT", 4, 8)
	open:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip_SetTitle(GameTooltip, "Game Options")
		GameTooltip:AddLine("Opens Options > AddOns > AltMaster, which has the same options: a change made in one also shows in the other.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	open:SetScript("OnLeave", GameTooltip_Hide)
end

-- Called after any option changes (here or in the game's Options window)
function AM:RefreshSettingsPage()
	if page and page:IsVisible() then Refresh(page) end
end

-- A key bound in the game's Keybindings page shows here too
AM:On("UPDATE_BINDINGS", function() AM:RefreshSettingsPage() end)

AM:RegisterSidePage({ key = "settings", label = "Settings", icon = "Interface\\Icons\\INV_Misc_Gear_01",
	create = Create, refresh = Refresh })
