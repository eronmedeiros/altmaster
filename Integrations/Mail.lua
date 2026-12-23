-- AltMaster: additions to the game's mailbox
--   * An arrow in the "To:" box of the Send Mail tab lists your other characters that can
--     receive the mail (same realm and faction), the last one you mailed first.
local _, AM = ...

local arrow

-- Characters that can receive mail from the logged-in one: same realm and faction, not itself.
-- The last one mailed comes first; the ones never mailed follow, by name.
local function Recipients()
	local me = AM:GetChar()
	local list = {}
	for _, c in ipairs(AM:IterateChars()) do
		if c.guid ~= AM.playerGUID and c.name and me
			and c.realm == me.realm and c.faction == me.faction then
			table.insert(list, c)
		end
	end
	table.sort(list, function(a, b)
		if (a.mailSentAt or 0) ~= (b.mailSentAt or 0) then return (a.mailSentAt or 0) > (b.mailSentAt or 0) end
		return a.name < b.name
	end)
	return list
end

local function BuildMenu(_, root)
	root:CreateTitle("Send to")
	local list = Recipients()
	if #list == 0 then
		root:CreateTitle("|cff999999No other character of this realm and faction|r")
		return
	end
	for _, c in ipairs(list) do
		local text = AM.ColoredName(c) .. " |cff808080" .. (c.level or "") .. "|r"
		if c.mailSentAt then text = text .. "  |cff808080" .. AM.FormatAgo(c.mailSentAt) .. "|r" end
		root:CreateButton(text, function()
			SendMailNameEditBox:SetText(c.name)
			SendMailSubjectEditBox:SetFocus()
		end)
	end
end

-- The arrow sits just right of the "To:" box
local function CreateArrow()
	local box = SendMailNameEditBox
	arrow = CreateFrame("Button", nil, box)
	arrow:SetSize(22, 22)
	arrow:SetPoint("LEFT", box, "RIGHT", 2, 0)
	arrow:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
	arrow:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Down")
	arrow:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")

	arrow:SetScript("OnClick", function(self)
		GameTooltip:Hide()
		MenuUtil.CreateContextMenu(self, BuildMenu)
	end)
	arrow:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("AltMaster")
		GameTooltip:AddLine("Pick one of your characters", 1, 1, 1)
		GameTooltip:Show()
	end)
	arrow:SetScript("OnLeave", GameTooltip_Hide)
end

function AM:UpdateMailArrow()
	local shown = AltMasterDB.settings.mailAltList and self:ModuleEnabled("inventory")
	if shown and not arrow and SendMailNameEditBox then CreateArrow() end
	if arrow then arrow:SetShown(shown and true or false) end
end

AM:On("MAIL_SHOW", function() AM:UpdateMailArrow() end)

---------------------------------------------------------------------------
-- When each character was last mailed (sorts the list above)
---------------------------------------------------------------------------
local pending -- recipient of the mail being sent

hooksecurefunc("SendMail", function(recipient) pending = recipient end)

AM:On("MAIL_SEND_SUCCESS", function()
	if not pending then return end
	local name, realm = pending:match("^([^%-]+)%-?(.*)$")
	pending = nil
	if not name then return end
	local me = AM:GetChar()
	realm = (realm ~= "" and realm) or (me and me.realm)
	name = name:lower()
	for _, c in pairs(AltMasterDB.chars) do
		if c.name and c.name:lower() == name and (c.realm or ""):gsub("%s", "") == (realm or ""):gsub("%s", "") then
			c.mailSentAt = time()
			return
		end
	end
end)

AM:On("MAIL_FAILED", function() pending = nil end)
