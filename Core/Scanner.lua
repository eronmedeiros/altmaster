-- AltMaster: collects data from the logged-in character
local _, AM = ...

local C_Container = C_Container
local S = AM.SKILL

---------------------------------------------------------------------------
-- Basic info, XP and rested XP
---------------------------------------------------------------------------
local function GetPlayerFullName()
	-- On Forever, UnitName("player") may return a first and a last name
	local first, last = UnitName("player")
	if last and last ~= "" and last ~= GetRealmName() then
		return first .. " " .. last
	end
	return first
end

function AM:ScanBasics()
	local c = self:GetChar()
	if not c then return end
	local _, classFile = UnitClass("player")
	local _, raceFile, raceID = UnitRace("player")
	c.guid = self.playerGUID
	c.name = GetPlayerFullName()
	c.realm = GetRealmName()
	c.class = classFile
	c.className = UnitClass("player")
	c.race = UnitRace("player")
	c.raceFile = raceFile
	c.raceID = raceID
	c.sex = UnitSex("player")
	c.faction = UnitFactionGroup("player")
	c.level = UnitLevel("player")
	c.guild, c.guildRank = GetGuildInfo("player")
	c.lastSeen = time()
	c.money = GetMoney()
	c.zone = GetRealZoneText()
	c.subZone = GetSubZoneText()
	self:ScanHome()
	AltMasterDB.maxLevel = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or AltMasterDB.maxLevel or 60
end

-- Where the Hearthstone takes the character (the name of the place, as the game shows it). The game
-- does not tell the zone: bound = true when it was just set, so it is the one the character is in.
function AM:ScanHome(bound)
	local c = self:GetChar()
	local home = GetBindLocation and GetBindLocation()
	if not (c and home and home ~= "") then return end
	if bound then c.homeZone = GetRealZoneText() elseif home ~= c.home then c.homeZone = nil end
	c.home = home
end

function AM:ScanXP()
	local c = self:GetChar()
	if not c then return end
	-- While logging out (or loading) the client reports 0 for XP: never store that
	local xpMax = UnitXPMax("player")
	if not xpMax or xpMax <= 0 then return end
	c.level = UnitLevel("player")
	c.xp = UnitXP("player")
	c.xpMax = xpMax
	c.restXP = GetXPExhaustion() or 0
	c.isResting = IsResting() and true or false
	c.xpDisabled = IsXPUserDisabled() or false
	c.xpScanned = time()   -- rested XP is projected from this moment
	c.lastSeen = time()
end

---------------------------------------------------------------------------
-- Position on the world map (Integrations/WorldMap.lua shows it for the other characters)
---------------------------------------------------------------------------
-- Saves the zone map position and the matching world position, so the character
-- can also be placed on the continent map. Inside instances, or while loading, the
-- client gives no position: the last known one is kept.
function AM:ScanPosition()
	local c = self:GetChar()
	if not c or not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
	local mapID = C_Map.GetBestMapForUnit("player")
	if not mapID then return end
	local pos = C_Map.GetPlayerMapPosition(mapID, "player")
	if not pos then return end
	local x, y = pos:GetXY()
	if not x or (x == 0 and y == 0) then return end
	local p = c.mapPos or {}
	p.mapID, p.x, p.y, p.time = mapID, x, y, time()
	p.continentID, p.worldX, p.worldY = nil, nil, nil
	if C_Map.GetWorldPosFromMapPos then
		local ok, continentID, worldPos = pcall(C_Map.GetWorldPosFromMapPos, mapID, pos)
		if ok and continentID and worldPos then
			p.continentID = continentID
			p.worldX, p.worldY = worldPos:GetXY()
		end
	end
	c.mapPos = p
end

---------------------------------------------------------------------------
-- Professions (skill levels)
---------------------------------------------------------------------------
local function NormalizeSkillLine(skillLine, name)
	if skillLine and skillLine > 0 then return skillLine end
	return (name and AM.PROFESSION_NAMES[name]) or name
end

-- Spells of a profession in the spell book (shown in the Overview of the profession window), and
-- whether the game has a profession window for it: its tabs ask this of the first spell.
-- Returns nil while the spell book is not ready.
local function ReadProfessionSpells(count, offset)
	local spells = {}
	for i = 1, count or 0 do
		local info = C_SpellBook.GetSpellBookItemInfo(offset + i, Enum.SpellBookSpellBank.Player)
		if not info or not info.spellID then return nil end
		table.insert(spells, info.spellID)
	end
	if #spells == 0 then return nil end
	return spells, C_TradeSkillUI.CanTradeSkillShowCraftingUI(spells[1]) and true or false
end

-- Whether a saved profession has a profession window (not known yet = yes)
function AM.HasProfessionWindow(prof)
	return prof ~= nil and (prof.window ~= false or prof.recipes ~= nil)
end

function AM:ScanProfessions()
	local c = self:GetChar()
	if not c then return end
	local old = c.profs or {}
	local new = {}

	local function Add(key, name, icon, rank, maxRank, kind, slot, numSpells, spellOffset)
		if not key or not name then return end
		local p = old[key] or {}   -- keep previously scanned recipes
		p.skillLine = key
		p.name = name
		p.icon = icon
		p.rank = rank
		p.maxRank = maxRank
		p.kind = kind
		p.slot = slot -- order of the game's tabs
		p.gathering = nil -- saved before 2.3.0
		local ok, spells, window = pcall(ReadProfessionSpells, numSpells, spellOffset)
		if ok and spells then p.spells, p.window = spells, window end
		new[key] = p
	end

	-- GetProfessions returns one index per slot (nil for an empty slot), primaries first
	local list = { GetProfessions() }
	for i = 1, select("#", GetProfessions()) do
		local index = list[i]
		if index then
			local name, icon, rank, maxRank, numSpells, spellOffset, skillLine = GetProfessionInfo(index)
			local key = NormalizeSkillLine(skillLine, name)
			local kind = (i <= 2) and "primary" or "secondary"
			if key == S.COOKING or key == S.FIRST_AID or key == S.FISHING then
				kind = "secondary"
			end
			Add(key, name, icon, rank, maxRank, kind, i, numSpells, spellOffset)
		end
	end

	c.profs = new
	self:InvalidateRecipeIndex()
end

---------------------------------------------------------------------------
-- Recipes (read while the profession window is open)
---------------------------------------------------------------------------
local DIFFICULTY = { optimal = 1, medium = 2, easy = 3, trivial = 4 }

-- Accepts both the old string format ("optimal") and the numeric enum (0 = orange ... 3 = grey)
local function Difficulty(info)
	local d = info.relativeDifficulty
	if type(d) == "number" then return d + 1 end
	return DIFFICULTY[info.difficulty or ""]
end

-- Reagents and output of a recipe. This is static game data, so it also works for
-- recipes recorded on other characters. Returns nil if the client has no data.
function AM.ReadSchematic(recipeID)
	if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) then return nil end
	local ok, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
	if not ok or type(schematic) ~= "table" then return nil end
	local reagents = {}
	for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
		local first = slot.reagents and slot.reagents[1]
		if first and first.itemID then
			table.insert(reagents, { id = first.itemID, n = slot.quantityRequired or 1 })
		end
	end
	return {
		reagents = reagents,
		madeMin = schematic.quantityMin,
		madeMax = schematic.quantityMax,
		outputItemID = schematic.outputItemID,
	}
