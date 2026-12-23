-- AltMaster: "Inventory" tab (bags, bank, mail, auctions and equipment)
-- Items are shown in one grid, or in one section per location (Bags, Bank, Mail, Auctions, Equipped).
local _, AM = ...

local LEFT_W = 190
local ITEM_SIZE = 36
local ITEM_GAP = 7 -- room for the slot frame around each item
local GRID_ROW_H = ITEM_SIZE + ITEM_GAP
local HEADER_H = 26
local SUBHEADER_H = 22
local FOOTER_H = 26

-- Sections that can be shown all together or per bag / per letter
local SPLIT = {
	bags = { field = "bagsByBag", label = "By bag", what = "bag" },
	bank = { field = "bankByBag", label = "By bag", what = "bag" },
	mail = { field = "mailByLetter", label = "By letter", what = "letter" },
}
local LETTER_ICON = "Interface\\Icons\\INV_Letter_15"

-- Section order when items are shown by location
local SECTION_ORDER = { "bags", "bank", "mail", "auctions", "equip" }

local SOURCES = {
	{ key = "all", label = "All" },
	{ key = "bags", label = "Bags" },
	{ key = "bank", label = "Bank" },
	{ key = "mail", label = "Mail" },
	{ key = "auctions", label = "Auctions" },
	{ key = "equip", label = "Equipped" },
}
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
	if not c.mailScanned or (c.mailLetters or 0) == 0 then return "" end
	local color = c.mailExpires and AM.MailExpiryColor(c.mailExpires - time()) or "|cffffffff"
	return string.format("  %s%s%d|r", MAIL_ICON, color, c.mailLetters)
end

local state = { source = "all", search = "", allChars = false }
local panelRef

---------------------------------------------------------------------------
-- Character list (left)
---------------------------------------------------------------------------
local function CharInitRow(row)
	row.classIcon = row:CreateTexture(nil, "ARTWORK")
	row.classIcon:SetSize(16, 16)
	row.classIcon:SetPoint("LEFT", 3, 0)
	row.name = AM.CreateText(row, "GameFontHighlightSmall", "LEFT", LEFT_W - 30)
	row.name:SetPoint("TOPLEFT", row.classIcon, "TOPRIGHT", 5, 2)
	row.sub = AM.CreateText(row, "GameFontDisableSmall", "LEFT", LEFT_W - 30)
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
	AM.SetClassIcon(row.classIcon, c.class)
	row.name:SetText(AM.ColoredName(c) .. " |cff808080" .. (c.level or "") .. "|r")
	local bags = c.bagSlots and string.format("Bags %d/%d", (c.bagSlots - (c.bagFree or 0)), c.bagSlots) or "Bags ?"
	local bank = c.bankSlots and string.format("Bank %d/%d", (c.bankSlots - (c.bankFree or 0)), c.bankSlots) or "|cffff8040Bank ?|r"
	row.sub:SetText(bags .. "  " .. bank .. MailBadge(c))
	row.selected:SetShown(c.guid == AM.inventorySelected)
end

