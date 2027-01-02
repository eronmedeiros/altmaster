-- AltMaster: the class and dungeon quests, for the Quests tab.
--
-- Nothing about the quests is stored in AltMaster: names, order, places and requirements are read from
-- the Questie addon (its QuestieDB) in each session, the first time the tab is opened. An update of
-- Questie is then enough to get new or corrected quests. Without Questie only the Quests tab is empty.
--
-- QuestieDB has a public API (GetLibQuestieDB). Questie's own hidden quests, holiday quests and quest
-- tags do not: they are read with guards, and the tab works without them.
--
-- A quest belongs to a dungeon when:
--   * Questie files it there, or its objectives (or the one who starts or ends it) are only there;
--   * it is marked as a dungeon quest (the D in the quest log) and is next to one of that dungeon;
--   * it comes right after a quest of that dungeon;
--   * it is in the short list below (QUEST_DUNGEON).
-- Not counted: repeatable and holiday quests, quests Questie hides, and optional ones that only lead to
-- another quest (breadcrumbs). Of quests that exclude each other, one is enough.
local _, AM = ...

local S = AM.SKILL
local CONTRACT = 8        -- version of QuestieDB's API this file was written for
local FRAME_BUDGET = 6    -- milliseconds of each frame used to read the quests
local TAG_DUNGEON = 81

---------------------------------------------------------------------------
-- Dungeons, by level. Areas are the game's zone IDs; the others of a dungeon come from QuestieDB
---------------------------------------------------------------------------
local DUNGEONS = {
	{ area = 2437, name = "Ragefire Chasm" },
	{ area = 16919, name = "Hall of Thanes" },
	{ area = 16611, name = "Ruins of Lordaeron", also = { 16612, 16614, 16615, 16617 } },
	{ area = 718, name = "Wailing Caverns" },
	{ area = 1581, name = "The Deadmines" },
	{ area = 209, name = "Shadowfang Keep" },
	{ area = 719, name = "Blackfathom Deeps" },
	{ area = 717, name = "The Stockade" },
	{ area = 16732, name = "Excavation Site: Wetlands", also = { 16877, 16878, 16879, 16880 } },
	{ area = 16544, name = "City of Dalaran", also = { 16558, 16559, 16560, 16562 } },
	{ area = 721, name = "Gnomeregan", also = { 133 } },
	{ area = 491, name = "Razorfen Kraul", also = { 1717 } },
	{ area = 796, name = "Scarlet Monastery" },
	{ area = 16550, name = "The Drowned City" },
	{ area = 722, name = "Razorfen Downs" },
	{ area = 16842, name = "Krol'dok Stronghold" },
	{ area = 1337, name = "Uldaman", also = { 1517 } },
	{ area = 1176, name = "Zul'Farrak", also = { 978 } },
	{ area = 2100, name = "Maraudon" },
	{ area = 16620, name = "Alcaz Prison" },
	{ area = 1477, name = "Sunken Temple", also = { 1417 } },
	{ area = 1584, name = "Blackrock Depths", also = { 1585, 17803 } },
	{ area = 2557, name = "Dire Maul" },
	{ area = 16554, name = "Blackmaw Hold" },
	{ area = 1583, name = "Blackrock Spire", also = { 17804 } },
	{ area = 16667, name = "The Shaper's Terrace" },
	{ area = 2057, name = "Scholomance" },
	{ area = 2017, name = "Stratholme" },
	{ area = 2159, name = "Onyxia's Lair", raid = true },
	{ area = 16597, name = "Hyjal Summit", raid = true },
	{ area = 16871, name = "The Barrow Deeps", raid = true },
}

-- Quests the rules above do not place: quest -> area of its dungeon
local QUEST_DUNGEON = {
	[5526] = 2557, [7463] = 2557, [7643] = 2557, [7581] = 2557, [7631] = 2557, [97182] = 2557, -- Dire Maul
	[98423] = 16919,                                                     -- Hall of Thanes
	[95790] = 16667,                                                     -- The Shaper's Terrace
	[95250] = 16611,                                                     -- Ruins of Lordaeron
	[97185] = 2057,                                                      -- Scholomance
	[2948] = 721, [2950] = 721,                                          -- Gnomeregan
	[96078] = 16550, [95799] = 16550, [95798] = 16550,                   -- The Drowned City
	[1394] = 796, [6628] = 796, [79946] = 796, [79963] = 796,            -- Scarlet Monastery
	[8425] = 1477, [8413] = 1477, [8422] = 1477, [8418] = 1477,          -- Sunken Temple
	[4262] = 1584, [3906] = 1584, [4083] = 1584,                         -- Blackrock Depths
	[5127] = 1583,                                                       -- Blackrock Spire
	[5281] = 2017,                                                       -- Stratholme
}
-- Related to a dungeon, but done outside it
local NOT_DUNGEON = { [5505] = true, [5511] = true, [5961] = true, [5247] = true }
-- Questie does not know who starts them, or a quest before them
local TRUSTED = { [95790] = true, [95250] = true, [97185] = true }

