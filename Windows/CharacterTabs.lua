-- AltMaster: side tabs of the Character Info window, like the game's Forever Character
-- window (Character, Buffs, Reputation, Skills, PvP, Currency, Statistics). The Character tab is
-- the gear (Windows/CharacterWindow.lua); the others show a list, rebuilt from what the
-- character recorded while it was played (Core/CharacterData.lua), in the gear's place, and a
-- summary in the right pane.
local _, AM = ...

-- Sizes of the game's lists (ReputationFrame, SkillsFrame, StatisticsFrame): header 28 (26 in
-- Statistics), sub-header 22, line 30 with a bar or 24 without, 3 between elements, 10 padding
local ROW_H, BAR_ROW_H, HEADER_H, SUB_H = 24, 30, 28, 22
local SPACING, PADDING = 3, 10
local BAR_W, BAR_H = 160, 29

-- Each list row's data carries its window (d.owner): there can be several windows
local TABS = {
	{ key = "character", label = CHARACTER_FRAME_TAB_CHARACTER or "Character" },
	{ key = "buffs", label = "Buffs", icon = "Interface\\ICONS\\Spell_Holy_WordFortitude" }, -- not in the game's window
	{ key = "reputation", label = CHARACTER_FRAME_TAB_REPUTATION or REPUTATION or "Reputation",
		icon = "Interface\\ICONS\\INV_SideTab_Reputation2_c60" },
	{ key = "skills", label = CHARACTER_FRAME_TAB_SKILLS or SKILLS or "Skills",
		icon = "Interface\\ICONS\\Ability_Racial_JackofAllTrades" },
	{ key = "pvp", label = CHARACTER_FRAME_TAB_PVP or PVP or "Player vs. Player" },
	{ key = "currency", label = CHARACTER_FRAME_TAB_CURRENCY or CURRENCY or "Currency",
		icon = "Interface\\ICONS\\INV_SideTab_Currency_c60" },
	{ key = "statistics", label = CHARACTER_FRAME_TAB_STATISTICS or STATISTICS or "Statistics",
		icon = "Interface\\ICONS\\INV_SideTab_Stats_c60" },
}

local PVP_ICON = {
	Alliance = "Interface\\ICONS\\INV_SideTab_Honor_Alliance_c60",
	Horde = "Interface\\ICONS\\INV_SideTab_Honor_Horde_c60",
}

local function TabDef(key)
	for _, t in ipairs(TABS) do
		if t.key == key then return t end
	end
end

local function Num(n)
	return AM.FormatNumber(n or 0)
end

---------------------------------------------------------------------------
-- List rows: "header", "bar" (label and a bar) or "value" (icon, label, value)
---------------------------------------------------------------------------
-- Every list is a tree like the game's: rows are
--   { kind = "header" }   top category: the game's header art, +/- on the right
--   { kind = "sub" }      sub-category: the open/closed arrow on the left (with a bar if it has one)
--   { kind = "entry" }    a line: name and a bar (bar=true) or a value (valueText)
-- depth places a row in the tree (header 0, its lines and sub-categories 1...), key names a
-- header (to open and close it), indent is the game's indent in pixels.
local function RowTooltip(row)
	local d = row.data
	if not d or not d.tooltip then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	d.tooltip(GameTooltip)
	GameTooltip:Show()
end

-- The bar of the game's Reputation and Skills lists (ColoredProgressBarTemplate)
local function CreateBar(parent)
	local bar = CreateFrame("Frame", nil, parent, "ColoredProgressBarTemplate")
	bar:SetSize(BAR_W, BAR_H)
	bar:SetPoint("RIGHT", -3, 0)
	return bar
end

local WHITE = { r = 1, g = 1, b = 1 }

local function SetBar(bar, d)
	local range = (d.max or 0) - (d.min or 0)
	local percent = d.full and 1 or (range > 0 and math.max(0, ((d.value or 0) - (d.min or 0)) / range) or 0)
	local color = d.color or WHITE
	bar:SetFillTextureByColorType(d.fill == "blue" and ColoredProgressBarMixin.ColorType.Blue or ColoredProgressBarMixin.ColorType.White)
	bar.Fill:SetVertexColor(color.r, color.g, color.b)
	bar:SetFillPercent(percent)
	bar.Text:SetText(d.barText or "")