---------------------------------------------------------------------------
-- Item grid (each list row holds N item buttons)
---------------------------------------------------------------------------
-- Section header (title, details, line underneath) and total footer (line above, text)
local function InitHeader(row)
	row.title = AM.CreateText(row, "GameFontNormal", "LEFT")
	row.title:SetPoint("BOTTOMLEFT", 2, 6)
	-- "By bag" / "By letter" switch on the right of a section header
	row.toggle = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.toggle:SetSize(20, 20)
	row.toggle.label = AM.CreateText(row.toggle, "GameFontNormalSmall", "LEFT")
	row.toggle.label:SetPoint("LEFT", row.toggle, "RIGHT", 0, 1)
	row.toggle:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -60, 3)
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

	row.detail = AM.CreateText(row, "GameFontDisableSmall", "LEFT")
	row.detail:SetPoint("LEFT", row.title, "RIGHT", 10, 0)
	row.detail:SetPoint("RIGHT", row, "RIGHT", -150, 0)

	-- Bag / letter header inside a section: icon, name, details
	row.subIcon = row:CreateTexture(nil, "ARTWORK")
	row.subIcon:SetSize(16, 16)
	row.subIcon:SetPoint("BOTTOMLEFT", 10, 3)
	row.subTitle = AM.CreateText(row, "GameFontHighlightSmall", "LEFT")
	row.subTitle:SetPoint("LEFT", row.subIcon, "RIGHT", 5, 0)
	row.subDetail = AM.CreateText(row, "GameFontDisableSmall", "LEFT")
	row.subDetail:SetPoint("LEFT", row.subTitle, "RIGHT", 8, 0)
	row.subDetail:SetPoint("RIGHT", row, "RIGHT", -10, 0)
	row.line = row:CreateTexture(nil, "ARTWORK")
	row.line:SetColorTexture(1, 0.82, 0, 0.25)
	row.line:SetHeight(1)
	row.line:SetPoint("BOTTOMLEFT", 0, 2)
	row.line:SetPoint("BOTTOMRIGHT", 0, 2)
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
		row.toggle:SetChecked(AltMasterDB.settings.inventorySplit[data.toggle] and true or false)
	end
	row.title:SetShown(header ~= nil)
	row.detail:SetShown(header ~= nil)
	row.line:SetShown(header ~= nil)
	row.footer:SetShown(footer ~= nil)
	row.topLine:SetShown(footer ~= nil)
	if header then
		row.title:SetText(header)
		row.detail:SetText(data.detail or "")
	end
	if footer then row.footer:SetText(footer) end
	return header ~= nil or footer ~= nil or sub ~= nil
end

local function RowHeight(data, default)
	if data.header then return HEADER_H end
	if data.subheader then return SUBHEADER_H end
	if data.footer then return FOOTER_H end
	return default
end