end

local function FindProfession(c, professionID, professionName)
	if not c.profs then return nil end
	if professionID and c.profs[professionID] then return c.profs[professionID] end
	for _, p in pairs(c.profs) do
		if p.name == professionName then return p end
	end
end

function AM:ScanRecipes()
	local c = self:GetChar()
	if not c or not C_TradeSkillUI then return end
	if C_TradeSkillUI.IsTradeSkillLinked and C_TradeSkillUI.IsTradeSkillLinked() then return end
	if C_TradeSkillUI.IsTradeSkillGuild and C_TradeSkillUI.IsTradeSkillGuild() then return end
	if C_TradeSkillUI.IsNPCCrafting and C_TradeSkillUI.IsNPCCrafting() then return end
	if C_TradeSkillUI.IsTradeSkillReady and not C_TradeSkillUI.IsTradeSkillReady() then return end

	local base = C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
	local professionID = base and base.professionID
	local professionName = base and base.professionName
	if (not professionName or professionName == "") and C_TradeSkillUI.GetTradeSkillLine then
		local _, name = C_TradeSkillUI.GetTradeSkillLine()
		professionName = name
	end
	if not professionID and not professionName then return end

	self:ScanProfessions()
	local prof = FindProfession(c, professionID, professionName)
	if not prof then return end

	local recipeIDs = C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetAllRecipeIDs()
	if not recipeIDs or #recipeIDs == 0 then return end

	local categoryNames = {}
	local function CategoryName(categoryID)
		if not categoryID then return OTHER or "Other" end
		if categoryNames[categoryID] == nil then
			local info = C_TradeSkillUI.GetCategoryInfo and C_TradeSkillUI.GetCategoryInfo(categoryID)
			categoryNames[categoryID] = (info and info.name) or (OTHER or "Other")
		end
		return categoryNames[categoryID]
	end

	-- Category tree (id -> name, parent, display order), like the game's recipe list
	local categories = {}
	local function AddCategory(categoryID)
		if not categoryID or categories[categoryID] or not C_TradeSkillUI.GetCategoryInfo then return end
		local ci = C_TradeSkillUI.GetCategoryInfo(categoryID)
		if not ci then return end
		categories[categoryID] = { name = ci.name, parent = ci.parentCategoryID, order = ci.uiOrder or 0 }
		AddCategory(ci.parentCategoryID)
	end

	local function Description(recipeID)
		if not C_TradeSkillUI.GetRecipeDescription then return nil end
		local ok, text = pcall(C_TradeSkillUI.GetRecipeDescription, recipeID, {})
		return ok and text ~= "" and text or nil
	end

	local recipes = {}
	for _, recipeID in ipairs(recipeIDs) do
		local info = C_TradeSkillUI.GetRecipeInfo(recipeID)
		if info and info.learned then
			local itemLink
			if C_TradeSkillUI.GetRecipeItemLink then
				local ok, link = pcall(C_TradeSkillUI.GetRecipeItemLink, recipeID)
				if ok then itemLink = link end
			end
			local schematic = AM.ReadSchematic(recipeID)
			AddCategory(info.categoryID)
			table.insert(recipes, {
				id = recipeID,
				categoryID = info.categoryID,
				maxTrivialLevel = info.maxTrivialLevel,
				itemLevel = info.itemLevel,
				canSkillUp = info.canSkillUp,
				description = Description(recipeID),
				reagents = schematic and schematic.reagents,
				madeMin = schematic and schematic.madeMin,
				madeMax = schematic and schematic.madeMax,
				skillUps = info.numSkillUps,
				name = info.name,
				icon = info.icon,
				category = CategoryName(info.categoryID),
				difficulty = Difficulty(info),
				itemLink = itemLink,
				itemID = (itemLink and tonumber(itemLink:match("item:(%d+)"))) or (schematic and schematic.outputItemID) or nil,
			})
		end
	end

	table.sort(recipes, function(a, b)
		if a.category ~= b.category then return (a.category or "") < (b.category or "") end
		return (a.name or "") < (b.name or "")
	end)

	prof.recipes = recipes
	prof.categories = categories
	prof.recipesScanned = time()

	self:InvalidateRecipeIndex()
	self:RefreshUI()
end

---------------------------------------------------------------------------
-- Inventory: bags, bank and equipped items
---------------------------------------------------------------------------
local function ContainerSlots(bag)
	local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
	return ok and n or 0
end

-- Name and icon of a container
local function ContainerInfo(bag)
	if bag == 0 then
		return BACKPACK_TOOLTIP or "Backpack", "Interface\\Buttons\\Button-Backpack-Up"
	elseif bag == (BANK_CONTAINER or -1) then
		return BANK or "Bank", "Interface\\Icons\\INV_Misc_Bag_10_Blue"
	elseif bag == (KEYRING_CONTAINER or -2) then
		return KEYRING or "Keyring", "Interface\\Icons\\INV_Misc_Key_14"
	end
	local name = C_Container.GetBagName and C_Container.GetBagName(bag)
	local icon
	if C_Container.ContainerIDToInventoryID then
		local ok, invID = pcall(C_Container.ContainerIDToInventoryID, bag)
		if ok and invID then icon = GetInventoryItemTexture("player", invID) end
	end
	return name or ("Bag " .. bag), icon
end

-- Adds an item to a list grouped by item link
local function AddItem(byLink, list, info)
	local entry = byLink[info.hyperlink]
	if not entry then
		entry = { link = info.hyperlink, id = info.itemID, icon = info.iconFileID, q = info.quality, n = 0 }
		byLink[info.hyperlink] = entry
		table.insert(list, entry)
	end
	entry.n = entry.n + (info.stackCount or 1)
end

-- Items of the given containers: all together (grouped by item link) and per container
--   list      = { { link=, id=, icon=, q=, n= }, ... }
--   byBag     = { { bag=, name=, icon=, slots=, free=, items = { ... } }, ... }
local function ScanContainers(bags)
	local byLink, list, byBag = {}, {}, {}
	local total, free = 0, 0
	local seen = {}
	for _, bag in ipairs(bags) do
		if not seen[bag] then
			seen[bag] = true
			local slots = ContainerSlots(bag)
			if slots > 0 then
				local name, icon = ContainerInfo(bag)
				local container = { bag = bag, name = name, icon = icon, slots = slots, free = 0, items = {} }
				local bagByLink = {}
				total = total + slots
				for slot = 1, slots do
					local info = C_Container.GetContainerItemInfo(bag, slot)
					if info and info.hyperlink then
						AddItem(byLink, list, info)
						AddItem(bagByLink, container.items, info)
					else
						free = free + 1
						container.free = container.free + 1
					end
				end
				table.insert(byBag, container)
			end
		end
	end
	return list, total, free, byBag
end

local function BagIDs()
	local bags = {}
	for bag = 0, NUM_BAG_SLOTS or 4 do table.insert(bags, bag) end
	if Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag then
		table.insert(bags, Enum.BagIndex.ReagentBag)
	end
	if HasKeyRing and HasKeyRing() then
		table.insert(bags, KEYRING_CONTAINER or -2)
	end
	return bags
end