end

local function Atlas(texture, atlas, useSize)
	return AM.SetAtlasOr(texture, atlas, useSize)
end

local function ShowHover(row, shown)
	local d = row.data
	if not d then return end
	if d.kind == "header" then
		row.headerHover:SetShown(shown)
	elseif d.kind == "entry" or d.bar then
		row.lineHover:SetAlpha(shown and 0.10 or 0)
	end
	if d.bar and d.hoverText then row.bar.Text:SetText(shown and d.hoverText or d.barText or "") end
end

local function Toggle(row)
	local d = row.data
	local f = d and d.owner
	if not d.key or not f then return end
	local collapsed = f.collapsed[f.mode]
	collapsed[d.key] = not collapsed[d.key] or nil
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	AM:CharacterWindowRefresh(f)
end

local function InitRow(row)
	-- AltMaster's own list look is not used here
	row.stripe:SetAlpha(0)
	row.highlight:SetAlpha(0)

	local content = CreateFrame("Frame", nil, row)
	row.content = content

	-- Header: the game's art, its highlight and the +/- state icon
	row.headerArt = content:CreateTexture(nil, "BACKGROUND")
	row.headerArt:SetAllPoints()
	if not Atlas(row.headerArt, "common-button-list-collapseExpand") then row.headerArt:SetColorTexture(1, 1, 1, 0.08) end
	row.headerHover = content:CreateTexture(nil, "ARTWORK") -- shown by hand: the row draws it
	row.headerHover:SetAllPoints()
	row.headerHover:SetBlendMode("ADD")
	row.headerHover:SetAlpha(0.3)
	if not Atlas(row.headerHover, "common-button-list-collapseExpand") then row.headerHover:SetColorTexture(1, 1, 1, 0.1) end
	row.headerHover:Hide()
	row.stateIcon = content:CreateTexture(nil, "BORDER")
	row.stateIcon:SetPoint("RIGHT", -8, -1)

	-- Line: the game's mouse-over highlight
	local hover = CreateFrame("Frame", nil, content)
	hover:SetAllPoints()
	hover:SetAlpha(0)
	local left = hover:CreateTexture(nil, "BACKGROUND")
	left:SetWidth(6)
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMLEFT")
	local right = hover:CreateTexture(nil, "BACKGROUND")
	right:SetWidth(6)
	right:SetPoint("TOPRIGHT")
	right:SetPoint("BOTTOMRIGHT")
	local middle = hover:CreateTexture(nil, "BACKGROUND")
	middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
	middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
	if Atlas(left, "charactercreate-customize-dropdown-linemouseover-side") then
		Atlas(right, "charactercreate-customize-dropdown-linemouseover-side")
		right:SetTexCoord(1, 0, 0, 1)
		Atlas(middle, "charactercreate-customize-dropdown-linemouseover-middle")
	else
		for _, t in ipairs({ left, right, middle }) do t:SetColorTexture(1, 1, 1, 0.6) end
	end
	row.lineHover = hover

	-- Sub-category: the open/closed arrow
	local toggle = CreateFrame("Button", nil, content)
	toggle:SetSize(20, 20)
	toggle:SetPoint("LEFT", 2, 0)
	toggle:SetNormalTexture("Interface\\Buttons\\UI-PlusButton-Up")
	toggle:SetPushedTexture("Interface\\Buttons\\UI-PlusButton-Down")
	toggle:SetHighlightTexture("Interface\\Buttons\\UI-PlusButton-Hilight", "ADD")
	toggle:SetScript("OnClick", function() Toggle(row) end)
	row.toggle = toggle

	row.icon = content:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(18, 18)
	row.name = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.value = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.value:SetPoint("RIGHT", -12, 0)
	row.value:SetJustifyH("RIGHT")
	row.value:SetWordWrap(false)
	row.bar = CreateBar(content)

	row:SetScript("OnEnter", function(self)
		ShowHover(self, true)
		RowTooltip(self)
	end)
	row:SetScript("OnLeave", function(self)
		ShowHover(self, false)
		GameTooltip_Hide()
	end)
	row:SetScript("OnClick", function(self, button)
		local d = self.data
		if button == "LeftButton" and d and (d.kind == "header" or d.kind == "sub") then Toggle(self) end
	end)
	-- The game moves the text by a pixel while the mouse button is down
	row:SetScript("OnMouseDown", function(self) self.content:AdjustPointsOffset(1, -1) end)
	row:SetScript("OnMouseUp", function(self) self.content:AdjustPointsOffset(-1, 1) end)
