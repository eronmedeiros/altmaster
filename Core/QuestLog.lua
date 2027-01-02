-- AltMaster: quests each character completed and has in its quest log:
--   c.quests = { scanned = time, done = "2,5,11...", log = { [questID] = 1 (in progress) or 2 (ready to turn in) } }
-- Part of the Quests module. Recorded all the time, also without Questie, which only the Quests tab
-- needs (Core/QuestData.lua). The completed quests are one text: a table would have a line for each
-- of them in the saved file.
local _, AM = ...

local function Ready() return AM.playerGUID and AM:GetChar() end

local function ScanCompleted(quests)
	if not (C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs) then return end
	local ids = C_QuestLog.GetAllCompletedQuestIDs()
	-- An empty list when some were recorded before: the game did not send them yet
	if not ids or (#ids == 0 and (quests.done or "") ~= "") then return end
	table.sort(ids)
	quests.done = table.concat(ids, ",")
	quests.scanned = time()
end

local function ScanLog(quests)
	if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo) then return end
	local log = {}
	for i = 1, C_QuestLog.GetNumQuestLogEntries() do
		local info = C_QuestLog.GetInfo(i)
		if info and not info.isHeader and not info.isHidden and info.questID then
			local complete = C_QuestLog.IsComplete and C_QuestLog.IsComplete(info.questID)
			log[info.questID] = complete and 2 or 1
		end
	end
	quests.log = log
end

function AM:ScanQuests()
	if not Ready() then return end
	local c = self:GetChar()
	c.quests = c.quests or {}
	ScanCompleted(c.quests)
	ScanLog(c.quests)
end

local function Schedule(delay)
	if not Ready() then return end
	AM:Debounce("quests", delay, function()
		AM:ScanQuests()
		AM:RefreshUI("quests")
		if AM.QuestWindowRefresh then AM:QuestWindowRefresh() end
	end)
end

AM:On("PLAYER_LOGIN", function() C_Timer.After(4, function() Schedule(0) end) end)
-- The game marks a quest as completed a moment after QUEST_TURNED_IN
for _, ev in ipairs({ "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED" }) do
	AM:On(ev, function() Schedule(1) end)
end
-- Objectives done: sent often, so it waits longer
AM:On("QUEST_LOG_UPDATE", function() Schedule(2) end)

-- [questID] = true for the quests the character completed; nil when they were never recorded
local parsed = setmetatable({}, { __mode = "k" })
function AM.CompletedQuests(c)
	local text = c.quests and c.quests.done
	if not text then return nil end
	local cached = parsed[c]
	if not cached or cached.text ~= text then
		cached = { text = text, set = {} }
		for id in text:gmatch("%d+") do cached.set[tonumber(id)] = true end
		parsed[c] = cached
	end
	return cached.set
end