local function BankIDs()
	local bags = { BANK_CONTAINER or -1 }
	local first = (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) + 1
	for i = 0, (NUM_BANKBAGSLOTS or 7) - 1 do
		table.insert(bags, first + i)
	end
	-- Tabbed character bank (modern clients), if present
	local bi = Enum and Enum.BagIndex
	if bi and bi.CharacterBankTab_1 then
		for i = 1, 6 do
			local id = bi["CharacterBankTab_" .. i]
			if id then table.insert(bags, id) end
		end
	end
	if REAGENTBANK_CONTAINER and IsReagentBankUnlocked and IsReagentBankUnlocked() then
		table.insert(bags, REAGENTBANK_CONTAINER)
	end
	return bags
end

function AM:ScanBags()
	local c = self:GetChar()
	if not c or not C_Container then return end
	local list, total, free, byBag = ScanContainers(BagIDs())
	c.bags = list
	c.bagsByBag = byBag
	c.bagSlots, c.bagFree = total, free
	c.money = GetMoney()
	self:InvalidateItemIndex()
	self:RefreshUI("inventory")
end

function AM:ScanBank()
	local c = self:GetChar()
	if not c or not C_Container or not self.bankOpen then return end
	local list, total, free, byBag = ScanContainers(BankIDs())
	c.bank = list
	c.bankByBag = byBag
	c.bankSlots, c.bankFree = total, free
	c.bankScanned = time()
	self:InvalidateItemIndex()
	self:RefreshUI("inventory")
end

-- GetInventoryItemLink gives a link without the name ("|h[]|h") while the item is not loaded yet, which
-- is common right after login. The name is filled in here, in the saved data of every character, as
-- soon as the game has it.
local NAMELESS = "|h%[%]|h"
local MAX_NAME_TRIES = 5 -- per link and session: some items may never load
local nameTries = {}
local namesPending = false

local function RepairItemLink(item)
	local name, _, quality = C_Item.GetItemInfo(item.link) -- by link: the name includes "of the Bear" etc.
	if name and name ~= "" then
		item.link = item.link:gsub(NAMELESS, function() return "|h[" .. name .. "]|h" end)
		if quality then
			item.q = quality
			item.link = item.link:gsub("^|cnIQ%d+:", "|cnIQ" .. quality .. ":")
		end
		return true
	end
	local tries = nameTries[item.link] or 0
	if tries < MAX_NAME_TRIES then
		nameTries[item.link] = tries + 1
		namesPending = true
		if item.id then C_Item.RequestLoadItemDataByID(item.id) end
	end
	return false
end

function AM:RepairEquipmentLinks()
	namesPending = false
	local repaired = false
	for _, c in pairs(AltMasterDB.chars) do
		for _, item in ipairs(c.equip or {}) do
			if item.link and item.link:find(NAMELESS) and (nameTries[item.link] or 0) < MAX_NAME_TRIES then
				repaired = RepairItemLink(item) or repaired
			end
		end
	end
	if repaired then
		self:InvalidateItemIndex()
		self:RefreshUI("inventory")
	end
end

AM:On("PLAYER_LOGIN", function()
	AM:Debounce("equipnames", 2, function() AM:RepairEquipmentLinks() end)
end)
AM:On("GET_ITEM_INFO_RECEIVED", function()
	if namesPending then
		AM:Debounce("equipnames", 0.5, function() AM:RepairEquipmentLinks() end)
	end
end)

function AM:ScanEquipment()
	local c = self:GetChar()
	if not c then return end
	local list = {}
	for slot = 1, 19 do
		local link = GetInventoryItemLink("player", slot)
		if link then
			table.insert(list, {
				link = link,
				id = GetInventoryItemID("player", slot),
				icon = GetInventoryItemTexture("player", slot),
				q = GetInventoryItemQuality("player", slot),
				n = 1,
				slot = slot,
			})
		end
	end
	c.equip = list
	c.equipScanned = time()
	self:RepairEquipmentLinks()
	self:InvalidateItemIndex()
	self:RefreshUI("inventory")
end

---------------------------------------------------------------------------
-- Mailbox (read while the mailbox is open)
---------------------------------------------------------------------------
-- Note: GetInboxText() is never called, so scanning does not mark mail as read.
function AM:ScanMail()
	local c = self:GetChar()
	if not c or not self.mailOpen or not GetInboxNumItems then return end

	local numShown, numTotal = GetInboxNumItems()
	local maxAttachments = ATTACHMENTS_MAX_RECEIVE or ATTACHMENTS_MAX_SEND or 16
	local now = time()
	local byLink, items = {}, {}
	local byLetter = {} -- { { sender=, subject=, exp=, money=, cod=, items = { ... } }, ... }
	local headers = {} -- { { subject=, daysLeft= }, ... } (to match auction letters)
	local money, letters, soonest = 0, 0, nil

	for i = 1, numShown do
		local _, _, sender, subject, mailMoney, codAmount, daysLeft, hasItem = GetInboxHeaderInfo(i)
		letters = letters + 1
		local expires = daysLeft and (now + math.floor(daysLeft * 86400)) or nil
		table.insert(headers, { subject = subject, daysLeft = daysLeft })
		if expires and (not soonest or expires < soonest) then soonest = expires end
		money = money + (mailMoney or 0)
		local letter = {
			sender = sender, subject = subject, exp = expires,
			money = (mailMoney and mailMoney > 0) and mailMoney or nil,
			cod = (codAmount and codAmount > 0) and codAmount or nil,
			items = {},
		}
		local letterByKey = {}
		table.insert(byLetter, letter)

		if hasItem then
			for a = 1, maxAttachments do
				local name, itemID, icon, count, quality = GetInboxItem(i, a)
				if name then
					local link = GetInboxItemLink(i, a)
					local key = link or ("item:" .. tostring(itemID))
					local entry = byLink[key]
					if not entry then
						entry = { link = link, id = itemID, icon = icon, q = quality, n = 0 }
						byLink[key] = entry
						table.insert(items, entry)
					end
					entry.n = entry.n + (count or 1)
					local own = letterByKey[key]
					if not own then
						own = { link = link, id = itemID, icon = icon, q = quality, n = 0, exp = expires, sender = sender, cod = letter.cod }
						letterByKey[key] = own
						table.insert(letter.items, own)
					end
					own.n = own.n + (count or 1)
					-- Keep the earliest expiration and who sent it, per item
					if expires and (not entry.exp or expires < entry.exp) then
						entry.exp = expires
						entry.sender = sender
						entry.cod = (codAmount and codAmount > 0) and codAmount or nil
					end
				end
			end
		end
	end

	c.mail = items
	c.mailByLetter = byLetter
	c.mailMoney = money
	c.mailLetters = letters
	c.mailHidden = math.max(0, (numTotal or numShown) - numShown) -- mails beyond the 50 the server shows
	c.mailExpires = soonest
	c.mailScanned = now
	c.mailAdded = nil
	self:ReconcileAuctions(c, headers)
	self:InvalidateItemIndex()
	self:RefreshUI("inventory")
end

