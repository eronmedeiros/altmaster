-- AltMaster: guild window (read-only)
-- The game's Guild & Communities window only shows the logged-in character's guild. This one has
-- its Info page (message of the day, guild information, news) and its Roster page, drawn the same
-- way from the saved data (Core/GuildInfo.lua), for the guild of any character.
local _, AM = ...

local FRAME_W, FRAME_H = 640, 440
local PAGE_TOP, PAGE_BOTTOM = 62, 30
local GUILD_ART = "Interface\\GuildFrame\\GuildFrame"
local WHITE, GREY = { 1, 1, 1 }, { 0.5, 0.5, 0.5 }

local frame
local state = { tab = "info" } -- sort =, reverse =

---------------------------------------------------------------------------
-- Pieces of the game's window
---------------------------------------------------------------------------
local function Art(parent, layer, sub, l, r, t, b)
	local texture = parent:CreateTexture(nil, layer, nil, sub)
	texture:SetTexture(GUILD_ART)
	texture:SetTexCoord(l, r, t, b)
	return texture
end

-- Framed pane with the game's guild background and a title above it
local function CreatePane(parent, title)
	local pane = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
	local background = Art(pane, "BACKGROUND", 1, 0, 0.3154296875, 0, 0.595703125)
	background:SetPoint("TOPLEFT", 3, -3)
	background:SetPoint("BOTTOMRIGHT", -3, 3)
	if title then
		pane.title = AM.CreateText(pane, AM.FontOr("GameFontNormalMed1", "GameFontNormal"), "LEFT")
		pane.title:SetPoint("BOTTOMLEFT", pane, "TOPLEFT", 8, 8)
		pane.title:SetText(title)
	end
	return pane
end

local function CreateHeaderBar(pane, text)
	local bar = Art(pane, "BACKGROUND", 2, 0.00097656, 0.31445313, 0.93164063, 0.97460938)
	bar:SetHeight(22)
	local label = AM.CreateText(pane, "GameFontNormal", "LEFT")
	label:SetPoint("LEFT", bar, "LEFT", 10, 0)
	label:SetText(text)
	return bar
end

-- Scrolling text under a header bar
local function CreateTextArea(pane)
	local area = CreateFrame("Frame", nil, pane)
	local page = AM.CreateScrollPage(area)
	page.padding = 2
	local bar = page.scroll.ScrollBar
	if bar and bar.SetHideIfUnscrollable then bar:SetHideIfUnscrollable(true) end
	local text = page:Add(AM.CreateParagraph("GameFontHighlightSmall", ""), { gap = 0, fill = true })
	text:SetSpacing(2)
	function area:SetText(value, dimmed)
		text:SetText(value)
		text:SetTextColor(unpack(dimmed and GREY or WHITE))
		page:Layout()
	end
	return area
end

---------------------------------------------------------------------------
-- Info page
---------------------------------------------------------------------------
-- The game's news types (GuildUtil.lua)
local NEWS_GUILD_ACHIEVEMENT, NEWS_PLAYER_ACHIEVEMENT, NEWS_ENCOUNTER = 0, 1, 2
local LOOT_NEWS = { [3] = true, [4] = true, [5] = true, [8] = true }
local NEWS_TEXT = { [0] = "Guild achievement earned: %s", "%s earned the achievement %s", "%s defeated %s", "%s looted %s",
	"%s crafted %s", "%s purchased %s", "%s has reached level %d!", "%s has been founded.", "%s looted %s" }

local function NewsText(n)
	local unknown = UNKNOWN or "Unknown"
	local who, what = n.who or unknown, n.what or unknown
	if n.type == NEWS_GUILD_ACHIEVEMENT then
		who = "|cffffff00[" .. what .. "]|r"
	elseif n.type == NEWS_PLAYER_ACHIEVEMENT and n.what then
		what = "|cffffff00[" .. what .. "]|r"
	elseif n.type == NEWS_ENCOUNTER and n.what then
		what = "|cffd10000[" .. what .. "]|r"
	end
	local text = _G["GUILD_NEWS_FORMAT" .. n.type] or NEWS_TEXT[n.type]
	local ok, result = pcall(string.format, text or "%s: %s", who, what)
	return ok and result or who .. ": " .. what
end

local function ItemLink(n)
	return n and LOOT_NEWS[n.type or -1] and n.what and n.what:match("|H(item:.-)|h") or nil
end

