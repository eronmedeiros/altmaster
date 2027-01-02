-- AltMaster: "Inventory" tab (bags, bank, mail, auctions and equipment)
-- Items are shown as icons or as a list; in one section per location (Bags, Bank...), per type, or together.
local _, AM = ...

local LEFT_W = 240
local ITEM_SIZE = 36
local ITEM_GAP = 7 -- room for the slot frame around each item
local GRID_ROW_H = ITEM_SIZE + ITEM_GAP
local HEADER_H = AM.SECTION_HEADER_H
local SUBHEADER_H = 22
local FOOTER_H = 26
local NOTE_H = 20

-- Sections that can be shown all together or per bag / per letter
local SPLIT = {
	bags = { field = "bagsByBag", label = "Separate bags", what = "bag" },
	bank = { field = "bankByBag", label = "Separate bags", what = "bag" },
	mail = { field = "mailByLetter", label = "Separate letters", what = "letter" },
}
local LETTER_ICON = "Interface\\Icons\\INV_Letter_15"

-- Section order when items are shown by location
local SECTION_ORDER = { "bags", "bank", "mail", "auctions", "equip" }

local SOURCE_LABEL = { bags = "Bags", bank = "Bank", equip = "Equipped", mail = "Mail", auctions = "Auctions" }

-- Auctions summary: "3 auctions · 1 sold · 1 ended · seen 2h ago"
local function AuctionSummary(c)
	local sold, ended, now = 0, 0, time()
	for _, a in ipairs(c.auctions or {}) do
		local endsBy = AM.AuctionEndsBy(a)
		if a.ahSold then sold = sold + 1 elseif endsBy and endsBy < now then ended = ended + 1 end
	end
	local n = #(c.auctions or {})
	local parts = { string.format("%d %s", n, n == 1 and "auction" or "auctions") }
	if sold > 0 then table.insert(parts, string.format("|cff20ff20%d sold|r", sold)) end
	if ended > 0 then table.insert(parts, string.format("|cffff8040%d ended: open the mailbox|r", ended)) end
	table.insert(parts, "seen " .. AM.FormatAgo(c.auctionsScanned))
	return table.concat(parts, "  ·  ")
end
local MAIL_ICON = "|TInterface\\Icons\\INV_Letter_15:12:12:0:0|t"
local MAIL_WARN_SECONDS = 3 * 86400 -- mail expiring sooner than this is shown in red

-- "Mail 5" in white, or red when some mail is about to expire
local function MailBadge(c)
	if (c.mailLetters or 0) == 0 then return "" end
	local color = c.mailExpires and AM.MailExpiryColor(c.mailExpires - time()) or "|cffffffff"
	return string.format("  %s%s%d|r", MAIL_ICON, color, c.mailLetters)
end

-- When the mailbox was recorded, and the letters your characters sent to it after that
local function MailSeen(c)
	if not c.mailScanned then return "|cffff8040only letters from your characters: mailbox not opened yet|r" end
	local text = "seen " .. AM.FormatAgo(c.mailScanned)
	if (c.mailAdded or 0) > 0 then text = text .. string.format("  ·  %d sent by your characters since", c.mailAdded) end
	return text
end

-- hidden: the locations turned off in the Filter menu
local state = { hidden = {}, search = "", allChars = false }
local panelRef

---------------------------------------------------------------------------
-- Character list (left)
---------------------------------------------------------------------------
local function CharInitRow(row)
	row.classIcon = row:CreateTexture(nil, "ARTWORK")
	row.classIcon:SetSize(AM.CHAR_ICON_SIZE, AM.CHAR_ICON_SIZE)
	row.classIcon:SetPoint("LEFT", 3, 0)
	row.name = AM.CreateText(row, "GameFontHighlight", "LEFT", LEFT_W - 46)
	row.name:SetPoint("TOPLEFT", row.classIcon, "TOPRIGHT", 5, 2)
	row.sub = AM.CreateText(row, "GameFontDisable", "LEFT", LEFT_W - 46)
	row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -1)
	row:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			AM:ShowCharacterWindow(self.char)
		else
			AM.inventorySelected = self.char.guid
			AM:RefreshUI("inventory")
		end
	end)
	row:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(AM.ColoredName(self.char))
		GameTooltip:AddLine("Left-click: select this character", 1, 1, 1)
		GameTooltip:AddLine("Right-click: open Character Info", 1, 1, 1)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
end

local function CharFillRow(row, c)
	row.char = c
	AM.SetCharIcon(row.classIcon, c)
	row.name:SetText(AM.ColoredName(c) .. " |cff808080" .. (c.level or "") .. "|r")
	local bags = c.bagSlots and string.format("Bags %d/%d", (c.bagSlots - (c.bagFree or 0)), c.bagSlots) or "Bags ?"
	local bank = c.bankSlots and string.format("Bank %d/%d", (c.bankSlots - (c.bankFree or 0)), c.bankSlots) or "|cffff8040Bank ?|r"
	row.sub:SetText(bags .. "  " .. bank .. MailBadge(c))
	row.selected:SetShown(c.guid == AM.inventorySelected)
end

