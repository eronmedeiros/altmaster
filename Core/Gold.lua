-- AltMaster: gold history. Every change of the character's money is added to the day it
-- happened, split by where the gold came from or went to:
--   c.gold = { last = money at the last change recorded,
--              days = { ["2026-12-28"] = { inc = { [category] = copper }, out = { ... }, bal = money at the end } } }
-- Weeks and months are sums of days. This is the Gold module.
-- The game does not say why the money changed: the category comes from the window that is open
-- (merchant, auction house, mailbox...) and from the letters taken and sent.
local _, AM = ...

-- transfer: gold moved between the player's own characters; counts as earned and spent unless the
-- option goldTransfers is off. untracked: changed while AltMaster was not recording; never counts.
AM.GOLD_CATEGORIES = {
	{ key = "loot", label = "Loot" },
	{ key = "quests", label = "Quests" },
	{ key = "merchant", label = "Merchants" },
	{ key = "repairs", label = "Repairs" },
	{ key = "auction", label = "Auction house" },
	{ key = "training", label = "Training" },
	{ key = "respec", label = "Respecs" },
	{ key = "flights", label = "Flights" },
	{ key = "mail", label = "Mail" },
	{ key = "trade", label = "Trades" },
	{ key = "guildbank", label = "Guild bank" },
	{ key = "other", label = "Other" },
	{ key = "alts", label = "Between your characters", transfer = true },
	{ key = "untracked", label = "Not tracked", untracked = true },
}

---------------------------------------------------------------------------
-- Recording
---------------------------------------------------------------------------
function AM.GoldDayKey(timestamp)
	return date("%Y-%m-%d", timestamp)
end

local function AddTo(c, category, diff)
	local key = AM.GoldDayKey(time())
	local day = c.gold.days[key]
	if not day then
		day = { inc = {}, out = {} }
		c.gold.days[key] = day
	end
	local side = diff > 0 and day.inc or day.out
	side[category] = (side[category] or 0) + math.abs(diff)
	day.bal = GetMoney()
end

-- Window open now, or closed a moment ago (flights and trades charge after closing theirs)
local GRACE = 2
local context, closedAt
local function Context()
	if context and closedAt and GetTime() - closedAt > GRACE then context = nil end
	return context
end

-- Changes whose reason is already known (a letter taken, a mail sent...), waiting for the money
local EXPIRES = 15
local expected = {} -- { sign = 1|-1, amount = copper, category =, at =, tag =, expires = seconds }

local function Expect(sign, amount, category, tag, expires)
	if amount <= 0 then return end
	local now = GetTime()
	for _, e in ipairs(expected) do
		-- The same letter clicked twice
		if tag and e.tag == tag and e.amount == amount and now - e.at < e.expires then return end
	end
	table.insert(expected, { sign = sign, amount = amount, category = category, at = now, tag = tag,
		expires = expires or EXPIRES })
end

local function TakeExpected(sign, left)
	local now = GetTime()
	for i = #expected, 1, -1 do
		if now - expected[i].at > expected[i].expires then table.remove(expected, i) end
	end
	-- The exact amount first, then whatever fits (several letters in one change)
	for i, e in ipairs(expected) do
		if e.sign == sign and e.amount == left then return table.remove(expected, i) end
	end
	for i, e in ipairs(expected) do
		if e.sign == sign and e.amount <= left then return table.remove(expected, i) end
	end
end

local ready = false -- false until the money is reliable after login, and while logging out

local function Recording()
	return ready and AM.playerGUID and AM:GetChar()
end

-- Difference since the last recorded money; nil when this is the first time
local function Difference(c)
	local money = GetMoney()
	c.gold = c.gold or {}
	c.gold.days = c.gold.days or {}
	local last = c.gold.last
	c.gold.last = money
	return last and money - last or nil
end

-- What changed while AltMaster was not recording (addon disabled)
function AM:SyncGold()
	if not Recording() then return end
	local c = self:GetChar()
	local diff = Difference(c)
	if diff and diff ~= 0 then AddTo(c, "untracked", diff) end
	self:RefreshUI("gold")