local function NewsInitRow(row)
	row.stripe:SetAlpha(0)
	row.highlight:SetTexture("Interface\\FriendsFrame\\UI-FriendsFrame-HighlightBar-Blue")
	row.header = Art(row, "BACKGROUND", 1, 0.63183594, 0.94531250, 0.57617188, 0.61523438)
	row.header:SetAllPoints()
	row.text = AM.CreateText(row, "GameFontHighlightSmall", "LEFT")
	row.pin = Art(row, "ARTWORK", 0, 0.41406250, 0.42675781, 0.96875000, 0.99023438)
	row.pin:SetSize(13, 11)
	row.pin:SetPoint("RIGHT", row, "LEFT", 20, 0)
	row.dash = AM.CreateText(row, "GameFontHighlightSmall", "RIGHT")
	row.dash:SetPoint("RIGHT", row, "LEFT", 22, 0)
	row.dash:SetText("- ")
	row:SetScript("OnEnter", function(self)
		local n = self.news
		if n.header then return end
		local link = ItemLink(n)
		if not link and not self.text:IsTruncated() and not n.zone then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if link then
			GameTooltip:SetHyperlink(link)
		else
			GameTooltip:AddLine(self.text:GetText(), 1, 1, 1, true)
			local zone = n.zone and GetRealZoneText(n.zone)
			if zone and zone ~= "" then GameTooltip:AddLine(zone, 0.7, 0.7, 0.7) end
		end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function(self)
		if ItemLink(self.news) then HandleModifiedItemClick(self.news.what) end
	end)
end

local function NewsFillRow(row, n)
	row.news = n
	row.header:SetShown(n.header or false)
	row.highlight:SetAlpha(n.header and 0 or 0.5)
	row.pin:SetShown(n.sticky or false)
	row.dash:SetShown(not n.header and not n.sticky)
	row.text:ClearAllPoints()
	row.text:SetPoint("LEFT", n.header and 14 or 24, 0)
	row.text:SetPoint("RIGHT", -6, 0)
	if n.header then
		local weekday = CALENDAR_WEEKDAY_NAMES and CALENDAR_WEEKDAY_NAMES[n.weekday] or ""
		row.text:SetText(string.format(GUILD_NEWS_DATE or "%1$s %3$s/%2$s", weekday, n.day, n.month))
		row.text:SetTextColor(1, 0.82, 0)
	else
		row.text:SetText(NewsText(n))
		row.text:SetTextColor(1, 1, 1)
	end
end

local function CreateInfoPage(f)
	local page = CreateFrame("Frame", nil, f)
	page:SetPoint("TOPLEFT", 10, -PAGE_TOP)
	page:SetPoint("BOTTOMRIGHT", -10, PAGE_BOTTOM)

	local info = CreatePane(page, GUILD_INFO_TITLE or "Info")
	info:SetPoint("TOPLEFT")
	info:SetPoint("BOTTOMLEFT")
	info:SetWidth(296)
	info.title:SetPoint("BOTTOMLEFT", info, "TOPLEFT", 52, 8) -- clear of the portrait
	local motdBar = CreateHeaderBar(info, GUILD_MOTD_LABEL or "Message of the Day")
	motdBar:SetPoint("TOPLEFT", 4, -4)
	motdBar:SetPoint("TOPRIGHT", -4, -4)
	local textBar = CreateHeaderBar(info, GUILD_INFORMATION or "Guild Information")
	textBar:SetPoint("TOPLEFT", 4, -134)
	textBar:SetPoint("TOPRIGHT", -4, -134)
	page.motd = CreateTextArea(info)
	page.motd:SetPoint("TOPLEFT", motdBar, "BOTTOMLEFT", 6, 0)
	page.motd:SetPoint("BOTTOMRIGHT", textBar, "TOPRIGHT", 0, 4)
	page.text = CreateTextArea(info)
	page.text:SetPoint("TOPLEFT", textBar, "BOTTOMLEFT", 6, 0)
	page.text:SetPoint("BOTTOMRIGHT", -4, 4)

	local news = CreatePane(page, GUILD_NEWS_TITLE or "Guild News")
	news:SetPoint("TOPLEFT", info, "TOPRIGHT", 6, 0)
	news:SetPoint("BOTTOMRIGHT")
	local newsBar = CreateHeaderBar(news, GUILD_NEWS or "Guild News")
	newsBar:SetPoint("TOPLEFT", 4, -4)
	newsBar:SetPoint("TOPRIGHT", -4, -4)
	page.news = AM.CreateScrollList(news, 18, NewsInitRow, NewsFillRow)
	page.news:SetPoint("TOPLEFT", newsBar, "BOTTOMLEFT", 0, -1)
	page.news:SetPoint("BOTTOMRIGHT", -20, 5)
	page.noNews = AM.CreateText(news, "GameFontDisable", "CENTER")
	page.noNews:SetPoint("CENTER", 0, -11)
	page.noNews:SetText(GUILD_NO_GUILD_NEWS or "No Guild News")
	return page
