-- AltMaster: sample gold history, to see the Gold tab with data. Development only: this file is
-- not in the published addon (.pkgmeta).
--   /amgolddemo        fills the 90 days before today for every character
--   /amgolddemo clear  removes the sample days, and only them
-- Days recorded for real are never touched; sample days are marked with demo = true.
local _, AM = ...

local DAYS = 90

local function Clear()
	for _, c in pairs(AltMasterDB.chars) do
		for key, day in pairs(c.gold and c.gold.days or {}) do
			if day.demo then c.gold.days[key] = nil end
		end
	end
end

local function Add(side, category, copper)
	copper = math.floor(copper)
	if copper > 0 then side[category] = (side[category] or 0) + copper end
end

local function Sum(side)
	local total = 0
	for _, copper in pairs(side) do total = total + copper end
	return total
end

local function Fill()
	Clear()
	local now = date("*t")
	local noon = time({ year = now.year, month = now.month, day = now.day, hour = 12 })
	local chars = AM:IterateChars()
	for _, c in ipairs(chars) do
		c.gold = c.gold or { last = c.money }
		c.gold.days = c.gold.days or {}
	end

	for n = 1, DAYS do
		local key = AM.GoldDayKey(noon - n * 86400)
		local free = {}
		for _, c in ipairs(chars) do
			if not c.gold.days[key] and math.random() < 0.7 then
				local base = 200 + (c.level or 1) ^ 2 * 30 -- about 10g a day at level 60
				local day = { inc = {}, out = {}, demo = true }
				Add(day.inc, "loot", base * (0.2 + math.random() * 0.6))
				Add(day.inc, "quests", base * math.random() * 0.5)
				Add(day.inc, "merchant", base * math.random() * 0.6)
				Add(day.out, "merchant", base * math.random() * 0.25)
				Add(day.out, "repairs", base * math.random() * 0.3)
				if math.random() < 0.35 then Add(day.inc, "auction", base * math.random() * 2.5) end
				if math.random() < 0.25 then Add(day.out, "auction", base * math.random() * 3) end
				if math.random() < 0.6 then Add(day.out, "flights", base * math.random() * 0.1) end
				if math.random() < 0.15 then Add(day.out, "training", base * math.random() * 2) end
				if math.random() < 0.04 then Add(day.out, "respec", base * 4) end
				if math.random() < 0.1 then Add(day.inc, "mail", base * math.random()) end
				if math.random() < 0.1 then Add(day.out, "mail", base * math.random()) end
				if math.random() < 0.06 then Add(day.inc, "trade", base * math.random()) end
				if math.random() < 0.06 then Add(day.out, "trade", base * math.random()) end
				if math.random() < 0.05 then Add(day.out, "guildbank", base * math.random()) end
				if math.random() < 0.05 then Add(day.out, "other", base * math.random() * 0.5) end
				c.gold.days[key] = day
				table.insert(free, { day = day, base = base })
			end
		end
		-- Now and then one character sends gold to another: the same amount on both sides
		if #free >= 2 and math.random() < 0.25 then
			local from = table.remove(free, math.random(#free))
			local to = free[math.random(#free)]
			local amount = math.floor(math.min(from.base, to.base) * (0.5 + math.random()))
			Add(from.day.out, "alts", amount)
			Add(to.day.inc, "alts", amount)
		end
	end

	-- Balances, from today's money back
	for _, c in ipairs(chars) do
		local balance = c.money or 0
		for n = 0, DAYS do
			local day = c.gold.days[AM.GoldDayKey(noon - n * 86400)]
			if day then
				if day.demo then day.bal = balance end
				balance = (day.bal or balance) - Sum(day.inc) + Sum(day.out)
				if balance < 0 then
					-- More earned than the character has now: it was spent the same day
					if day.demo then Add(day.out, "merchant", -balance) end
					balance = 0
				end
			end
		end
	end
	return #chars
end

-- Days recorded with the first (never published) categories: move them to the closest new ones
local RENAMED = { trainer = "training", players = "mail" }
AM:On("PLAYER_LOGIN", function()
	for _, c in pairs(AltMasterDB.chars) do
		for _, day in pairs(c.gold and c.gold.days or {}) do
			for _, side in ipairs({ day.inc, day.out }) do
				for old, new in pairs(RENAMED) do
					if side[old] then side[new], side[old] = (side[new] or 0) + side[old], nil end
				end
			end
		end
	end
end)

SLASH_ALTMASTERGOLDDEMO1 = "/amgolddemo"
SlashCmdList.ALTMASTERGOLDDEMO = function(msg)
	if (msg or ""):lower():match("clear") then
		Clear()
		AM.Print("Sample gold history removed.")
		AM:RefreshUI("gold")
	else
		AM.Print(string.format("Sample gold history created: %d days for %d characters. /amgolddemo clear removes it.", DAYS, Fill()))
		AM:ShowPanel("gold")
		AM:RefreshUI("gold")
	end
end