-- Adds a letter just sent by the logged-in character to the mailbox of another one (c), without
-- waiting for c to open it. The next ScanMail of c replaces everything with what is really there.
-- letter: like the ones in c.mailByLetter. c.mailAdded = letters added since the last ScanMail.
function AM:AddSentLetter(c, letter)
	-- Mailboxes recorded before mailByLetter existed stay without it until the next ScanMail
	if c.mailByLetter or not c.mailScanned then
		c.mailByLetter = c.mailByLetter or {}
		table.insert(c.mailByLetter, letter)
	end
	c.mail = c.mail or {}
	for _, item in ipairs(letter.items) do
		local entry
		for _, other in ipairs(c.mail) do
			if (other.link or other.id) == (item.link or item.id) then entry = other; break end
		end
		if entry then
			entry.n = (entry.n or 1) + item.n
			if not entry.exp or item.exp < entry.exp then
				entry.exp, entry.sender, entry.cod = item.exp, item.sender, item.cod
			end
		else
			entry = {}
			for k, v in pairs(item) do entry[k] = v end -- a copy: its count is the sum of every letter
			table.insert(c.mail, entry)
		end
	end
	c.mailMoney = (c.mailMoney or 0) + (letter.money or 0)
	c.mailLetters = (c.mailLetters or 0) + 1
	c.mailAdded = (c.mailAdded or 0) + 1
	if not c.mailExpires or letter.exp < c.mailExpires then c.mailExpires = letter.exp end
	self:InvalidateItemIndex()
	self:RefreshUI()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
function AM:OnLogin()
	local guid = self.playerGUID
	AltMasterDB.chars[guid] = AltMasterDB.chars[guid] or { guid = guid }
	self:ScanBasics()
	self:ScanXP()
	self:ScanProfessions()
	self:ScanEquipment()
	self:ScanPosition()
	-- The position changes while walking: record it every few seconds (cheap)
	if not self.positionTicker then
		self.positionTicker = C_Timer.NewTicker(10, function() AM:ScanPosition() end)
	end
	-- Bags and professions may not be ready at login: scan again shortly after
	C_Timer.After(3, function()
		self:ScanBags()
		self:ScanProfessions()
		self:ScanTalents()
	end)
end

local function Ready() return AM.playerGUID and AM:GetChar() end

AM:On("PLAYER_ENTERING_WORLD", function()
	if not Ready() then return end
	AM:ScanBasics(); AM:ScanXP(); AM:ScanPosition()
end)

for _, ev in ipairs({ "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_UPDATE_RESTING", "PLAYER_LEVEL_UP" }) do
	AM:On(ev, function()
		if not Ready() then return end
		AM:Debounce("xp", 0.5, function() AM:ScanXP(); AM:RefreshUI("characters"); AM:RefreshUI("rest") end)
	end)
end

AM:On("PLAYER_MONEY", function()
	if not Ready() then return end
	AM:GetChar().money = GetMoney()
	AM:RefreshUI("characters")
end)

for _, ev in ipairs({ "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_GUILD_UPDATE" }) do
	AM:On(ev, function()
		if not Ready() then return end
		AM:Debounce("basics", 1, function() AM:ScanBasics(); AM:ScanXP(); AM:ScanPosition() end)
	end)
end

AM:On("HEARTHSTONE_BOUND", function()
	if not Ready() then return end
	AM:Debounce("home", 0.5, function() AM:ScanHome(true); AM:RefreshUI("characters") end)
end)

for _, ev in ipairs({ "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL" }) do
	AM:On(ev, function()
		if not Ready() then return end
		AM:Debounce("profs", 1, function() AM:ScanProfessions(); AM:RefreshUI("professions") end)
	end)
end

-- NEW_RECIPE_LEARNED fires when a recipe is learned: rescan if the window is open
for _, ev in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "NEW_RECIPE_LEARNED" }) do
	AM:On(ev, function()
		if not Ready() then return end
		AM:Debounce("recipes", 1, function() AM:ScanRecipes() end)
	end)
end

AM:On("BAG_UPDATE_DELAYED", function()
	if not Ready() then return end
	AM:Debounce("bags", 0.5, function()
		AM:ScanBags()
		if AM.bankOpen then AM:ScanBank() end
	end)
end)

AM:On("BANKFRAME_OPENED", function()
	if not Ready() then return end
	AM.bankOpen = true
	AM:Debounce("bank", 0.3, function() AM:ScanBank() end)
end)

AM:On("BANKFRAME_CLOSED", function()
	AM.bankOpen = false
end)

for _, ev in ipairs({ "PLAYERBANKSLOTS_CHANGED", "PLAYERREAGENTBANKSLOTS_CHANGED" }) do
	AM:On(ev, function()
		if not Ready() or not AM.bankOpen then return end
		AM:Debounce("bank", 0.3, function() AM:ScanBank() end)
	end)
end

AM:On("MAIL_SHOW", function()
	if not Ready() then return end
	AM.mailOpen = true
	AM:Debounce("mail", 0.5, function() AM:ScanMail() end)
end)

AM:On("MAIL_INBOX_UPDATE", function()
	if not Ready() or not AM.mailOpen then return end
	AM:Debounce("mail", 0.5, function() AM:ScanMail() end)
end)

AM:On("MAIL_CLOSED", function()
	AM.mailOpen = false
end)

-- Modern clients may report the mailbox through the interaction manager instead
local MAIL_INTERACTION = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.MailInfo
AM:On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, kind)
	if not Ready() or not MAIL_INTERACTION or kind ~= MAIL_INTERACTION then return end
	AM.mailOpen = true
	AM:Debounce("mail", 0.5, function() AM:ScanMail() end)
end)
AM:On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, kind)
	if MAIL_INTERACTION and kind == MAIL_INTERACTION then AM.mailOpen = false end
end)

---------------------------------------------------------------------------
-- Auction house: the character's own auctions
---------------------------------------------------------------------------
-- c.auctions = { { link=, id=, icon=, q=, n=, name=, auctionID=, bid=, buyout=, bidder=,
--                  ahEnds=, ahBand=, ahSold=, ahPosted= }, ... }
-- The list is replaced every time the auction house reports the character's auctions.
-- Sold, expired and cancelled auctions are also removed when their letter is seen in the
-- mailbox (see AM:ReconcileAuctions).

-- Longest time each "time left" band can mean (when the exact seconds are not given)
local BAND_MAX = { [0] = 30 * 60, [1] = 2 * 3600, [2] = 12 * 3600, [3] = 48 * 3600 }
AM.AUCTION_BAND_LABEL = { [0] = "less than 30 min", [1] = "30 min to 2 h", [2] = "2 to 12 h", [3] = "more than 12 h" }

-- Latest time an auction can end
function AM.AuctionEndsBy(a)
	if a.ahEnds then return a.ahEnds end
	if a.ahBand and BAND_MAX[a.ahBand] and a.ahSeen then return a.ahSeen + BAND_MAX[a.ahBand] end
	return nil
end

local function OwnedAuctionSorts()
	local order = Enum and Enum.AuctionHouseSortOrder
	return { { sortOrder = order and order.Name or 1, reverseSort = false } }
end

-- Asks the server for the character's auctions; OWNED_AUCTIONS_UPDATED brings the answer
function AM:QueryOwnedAuctions()
	if not (C_AuctionHouse and C_AuctionHouse.QueryOwnedAuctions) then return end
	pcall(C_AuctionHouse.QueryOwnedAuctions, OwnedAuctionSorts())
end

