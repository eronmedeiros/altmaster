-- AltMaster: price of the next respec (class talents and Legacy Points)
-- The game only tells the price when the class trainer asks to confirm a respec
-- (CONFIRM_TALENT_WIPE). That price is recorded; until then, and after a respec is paid,
-- the price is an estimate based on what players report (Blizzard has not published it).
--   c.respec = { talents = entry, legacy = entry }
--   entry = { price = copper, at = when that price started, seen = when the trainer last showed it (nil: estimate),
--             atLeast = true when the real price may be higher }
local _, AM = ...

local GOLD = 10000
local WEEK = 7 * 86400

-- steps: price of each respec in a row, in gold. weekly: drops one step per week without a respec.
-- capped: the last step is the highest price (otherwise nobody has reported what comes next).
local RULES = {
	-- 1, 5 and 10 are reported for Forever, with a cap of 50; the steps between are Classic's
	talents = { steps = { 1, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50 }, weekly = true, capped = true },
	-- 10, 20 and 40 are reported; no known price drop
	legacy = { steps = { 10, 20, 40 } },
}

-- Type sent with CONFIRM_TALENT_WIPE: Enum.RespecType plus one, the number of the dialog's text
-- (CONFIRM_TALENT_WIPE_1 "unlearn all of your talents", _5 "unlearn all of your legacy perks")
local KINDS = { [1] = "talents", [5] = "legacy" }

-- Price after "weeks" weekly drops
local function Dropped(rule, price, weeks)
	for _ = 1, math.min(weeks, #rule.steps) do
		local lower
		for _, step in ipairs(rule.steps) do
			if step * GOLD < price then lower = step * GOLD end
		end
		if not lower then break end
		price = lower
	end
	return price
end

local function WeeksSince(rule, from, to)
	return rule.weekly and math.max(0, math.floor((to - from) / WEEK)) or 0
end

-- Next respec of a character: price in copper, whether it is an estimate, whether it may be
-- higher, and when the trainer last showed a price. nil when nothing is recorded yet.
function AM.RespecCost(c, kind)
	local rule = RULES[kind]
	local entry = c.respec and c.respec[kind]
	if not entry then
		if not c[kind] then return nil end
		return rule.steps[1] * GOLD, true, false, nil
	end
	local weeks = WeeksSince(rule, entry.at, time())
	local exact = entry.seen and WeeksSince(rule, entry.at, entry.seen) == weeks
	return Dropped(rule, entry.price, weeks), not exact, entry.atLeast or false, entry.seen
end

-- "1g", "~5g" (estimate), "~40g+" (estimate, may be higher); nil when unknown
function AM.RespecText(c, kind)
	local price, estimate, atLeast = AM.RespecCost(c, kind)
	if not price then return nil end
	return (estimate and "~" or "") .. AM.FormatGoldShort(price) .. (atLeast and "+" or "")
end

-- For the bottom line of the Talents and Legacy windows
function AM.RespecStatus(c, kind)
	local text = AM.RespecText(c, kind)
	if not text then return "" end
	local _, estimate = AM.RespecCost(c, kind)
	return "   ·   Next respec: |cffffffff" .. text .. "|r" .. (estimate and " |cff808080(estimate)|r" or "")
end

function AM.AddRespecTooltip(tooltip, c, kind)
	local text = AM.RespecText(c, kind)
	if not text then
		tooltip:AddLine("Not recorded yet: log in once with this character.", 0.7, 0.7, 0.7, true)
		return
	end
	local _, estimate, _, seen = AM.RespecCost(c, kind)
	tooltip:AddDoubleLine("Next respec", text, 1, 0.82, 0, 1, 1, 1)
	if seen then tooltip:AddDoubleLine("Price seen at the trainer", AM.FormatAgo(seen), 1, 0.82, 0, 1, 1, 1) end
	if estimate then
		tooltip:AddLine("Estimate from prices reported by players. Ask the class trainer for a respec to record the real price; you can cancel it.", 0.7, 0.7, 0.7, true)
	end
end

local function Changed()
	AM:RefreshUI("characters")
	if AM.TalentWindowRefresh then AM:TalentWindowRefresh() end
	if AM.LegacyWindowRefresh then AM:LegacyWindowRefresh() end
end

local function Save(c, kind, entry)
	c.respec = c.respec or {}
	c.respec[kind] = entry
	Changed()
end

-- The trainer's price always wins over the estimate
local quote -- last price shown: { kind=, price= }
AM:On("CONFIRM_TALENT_WIPE", function(_, cost, respecType)
	local kind = KINDS[respecType]
	quote = kind and type(cost) == "number" and { kind = kind, price = cost } or nil
	local c = AM:GetChar()
	if not quote or not c or not AM:ModuleEnabled("general") then return end
	local now = time()
	local entry = c.respec and c.respec[kind]
	if entry and AM.RespecCost(c, kind) == cost then
		-- As expected: keep the date the price started, so the weekly drops stay on time
		entry.seen, entry.atLeast = now, nil
		Changed()
	else
		Save(c, kind, { price = cost, at = now, seen = now })
	end
end)

-- Respec accepted: once its price leaves the character's money, the next one costs a step more
local paying
if ConfirmTalentWipe then
	hooksecurefunc("ConfirmTalentWipe", function()
		if quote and quote.price > 0 then
			paying = { kind = quote.kind, price = quote.price, money = GetMoney(), at = time() }
		end
		quote = nil
	end)
end

AM:On("PLAYER_MONEY", function()
	if not paying then return end
	local paid = paying
	if time() - paid.at > 15 then paying = nil; return end
	if paid.money - GetMoney() ~= paid.price then return end
	paying = nil
	local c = AM:GetChar()
	if not c or not AM:ModuleEnabled("general") then return end
	local rule, nextPrice = RULES[paid.kind], nil
	for _, step in ipairs(rule.steps) do
		if step * GOLD > paid.price then nextPrice = step * GOLD; break end
	end
	Save(c, paid.kind, { price = nextPrice or paid.price, at = time(), atLeast = (not nextPrice and not rule.capped) or nil })
end)
