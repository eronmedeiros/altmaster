-- AltMaster: window with the quests of one cell of the Quests tab (UI/Quests.lua): the sequences on
-- the left, and on the right the selected quest: its state, what it needs, and where it starts and ends.
local _, AM = ...

local FRAME_W, FRAME_H = 800, 540
local LIST_W = 400
local ROW_H = 22

local frame
local GOLD, GREY = "|cffffd100", "|cff808080"

local STATES = {
	done = { icon = "Interface\\RaidFrame\\ReadyCheck-Ready", color = "|cff20ff20", text = "Done" },
	ready = { icon = "Interface\\GossipFrame\\ActiveQuestIcon", color = "|cffffd100", text = "Ready to turn in" },
	log = { icon = "Interface\\GossipFrame\\IncompleteQuestIcon", color = "|cffffffff", text = "In progress" },
	available = { icon = "Interface\\GossipFrame\\AvailableQuestIcon", color = "|cffffd100", text = "Can be started now" },
	locked = { icon = "Interface\\PetBattles\\PetBattle-LockIcon", color = "|cffb0b0b0", text = "Needs something first" },
	level = { icon = "Interface\\GossipFrame\\AvailableQuestIcon", grey = true, color = "|cff808080", text = "Level too low" },
	gone = { icon = "Interface\\RaidFrame\\ReadyCheck-NotReady", grey = true, color = "|cff808080", text = "Can no longer be taken" },
}