-- Dungeon Set 2 (Tier 0.5): one sequence over several dungeons
local SET2 = { { 8905, 9030 }, { 84147, 84210 }, { 97411, 97414 }, { 97447, 97450 } }
local function IsSet2(id)
	for _, range in ipairs(SET2) do
		if id >= range[1] and id <= range[2] then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- Classes and races in the quests' masks. Some are over 32 bits: no bit.band
---------------------------------------------------------------------------
local CLASS_SORT = { [-263] = "DRUID", [-262] = "PRIEST", [-261] = "HUNTER", [-162] = "ROGUE", [-161] = "MAGE",
	[-141] = "PALADIN", [-82] = "SHAMAN", [-81] = "WARRIOR", [-61] = "WARLOCK" }
local CLASS_BIT = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128,
	WARLOCK = 256, DRUID = 1024 }
local BIT_CLASS = {}
for class, value in pairs(CLASS_BIT) do BIT_CLASS[value] = class end

local SKYBORNE_A, SKYBORNE_H = 2 ^ 32, 2 ^ 33
local RACE_BIT = { [1] = 1, [2] = 2, [3] = 4, [4] = 8, [5] = 16, [6] = 32, [7] = 64, [8] = 128,
	[95] = SKYBORNE_A, [96] = SKYBORNE_H }
local FACTION_RACES = {
	Alliance = { 1, 4, 8, 64, SKYBORNE_A },
	Horde = { 2, 16, 32, 128, SKYBORNE_H },
}
local FACTION_LETTER = { Alliance = "A", Horde = "H" }

local function HasBit(mask, value) return math.floor(mask / value) % 2 == 1 end

-- Zone or category of quests that are not part of any sequence: seasonal, special, events, and the
-- "In Demand" orders of Booty Bay
local SKIP_SORT = { [-22] = true, [-284] = true, [-366] = true, [-368] = true, [-369] = true, [-376] = true }
local BOOTY_BAY = 35
local ZEPHRAS_FIRST, ZEPHRAS_LAST = 92460, 92540 -- first class quests of the Skyborne; Questie has no race for them

local PROFESSION = {}
for _, id in pairs(S) do PROFESSION[id] = true end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local lib          -- QuestieDB
local zones = {}   -- its zone tables: dungeons, maps (area -> world map), parents (sub zone -> zone)
local instance = {} -- [area] = area of its dungeon in DUNGEONS
local byArea = {}
local quests = {}  -- [questID] = record (see Read)
local groups = {}  -- [group key] = { questID, ... }; keys: dungeon area, "class:WARRIOR", "set2"
local status, progress = nil, 0 -- nil (not loaded), "missing", "old", "waiting", "loading", "ready", "error"

for _, dungeon in ipairs(DUNGEONS) do
	byArea[dungeon.area] = dungeon
	instance[dungeon.area] = dungeon.area
	for _, area in ipairs(dungeon.also or {}) do instance[area] = dungeon.area end
end

-- Status, and how much was read (0 to 1) while it is "loading"
function AM.QuestDataStatus() return status, progress end