end

local function FillRow(row, d)
	row.data = d
	local f = d.owner
	local collapsed = f and f.collapsed[f.mode][d.key or ""]
	local content = row.content
	content:ClearAllPoints()
	content:SetPoint("TOPLEFT", PADDING + (d.indent or 0), 0)
	content:SetPoint("BOTTOMRIGHT", -PADDING, SPACING)

	local isHeader, isSub = d.kind == "header", d.kind == "sub"
	row.headerArt:SetShown(isHeader)
	row.headerHover:Hide()
	row.lineHover:SetAlpha(0)
	row.stateIcon:SetShown(isHeader)
	if isHeader then
		Atlas(row.stateIcon, collapsed and "common-button-list-plus" or "common-button-list-minus", true)
	end
	row.toggle:SetShown(isSub)
	if isSub then
		local closed = collapsed
		if not (Atlas(row.toggle:GetNormalTexture(), closed and "campaign_headericon_closed" or "campaign_headericon_open", true)
			and Atlas(row.toggle:GetPushedTexture(), closed and "campaign_headericon_closedpressed" or "campaign_headericon_openpressed", true)) then
			row.toggle:SetNormalTexture(closed and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
		end
	end

	-- Name: gold on a header, white elsewhere
	row.name:ClearAllPoints()
	row.name:SetFontObject(isHeader and "GameFontNormalLeft" or "GameFontHighlight")
	row.icon:SetShown(d.icon ~= nil)
	if isHeader then
		row.name:SetPoint("LEFT", 10, 0)
		row.name:SetPoint("RIGHT", row.stateIcon, "LEFT", -6, 0)
	elseif isSub then
		row.name:SetPoint("LEFT", row.toggle, "RIGHT", 4, 0)
	elseif d.icon then
		row.icon:SetPoint("LEFT", 2, 0)
		row.icon:SetTexture(d.icon)
		row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	else
		row.name:SetPoint("LEFT", 2, 0)
	end
	row.name:SetText(d.text or "")

	row.bar:SetShown(d.bar == true)
	row.value:SetShown(not isHeader and d.valueText ~= nil and not d.bar)
	if d.bar then
		SetBar(row.bar, d)
		if not isHeader then row.name:SetPoint("RIGHT", row.bar, "LEFT", -10, 0) end
	elseif not isHeader then
		row.value:SetText(d.valueText or "")
		if d.valueText then
			row.name:SetPoint("RIGHT", row.value, "LEFT", -10, 0)
		else
			row.name:SetPoint("RIGHT", -24, 0)
		end
	end
end

local function RowHeight(d)
	local h
	if d.kind == "header" then
		h = d.height or HEADER_H
	elseif d.kind == "sub" then
		h = d.bar and BAR_ROW_H or SUB_H
	else
		h = d.bar and BAR_ROW_H or ROW_H
	end
	return h + SPACING
end

-- The rows that are not inside a closed header
local function VisibleRows(rows, collapsed)
	local visible, open = {}, {}
	for _, d in ipairs(rows) do
		local depth = d.depth or 0
		local hidden = false
		for i = 0, depth - 1 do
			if open[i] == false then hidden = true break end
		end
		if d.kind == "header" or d.kind == "sub" then
			for i = depth, depth + 10 do open[i] = nil end
			open[depth] = not (hidden or collapsed[d.key or ""])
		end
		if not hidden then table.insert(visible, d) end
	end
	return visible
end

---------------------------------------------------------------------------
-- What each tab lists, and its summary in the right pane
---------------------------------------------------------------------------
local function StandingText(reaction, sex)
	local key = "FACTION_STANDING_LABEL" .. (reaction or 4)
	local ok, text = pcall(GetText, key, sex)
	return (ok and text) or _G[key] or "?"
end

local BUILD = {}

function BUILD.buffs(c)
	local buffs = AM.CharBuffs(c) -- Core/Buffs.lua
	if not buffs then return nil end
	local rows, lines = {}, {}
	for _, kind in ipairs(AM.BUFF_KINDS) do
		local count = 0
		for _, b in ipairs(buffs) do
			if b.kind == kind.key then
				if count == 0 then table.insert(rows, { kind = "header", depth = 0, key = kind.key, text = kind.label }) end
				count = count + 1
				table.insert(rows, { kind = "entry", depth = 1, indent = 2, icon = b.icon or 134400,
					text = b.name .. (b.count and (" (" .. b.count .. ")") or ""), valueText = AM.BuffTimeText(b.left),
					tooltip = function(tip)
						if not pcall(tip.SetSpellByID, tip, b.id) then tip:SetText(b.name, 1, 0.82, 0) end
						tip:AddLine(" ")
						tip:AddDoubleLine("Time left", b.left and AM.BuffTimeText(b.left) or "no time limit", 1, 0.82, 0, 1, 1, 1)
						if not AM:IsCurrent(c) and b.left then
							tip:AddLine("It stands still until the character logs in.", 0.6, 0.6, 0.6, true)
						end
					end })
			end
		end
		table.insert(lines, { kind.label, Num(count) })
	end
	return rows, { { title = TabDef("buffs").label, lines = lines } }
end

function BUILD.reputation(c)
	local data = c.reputation
	if not data then return nil end
	local rows, factions, exalted = {}, 0, 0
	local inSub = false
	for i, r in ipairs(data.rows) do
		local standing = StandingText(r.reaction, c.sex)
		local color = FACTION_BAR_COLORS and FACTION_BAR_COLORS[r.reaction or 4]
		local row
		if r.header and not r.child then
			-- Top category (indent 0)
			inSub = false
			row = { kind = "header", depth = 0, key = "h" .. i .. r.name, text = r.name }
		elseif r.header then
			-- Sub-category (indent 2), with a bar when it has its own reputation
			inSub = true
			row = { kind = "sub", depth = 1, indent = 2, key = "s" .. i .. r.name, text = r.name, bar = r.hasRep or nil }
		else
			-- A faction: inside a sub-category (indent 46) or directly in a category (indent 2)
			factions = factions + 1
			local under = r.child and inSub
			row = { kind = "entry", depth = under and 2 or 1, indent = under and 46 or 2, text = r.name, bar = true }
		end
		if row.bar then
			if (r.reaction or 0) >= 8 and not r.header then exalted = exalted + 1 end
			local current, total = (r.value or 0) - (r.min or 0), (r.max or 0) - (r.min or 0)
			local capped = (r.reaction or 0) >= (MAX_REPUTATION_REACTION or 8)
			row.min, row.max, row.value, row.full, row.color, row.barText = r.min, r.max, r.value, capped, color, standing
			row.hoverText = (not capped and total > 0) and string.format(REPUTATION_PROGRESS_FORMAT or "%s / %s", Num(current), Num(total)) or nil
			row.tooltip = function(tip)
				tip:SetText(r.name, 1, 0.82, 0)
				tip:AddLine(standing, color and color.r or 1, color and color.g or 1, color and color.b or 1)
				if total > 0 and not capped then tip:AddLine(string.format("%s / %s", Num(current), Num(total)), 1, 1, 1) end
				if r.atWar then tip:AddLine(AT_WAR or "At War", 1, 0.2, 0.2) end
			end
		end
		table.insert(rows, row)
	end
	return rows, { { title = TabDef("reputation").label, lines = {
		{ "Factions", Num(factions) },
		{ FACTION_STANDING_LABEL8 or "Exalted", Num(exalted) },
	} } }
end

function BUILD.skills(c)
	local data = c.skills
	if not data then return nil end
	local rows, count = {}, 0
	for i, s in ipairs(data.rows) do
		if s.header then
			table.insert(rows, { kind = "header", depth = 0, key = "h" .. i .. s.name, text = s.name })
		else
			count = count + 1
			local text
			if s.modifier then
				text = string.format("%d |cff20ff20(%+d)|r / %d", s.rank or 0, s.modifier, s.max or 0)
			else
				text = string.format("%d / %d", s.rank or 0, s.max or 0)
			end
			table.insert(rows, { kind = "entry", depth = 1, indent = 2, text = s.name, bar = true,
				min = 0, max = s.max, value = s.rank, fill = "blue", barText = text,
				tooltip = function(tip)
					tip:SetText(s.name, 1, 0.82, 0)
					tip:AddLine(text, 1, 1, 1)
				end })
		end
	end
	return rows, { { title = TabDef("skills").label, lines = {
		{ "Skills", Num(count) },
	} } }
end

function BUILD.currency(c)
	local data = c.currency
	if not data then return nil end
	local rows, count = {}, 0
	local headerDepth = -1
	for i, r in ipairs(data.rows) do
		local depth = math.max(0, r.depth or 0)
		if r.header then
			headerDepth = depth
			table.insert(rows, { kind = depth == 0 and "header" or "sub", depth = depth, indent = depth * 20,
				key = "h" .. i .. r.name, text = r.name })
		else
			count = count + 1
			local amount = Num(r.quantity)
			if r.max then amount = amount .. " |cff808080/ " .. Num(r.max) .. "|r" end
			local d = headerDepth + 1
			table.insert(rows, { kind = "entry", depth = d, indent = math.max(0, d - 1) * 20 + 2, text = r.name, icon = r.icon, valueText = amount,
				tooltip = function(tip)
					if r.id and tip.SetCurrencyByID then
						local ok = pcall(tip.SetCurrencyByID, tip, r.id, r.quantity)
						if ok then return end
					end
					tip:SetText(r.name, 1, 0.82, 0)
					tip:AddLine(amount, 1, 1, 1)
				end })
		end
	end
	return rows, { { title = TabDef("currency").label, lines = {
		{ "Currencies", Num(count) },
	} } }
end

function BUILD.pvp(c)
	local p = c.pvp
	if not p then return nil end
	local rows = {}
	local function Line(text, value) table.insert(rows, { kind = "entry", depth = 1, indent = 2, text = text, valueText = value }) end
	table.insert(rows, { kind = "header", depth = 0, key = "rank", text = "PvP Rank" })
	Line(RANK or "Rank", (p.rank and p.rank > 0) and string.format("%d - %s", p.rank, p.title or "") or (p.title or "-"))
	if p.threshold and p.threshold > 0 then
		table.insert(rows, { kind = "entry", depth = 1, indent = 2, text = "Progress", bar = true, min = 0, max = p.threshold, value = p.earned,
			color = { r = 0.9, g = 0.6, b = 0.1 }, barText = string.format("%s / %s", Num(p.earned), Num(p.threshold)) })
	end
	if p.maxRank and p.maxRank > 0 then Line("Highest rank this season", tostring(p.maxRank)) end
	if p.season and p.season > 0 then Line("Season", tostring(p.season)) end
	if p.kills or p.dishonorable then
		table.insert(rows, { kind = "header", depth = 0, key = "kills", text = "Kills" })
		Line(HONORABLE_KILLS or "Honorable Kills", Num(p.kills))
		Line(DISHONORABLE_KILLS or "Dishonorable Kills", Num(p.dishonorable))
	end
	return rows, { { title = TabDef("pvp").label, lines = {
		{ RANK or "Rank", (p.rank and p.rank > 0) and tostring(p.rank) or "-" },
	} } }
end

-- Like the game's StatisticsFrame: a tree (indent 20) of categories and sub-categories,
-- "--" for a statistic that is still 0
function BUILD.statistics(c)
	local data = c.statistics
	if not data then return nil end
	local rows, count = {}, 0
	for i, cat in ipairs(data.cats) do
		local depth = cat.child and 1 or 0
		if cat.child then
			table.insert(rows, { kind = "sub", depth = 1, indent = 20, key = "c" .. i .. cat.name, text = cat.name })
		else
			table.insert(rows, { kind = "header", depth = 0, height = 26, key = "c" .. i .. cat.name, text = cat.name })
		end
		for _, s in ipairs(cat.rows) do
			count = count + 1
			local value = s[2]
			local text = type(value) == "number" and tostring(value) or (value and tostring(value)) or "--"
			table.insert(rows, { kind = "entry", depth = depth + 1, indent = (depth + 1) * 20, text = s[1], valueText = text,
				tooltip = function(tip)
					tip:SetText(s[1], 1, 0.82, 0, 1, true)
					tip:AddLine(text, 1, 1, 1)
				end })
		end
	end
	return rows, { { title = TabDef("statistics").label, lines = {
		{ "Statistics", Num(count) },
	} } }
end

---------------------------------------------------------------------------
-- Character tab, right pane: the recorded stats or the Equipment Manager sets, chosen
-- with the small tabs on the stone header (the game's PaperDollSidebarTabs)
---------------------------------------------------------------------------
local SIDEBAR_TEXTURE = "Interface\\PaperDollInfoFrame\\PaperDollSidebarTabs"

local function StatSections(c)
	local sections = {}
	local enabled = AM:ModuleEnabled("general")
	local data = enabled and c.stats or nil
	for _, cat in ipairs(data and data.cats or {}) do
		local lines = {}
		for _, line in ipairs(cat.lines) do
			table.insert(lines, { line.label or "?", line.value or "", tip = line, atlas = line.atlas })
		end
		table.insert(sections, { title = cat.name or "?", lines = lines })
	end
	if not data then
		local text = not enabled and "General module off"
			or (AM:IsCurrent(c) and "Being recorded..." or "Log in once to record")
		table.insert(sections, { title = STATS_LABEL and STATS_LABEL:gsub(":%s*$", "") or "Stats", lines = { { "Stats", text } } })
	end
	return sections
end

local function ItemText(itemID)
	local name, _, quality = AM.ItemInfo(itemID)
	local color = quality and ITEM_QUALITY_COLORS[quality]
	name = name or ("Item #" .. itemID)
	return color and (color.hex .. name .. "|r") or name
end

local function SetSections(f, c)
	local enabled = AM:ModuleEnabled("inventory")
	local data = enabled and c.equipSets or nil
	local title = EQUIPMENT_MANAGER or "Equipment Manager"
	if not data then
		local text = not enabled and "Inventory module off"
			or (AM:IsCurrent(c) and "Being recorded..." or "Log in once to record")
		return { { title = title, lines = { { "Sets", text } } } }
	end
	if #data.sets == 0 then return { { title = title, lines = { { "Sets", "None saved" } } } } end
	local cards = {}
	for _, set in ipairs(data.sets) do
		local selected = f.previewSet == set.name
		local items = {}
		for slot = 1, 19 do
			local id = set.items[slot]
			if id and id > 1 then table.insert(items, ItemText(id)) end -- 1: slot the set leaves alone
		end
		table.insert(cards, {
			name = set.name,
			icon = set.icon or 134400,
			equipped = set.equipped,
			selected = selected,
			items = #items > 0 and table.concat(items, "\n") or "No items",
			missing = set.numLost and string.format("%d items are not in this character's bags or bank.", set.numLost) or nil,
			hint = selected and "Click: back to the gear being worn" or "Click: show this set in the window",
			-- Only shown (Windows/CharacterWindow.lua, ShownGear): nothing is equipped
			onClick = function()
				PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
				f.previewSet = not selected and set.name or nil
				AM:CharacterWindowRefresh(f)
			end,
		})
	end
	return { { cards = cards } }
end

local SIDEBARS = {
	{ key = "stats", label = STAT_CATEGORY_ATTRIBUTES or PAPERDOLL_SIDEBAR_STATS or "Character Stats" },
	{ key = "sets", label = EQUIPMENT_MANAGER or "Equipment Manager",
		coords = { 0.01562500, 0.53125000, 0.46875000, 0.60546875 } },
}

local function CreateSidebarTab(parent, def, onClick)
	local tab = CreateFrame("CheckButton", nil, parent)
	tab:SetSize(42, 42)
	tab.Icon = tab:CreateTexture(nil, "BACKGROUND")
	tab.Icon:SetSize(36, 33)
	tab.Icon:SetPoint("CENTER")
	if def.coords then
		tab.Icon:SetTexture(SIDEBAR_TEXTURE)
		tab.Icon:SetTexCoord(unpack(def.coords))
		tab.Icon:SetSize(42, 42)
	end
	local border = tab:CreateTexture(nil, "BORDER")
	border:SetPoint("CENTER")
	if not Atlas(border, "UI-Character-Info-StatTab", true) then border:Hide() end
	local checked = tab:CreateTexture(nil, "OVERLAY")
	checked:SetPoint("CENTER")
	if Atlas(checked, "UI-Character-Info-StatTab-Selected", true) then
		tab:SetCheckedTexture(checked)
	else
		tab:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight", "ADD")
	end
	tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	tab:GetHighlightTexture():SetAllPoints(tab.Icon)
	tab:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
		onClick()
	end)
	tab:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(def.label, 1, 1, 1)
		GameTooltip:Show()
	end)
	tab:SetScript("OnLeave", GameTooltip_Hide)
	return tab
