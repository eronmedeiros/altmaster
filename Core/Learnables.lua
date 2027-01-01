-- AltMaster: items that teach something outside the profession window, or that need the Mages'
-- Comprehension skill, and what each character already learned from them:
--   c.taught = { scanned=, spells = { [spellID] = true } }
-- Part of the Professions module. The game only tells which spells the logged-in character
-- knows, so they are recorded while each character is played. IDs come from the Forever client data.
local _, AM = ...
local S = AM.SKILL

-- Class books: item -> class that can read it and the spell it teaches
AM.CLASS_BOOKS = {}
local function Books(class, list)
	for itemID, spellID in pairs(list) do
		AM.CLASS_BOOKS[itemID] = { class = class, spell = spellID }
	end
end

Books("DRUID", {
	[17682] = 21849, [17683] = 21850, -- Gift of the Wild I, II
	[21294] = 25297, -- Healing Touch XI
	[21295] = 25298, -- Starfire VII
	[21296] = 25299, -- Rejuvenation XI
	[24101] = 31018, -- Ferocious Bite V
})
Books("HUNTER", {
	[16665] = 19801,   -- Tranquilizing Shot
	[21306] = 25295,   -- Serpent Sting IX
	[21307] = 25296,   -- Aspect of the Hawk VII
	[237041] = 1221404, -- Enchanted Flare
})
Books("MAGE", {
	[4142] = 28272,  -- Polymorph: Pig
	[4144] = 28270,  -- Polymorph: Cow
	[22739] = 28271, -- Polymorph: Turtle
	[18600] = 23028, -- Arcane Brilliance
	[21214] = 25304, -- Frostbolt XI
	[21279] = 25306, -- Fireball XII
	[21280] = 25345, -- Arcane Missiles VIII
	[22890] = 28609, -- Frost Ward V
	[22897] = 28612, -- Conjure Food VII
})
Books("PALADIN", {
	[21288] = 25290, -- Blessing of Wisdom VI
	[21289] = 25291, -- Blessing of Might VII
	[21290] = 25292, -- Holy Light IX
})
Books("PRIEST", {
	[17413] = 21562, [17414] = 21564, -- Prayer of Fortitude I, II
	[21284] = 25314, -- Greater Heal V
	[21285] = 25315, -- Renew X
	[21287] = 25316, -- Prayer of Healing V
	[22393] = 27683, -- Prayer of Shadow Protection
})
Books("ROGUE", {
	[21300] = 25300, -- Backstab IX
	[21302] = 25347, -- Deadly Poison V
	[21303] = 25302, -- Feint V
	[24102] = 31016, -- Eviscerate IX
})
Books("SHAMAN", {
	[21291] = 25357, -- Healing Wave X
	[21292] = 25361, -- Strength of Earth Totem V
	[21293] = 25359, -- Grace of Air Totem III
	[23320] = 29228, -- Flame Shock VI
})
Books("WARLOCK", {
	[4213] = 18540,  -- Ritual of Doom
	[9214] = 1122,   -- Inferno
	[21281] = 25307, -- Shadow Bolt X
	[21282] = 25309, -- Immolate VIII
	[21283] = 25311, -- Corruption VII
	[22891] = 28610, -- Shadow Ward IV
})
Books("WARRIOR", {
	[21297] = 25286, -- Heroic Strike IX
	[21298] = 25289, -- Battle Shout VII
	[21299] = 25288, -- Revenge VI
})

-- Blueprints of the gathering professions. The game files them as plain books, with no profession.
AM.BLUEPRINTS = {
	[273097] = { skill = S.MINING, spell = 1262975 },    -- Rock Garden
	[273122] = { skill = S.MINING, spell = 1263071 },    -- Molten Foundry
	[273106] = { skill = S.HERBALISM, spell = 1262980 }, -- Greenhouse
	[273120] = { skill = S.HERBALISM, spell = 1263070 }, -- Seed Hybridizer
	[273098] = { skill = S.SKINNING, spell = 1262985 },  -- Field Guide
	[273109] = { skill = S.SKINNING, spell = 1262982 },  -- Trapper's Workbench
}

-- Books that raise the maximum skill of a profession instead of teaching a recipe:
-- item -> the maximum skill a character has once it has read the book
AM.RANK_BOOKS = {
	[16072] = 225, -- Expert Cookbook
	[16083] = 225, -- Expert Fishing - The Bass and You
	[16084] = 225, -- Expert First Aid - Under Wraps
}