---------------------------------------------------------------------------
-- Item grid (each list row holds N item buttons)
---------------------------------------------------------------------------
-- Section header (title, details) and total footer (line above, text)
local function InitHeader(row)
	AM.CreateSectionHeader(row, function() AM:RefreshUI("inventory") end)
	row.note = AM.CreateText(row, "GameFontDisable", "LEFT")
	row.note:SetPoint("BOTTOMLEFT", 2, 4)
	row.note:SetPoint("RIGHT", row, "RIGHT", -10, 0)
	row.title = AM.CreateText(row, "GameFontNormal", "LEFT")
	-- "Separate bags" / "Separate letters" switch on the right of a section header
	row.toggle = AM.CreateCheckBox(row, 16)
	row.toggle:SetFrameLevel(row.fold:GetFrameLevel() + 2) -- clicks on it do not close the section
	row.toggle.label = AM.CreateText(row.toggle, "GameFontNormal", "LEFT")
	row.toggle.label:SetPoint("LEFT", row.toggle, "RIGHT", 4, 0)
	row.toggle:SetScript("OnClick", function(self)
		AltMasterDB.settings.inventorySplit[self.key] = self:GetChecked() and true or false
		AM:RefreshUI("inventory")
	end)
	row.toggle:SetScript("OnEnter", function(self)
		local what = SPLIT[self.key].what
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(SPLIT[self.key].label)
		GameTooltip:AddLine("Checked: items grouped per " .. what .. ".", 1, 1, 1, true)
		GameTooltip:AddLine("Unchecked: all items together.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	row.toggle:SetScript("OnLeave", GameTooltip_Hide)
	row.toggle:Hide()

	row.detail = AM.CreateText(row, "GameFontDisable", "LEFT")
	row.detail:SetPoint("LEFT", row.title, "RIGHT", 10, 0)
	row.detail:SetPoint("RIGHT", row.headerBar, "RIGHT", -150, 0)

	-- Bag / letter header inside a section: icon, name, details
	row.subIcon = row:CreateTexture(nil, "ARTWORK")
	row.subIcon:SetSize(16, 16)
	row.subIcon:SetPoint("BOTTOMLEFT", 10, 3)
	row.subTitle = AM.CreateText(row, "GameFontHighlight", "LEFT")
	row.subTitle:SetPoint("LEFT", row.subIcon, "RIGHT", 5, 0)
	row.subDetail = AM.CreateText(row, "GameFontDisable", "LEFT")
	row.subDetail:SetPoint("LEFT", row.subTitle, "RIGHT", 8, 0)
	row.subDetail:SetPoint("RIGHT", row, "RIGHT", -10, 0)
	row.footer = AM.CreateText(row, "GameFontNormal", "LEFT")
	row.footer:SetPoint("LEFT", 2, -3)
	row.topLine = row:CreateTexture(nil, "ARTWORK")
	row.topLine:SetColorTexture(1, 0.82, 0, 0.25)
	row.topLine:SetHeight(1)
	row.topLine:SetPoint("TOPLEFT", 0, -3)
	row.topLine:SetPoint("TOPRIGHT", 0, -3)
end

-- Returns true when the row is a header or footer
local function FillHeader(row, data)
	local header, footer, sub = data.header, data.footer, data.subheader
	row.title:SetPoint("LEFT", row.headerBar, "LEFT", AM.FillSectionHeader(row, header ~= nil, data.fold), 0)
	row.note:SetShown(data.note ~= nil)
	row.note:SetText(data.note or "")
	row.subIcon:SetShown(sub ~= nil)
	row.subTitle:SetShown(sub ~= nil)
	row.subDetail:SetShown(sub ~= nil)
	if sub then
		row.subIcon:SetTexture(data.icon or "Interface\\Icons\\INV_Misc_Bag_08")
		row.subTitle:SetText(sub)
		row.subDetail:SetText(data.detail or "")
	end
	row.toggle:SetShown(data.toggle ~= nil)
	if data.toggle then
		row.toggle.key = data.toggle
		row.toggle.label:SetText(SPLIT[data.toggle].label)
		row.toggle:SetPoint("RIGHT", row.headerBar, "RIGHT", -18 - row.toggle.label:GetStringWidth(), 0)
		row.toggle:SetChecked(AltMasterDB.settings.inventorySplit[data.toggle] and true or false)
	end
	row.title:SetShown(header ~= nil)
	row.detail:SetShown(header ~= nil)
	row.footer:SetShown(footer ~= nil)
	row.topLine:SetShown(footer ~= nil)
	if header then
		row.title:SetText(header)
		row.detail:SetText(data.detail or "")
	end
	if footer then row.footer:SetText(footer) end
	return header ~= nil or footer ~= nil or sub ~= nil or data.note ~= nil
end

local function RowHeight(data, default)
	if data.header then return HEADER_H end
	if data.subheader then return SUBHEADER_H end
	if data.footer then return FOOTER_H end
	if data.note then return NOTE_H end
	return default
end

local TotalText, CountOf, SortItems = AM.TotalText, AM.CountItems, AM.SortItems

-- Adds items to the rows: perRow items per row in the icon view, or one per row in the list view
-- (perRow nil). where: their location, or a table with the location of each item.
local function AddItems(rows, items, perRow, where)
	if perRow then return AM.AddItemRows(rows, items, perRow) end
	for _, it in ipairs(items) do
		table.insert(rows, { item = it, source = type(where) == "table" and where[it] or where })
	end
end

-- The setting with the view of what is shown now: one character, or every character
local function ViewKey()
	return state.allChars and "inventoryViewAll" or "inventoryView"
end

local function GridInitRow(row)
	row.buttons = {}
	row.highlight:SetAlpha(0)
	row.stripe:SetAlpha(0)
	InitHeader(row)
end

local function GridFillRow(row, data)
	FillHeader(row, data)
	local items = data.items or {}
	for i, item in ipairs(items) do
		local b = row.buttons[i]
		if not b then
			b = AM.CreateItemButton(row, ITEM_SIZE, true)
			-- Items of every character: the owners that the counts in the item's tooltip
			-- (Integrations/Tooltip.lua) leave out: equipped items, or all if that option is off
			b:HookScript("OnEnter", function(self)
				local it = self.item
				if not it or not it.owners then return end
				local all = not (it.id and AltMasterDB.settings.tooltipOwners)
				local first = true
				for _, o in ipairs(it.owners) do
					if all or o.source == "equip" then
						if first then GameTooltip:AddLine(" "); first = false end
						GameTooltip:AddDoubleLine(AM.ColoredName(o.char), o.n .. "x  ·  " .. SOURCE_LABEL[o.source], 1, 1, 1, 1, 1, 1)
					end
				end
				GameTooltip:Show()
			end)
			b:SetPoint("TOPLEFT", row, "TOPLEFT", 4 + (i - 1) * (ITEM_SIZE + ITEM_GAP), -4)
			row.buttons[i] = b
		end
		b:SetItem(item)
	end
	for i = #items + 1, #row.buttons do
		row.buttons[i]:SetItem(nil)
	end
end

---------------------------------------------------------------------------
-- List view: one item per row, with its owner when the items of every character are shown
---------------------------------------------------------------------------
local function ResultInitRow(row)
	row.item = AM.CreateItemButton(row, 20)
	row.item:SetPoint("LEFT", 4, 0)
	row.name = AM.CreateText(row, "GameFontHighlight", "LEFT", 250)
	row.name:SetPoint("LEFT", row.item, "RIGHT", 6, 0)
	row.owner = AM.CreateText(row, "GameFontHighlight", "LEFT", 150)
	row.owner:SetPoint("LEFT", row, "LEFT", 290, 0)
	row.where = AM.CreateText(row, "GameFontDisable", "LEFT", 140)
	InitHeader(row)
	-- The whole row shows the item's tooltip
	row:SetScript("OnEnter", function(self)
		if self.item:IsShown() then self.item:GetScript("OnEnter")(self.item) end
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function(self)
		if IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP") then
			if self.item:IsShown() then self.item:Click() end
			return
		end
		if not self.char then return end
		AM.inventorySelected = self.char.guid
		state.allChars = false
		panelRef.allCheck:SetChecked(false)
		AM:RefreshUI("inventory")
	end)
end

local function ResultFillRow(row, r)
	local special = FillHeader(row, r)
	for _, region in ipairs({ row.item, row.name, row.owner, row.where }) do region:SetShown(not special) end
	row.highlight:SetAlpha(special and 0 or 0.5)
	if special then
		row.char = nil
		row.stripe:Hide()
		return
	end
	local item = r.item or r -- one character's items come as { item =, source = }
	row.char = r.char
	row.item:SetItem(item)
	row.name:SetText(item.link or item.name or "?")
	row.owner:SetText(r.char and AM.ColoredName(r.char) or "")
	row.where:SetPoint("LEFT", row, "LEFT", r.char and 445 or 290, 0)
	if r.letters then -- gold in a letter
		row.where:SetText(SOURCE_LABEL.mail .. (r.sender and ("  ·  " .. r.sender) or ""))
		return
	end
	row.where:SetText((item.n or 1) .. "x  ·  " .. SOURCE_LABEL[r.source])
end

---------------------------------------------------------------------------
-- Data collection
---------------------------------------------------------------------------
local function Matches(item)
	if state.search == "" then return true end
	local name = AM.ItemNameFromLink(item.link) or item.name
	return name and name:lower():find(state.search, 1, true)
end


local function Wanted(src)
	return not state.hidden[src]
end

-- The locations turned on in the Filter menu, in section order
local function WantedList()
	local list = {}
	for _, src in ipairs(SECTION_ORDER) do
		if Wanted(src) then table.insert(list, src) end
	end
	return list
end

-- Matching items of a list, sorted
local function Filter(list, bySlot)
	local out = {}
	for _, it in ipairs(list or {}) do
		if Matches(it) then table.insert(out, it) end
	end
	return SortItems(out, bySlot)
end

-- Matching items of one location
local function ItemsOf(c, src)
	return Filter(c[src], src == "equip")
end

-- Header of one bag or letter inside a split section
local function GroupHeader(src, g, found)
	local prefix = found and string.format("|cffffffff%s found|r  ·  ", AM.FormatNumber(found)) or ""
	if src == "mail" then
		local parts = {}
		if g.exp then
			local left = g.exp - time()
			table.insert(parts, (left < MAIL_WARN_SECONDS and "|cffff3030" or "") .. "expires in "
				.. (left > 0 and AM.FormatDuration(left) or "now") .. "|r")
		end
		if g.money then table.insert(parts, AM.FormatGoldAt("inventory", g.money)) end
		if g.cod then table.insert(parts, "|cffff8040COD|r " .. AM.FormatGoldAt("inventory", g.cod)) end
		if #g.items == 0 then table.insert(parts, "no items") end
		local title = (g.sender and ("From " .. g.sender) or "Letter") .. ((g.subject and g.subject ~= "") and (": " .. g.subject) or "")
		return { subheader = title, icon = LETTER_ICON, detail = prefix .. table.concat(parts, "  ·  ") }
	end
	return { subheader = g.name or "?", icon = g.icon,
		detail = prefix .. string.format("%d of %d free", g.free or 0, g.slots or 0) }
end

-- Every matching item of the selected locations, in one list, and the location of each
local function CollectItems(c)
	local out, where = {}, {}
	for _, src in ipairs(SECTION_ORDER) do
		if Wanted(src) then
			for _, it in ipairs(ItemsOf(c, src)) do
				table.insert(out, it)
				where[it] = src
			end
		end
	end
	return SortItems(out), where
end

-- Section header details: free slots, when it was recorded, mail summary
local function SectionDetail(c, src, count)
	if src == "equip" then
		return string.format("%d items", count)
	elseif src == "bags" then
		if not c.bagSlots then return "not recorded yet" end
		return string.format("%d of %d free", c.bagFree or 0, c.bagSlots)
	elseif src == "bank" then
		if not c.bankScanned then return "|cffff8040not recorded yet: visit the bank once with this character|r" end
		return string.format("%d of %d free  ·  seen %s", c.bankFree or 0, c.bankSlots or 0, AM.FormatAgo(c.bankScanned))
	elseif src == "auctions" then
		if not c.auctionsScanned then return "|cffff8040not recorded yet: open the auction house once with this character|r" end
		return AuctionSummary(c)
	elseif src == "mail" then
		if not c.mailScanned and (c.mailLetters or 0) == 0 then return "|cffff8040not recorded yet: open a mailbox once with this character|r" end
		local parts = { string.format("%d letters", c.mailLetters or 0) }
		if (c.mailMoney or 0) > 0 then table.insert(parts, AM.FormatGoldAt("inventory", c.mailMoney)) end
		if c.mailExpires then
			local left = c.mailExpires - time()
			table.insert(parts, (left < MAIL_WARN_SECONDS and "|cffff3030" or "") .. "first expires in "
				.. (left > 0 and AM.FormatDuration(left) or "now") .. "|r")
		end
		table.insert(parts, MailSeen(c))
		return table.concat(parts, "  ·  ")
	end
	return ""
end


-- Locations never recorded for this character, and how to record them
local NOT_RECORDED = {
	bags = { field = "bagSlots", how = "log in" },
	bank = { field = "bankScanned", how = "visit the bank" },
	mail = { field = "mailScanned", how = "open a mailbox" },
	auctions = { field = "auctionsScanned", how = "open the auction house" },
	equip = { field = "equipScanned", how = "log in" },
}

-- Rows: section headers followed by their items (perRow: see AddItems). With several locations shown, the ones
-- without anything in them are only named, in one line at the end.
local function SectionRows(c, perRow)
	local rows, total, count = {}, 0, 0
	local searching = state.search ~= ""
	local several = #WantedList() > 1
	local empty, missing = {}, {}
	for _, src in ipairs(SECTION_ORDER) do
		if Wanted(src) then
			local items = ItemsOf(c, src)
			total = total + #items
			count = count + CountOf(items)
			local nothing = #items == 0 and not (src == "mail" and (c.mailLetters or 0) > 0)
			if nothing and not searching and several then
				local info = NOT_RECORDED[src]
				if c[info.field] then
					table.insert(empty, SOURCE_LABEL[src])
				else
					table.insert(missing, SOURCE_LABEL[src] .. " (" .. info.how .. ")")
				end
			-- While searching, sections without matches are left out, and the others are all open
			elseif #items > 0 or not searching then
				local closed = not searching and AM.SectionCollapsed(src)
				local detail = SectionDetail(c, src, #items)
				if state.search ~= "" then
					detail = string.format("|cffffffff%s found|r  ·  %s", AM.FormatNumber(CountOf(items)), detail)
				end
				local split = SPLIT[src]
				local groups = split and c[split.field]
				local splitOn = split and AltMasterDB.settings.inventorySplit[src]
				table.insert(rows, { header = SOURCE_LABEL[src], detail = detail, toggle = split and not closed and src or nil,
					fold = not searching and src or nil })
				if closed then
					-- Only the header
				elseif splitOn and groups then
					-- One group per bag / letter (while searching, only groups with matches)
					for _, g in ipairs(groups) do
						local groupItems = Filter(g.items)
						if #groupItems > 0 or state.search == "" then
							table.insert(rows, GroupHeader(src, g, state.search ~= "" and CountOf(groupItems) or nil))
							AddItems(rows, groupItems, perRow, src)
						end
					end
				else
					AddItems(rows, items, perRow, src)
				end
			end
		end
	end
	if #empty > 0 then table.insert(rows, { note = "Empty: " .. table.concat(empty, ", ") }) end
	if #missing > 0 then
		table.insert(rows, { note = "|cffff8040Not recorded yet: " .. table.concat(missing, ", ") .. "|r" })
	end
	return rows, total, count
end

-- Rows in one section per item type
local function TypeRows(items, perRow, where)
	local rows = {}
	local searching = state.search ~= ""
	for _, t in ipairs(AM.GroupByType(items)) do
		local fold = "type:" .. t.key
		local count = CountOf(t.items)
		table.insert(rows, { header = t.label, fold = not searching and fold or nil,
			detail = string.format("%s %s", AM.FormatNumber(count), searching and "found" or count == 1 and "item" or "items") })
		if searching or not AM.SectionCollapsed(fold) then AddItems(rows, t.items, perRow, where) end
	end
	return rows
end

local function CollectAllChars()
	local out = {}
	for _, c in ipairs(AM:IterateChars()) do
		for _, src in ipairs(SECTION_ORDER) do
			if Wanted(src) then
				for _, it in ipairs(c[src] or {}) do
					if Matches(it) then
						local r = { char = c, source = src }
						for k, v in pairs(it) do r[k] = v end
						r.n = it.n or 1
						table.insert(out, r)
					end
				end
			end
		end
	end
	table.sort(out, function(a, b)
		local na, nb = AM.ItemNameFromLink(a.link) or a.name or "", AM.ItemNameFromLink(b.link) or b.name or ""
		if na ~= nb then return na < nb end
		return a.n > b.n
	end)
	return out
end

-- Gold waiting in the mail: transfers, auction house sales, refunded bids...
-- The icon is the amount's highest coin: gold, silver or copper
local function CoinIcon(copper)
	return "Interface\\Icons\\INV_Misc_Coin_0" .. (copper >= 10000 and 1 or copper >= 100 and 3 or 5)
end
local GOLD_TOOLTIP_LETTERS = 20

local function GoldTooltip(item)
	GameTooltip:AddDoubleLine("Gold in the mail", AM.FormatGoldCompact(item.gold), 1, 0.82, 0, 1, 1, 1)
	for i, letter in ipairs(item.letters) do
		if i > GOLD_TOOLTIP_LETTERS then
			GameTooltip:AddLine(string.format("and %d more letters", #item.letters - GOLD_TOOLTIP_LETTERS), 0.6, 0.6, 0.6)
			break
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddDoubleLine(AM.ColoredName(letter.char), AM.FormatGoldCompact(letter.gold), 1, 1, 1, 1, 1, 1)
		if letter.subject then GameTooltip:AddLine(letter.subject, 1, 1, 1) end
		local left = letter.exp and letter.exp - time()
		GameTooltip:AddDoubleLine(letter.sender and ("From " .. letter.sender) or " ",
			left and (AM.MailExpiryColor(left) .. (left > 0 and ("Expires in " .. AM.FormatDuration(left)) or "Expired") .. "|r") or " ",
			0.7, 0.7, 0.7, 1, 1, 1)
	end
end

-- One entry per letter with gold, of every character, the largest amounts first. The search looks
-- for the word "gold", the subject and the sender.
local function CollectGold()
	local out = {}
	if not Wanted("mail") then return out end
	for _, c in ipairs(AM:IterateChars()) do
		for _, letter in ipairs(c.mailByLetter or {}) do
			local subject = letter.subject ~= "" and letter.subject or nil
			local text = ("gold " .. (subject or "") .. " " .. (letter.sender or "")):lower()
			if (letter.money or 0) > 0 and (state.search == "" or text:find(state.search, 1, true)) then
				local entry = { char = c, source = "mail", gold = letter.money, subject = subject, sender = letter.sender,
					exp = letter.exp, icon = CoinIcon(letter.money), tooltip = GoldTooltip,
					name = AM.FormatGoldAt("inventory", letter.money) .. (subject and ("  |cff808080" .. subject .. "|r") or "") }
				entry.letters = { entry }
				table.insert(out, entry)
			end
		end
	end
	table.sort(out, function(a, b)
		if a.gold ~= b.gold then return a.gold > b.gold end
		return (a.char.name or "") < (b.char.name or "")
	end)
	return out
end

local function SumGold(letters)
	local total = 0
	for _, letter in ipairs(letters) do total = total + letter.gold end
	return total
end

-- "5g 20s in 3 letters"
local function GoldText(letters)
	return string.format("%s in %d %s", AM.FormatGoldAt("inventory", SumGold(letters)), #letters, #letters == 1 and "letter" or "letters")
end

-- The gold of every letter in a single icon, like the other items; its tooltip lists the letters
local function GoldItem(letters)
	local total = SumGold(letters)
	local short = total >= 10000 and math.floor(total / 10000) .. "g" or total >= 100 and math.floor(total / 100) .. "s" or total .. "c"
	return { icon = CoinIcon(total), gold = total, letters = letters, countText = short, tooltip = GoldTooltip }
end

-- One entry per item, with the total count, instead of one per stack.
-- owners: { { char =, source =, n = }, ... }, one per character and location
local function MergeItems(results)
	local out, byKey = {}, {}
	for _, r in ipairs(results) do
		-- With the name: the same item can have several suffixes ("... of the Bear")
		local key = (r.id or "") .. ":" .. (AM.ItemNameFromLink(r.link) or r.name or "")
		local entry = byKey[key]
		if not entry then
			entry = { stacks = 0, n = 0, owners = {}, first = r }
			byKey[key] = entry
			table.insert(out, entry)
		end
		entry.stacks = entry.stacks + 1
		entry.n = entry.n + r.n
		local owner
		for _, o in ipairs(entry.owners) do
			if o.char == r.char and o.source == r.source then owner = o end
		end
		if owner then
			owner.n = owner.n + r.n
		else
			table.insert(entry.owners, { char = r.char, source = r.source, n = r.n })
		end
	end
	for i, entry in ipairs(out) do
		local r = entry.first
		local item = { id = r.id, link = r.link, name = r.name, icon = r.icon, q = r.q }
		-- A single stack keeps its details (mail expiration, auction price...)
		if entry.stacks == 1 then
			for k, v in pairs(r) do item[k] = v end
		end
		item.n, item.owners = entry.n, entry.owners
		out[i] = item
	end
	return out
end

-- All-alts results: in sections by location or type, or together, then the total (perRow: see AddItems).
-- gold: the letters with gold (CollectGold). They come first, in the Mail section or in one of their own.
local function ResultRows(results, gold, group, perRow)
	if #results == 0 and #gold == 0 then return {} end
	local rows = {}
	local function Add(list, letters)
		if perRow then
			local items = SortItems(MergeItems(list))
			if #letters > 0 then table.insert(items, 1, GoldItem(letters)) end
			return AddItems(rows, items, perRow)
		end
		for _, r in ipairs(letters) do table.insert(rows, r) end
		for _, r in ipairs(list) do table.insert(rows, r) end
	end
	local function Summary(list, letters)
		local count, chars, nChars = 0, {}, 0
		local function AddChar(c)
			if not chars[c.guid] then chars[c.guid] = true; nChars = nChars + 1 end
		end
		for _, r in ipairs(list) do
			count = count + r.n
			AddChar(r.char)
		end
		for _, r in ipairs(letters) do AddChar(r.char) end
		return count, nChars
	end
	local sections = {}
	if group == "type" then
		if #gold > 0 then table.insert(sections, { label = "Gold", fold = "type:gold", items = {}, gold = gold }) end
		for _, t in ipairs(AM.GroupByType(results)) do
			table.insert(sections, { label = t.label, fold = "type:" .. t.key, items = t.items })
		end
	elseif group == "location" then
		for _, src in ipairs(SECTION_ORDER) do
			local list = {}
			for _, r in ipairs(results) do
				if r.source == src then table.insert(list, r) end
			end
			local letters = src == "mail" and gold or nil
			if #list > 0 or (letters and #letters > 0) then
				table.insert(sections, { label = SOURCE_LABEL[src], fold = src, items = list, gold = letters })
			end
		end
	end
	if #sections > 0 then
		local searching = state.search ~= ""
		for _, section in ipairs(sections) do
			local letters = section.gold or {}
			local count, nChars = Summary(section.items, letters)
			local parts = {}
			if #section.items > 0 then
				table.insert(parts, string.format("|cffffffff%s %s|r", AM.FormatNumber(count),
					searching and "found" or count == 1 and "item" or "items"))
			end
			if #letters > 0 then table.insert(parts, "|cffffffff" .. GoldText(letters) .. "|r") end
			table.insert(parts, string.format("%d %s", nChars, nChars == 1 and "character" or "characters"))
			table.insert(rows, { header = section.label, fold = not searching and section.fold or nil,
				detail = table.concat(parts, "  ·  ") })
			if searching or not AM.SectionCollapsed(section.fold) then Add(section.items, letters) end
		end
	else
		Add(results, gold)
	end
	local count, nChars = Summary(results, gold)
	local goldText = #gold > 0 and "|cffffffff" .. GoldText(gold) .. "|r"
	local onChars = string.format(" on |cffffffff%d|r %s", nChars, nChars == 1 and "character" or "characters")
	if #results == 0 then
		table.insert(rows, { footer = "Total: " .. goldText .. onChars })
	else
		table.insert(rows, { footer = TotalText(count, #results, onChars .. (goldText and "  ·  " .. goldText or "")) })
	end
	return rows
end

---------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------
local NOTHING_SELECTED = "Nothing selected.\nChoose what to show in the Filter menu."

-- Filter menu: a check box per location, then "Only Bags" etc. to pick a single one. The menu stays open.
local function SetupFilterMenu(dropdown)
	dropdown:SetupMenu(function(_, root)
		for _, src in ipairs(SECTION_ORDER) do
			root:CreateCheckbox(SOURCE_LABEL[src], function() return Wanted(src) end, function()
				state.hidden[src] = (not state.hidden[src]) or nil
				AM:RefreshUI("inventory")
			end)
		end
		root:CreateDivider()
		for _, src in ipairs(SECTION_ORDER) do
			root:CreateButton("Only " .. SOURCE_LABEL[src], function()
				for _, other in ipairs(SECTION_ORDER) do state.hidden[other] = other ~= src or nil end
				AM:RefreshUI("inventory")
				return MenuResponse.Refresh
			end)
		end
	end)
	-- The game's reset button on the dropdown shows everything again
	dropdown:SetDefaultCallback(function()
		wipe(state.hidden)
		AM:RefreshUI("inventory")
	end)
	dropdown:SetIsDefaultCallback(function() return next(state.hidden) == nil end)
end

local function Create(panel)
	panelRef = panel

	-- Left: characters
	local left = CreateFrame("Frame", nil, panel)
	left:SetPoint("TOPLEFT", 0, 0)
	left:SetPoint("BOTTOMLEFT", 0, 0)
	left:SetWidth(LEFT_W)
	local sort = AM.CreateCharSortDropdown(left, "inventoryCharSort", { "name", "level", "free" },
		function() AM:RefreshUI("inventory") end)
	sort:SetPoint("TOPLEFT", 0, 0)
	sort:SetPoint("TOPRIGHT", -14, 0)
	panel.charSort = sort
	panel.charList = AM.CreateScrollList(left, 36, CharInitRow, CharFillRow)
	panel.charList:SetPoint("TOPLEFT", 0, -30)
	panel.charList:SetPoint("BOTTOMRIGHT", -14, 0)

	local divider = panel:CreateTexture(nil, "ARTWORK")
	divider:SetColorTexture(1, 0.82, 0, 0.2)
	divider:SetWidth(1)
	divider:SetPoint("TOPLEFT", left, "TOPRIGHT", 4, 0)
	divider:SetPoint("BOTTOMLEFT", left, "BOTTOMRIGHT", 4, 0)

	-- Right: filters, search and items
	local right = CreateFrame("Frame", nil, panel)
	right:SetPoint("TOPLEFT", left, "TOPRIGHT", 14, 0)
	right:SetPoint("BOTTOMRIGHT", 0, 0)
	panel.right = right

	panel.filter = CreateFrame("DropdownButton", nil, right, "WowStyle1FilterDropdownTemplate")
	panel.filter:SetPoint("TOPLEFT", 2, -2)
	SetupFilterMenu(panel.filter)

	panel.search = AM.CreatePanelSearchBox(panel, function(text)
		state.search = text:lower()
		AM:RefreshUI("inventory")
	end)

	local check = AM.CreateCheckBox(right, 18)
	check:SetScript("OnClick", function(self)
		state.allChars = self:GetChecked() and true or false
		AM:RefreshUI("inventory")
	end)
	check.label = AM.CreateText(check, "GameFontNormal", "LEFT")
	check.label:SetPoint("LEFT", check, "RIGHT", 4, 0)
	check.label:SetText("All Alts")
	check:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Search all characters")
		GameTooltip:AddLine("Shows who owns each item and where it is.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	check:SetScript("OnLeave", GameTooltip_Hide)
	panel.allCheck = check

	-- The locations shown, on the right of the second line; empty when all of them are
	panel.filterText = AM.CreateText(right, "GameFontHighlight", "RIGHT")
	panel.filterText:SetPoint("TOPRIGHT", -20, -33)

	-- One section per location or per type, or every item together
	panel.group = AM.CreateGroupDropdown(right, "inventoryGroup", {
		{ value = "location", label = "Location" },
		{ value = "type", label = "Type" },
		{ value = "none", label = "None" },
	}, function() AM:RefreshUI("inventory") end)
	panel.group:SetPoint("LEFT", panel.filter, "RIGHT", 14, 0) -- room for the filter's reset button

	-- List or icons; one choice for a single character and another for All Alts
	local list = AM.CreateCheckBox(right, 18)
	list.label = AM.CreateText(list, "GameFontNormal", "LEFT")
	list.label:SetPoint("LEFT", list, "RIGHT", 4, 0)
	list.label:SetText("View as List")
	list:SetPoint("LEFT", panel.group, "RIGHT", 10, 0)
	check:SetPoint("LEFT", list.label, "RIGHT", 16, 0)
	list:SetScript("OnClick", function(self)
		AltMasterDB.settings[ViewKey()] = self:GetChecked() and "list" or "icons"
		AM:RefreshUI("inventory")
	end)
	list:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("View as List")
		GameTooltip:AddLine("Checked: one item per line, with its name.", 1, 1, 1, true)
		GameTooltip:AddLine("Unchecked: item icons, like in the bags.", 1, 1, 1, true)
		GameTooltip:AddLine("Saved separately for one character and for All Alts.", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	list:SetScript("OnLeave", GameTooltip_Hide)
	panel.listCheck = list

	panel.info = AM.CreateText(right, "GameFontNormal", "LEFT")
	panel.collapseAll = AM.CreateCollapseAllButton(right, panel.info, function() AM:RefreshUI("inventory") end)
	panel.collapseAll:SetPoint("TOPLEFT", 0, -28)
	panel.info:SetPoint("LEFT", panel.collapseAll, "LEFT", 2, 0)
	panel.info:SetPoint("RIGHT", panel.filterText, "LEFT", -8, 0)
	panel.info:SetWordWrap(false)

	panel.grid = AM.CreateScrollList(right, GRID_ROW_H, GridInitRow, GridFillRow, function(data)
		return RowHeight(data, GRID_ROW_H)
	end)
	panel.grid:SetPoint("TOPLEFT", 0, -54)
	panel.grid:SetPoint("BOTTOMRIGHT", -20, 0)

	panel.results = AM.CreateScrollList(right, 24, ResultInitRow, ResultFillRow, function(data)
		return RowHeight(data, 24)
	end)
	panel.results:SetPoint("TOPLEFT", 0, -54)
	panel.results:SetPoint("BOTTOMRIGHT", -20, 0)

	panel.empty = AM.CreateText(right, "GameFontDisable", "CENTER", 500)
	panel.empty:SetWordWrap(true)
	panel.empty:SetPoint("CENTER", 0, -20)
end

local function ShowList(panel, which)
	-- The scroll bar follows its ScrollBox (see AM.CreateScrollList)
	panel.grid:SetShown(which == "grid")
	panel.results:SetShown(which == "results")
end

local function Refresh(panel)
	-- Character list
	panel.charSort:Sync()
	local chars = AM.SortChars(AM:IterateChars(), AltMasterDB.settings.inventoryCharSort)
	if not AM.inventorySelected or not AltMasterDB.chars[AM.inventorySelected] then
		AM.inventorySelected = AM.playerGUID
	end
	panel.charList:SetList(chars)

	local wanted = WantedList()
	-- The only location shown, if there is just one
	local single = #wanted == 1 and wanted[1] or nil
	local labels = {}
	for _, src in ipairs(wanted) do table.insert(labels, SOURCE_LABEL[src]) end
	panel.filterText:SetText(#wanted == 0 and "|cffff8040Nothing selected|r"
		or #wanted < #SECTION_ORDER and table.concat(labels, ", ") or "")
	panel.filter:ValidateResetState()

	panel.empty:Hide()

	local listView = AltMasterDB.settings[ViewKey()] == "list"
	local shownList = listView and panel.results or panel.grid
	local perRow = not listView and AM.ItemsPerRow(panel.grid:GetWidth(), ITEM_SIZE, ITEM_GAP, "itemColumns") or nil
	panel.listCheck:SetChecked(listView)
	local group = AltMasterDB.settings.inventoryGroup
	panel.group:Sync()
	ShowList(panel, listView and "results" or "grid")

	if state.allChars then
		-- Without a search: every item of every character (of the locations in the filter)
		local results = CollectAllChars()
		local gold = CollectGold()
		local rows = ResultRows(results, gold, group, perRow)
		shownList:SetList(rows)
		panel.collapseAll:SetSections(rows)
		if state.search == "" then
			panel.info:SetText(string.format("%d items across all characters  ·  type an item name to search", #results))
		else
			panel.info:SetText(string.format("%d results across all characters", #results + #gold))
		end
		if #results == 0 and #gold == 0 then
			panel.empty:SetText(#wanted == 0 and NOTHING_SELECTED
				or state.search == "" and "No items recorded yet." or "No character has this item.")
			panel.empty:Show()
		end
		return
	end

	local c = AltMasterDB.chars[AM.inventorySelected]
	if not c then shownList:SetList({}); panel.collapseAll:SetSections({}); return end

	local byLocation = group == "location"
	local rows, itemCount, count = {}, 0, 0
	if byLocation then
		rows, itemCount, count = SectionRows(c, perRow)
	else
		local items, where = CollectItems(c)
		itemCount, count = #items, CountOf(items)
		if group == "type" then rows = TypeRows(items, perRow, where) else AddItems(rows, items, perRow, where) end
	end
	-- While searching: total of what was found, under the items
	if state.search ~= "" and itemCount > 0 then
		table.insert(rows, { footer = TotalText(count, itemCount) })
	end
	shownList:SetList(rows)
	panel.collapseAll:SetSections(rows)

	local parts = { AM.ColoredName(c) }
	if single == "auctions" then
		if c.auctionsScanned then table.insert(parts, AuctionSummary(c)) end
	elseif single == "mail" then
		if c.mailScanned or (c.mailLetters or 0) > 0 then
			table.insert(parts, string.format("%d letters", c.mailLetters or 0))
			if (c.mailHidden or 0) > 0 then
				table.insert(parts, string.format("|cffff8040+%d not loaded (server shows 50)|r", c.mailHidden))
			end
			if (c.mailMoney or 0) > 0 then
				table.insert(parts, "Money: " .. AM.FormatGoldAt("inventory", c.mailMoney))
			end
			if c.mailExpires then
				local left = c.mailExpires - time()
				table.insert(parts, (left < MAIL_WARN_SECONDS and "|cffff3030" or "") .. "First expires in "
					.. (left > 0 and AM.FormatDuration(left) or "now (may be returned/deleted)") .. "|r")
			end
			table.insert(parts, MailSeen(c))
		end
	else
		-- Grouped by location, these are in the section headers
		if c.bagSlots and not byLocation and Wanted("bags") then
			table.insert(parts, string.format("Bags: %d of %d free", c.bagFree or 0, c.bagSlots))
		end
		if c.bankScanned and not byLocation and Wanted("bank") then
			table.insert(parts, string.format("Bank: %d of %d free (seen %s)", c.bankFree or 0, c.bankSlots or 0, AM.FormatAgo(c.bankScanned)))
		end
		table.insert(parts, AM.FormatGoldAt("inventory", c.money))
	end
	panel.info:SetText(table.concat(parts, "   ·   "))

	if itemCount == 0 and (#wanted == 0 or not (byLocation and state.search == "")) then
		if #wanted == 0 then
			panel.empty:SetText(NOTHING_SELECTED)
		elseif state.search ~= "" then
			panel.empty:SetText("No items found.")
		elseif single == "bank" and not c.bankScanned then
			panel.empty:SetText("Bank not recorded yet.\nVisit the bank once with this character.")
		elseif single == "auctions" and not c.auctionsScanned then
			panel.empty:SetText("Auctions not recorded yet.\nOpen the auction house once with this character.")
		elseif single == "auctions" then
			panel.empty:SetText("No auctions.")
		elseif single == "mail" and not c.mailScanned and (c.mailLetters or 0) == 0 then
			panel.empty:SetText("Mailbox not recorded yet.\nOpen a mailbox once with this character.")
		elseif single == "mail" then
			panel.empty:SetText("No items in the mailbox.")
		else
			panel.empty:SetText("Nothing here.")
		end
		panel.empty:Show()
	end
end

AM:RegisterPanel({ key = "inventory", label = "Inventory", icon = "Interface\\Icons\\INV_Misc_Bag_08",
	create = Create, refresh = Refresh })