end

local function CreateSidebar(f)
	f.sidebar = "stats"
	f.SidebarTabs = {}
	local holder = CreateFrame("Frame", nil, f.RightPane)
	holder:SetSize(84, 42)
	holder:SetPoint("CENTER", f.RightPane.Stone, "CENTER", 0, 0)
	holder:SetFrameLevel(f.Stats:GetFrameLevel() + 5)
	for i, def in ipairs(SIDEBARS) do
		local tab = CreateSidebarTab(holder, def, function()
			f.sidebar = def.key
			if f.Stats.Content.amScroll then f.Stats.Content.amScroll:SetVerticalScroll(0) end
			AM:CharacterWindowRefresh(f)
		end)
		tab.amKey = def.key
		tab:SetPoint("LEFT", (i - 1) * 42, 0)
		table.insert(f.SidebarTabs, tab)
	end
	f.Sidebar = holder
end

---------------------------------------------------------------------------
-- Tabs and page
---------------------------------------------------------------------------
local function SetSidebarIcons(f, c)
	local tab = f.SidebarTabs and f.SidebarTabs[1]
	if not tab then return end
	if AM:IsCurrent(c) then
		SetPortraitTexture(tab.Icon, "player")
		tab.Icon:SetTexCoord(0.03125, 0.96875, 0.03125, 0.96875)
	else
		AM.SetCharacterFace(tab.Icon, c)
	end
	tab.Icon:SetSize(36, 33)