-- Recipe items not named after what they teach ("Recipe: Transmute Iron to Gold" teaches
-- "Transmute: Iron to Gold"), so they cannot be matched by name: item -> recipes taught
AM.RECIPE_SPELLS = {
	-- Alchemy
	[3832] = { 3453 },   -- Elixir of Detect Lesser Invisibility
	[6211] = { 3188 },   -- Elixir of Ogre's Strength
	[9298] = { 11472 },  -- Elixir of Giants
	[9304] = { 11479 },  -- Transmute Iron to Gold
	[9305] = { 11480 },  -- Transmute Mithril to Truesilver
	[12958] = { 17187 }, -- Transmute Arcanite
	[13478] = { 17554 }, -- Elixir of Superior Defense
	[13482] = { 17559 }, -- Transmute Air to Fire
	[13483] = { 17560 }, -- Transmute Fire to Earth
	[13484] = { 17561 }, -- Transmute Earth to Water
	[13485] = { 17562 }, -- Transmute Water to Air
	[13486] = { 17563 }, -- Transmute Undeath to Water
	[13487] = { 17564 }, -- Transmute Water to Undeath
	[13488] = { 17565 }, -- Transmute Life to Earth
	[13489] = { 17566 }, -- Transmute Earth to Life
	[20012] = { 24366 }, -- Greater Dreamless Sleep
	[20761] = { 25146 }, -- Transmute Elemental Fire
	[215163] = { 435971 }, -- Mildly-Irradiated Rejuvenation Potion
	[284871] = { 1317279 }, -- Transmute Legionite
	-- Blacksmithing
	[228118] = { 16741 }, -- Stronger-hold Gauntlets
	[251433] = { 1252330 }, -- Officer's Wristguard
	[251434] = { 1252331 }, -- Sentinel's Wristguard
	[251435] = { 1252332 }, -- Warder's Wristguard
	[251436] = { 1252333 }, -- Prefect's Wristguard
	-- Cooking
	[239021] = { 1225762, 1225763 }, -- Carrie's Cookbook: Specklefin Feast, Grand Lobster Banquet
	-- Enchanting
	[6343] = { 7451 },   -- Imbue Chest - Spirit
	[6345] = { 7771 },   -- Imbue Cloak - Protection
	[19447] = { 23802 }, -- Enchant Bracer - Healing
	[215141] = { 439156 }, -- Enchanted Sigil: Innovation
	[228979] = { 463866 }, -- Enchanted Sigil: Flowing Waters
	[274391] = { 1219577 }, -- Enchant Off Hand - Superior Intellect
	[274392] = { 1219578 }, -- Enchant Off Hand - Excellent Spirit
	[274393] = { 1219579 }, -- Enchant Off Hand - Wisdom
	-- Engineering
	[215156] = { 435960 }, -- Hyperconductive Goldwrap
	[264233] = { 1266936 }, -- Dimensional Transporter: Mt. Hyjal
}

-- Untranslated scrolls ("Scroll: CWAL"): item -> Comprehension skill needed to decipher it
AM.COMPREHENSION = 3012 -- skill line
AM.COMPREHENSION_SCROLLS = {
	[211780] = 1, [211785] = 1, [211786] = 1, [211787] = 1,
	[211784] = 15, [211853] = 15, [211854] = 15, [211855] = 15,
	[213543] = 50, [213544] = 50, [213545] = 50, [213546] = 50, [213547] = 50,
	[281015] = 175, [281016] = 175, [281017] = 175, [281018] = 175,
}

---------------------------------------------------------------------------
-- Recording
---------------------------------------------------------------------------
local function KnowsSpell(spellID)
	if C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(spellID) then return true end
	return IsPlayerSpell ~= nil and IsPlayerSpell(spellID) or false
end

local function KnowsRecipe(spellID)
	if KnowsSpell(spellID) then return true end
	local info = C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo and C_TradeSkillUI.GetRecipeInfo(spellID)
	return info ~= nil and info.learned == true
end

function AM:ScanTaught()
	if not self.playerGUID then return end
	local c = self:GetChar()
	if not c then return end
	local spells = {}
	for _, book in pairs(self.CLASS_BOOKS) do
		if book.class == c.class and KnowsSpell(book.spell) then spells[book.spell] = true end
	end
	-- The client may not have the recipes of a profession loaded: one seen as learned stays
	-- learned for as long as the character has the profession
	local old = c.taught and c.taught.spells or {}
	for _, blueprint in pairs(self.BLUEPRINTS) do
		if c.profs and c.profs[blueprint.skill] and (old[blueprint.spell] or KnowsRecipe(blueprint.spell)) then
			spells[blueprint.spell] = true
		end
	end
	c.taught = { scanned = time(), spells = spells }
end

-- PLAYER_LOGIN: later than the profession scan, which the blueprints need
AM:On("PLAYER_LOGIN", function()
	C_Timer.After(5, function() AM:ScanTaught() end)
end)
for _, ev in ipairs({ "SPELLS_CHANGED", "NEW_RECIPE_LEARNED", "TRADE_SKILL_LIST_UPDATE" }) do
	AM:On(ev, function()
		if AM.playerGUID then AM:Debounce("taught", 2, function() AM:ScanTaught() end) end
	end)
end