function AM:ScanAuctions()
	local c = self:GetChar()
	if not c or not self.auctionOpen then return end
	if not (C_AuctionHouse and C_AuctionHouse.GetNumOwnedAuctions and C_AuctionHouse.GetOwnedAuctionInfo) then return end

	local now = time()
	-- Keep when each auction was first seen (used to match letters in the mailbox)
	local posted = {}
	for _, a in ipairs(c.auctions or {}) do
		if a.auctionID then posted[a.auctionID] = a.ahPosted end
	end

	local list = {}
	for i = 1, C_AuctionHouse.GetNumOwnedAuctions() or 0 do
		local ok, info = pcall(C_AuctionHouse.GetOwnedAuctionInfo, i)
		if ok and info and info.itemKey and info.itemKey.itemID then
			local id = info.itemKey.itemID
			local name, link, quality, icon = AM.ItemInfo(id)
			link = info.itemLink or link
			if info.itemLink then name = AM.ItemNameFromLink(info.itemLink) or name end
			table.insert(list, {
				link = link, id = id, icon = icon, q = quality, n = info.quantity or 1, name = name,
				auctionID = info.auctionID,
				bid = info.bidAmount, buyout = info.buyoutAmount, bidder = info.bidder,
				ahEnds = info.timeLeftSeconds and (now + info.timeLeftSeconds) or nil,
				ahBand = info.timeLeft, ahSeen = now,
				ahSold = info.status == 1 or nil,
				ahPosted = (info.auctionID and posted[info.auctionID]) or now,
			})
		end
	end
	c.auctions = list
	c.auctionsScanned = now
	self:InvalidateItemIndex()
	self:RefreshUI("inventory")
end

-- Pattern that reads the item name out of an auction letter's subject
local function SubjectPattern(format)
	if type(format) ~= "string" or not format:find("%%s") then return nil end
	local escaped = format:gsub("([%%%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
	return "^" .. escaped:gsub("%%%%s", "(.+)") .. "$"
end

local AH_LETTERS -- { { pattern=, kind="sold"|"expired"|"cancelled" }, ... }
local function AuctionLetterKinds()
	if not AH_LETTERS then
		AH_LETTERS = {}
		for _, def in ipairs({
			{ AUCTION_SOLD_MAIL_SUBJECT, "sold" },
			{ AUCTION_EXPIRED_MAIL_SUBJECT, "expired" },
			{ AUCTION_REMOVED_MAIL_SUBJECT, "cancelled" },
		}) do
			local pattern = SubjectPattern(def[1])
			if pattern then table.insert(AH_LETTERS, { pattern = pattern, kind = def[2] }) end
		end
	end
	return AH_LETTERS
end

local AH_MAIL_DAYS = 30 -- auction house letters stay 30 days in the mailbox

-- Removes the auctions that have a letter in the mailbox: sold (payment), expired or
-- cancelled (item returned). Only auctions seen before the letter was sent are removed,
-- so a letter left in the mailbox does not remove a newer auction of the same item.
-- letters = { { subject=, daysLeft= }, ... }
function AM:ReconcileAuctions(c, letters)
	if not c.auctions or #c.auctions == 0 then return end
	local kinds = AuctionLetterKinds()
	if #kinds == 0 then return end
	local now, changed = time(), false
	for _, letter in ipairs(letters) do
		local subject = letter.subject
		for _, k in ipairs(kinds) do
			local itemName = subject and subject:match(k.pattern)
			if itemName then
				itemName = itemName:gsub("%s*%(%d+%)$", "") -- "Heavy Stone (5)": stack size
				local sentAt = letter.daysLeft and (now - (AH_MAIL_DAYS - letter.daysLeft) * 86400) or now
				-- Prefer an auction already known as sold (for payments) or already over (for returns)
				local best, bestScore
				for i, a in ipairs(c.auctions) do
					local name = a.name or AM.ItemNameFromLink(a.link) or (a.id and AM.ItemInfo(a.id))
					if name == itemName and (a.ahPosted or 0) <= sentAt + 3600 then
						local endsBy = AM.AuctionEndsBy(a)
						local score = 1
						if k.kind == "sold" and a.ahSold then score = 3 end
						if k.kind == "expired" and endsBy and endsBy <= now then score = 3 end
						if not bestScore or score > bestScore then best, bestScore = i, score end
					end
				end
				if best then
					table.remove(c.auctions, best)
					changed = true
				end
				break
			end
		end
	end
	if changed then c.auctionsMailChecked = now end
	return changed
end

AM:On("AUCTION_HOUSE_SHOW", function()
	if not Ready() then return end
	AM.auctionOpen = true
	AM:QueryOwnedAuctions()
end)

local AH_INTERACTION = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.Auctioneer
AM:On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, kind)
	if not Ready() or not AH_INTERACTION or kind ~= AH_INTERACTION or AM.auctionOpen then return end
	AM.auctionOpen = true
	AM:QueryOwnedAuctions()
end)

AM:On("OWNED_AUCTIONS_UPDATED", function()
	if not Ready() or not AM.auctionOpen then return end
	AM:Debounce("auctions", 0.3, function() AM:ScanAuctions() end)
end)

-- A new auction or a cancelled one: ask again for the list
for _, ev in ipairs({ "AUCTION_HOUSE_AUCTION_CREATED", "AUCTION_CANCELED", "AUCTION_HOUSE_AUCTIONS_EXPIRED" }) do
	AM:On(ev, function()
		if not Ready() or not AM.auctionOpen then return end
		AM:Debounce("auctionQuery", 0.5, function() AM:QueryOwnedAuctions() end)
	end)
end

AM:On("AUCTION_HOUSE_CLOSED", function() AM.auctionOpen = false end)
AM:On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, kind)
	if AH_INTERACTION and kind == AH_INTERACTION then AM.auctionOpen = false end
end)

---------------------------------------------------------------------------
-- Guild bank
---------------------------------------------------------------------------
-- AltMasterDB.guilds[key] = { name=, realm=, faction=, money=, numTabs=, scanned=, scannedBy=,
--   tabard = { style=, background = { r, g, b }, border = { r, g, b }, emblem = { r, g, b } },
--   tabs = { [i] = { name=, icon=, viewable=, slots=, used=, scanned=, items = { { link=, id=, icon=, q=, n= }, ... } } },
--   info = message of the day, news and roster (Core/GuildInfo.lua) }
-- The bank belongs to the guild, so every character of the guild shows the same data.
-- Tabs the character cannot view keep what another character recorded.
local GUILD_BANK_SLOTS = MAX_GUILDBANK_SLOTS_PER_TAB or 98

function AM.GuildKey(c)
	if not c or not c.guild then return nil end
	return c.guild .. "-" .. (c.realm or "")
end

function AM:GetGuild(key, create)
	local g = AltMasterDB.guilds[key]
	if not g and create then
		g = { tabs = {} }
		AltMasterDB.guilds[key] = g
	end
	return g
end

local function CurrentGuild()
	local c = AM:GetChar()
	local key = AM.GuildKey(c)
	if not key then return nil end
	local g = AM:GetGuild(key, true)
	g.name, g.realm, g.faction = c.guild, c.realm, c.faction
	return g, c
end
AM.CurrentGuild = CurrentGuild -- also used by Core/GuildInfo.lua