end

local function SetTabIcons(f, c)
	for _, tab in ipairs(f.ModeTabs) do
		local key = tab.amKey
		if key == "character" then
			if AM:IsCurrent(c) then
				tab.fillToInterior = true
				SetPortraitTexture(tab.Icon, "player")
				tab:UpdateIconInterior()
			else
				-- Race face (an atlas) or class icon: their own texture coordinates
				tab.fillToInterior = false
				tab.Icon:SetSize(44, 44)
				AM.SetCharacterFace(tab.Icon, c)
			end
		elseif key == "pvp" then
			tab.Icon:SetTexture(PVP_ICON[c.faction or ""] or PVP_ICON.Alliance)
		end
	end
end

function AM.CreateCharacterTabs(f)
	-- In the title bar, left of the close button (the title is centered, the level in the strip)
	f.Recorded = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.Recorded:SetPoint("RIGHT", f.CloseButton, "LEFT", -2, 0)
	f.Recorded:SetJustifyH("RIGHT")
	f.mode = "character"
	-- Closed categories, per tab (kept while the game runs)
	f.collapsed = {}
	for _, def in ipairs(TABS) do f.collapsed[def.key] = {} end
	f.ModeTabs = {}
	local previous
	for _, def in ipairs(TABS) do
		local tab = AM.CreateSideTab(f, def.icon, def.label, function()
			f.mode = def.key
			AM:CharacterWindowRefresh(f)
		end)
		tab.amKey = def.key
		if previous then
			tab:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -2)
		else
			tab:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, -30)
		end
		previous = tab
		table.insert(f.ModeTabs, tab)
	end
	f:SetClampRectInsets(0, -math.floor(previous:GetWidth()), 0, 0)

	-- The list, in the gear's place below the level strip
	local page = CreateFrame("Frame", nil, f.LeftPane)
	page:SetPoint("TOPLEFT", f.Strip, "BOTTOMLEFT", 8, -6)
	page:SetPoint("BOTTOMRIGHT", f.LeftPane, "BOTTOMRIGHT", -26, 10)
	page:SetFrameLevel(f.Items:GetFrameLevel() + 2)
	page:Hide()
	page.list = AM.CreateScrollList(page, ROW_H, InitRow, FillRow, RowHeight)
	page.list:SetPoint("TOPLEFT", 0, -PADDING)
	page.list:SetPoint("BOTTOMRIGHT", 0, PADDING)
	-- The game's lines above and below its lists
	for _, point in ipairs({ "TOP", "BOTTOM" }) do
		local line = page:CreateTexture(nil, "OVERLAY")
		line:SetPoint("CENTER", page, point, 0, 0)
		if not Atlas(line, "UI-Character-Info-ScrollLine-Long", true) then line:Hide() end
	end
	page.empty = page:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	page.empty:SetPoint("CENTER", 0, 20)
	page.empty:SetWidth(320)
	page.empty:SetWordWrap(true)
	f.Page = page

	CreateSidebar(f)
