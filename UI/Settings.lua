-- AltMaster: "Settings" side tab of the main window. It shows the same options as
-- Options > AddOns > AltMaster, built from AM.OPTION_SECTIONS (Core/Options.lua), and changes
-- them through AM.SetOption, so both places always show the same values.
local _, AM = ...

local ROW_HEIGHT = 30
local LABEL_INDENT = 16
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
		row.label:SetPoint("LEFT", LABEL_INDENT + (item.dependsOn and 16 or 0), 0)
		row.label:SetPoint("RIGHT", row, "CENTER", -20, 0)
		row.label:SetJustifyH("LEFT")
		row.label:SetWordWrap(false)
		row.label:SetText(item.label)
	end
	return row
end

local function CreateCheckboxRow(item)
	local row = CreateRow(item)
	local check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	check:SetSize(26, 26)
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
	-- The window being scaled is this one: apply the value once the player stops moving the slider
	slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
		if row.updating then return end
		AM:Debounce("settingsSlider" .. item.key, 0.4, function() AM.SetOption(item, value) end)
	end, row)

	function row:Update()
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
		for _, choice in ipairs(item.choices()) do
			root:CreateRadio(choice.label, function() return AM.GetOption(item) == choice.value end,
				function() AM.SetOption(item, choice.value) end)
		end
	end)
	function row:Update() dropdown:GenerateMenu() end
	function row:SetEnabled(enabled) dropdown:SetEnabled(enabled) end
	return row
end

local CREATORS = { dropdown = CreateDropdownRow, checkbox = CreateCheckboxRow, slider = CreateSliderRow, button = CreateButtonRow, keybind = CreateKeybindRow }

local function Header(sp, text, first)
	local fs = AM.CreateParagraph("GameFontHighlightLarge", text)
	sp:Add(fs, { gap = first and 4 or 22, fill = true })
	local line = sp.content:CreateTexture(nil, "ARTWORK")
	line:SetHeight(1)
	line:SetColorTexture(1, 1, 1, 0.15)
	sp:Add(line, { gap = 6, height = 1, fill = true })
end

local function Create(p)
	page = p
	local sp = AM.CreateScrollPage(p)
	p.sp = sp
	p.rows = {}

	sp:Add(AM.CreateParagraph("GameFontHighlightSmall",
		"The same options as Options > AddOns > AltMaster: a change made here also shows there. Hover an option for details.",
		0.6, 0.6, 0.6), { gap = 0, fill = true })

	for _, section in ipairs(AM.OPTION_SECTIONS) do
		Header(sp, section.title, false)
		for _, item in ipairs(section.items) do
			local create = CREATORS[item.kind]
			if create and item.inWindow ~= false then
				local row = create(item)
				row.item = item
				table.insert(p.rows, row)
				sp:Add(row, { gap = 2, height = ROW_HEIGHT, fill = true })
			end
		end
	end

	local open = AM.CreateButton(sp.content, "Open the game's Options window", 260, function() AM:OpenOptions() end)
	sp:Add(open, { gap = 24, height = 22, indent = LABEL_INDENT })
end

local function Refresh(p)
	for _, row in ipairs(p.rows) do
		local item = row.item
		local enabled = AM.OptionEnabled(item)
		row:Update()
		row:SetEnabled(enabled)
		if row.label then
			if enabled then row.label:SetTextColor(1, 0.82, 0) else row.label:SetTextColor(0.5, 0.5, 0.5) end
		end
	end
	p.sp:Layout()
end

-- Called after any option changes (here or in the game's Options window)
function AM:RefreshSettingsPage()
	if page and page:IsVisible() then Refresh(page) end
end

-- A key bound in the game's Keybindings page shows here too
AM:On("UPDATE_BINDINGS", function() AM:RefreshSettingsPage() end)

AM:RegisterSidePage({ key = "settings", label = "Settings", icon = "Interface\\Icons\\INV_Misc_Gear_01",
	create = Create, refresh = Refresh })
