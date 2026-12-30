-- AltMaster: records the buffs of the logged-in character with the time each one has left, and
-- sorts them into world buffs, consumables, class buffs and others (Core/BuffData.lua).
-- c.buffs = { scanned = time, list = { { id=, name=, icon=, left = seconds (nil: no time limit), count= }, ... } }
-- "left" is the time left at "scanned". Buffs do not run out while a character is logged out, so
-- for the characters that are not logged in it is still the time they have.
local _, AM = ...

---------------------------------------------------------------------------
-- World buffs, in the order of their columns (Rest & Buffs tab)
---------------------------------------------------------------------------
-- Forever has its own versions of most of them (IDs 13xxxxx), besides the old ones.
-- A column can group buffs that belong together.
AM.WORLD_BUFFS = {
	{ key = "dragonslayer", label = "Rallying Cry of the Dragonslayer", icon = 134153, ids = { 1304452, 22888, 355363 } },
	{ key = "warchief", label = "Warchief's Blessing / Might of Stormwind", icon = 135759,
		ids = { 1304594, 16609, 355366, 1304678, 460939, 460940 } },
	{ key = "zandalar", label = "Spirit of Zandalar", icon = 132107, ids = { 24425, 355365 } },
	{ key = "songflower", label = "Songflower Serenade", icon = 135934, ids = { 1304690, 15366 } },
	{ key = "diremaul", label = "Dire Maul tribute (Fengus, Mol'dar, Slip'kik)", icon = 136109,
		ids = { 1304759, 22817, 1304753, 22818, 1304751, 22820 } },
	{ key = "darkmoon", label = "Sayge's Dark Fortune (Darkmoon Faire)", icon = 134334,
		ids = { 1304767, 1304769, 1304771, 1304772, 1304775, 1304778, 1304780, 1304782,
			23735, 23736, 23737, 23738, 23766, 23767, 23768, 23769 } },
	{ key = "blackfathom", label = "Boon of Blackfathom", icon = 236403, ids = { 430947, 431111 } },
	{ key = "silithyst", label = "Traces of Silithyst", icon = 136106, ids = { 29534, 1216566 } },
}

local WORLD = {} -- [spell ID] = key of its column
for _, def in ipairs(AM.WORLD_BUFFS) do
	for _, id in ipairs(def.ids) do WORLD[id] = def.key end
end

-- Kinds of buffs, in the order they are listed
AM.BUFF_KINDS = {
	{ key = "world", label = "World buffs" },
	{ key = "consumable", label = "Consumables" },
	{ key = "class", label = "Class buffs" },
	{ key = "other", label = "Other" },
}

local function Kind(id)
	if WORLD[id] then return "world" end
	if AM.CONSUMABLE_BUFFS[id] then return "consumable" end
	if AM.CLASS_BUFFS[id] then return "class" end
	return "other"
end

---------------------------------------------------------------------------
-- Reading what was recorded
---------------------------------------------------------------------------
local live = false -- the logged-in character's buffs were recorded since it logged in

-- The buffs the character has now: { { id=, name=, icon=, count=, left=, kind=, world = column key }, ... },
-- the ones with the most time first, those without a time limit last. nil: not recorded yet.
function AM.CharBuffs(c)
	local data = c.buffs
	if not data then return nil end
	local elapsed = (live and AM:IsCurrent(c)) and time() - data.scanned or 0
	local list = {}
	for _, b in ipairs(data.list) do
		local left = b.left and b.left - elapsed
		if not left or left > 0 then
			table.insert(list, { id = b.id, name = b.name, icon = b.icon, count = b.count, left = left,
				kind = Kind(b.id), world = WORLD[b.id] })
		end
	end
	table.sort(list, function(a, b)
		local la, lb = a.left or -1, b.left or -1
		if la ~= lb then return la > lb end
		if a.name ~= b.name then return a.name < b.name end
		return a.id < b.id
	end)
	return list
end

-- "1h 05m", "12m", "<1m"; "-" for a buff without a time limit
function AM.BuffTimeText(left)
	if not left then return "|cff808080-|r" end
	if left < 60 then return "|cffff3030<1m|r" end
	local color = left < 10 * 60 and "|cffff3030" or left < 30 * 60 and "|cffffd100" or "|cffffffff"
	return color .. AM.FormatDuration(left) .. "|r"
end

---------------------------------------------------------------------------
-- Recording
---------------------------------------------------------------------------
local function IsSecret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- Returns true when the game hides the buffs from addons for now (secret values, e.g. in some
-- fights): what was recorded before is kept
function AM:ScanBuffs()
	local c = self:GetChar()
	if not c then return end
	if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then return true end
	local now, list = GetTime(), {}
	for i = 1, 100 do
		local aura = C_UnitAuras.GetBuffDataByIndex("player", i)
		if IsSecret(aura) then return true end
		if not aura then break end
		if IsSecret(aura.spellId) or IsSecret(aura.name) or IsSecret(aura.icon) or IsSecret(aura.duration)
			or IsSecret(aura.expirationTime) or IsSecret(aura.applications) then return true end
		if aura.spellId and aura.name then
			local timed = (aura.duration or 0) > 0 and (aura.expirationTime or 0) > 0
			local left = timed and math.floor(aura.expirationTime - now + 0.5) or nil
			if not left or left > 0 then
				table.insert(list, { id = aura.spellId, name = aura.name, icon = aura.icon, left = left,
					count = (aura.applications or 0) > 1 and aura.applications or nil })
			end
		end
	end
	c.buffs = { scanned = time(), list = list }
	live = true
end

local function RefreshViews()
	AM:RefreshUI("rest")
	if AM.RefreshBuffWindows then AM:RefreshBuffWindows() end
end

local function ScanSoon(delay)
	AM:Debounce("buffs", delay, function()
		if AM:ScanBuffs() then
			ScanSoon(15) -- hidden for now: try again later
			return
		end
		RefreshViews()
	end)
end

-- Only the player's own buffs: in a raid UNIT_AURA fires all the time for everybody else
local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function()
	if AM.playerGUID and AM:GetChar() then ScanSoon(1) end
end)
watcher:RegisterUnitEvent("UNIT_AURA", "player")

AM:On("PLAYER_ENTERING_WORLD", function()
	if AM.playerGUID and AM:GetChar() then ScanSoon(1) end
end)

-- The time that passed since the last record is taken off now: from here on it stands still
AM:On("PLAYER_LOGOUT", function()
	local c = AM.playerGUID and AM:GetChar()
	if not (live and c and c.buffs) then return end
	local data, now = c.buffs, time()
	local elapsed = now - data.scanned
	for i = #data.list, 1, -1 do
		local b = data.list[i]
		if b.left then
			b.left = b.left - elapsed
			if b.left <= 0 then table.remove(data.list, i) end
		end
	end
	data.scanned = now
end)