local TotalText, CountOf, SortItems, AddItemRows = AM.TotalText, AM.CountItems, AM.SortItems, AM.AddItemRows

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
-- Search results across all characters
---------------------------------------------------------------------------
local function ResultInitRow(row)
	row.item = AM.CreateItemButton(row, 20)
	row.item:SetPoint("LEFT", 4, 0)
	row.name = AM.CreateText(row, "GameFontHighlightSmall", "LEFT", 250)
	row.name:SetPoint("LEFT", row.item, "RIGHT", 6, 0)
	row.owner = AM.CreateText(row, "GameFontHighlightSmall", "LEFT", 150)
	row.owner:SetPoint("LEFT", row, "LEFT", 290, 0)
	row.where = AM.CreateText(row, "GameFontDisableSmall", "LEFT", 170)
	row.where:SetPoint("LEFT", row, "LEFT", 445, 0)
	InitHeader(row)
	row:SetScript("OnClick", function(self)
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
	row.char = r.char
	row.item:SetItem(r)
	row.name:SetText(r.link or r.name or "?")
	row.owner:SetText(AM.ColoredName(r.char))
	row.where:SetText(r.n .. "x  ·  " .. SOURCE_LABEL[r.source])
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
	return state.source == "all" or state.source == src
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
		if g.money then table.insert(parts, AM.FormatGold(g.money)) end
		if g.cod then table.insert(parts, "|cffff8040COD|r " .. AM.FormatGold(g.cod)) end
		if #g.items == 0 then table.insert(parts, "no items") end
		local title = (g.sender and ("From " .. g.sender) or "Letter") .. ((g.subject and g.subject ~= "") and (": " .. g.subject) or "")
		return { subheader = title, icon = LETTER_ICON, detail = prefix .. table.concat(parts, "  ·  ") }
	end
	return { subheader = g.name or "?", icon = g.icon,
		detail = prefix .. string.format("%d of %d free", g.free or 0, g.slots or 0) }
end

-- Every matching item of the selected locations, in one list
local function CollectItems(c)
	local out = {}
	for _, src in ipairs(SECTION_ORDER) do
		if Wanted(src) then
			for _, it in ipairs(ItemsOf(c, src)) do table.insert(out, it) end
		end
	end
	return SortItems(out)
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
		if not c.mailScanned then return "|cffff8040not recorded yet: open a mailbox once with this character|r" end
		local parts = { string.format("%d letters", c.mailLetters or 0) }
		if (c.mailMoney or 0) > 0 then table.insert(parts, AM.FormatGold(c.mailMoney)) end
		if c.mailExpires then
			local left = c.mailExpires - time()
			table.insert(parts, (left < MAIL_WARN_SECONDS and "|cffff3030" or "") .. "first expires in "
				.. (left > 0 and AM.FormatDuration(left) or "now") .. "|r")
		end
		table.insert(parts, "seen " .. AM.FormatAgo(c.mailScanned))
		return table.concat(parts, "  ·  ")
	end
	return ""
end


-- Grid rows: section headers followed by their items
local function SectionRows(c, perRow)
	local rows, total, count = {}, 0, 0
	for _, src in ipairs(SECTION_ORDER) do
		if Wanted(src) then
			local items = ItemsOf(c, src)
			total = total + #items
			count = count + CountOf(items)
			-- While searching, sections without matches are left out
			if #items > 0 or state.search == "" then
				local detail = SectionDetail(c, src, #items)
				if state.search ~= "" then
					detail = string.format("|cffffffff%s found|r  ·  %s", AM.FormatNumber(CountOf(items)), detail)
				end
				local split = SPLIT[src]
				local groups = split and c[split.field]
				local splitOn = split and AltMasterDB.settings.inventorySplit[src]
				table.insert(rows, { header = SOURCE_LABEL[src], detail = detail, toggle = split and src or nil })
				if splitOn and groups then
					-- One group per bag / letter (while searching, only groups with matches)
					for _, g in ipairs(groups) do
						local groupItems = Filter(g.items)
						if #groupItems > 0 or state.search == "" then
							table.insert(rows, GroupHeader(src, g, state.search ~= "" and CountOf(groupItems) or nil))
							AddItemRows(rows, groupItems, perRow)
						end
					end
				else
					AddItemRows(rows, items, perRow)
				end
			end
		end
	end
	return rows, total, count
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

-- All-alts results: optionally one section per location, then the total
local function ResultRows(results, useSections)
	if #results == 0 then return {} end
	local rows = {}
	local function Summary(list)
		local count, chars, nChars = 0, {}, 0
		for _, r in ipairs(list) do
			count = count + r.n
			if not chars[r.char.guid] then chars[r.char.guid] = true; nChars = nChars + 1 end
		end
		return count, nChars
	end
	if useSections then
		for _, src in ipairs(SECTION_ORDER) do
			local list = {}
			for _, r in ipairs(results) do
				if r.source == src then table.insert(list, r) end
			end
			if #list > 0 then
				local count, nChars = Summary(list)
				table.insert(rows, { header = SOURCE_LABEL[src], detail = string.format("|cffffffff%s %s|r  ·  %d %s",
					AM.FormatNumber(count), state.search == "" and "items" or "found", nChars, nChars == 1 and "character" or "characters") })
				for _, r in ipairs(list) do table.insert(rows, r) end
			end
		end
	else
		for _, r in ipairs(results) do table.insert(rows, r) end
	end
	local count, nChars = Summary(results)
	table.insert(rows, { footer = TotalText(count, #results,
		string.format(" on |cffffffff%d|r %s", nChars, nChars == 1 and "character" or "characters")) })
	return rows
end

---------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------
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
	panel.charList = AM.CreateScrollList(left, 32, CharInitRow, CharFillRow)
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

	panel.sourceButtons = {}
	local prev
	for _, src in ipairs(SOURCES) do
		local b = AM.CreateButton(right, src.label, 64, function()
			state.source = src.key
			AM:RefreshUI("inventory")
		end)
		if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 0, 0) end
		b.key = src.key
		panel.sourceButtons[#panel.sourceButtons + 1] = b
		prev = b
	end

	panel.search = AM.CreateSearchBox(right, 150, function(text)
		state.search = text:lower()
		AM:RefreshUI("inventory")
	end)
	panel.search:SetPoint("LEFT", prev, "RIGHT", 16, 0)

	local check = CreateFrame("CheckButton", nil, right, "UICheckButtonTemplate")
	check:SetSize(24, 24)
	check:SetPoint("LEFT", panel.search, "RIGHT", 6, 0)
	check:SetScript("OnClick", function(self)
		state.allChars = self:GetChecked() and true or false
		AM:RefreshUI("inventory")
	end)
	check.label = AM.CreateText(check, "GameFontNormalSmall", "LEFT")
	check.label:SetPoint("LEFT", check, "RIGHT", 0, 1)
	check.label:SetText("All alts")
	check:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Search all characters")
		GameTooltip:AddLine("Shows who owns each item and where it is.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	check:SetScript("OnLeave", GameTooltip_Hide)
	panel.allCheck = check

	-- One grid, or one section per location
	local sections = CreateFrame("CheckButton", nil, right, "UICheckButtonTemplate")
	sections:SetSize(24, 24)
	sections.label = AM.CreateText(sections, "GameFontNormalSmall", "LEFT")
	sections.label:SetPoint("LEFT", sections, "RIGHT", 0, 1)
	sections.label:SetText("Sections")
	sections:SetPoint("TOPRIGHT", right, "TOPRIGHT", -24 - sections.label:GetStringWidth(), -26)
	sections:SetChecked(AltMasterDB.settings.inventorySections)
	sections:SetScript("OnClick", function(self)
		AltMasterDB.settings.inventorySections = self:GetChecked() and true or false
		AM:RefreshUI("inventory")
	end)
	sections:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Sections")
		GameTooltip:AddLine("Checked: Bags, Bank, Mail, Auctions and Equipped in separate sections.", 1, 1, 1, true)
		GameTooltip:AddLine("Unchecked: every item in one grid.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	sections:SetScript("OnLeave", GameTooltip_Hide)
	panel.sectionsCheck = sections

	panel.info = AM.CreateText(right, "GameFontNormalSmall", "LEFT")
	panel.info:SetPoint("TOPLEFT", 2, -30)
	panel.info:SetPoint("RIGHT", sections, "LEFT", -8, 0)
	panel.info:SetWordWrap(false)

	panel.grid = AM.CreateScrollList(right, GRID_ROW_H, GridInitRow, GridFillRow, function(data)
		return RowHeight(data, GRID_ROW_H)
	end)
	panel.grid:SetPoint("TOPLEFT", 0, -48)
	panel.grid:SetPoint("BOTTOMRIGHT", -20, 0)

	panel.results = AM.CreateScrollList(right, 24, ResultInitRow, ResultFillRow, function(data)
		return RowHeight(data, 24)
	end)
	panel.results:SetPoint("TOPLEFT", 0, -48)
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
	local chars = AM.SortChars(AM:IterateChars(), AltMasterDB.settings.inventoryCharSort)
	if not AM.inventorySelected or not AltMasterDB.chars[AM.inventorySelected] then
		AM.inventorySelected = AM.playerGUID
	end
	panel.charList:SetList(chars)

	for _, b in ipairs(panel.sourceButtons) do
		b:SetEnabled(b.key ~= state.source)
	end

	panel.empty:Hide()

	if state.allChars then
		ShowList(panel, "results")
		-- Without a search: every item of every character (filtered by Bags / Bank / ...)
		local results = CollectAllChars()
		panel.sectionsCheck:SetChecked(AltMasterDB.settings.inventorySections)
		panel.results:SetList(ResultRows(results, AltMasterDB.settings.inventorySections))
		if state.search == "" then
			panel.info:SetText(string.format("%d items across all characters  ·  type an item name to search", #results))
		else
			panel.info:SetText(string.format("%d results across all characters", #results))
		end
		if #results == 0 then
			panel.empty:SetText(state.search == "" and "No items recorded yet." or "No character has this item.")
			panel.empty:Show()
		end
		return
	end

	ShowList(panel, "grid")
	local c = AltMasterDB.chars[AM.inventorySelected]
	if not c then panel.grid:SetList({}); return end

	local width = panel.grid:GetWidth()
	local perRow = AM.ItemsPerRow(width, ITEM_SIZE, ITEM_GAP, "itemColumns")
	local useSections = AltMasterDB.settings.inventorySections
	panel.sectionsCheck:SetChecked(useSections)
	local rows, itemCount, count = {}, 0, 0
	if useSections then
		rows, itemCount, count = SectionRows(c, perRow)
	else
		local items = CollectItems(c)
		itemCount, count = #items, CountOf(items)
		AddItemRows(rows, items, perRow)
	end
	-- While searching: total of what was found, under the items
	if state.search ~= "" and itemCount > 0 then
		table.insert(rows, { footer = TotalText(count, itemCount) })
	end
	panel.grid:SetList(rows)

	local parts = { AM.ColoredName(c) }
	if state.source == "auctions" then
		if c.auctionsScanned then table.insert(parts, AuctionSummary(c)) end
	elseif state.source == "mail" then
		if c.mailScanned then
			table.insert(parts, string.format("%d letters", c.mailLetters or 0))
			if (c.mailHidden or 0) > 0 then
				table.insert(parts, string.format("|cffff8040+%d not loaded (server shows 50)|r", c.mailHidden))
			end
			if (c.mailMoney or 0) > 0 then
				table.insert(parts, "Money: " .. AM.FormatGold(c.mailMoney))
			end
			if c.mailExpires then
				local left = c.mailExpires - time()
				table.insert(parts, (left < MAIL_WARN_SECONDS and "|cffff3030" or "") .. "First expires in "
					.. (left > 0 and AM.FormatDuration(left) or "now (may be returned/deleted)") .. "|r")
			end
			table.insert(parts, "seen " .. AM.FormatAgo(c.mailScanned))
		end
	else
		if c.bagSlots then
			table.insert(parts, string.format("Bags: %d of %d free", c.bagFree or 0, c.bagSlots))
		end
		if c.bankScanned then
			table.insert(parts, string.format("Bank: %d of %d free (seen %s)", c.bankFree or 0, c.bankSlots or 0, AM.FormatAgo(c.bankScanned)))
		end
		table.insert(parts, AM.FormatGold(c.money))
	end
	panel.info:SetText(table.concat(parts, "   ·   "))

	if itemCount == 0 and not (useSections and state.search == "") then
		if state.search ~= "" then
			panel.empty:SetText("No items found.")
		elseif state.source == "bank" and not c.bankScanned then
			panel.empty:SetText("Bank not recorded yet.\nVisit the bank once with this character.")
		elseif state.source == "auctions" and not c.auctionsScanned then
			panel.empty:SetText("Auctions not recorded yet.\nOpen the auction house once with this character.")
		elseif state.source == "auctions" then
			panel.empty:SetText("No auctions.")
		elseif state.source == "mail" and not c.mailScanned then
			panel.empty:SetText("Mailbox not recorded yet.\nOpen a mailbox once with this character.")
		elseif state.source == "mail" then
			panel.empty:SetText("No items in the mailbox.")
		else
			panel.empty:SetText("Nothing here.")
		end
		panel.empty:Show()
	end
end

AM:RegisterPanel({ key = "inventory", label = "Inventory", create = Create, refresh = Refresh })