---------------------------------------------------------------------------
-- Sequences (left)
---------------------------------------------------------------------------
local function InitRow(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(16, 16)
	row.icon:SetPoint("LEFT", 16, 0)
	row.right = AM.CreateText(row, "GameFontHighlightSmall", "RIGHT", 46)
	row.right:SetPoint("RIGHT", -6, 0)
	row.text = AM.CreateText(row, "GameFontHighlight", "LEFT")
	row:SetScript("OnClick", function(self)
		if not self.data.step then return end
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		frame.selected = self.data.step.id
		AM:QuestWindowRefresh()
	end)
end

local function FillRow(row, data)
	row.data = data
	row.text:ClearAllPoints()
	row.text:SetPoint("RIGHT", row.right, "LEFT", -4, 0)
	row.icon:SetShown(data.step ~= nil)
	row.selected:SetShown(data.step ~= nil and data.step.id == frame.selected)
	if not data.step then
		row.text:SetFontObject("GameFontNormal")
		row.text:SetPoint("LEFT", 6, 0)
		row.text:SetText(data.name)
		row.right:SetText(data.total and string.format("%s%d/%d|r", data.done == data.total and "|cff20ff20" or GOLD, data.done, data.total) or "")
		return
	end
	local q, state = AM.GetQuest(data.step.id), STATES[data.state]
	row.icon:SetTexture(state.icon)
	row.icon:SetDesaturated(state.grey or false)
	row.icon:SetAlpha(state.grey and 0.6 or 1)
	row.text:SetFontObject("GameFontHighlight")
	row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	local note = data.step.before and " |cff808080(prerequisite)|r" or AM.QuestIsOptional(q.id) and " |cff808080(optional)|r" or ""
	local dim = note ~= "" or data.state == "level" or data.state == "gone"
	row.text:SetText((dim and GREY .. q.name .. "|r" or q.name) .. note)
	row.right:SetText(q.minLevel > 1 and (data.state == "level" and "|cffff4040" or GREY) .. "Lvl " .. q.minLevel .. "|r" or "")
end

-- The rows of the list, and the quest selected when the window opens: the first one to do now
local function BuildRows(ctx, key)
	local rows, singles, start, fallback = {}, {}, nil, nil
	local function AddStep(step)
		local state = AM.QuestState(ctx, step.id)
		table.insert(rows, { step = step, state = state })
		fallback = fallback or step.id
		if not start and (state == "ready" or state == "log" or state == "available") and not AM.QuestIsOptional(step.id) then
			start = step.id
		end
	end
	local alone = { done = 0, total = 0 }
	for _, sequence in ipairs(AM.QuestSequences(ctx, key)) do
		if #sequence.steps == 1 then
			table.insert(singles, sequence.steps[1])
			alone.done, alone.total = alone.done + sequence.count.done, alone.total + sequence.count.total
		else
			table.insert(rows, { name = sequence.name, done = sequence.count.done, total = sequence.count.total })
			for _, step in ipairs(sequence.steps) do AddStep(step) end
		end
	end
	if #singles > 0 then
		table.insert(rows, { name = #rows > 0 and "Other quests" or "Quests", done = alone.done, total = alone.total })
		for _, step in ipairs(singles) do AddStep(step) end
	end
	return rows, start or fallback
end

---------------------------------------------------------------------------
-- Selected quest (right)
---------------------------------------------------------------------------
local function PlaceText(place)
	if not place then return GREY .. "Not known by Questie|r" end
	local text = place.name or "?"
	if place.item then text = text .. " " .. GREY .. "(item" .. (place.from and ", from " .. place.from or "") .. ")|r" end
	if place.area then
		text = text .. "\n" .. place.area
		if place.mapID and not place.inside then text = string.format("%s %s(%.0f, %.0f)|r", text, GREY, place.x, place.y) end
	end
	return text
end

local function MapTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine("Show on Map")
	GameTooltip:AddLine(self.place.inside and "Opens the world map with a pin at the entrance of the dungeon." or "Opens the world map with a pin at this place.", 1, 1, 1, true)
	GameTooltip:Show()
end

local function FillDetails(ctx)
	local details = frame.details
	local id = frame.selected
	local q = id and AM.GetQuest(id)
	details:SetShown(q ~= nil)
	if not q then return end
	local state = AM.QuestState(ctx, id)
	local parts = {}
	local function Part(label, text) table.insert(parts, GOLD .. label .. "|r\n" .. text) end

	Part("Status", STATES[state].color .. STATES[state].text .. "|r"
		.. (AM.QuestIsOptional(id) and "\n" .. GREY .. "Optional: it only leads to another quest, and is not counted.|r" or ""))
	local level = string.format("%s%d|r", ctx.level < q.minLevel and "|cffff4040" or "|cffffffff", q.minLevel)
	Part("Level", "Required: " .. level .. (q.level > 0 and "   Quest: " .. q.level or ""))
	if state ~= "done" and state ~= "gone" then
		local needs = {}
		for _, need in ipairs(AM.QuestNeeds(ctx, id)) do
			table.insert(needs, (need.met and "|cff20ff20" or "|cffff4040") .. need.text .. "|r"
				.. (need.tag and " " .. GREY .. "(" .. need.tag .. ")|r" or ""))
		end
		if #needs > 0 then Part("Needs", table.concat(needs, "\n")) end
	end
	local starts = AM.QuestPlace(id, "startedBy", ctx.char.faction)
	Part("Starts at", PlaceText(starts))
	local ends = AM.QuestPlace(id, "finishedBy", ctx.char.faction)
	Part("Ends at", PlaceText(ends))
	local objective = AM.QuestObjective(id)
	if objective then Part("Objective", objective) end

	details.title:SetText(q.name)
	details.body:SetText(table.concat(parts, "\n\n"))
	details.page:Layout()
	if details.shownID ~= id then
		details.shownID = id
		details.page.scroll:SetVerticalScroll(0)
	end
	-- A quest in the log: where it ends. Otherwise where it starts
	local place = (state == "log" or state == "ready") and ends or starts
	details.map.place = place
	details.map:SetText((state == "log" or state == "ready") and "Show End on Map" or "Show Start on Map")
	details.map:SetEnabled(place ~= nil and place.mapID ~= nil)
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function CreateQuestWindow()
	local f = AM.CreateChildWindow("AltMasterQuestFrame", FRAME_W, FRAME_H, "quests")
	frame = f
	f.info = AM.CreateText(f, "GameFontHighlight", "LEFT")
	f.info:SetPoint("TOPLEFT", 66, -36)

	local left = AM.CreateInset(f)
	left:SetPoint("TOPLEFT", 8, -62)
	left:SetPoint("BOTTOMLEFT", 8, 8)
	left:SetWidth(LIST_W)
	f.list = AM.CreateScrollList(left, ROW_H, InitRow, FillRow)
	f.list:SetPoint("TOPLEFT", 5, -5)
	f.list:SetPoint("BOTTOMRIGHT", -22, 5)

	local right = AM.CreateInset(f)
	right:SetPoint("TOPLEFT", left, "TOPRIGHT", 4, 0)
	right:SetPoint("BOTTOMRIGHT", -8, 8)
	local details = CreateFrame("Frame", nil, right)
	details:SetPoint("TOPLEFT", 0, 0)
	details:SetPoint("BOTTOMRIGHT", 0, 36)
	details.page = AM.CreateScrollPage(details)
	details.page.padding = 10
	details.title = AM.CreateParagraph("GameFontNormalLarge")
	details.page:Add(details.title, { gap = 2, fill = true })
	details.body = AM.CreateParagraph("GameFontHighlight")
	details.body:SetSpacing(2)
	details.page:Add(details.body, { gap = 12, fill = true })
	details.map = AM.CreateButton(details, "", 170, function(self)
		if self.place and self.place.mapID then AM:ShowPlaceOnMap(self.place.mapID, self.place.x, self.place.y) end
	end)
	details.map:SetPoint("BOTTOM", right, "BOTTOM", 0, 9)
	details.map:SetScript("OnEnter", MapTooltip)
	details.map:SetScript("OnLeave", GameTooltip_Hide)
	f.details = details
end

function AM:QuestWindowRefresh()
	if not frame or not frame:IsShown() then return end
	local c = self:GetChar(frame.guid)
	local ctx = c and self.QuestContext(c)
	if not ctx or not self:ModuleEnabled("quests") then frame:Hide() return end
	frame:SetTitle(frame.group.name .. " - " .. (c.name or "?"))
	self.SetClassIcon(frame:GetPortrait(), c.class)
	local s = self.QuestSummary(ctx, frame.group.key)
	frame.info:SetText(string.format("%s  Lvl %s   %s%d of %d quests done|r", self.ColoredName(c), c.level or "?",
		s.done == s.total and "|cff20ff20" or GOLD, s.done, s.total))
	local rows, start = BuildRows(ctx, frame.group.key)
	frame.selected = frame.selected or start
	frame.list:SetList(rows)
	FillDetails(ctx)
end

-- group: one of AM.QuestGroups(). The same cell again closes the window.
function AM:ShowQuestWindow(c, group)
	if not frame then CreateQuestWindow() end
	if frame:IsShown() and frame.guid == c.guid and frame.group.key == group.key then frame:Hide() return end
	frame.guid, frame.group, frame.selected = c.guid, group, nil
	frame:Show()
	frame:Raise()
	self:QuestWindowRefresh()
end
