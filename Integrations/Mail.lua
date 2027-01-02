-- AltMaster: additions to the game's mailbox
--   * An arrow in the "To:" box of the Send Mail tab lists your other characters that can
--     receive the mail (same realm and faction), the last one you mailed first.
--   * A letter sent to one of your characters is added to its recorded mailbox right away.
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
-- Letters sent to the player's own characters: added to the recorded mailbox of the one that
-- gets them, and when each was last mailed (sorts the list above)
---------------------------------------------------------------------------
local LETTER_SECONDS, COD_SECONDS = 30 * 86400, 3 * 86400 -- how long a letter stays in the mailbox
local money, cod = 0, 0 -- of the letter being written
local pending           -- { to = recipient, letter = } while the server has not answered

hooksecurefunc("SetSendMailMoney", function(copper) money = tonumber(copper) or 0 end)
hooksecurefunc("SetSendMailCOD", function(copper) cod = tonumber(copper) or 0 end)

-- The attachments are only cleared when the server answers, so they can still be read here
hooksecurefunc("SendMail", function(recipient, subject)
	local me = AM:GetChar()
	local letter = {
		sender = me and me.name, subject = subject,
		exp = time() + (cod > 0 and COD_SECONDS or LETTER_SECONDS),
		money = money > 0 and money or nil,
		cod = cod > 0 and cod or nil,
		items = {},
	}
	money, cod = 0, 0
	local byKey = {}
	for i = 1, ATTACHMENTS_MAX_SEND or 12 do
		local name, itemID, icon, count, quality = GetSendMailItem(i)
		if name then
			local link = GetSendMailItemLink(i)
			local key = link or itemID
			local item = byKey[key]
			if not item then
				item = { link = link, id = itemID, icon = icon, q = quality, n = 0, exp = letter.exp, sender = letter.sender, cod = letter.cod }
				byKey[key] = item
				table.insert(letter.items, item)
			end
			item.n = item.n + (count or 1)
		end
	end
	pending = { to = recipient, letter = letter }
end)

AM:On("MAIL_SEND_SUCCESS", function()
	local sent = pending
	pending = nil
	local c = sent and AM:FindChar(sent.to)
	if not c or AM:IsCurrent(c) then return end
	c.mailSentAt = time()
	AM:AddSentLetter(c, sent.letter) -- Core/Scanner.lua
end)

AM:On("MAIL_FAILED", function() pending = nil end)
