-- AltMaster: "Guild Bank" tab (guild banks of the characters' guilds)
-- Left: guilds, each with its characters under it (closed at first). Right: the selected guild's bank, in sections by bank tab or type, or together.
local _, AM = ...

local LEFT_W = 240
local ITEM_SIZE = 36
local ITEM_GAP = 7 -- room for the slot frame around each item
local GRID_ROW_H = ITEM_SIZE + ITEM_GAP
local HEADER_H = AM.SECTION_HEADER_H
local FOOTER_H = 26
local NOTE_H = 20
local LIST_ROW_H = 24 -- list view: one item per row
-- Guild list, one card per guild: a large tabard, then the guild's name, gold and when its bank
-- was seen; under them a line that opens and closes the list of its characters
local TABARD_SIZE = 64 -- the size of the emblems in the game's texture: larger ones would be blurry
local CARD_TOP = 8
local FOLD_Y, FOLD_H = CARD_TOP + TABARD_SIZE + 4, 20
local GUILD_ROW_H = FOLD_Y + FOLD_H + 4 -- with the characters closed
local GUILD_X = 80
local GUILD_W = LEFT_W - 14 - GUILD_X - 4
local CHARS_X = 30
local CHARS_W = LEFT_W - 14 - CHARS_X - 4
local CHAR_LINE_H = 16
local GUILD_ICON = "Interface\\Icons\\INV_Misc_Bag_10_Green"
local TABARD_ICON = "Interface\\Icons\\INV_Shirt_GuildTabard_01" -- guild whose tabard is not recorded

-- hidden: bank tabs (by number) left out in the Filter menu; hiddenGuilds: guilds (by key) left
-- out in it with "All guilds" checked (allGuilds)
local state = { hidden = {}, hiddenGuilds = {}, allGuilds = false, search = "" }
local CountOf, SortItems = AM.CountItems, AM.SortItems

---------------------------------------------------------------------------
-- Guild list (left): one row per guild, with its characters under it
---------------------------------------------------------------------------
-- { { key=, name=, realm=, bank= (nil: never recorded), chars = { ... } }, ... }, by guild name;
-- the characters of each guild by level. Characters without a guild are left out.
local function CollectGuilds()
	local guilds, byKey = {}, {}
	for _, c in ipairs(AM:IterateChars()) do
		local key = AM.GuildKey(c)
		if key then
			local guild = byKey[key]
			if not guild then
				guild = { key = key, name = c.guild, realm = c.realm, bank = AM:GetGuild(key), chars = {} }
				byKey[key] = guild
				table.insert(guilds, guild)
			end
			table.insert(guild.chars, c)
		end
	end
	table.sort(guilds, function(a, b)
		if a.name ~= b.name then return a.name < b.name end
		return a.key < b.key
	end)
	for _, guild in ipairs(guilds) do AM.SortChars(guild.chars, "level") end
	return guilds, byKey
end

-- The guilds to choose from for this tab's icon (Core/Options.lua), those of the characters:
-- { { key=, name=, realm=, bank=, chars= }, ... }
function AM.CharacterGuilds()
	return (CollectGuilds())
end

-- Key of the guild chosen for this tab's icon; nil when none is, or no character is in it any more
local function IconGuild()
	local key = AltMasterDB.settings.guildIcon
	if key == "" then return nil end
	for _, c in pairs(AltMasterDB.chars) do
		if AM.GuildKey(c) == key then return key end
	end
end

-- The chosen guild's tabard, or the white one (also when its tabard is not recorded)
local function TabIcon()
	local key = IconGuild()
	local g = key and AM:GetGuild(key)
	if g and g.tabard then return nil, g.tabard end
	return TABARD_ICON
end

local function GuildTitle(guild)
	return "|cff40c040<" .. guild.name .. ">|r"
end

local function SeenText(g)
	local by = g.scannedBy and AltMasterDB.chars[g.scannedBy]
	return "seen " .. AM.FormatAgo(g.scanned) .. (by and (" by " .. AM.ColoredName(by)) or "")
end

-- The guild's tabard, drawn like the game's Guild & Communities list: banner, emblem and border
local function CreateTabard(parent)
	local t = CreateFrame("Frame", nil, parent)
	t:SetSize(TABARD_SIZE, TABARD_SIZE)
	t.background = t:CreateTexture(nil, "BACKGROUND")
	t.background:SetAllPoints()
	AM.SetAtlasOr(t.background, "communities-guildbanner-background")
	t.emblem = t:CreateTexture(nil, "ARTWORK")
	t.emblem:SetSize(TABARD_SIZE * 36 / 52, TABARD_SIZE * 42 / 52)
	t.emblem:SetPoint("CENTER", 0, TABARD_SIZE * 5.5 / 52)
	t.emblem:SetTexture("Interface\\GuildFrame\\GuildEmblemsLG_01")
	t.border = t:CreateTexture(nil, "OVERLAY")
	t.border:SetAllPoints()
	AM.SetAtlasOr(t.border, "communities-guildbanner-border")
	t.icon = t:CreateTexture(nil, "ARTWORK")
	t.icon:SetPoint("CENTER")
	t.icon:SetSize(TABARD_SIZE * 0.75, TABARD_SIZE * 0.75)
	t.icon:SetTexture(TABARD_ICON)
	t.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	-- design: guild.tabard (Core/Scanner.lua), or nil
	function t:SetDesign(design)
		for _, key in ipairs({ "background", "emblem", "border" }) do
			self[key]:SetShown(design ~= nil)
			if design then self[key]:SetVertexColor(unpack(design[key])) end
		end
		self.icon:SetShown(design == nil)
		if design then
			-- 16 emblems per row, 64 x 64 each, in a 1024 x 1024 texture
			local size = 64 / 1024
			local x, y = (design.style % 16) * size, math.floor(design.style / 16) * size
			self.emblem:SetTexCoord(x, x + size, y, y + size)
		end
	end
	return t
end

local function CharsOpen(guild)
	return AltMasterDB.settings.guildCharsOpen[guild.key] == true
end

-- Shows one guild's bank (also from "All guilds")
local function SelectGuild(key)
	if AM.guildSelected == key and not state.allGuilds then return end
	if AM.guildSelected ~= key then wipe(state.hidden) end -- another guild, other bank tabs
	AM.guildSelected = key
	state.allGuilds = false
	AM:RefreshUI("guild")
end

-- The tab opens with the guild of its icon; with the white tabard, with the first one of the list
local function OnOpen()
	local key = IconGuild()
	if not key then
		local first = CollectGuilds()[1]
		key = first and first.key
	end
	if key then SelectGuild(key) end
end

local function ListInitRow(row)
	row.tabard = CreateTabard(row)
	row.tabard:SetPoint("TOPLEFT", 8, -CARD_TOP)
	row.name = AM.CreateText(row, "GameFontNormal", "LEFT", GUILD_W)
	row.name:SetPoint("TOPLEFT", GUILD_X, -CARD_TOP - 2)
	row.name:SetWordWrap(true) -- a long name takes two lines
	row.name:SetMaxLines(2)
	row.gold = AM.CreateText(row, "GameFontHighlight", "LEFT", GUILD_W)
	row.gold:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
	row.seen = AM.CreateText(row, "GameFontDisable", "LEFT", GUILD_W)
	row.seen:SetPoint("TOPLEFT", row.gold, "BOTTOMLEFT", 0, -3)
	row.chars = {} -- one text per character, created as needed

	-- "+ 3 characters": opens and closes the list, without selecting the guild
	local fold = CreateFrame("Button", nil, row)
	fold:SetHeight(FOLD_H)
	fold:SetPoint("TOPLEFT", 4, -FOLD_Y)
	fold:SetPoint("RIGHT", -4, 0)
	local light = fold:CreateTexture(nil, "HIGHLIGHT")
	light:SetAllPoints()
	light:SetColorTexture(1, 1, 1, 0.08)
	fold.icon = fold:CreateTexture(nil, "ARTWORK")
	fold.icon:SetPoint("CENTER", fold, "LEFT", 12, 0)
	fold.text = AM.CreateText(fold, "GameFontNormal", "LEFT")
	fold.text:SetPoint("LEFT", CHARS_X - 4, 0)
	fold:SetScript("OnClick", function()
		local guild = row.guild
		AltMasterDB.settings.guildCharsOpen[guild.key] = not CharsOpen(guild) or nil
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		AM:RefreshUI("guild")
	end)
	row.fold = fold

	row:SetScript("OnClick", function(self, button)
		if button == "LeftButton" then SelectGuild(self.guild.key) end
	end)
	row:SetScript("OnEnter", function(self)
		local guild = self.guild
		local g = guild.bank
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("<" .. guild.name .. ">", 0.25, 1, 0.25)
		if guild.realm then GameTooltip:AddLine(guild.realm, 0.7, 0.7, 0.7) end
		if g and g.scanned then
			if g.money then GameTooltip:AddLine("Money: " .. AM.FormatGoldCompact(g.money), 1, 1, 1) end
			GameTooltip:AddLine("Guild bank " .. SeenText(g), 1, 1, 1)
		else
			GameTooltip:AddLine("Guild bank not recorded yet: open it once with a character of this guild.", 1, 0.5, 0.25, true)
		end
		if not (g and g.tabard) then
			GameTooltip:AddLine("Tabard not recorded: log in with a character of this guild.", 0.7, 0.7, 0.7, true)
		end
		GameTooltip:AddLine(" ")
		for _, c in ipairs(guild.chars) do
			GameTooltip:AddDoubleLine(AM.ColoredName(c), c.guildRank or "", 1, 1, 1, 0.7, 0.7, 0.7)
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Click: show this guild's bank", 1, 1, 1)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
end

local function ListFillRow(row, guild)
	row.guild = guild
	local g = guild.bank
	row.tabard:SetDesign(g and g.tabard)
	row.name:SetText("|cff40c040" .. guild.name .. "|r")
	if g and g.scanned then
		row.gold:SetText(g.money and AM.FormatGoldAt("guild", g.money) or "")
		row.seen:SetText(AM.FormatAgo(g.scanned))
	else
		row.gold:SetText("|cffff8040Not recorded yet|r")
		row.seen:SetText("")
	end
	local open = CharsOpen(guild)
	AM.SetFoldIcon(row.fold.icon, not open)
	row.fold.text:SetText(#guild.chars == 1 and "1 character" or #guild.chars .. " characters")
	local shown = open and guild.chars or {}
	for i, c in ipairs(shown) do
		local text = row.chars[i]
		if not text then
			text = AM.CreateText(row, "GameFontHighlight", "LEFT", CHARS_W)
			text:SetPoint("TOPLEFT", CHARS_X, -GUILD_ROW_H - (i - 1) * CHAR_LINE_H)
			row.chars[i] = text
		end
		text:SetText(AM.ColoredName(c) .. " |cff808080" .. (c.level or "") .. "|r")
		text:Show()
	end
	for i = #shown + 1, #row.chars do row.chars[i]:Hide() end
	row.selected:SetShown(guild.key == AM.guildSelected and not state.allGuilds)
end

local function ListRowHeight(guild)
	return GUILD_ROW_H + (CharsOpen(guild) and #guild.chars * CHAR_LINE_H + 6 or 0)
end

---------------------------------------------------------------------------
-- Items: section headers, rows of item buttons (or one item per row, in the list view), total footer
---------------------------------------------------------------------------
local function GridInitRow(row)
	row.buttons = {}
	row.highlight:SetAlpha(0)
	row.stripe:SetAlpha(0)
	AM.CreateSectionHeader(row, function() AM:RefreshUI("guild") end)
	row.note = AM.CreateText(row, "GameFontDisable", "LEFT")
	row.note:SetPoint("BOTTOMLEFT", 2, 4)
	row.note:SetPoint("RIGHT", row, "RIGHT", -10, 0)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(18, 18)
	row.title = AM.CreateText(row, "GameFontNormal", "LEFT")
	row.detail = AM.CreateText(row, "GameFontDisable", "LEFT")
	row.detail:SetPoint("LEFT", row.title, "RIGHT", 10, 0)
	row.detail:SetPoint("RIGHT", row.headerBar, "RIGHT", -10, 0)
	row.footer = AM.CreateText(row, "GameFontNormal", "LEFT")
	row.footer:SetPoint("LEFT", 2, -3)
	row.topLine = row:CreateTexture(nil, "ARTWORK")
	row.topLine:SetColorTexture(1, 0.82, 0, 0.25)
	row.topLine:SetHeight(1)
	row.topLine:SetPoint("TOPLEFT", 0, -3)
	row.topLine:SetPoint("TOPRIGHT", 0, -3)

	-- List view: icon, name, guild (All guilds), count and bank tab. The whole row shows the item's tooltip
	row.item = AM.CreateItemButton(row, 20)
	row.item:SetPoint("LEFT", 4, 0)
	row.name = AM.CreateText(row, "GameFontHighlight", "LEFT", 250)
	row.name:SetPoint("LEFT", row.item, "RIGHT", 6, 0)
	row.where = AM.CreateText(row, "GameFontDisable", "LEFT")
	row.owner = AM.CreateText(row, "GameFontHighlight", "LEFT", 150)
	row.owner:SetPoint("LEFT", 290, 0)
	row:SetScript("OnEnter", function(self)
		if self.item:IsShown() then self.item:GetScript("OnEnter")(self.item) end
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function(self)
		if not self.item:IsShown() then return end
		if IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP") then
			self.item:Click()
		elseif self.guild then
			SelectGuild(self.guild.key)
		end
	end)
end

local function GridFillRow(row, data)
	local header, footer = data.header, data.footer
	local left = AM.FillSectionHeader(row, header ~= nil, data.fold)
	row.note:SetShown(data.note ~= nil)
	row.note:SetText(data.note or "")
	for _, region in ipairs({ row.icon, row.title, row.detail }) do region:SetShown(header ~= nil) end
	row.footer:SetShown(footer ~= nil)
	row.topLine:SetShown(footer ~= nil)
	if header then
		-- Bank tabs have an icon, item types do not
		row.icon:SetShown(data.icon ~= false)
		row.icon:SetTexture(data.icon or GUILD_ICON)
		row.icon:SetPoint("LEFT", row.headerBar, "LEFT", left, 0)
		row.title:SetPoint("LEFT", row.headerBar, "LEFT", data.icon ~= false and left + 24 or left, 0)
		row.title:SetText(header)
		row.detail:SetText(data.detail or "")
	end
	if footer then row.footer:SetText(footer) end

	local item = data.item
	row.item:SetItem(item)
	row.name:SetShown(item ~= nil)
	row.where:SetShown(item ~= nil)
	row.guild = item and data.guild
	row.owner:SetShown(row.guild ~= nil)
	row.highlight:SetAlpha(item and 0.5 or 0)
	row.stripe:SetAlpha(item and 1 or 0)
	if item then
		row.name:SetText(item.link or "?")
		row.owner:SetText(data.guild and GuildTitle(data.guild) or "")
		row.where:ClearAllPoints()
		row.where:SetPoint("LEFT", data.guild and 445 or 290, 0)
		row.where:SetPoint("RIGHT", -10, 0)
		row.where:SetText((item.n or 1) .. "x  ·  " .. data.where)
	end

	local items = data.items or {}
	for i, item in ipairs(items) do
		local b = row.buttons[i]
		if not b then
			b = AM.CreateItemButton(row, ITEM_SIZE, true)
			-- All guilds: the guilds that have the item, unless its tooltip already lists them
			-- (Integrations/Tooltip.lua)
			b:HookScript("OnEnter", function(self)
				local it = self.item
				if not it or not it.owners or (it.id and AltMasterDB.settings.tooltipGuild) then return end
				GameTooltip:AddLine(" ")
				for _, o in ipairs(it.owners) do
					GameTooltip:AddDoubleLine(GuildTitle(o.guild), o.n .. "x", 1, 1, 1, 1, 1, 1)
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

local function RowHeight(data)
	if data.header then return HEADER_H end
	if data.footer then return FOOTER_H end
	if data.note then return NOTE_H end
	if data.item then return LIST_ROW_H end
	return GRID_ROW_H
end

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------
local function Matches(item)
	if state.search == "" then return true end
	local name = AM.ItemNameFromLink(item.link)
	return name and name:lower():find(state.search, 1, true)
end


local function TabItems(t)
	local out = {}
	for _, it in ipairs(t.items or {}) do
		if Matches(it) then table.insert(out, it) end
	end
	return SortItems(out)
end


local function TabName(t, i)
	return (t.name and t.name ~= "") and t.name or ("Tab " .. i)
end

local function TabDetail(t)
	if not t.scanned then
		if t.viewable == false then return "|cffff8040no access with the characters recorded so far|r" end
		return "|cffff8040not recorded yet: open the guild bank|r"
	end
	local parts = { string.format("%d of %d slots used", t.used or 0, t.slots or 98) }
	local by = t.scannedBy and AltMasterDB.chars[t.scannedBy]
	table.insert(parts, "seen " .. AM.FormatAgo(t.scanned) .. (by and (" by " .. AM.ColoredName(by)) or ""))
	return table.concat(parts, "  ·  ")
end

-- Every bank tab of the guild: { { index=, tab= }, ... }
local function BankTabs(g)
	local out = {}
	for i = 1, g and (g.numTabs or #g.tabs) or 0 do
		if g.tabs[i] then table.insert(out, { index = i, tab = g.tabs[i] }) end
	end
	return out
end

-- The ones checked in the Filter menu
local function ShownTabs(g)
	local out = {}
	for _, e in ipairs(BankTabs(g)) do
		if not state.hidden[e.index] then table.insert(out, e) end
	end
	return out
end

-- Adds items to the rows: perRow per row in the icon view, or one per row in the list view
-- (perRow nil). where: the name of the bank tab of each item.
local function AddItems(rows, items, perRow, where)
	if perRow then return AM.AddItemRows(rows, items, perRow) end
	for _, it in ipairs(items) do table.insert(rows, { item = it, where = where[it] }) end
end

-- group: "tab", "type" or "none". Bank tabs without items
-- are only named, in one line at the end, unless the Filter menu shows a single one
local function BuildRows(guild, perRow, group)
	local g = guild.bank
	local rows, stacks, count = {}, 0, 0
	local searching = state.search ~= ""
	local empty, missing, noAccess = {}, {}, {}
	local all, where = {}, {}
	local shown = ShownTabs(g)
	local single = #shown == 1 and next(state.hidden) ~= nil
	for _, e in ipairs(shown) do
		local items = TabItems(e.tab)
		for _, it in ipairs(items) do where[it] = TabName(e.tab, e.index) end
		stacks = stacks + #items
		count = count + CountOf(items)
		if group == "tab" then
			if #items == 0 and not searching and not single then
				local list = (e.tab.scanned and empty) or (e.tab.viewable == false and noAccess) or missing
				table.insert(list, TabName(e.tab, e.index))
			-- While searching, bank tabs without matches are left out, and the others are all open
			elseif #items > 0 or not searching then
				local key = "guild:" .. guild.key .. ":" .. e.index
				local detail = TabDetail(e.tab)
				if state.search ~= "" then
					detail = string.format("|cffffffff%s found|r  ·  %s", AM.FormatNumber(CountOf(items)), detail)
				end
				table.insert(rows, { header = TabName(e.tab, e.index), icon = e.tab.icon, detail = detail,
					fold = not searching and key or nil })
				if searching or not AM.SectionCollapsed(key) then AddItems(rows, items, perRow, where) end
			end
		else
			for _, it in ipairs(items) do table.insert(all, it) end
		end
	end
	if group == "type" then
		for _, t in ipairs(AM.GroupByType(SortItems(all))) do
			local key = "guildtype:" .. t.key
			local n = CountOf(t.items)
			table.insert(rows, { header = t.label, icon = false, fold = not searching and key or nil,
				detail = string.format("%s %s", AM.FormatNumber(n), searching and "found" or n == 1 and "item" or "items") })
			if searching or not AM.SectionCollapsed(key) then AddItems(rows, t.items, perRow, where) end
		end
	elseif group ~= "tab" then
		AddItems(rows, SortItems(all), perRow, where)
	end
	if #empty > 0 then table.insert(rows, { note = "Empty: " .. table.concat(empty, ", ") }) end
	if #missing > 0 then
		table.insert(rows, { note = "|cffff8040Not recorded yet (open the guild bank): " .. table.concat(missing, ", ") .. "|r" })
	end
	if #noAccess > 0 then
		table.insert(rows, { note = "|cffff8040No access with the characters recorded so far: " .. table.concat(noAccess, ", ") .. "|r" })
	end
	if state.search ~= "" and stacks > 0 then
		table.insert(rows, { footer = AM.TotalText(count, stacks) })
	end
	return rows, stacks
end

---------------------------------------------------------------------------
-- All guilds
---------------------------------------------------------------------------
-- Every item of the guilds checked in the Filter menu, by name:
-- { { item=, guild=, where = name of the bank tab }, ... }
local function CollectAllGuilds(guilds)
	local out = {}
	for _, guild in ipairs(guilds) do
		if not state.hiddenGuilds[guild.key] then
			for _, e in ipairs(BankTabs(guild.bank)) do
				for _, it in ipairs(TabItems(e.tab)) do
					table.insert(out, { item = it, guild = guild, where = TabName(e.tab, e.index),
						name = AM.ItemNameFromLink(it.link) or "" })
				end
			end
		end
	end
	table.sort(out, function(a, b)
		if a.name ~= b.name then return a.name < b.name end
		if a.guild ~= b.guild then return a.guild.key < b.guild.key end
		return (a.item.n or 1) > (b.item.n or 1)
	end)
	return out
end

-- One item per kind, with the total count and its owners = { { guild=, n= }, ... }
local function MergeItems(results)
	local out, byKey = {}, {}
	for _, r in ipairs(results) do
		local it, n = r.item, r.item.n or 1
		-- With the name: the same item can have several suffixes ("... of the Bear")
		local key = (it.id or "") .. ":" .. r.name
		local merged = byKey[key]
		if not merged then
			merged = { id = it.id, link = it.link, icon = it.icon, q = it.q, n = 0, owners = {} }
			byKey[key] = merged
			table.insert(out, merged)
		end
		merged.n = merged.n + n
		local last = merged.owners[#merged.owners] -- the results of a guild come together
		if last and last.guild == r.guild then
			last.n = last.n + n
		else
			table.insert(merged.owners, { guild = r.guild, n = n })
		end
	end
	return out
end

-- In sections by guild or type, or together, then the total (perRow: see AddItems)
local function AllGuildRows(guilds, results, group, perRow)
	local rows = {}
	local searching = state.search ~= ""
	local function Add(list)
		if perRow then return AM.AddItemRows(rows, SortItems(MergeItems(list)), perRow) end
		for _, r in ipairs(list) do table.insert(rows, r) end
	end
	local function Summary(list)
		local count, seen, nGuilds = 0, {}, 0
		for _, r in ipairs(list) do
			count = count + (r.item.n or 1)
			if not seen[r.guild] then seen[r.guild] = true; nGuilds = nGuilds + 1 end
		end
		return count, nGuilds
	end
	local function Section(title, key, list, detail)
		local count = Summary(list)
		table.insert(rows, { header = title, icon = false, fold = not searching and key or nil,
			detail = string.format("|cffffffff%s %s|r  ·  %s", AM.FormatNumber(count),
				searching and "found" or count == 1 and "item" or "items", detail) })
		if searching or not AM.SectionCollapsed(key) then Add(list) end
	end

	if group == "tab" then
		local byGuild = {}
		for _, r in ipairs(results) do
			byGuild[r.guild] = byGuild[r.guild] or {}
			table.insert(byGuild[r.guild], r)
		end
		for _, guild in ipairs(guilds) do
			if byGuild[guild] then
				Section(GuildTitle(guild), "guildall:" .. guild.key, byGuild[guild],
					(guild.realm and guild.realm .. "  ·  " or "") .. SeenText(guild.bank))
			end
		end
	elseif group == "type" then
		local items, byItem = {}, {}
		for _, r in ipairs(results) do
			table.insert(items, r.item)
			byItem[r.item] = r
		end
		for _, t in ipairs(AM.GroupByType(items)) do
			local list = {}
			for _, it in ipairs(t.items) do table.insert(list, byItem[it]) end
			local _, nGuilds = Summary(list)
			Section(t.label, "guildtype:" .. t.key, list, nGuilds .. (nGuilds == 1 and " guild" or " guilds"))
		end
	else
		Add(results)
	end

	local empty, missing = {}, {}
	for _, guild in ipairs(guilds) do
		if not state.hiddenGuilds[guild.key] then
			if not (guild.bank and guild.bank.scanned) then
				table.insert(missing, guild.name)
			elseif not searching then
				local any = false
				for _, e in ipairs(BankTabs(guild.bank)) do any = any or #(e.tab.items or {}) > 0 end
				if not any then table.insert(empty, guild.name) end
			end
		end
	end
	if #empty > 0 then table.insert(rows, { note = "Empty: " .. table.concat(empty, ", ") }) end
	if #missing > 0 then
		table.insert(rows, { note = "|cffff8040Not recorded yet (open the guild bank): " .. table.concat(missing, ", ") .. "|r" })
	end
	if #results > 0 then
		local count, nGuilds = Summary(results)
		table.insert(rows, { footer = AM.TotalText(count, #results,
			string.format(" in |cffffffff%d|r %s", nGuilds, nGuilds == 1 and "guild" or "guilds")) })
	end
	return rows
end

---------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------
-- The setting with the view of what is shown now: one guild, or every guild
local function ViewKey()
	return state.allGuilds and "guildViewAll" or "guildView"
end

-- What the Filter menu lists: the guilds with "All guilds" checked, else the bank tabs of the
-- selected one. { { key=, name=, text = in the menu, tip= }, ... }, and the table with the hidden ones
local function FilterEntries()
	local out = {}
	if state.allGuilds then
		for _, guild in ipairs((CollectGuilds())) do
			local g = guild.bank
			table.insert(out, { key = guild.key, name = guild.name, text = GuildTitle(guild),
				tip = (guild.realm and guild.realm .. "\n" or "")
					.. (g and g.scanned and "Guild bank " .. SeenText(g) or "|cffff8040Guild bank not recorded yet|r") })
		end
		return out, state.hiddenGuilds
	end
	for _, e in ipairs(BankTabs(AM.guildSelected and AM:GetGuild(AM.guildSelected))) do
		local name = TabName(e.tab, e.index)
		local shade = e.tab.scanned and 255 or 100 -- dimmed icon: not recorded
		table.insert(out, { key = e.index, name = name, tip = TabDetail(e.tab),
			text = string.format("|T%s:16:16:0:0:64:64:5:59:5:59:%d:%d:%d|t %s", tostring(e.tab.icon or GUILD_ICON),
				shade, shade, shade, name) })
	end
	return out, state.hidden
end

-- Filter menu: a check box per entry, then "Only <name>" to pick a single one. The menu stays open.
local function SetupFilterMenu(dropdown)
	dropdown:SetupMenu(function(_, root)
		local entries, hidden = FilterEntries()
		for _, e in ipairs(entries) do
			local check = root:CreateCheckbox(e.text, function() return not hidden[e.key] end, function()
				hidden[e.key] = (not hidden[e.key]) or nil
				AM:RefreshUI("guild")
			end)
			check:SetTooltip(function(tooltip)
				GameTooltip_SetTitle(tooltip, e.name)
				GameTooltip_AddNormalLine(tooltip, e.tip)
			end)
		end
		if #entries < 2 then return end
		root:CreateDivider()
		for _, e in ipairs(entries) do
			root:CreateButton("Only " .. e.name, function()
				wipe(hidden)
				for _, other in ipairs(entries) do
					if other.key ~= e.key then hidden[other.key] = true end
				end
				AM:RefreshUI("guild")
				return MenuResponse.Refresh
			end)
		end
	end)
	-- The game's reset button on the dropdown shows everything again
	local function Hidden() return state.allGuilds and state.hiddenGuilds or state.hidden end
	dropdown:SetDefaultCallback(function()
		wipe(Hidden())
		AM:RefreshUI("guild")
	end)
	dropdown:SetIsDefaultCallback(function() return next(Hidden()) == nil end)
end

local function Create(panel)
	-- Left: guilds and their characters
	local left = CreateFrame("Frame", nil, panel)
	left:SetPoint("TOPLEFT", 0, 0)
	left:SetPoint("BOTTOMLEFT", 0, 0)
	left:SetWidth(LEFT_W)
	panel.guildList = AM.CreateScrollList(left, GUILD_ROW_H, ListInitRow, ListFillRow, ListRowHeight)
	panel.guildList:SetPoint("TOPLEFT", 0, 0)
	panel.guildList:SetPoint("BOTTOMRIGHT", -14, 0)

	local divider = panel:CreateTexture(nil, "ARTWORK")
	divider:SetColorTexture(1, 0.82, 0, 0.2)
	divider:SetWidth(1)
	divider:SetPoint("TOPLEFT", left, "TOPRIGHT", 4, 0)
	divider:SetPoint("BOTTOMLEFT", left, "BOTTOMRIGHT", 4, 0)

	-- Right: filter, search and items
	local right = CreateFrame("Frame", nil, panel)
	right:SetPoint("TOPLEFT", left, "TOPRIGHT", 14, 0)
	right:SetPoint("BOTTOMRIGHT", 0, 0)

	panel.filter = CreateFrame("DropdownButton", nil, right, "WowStyle1FilterDropdownTemplate")
	panel.filter:SetPoint("TOPLEFT", 2, -2)
	SetupFilterMenu(panel.filter)

	panel.search = AM.CreatePanelSearchBox(panel, function(text)
		state.search = text:lower()
		AM:RefreshUI("guild")
	end)

	local check = AM.CreateCheckBox(right, 18)
	check:SetScript("OnClick", function(self)
		state.allGuilds = self:GetChecked() and true or false
		AM:RefreshUI("guild")
	end)
	check.label = AM.CreateText(check, "GameFontNormal", "LEFT")
	check.label:SetPoint("LEFT", check, "RIGHT", 4, 0)
	check.label:SetText("All guilds")
	-- Left of the search box, which it applies to
	check:SetPoint("RIGHT", panel.search, "LEFT", -16 - check.label:GetStringWidth(), 0)
	check:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Search all guild banks")
		GameTooltip:AddLine("Shows the items of every guild bank, and which guild has each one.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	check:SetScript("OnLeave", GameTooltip_Hide)
	panel.allCheck = check

	-- One section per bank tab (per guild with All guilds) or per type, or every item together
	panel.group = AM.CreateGroupDropdown(right, "guildGroup", {
		{ value = "tab", label = function() return state.allGuilds and "Guild" or "Bank tab" end },
		{ value = "type", label = "Type" },
		{ value = "none", label = "None" },
	}, function() AM:RefreshUI("guild") end)
	panel.group:SetPoint("LEFT", panel.filter, "RIGHT", 14, 0) -- room for the filter's reset button

	local list = AM.CreateCheckBox(right, 18)
	list.label = AM.CreateText(list, "GameFontNormal", "LEFT")
	list.label:SetPoint("LEFT", list, "RIGHT", 4, 0)
	list.label:SetText("List")
	list:SetPoint("LEFT", panel.group, "RIGHT", 10, 0)
	list:SetScript("OnClick", function(self)
		AltMasterDB.settings[ViewKey()] = self:GetChecked() and "list" or "icons"
		AM:RefreshUI("guild")
	end)
	list:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("List")
		GameTooltip:AddLine("Checked: one item per line, with its name.", 1, 1, 1, true)
		GameTooltip:AddLine("Unchecked: item icons, like in the bank.", 1, 1, 1, true)
		GameTooltip:AddLine("Saved separately for one guild and for All guilds.", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	list:SetScript("OnLeave", GameTooltip_Hide)
	panel.listCheck = list

	-- Message of the day, news and roster of the selected guild (Windows/GuildWindow.lua)
	local moreInfo = AM.CreateButton(right, "More Info", 100, function()
		local _, byKey = CollectGuilds()
		local guild = byKey[AM.guildSelected or ""]
		if guild then AM:ShowGuildWindow(guild.key, guild.name) end
	end)
	moreInfo:SetPoint("TOPRIGHT", -20, -28)
	moreInfo:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("More Info")
		GameTooltip:AddLine("Message of the day, guild information, news and roster of the selected guild.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	moreInfo:SetScript("OnLeave", GameTooltip_Hide)
	panel.moreInfo = moreInfo

	-- The bank tabs (or guilds) shown, on the right of the second line; empty when all of them are
	panel.filterText = AM.CreateText(right, "GameFontHighlight", "RIGHT")

	panel.info = AM.CreateText(right, "GameFontNormal", "LEFT")
	panel.collapseAll = AM.CreateCollapseAllButton(right, panel.info, function() AM:RefreshUI("guild") end)
	panel.collapseAll:SetPoint("TOPLEFT", 0, -28)
	panel.info:SetPoint("LEFT", panel.collapseAll, "LEFT", 2, 0)
	panel.info:SetPoint("RIGHT", panel.filterText, "LEFT", -8, 0)
	panel.info:SetWordWrap(false)

	panel.grid = AM.CreateScrollList(right, GRID_ROW_H, GridInitRow, GridFillRow, RowHeight)
	panel.grid:SetPoint("TOPLEFT", 0, -54)
	panel.grid:SetPoint("BOTTOMRIGHT", -20, 0)

	panel.empty = AM.CreateText(right, "GameFontDisable", "CENTER", 500)
	panel.empty:SetWordWrap(true)
	panel.empty:SetPoint("CENTER", 0, -20)
end

local function Refresh(panel)
	local guilds, byKey = CollectGuilds()
	if not byKey[AM.guildSelected or ""] then
		-- The guild is gone: the first one
		AM.guildSelected = guilds[1] and guilds[1].key
		wipe(state.hidden)
	end
	panel.guildList:SetList(guilds)
	panel.collapseAll:SetSections({})

	panel.empty:Hide()
	local guild = byKey[AM.guildSelected or ""]
	local g = guild and guild.bank

	-- Filter: the names of what is shown, or how many they are
	local entries, hidden = FilterEntries()
	local names = {}
	for _, e in ipairs(entries) do
		if not hidden[e.key] then table.insert(names, e.name) end
	end
	local nothing = #entries > 0 and #names == 0
	panel.filterText:SetText(#names == #entries and "" or nothing and "|cffff8040Nothing selected|r"
		or #names <= 2 and table.concat(names, ", ")
		or string.format("%d of %d %s", #names, #entries, state.allGuilds and "guilds" or "tabs"))
	panel.filter:SetEnabled(#entries > 0)
	panel.filter:ValidateResetState()

	local listView = AltMasterDB.settings[ViewKey()] == "list"
	local perRow = not listView and AM.ItemsPerRow(panel.grid:GetWidth(), ITEM_SIZE, ITEM_GAP, "guildItemColumns") or nil
	-- One guild only: with All guilds the text takes the button's place
	local single = guild ~= nil and not state.allGuilds
	panel.moreInfo:SetShown(single)
	panel.filterText:SetPoint("TOPRIGHT", single and -128 or -20, -33)
	panel.listCheck:SetChecked(listView)
	panel.allCheck:SetChecked(state.allGuilds)
	local group = AltMasterDB.settings.guildGroup
	panel.group:Sync(state.allGuilds)

	if not guild then
		panel.grid:SetList({})
		panel.info:SetText("")
		panel.empty:SetText("None of your characters is in a guild.")
		panel.empty:Show()
		return
	end

	if state.allGuilds then
		local results = CollectAllGuilds(guilds)
		local rows = AllGuildRows(guilds, results, group, perRow)
		panel.grid:SetList(rows)
		panel.collapseAll:SetSections(rows)
		local money = 0
		for _, other in ipairs(guilds) do
			if not state.hiddenGuilds[other.key] then money = money + (other.bank and other.bank.money or 0) end
		end
		panel.info:SetText(string.format("%d %s across all guilds   ·   Money: %s", #results,
			state.search ~= "" and "results" or "items", AM.FormatGoldAt("guild", money)))
		if #results == 0 then
			panel.empty:SetText(nothing and "Nothing selected.\nChoose the guilds to show in the Filter menu."
				or state.search ~= "" and "No guild bank has this item." or "No items recorded yet.")
			panel.empty:Show()
		end
		return
	end

	local parts = { GuildTitle(guild) }
	if g and g.money then table.insert(parts, "Money: " .. AM.FormatGoldAt("guild", g.money)) end
	if g and g.scanned then table.insert(parts, SeenText(g)) end
	panel.info:SetText(table.concat(parts, "   ·   "))

	if not g or not g.scanned then
		panel.grid:SetList({})
		panel.empty:SetText("Guild bank not recorded yet.\nOpen the guild bank once with a character of this guild.")
		panel.empty:Show()
		return
	end

	local rows, stacks = BuildRows(guild, perRow, group)
	panel.grid:SetList(rows)
	panel.collapseAll:SetSections(rows)

	if stacks == 0 and (nothing or not (group == "tab" and state.search == "")) then
		panel.empty:SetText(nothing and "Nothing selected.\nChoose the bank tabs to show in the Filter menu."
			or state.search ~= "" and "No items found." or next(state.hidden) and "No items in the bank tabs shown." or "The guild bank is empty.")
		panel.empty:Show()
	end
end

AM:RegisterPanel({ key = "guild", label = "Guild Bank", icon = TabIcon, onOpen = OnOpen,
	create = Create, refresh = Refresh })