-- The guild's tabard design. The game only gives the logged-in character's; when it gives none (not
-- loaded yet, or a guild without a design) the last one is kept.
function AM:ScanGuildTabard()
	local g = CurrentGuild()
	if not g or GetGuildInfo("player") ~= g.name then return end
	local info = C_GuildInfo and C_GuildInfo.GetGuildTabardInfo and C_GuildInfo.GetGuildTabardInfo("player")
	if not info or not info.emblemStyle then return end
	local function RGB(color) return { color.r, color.g, color.b } end
	g.tabard = { style = info.emblemStyle, background = RGB(info.backgroundColor),
		border = RGB(info.borderColor), emblem = RGB(info.emblemColor) }
	self:RefreshUI("guild")
end

for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_GUILD_UPDATE", "GUILDTABARD_UPDATE", "GUILD_ROSTER_UPDATE" }) do
	AM:On(ev, function() AM:Debounce("guildTabard", 3, function()
		AM:ScanGuildTabard()
		AM:UpdateTabIcons() -- the character may have left the guild shown there (UI/Main.lua)
	end) end)
end

-- Tab names, icons and which ones this character can view
function AM:ScanGuildBankInfo()
	local g, c = CurrentGuild()
	if not g or not self.guildBankOpen or not GetNumGuildBankTabs then return end
	g.numTabs = GetNumGuildBankTabs() or 0
	for tab = 1, g.numTabs do
		local name, icon, viewable = GetGuildBankTabInfo(tab)
		local t = g.tabs[tab] or {}
		g.tabs[tab] = t
		t.name, t.icon = name, icon
		t.viewable = viewable and true or false
	end
	for tab = g.numTabs + 1, #g.tabs do g.tabs[tab] = nil end -- tabs that no longer exist
	if GetGuildBankMoney then
		g.money = GetGuildBankMoney()
	end
	g.scanned, g.scannedBy = time(), c.guid
	self:RefreshUI("guild")
end

-- Items of one tab (its data must already be loaded: see the query queue below)
function AM:ScanGuildBankTab(tab)
	local g, c = CurrentGuild()
	if not g or not self.guildBankOpen then return end
	local name, icon, viewable = GetGuildBankTabInfo(tab)
	if not viewable then return end
	local byLink, items, used = {}, {}, 0
	for slot = 1, GUILD_BANK_SLOTS do
		local texture, count, _, _, quality = GetGuildBankItemInfo(tab, slot)
		if texture then
			used = used + 1
			local link = GetGuildBankItemLink(tab, slot)
			local key = link or texture
			local entry = byLink[key]
			if not entry then
				entry = { link = link, id = link and tonumber(link:match("item:(%d+)")), icon = texture, q = quality, n = 0 }
				byLink[key] = entry
				table.insert(items, entry)
			end
			entry.n = entry.n + (count or 1)
		end
	end
	local t = g.tabs[tab] or {}
	g.tabs[tab] = t
	t.name, t.icon, t.viewable = name, icon, true
	t.items, t.used, t.slots = items, used, GUILD_BANK_SLOTS
	t.scanned, t.scannedBy = time(), c.guid
	self:InvalidateItemIndex()
	self:RefreshUI("guild")
	self:RefreshUI("inventory")
end

-- The server sends one tab at a time: ask for each viewable tab in turn, read it when it
-- arrives (GUILDBANKBAGSLOTS_CHANGED), then read every tab once more at the end.
local gbQueue, gbPending, gbDone, gbTimer = {}, nil, {}, nil

local function NextGuildBankTab()
	if gbTimer then gbTimer:Cancel(); gbTimer = nil end
	gbPending = table.remove(gbQueue, 1)
	if not gbPending then
		-- Final pass: every tab asked for is loaded by now
		C_Timer.After(1, function()
			if not AM.guildBankOpen then return end
			for tab in pairs(gbDone) do AM:ScanGuildBankTab(tab) end
		end)
		return
	end
	QueryGuildBankTab(gbPending)
	-- No answer (tab not viewable, throttled): go on with the next one
	gbTimer = C_Timer.NewTimer(3, NextGuildBankTab)
end

function AM:QueryGuildBank()
	if not GetNumGuildBankTabs or not QueryGuildBankTab then return end
	self:ScanGuildBankInfo()
	wipe(gbQueue); wipe(gbDone)
	for tab = 1, GetNumGuildBankTabs() or 0 do
		local _, _, viewable = GetGuildBankTabInfo(tab)
		if viewable then table.insert(gbQueue, tab) end
	end
	NextGuildBankTab()
end

local function OnGuildBankOpened()
	if not Ready() or AM.guildBankOpen then return end
	AM.guildBankOpen = true
	-- Give the game's own window time to ask for its first tab
	C_Timer.After(0.5, function() if AM.guildBankOpen then AM:QueryGuildBank() end end)
end

local function OnGuildBankClosed()
	AM.guildBankOpen = false
	wipe(gbQueue)
	gbPending = nil
	if gbTimer then gbTimer:Cancel(); gbTimer = nil end
end

AM:On("GUILDBANKFRAME_OPENED", OnGuildBankOpened)
AM:On("GUILDBANKFRAME_CLOSED", OnGuildBankClosed)
local GUILD_BANK_INTERACTION = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker
AM:On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, kind)
	if GUILD_BANK_INTERACTION and kind == GUILD_BANK_INTERACTION then OnGuildBankOpened() end
end)
AM:On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, kind)
	if GUILD_BANK_INTERACTION and kind == GUILD_BANK_INTERACTION then OnGuildBankClosed() end
end)

AM:On("GUILDBANKBAGSLOTS_CHANGED", function()
	if not Ready() or not AM.guildBankOpen then return end
	if gbPending then
		local tab = gbPending
		AM:Debounce("guildBankQueue", 0.3, function()
			if gbPending ~= tab then return end
			gbDone[tab] = true
			AM:ScanGuildBankTab(tab)
			NextGuildBankTab()
		end)
	else
		-- Items moved by someone: read the tab on screen again
		AM:Debounce("guildBankTab", 0.5, function()
			local tab = GetCurrentGuildBankTab and GetCurrentGuildBankTab()
			if tab and tab > 0 then AM:ScanGuildBankTab(tab) end
		end)
	end
end)

for _, ev in ipairs({ "GUILDBANK_UPDATE_TABS", "GUILDBANK_UPDATE_MONEY" }) do
	AM:On(ev, function()
		if not Ready() or not AM.guildBankOpen then return end
		AM:Debounce("guildBankInfo", 0.5, function() AM:ScanGuildBankInfo() end)
	end)
end

---------------------------------------------------------------------------
-- Talents
---------------------------------------------------------------------------
-- The talent tree layout is the same for every character of a class, so it is kept once:
--   AltMasterDB.talentTrees[treeID] = { class=, groups = { { id=, name=, icon=, order= } },
--     nodes = { { id=, x=, y=, max=, group=, spell=, icon=, name=, edges = { targetNodeID, ... } } } }
-- Each character keeps only its ranks, per talent specialization (primary/secondary):
--   c.talents = { scanned=, treeID=, active=, numGroups=,
--     specs = { [n] = { ranks = { [nodeID] = rank }, avail = { [nodeID] = true }, spent = { [groupID] = n },
--                       total=, unspent=, export= } } }
local function SpecGroupConfig(group)
	if C_SpecializationInfo and C_SpecializationInfo.GetCombatConfigIDForSpecGroup then
		local ok, configID = pcall(C_SpecializationInfo.GetCombatConfigIDForSpecGroup, group)
		if ok and configID then return configID end
	end
	if group == 1 and C_ClassTalents and C_ClassTalents.GetActiveConfigID then
		return C_ClassTalents.GetActiveConfigID()
	end
