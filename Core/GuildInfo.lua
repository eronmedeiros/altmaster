-- AltMaster: guild information (message of the day, guild text, news and roster)
-- The game only gives these for the logged-in character's guild, so they are saved with the
-- guild's record and shown for the other characters' guilds as last seen (Windows/GuildWindow.lua).
--
-- AltMasterDB.guilds[key].info = { scanned = time, by = guid of who recorded it, motd =, text =,
--   news = { { header = true, weekday =, day =, month = }, { type =, who =, what =, sticky =, zone = map id,
--     difficulty = }, ... },
--   ranks = { [order] = name }, rosterScanned =, rosterBy = (like scanned and by, for the roster),
--   roster = { { name =, guid = (the player's own characters only), level =, class =, race =, rank = order,
--     role = (leader or officer only), note = }, ... } }
-- Who is online, and where, is not recorded: it is outdated right away.
-- Officer notes are never recorded: the saved file is plain text.
local _, AM = ...

local MAX_NEWS = 100
local LIVE_DELAY, IDLE_DELAY = 2, 20 -- seconds to wait after a change: window open / closed

local rosterKey -- the guild whose roster the server already sent in this session
local recordedKey -- the guild whose roster was recorded in this session
local requestedNews

local function IsSecret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- During some fights the game hides guild data from addons: the last record is kept
local function Hidden()
	return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() or false
end

-- The guild's record, only when the client already knows the guild the character is in now
local function Guild()
	local g, c = AM.CurrentGuild()
	if not g or GetGuildInfo("player") ~= g.name then return nil end
	return g, c, AM.GuildKey(c)
end

-- A text from the game; nil when it gives none or hides it
local function Read(fn)
	if not fn then return nil end
	local ok, text = pcall(fn)
	if ok and not IsSecret(text) and type(text) == "string" then return text end
end

local function ScanNews()
	local count = GetNumGuildNews and GetNumGuildNews() or 0
	if IsSecret(count) or count == 0 then return nil end
	local news = {}
	for i = 1, math.min(count, MAX_NEWS) do
		local n = C_GuildInfo.GetGuildNewsInfo(i)
		if n then
			if IsSecret(n) or IsSecret(n.whoText) or IsSecret(n.whatText) then return nil end
			if n.isHeader then
				table.insert(news, { header = true, weekday = n.weekday + 1, day = n.day + 1, month = n.month + 1 })
			else
				local data = n.data or {}
				local boss = n.newsType == 2 -- NEWS_DUNGEON_ENCOUNTER
				table.insert(news, { type = n.newsType, who = n.whoText, what = n.whatText, sticky = n.isSticky or nil,
					zone = boss and data[1] or nil, difficulty = boss and data[3] or nil })
			end
		end
	end
	return news
end

-- The roster and the rank names; nil when it is not available now
local function ScanRoster()
	if not C_Club or not C_Club.GetGuildClubId then return nil end
	local ok, clubId = pcall(C_Club.GetGuildClubId) -- an error until the client loads the communities
	if not ok or not clubId then return nil end
	if not C_Club.AreMembersReady(clubId) then
		C_Club.FocusMembers(clubId) -- asks the server; CLUB_MEMBERS_UPDATED follows
		return nil
	end
	local ids = C_Club.GetClubMembers(clubId)
	if IsSecret(ids) or not ids or #ids == 0 then return nil end
	local roster, ranks = {}, {}
	for _, id in ipairs(ids) do
		local m = C_Club.GetMemberInfo(clubId, id)
		if IsSecret(m) or (m and IsSecret(m.name)) then return nil end
		if m and m.name then
			local class = m.classID and C_CreatureInfo.GetClassInfo(m.classID)
			if m.guildRankOrder and m.guildRank then ranks[m.guildRankOrder] = m.guildRank end
			table.insert(roster, {
				name = m.name,
				guid = m.guid and AltMasterDB.chars[m.guid] and m.guid or nil,
				level = m.level,
				class = class and class.classFile,
				race = m.race,
				rank = m.guildRankOrder,
				role = m.role and m.role < Enum.ClubRoleIdentifier.Member and m.role or nil,
				note = m.memberNote ~= "" and m.memberNote or nil,
			})
		end
	end
	return roster, ranks
end

function AM:ScanGuildInfo()
	local g, c, key = Guild()
	if not g or Hidden() then return end
	local info = g.info or {}
	local motd, text = Read(C_GuildInfo.GetMOTD), Read(C_GuildInfo.GetInfoText)
	-- Until the roster arrives the client gives empty texts, which say nothing about the guild
	local loaded = rosterKey == key
	if motd and (loaded or motd ~= "") then info.motd = motd end
	if text and (loaded or text ~= "") then info.text = text end
	info.news = ScanNews() or info.news
	local roster, ranks = ScanRoster()
	if roster then
		info.roster, info.ranks = roster, ranks
		info.rosterScanned, info.rosterBy = time(), c.guid
		recordedKey = key
	end
	if not (loaded or roster) then
		if next(info) then g.info = info end
		return
	end
	info.scanned, info.by = time(), c.guid
	g.info = info
	if self.GuildWindowRefresh then self:GuildWindowRefresh() end
end

-- Asks the server for the guild's data; the events below record it when it arrives
function AM:RequestGuildInfo()
	if not IsInGuild() then return end
	C_GuildInfo.GuildRoster()
	if QueryGuildNews then
		QueryGuildNews()
		if not requestedNews and GuildNewsSort then
			requestedNews = true
			GuildNewsSort(0) -- puts the news in order, like the game's window; fires GUILD_NEWS_UPDATE
		end
	end
	self:ScanGuildInfo()
end

local function Changed()
	-- Soon while the window shows it, and the first time: the player may log out right after
	local _, _, key = Guild()
	if not key then return end
	local live = recordedKey ~= key or (AM.GuildWindowIsLive and AM:GuildWindowIsLive())
	AM:Debounce(live and "guildInfoLive" or "guildInfo", live and LIVE_DELAY or IDLE_DELAY, function() AM:ScanGuildInfo() end)
end

AM:On("GUILD_ROSTER_UPDATE", function()
	local _, _, key = Guild()
	if key then rosterKey = key end
	Changed()
end)
for _, ev in ipairs({ "GUILD_MOTD", "GUILD_NEWS_UPDATE", "GUILD_RANKS_UPDATE", "CLUB_MEMBERS_UPDATED", "CLUB_MEMBER_UPDATED",
	"CLUB_MEMBER_ADDED", "CLUB_MEMBER_REMOVED", "INITIAL_CLUBS_LOADED" }) do
	AM:On(ev, Changed)
end
-- Login, and joining a guild
for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_GUILD_UPDATE" }) do
	AM:On(ev, function()
		AM:Debounce("guildInfoRequest", 8, function()
			local _, _, key = Guild()
			if key and rosterKey ~= key then requestedNews = nil end
			if key and not (rosterKey == key and requestedNews) then AM:RequestGuildInfo() end
		end)
	end)
end