end

AM:On("PLAYER_LOGIN", function()
	C_Timer.After(3, function()
		ready = true
		AM:SyncGold()
	end)
end)
AM:On("PLAYER_LOGOUT", function() ready = false end) -- the client reports 0 while logging out

local lastLoot -- { day = its record, amount =, at = }

-- Cost of repairing everything, kept in case the game already reports 0 when the button is clicked
local repairCost = 0
local function UpdateRepairCost()
	if context == "merchant" and GetRepairAllCost then repairCost = GetRepairAllCost() or 0 end
end

AM:On("PLAYER_MONEY", function()
	if not Recording() then return end
	local c = AM:GetChar()
	local diff = Difference(c)
	if not diff or diff == 0 then return end
	local sign, left = diff > 0 and 1 or -1, math.abs(diff)
	while left > 0 do
		local e = TakeExpected(sign, left)
		if not e then break end
		AddTo(c, e.category, sign * e.amount)
		left = left - e.amount
	end
	if left > 0 then
		local category = Context()
		if category == "merchant" and sign < 0 and InRepairMode and InRepairMode() then
			category = "repairs" -- one item, clicked with the repair cursor
		end
		-- With no window open, gold gained is loot (or a quest reward: see QUEST_TURNED_IN)
		category = category or (sign > 0 and "loot" or "other")
		AddTo(c, category, sign * left)
		if category == "loot" then
			lastLoot = { day = c.gold.days[AM.GoldDayKey(time())], amount = left, at = GetTime() }
		end
	end
	UpdateRepairCost()
	AM:Debounce("goldRefresh", 0.3, function() AM:RefreshUI("gold") end)
end)

---------------------------------------------------------------------------
-- Which window is open
---------------------------------------------------------------------------
local function Opened(category)
	return function() context, closedAt = category, nil end
end
local function Closed(category)
	return function() if context == category and not closedAt then closedAt = GetTime() end end
end

for _, w in ipairs({
	{ "MERCHANT_SHOW", "MERCHANT_CLOSED", "merchant" },
	{ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "auction" },
	{ "TRAINER_SHOW", "TRAINER_CLOSED", "training" },
	{ "TAXIMAP_OPENED", "TAXIMAP_CLOSED", "flights" },
	{ "MAIL_SHOW", "MAIL_CLOSED", "mail" },
	{ "TRADE_SHOW", "TRADE_CLOSED", "trade" },
	{ "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED", "guildbank" },
}) do
	AM:On(w[1], Opened(w[3]))
	AM:On(w[2], Closed(w[3]))
end

-- Modern clients may report the windows through the interaction manager instead
local INTERACTIONS = {}
for name, category in pairs({ Merchant = "merchant", Auctioneer = "auction", Trainer = "training", TaxiNode = "flights",
	MailInfo = "mail", TradePartner = "trade", GuildBanker = "guildbank" }) do
	local kind = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType[name]
	if kind then INTERACTIONS[kind] = category end
end
AM:On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, kind)
	if INTERACTIONS[kind] then Opened(INTERACTIONS[kind])() end
end)
AM:On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, kind)
	if INTERACTIONS[kind] then Closed(INTERACTIONS[kind])() end
end)

---------------------------------------------------------------------------
-- Quests, repairs, letters, respecs and the account bank
---------------------------------------------------------------------------
local function Hook(name, fn)
	if _G[name] then hooksecurefunc(name, fn) end
end

-- The money of a quest can arrive before or after this event
AM:On("QUEST_TURNED_IN", function(_, _, _, money)
	if not Recording() or not money or money <= 0 then return end
	local loot = lastLoot
	if loot and GetTime() - loot.at <= 3 and loot.amount >= money then
		-- Already recorded as loot: move it
		local inc = loot.day.inc
		inc.loot = inc.loot > money and inc.loot - money or nil
		inc.quests = (inc.quests or 0) + money
		lastLoot = nil
		AM:RefreshUI("gold")
	else
		Expect(1, money, "quests", nil, 5)
	end
end)