-- A list of QuestieDB: nil, a number, or a table that may have holes
local function Values(list)
	if type(list) == "number" then return list ~= 0 and { list } or {} end
	if type(list) ~= "table" then return {} end
	local keys = {}
	for key in pairs(list) do keys[#keys + 1] = key end
	table.sort(keys)
	for i, key in ipairs(keys) do keys[i] = list[key] end
	return keys
end

---------------------------------------------------------------------------
-- Where things are
---------------------------------------------------------------------------
local npcPlace, objectPlace = {}, {} -- caches, emptied when the quests are read

-- Dungeon of an NPC or object that is only there; nil for any other
local function InstanceOf(db, cache, id)
	local known = cache[id]
	if known == nil then
		known = false
		local spawns = db.spawns(id)
		for area in pairs(type(spawns) == "table" and spawns or {}) do
			local dungeon = instance[area]
			if not dungeon or (known and known ~= dungeon) then known = false break end
			known = dungeon
		end
		cache[id] = known
	end
	return known or nil
end
local function NpcInstance(id) return InstanceOf(lib.Npc, npcPlace, id) end
local function ObjectInstance(id) return InstanceOf(lib.Object, objectPlace, id) end

-- Dungeon of an item that is only found there
local function ItemInstance(id)
	if #Values(lib.Item.vendors(id)) > 0 then return nil end
	local found
	for _, source in ipairs({ { lib.Item.npcDrops(id), NpcInstance }, { lib.Item.objectDrops(id), ObjectInstance } }) do
		for _, entity in ipairs(Values(source[1])) do
			local dungeon = source[2](entity)
			if not dungeon or (found and found ~= dungeon) then return nil end
			found = dungeon
		end
	end
	return found
end

-- The dungeon a quest is in, from its category, its objectives, or who ends and starts it
local function FindDungeon(id, sort)
	if instance[sort] then return instance[sort] end
	local votes, best = {}, nil
	local function Vote(dungeon)
		if not dungeon then return end
		votes[dungeon] = (votes[dungeon] or 0) + 1
		if not best or votes[dungeon] > votes[best] then best = dungeon end
	end
	local objectives = lib.Quest.objectives(id) or {}
	for kind, find in ipairs({ NpcInstance, ObjectInstance, ItemInstance }) do
		for _, objective in ipairs(Values(objectives[kind])) do
			local entity = type(objective) == "table" and objective[1]
			if entity then Vote(find(entity)) end
		end
	end
	for _, credit in ipairs(Values(objectives[5])) do -- several NPCs count for the same objective
		for _, npc in ipairs(Values(type(credit) == "table" and credit[1])) do Vote(NpcInstance(npc)) end
	end
	if best then return best end
	for _, field in ipairs({ "finishedBy", "startedBy" }) do
		local who = lib.Quest[field](id) or {}
		for kind, find in ipairs({ NpcInstance, ObjectInstance }) do
			local found, same = nil, true
			for _, entity in ipairs(Values(who[kind])) do
				local dungeon = find(entity)
				if not dungeon or (found and found ~= dungeon) then same = false break end
				found = dungeon
			end
			if found and same then return found end
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Reading the quests
---------------------------------------------------------------------------
-- Factions that can get the quest: { Horde = bool, Alliance = bool }
local function Factions(races, starters, enders)
	local result = {}
	for faction, list in pairs(FACTION_RACES) do
		local letter, allowed = FACTION_LETTER[faction], races == 0
		for _, race in ipairs(list) do allowed = allowed or HasBit(races, race) end
		-- Everyone who starts it (or ends it, when it has no race) is of the other faction
		local function OnlyOther(npcs)
			local any = false
			for _, npc in ipairs(npcs) do
				local friendly = lib.Npc.friendlyToFaction(npc)
				if (friendly ~= "A" and friendly ~= "H") or friendly == letter then return false end
				any = true
			end
			return any
		end
		local others = #Values(starters[2]) + #Values(starters[3]) > 0
		if allowed and not others and OnlyOther(Values(starters[1])) then allowed = false end
		if allowed and races == 0 and OnlyOther(Values(enders[1])) then allowed = false end
		result[faction] = allowed
	end
	return result
end

local function Absolute(list)
	local result = Values(list)
	for i, id in ipairs(result) do result[i] = math.abs(id) end
	return result
end

local function Number(value) return type(value) == "number" and value or 0 end

-- Record of a quest; nil for the ones that are never counted nor shown
local function Read(id, hidden, IsHoliday)
	if hidden[id] or IsHoliday(id) then return nil end
	local Q = lib.Quest
	local name = Q.name(id)
	if not name then return nil end
	local starters, enders = Q.startedBy(id) or {}, Q.finishedBy(id) or {}
	local races = Number(Q.requiredRaces(id))
	local factions = Factions(races, starters, enders)
	if not (factions.Horde or factions.Alliance) then return nil end
	local skill, rep = Q.requiredSkill(id), Q.requiredMinRep(id)
	local q = {
		id = id, name = name, races = races, factions = factions,
		classes = Number(Q.requiredClasses(id)), sort = Number(Q.zoneOrSort(id)),
		minLevel = math.max(0, Number(Q.requiredLevel(id))), level = Number(Q.questLevel(id)),
		maxLevel = Number(Q.requiredMaxLevel(id)),
		anyOf = Absolute(Q.preQuestSingle(id)), allOf = Absolute(Q.preQuestGroup(id)),
		excludes = Absolute(Q.exclusiveTo(id)), blockedBy = Absolute(Q.disabledByQuest(id)),
		activeWith = Absolute(Q.availableStartingWith(id)), parent = Number(Q.parentQuest(id)),
		next = Number(Q.nextQuestInChain(id)), leadsTo = Number(Q.breadcrumbForQuestId(id)),
		repeatable = Number(Q.specialFlags(id)) % 2 == 1,
		skill = type(skill) == "table" and skill[1] and { id = skill[1], rank = skill[2] or 1 } or nil,
		rep = type(rep) == "table" and rep[1] and { id = rep[1], value = rep[2] or 0 } or nil,
		started = #Values(starters[1]) + #Values(starters[2]) + #Values(starters[3]) > 0,
	}
	for _, other in ipairs(Absolute(Q.availableUntilCompleted(id))) do table.insert(q.blockedBy, other) end
	if id >= ZEPHRAS_FIRST and id <= ZEPHRAS_LAST and q.minLevel <= 3 and races == 0 then
		q.races = SKYBORNE_A + SKYBORNE_H
	end
	return q
end

local function Countable(q) return not q.repeatable and not SKIP_SORT[q.sort] end

local function AddTo(key, id)
	groups[key] = groups[key] or {}
	table.insert(groups[key], id)
end

local function Load(Pause)
	local questie = QuestieLoader
	local corrections = questie:ImportModule("QuestieCorrections")
	local hidden = corrections and corrections.hiddenQuests or {}
	local events = questie:ImportModule("QuestieEvent")
	local function IsHoliday(id)
		if not (events and events.IsEventQuest) then return false end
		local ok, holiday = pcall(events.IsEventQuest, id)
		return ok and holiday
	end
	local questieDB = questie:ImportModule("QuestieDB")
	local tags = questieDB and questieDB.private and questieDB.private.questTagCorrections or {}

	local zoneDB = lib.Support.Get("ZoneDB")
	local private = zoneDB and zoneDB.private or {}
	zones.dungeons = private.dungeons or {}
	-- Written as text in QuestieDB: "return { [area] = value }"
	local function ReadTable(...)
		local result = {}
		for i = 1, select("#", ...) do
			local text = select(i, ...)
			local run = type(text) == "string" and loadstring(text)
			local ok, values = pcall(run or function() return text end)
			for key, value in pairs(ok and type(values) == "table" and values or {}) do result[key] = value end
		end
		return result
	end
	zones.maps = ReadTable(private.areaIdToUiMapId, private.areaIdToUiMapIdOverride)
	zones.parents = ReadTable(private.subZoneToParentZone, private.subZoneToParentZoneOverride)
	for _, dungeon in ipairs(DUNGEONS) do
		local info = zones.dungeons[dungeon.area]
		for _, area in ipairs(Values(info and info[2])) do instance[area] = instance[area] or dungeon.area end
	end

	local all, dungeonOf = {}, {}
	local ids = {}
	for _, id in pairs(lib.Quest.GetAllIds()) do ids[#ids + 1] = id end
	table.sort(ids)
	for i, id in ipairs(ids) do
		local q = Read(id, hidden, IsHoliday)
		if q then
			all[id] = q
			if Countable(q) and not IsSet2(id) and not NOT_DUNGEON[id] then
				dungeonOf[id] = QUEST_DUNGEON[id] or (q.sort ~= BOOTY_BAY and FindDungeon(id, q.sort)) or nil
			end
		end
		progress = i / #ids
		Pause()
	end

	-- Quests next to one of a dungeon: the one right after it, and the ones marked with D. Only the
	-- quests found above are followed, or a dungeon would take the whole sequences that go through it.
	local near = {}
	for _, id in ipairs(ids) do
		local q = all[id]
		if q and not dungeonOf[id] and q.leadsTo == 0 and Countable(q) and not IsSet2(id) and not NOT_DUNGEON[id]
			and q.sort ~= BOOTY_BAY then
			for _, list in ipairs({ q.anyOf, q.allOf }) do
				for _, before in ipairs(list) do
					local dungeon = dungeonOf[before]
					if dungeon and not byArea[dungeon].raid then near[id] = near[id] or dungeon end
				end
			end
			if not near[id] and tags[id] and tags[id][1] == TAG_DUNGEON then near[id] = dungeonOf[q.next] end
		end
		Pause()
	end
	for id, dungeon in pairs(near) do dungeonOf[id] = dungeon end

	for _, id in ipairs(ids) do
		local q = all[id]
		if q and Countable(q) then
			if IsSet2(id) then
				AddTo("set2", id)
			else
				local class = CLASS_SORT[q.sort] or BIT_CLASS[q.classes]
				if class then AddTo("class:" .. class, id) end
				-- An optional quest goes with the one it leads to
				local dungeon = dungeonOf[id] or (q.leadsTo ~= 0 and dungeonOf[q.leadsTo])
				if dungeon then AddTo(dungeon, id) end
			end
		end
	end

	-- Keeps only those quests and the ones before them
	local function Keep(id)
		local todo = { id }
		while #todo > 0 do
			local q = all[table.remove(todo)]
			if q and not quests[q.id] then
				quests[q.id] = q
				for _, list in ipairs({ q.anyOf, q.allOf, q.excludes }) do
					for _, other in ipairs(list) do todo[#todo + 1] = other end
				end
			end
		end
	end
	for _, list in pairs(groups) do
		for _, id in ipairs(list) do Keep(id) end
		Pause()
	end
	-- Questie sometimes has an exclusion in only one of the two quests
	local function Link(list, id) if not tContains(list, id) then table.insert(list, id) end end
	for id, q in pairs(quests) do
		for _, other in ipairs(q.excludes) do
			if quests[other] then Link(quests[other].excludes, id) end
		end
	end
	wipe(npcPlace)
	wipe(objectPlace)
end

local function Changed()
	AM:RefreshUI("quests")
	if AM.QuestWindowRefresh then AM:QuestWindowRefresh() end
end

-- Starts reading the quests, a little in each frame. Calls after the first one do nothing.
function AM:LoadQuestData()
	if status and status ~= "waiting" then return end
	if not (C_AddOns.IsAddOnLoaded("Questie") and QuestieLoader and Questie) then status = "missing" return end
	local api = Questie.API
	if type(GetLibQuestieDB) ~= "function" or not (api and api.RegisterOnReady) then status = "old" return end
	if not api.isReady then
		if not status then
			status = "waiting"
			api.RegisterOnReady(function() AM:LoadQuestData(); Changed() end)
		end
		return
	end
	lib = GetLibQuestieDB(CONTRACT, "AltMaster")
	if not lib then status = "old" return end

	status, progress = "loading", 0
	local started
	local work = coroutine.create(function()
		Load(function()
			if debugprofilestop() - started > FRAME_BUDGET then coroutine.yield() end
		end)
	end)
	local shown = 0
	local frame = CreateFrame("Frame")
	frame:SetScript("OnUpdate", function(self)
		started = debugprofilestop()
		local ok, err = coroutine.resume(work)
		if ok and coroutine.status(work) ~= "dead" then
			if GetTime() - shown > 0.2 then shown = GetTime(); AM:RefreshUI("quests") end
			return
		end
		self:SetScript("OnUpdate", nil)
		status = ok and "ready" or "error"
		if not ok then geterrorhandler()(err) end
		Changed()
	end)
end

---------------------------------------------------------------------------
-- The quests of a character
---------------------------------------------------------------------------
-- What the functions below need to know about a character, or nil when its quests were not recorded
function AM.QuestContext(c)
	local done = AM.CompletedQuests(c)
	if not done then return nil end
	return { char = c, done = done, log = c.quests.log or {}, level = c.level or 1,
		race = RACE_BIT[c.raceID or 0], class = CLASS_BIT[c.class or ""], possible = {} }
end

function AM.GetQuest(id) return quests[id] end

-- Can the character ever do this quest: race, class, faction, profession, and a way to reach it
local function Possible(ctx, id)
	local known = ctx.possible[id]
	if known ~= nil then return known end
	local q = quests[id]
	if not q then return false end
	if ctx.done[id] or ctx.log[id] then ctx.possible[id] = true return true end
	ctx.possible[id] = true -- for quests that go round in circles
	local c = ctx.char
	local function Check()
		if not q.factions[c.faction or ""] then return false end
		if q.races ~= 0 and ctx.race and not HasBit(q.races, ctx.race) then return false end
		if q.classes ~= 0 and ctx.class and not HasBit(q.classes, ctx.class) then return false end
		if q.skill and PROFESSION[q.skill.id] and not (c.profs and c.profs[q.skill.id]) then return false end
		if q.maxLevel > 0 and ctx.level > q.maxLevel then return false end
		if TRUSTED[id] then return true end
		if not q.started then return false end
		if #q.anyOf > 0 then
			local any = false
			for _, before in ipairs(q.anyOf) do any = any or Possible(ctx, before) end
			if not any then return false end
		end
		for _, before in ipairs(q.allOf) do
			local other = quests[before]
			-- One of the other faction is listed for its players only
			if other and other.factions[c.faction or ""] and not Possible(ctx, before) then return false end
		end
		return true
	end
	ctx.possible[id] = Check()
	return ctx.possible[id]
end

local function AnyOf(list, ...)
	for _, id in ipairs(list) do
		for i = 1, select("#", ...) do
			if (select(i, ...))[id] then return true end
		end
	end
	return false
end

local function QuestName(id)
	local q = quests[id]
	return q and q.name or (lib and lib.Quest.name(id)) or ("Quest " .. id)
end

-- What the quest asks for besides the level: { { text =, met = bool, tag = }, ... }
-- tag: for a quest that does not have to be finished, what is asked of it, in the words of Questie.
function AM.QuestNeeds(ctx, id)
	local q, needs = quests[id], {}
	local function Need(text, met, tag) table.insert(needs, { text = text, met = met and true or false, tag = tag }) end
	if #q.anyOf > 0 then
		local names, met = {}, AnyOf(q.anyOf, ctx.done)
		for _, before in ipairs(q.anyOf) do
			if ctx.done[before] or (not met and Possible(ctx, before)) then
				if #names < 4 then table.insert(names, QuestName(before)) end
			end
		end
		Need(#names > 0 and table.concat(names, " or ") or "Another quest first", met)
	end
	for _, before in ipairs(q.allOf) do
		local other = quests[before]
		if other and other.factions[ctx.char.faction or ""] then
			Need(other.name, ctx.done[before] or AnyOf(other.excludes, ctx.done))
		end
	end
	if #q.activeWith > 0 then
		Need(QuestName(q.activeWith[1]), AnyOf(q.activeWith, ctx.done, ctx.log), "in your quest log or finished")
	end
	if q.parent ~= 0 then Need(QuestName(q.parent), ctx.log[q.parent], "in your quest log") end
	if q.skill and PROFESSION[q.skill.id] then
		local prof = ctx.char.profs and ctx.char.profs[q.skill.id]
		Need(string.format("%s %d", prof and prof.name or "Profession", q.skill.rank), prof and (prof.rank or 0) >= q.skill.rank)
	end
	if q.rep then
		local name, value
		for _, row in ipairs(ctx.char.reputation and ctx.char.reputation.rows or {}) do
			if row.id == q.rep.id then name, value = row.name, row.value end
		end
		if not name and C_Reputation and C_Reputation.GetFactionDataByID then
			local data = C_Reputation.GetFactionDataByID(q.rep.id)
			name = data and data.name
		end
		Need("Reputation with " .. (name or "a faction"), value and value >= q.rep.value)
	end
	return needs
end

-- State of a quest for a character:
--   "done", "ready" (to turn in), "log" (in progress), "available", "locked" (something is missing),
--   "level" (too low), "gone" (can no longer be taken)
function AM.QuestState(ctx, id)
	local q = quests[id]
	if ctx.done[id] then return "done" end
	if ctx.log[id] then return ctx.log[id] == 2 and "ready" or "log" end
	if AnyOf(q.excludes, ctx.done, ctx.log) or AnyOf(q.blockedBy, ctx.done) then return "gone" end
	for _, after in ipairs({ q.next, q.leadsTo }) do
		if ctx.done[after] or ctx.log[after] then return "gone" end
	end
	if ctx.level < q.minLevel then return "level" end
	for _, need in ipairs(AM.QuestNeeds(ctx, id)) do
		if not need.met then return "locked" end
	end
	return "available"
end

function AM.QuestIsOptional(id) return quests[id].leadsTo ~= 0 end

-- Adds up the quests in the list that count: of those that exclude each other, the one that is
-- further along. Returns { total =, done =, ready =, log =, available =, locked =, level = }
local RANK = { done = 1, ready = 2, log = 3, available = 4, locked = 5, level = 6, gone = 7 }
local function Count(ctx, ids)
	local result = { total = 0, done = 0, ready = 0, log = 0, available = 0, locked = 0, level = 0 }
	local pending = {}
	for _, id in ipairs(ids) do
		if quests[id].leadsTo == 0 and Possible(ctx, id) then pending[id] = true end
	end
	for _, first in ipairs(ids) do
		if pending[first] then
			pending[first] = nil
			local todo, best = { first }, "gone"
			while #todo > 0 do
				local id = table.remove(todo)
				local state = AM.QuestState(ctx, id)
				if RANK[state] < RANK[best] then best = state end
				for _, other in ipairs(quests[id].excludes) do
					if pending[other] then
						pending[other] = nil
						todo[#todo + 1] = other
					end
				end
			end
			if best ~= "gone" then
				result.total = result.total + 1
				result[best] = result[best] + 1
			end
		end
	end
	return result
end

-- The groups, in the order of the table: { key =, name =, class = true for the class quests }
function AM.QuestGroups()
	local settings = AltMasterDB.settings
	local list = { { key = "class", name = "Class quests", class = true } }
	for _, dungeon in ipairs(DUNGEONS) do
		if not dungeon.raid or settings.questRaids then
			table.insert(list, { key = dungeon.area, name = dungeon.name, raid = dungeon.raid })
		end
	end
	if settings.questSet2 then table.insert(list, { key = "set2", name = "Dungeon Set 2 (Tier 0.5)" }) end
	return list
end

-- Lowest level a dungeon's quests ask for (level 1 means that Questie does not know it); nil for the
-- class quests
local lowest = {}
function AM.QuestGroupLevel(key)
	if lowest[key] == nil then
		for _, id in ipairs(groups[key] or {}) do
			local q = quests[id]
			if q.leadsTo == 0 and q.minLevel > 1 and (not lowest[key] or q.minLevel < lowest[key]) then lowest[key] = q.minLevel end
		end
	end
	return lowest[key]
end

local function GroupQuests(ctx, key)
	if key == "class" then key = "class:" .. (ctx.char.class or "") end
	return groups[key] or {}
end

function AM.QuestSummary(ctx, key) return Count(ctx, GroupQuests(ctx, key)) end

---------------------------------------------------------------------------
-- Sequences
---------------------------------------------------------------------------
local MANY = 4 -- a quest that any of more than this many others opens is not part of their sequences

local function Earlier(a, b)
	local qa, qb = quests[a], quests[b]
	if qa.minLevel ~= qb.minLevel then return qa.minLevel < qb.minLevel end
	if qa.level ~= qb.level then return qa.level < qb.level end
	return a < b
end

-- The quests of a group for a character, in sequences:
-- { { name = its last quest, count = see Count, steps = { { id =, before = true when it is not one of the
--   group but has to be done first }, ... } }, ... }
function AM.QuestSequences(ctx, key)
	local counted, member, before, list = {}, {}, {}, {}
	local function Add(id)
		if member[id] then return false end
		member[id] = true
		list[#list + 1] = id
		return true
	end
	for _, id in ipairs(GroupQuests(ctx, key)) do
		if Possible(ctx, id) then
			counted[id] = true
			Add(id)
		end
	end
	-- The quests before them, back to the first one
	local i = 1
	while list[i] do
		local q = quests[list[i]]
		local done = AnyOf(q.anyOf, ctx.done)
		for _, id in ipairs(#q.anyOf <= MANY and q.anyOf or {}) do
			if (not done or ctx.done[id]) and Possible(ctx, id) and Add(id) then before[id] = true end
		end
		for _, id in ipairs(q.allOf) do
			if Possible(ctx, id) and Add(id) then before[id] = true end
		end
		i = i + 1
	end

	-- after[a][b]: a comes after b. linked: in the same sequence
	local after, linked = {}, {}
	for _, id in ipairs(list) do after[id], linked[id] = {}, {} end
	local function Link(a, b) linked[a][b], linked[b][a] = true, true end
	local function Follow(a, b) after[a][b] = true; Link(a, b) end
	for _, id in ipairs(list) do
		local q = quests[id]
		for _, other in ipairs(#q.anyOf <= MANY and q.anyOf or {}) do if member[other] then Follow(id, other) end end
		for _, other in ipairs(q.allOf) do if member[other] then Follow(id, other) end end
		for _, other in ipairs(q.excludes) do if member[other] then Link(id, other) end end
		if member[q.leadsTo] then Follow(q.leadsTo, id) end
	end
	for _, id in ipairs(list) do
		local next = quests[id].next
		if member[next] and not after[id][next] then Follow(next, id) end
	end

	table.sort(list, Earlier)
	local seen, sequences = {}, {}
	for _, first in ipairs(list) do
		if not seen[first] then
			local todo, left, size = { first }, {}, 0
			seen[first] = true
			while #todo > 0 do
				local id = table.remove(todo)
				left[id] = true
				size = size + 1
				for other in pairs(linked[id]) do
					if not seen[other] then seen[other] = true; todo[#todo + 1] = other end
				end
			end
			-- In order: each quest after the ones before it, staying on the same line while possible
			local steps, last = {}, nil
			while size > 0 do
				local pick, pickScore
				for id in pairs(left) do
					local free = true
					for other in pairs(after[id]) do free = free and not left[other] end
					local score = (free and 0 or 4) + ((last and quests[last].next == id) and 0 or (last and after[id][last]) and 1 or 2)
					if not pick or score < pickScore or (score == pickScore and Earlier(id, pick)) then pick, pickScore = id, score end
				end
				left[pick] = nil
				size = size - 1
				last = pick
				table.insert(steps, { id = pick, before = before[pick] })
			end
			local ids, name = {}, nil
			for _, step in ipairs(steps) do
				if counted[step.id] then
					table.insert(ids, step.id)
					if quests[step.id].leadsTo == 0 then name = quests[step.id].name end
				end
			end
			table.insert(sequences, { name = name or quests[last].name, steps = steps, count = Count(ctx, ids) })
		end
	end
	return sequences
end

---------------------------------------------------------------------------
-- Places and texts (read from QuestieDB when they are shown)
---------------------------------------------------------------------------
function AM.QuestAreaName(area)
	local dungeon = byArea[instance[area] or 0]
	if dungeon then return dungeon.name end
	local name = C_Map.GetAreaInfo(area)
	if name and name ~= "" then return name end
	local parent = zones.parents[area]
	return parent and C_Map.GetAreaInfo(parent) or nil
end

-- First place of an NPC or object: area name, and mapID, x, y (0 to 100) when it can be shown on the
-- map. Inside a dungeon, the place is its entrance.
local function PlaceOf(db, id)
	local spawns = db.spawns(id)
	local areas = {}
	for area in pairs(type(spawns) == "table" and spawns or {}) do areas[#areas + 1] = area end
	table.sort(areas)
	local area = areas[1]
	if not area then return {} end
	local place = { area = AM.QuestAreaName(area) }
	local point = spawns[area] and spawns[area][1]
	local x, y = point and point[1], point and point[2]
	if instance[area] then
		local info = zones.dungeons[instance[area]]
		local entrance = info and info[4] and info[4][1]
		place.inside = true
		if entrance then area, x, y = entrance[1], entrance[2], entrance[3] else x = nil end
	end
	local map = zones.maps[area]
	if map and map > 0 and x and y and x > 0 and y > 0 then place.mapID, place.x, place.y = map, x, y end
	return place
end

-- Who starts ("startedBy") or ends ("finishedBy") the quest, or nil when Questie does not know:
-- { name =, item = bool, area =, inside = in a dungeon, mapID =, x =, y = }
function AM.QuestPlace(id, field, faction)
	local who = lib.Quest[field](id) or {}
	local npcs = Values(who[1])
	local npc = npcs[1]
	for _, other in ipairs(npcs) do
		-- The one that talks to the character, when there is one for each faction
		local friendly = lib.Npc.friendlyToFaction(other)
		if friendly and friendly:find(FACTION_LETTER[faction] or "?", 1, true) then npc = other break end
	end
	local place, object, item = nil, Values(who[2])[1], Values(who[3])[1]
	if npc then
		place = PlaceOf(lib.Npc, npc)
		place.name = lib.Npc.name(npc)
	elseif object then
		place = PlaceOf(lib.Object, object)
		place.name = lib.Object.name(object)
	elseif item then
		-- An item: where it comes from, when it is only one place
		local drops, objects = Values(lib.Item.npcDrops(item)), Values(lib.Item.objectDrops(item))
		place = {}
		if #drops == 1 and #objects == 0 then
			place = PlaceOf(lib.Npc, drops[1])
			place.from = lib.Npc.name(drops[1])
		elseif #objects == 1 and #drops == 0 then
			place = PlaceOf(lib.Object, objects[1])
			place.from = lib.Object.name(objects[1])
		end
		place.item = true
		place.name = lib.Item.name(item)
	end
	return place
end

function AM.QuestObjective(id)
	local text = lib.Quest.objectivesText(id)
	if type(text) == "table" then text = table.concat(Values(text), "\n") end
	return text and text ~= "" and text or nil
end