end

function AM.CharacterTabTitle(f, c)
	local def = f.mode and f.mode ~= "character" and TabDef(f.mode)
	return def and def.label or c.name or "?"
end

function AM.RefreshCharacterTab(f, c, FillStats)
	if not f.ModeTabs then return end
	for _, tab in ipairs(f.ModeTabs) do tab:SetChecked(tab.amKey == f.mode) end
	SetTabIcons(f, c)

	local listMode = f.mode ~= "character"
	-- When what is shown was recorded, at the top of the window (stats, sets or the tab's list;
	-- the gear when the stats are not recorded yet)
	local data
	if listMode then
		data = c[f.mode]
	elseif f.sidebar == "sets" then
		data = c.equipSets
	else
		data = c.stats or (c.equipScanned and { scanned = c.equipScanned })
	end
	local module = not listMode and f.sidebar == "sets" and "inventory" or "general"
	if not AM:ModuleEnabled(module) then
		f.Recorded:SetText("")
	elseif AM:IsCurrent(c) then
		f.Recorded:SetText("|cff20ff20Live|r")
	elseif data and data.scanned then
		f.Recorded:SetText("Recorded " .. AM.FormatAgo(data.scanned))
	else
		f.Recorded:SetText("Not recorded yet")
	end

	f.Scene:SetShown(not listMode)
	f.Items:SetShown(not listMode)
	f.Page:SetShown(listMode)
	-- The stone header holds the stats/sets tabs on the Character tab, the name on the others
	f.Sidebar:SetShown(not listMode)
	f.RightPane.Name:SetShown(listMode)
	if f.lastMode ~= f.mode and f.Stats.Content.amScroll then f.Stats.Content.amScroll:SetVerticalScroll(0) end
	f.lastMode = f.mode
	if not listMode then
		for _, tab in ipairs(f.SidebarTabs) do tab:SetChecked(tab.amKey == f.sidebar) end
		SetSidebarIcons(f, c)
		FillStats(f.Stats.Content, f.sidebar == "sets" and SetSections(f, c) or StatSections(c))
		return
	end

	local rows, summary
	if AM:ModuleEnabled("general") then rows, summary = BUILD[f.mode](c) end
	if rows then
		for _, d in ipairs(rows) do d.owner = f end
	end
	f.Page.list:SetList(rows and VisibleRows(rows, f.collapsed[f.mode]) or {})
	f.Page.empty:SetShown(rows == nil or #rows == 0)
	if not rows then
		if not AM:ModuleEnabled("general") then
			f.Page.empty:SetText("The General module is turned off.\nTurn it on in AltMaster's Settings to see this.")
		elseif AM:IsCurrent(c) then
			f.Page.empty:SetText("Being recorded... it appears in a few seconds.")
		else
			f.Page.empty:SetText(string.format("Not recorded yet.\nLog in with %s once to record it.", c.name or "this character"))
		end
	elseif #rows == 0 then
		f.Page.empty:SetText(f.mode == "buffs" and "No active buffs." or "Nothing to show.")
	end
	FillStats(f.Stats.Content, summary or { { title = TabDef(f.mode).label, lines = {} } })
end