AM:On("MERCHANT_SHOW", UpdateRepairCost)
Hook("RepairAllItems", function(guildFunds)
	if guildFunds then return end
	local cost = GetRepairAllCost and GetRepairAllCost() or 0
	Expect(-1, cost > 0 and cost or repairCost, "repairs", "repair")
end)

-- Start of an auction house subject ("Outbid on %s" -> "Outbid on ")
local function IsAuctionSubject(subject)
	for _, name in ipairs({ "AUCTION_SOLD_MAIL_SUBJECT", "AUCTION_OUTBID_MAIL_SUBJECT", "AUCTION_REMOVED_MAIL_SUBJECT",
		"AUCTION_EXPIRED_MAIL_SUBJECT", "AUCTION_WON_MAIL_SUBJECT" }) do
		local format = _G[name]
		local start = type(format) == "string" and format:match("^(.-)%%s")
		if start and start ~= "" and subject and subject:sub(1, #start) == start then return true end
	end
	return false
end

local function LetterCategory(index, sender, subject)
	if GetInboxInvoiceInfo and GetInboxInvoiceInfo(index) then return "auction" end
	if AM:FindChar(sender) then return "alts" end
	return IsAuctionSubject(subject) and "auction" or "mail"
end

local function LetterTaken(takesMoney, paysCOD)
	return function(index)
		if not index then return end
		local _, _, sender, subject, money, cod = GetInboxHeaderInfo(index)
		local category = LetterCategory(index, sender, subject)
		if takesMoney then Expect(1, money or 0, category, "letter" .. index) end
		if paysCOD then Expect(-1, cod or 0, category, "cod" .. index) end
	end
end
Hook("TakeInboxMoney", LetterTaken(true, false))
Hook("TakeInboxItem", LetterTaken(false, true))
Hook("AutoLootMailItem", LetterTaken(true, true))

-- Gold sent: the postage is not part of it and stays in the mailbox's category
local sending = 0
Hook("SetSendMailMoney", function(copper) sending = tonumber(copper) or 0 end)
Hook("SendMail", function(recipient)
	Expect(-1, sending, AM:FindChar(recipient) and "alts" or "mail", "send")
	sending = 0
end)
AM:On("MAIL_FAILED", function()
	for i = #expected, 1, -1 do
		if expected[i].tag == "send" then table.remove(expected, i) end
	end
end)

-- The trainer's respec has no window of its own
local respecCost
AM:On("CONFIRM_TALENT_WIPE", function(_, cost) respecCost = tonumber(cost) end)
Hook("ConfirmTalentWipe", function()
	if respecCost then Expect(-1, respecCost, "respec", "respec") end
	respecCost = nil
end)

-- Gold in the account bank still belongs to the player's characters
if C_Bank and C_Bank.DepositMoney and C_Bank.WithdrawMoney then
	hooksecurefunc(C_Bank, "DepositMoney", function(_, amount) Expect(-1, tonumber(amount) or 0, "alts") end)
	hooksecurefunc(C_Bank, "WithdrawMoney", function(_, amount) Expect(1, tonumber(amount) or 0, "alts") end)
end

---------------------------------------------------------------------------
-- Periods: a day, a week (Monday to Sunday) or a month, in the computer's time
---------------------------------------------------------------------------
local DAY = 86400

-- offset: 0 = the current one, -1 = the one before... Returns { first=, last= (day keys), label= }
function AM.GoldPeriod(kind, offset)
	local now = date("*t")
	-- Noon: adding whole days never lands on another date when the clocks change
	local noon = time({ year = now.year, month = now.month, day = now.day, hour = 12 })
	local first, last, label
	if kind == "month" then
		local months = now.year * 12 + (now.month - 1) + offset
		local function FirstOf(n) return time({ year = math.floor(n / 12), month = n % 12 + 1, day = 1, hour = 12 }) end
		first, last = FirstOf(months), FirstOf(months + 1) - DAY
		label = date("%B %Y", first)
	elseif kind == "week" then
		first = noon - ((now.wday + 5) % 7) * DAY + offset * 7 * DAY
		last = first + 6 * DAY
		label = date("%b %d", first) .. " - " .. date("%b %d, %Y", last)
	else
		first = noon + offset * DAY
		last = first
		label = date("%a, %b %d, %Y", first)
	end
	return { first = AM.GoldDayKey(first), last = AM.GoldDayKey(last), label = label }
end

-- Whether gold moved between the player's characters is part of earned and spent (option)
function AM.GoldTransfersCount()
	return AltMasterDB.settings.goldTransfers ~= false
end

-- Totals of some characters in a period: { inc=, out= (by category), earned=, spent=, net=,
-- transfers=, untracked=, any= }. How much the money changed = net + untracked, plus transfers
-- when they are not counted in earned and spent.
function AM.GoldTotals(chars, period)
	return AM.GoldTotalsList(chars, { period })[1]
end

local function AddDay(t, day)
	t.any = true
	for category, copper in pairs(day.inc) do t.inc[category] = (t.inc[category] or 0) + copper end
	for category, copper in pairs(day.out) do t.out[category] = (t.out[category] or 0) + copper end
end

local function SumTotals(t)
	local countTransfers = AM.GoldTransfersCount()
	for _, def in ipairs(AM.GOLD_CATEGORIES) do
		local inc, out = t.inc[def.key] or 0, t.out[def.key] or 0
		if def.transfer then
			t.transfers = t.transfers + inc - out
		end
		if def.untracked then
			t.untracked = t.untracked + inc - out
		elseif not def.transfer or countTransfers then
			t.earned, t.spent = t.earned + inc, t.spent + out
		end
	end
	t.net = t.earned - t.spent
end

-- The totals of each period. periods: oldest first, not overlapping. Reads the history only once,
-- however many periods there are (the chart has up to 90).
function AM.GoldTotalsList(chars, periods)
	local list = {}
	for i = 1, #periods do
		list[i] = { inc = {}, out = {}, earned = 0, spent = 0, transfers = 0, untracked = 0 }
	end
	for _, c in ipairs(chars) do
		for key, day in pairs(c.gold and c.gold.days or {}) do
			-- The first period that ends on this day or later
			local low, high = 1, #periods + 1
			while low < high do
				local middle = math.floor((low + high) / 2)
				if periods[middle].last < key then low = middle + 1 else high = middle end
			end
			if periods[low] and key >= periods[low].first then AddDay(list[low], day) end
		end
	end
	for _, t in ipairs(list) do SumTotals(t) end
	return list
end

-- Money at the end of a period; nil when nothing was recorded up to then
function AM.GoldBalance(c, period)
	if period.last >= AM.GoldDayKey(time()) then return c.gold and c.gold.last or c.money end
	local best
	for key in pairs(c.gold and c.gold.days or {}) do
		if key <= period.last and (not best or key > best) then best = key end
	end
	return best and c.gold.days[best].bal
end

---------------------------------------------------------------------------
-- Reset
---------------------------------------------------------------------------
-- Erases the history of one character. Its money is kept, so recording goes on from there.
function AM:ResetGoldHistory(guid)
	local c = self:GetChar(guid)
	if not c or not c.gold then return end
	c.gold = { last = c.gold.last, days = {} }
	self:RefreshUI("gold")
end

StaticPopupDialogs["ALTMASTER_RESET_GOLD"] = {
	text = "Erase the ENTIRE gold history of %s?\n\n|cffff2020Everything recorded so far will be completely erased:|r every day, week and month of gold earned, spent and transferred.\n\nThis cannot be undone. The gold the character owns is not affected.",
	showAlert = true,
	button1 = YES,
	button2 = NO,
	OnAccept = function(_, guid) AM:ResetGoldHistory(guid) end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

function AM:ConfirmGoldReset(char)
	local dialog = StaticPopup_Show("ALTMASTER_RESET_GOLD", AM.ColoredName(char))
	if dialog then dialog.data = char.guid end
end