end

local function NumSpecGroups()
	return (GetNumSpecGroups and GetNumSpecGroups()) or 1
end

local function ActiveSpecGroup()
	if C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup then
		local ok, g = pcall(C_SpecializationInfo.GetActiveSpecGroup)
		if ok and g then return g end
	end
	return (GetActiveTalentGroup and GetActiveTalentGroup()) or 1
end

-- Reads the tree layout (positions, spells, arrows) once per class and game version
local function ScanTalentLayout(configID, treeID, classFile)
	local layout = { class = classFile, groups = {}, nodes = {}, build = select(4, GetBuildInfo()) }

	local groupIDs = {}
	for _, d in ipairs(C_Traits.GetGroupDisplayInfoByTreeID and C_Traits.GetGroupDisplayInfoByTreeID(treeID) or {}) do
		table.insert(layout.groups, { id = d.groupID, name = d.displayName, icon = d.icon, order = d.orderIndex })
		groupIDs[d.groupID] = true
	end
	table.sort(layout.groups, function(a, b) return (a.order or 0) < (b.order or 0) end)

	for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
		local info = C_Traits.GetNodeInfo(configID, nodeID)
		if info and info.ID and info.ID ~= 0 and info.isVisible ~= false and info.entryIDs and #info.entryIDs > 0 then
			local entryID = (info.activeEntry and info.activeEntry.entryID) or info.entryIDs[1]
			local entry = C_Traits.GetEntryInfo(configID, entryID)
			local def = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
			local spellID = def and (def.spellID or def.overriddenSpellID)
			local name, icon = def and def.overrideName, def and def.overrideIcon
			if spellID and C_Spell and C_Spell.GetSpellInfo then
				local si = C_Spell.GetSpellInfo(spellID)
				if si then
					name = (name and name ~= "") and name or si.name
					icon = (icon and icon ~= 0) and icon or si.iconID
				end
			end
			local group
			for _, gid in ipairs(info.groupIDs or {}) do
				if groupIDs[gid] then group = gid end
			end
			local edges = {}
			for _, e in ipairs(info.visibleEdges or {}) do table.insert(edges, e.targetNode) end
			table.insert(layout.nodes, {
				id = nodeID, x = info.posX, y = info.posY, max = info.maxRanks, group = group,
				spell = spellID, icon = icon, name = name, edges = edges,
			})
		end
	end
	if #layout.nodes > 0 then AltMasterDB.talentTrees[treeID] = layout end
	return layout
end

-- Whether these points pay for the next rank of a talent
local function CanBuyRank(configID, nodeID, points)
	for _, cost in ipairs(C_Traits.GetNodeCost(configID, nodeID) or {}) do
		if cost.amount > points then return false end
	end
	return true
end

-- Ranks of every talent of a tree in one config: { ranks=, avail=, spent = { [groupID] = n }, total= }
-- points (optional): the points left, to also find out whether they can buy something (canSpend)
function AM.ReadTreeRanks(configID, layout, points)
	local spec = { ranks = {}, avail = {}, spent = {}, total = 0 }
	for _, node in ipairs(layout.nodes) do
		local info = C_Traits.GetNodeInfo(configID, node.id)
		if info then
			local rank = info.activeRank or info.currentRank or info.ranksPurchased or 0
			if rank > 0 then spec.ranks[node.id] = rank end
			if points and points > 0 and not spec.canSpend and info.canPurchaseRank and CanBuyRank(configID, node.id, points) then
				spec.canSpend = true
			end
			if info.isAvailable and info.meetsEdgeRequirements ~= false then spec.avail[node.id] = true end
			local spent = info.ranksPurchased or rank
			if spent > 0 then
				spec.total = spec.total + spent
				if node.group then spec.spent[node.group] = (spec.spent[node.group] or 0) + spent end
			end
		end
	end
	return spec
end

-- Legacy trees (Forever): Professions, Adventure and Progression, bought with Legacy Points
--   c.legacy = { scanned=, level=, available=, max=, spent=, trees = { [i] = { treeID=, ranks=, avail=, total=, canSpend= } } }
-- The three Legacy trees (Constants.LegacyConsts; the documented IDs if the table is missing)
local function LegacyTreeIDs()
	local k = Constants and Constants.LegacyConsts or {}
	return { k.LEGACY_TREE_PROFESSIONS_ID or 1187, k.LEGACY_TREE_ADVENTURE_ID or 1188, k.LEGACY_TREE_PROGRESSION_ID or 1189 }
end

-- Legacy level: the 1.60.2 client has C_LegacySystem for it; in 1.60.1 it is the renown level
-- of the Legacy reward track faction
local function LegacyLevel()
	if C_LegacySystem and C_LegacySystem.GetCurrentLegacyPoints then
		return C_LegacySystem.GetCurrentLegacyPoints()
	elseif C_MajorFactions and C_MajorFactions.GetCurrentRenownLevel then
		local k = Constants and Constants.LegacyConsts or {}
		return C_MajorFactions.GetCurrentRenownLevel(k.LEGACY_REWARD_TRACK_FACTION_ID or 2802)
	end
end

local legacyErrorShown
local function LegacyError(err)
	-- Shown once per session, so a problem in one tree is visible instead of an empty column
	if legacyErrorShown then return end
	legacyErrorShown = true
	AM.Print("Could not read part of the Legacy data: " .. tostring(err))
end

-- Records what it can: the Legacy level and the points even when a tree cannot be read,
-- and every tree on its own (one failing tree no longer loses the others)
function AM:ScanLegacy()
	local c = self:GetChar()
	if not c then return end
	local legacy = { scanned = time(), trees = {}, spent = 0 }
	local okLevel, level = pcall(LegacyLevel)
	if okLevel and type(level) == "number" then legacy.level = level end

	local found = false
	if C_Traits and C_Traits.GetConfigIDByTreeID then
		for i, treeID in ipairs(LegacyTreeIDs()) do
			local okConfig, configID = pcall(C_Traits.GetConfigIDByTreeID, treeID)
			if okConfig and configID then
				found = true
				-- The Legacy Points currency: the same pool for every tree, plus what this tree spent
				local okCur, currencies = pcall(C_Traits.GetTreeCurrencyInfo, configID, treeID, false)
				local cur = okCur and currencies and currencies[1]
				if cur then legacy.available, legacy.max = cur.quantity, cur.maxQuantity end
				local ok, err = pcall(function()
					local layout = AltMasterDB.talentTrees[treeID]
					if not layout or layout.build ~= select(4, GetBuildInfo()) or #layout.nodes == 0 then
						layout = ScanTalentLayout(configID, treeID, nil)
					end
					local tree = AM.ReadTreeRanks(configID, layout, cur and cur.quantity)
					tree.treeID = treeID
					if cur and cur.spentInTree then tree.total = cur.spentInTree end
					legacy.spent = legacy.spent + (tree.total or 0)
					legacy.trees[i] = tree
				end)
				if not ok then LegacyError(err) end
			end
		end
	end
	-- Nothing known yet (the game has not sent it): keep what was recorded before, try again later
	if not found and not legacy.level then return false end
	-- The level can arrive after the trees: keep the previous one rather than none
	if not legacy.level and c.legacy then legacy.level = c.legacy.level end
	c.legacy = legacy
	self:RefreshUI("characters")
	if self.LegacyWindowRefresh then self:LegacyWindowRefresh() end
	self:CheckPointsSoon() -- Windows/PointsNotice.lua
	return legacy.level ~= nil