end

local function RefreshInfo(page, info)
	local motd, text = info.motd or "", info.text or ""
	page.motd:SetText(motd ~= "" and motd or "No message of the day.", motd == "")
	page.text:SetText(text ~= "" and text or "No guild information.", text == "")
	local news = info.news or {}
	page.news:SetList(news)
	page.noNews:SetShown(#news == 0)
end

---------------------------------------------------------------------------
-- Roster page
---------------------------------------------------------------------------
-- As in the game's roster, without the zone and who is online: those are only true for the moment
-- of the recording. width 0: what is left. value: sorted by it, nil last
local COLUMNS = {
	{ key = "level", title = COMMUNITIES_ROSTER_COLUMN_TITLE_LEVEL or "Lvl", width = 40, desc = true, value = function(m) return m.level end },
	{ key = "class", title = COMMUNITIES_ROSTER_COLUMN_TITLE_CLASS or "Class", width = 50, value = function(m) return m.class end },
	{ key = "name", title = COMMUNITIES_ROSTER_COLUMN_TITLE_NAME or "Name", width = 160, value = function(m) return m.name:lower() end },
	{ key = "rank", title = COMMUNITIES_ROSTER_COLUMN_TITLE_RANK or "Rank", width = 130, value = function(m) return m.rank end },
	{ key = "note", title = COMMUNITIES_ROSTER_COLUMN_TITLE_NOTE or "Note", width = 0, value = function(m) return m.note and m.note:lower() end },
}

local function SortRoster(list)
	local column = COLUMNS[state.sort or 0]
	local reverse = column and (state.reverse ~= (column.desc or false))
	table.sort(list, function(a, b)
		if column then
			local va, vb = column.value(a), column.value(b)
			if va ~= vb then
				if va == nil then return false end
				if vb == nil then return true end
				if reverse then return va > vb end
				return va < vb
			end
		end
		-- By rank and name
		if (a.rank or 99) ~= (b.rank or 99) then return (a.rank or 99) < (b.rank or 99) end
		return a.name < b.name
	end)
end

local function RankText(m)
	return frame.ranks and frame.ranks[m.rank] or ""
end

local function RosterInitRow(row)
	local background = Art(row, "BACKGROUND", -1, 0.36230469, 0.38183594, 0.95898438, 0.99804688)
	background:SetAllPoints()
	row.stripe:SetAlpha(0)
	row.highlight:SetTexture("Interface\\FriendsFrame\\UI-FriendsFrame-HighlightBar")
	row.cells = {}
	local x = 0
	for i, col in ipairs(COLUMNS) do
		if col.key == "class" then
			row.class = row:CreateTexture(nil, "ARTWORK")
			row.class:SetSize(16, 16)
			row.class:SetPoint("LEFT", x + 8, 0)
		else
			local text = AM.CreateText(row, "GameFontHighlightSmall", "LEFT")
			row.cells[col.key] = text
			if col.key ~= "name" then text:SetPoint("LEFT", x + 6, 0) end
			if i == #COLUMNS then
				text:SetPoint("RIGHT", -4, 0)
			elseif col.key ~= "name" then
				text:SetWidth(col.width - 12)
			else
				row.nameX, row.nameW = x + 6, col.width - 12
			end
		end
		x = x + col.width - 2 -- the column titles overlap by 2
	end
	row.rankIcon = row:CreateTexture(nil, "ARTWORK")
	row.rankIcon:SetSize(12, 12)
	row:SetScript("OnEnter", function(self)
		local m = self.member
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(m.name)
		GameTooltip:AddLine(RankText(m), 1, 0.82, 0)
		local race = m.race and C_CreatureInfo.GetRaceInfo(m.race)
		local class = m.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[m.class]
		if m.level and race and class then
			GameTooltip:AddLine(string.format(COMMUNITY_MEMBER_CHARACTER_INFO_FORMAT or "Level %d %s %s", m.level, race.raceName, class), 1, 1, 1)
		end
		if m.note then GameTooltip:AddLine(m.note, 1, 0.82, 0, true) end
		if m.guid and AltMasterDB.chars[m.guid] then GameTooltip:AddLine("Your character", 0.25, 1, 0.25) end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
end

local function RosterFillRow(row, m)
	row.member = m
	local cells = row.cells
	cells.level:SetText(m.level or "")
	cells.rank:SetText(RankText(m))
	cells.note:SetText(m.note or "")
	local coords = m.class and CLASS_ICON_TCOORDS[m.class]
	row.class:SetShown(coords ~= nil)
	if coords then
		row.class:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
		row.class:SetTexCoord(unpack(coords))
	end

	local icon = m.role and (m.role == Enum.ClubRoleIdentifier.Moderator and "Interface\\GroupFrame\\UI-Group-AssistantIcon"
		or "Interface\\GroupFrame\\UI-Group-LeaderIcon")
	row.rankIcon:SetShown(icon ~= nil)
	local room = row.nameW - (icon and 14 or 0)
	cells.name:ClearAllPoints()
	cells.name:SetPoint("LEFT", row.nameX, 0)
	cells.name:SetWidth(room)
	cells.name:SetText(m.name)
	if m.class then
		cells.name:SetTextColor(AM.ClassColor(m.class))
	else
		cells.name:SetTextColor(1, 1, 1)
	end
	if icon then
		row.rankIcon:SetTexture(icon)
		row.rankIcon:SetPoint("LEFT", cells.name, "LEFT", math.min(room, cells.name:GetStringWidth()) + 2, 0)
	end
	row.selected:SetShown(m.guid ~= nil and AltMasterDB.chars[m.guid] ~= nil)
end

local function CreateRosterPage(f)
	local page = CreateFrame("Frame", nil, f)
	page:SetPoint("TOPLEFT", 10, -PAGE_TOP)
	page:SetPoint("BOTTOMRIGHT", -10, PAGE_BOTTOM)

	local pane = CreatePane(page)
	pane:SetPoint("TOPLEFT", 0, -22)
	pane:SetPoint("BOTTOMRIGHT")

	-- The game's column titles
	local x
	for i, col in ipairs(COLUMNS) do
		local b = CreateFrame("Button", nil, page, "ColumnDisplayButtonNoScriptsTemplate")
		b:SetText(col.title)
		if x then b:SetPoint("BOTTOMLEFT", x, "BOTTOMRIGHT", -2, 0) else b:SetPoint("BOTTOMLEFT", pane, "TOPLEFT", 2, -1) end
		if col.width > 0 then b:SetWidth(col.width) else b:SetPoint("BOTTOMRIGHT", pane, "TOPRIGHT", -20, -1) end
		b:SetScript("OnClick", function()
			PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
			state.reverse = state.sort == i and not state.reverse
			state.sort = i
			AM:GuildWindowRefresh()
		end)
		x = b
	end

	page.list = AM.CreateScrollList(pane, 20, RosterInitRow, RosterFillRow)
	page.list:SetPoint("TOPLEFT", 4, -4)
	page.list:SetPoint("BOTTOMRIGHT", -20, 4)
	page.empty = AM.CreateText(pane, "GameFontDisable", "CENTER", 400)
	page.empty:SetWordWrap(true)
	page.empty:SetPoint("CENTER")

	page.count = AM.CreateText(page, "GameFontNormalSmall", "RIGHT")
	page.count:SetPoint("BOTTOMRIGHT", pane, "TOPRIGHT", -4, 33)
	return page
end

local function RefreshRoster(page, info)
	local list = {}
	for _, m in ipairs(info.roster or {}) do table.insert(list, m) end
	SortRoster(list)
	page.list:SetList(list)
	page.count:SetText(info.roster and #list .. (#list == 1 and " member" or " members") or "")
	page.empty:SetText(info.roster and "" or "Roster not recorded yet.")
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
-- Icons and names of the game's tabs
local TABS = {
	{ key = "info", label = COMMUNITIES_GUILD_INFO_TAB_TOOLTIP or "Info", icon = "Interface\\Icons\\inv_misc_scrollunrolled01",
		create = CreateInfoPage, refresh = RefreshInfo },
	{ key = "roster", label = COMMUNITIES_ROSTER_TAB_TOOLTIP or "Roster", icon = "Interface\\Icons\\achievement_guildperk_everybodysfriend",
		create = CreateRosterPage, refresh = RefreshRoster },
}

-- The guild's tabard over the round portrait, like the game's window
local function CreatePortraitTabard(f)
	local t = CreateFrame("Frame", nil, f)
	t:SetAllPoints()
	t:SetFrameLevel(f:GetFrameLevel() + 300)
	t.background = Art(t, "BACKGROUND", 1, 0.63183594, 0.69238281, 0.61914063, 0.74023438)
	t.background:SetSize(60, 60)
	t.background:SetPoint("TOPLEFT", -5, 8)
	t.emblem = t:CreateTexture(nil, "BACKGROUND", nil, 2)
	t.emblem:SetTexture("Interface\\GuildFrame\\GuildEmblemsLG_01")
	t.emblem:SetSize(56, 64)
	t.emblem:SetPoint("CENTER", t, "TOPLEFT", 25, -23)
	t.border = Art(t, "BACKGROUND", 3, 0.63183594, 0.69238281, 0.74414063, 0.86523438)
	t.border:SetSize(60, 59)
	t.border:SetPoint("TOPLEFT", -5, 7)
	return t
end

local function CreateGuildWindow()
	local f = AM.CreateChildWindow("AltMasterGuildFrame", FRAME_W, FRAME_H, "guildInfo")
	frame = f
	f:SetPortraitToAsset("Interface\\Icons\\INV_Shirt_GuildTabard_01")
	f.Tabard = CreatePortraitTabard(f)
	f.pages, f.tabs = {}, {}
	local previous
	for _, def in ipairs(TABS) do
		f.pages[def.key] = def.create(f)
		local tab = AM.CreateSideTab(f, def.icon, def.label, function()
			state.tab = def.key
			AM:GuildWindowRefresh()
		end)
		if previous then
			tab:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -2)
		else
			tab:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, -30)
		end
		previous = tab
		f.tabs[def.key] = tab
	end
	f:SetClampRectInsets(0, -math.floor(previous:GetWidth()), 0, 0)

	f.empty = AM.CreateText(f, "GameFontDisable", "CENTER", 440)
	f.empty:SetWordWrap(true)
	f.empty:SetPoint("CENTER")
	f.status = AM.CreateText(f, "GameFontDisableSmall", "CENTER")
	f.status:SetPoint("BOTTOM", 0, 11)
end

-- Whether the window shows the logged-in character's guild, whose data can change now
function AM:GuildWindowIsLive()
	return frame ~= nil and frame:IsShown() and frame.key == AM.GuildKey(self:GetChar())
end

function AM:GuildWindowRefresh()
	if not frame or not frame:IsShown() then return end
	if not self:ModuleEnabled("guild") then frame:Hide() return end
	local g = self:GetGuild(frame.key)
	local info = g and g.info
	frame:SetTitle(frame.guildName)

	local design = g and g.tabard
	frame.Tabard:SetShown(design ~= nil)
	if design then
		for _, part in ipairs({ "background", "emblem", "border" }) do frame.Tabard[part]:SetVertexColor(unpack(design[part])) end
		local size = 64 / 1024 -- 16 emblems per row, 64 x 64 each
		local x, y = (design.style % 16) * size, math.floor(design.style / 16) * size
		frame.Tabard.emblem:SetTexCoord(x, x + size, y, y + size)
	end

	local recorded = info ~= nil and info.scanned ~= nil
	frame.ranks = info and info.ranks
	for _, def in ipairs(TABS) do
		local shown = def.key == state.tab
		frame.tabs[def.key]:SetChecked(shown)
		frame.pages[def.key]:SetShown(shown and recorded)
		if shown and recorded then def.refresh(frame.pages[def.key], info) end
	end
	local live = self:GuildWindowIsLive()
	frame.empty:SetText(recorded and "" or live and "Being recorded... it appears in a few seconds."
		or "Not recorded yet.\nLog in once with a character of this guild to record it.")
	if not recorded then
		frame.status:SetText("")
	elseif live then
		frame.status:SetText("|cff20ff20Live|r")
	else
		-- The roster can be older than the rest: the game sends it separately
		local roster = state.tab == "roster" and info.rosterScanned ~= nil
		local by = AltMasterDB.chars[(roster and info.rosterBy or info.by) or ""]
		frame.status:SetText("Recorded " .. AM.FormatAgo(roster and info.rosterScanned or info.scanned) .. (by and " by " .. AM.ColoredName(by) or ""))
	end
end

-- key, name: the guild (AM.GuildKey). Opens on the Info page.
function AM:ShowGuildWindow(key, name)
	if not frame then CreateGuildWindow() end
	if frame:IsShown() and frame.key == key then frame:Hide() return end
	frame.key, frame.guildName = key, name
	state.tab, state.sort, state.reverse = "info", nil, nil
	frame:Show()
	frame:Raise()
	if self:GuildWindowIsLive() then self:RequestGuildInfo() end
	self:GuildWindowRefresh()
end