end

-- Legacy Points are earned by the whole account, but every character spends them on its own.
-- A character that has not logged in since the last point was earned has an old count, so the
-- total comes from the newest complete record of any character, minus what this one spent.
-- Returns the points available, the cap and the Legacy level, which is also shared by the
-- account (nil while nothing is recorded)
function AM.LegacyPoints(c)
	local legacy = c and c.legacy
	if not legacy then return end
	local newest
	for _, other in pairs(AltMasterDB.chars) do
		local l = other.legacy
		if l and l.available and l.trees and l.trees[1] and l.trees[2] and l.trees[3]
			and l.available + (l.spent or 0) > 0 -- all zero: the game had not sent the points yet
			and (not newest or (l.scanned or 0) > (newest.scanned or 0)) then
			newest = l
		end
	end
	if not newest then return legacy.available, legacy.max, legacy.level end
	return math.max(0, newest.available + (newest.spent or 0) - (legacy.spent or 0)), newest.max, newest.level or legacy.level
end

-- Its own times, not only after the talents: at login (and again while the game has not sent
-- the data yet) and when the Legacy trees or points change
local function ScanLegacySoon(delay)
	AM:Debounce("legacy", delay or 1, function()
		local ok, complete = pcall(AM.ScanLegacy, AM)
		if not ok then LegacyError(complete) end
	end)
end
AM:On("PLAYER_LOGIN", function()
	for _, delay in ipairs({ 5, 15, 40 }) do
		C_Timer.After(delay, function()
			local c = AM:GetChar()
			if c and not (c.legacy and c.legacy.level and (c.legacy.scanned or 0) > time() - delay - 1) then ScanLegacySoon(0.1) end
		end)
	end
end)
for _, ev in ipairs({ "TRAIT_CONFIG_UPDATED", "TRAIT_TREE_CURRENCY_INFO_UPDATED", "TRAIT_CONFIG_LIST_UPDATED", "UPDATE_FACTION" }) do
	AM:On(ev, function() if AM.playerGUID then ScanLegacySoon(2) end end)
end

function AM:ScanTalents()
	local c = self:GetChar()
	if not c or not (C_Traits and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes) then return end

	local active = ActiveSpecGroup()
	local configID = SpecGroupConfig(active)
	local config = configID and C_Traits.GetConfigInfo(configID)
	local treeID = config and config.treeIDs and config.treeIDs[1]
	if not treeID then ScanLegacySoon(0.1); return end

	local layout = AltMasterDB.talentTrees[treeID]
	if not layout or layout.build ~= select(4, GetBuildInfo()) or #layout.nodes == 0 then
		layout = ScanTalentLayout(configID, treeID, c.class)
	end

	local talents = { scanned = time(), treeID = treeID, active = active, numGroups = NumSpecGroups(), specs = {} }
	for group = 1, talents.numGroups do
		local cfg = SpecGroupConfig(group)
		if cfg then
			local spec = AM.ReadTreeRanks(cfg, layout)
			if C_Traits.GetTreeCurrencyInfo then
				local ok, currencies = pcall(C_Traits.GetTreeCurrencyInfo, cfg, treeID, false)
				if ok and currencies and currencies[1] then spec.unspent = currencies[1].quantity end
			end
			if C_Traits.GenerateImportString then
				local ok, export = pcall(C_Traits.GenerateImportString, cfg)
				if ok and type(export) == "string" and export ~= "" then spec.export = export end
			end
			talents.specs[group] = spec
		end
	end
	c.talents = talents
	ScanLegacySoon(0.1)
	self:RefreshUI("characters")
	if self.TalentWindowRefresh then self:TalentWindowRefresh() end
	self:CheckPointsSoon() -- Windows/PointsNotice.lua
end

for _, ev in ipairs({ "TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED",
		"ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "TRAIT_TREE_CURRENCY_INFO_UPDATED", "CHARACTER_POINTS_CHANGED" }) do
	AM:On(ev, function()
		if not Ready() then return end
		AM:Debounce("talents", 1, function() AM:ScanTalents() end)
	end)
end

AM:On("PLAYER_EQUIPMENT_CHANGED", function()
	if not Ready() then return end
	AM:Debounce("equip", 0.5, function() AM:ScanEquipment() end)
end)

---------------------------------------------------------------------------
-- Transmog on/off
---------------------------------------------------------------------------
-- Transmog is turned on or off per character at the transmog NPC. The client has no API
-- for that choice (C_TransmogOutfitInfo.IsTransmogEnabled only says whether the transmog
-- system itself is available, which is true for everyone), so it is read from the NPC's
-- gossip: it offers "I'd like to enable transmogrification" while it is off and
-- "... disable ..." while it is on. Picking one of them flips it.

-- "disable" is checked first: the Portuguese "desativar" contains "ativar"
local TRANSMOG_DISABLE = { "disable", "desativar", "desabilitar", "deshabilitar", "désactiver", "deaktivieren" }
local TRANSMOG_ENABLE = { "enable", "ativar", "habilitar", "activar", "activer", "aktivieren" }
local TRANSMOG_WORDS = { "transmog", "transfigura" }

local function HasAny(text, words)
	for _, w in ipairs(words) do
		if text:find(w, 1, true) then return true end
	end
	return false
end

-- true: the option turns transmog off (so it is on now); false: it turns it on; nil: another option
local function TransmogOptionKind(name)
	local text = (name or ""):lower()
	if not HasAny(text, TRANSMOG_WORDS) then return nil end
	if HasAny(text, TRANSMOG_DISABLE) then return true end
	if HasAny(text, TRANSMOG_ENABLE) then return false end
	return nil
end

local transmogOptions = {} -- gossipOptionID -> state after picking it

local function SetTransmog(enabled)
	local c = AM:GetChar()
	if not c then return end
	c.transmogEnabled = enabled
	c.transmogScanned = time()
	AM:RefreshUI("characters")
end

AM:On("GOSSIP_SHOW", function()
	if not Ready() or not (C_GossipInfo and C_GossipInfo.GetOptions) then return end
	wipe(transmogOptions)
	for _, option in ipairs(C_GossipInfo.GetOptions() or {}) do
		local isOn = TransmogOptionKind(option.name)
		if isOn ~= nil then
			SetTransmog(isOn)
			if option.gossipOptionID then transmogOptions[option.gossipOptionID] = not isOn end
		end
	end
end)

-- Picking "enable" or "disable" changes it right away (the NPC may not show its options again)
if C_GossipInfo and C_GossipInfo.SelectOption then
	hooksecurefunc(C_GossipInfo, "SelectOption", function(optionID)
		local after = optionID and transmogOptions[optionID]
		if after ~= nil and Ready() then
			SetTransmog(after)
			wipe(transmogOptions)
		end
	end)
end

-- At logout the client already reports 0 for money, XP and rested XP, so only the
-- timestamp is saved here. Everything else is kept up to date by the events above.
AM:On("PLAYER_LOGOUT", function()
	if not Ready() then return end
	AM:GetChar().lastSeen = time()
	pcall(AM.ScanPosition, AM) -- kept only if the client still reports a position
end)
