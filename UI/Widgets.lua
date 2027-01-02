-- AltMaster: reusable UI widgets (Blizzard UI style)
local _, AM = ...

AM.ROW_HEIGHT = 24

---------------------------------------------------------------------------
-- Atlas helper
---------------------------------------------------------------------------
-- Sets an atlas when the client has it; otherwise runs fallback(texture), if given.
-- Returns whether the atlas was set.
function AM.SetAtlasOr(texture, atlas, useAtlasSize, fallback)
	if atlas and C_Texture.GetAtlasInfo(atlas) then
		texture:SetAtlas(atlas, useAtlasSize)
		return true
	end
	if fallback then fallback(texture) end
	return false
end

-- Draws an atlas over a region in pieces, so its ends (capX) and corners (capX, capY) keep their
-- shape at any size; without capY only the width is split. Returns the textures; none when the
-- client does not have the atlas.
function AM.DrawSliced(parent, layer, region, atlas, capX, capY)
	local info = C_Texture.GetAtlasInfo(atlas)
	local file = info and (info.file or info.filename)
	if not file then return {} end
	capY = capY or 0
	local l, r, t, b = info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
	local u, v = (r - l) * capX / info.width, (b - t) * capY / info.height
	-- Each piece: from / to edge of the region, offset from that edge, texture coordinates
	local columns = {
		{ "LEFT", 0, "LEFT", capX, l, l + u },
		{ "LEFT", capX, "RIGHT", -capX, l + u, r - u },
		{ "RIGHT", -capX, "RIGHT", 0, r - u, r },
	}
	local rows = capY == 0 and { { "TOP", 0, "BOTTOM", 0, t, b } } or {
		{ "TOP", 0, "TOP", -capY, t, t + v },
		{ "TOP", -capY, "BOTTOM", capY, t + v, b - v },
		{ "BOTTOM", capY, "BOTTOM", 0, b - v, b },
	}
	local pieces = {}
	for _, y in ipairs(rows) do
		for _, x in ipairs(columns) do
			local texture = parent:CreateTexture(nil, layer)
			texture:SetTexture(file)
			texture:SetTexCoord(x[5], x[6], y[5], y[6])
			texture:SetPoint("TOPLEFT", region, y[1] .. x[1], x[2], y[2])
			texture:SetPoint("BOTTOMRIGHT", region, y[3] .. x[3], x[4], y[4])
			table.insert(pieces, texture)
		end
	end
	return pieces
end

-- Name of a font object, or of the fallback when the client does not have it
function AM.FontOr(name, fallback)
	return _G[name] and name or fallback
end

---------------------------------------------------------------------------
-- Windows
---------------------------------------------------------------------------
-- Every AltMaster window, so the "Window scale" option can reach them all (Core/Options.lua)
AM.windows = {}

-- Movable window shared by every AltMaster window: shown above the action bars (HIGH strata),
-- kept on screen, dragged by its title area, scaled by its own "... window scale" option
-- (AltMasterDB.settings.scales[scaleKey]).
local function SetupWindow(f, width, height, scaleKey)
	f.amScaleKey = scaleKey
	f:SetSize(width, height)
	f:SetToplevel(true)
	-- HIGH: above action bars, unit frames and the Personal Resource Display (UI/Main.lua)
	f:SetFrameStrata(AM.WindowStrata())
	f:SetMovable(true)
	f:EnableMouse(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:SetScale(AM.WindowScale(scaleKey))
	f:Hide()
	table.insert(AM.windows, f)
end

-- Scale of one kind of window: main, profession, character, talents, legacy or guildInfo
function AM.WindowScale(scaleKey)
	local scales = AltMasterDB and AltMasterDB.settings.scales
	return scales and scales[scaleKey] or 1
end

-- Background and inner frame of the game's profession window, instead of an inset's marble.
-- parent: the frame that draws them.
local function StyleInset(inset, parent)
	local background = parent:CreateTexture(nil, "BACKGROUND", nil, -4)
	background:SetAllPoints(inset)
	if AM.SetAtlasOr(background, "Professions-background-summarylist") then
		inset.Bg:Hide()
		if #AM.DrawSliced(parent, "BORDER", inset, "common-insideframe", 32, 32) > 0 then inset.NineSlice:Hide() end
	else
		background:Hide()
	end
end

-- Pane of a window, with the same look as the main window's
function AM.CreateInset(parent)
	local inset = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
	StyleInset(inset, inset)
	return inset
end

-- Main window: portrait frame, title, close button and "Inset"
function AM.CreateWindow(name, width, height, title, icon)
	local f = CreateFrame("Frame", name, UIParent, "ButtonFrameTemplate")
	SetupWindow(f, width, height, "main")
	f:SetPoint("CENTER")
	ButtonFrameTemplate_HideButtonBar(f)
	f:SetTitle(title)
	if icon then f:SetPortraitToAsset(icon) end
	f.Inset:ClearAllPoints()
	f.Inset:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -60)
	f.Inset:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 4)
	StyleInset(f.Inset, f)
	return f
end

-- Window opened on top of the main one (profession, Character Info, Talents, Legacy, guild):
-- a portrait frame that comes to the front when shown.
-- scaleKey: which "window scale" option sizes it.
function AM.CreateChildWindow(name, width, height, scaleKey)
	local f = CreateFrame("Frame", name, UIParent, "PortraitFrameTemplate")
	SetupWindow(f, width, height, scaleKey)
	f:SetPoint("CENTER", 0, 20)
	f:HookScript("OnShow", function(self) self:Raise() end)
	AM.ClosesOnEscape(f) -- UI/Escape.lua
	return f
end

---------------------------------------------------------------------------
-- Scrolling list (modern ScrollBox)
---------------------------------------------------------------------------
-- initRow(row) runs once per created row; fillRow(row, data) every time a row is displayed.
-- Optional heightOf(data) gives rows different heights (rowHeight is then the default).
function AM.CreateScrollList(parent, rowHeight, initRow, fillRow, heightOf)
	local box = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
	local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", box, "TOPRIGHT", 6, -2)
	bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 6, 2)

	local view = CreateScrollBoxListLinearView()
	if heightOf then
		view:SetElementExtentCalculator(function(_, element) return heightOf(element.data) or rowHeight end)
	else
		view:SetElementExtent(rowHeight)
	end
	view:SetElementInitializer("Button", function(row, data)
		if not row.amCreated then
			row.amCreated = true
			row:SetHeight(rowHeight)
			row.stripe = row:CreateTexture(nil, "BACKGROUND")
			row.stripe:SetAllPoints()
			row.stripe:SetColorTexture(1, 1, 1, 0.04)
			-- The button's own highlight texture, so LockHighlight keeps it on (AM.KeepRowHighlight)
			row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
			row.highlight = row:GetHighlightTexture()
			row.highlight:SetAllPoints()
			row.highlight:SetAlpha(0.5)
			row.selected = row:CreateTexture(nil, "BORDER")
			row.selected:SetAllPoints()
			row.selected:SetColorTexture(1, 0.82, 0, 0.15)
			row.selected:Hide()
			row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			initRow(row)
		end
		if heightOf then row:SetHeight(heightOf(data.data) or rowHeight) end
		row.stripe:SetShown(data.index % 2 == 0)
		fillRow(row, data.data)
	end)
	ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)
	box.scrollBar = bar
	hooksecurefunc(box, "SetShown", function(self, shown) self.scrollBar:SetShown(shown) end)

	function box:SetList(list)
		local wrapped = {}
		for i, item in ipairs(list) do
			wrapped[i] = { index = i, data = item }
		end
		local provider = CreateDataProvider(wrapped)
		self:SetDataProvider(provider, ScrollBoxConstants.RetainScrollPosition)
	end

	return box, bar
end

-- Draws an atlas a quarter turn counterclockwise: its top goes to the left. part: how much of it, from
-- the top (1 = all).
local function SetAtlasTurned(texture, atlas, part)
	local info = C_Texture.GetAtlasInfo(atlas)
	if not info then return end
	local left, right, top = info.leftTexCoord, info.rightTexCoord, info.topTexCoord
	local bottom = top + (info.bottomTexCoord - top) * (part or 1)
	texture:SetTexture(info.file or info.filename)
	texture:SetTexCoord(right, top, left, top, right, bottom, left, bottom)
end

-- Horizontal scroll bar that looks like the vertical ones (MinimalScrollBar). The game has no such
-- template: this is its older horizontal bar, which does the work, with the vertical one's art turned.
-- 17 high; same methods and OnScroll callback as the game's scroll bars.
function AM.CreateHorizontalScrollBar(parent)
	local bar = CreateFrame("EventFrame", nil, parent, "WowTrimHorizontalScrollBar")
	bar:SetHeight(17)
	for _, region in ipairs({ bar:GetRegions() }) do region:Hide() end
	bar.Background:Hide()

	local track, thumb = bar.Track, bar.Track.Thumb
	track:ClearAllPoints()
	track:SetPoint("LEFT", 19, 0)
	track:SetPoint("RIGHT", -19, 0)
	track:SetHeight(8)

	-- Two round ends and a middle part that stretches
	local function CreatePieces(frame)
		local first, middle, last = frame:CreateTexture(nil, "ARTWORK"), frame:CreateTexture(nil, "ARTWORK"), frame:CreateTexture(nil, "ARTWORK")
		first:SetSize(8, 8)
		first:SetPoint("LEFT")
		last:SetSize(8, 8)
		last:SetPoint("RIGHT")
		middle:SetPoint("TOPLEFT", first, "TOPRIGHT")
		middle:SetPoint("BOTTOMRIGHT", last, "BOTTOMLEFT")
		return first, middle, last
	end
	local trackFirst, trackMiddle, trackLast = CreatePieces(track)
	SetAtlasTurned(trackFirst, "minimal-scrollbar-track-top")
	SetAtlasTurned(trackMiddle, "!minimal-scrollbar-track-middle")
	SetAtlasTurned(trackLast, "minimal-scrollbar-track-bottom")

	for _, key in ipairs({ "Begin", "Middle", "End" }) do thumb[key]:SetAlpha(0) end
	thumb:ClearAllPoints() -- placed by bar:Update
	thumb:SetHeight(8)
	thumb:SetHitRectInsets(-4, -4, -4, -4)
	local thumbFirst, thumbMiddle, thumbLast = CreatePieces(thumb)
	local function UpdateThumb()
		local state = bar.dragging and "-down" or thumb:IsMouseOver() and "-over" or ""
		SetAtlasTurned(thumbFirst, "minimal-scrollbar-small-thumb-top" .. state)
		SetAtlasTurned(thumbLast, "minimal-scrollbar-small-thumb-bottom" .. state)
		SetAtlasTurned(thumbMiddle, "minimal-scrollbar-small-thumb-middle" .. state, math.min(1, math.max(1, thumb:GetWidth() - 16) / 715))
	end
	thumb:HookScript("OnEnter", UpdateThumb)
	thumb:HookScript("OnLeave", UpdateThumb)
	thumb:HookScript("OnSizeChanged", UpdateThumb)
	thumb:HookScript("OnMouseDown", function(_, button) bar.dragging = button == "LeftButton"; UpdateThumb() end)
	thumb:HookScript("OnMouseUp", function() bar.dragging = nil; UpdateThumb() end)
	thumb:HookScript("OnHide", function() bar.dragging = nil; UpdateThumb() end)
	UpdateThumb()

	for key, def in pairs({ Back = { "LEFT", "minimal-scrollbar-arrow-top" }, Forward = { "RIGHT", "minimal-scrollbar-arrow-bottom" } }) do
		local arrow, down = bar[key], false
		arrow:ClearAllPoints()
		arrow:SetPoint(def[1])
		arrow:SetSize(11, 17)
		arrow.Texture:SetAlpha(0)
		arrow.Overlay:SetAlpha(0)
		local texture = arrow:CreateTexture(nil, "ARTWORK")
		texture:SetAllPoints()
		local function UpdateArrow()
			local enabled = arrow:IsEnabled()
			SetAtlasTurned(texture, def[2] .. (enabled and (down and "-down" or arrow:IsMouseOver() and "-over") or ""))
			texture:SetDesaturated(not enabled)
		end
		for _, script in ipairs({ "OnEnter", "OnLeave", "OnEnable", "OnDisable" }) do arrow:HookScript(script, UpdateArrow) end
		arrow:HookScript("OnMouseDown", function() down = true; UpdateArrow() end)
		arrow:HookScript("OnMouseUp", function() down = false; UpdateArrow() end)
		UpdateArrow()
	end
	bar:Update()
	return bar
end

-- Highlight of a cell that can be clicked, on top of the row's: a light background and a gold border
function AM.AddCellHighlight(cell)
	local light = cell:CreateTexture(nil, "HIGHLIGHT")
	-- A little wider than the cell, in the space between two columns: the border does not touch the text
	light:SetPoint("TOPLEFT", -2, 0)
	light:SetPoint("BOTTOMRIGHT", 2, 0)
	light:SetColorTexture(1, 0.82, 0, 0.12)
	for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", "SetHeight" }, { "BOTTOMLEFT", "BOTTOMRIGHT", "SetHeight" },
		{ "TOPLEFT", "BOTTOMLEFT", "SetWidth" }, { "TOPRIGHT", "BOTTOMRIGHT", "SetWidth" } }) do
		local line = cell:CreateTexture(nil, "HIGHLIGHT", nil, 1)
		line:SetColorTexture(1, 0.82, 0, 0.8)
		line:SetPoint(side[1], light)
		line:SetPoint(side[2], light)
		PixelUtil[side[3]](line, 1, 1) -- at least one pixel, whatever the window's scale
	end
end

-- The game turns a row's highlight off while the mouse is over a cell that takes the mouse itself: it
-- is locked on meanwhile. (Not a copy of it in another layer: the highlight is drawn over the row's
-- texts, and they would change color.) Call it after the cell's OnEnter and OnLeave are set.
function AM.KeepRowHighlight(row, cell)
	cell:HookScript("OnEnter", function() row:LockHighlight() end)
	cell:HookScript("OnLeave", function() row:UnlockHighlight() end)
end

---------------------------------------------------------------------------
-- Plain text
---------------------------------------------------------------------------
function AM.CreateText(parent, template, justify, width)
	local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
	fs:SetJustifyH(justify or "LEFT")
	if width then fs:SetWidth(width) end
	fs:SetWordWrap(false)
	return fs
end

---------------------------------------------------------------------------
-- Table with sortable, resizable columns
---------------------------------------------------------------------------
-- def = {
--   id = "characters",             -- widths and sort order are saved under this name; the default
--                                  -- order is the option settings.defaultSort[id] (a column key)
--   xOffset = 24,                  -- space before the first column (e.g. a class icon)
--   rowHeight = 24,
--   columns = {
--     { key =, label =, width =, minWidth =, justify =, font =,   -- width: until the texts are measured
--       value = function(entry) end,  -- sort value (number or string); nil sorts last. Without it, the title does not sort
--       descFirst = true,             -- first click sorts high to low
--       create = function(row) return region end,     -- custom cell (default: text)
--       layout = function(region, width) end,         -- custom cell width handling
--       measure = function(region) return width end,  -- width its content needs (default: its text)
--       shown = function() return bool end,           -- column hidden while it returns false
--       icon = texture },        -- shown above the title (t:SetIconTitles sets the height; t:SetColumnIcon changes it)
--   },
--   tieBreak = function(a, b) end,   -- order of entries with equal values
--   initRow = function(row) end,     -- row.cells[columnKey] already exist
--   fillRow = function(row, entry) end,
-- }
-- Click a header to sort (again to reverse), drag a header's right edge to move the border
-- with the next column, right-click the header to restore the default widths and order.
-- A column is as wide as its longest text, unless the player dragged its edge. The columns always
-- fill the table: space left over is shared, and when there is not enough the widest ones shrink.
local CELL_PADDING = 12 -- 6 taken by the row's layout, 6 between the texts of two columns
local SHRINK_STEP = 16  -- a column only gets narrower by this much, so it does not move with every coin
local SORT_ARROW = "Interface\\Buttons\\UI-SortArrow"

-- Forgets the order chosen by clicking a title, so the table goes back to its default one
function AM.ResetTableSort(id)
	local saved = AltMasterDB.settings.columns and AltMasterDB.settings.columns[id]
	if saved then saved.sort, saved.desc = nil, nil end
end

function AM.CreateTable(parent, def)
	local t = { def = def, version = 0, data = {} }
	local cols = def.columns
	local xOffset = def.xOffset or 0
	local header -- created below; used by the width functions

	-- The columns shown (col.shown), in order; isShown[key] for quick checks
	local visible, isShown = {}, {}
	local function UpdateVisible()
		local changed = false
		local list = {}
		for _, col in ipairs(cols) do
			local shown = not col.shown or col.shown() and true or false
			if shown then table.insert(list, col) end
			if isShown[col.key] ~= shown then changed = true end
			isShown[col.key] = shown
		end
		visible = list
		return changed
	end
	UpdateVisible()

	local function Saved()
		local all = AltMasterDB.settings.columns
		if not all then all = {}; AltMasterDB.settings.columns = all end
		local saved = all[def.id]
		if not saved then saved = { widths = {} }; all[def.id] = saved end
		saved.widths = nil -- shares of the table's width (before 2.4.0)
		saved.manual = saved.manual or {} -- [column key] = width the player gave it
		return saved
	end

	local function MinWidth(col) return col.minWidth or 30 end

	-- Width a column needs for its longest text, once measured (t:Measure)
	local function Natural(col)
		return math.max(MinWidth(col), t.natural and t.natural[col.key] or col.width)
	end

	-- Computes the width shown for each column (t.eff)
	local function ComputeWidths()
		local manual = Saved().manual
		local available = (header:GetWidth() or 0) - xOffset
		local widths, autos = {}, {}
		local fixed, autoTotal, autoMin = 0, 0, 0
		for _, col in ipairs(visible) do
			if manual[col.key] then
				widths[col.key] = math.max(MinWidth(col), manual[col.key])
				fixed = fixed + widths[col.key]
			else
				table.insert(autos, col)
				widths[col.key] = Natural(col)
				autoTotal = autoTotal + Natural(col)
				autoMin = autoMin + MinWidth(col)
			end
		end
		local room = available - fixed -- for the columns the player did not touch
		if available > 0 and #autos > 0 and room >= autoTotal then
			for _, col in ipairs(autos) do widths[col.key] = Natural(col) * room / autoTotal end
		elseif available > 0 and room > autoMin and #autos > 0 then
			-- Not enough: the widest columns shrink to the same width, the others keep their texts whole
			local low, high = 0, room
			for _ = 1, 30 do
				local cap, total = (low + high) / 2, 0
				for _, col in ipairs(autos) do total = total + math.max(MinWidth(col), math.min(Natural(col), cap)) end
				if total > room then high = cap else low = cap end
			end
			for _, col in ipairs(autos) do widths[col.key] = math.max(MinWidth(col), math.min(Natural(col), low)) end
		elseif available > 0 then
			for _, col in ipairs(autos) do widths[col.key] = MinWidth(col) end
			local scale = fixed > 0 and math.max(0, available - autoMin) / fixed or 1
			for _, col in ipairs(visible) do
				if manual[col.key] then widths[col.key] = widths[col.key] * scale end
			end
		end
		-- Whole pixels, without the rounding adding up
		t.eff = {}
		local x, used = 0, 0
		for i, col in ipairs(visible) do
			x = x + widths[col.key]
			local right = (i == #visible and available > 0) and available or math.floor(x + 0.5)
			t.eff[col.key] = math.max(MinWidth(col), right - used)
			used = used + t.eff[col.key]
		end
	end

	function t:Width(col)
		return (self.eff and self.eff[col.key]) or Natural(col)
	end

	function t:SortState()
		local saved = Saved()
		for _, col in ipairs(cols) do
			-- Not by a column that can no longer be sorted
			if col.key == saved.sort and col.value then return saved.sort, saved.desc and true or false end
		end
		-- The default column, in the direction its first click gives
		local key = AltMasterDB.settings.defaultSort[def.id]
		for _, col in ipairs(cols) do
			if col.key == key then return key, col.descFirst and true or false end
		end
		return key, false
	end

	local function LayoutRow(row)
		local x = xOffset
		for _, col in ipairs(cols) do
			row.cells[col.key]:SetShown(isShown[col.key])
		end
		for _, col in ipairs(visible) do
			local w = t:Width(col)
			local region = row.cells[col.key]
			region:ClearAllPoints()
			region:SetPoint("LEFT", row, "LEFT", x + 3, 0)
			if col.layout then col.layout(region, w) else region:SetWidth(math.max(1, w - 6)) end
			x = x + w
		end
		row.amLayout = t.version
	end

	-- Header
	header = CreateFrame("Frame", nil, parent)
	header:SetHeight(20)
	header:SetClipsChildren(true)
	local line = header:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 0.82, 0, 0.25)
	line:SetHeight(1)
	line:SetPoint("BOTTOMLEFT", 0, 0)
	line:SetPoint("BOTTOMRIGHT", 0, 0)
	t.header = header
	header.buttons = {}

	local function HeaderTooltip(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(self.col.title or self.col.label)
		if self.col.value then GameTooltip:AddLine("Click: sort (click again to reverse)", 1, 1, 1) end
		GameTooltip:AddLine("Drag the column edge: resize", 1, 1, 1)
		GameTooltip:AddLine("Right-click: default widths and order", 1, 1, 1)
		GameTooltip:Show()
	end

	for _, col in ipairs(cols) do
		local b = CreateFrame("Button", nil, header)
		b.col = col
		b:SetHeight(20)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b.text = AM.CreateText(b, "GameFontNormal", col.justify or "LEFT")
		-- In a tall header the titles are at the bottom, under the icons
		b.text:SetPoint("BOTTOMLEFT", col.icon and 1 or 3, 5)
		b.text:SetPoint("BOTTOMRIGHT", col.icon and -1 or -14, 5)
		b.text:SetText(col.label)
		b.arrow = b:CreateTexture(nil, "OVERLAY")
		b.arrow:SetTexture(SORT_ARROW)
		b.arrow:SetSize(9, 8)
		if col.icon then
			b.icon = b:CreateTexture(nil, "ARTWORK")
			b.icon:SetSize(22, 22)
			b.icon:SetPoint("TOP", 0, -1)
			b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			b.icon:SetTexture(col.icon)
			b.arrow:SetPoint("LEFT", b.icon, "RIGHT", 2, 0)
		else
			b.arrow:SetPoint("BOTTOMRIGHT", -5, 6)
		end
		b.arrow:Hide()
		local hl = b:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 1, 1, 0.06)
		b:SetScript("OnClick", function(self, button)
			if button == "RightButton" then
				local saved = Saved()
				wipe(saved.manual)
				saved.sort, saved.desc = nil, nil
				t.natural = nil
				t:Measure()
				t:Relayout()
				t:Refresh()
				return
			end
			if not self.col.value then return end
			local saved = Saved()
			local key, desc = t:SortState()
			if key == self.col.key then
				saved.sort, saved.desc = key, not desc
			else
				saved.sort, saved.desc = self.col.key, self.col.descFirst and true or false
			end
			t:Refresh()
		end)
		b:SetScript("OnEnter", HeaderTooltip)
		b:SetScript("OnLeave", GameTooltip_Hide)

		-- Resize grip on the right edge
		local grip = CreateFrame("Frame", nil, b)
		grip:SetWidth(8)
		grip:SetPoint("TOPRIGHT", 4, 0)
		grip:SetPoint("BOTTOMRIGHT", 4, 0)
		grip:SetFrameLevel(b:GetFrameLevel() + 2)
		grip:EnableMouse(true)
		grip.mark = grip:CreateTexture(nil, "OVERLAY")
		grip.mark:SetColorTexture(1, 0.82, 0, 0.35)
		grip.mark:SetWidth(1)
		grip.mark:SetPoint("TOP", 0, -3)
		grip.mark:SetPoint("BOTTOM", 0, 3)
		grip.mark:SetAlpha(0.5)
		grip:SetScript("OnEnter", function(self)
			self.mark:SetAlpha(1)
			pcall(SetCursor, "UI_RESIZE_CURSOR")
		end)
		grip:SetScript("OnLeave", function(self)
			if not self.dragging then
				self.mark:SetAlpha(0.5)
				ResetCursor()
			end
		end)
		-- Dragging moves the border between this column and the next one: one grows, the
		-- other shrinks, so the columns still fill the table. Both keep the width they are given.
		grip:SetScript("OnMouseDown", function(self)
			local next = visible[self.index + 1]
			if not next then return end
			self.dragging = true
			self.startX = GetCursorPosition() / self:GetEffectiveScale()
			self.startW, self.startNext = t:Width(col), t:Width(next)
			-- Start from what is on the screen: dragged columns can be shown scaled
			local manual = Saved().manual
			for _, other in ipairs(visible) do
				if manual[other.key] then manual[other.key] = t:Width(other) end
			end
			self:SetScript("OnUpdate", function()
				local x = GetCursorPosition() / self:GetEffectiveScale()
				local pair = self.startW + self.startNext
				local minA, minB = col.minWidth or 30, next.minWidth or 30
				local w = math.floor(math.min(math.max(minA, self.startW + x - self.startX), pair - minB) + 0.5)
				if w ~= t:Width(col) then
					manual[col.key] = w
					manual[next.key] = pair - w
					t:Relayout()
				end
			end)
		end)
		grip:SetScript("OnMouseUp", function(self)
			self.dragging = false
			self:SetScript("OnUpdate", nil)
			if not self:IsMouseOver() then
				self.mark:SetAlpha(0.5)
				ResetCursor()
			end
			t:Refresh() -- cells that draw by width (bars) are redrawn
		end)
		header.buttons[#header.buttons + 1] = b
		b.grip = grip -- its index among the visible columns is set by Relayout
		header.buttons[col.key] = b
	end

	-- Rows
	local function InitRow(row)
		row.cells = {}
		for _, col in ipairs(cols) do
			local region = col.create and col.create(row)
				or AM.CreateText(row, col.font or "GameFontHighlight", col.justify or "LEFT")
			row.cells[col.key] = region
		end
		if def.initRow then def.initRow(row) end
	end
	t.list = AM.CreateScrollList(parent, def.rowHeight or AM.ROW_HEIGHT, InitRow, function(row, entry)
		if row.amLayout ~= t.version then LayoutRow(row) end
		def.fillRow(row, entry)
	end)
	t.list:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)

	-- Shows or hides the titles of the columns with an icon; the header takes the given height
	function t:SetIconTitles(shown, height)
		header:SetHeight(height)
		for _, col in ipairs(cols) do
			local b = header.buttons[col.key]
			b:SetHeight(height)
			if col.icon then b.text:SetShown(shown) end
		end
	end

	function t:SetColumnIcon(key, texture)
		header.buttons[key].icon:SetTexture(texture)
	end

	local function TextWidth(text)
		return text.GetUnboundedStringWidth and text:GetUnboundedStringWidth() or text:GetStringWidth()
	end

	-- Finds the width each column needs, filling a hidden row with every entry (not only the rows on
	-- the screen). Returns true when a column has to change.
	local ruler
	function t:Measure()
		if not ruler then
			ruler = CreateFrame("Button", nil, parent)
			ruler:Hide()
			ruler:SetSize(100, def.rowHeight or AM.ROW_HEIGHT)
			ruler.selected = ruler:CreateTexture() -- part of every row (AM.CreateScrollList)
			InitRow(ruler)
		end
		local need = {}
		for _, col in ipairs(visible) do
			local b = header.buttons[col.key]
			if col.icon then
				need[col.key] = math.max(46, b.text:IsShown() and TextWidth(b.text) + 6 or 0) -- icon and sort arrow
			else
				need[col.key] = TextWidth(b.text) + 20 -- title and sort arrow
			end
		end
		for _, entry in ipairs(self.data) do
			def.fillRow(ruler, entry)
			for _, col in ipairs(visible) do
				local region = ruler.cells[col.key]
				local text = region.GetStringWidth and region or region.text
				local width = col.measure and col.measure(region) or (text and TextWidth(text)) or 20
				need[col.key] = math.max(need[col.key], width + CELL_PADDING)
			end
		end
		local changed = false
		self.natural = self.natural or {}
		for key, width in pairs(need) do
			width = math.ceil(width)
			local now = self.natural[key]
			if not now or width > now or width <= now - SHRINK_STEP then
				self.natural[key] = width
				changed = true
			end
		end
		return changed
	end

	-- Width the table needs to show every text whole (columns the player dragged keep their width)
	function t:NeededWidth()
		local manual = Saved().manual
		local total = xOffset
		for _, col in ipairs(visible) do
			total = total + (manual[col.key] and math.max(MinWidth(col), manual[col.key]) or Natural(col))
		end
		return total
	end

	-- Positions header buttons and visible rows from the current widths
	function t:Relayout()
		self.version = self.version + 1
		ComputeWidths()
		local x = xOffset
		for _, col in ipairs(cols) do header.buttons[col.key]:SetShown(isShown[col.key]) end
		for i, col in ipairs(visible) do
			local b, w = header.buttons[col.key], self:Width(col)
			b:ClearAllPoints()
			b:SetPoint("LEFT", header, "LEFT", x, 0)
			b:SetWidth(w)
			b.grip.index = i
			-- The last column's right edge is the table's edge: nothing to drag there
			b.grip:SetShown(i < #visible)
			x = x + w
		end
		if self.list.ForEachFrame then
			self.list:ForEachFrame(function(row) if row.cells then LayoutRow(row) end end)
		end
	end

	local function Compare(colDef, desc)
		return function(a, b)
			local va, vb = colDef.value(a), colDef.value(b)
			if va ~= vb then
				if va == nil then return false end
				if vb == nil then return true end
				if type(va) ~= type(vb) then va, vb = tostring(va), tostring(vb) end
				if type(va) == "string" then va, vb = va:lower(), vb:lower() end
				if va ~= vb then
					if desc then return va > vb end
					return va < vb
				end
			end
			if def.tieBreak then return def.tieBreak(a, b) end
			return false
		end
	end

	-- Sorts the entries and shows them
	function t:SetData(list)
		self.data = list or {}
		-- A column turned on or off (options), or a longer text: lay the table out again
		local columnsChanged = UpdateVisible()
		if self:Measure() or columnsChanged then self:Relayout() end
		local key, desc = self:SortState()
		local sortCol
		for _, col in ipairs(cols) do
			local b = header.buttons[col.key]
			-- A hidden column does not sort: the table falls back on tieBreak
			local active = col.key == key and col.value ~= nil and isShown[col.key]
			b.arrow:SetShown(active)
			if active then
				sortCol = col
				-- The arrow points down for high to low
				if desc then b.arrow:SetTexCoord(0, 0.5625, 0, 1) else b.arrow:SetTexCoord(0, 0.5625, 1, 0) end
			end
		end
		if sortCol then
			table.sort(self.data, Compare(sortCol, desc))
		elseif def.tieBreak then
			table.sort(self.data, def.tieBreak)
		end
		self.list:SetList(self.data)
	end

	function t:Refresh()
		self:SetData(self.data)
	end

	-- The columns follow the table's width (window resized)
	header:SetScript("OnSizeChanged", function() t:Relayout() end)
	t:Relayout()
	return t
end

---------------------------------------------------------------------------
-- XP bar with rested XP overlay
---------------------------------------------------------------------------
function AM.CreateXPBar(parent, width, height)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetSize(width, height)
	bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	bar:SetStatusBarColor(0.58, 0.0, 0.55)
	bar:SetMinMaxValues(0, 1)

	bar.bg = bar:CreateTexture(nil, "BACKGROUND")
	bar.bg:SetAllPoints()
	bar.bg:SetColorTexture(0, 0, 0, 0.5)

	bar.rest = bar:CreateTexture(nil, "BORDER")
	bar.rest:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
	bar.rest:SetVertexColor(0.0, 0.39, 0.88, 0.6)
	bar.rest:SetPoint("TOP")
	bar.rest:SetPoint("BOTTOM")

	bar.border = CreateFrame("Frame", nil, bar, "BackdropTemplate")
	bar.border:SetPoint("TOPLEFT", -1, 1)
	bar.border:SetPoint("BOTTOMRIGHT", 1, -1)
	bar.border:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	bar.border:SetBackdropBorderColor(0, 0, 0, 0.8)

	bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	bar.text:SetPoint("CENTER")

	function bar:SetXP(cur, max, rested)
		if not max or max <= 0 then
			self:SetValue(1)
			self:SetStatusBarColor(0.5, 0.5, 0.5)
			self.rest:Hide()
			return
		end
		self:SetStatusBarColor(0.58, 0.0, 0.55)
		local p = math.min(1, cur / max)
		self:SetValue(p)
		local w = self:GetWidth()
		local restEnd = math.min(1, (cur + (rested or 0)) / max)
		if rested and rested > 0 and restEnd > p then
			self.rest:ClearAllPoints()
			self.rest:SetPoint("TOP")
			self.rest:SetPoint("BOTTOM")
			self.rest:SetPoint("LEFT", self, "LEFT", w * p, 0)
			self.rest:SetWidth(math.max(1, w * (restEnd - p)))
			self.rest:Show()
		else
			self.rest:Hide()
		end
	end

	return bar
end

---------------------------------------------------------------------------
-- Item button (icon, quality border and count)
---------------------------------------------------------------------------
-- framed: draws the bag slot look around the icon (dark slot behind it and the same
-- frame the game's bag and action buttons use)
function AM.CreateItemButton(parent, size, framed)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size, size)

	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	if framed then
		-- The game's 37px slot art is drawn on 64px textures
		local art = size * 64 / 37
		b.slot = b:CreateTexture(nil, "BACKGROUND")
		b.slot:SetTexture("Interface\\Buttons\\UI-EmptySlot-Disabled")
		b.slot:SetSize(art, art)
		b.slot:SetPoint("CENTER")
		b.frame = b:CreateTexture(nil, "ARTWORK", nil, 1)
		b.frame:SetTexture("Interface\\Buttons\\UI-Quickslot2")
		b.frame:SetSize(art, art)
		b.frame:SetPoint("CENTER", 0, -1 * size / 37)
	end

	b.border = b:CreateTexture(nil, "OVERLAY")
	b.border:SetTexture("Interface\\Common\\WhiteIconFrame")
	b.border:SetAllPoints()

	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", -2, 2)

	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
	hl:SetBlendMode("ADD")

	function b:SetItem(item)
		self.item = item
		if not item then self:Hide(); return end
		self.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
		local q = item.q
		local color = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
		if color and q >= 2 then
			self.border:SetVertexColor(color.r, color.g, color.b)
			self.border:Show()
		else
			self.border:Hide()
		end
		self.count:SetText(item.countText or (item.n and item.n > 1) and item.n or "")
		-- Auctions that are over (sold, or past their end) are shown in grey
		local endsBy = item.auctionID and AM.AuctionEndsBy(item)
		self.icon:SetDesaturated((item.ahSold or (endsBy and endsBy < time())) and true or false)
		self:Show()
	end

	b:SetScript("OnEnter", function(self)
		if not self.item then return end
		local item = self.item
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if item.tooltip then -- not an item: gold in the mail (UI/Inventory.lua)
			item.tooltip(item)
			GameTooltip:Show()
			return
		end
		if item.link then
			GameTooltip:SetHyperlink(item.link)
		elseif item.id and item.id > 0 then
			GameTooltip:SetItemByID(item.id)
		elseif item.spellID then -- recipes that create no item (e.g. enchantments)
			GameTooltip:SetSpellByID(item.spellID)
		end
		if item.auctionID then -- one of the character's auctions
			GameTooltip:AddLine(" ")
			if item.ahSold then
				GameTooltip:AddLine("Sold: the payment arrives by mail", 0.2, 1, 0.2)
			else
				local endsBy = AM.AuctionEndsBy(item)
				if endsBy and endsBy < time() then
					GameTooltip:AddLine("Ended: sold or returned (open the mailbox to check)", 1, 0.5, 0.25)
				elseif item.ahEnds then
					GameTooltip:AddLine("Ends in " .. AM.FormatDuration(item.ahEnds - time()), 1, 0.82, 0)
				elseif item.ahBand and AM.AUCTION_BAND_LABEL[item.ahBand] then
					GameTooltip:AddLine("Time left: " .. AM.AUCTION_BAND_LABEL[item.ahBand]
						.. " |cff808080(seen " .. AM.FormatAgo(item.ahSeen) .. ")|r", 1, 0.82, 0)
				end
			end
			if item.buyout and item.buyout > 0 then GameTooltip:AddDoubleLine("Buyout", AM.FormatGoldCompact(item.buyout), 1, 0.82, 0, 1, 1, 1) end
			if item.bid and item.bid > 0 then
				GameTooltip:AddDoubleLine(item.bidder and ("Bid (" .. item.bidder .. ")") or "Bid", AM.FormatGoldCompact(item.bid), 1, 0.82, 0, 1, 1, 1)
			end
		elseif item.exp then -- item waiting in the mailbox
			local left = item.exp - time()
			GameTooltip:AddLine(" ")
			if item.sender then GameTooltip:AddLine("Mail from " .. item.sender, 1, 0.82, 0) end
			GameTooltip:AddLine(left > 0 and ("Expires in " .. AM.FormatDuration(left)) or "Expired",
				left < 3 * 86400 and 1 or 0.8, left < 3 * 86400 and 0.2 or 0.8, left < 3 * 86400 and 0.2 or 0.8)
			if item.cod then GameTooltip:AddLine("COD: " .. AM.FormatGoldCompact(item.cod), 1, 0.5, 0.25) end
		end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:SetScript("OnClick", function(self)
		if self.item and self.item.link and (IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP")) then
			HandleModifiedItemClick(self.item.link)
		end
	end)
	return b
end

---------------------------------------------------------------------------
-- Search box
---------------------------------------------------------------------------
function AM.CreateSearchBox(parent, width, onChanged)
	local ok, box = pcall(CreateFrame, "EditBox", nil, parent, "SearchBoxTemplate")
	if not ok or not box then
		box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	end
	box:SetSize(width, 20)
	box:SetAutoFocus(false)
	box:HookScript("OnTextChanged", function(self)
		onChanged(self:GetText() or "")
	end)
	return box
end

-- Search box of a tab: always in the panel's top right corner, with the same size in every tab.
-- It grows with the window; at the smallest size it leaves room for the Inventory tab's buttons.
local SEARCH_MIN, SEARCH_MAX = 150, 260

function AM.CreatePanelSearchBox(panel, onChanged)
	local box = AM.CreateSearchBox(panel, SEARCH_MIN, onChanged)
	box:SetPoint("TOPRIGHT", -6, -1)
	local function Resize()
		local extra = (panel:GetWidth() or 0) - 932 -- the panel's width in the smallest window
		box:SetWidth(math.max(SEARCH_MIN, math.min(SEARCH_MAX, SEARCH_MIN + extra * 0.25)))
	end
	panel:HookScript("OnSizeChanged", Resize)
	Resize()
	return box
end

function AM.CreateButton(parent, text, width, onClick)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	b:SetText(text)
	b:SetScript("OnClick", onClick)
	return b
end

-- The game's red button, for filters and view switches. button:SetSelected(true) marks the current
-- choice: greyed with white text, and it cannot be clicked.
function AM.CreateFilterButton(parent, text, width, onClick)
	local b = AM.CreateButton(parent, text, width, onClick)
	b:SetHeight(24)
	b:SetDisabledFontObject("GameFontHighlight")
	function b:SetSelected(selected) self:SetEnabled(not selected) end
	return b
end

-- Check box of the game's newer windows. size: the visible box
function AM.CreateCheckBox(parent, size)
	local box = C_Texture.GetAtlasInfo("checkbox-minimal")
	if not box then
		local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
		check:SetSize(size, size)
		return check
	end
	local check = CreateFrame("CheckButton", nil, parent)
	check:SetSize(size, size)
	-- Every piece keeps its size relative to the box
	local function Piece(atlas)
		local info = C_Texture.GetAtlasInfo(atlas) or box
		local texture = check:CreateTexture(nil, "ARTWORK")
		texture:SetAtlas(atlas)
		return texture, function()
			texture:ClearAllPoints()
			texture:SetPoint("CENTER")
			texture:SetSize(size * info.width / box.width, size * info.height / box.width)
		end
	end
	for _, piece in ipairs({
		{ "SetNormalTexture", "checkbox-minimal" },
		{ "SetPushedTexture", "checkbox-minimal" },
		{ "SetHighlightTexture", "checkbox-minimal" },
		{ "SetCheckedTexture", "checkmark-minimal" },
		{ "SetDisabledCheckedTexture", "checkmark-minimal-disabled" },
	}) do
		local texture, place = Piece(piece[2])
		check[piece[1]](check, texture)
		place() -- the button stretches the texture over itself when it takes it
		if piece[1] == "SetHighlightTexture" then
			texture:SetBlendMode("ADD")
			texture:SetAlpha(0.4)
		end
	end
	return check
end

---------------------------------------------------------------------------
-- Scrolling page of stacked rows (the About and Settings side pages)
---------------------------------------------------------------------------
-- local sp = AM.CreateScrollPage(parent)
-- sp:Add(region, { gap=, indent=, height=, fill=true })  -- fill: the region's width follows the page
-- sp:Layout()                                             -- places every row (also done on resize)
local ScrollPageMixin = {}

function ScrollPageMixin:Add(region, opts)
	opts = opts or {}
	region:SetParent(self.content)
	table.insert(self.rows, { region = region, gap = opts.gap or 6, indent = opts.indent or 0,
		height = opts.height, fill = opts.fill, shown = opts.shown })
	return region
end

function ScrollPageMixin:Layout()
	local width = math.max(200, self.scroll:GetWidth())
	self.content:SetWidth(width)
	local y = -self.padding
	for _, row in ipairs(self.rows) do
		local r = row.region
		local visible = not row.shown or row.shown()
		r:SetShown(visible)
		if visible then
			y = y - row.gap
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", self.content, "TOPLEFT", self.padding + row.indent, y)
			if row.fill then r:SetWidth(width - 2 * self.padding - row.indent) end
			local h = row.height or (r.GetStringHeight and r:GetStringHeight()) or r:GetHeight()
			y = y - h
		end
	end
	self.content:SetHeight(-y + self.padding)
end

function AM.CreateScrollPage(parent)
	local ok, scroll = pcall(CreateFrame, "ScrollFrame", nil, parent, "ScrollFrameTemplate")
	if not ok or not scroll then
		scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
	end
	scroll:SetPoint("TOPLEFT", 4, -4)
	scroll:SetPoint("BOTTOMRIGHT", -26, 4) -- the scroll bar sits on the right
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(400, 400)
	scroll:SetScrollChild(content)

	local sp = Mixin({ scroll = scroll, content = content, rows = {}, padding = 16 }, ScrollPageMixin)
	scroll:SetScript("OnSizeChanged", function() sp:Layout() end)
	return sp
end

-- Scrolling for a whole recipe form (AltMaster's and the game's profession windows).
-- Returns the body, which holds the form's content, inside a ScrollFrame that covers the form up
-- to the thin line of its border. While everything fits, the body has the form's exact position
-- and size, with no scroll bar.
-- (SetClipsChildren on the form itself is not an option: the game's form then shows nothing.)
AM.FORM_INSET = 7 -- the line of "common-insideframe" is 3.5 to 5.5 from the edge

function AM.CreateFormBody(form)
	local inset = AM.FORM_INSET
	local view = CreateFrame("ScrollFrame", nil, form)
	view:SetPoint("TOPLEFT", inset, -inset)
	view:SetPoint("BOTTOMRIGHT", -inset, inset)
	local child = CreateFrame("Frame", nil, view)
	child:SetSize(1, 1)
	view:SetScrollChild(child)
	local body = CreateFrame("Frame", nil, child)
	body:SetPoint("TOPLEFT", -inset, inset) -- the form's corner
	body.offset, body.range = 0, 0

	-- Inside the border's line, clear of its corner ornaments
	local bar = CreateFrame("EventFrame", nil, form, "MinimalScrollBar")
	bar:SetPoint("TOPRIGHT", -10, -16)
	bar:SetPoint("BOTTOMRIGHT", -10, 16)
	bar:Hide()

	local function MoveTo(offset)
		body.offset = math.max(0, math.min(body.range, offset))
		view:SetVerticalScroll(body.offset)
		if body.OnMoved then body:OnMoved() end
	end

	-- height: from the body's top to the end of the content; 0 = nothing to scroll.
	-- Another key (recipe) starts at the top. minLevel: the bar goes above this frame level.
	function body:SetContentHeight(height, key, minLevel)
		if key ~= self.key then self.key, self.offset = key, 0 end
		self.contentHeight, self.minLevel = height, minLevel
		local viewHeight = form:GetHeight()
		local scrolls = viewHeight > 0 and height > viewHeight + 1
		self.range = scrolls and height - viewHeight or 0
		self:SetSize(math.max(1, form:GetWidth()), math.max(1, viewHeight, height))
		child:SetSize(math.max(1, self:GetWidth() - 2 * inset), math.max(1, self:GetHeight() - 2 * inset))
		view:UpdateScrollChildRect()
		view:EnableMouseWheel(scrolls)
		bar:SetFrameLevel(math.max(form:GetFrameLevel() + 30, (minLevel or 0) + 1))
		bar:SetShown(scrolls)
		MoveTo(self.offset)
		if scrolls then
			bar:SetVisibleExtentPercentage(viewHeight / height)
			bar:SetPanExtentPercentage(math.min(1, 45 / self.range))
			bar:SetScrollPercentage(self.offset / self.range, ScrollBoxConstants.NoScrollInterpolation)
		end
	end

	bar:RegisterCallback(BaseScrollBoxEvents.OnScroll, function(_, percentage)
		if body.range > 0 then MoveTo(percentage * body.range) end
	end, body)
	view:SetScript("OnMouseWheel", function(_, delta) bar:ScrollStepInDirection(-delta) end)
	form:HookScript("OnSizeChanged", function() body:SetContentHeight(body.contentHeight, body.key, body.minLevel) end)
	body:SetContentHeight(0)
	return body
end

-- Wrapped text for a scroll page
function AM.CreateParagraph(template, text, r, g, b)
	local fs = UIParent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(true)
	if fs.SetNonSpaceWrap then fs:SetNonSpaceWrap(true) end
	fs:SetText(text or "")
	if r then fs:SetTextColor(r, g, b) end
	return fs
end

---------------------------------------------------------------------------
-- Character name cell: the name, with the guild and rank underneath
-- (Characters and Professions tabs, which use AM.CHAR_ROW_HEIGHT rows)
---------------------------------------------------------------------------
AM.CHAR_ROW_HEIGHT = 36
AM.CHAR_HEADER_HEIGHT = 28 -- titles of the Characters and Rest & Buffs tabs: room for the icons of the world buffs

-- frameType (optional): "Button" for a cell that can be clicked
function AM.CreateNameCell(row, frameType)
	local f = CreateFrame(frameType or "Frame", nil, row)
	f:SetHeight(AM.CHAR_ROW_HEIGHT - 4)
	f.name = AM.CreateText(f, "GameFontHighlight", "LEFT")
	f.guild = AM.CreateText(f, "GameFontDisable", "LEFT")
	f.guild:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -2)
	f.guild:SetPoint("RIGHT", f, "RIGHT")
	return f
end

-- The same, in a table whose rows open the character's window: with the highlight of the cells that
-- can be clicked. The click and the tooltip are still the row's.
function AM.CreateClickNameCell(row)
	local f = AM.CreateNameCell(row)
	AM.AddCellHighlight(f)
	for _, script in ipairs({ "OnEnter", "OnLeave" }) do
		f:SetScript(script, function()
			local run = row:GetScript(script)
			if run then run(row) end
		end)
	end
	f:SetMouseClickEnabled(false) -- after the scripts, which turn the mouse on
	AM.KeepRowHighlight(row, f)
	return f
end

-- Width of the name, or of the guild and rank when they are longer
function AM.MeasureNameCell(f)
	return math.max(f.name:GetUnboundedStringWidth(), f.guild:IsShown() and f.guild:GetUnboundedStringWidth() or 0)
end

function AM.LayoutNameCell(f, width)
	f:SetWidth(math.max(10, width - 6))
	f.name:SetWidth(math.max(10, width - 6))
end

-- Fills the cell; the logged-in character gets a green dot after its name
function AM.FillNameCell(f, c)
	local name = AM.ColoredName(c)
	if AM:IsCurrent(c) then name = name .. " |cff20ff20•|r" end
	AM.FillTwoLines(f, name, c.guild and ("|cff40c040<" .. c.guild .. ">|r" .. (c.guildRank and ("  |cff9d9d9d" .. c.guildRank .. "|r") or "")))
end

-- The same cell with other texts; without the second one, the first is in the middle
function AM.FillTwoLines(f, first, second)
	f.name:SetText(first)
	f.name:ClearAllPoints()
	if second then
		f.guild:SetText(second)
		f.guild:Show()
		f.name:SetPoint("TOPLEFT", 0, -1)
	else
		f.guild:Hide()
		f.name:SetPoint("LEFT", 0, 0)
	end
end

---------------------------------------------------------------------------
-- Side tab on a window's right edge, drawn like the game's (LargeSideTabButtonTemplate:
-- profession window, Character window). onClick runs on a left click.
---------------------------------------------------------------------------
function AM.CreateSideTab(parent, icon, label, onClick)
	local tab = CreateFrame("Frame", nil, parent, "LargeSideTabButtonTemplate")
	if icon then tab.Icon:SetTexture(icon) end
	tab:SetFillToInterior(true)
	tab.tooltipText = label
	tab:SetCustomOnMouseUpHandler(function(_, button, upInside)
		if button == "LeftButton" and upInside ~= false then onClick(tab) end
	end)
	tab:SetChecked(false)
	return tab
end

-- Mirrors a side tab, drawn for a right edge, so it fits a left edge (or puts it back). The icon
-- itself is not mirrored: it only moves to the middle of the mirrored art, and its mask turns.
function AM.SetSideTabMirrored(tab, mirrored)
	mirrored = mirrored and true or false
	if (tab.amMirrored or false) == mirrored then return end
	tab.amMirrored = mirrored
	for _, key in ipairs({ "Background", "SelectedTexture", "TabGlow", "HighlightTexture" }) do
		local texture = tab[key]
		if texture then
			-- Corners: upper left, lower left, upper right, lower right
			local ulx, uly, llx, lly, urx, ury, lrx, lry = texture:GetTexCoord()
			texture:SetTexCoord(urx, ury, lrx, lry, ulx, uly, llx, lly)
		end
	end
	local offsets = tab.amIconOffsets or tab.GetIconAnchorOffsetsForTabArt
	tab.amIconOffsets = offsets
	local x, y = offsets(tab)
	tab.GetIconAnchorOffsetsForTabArt = mirrored and function() return -x, y end or offsets
	tab:InitializeIconAnchoring()
	-- The mask has the shape of the art, cut corners included. It is the same upside down, so half a
	-- turn mirrors it.
	if tab.Mask then tab.Mask:SetRotation(mirrored and math.pi or 0) end
end

---------------------------------------------------------------------------
-- Items per row of the Inventory and Guild Bank grids: as many as fit in the width, but
-- no more than the tab's "Item columns" option, AltMasterDB.settings[settingKey] (0 = no limit)
---------------------------------------------------------------------------
function AM.ItemsPerRow(width, itemSize, gap, settingKey)
	local fit = math.max(1, math.floor((((width and width > 0) and width or 580) - 4 + gap) / (itemSize + gap)))
	local limit = math.floor((AltMasterDB and AltMasterDB.settings[settingKey] or 0) + 0.5)
	if limit > 0 then return math.min(fit, limit) end
	return fit
end

-- Item grid helpers (Inventory and Guild Bank tabs). Items are { link=, id=, icon=, q=, n= }.

-- Collapsible sections (Inventory and Guild Bank tabs). "Collapse all" / "Expand all" is saved per
-- tab and applies to every section of it, whatever "Group by" shows; collapsedSections has, by key,
-- the sections opened or closed one by one since then.
local function SectionTab(key)
	return key:find("^guild") and "guild" or "inventory"
end

function AM.SectionCollapsed(key)
	local settings = AltMasterDB.settings
	local own = settings.collapsedSections[key]
	if own ~= nil then return own end
	return settings.collapsedAll[SectionTab(key)]
end

local function SetSectionCollapsed(key, collapsed)
	AltMasterDB.settings.collapsedSections[key] = collapsed
end

local function SetAllCollapsed(tab, collapsed)
	local settings = AltMasterDB.settings
	settings.collapsedAll[tab] = collapsed
	for key in pairs(settings.collapsedSections) do
		if SectionTab(key) == tab then settings.collapsedSections[key] = nil end
	end
end

-- The header art of the game's lists (Reputation, Skills, Currency...) over a region
local function DrawHeaderArt(parent, layer, region)
	local pieces = AM.DrawSliced(parent, layer, region, "common-button-list-collapseExpand", 12)
	if #pieces == 0 then
		local texture = parent:CreateTexture(nil, layer)
		texture:SetAllPoints(region)
		texture:SetColorTexture(1, 1, 1, 0.08)
		pieces[1] = texture
	end
	return pieces
end

-- Section header of a grid row, drawn like the headers of the Character window's lists.
-- row.headerBar is the area of the header, to anchor its texts to; row.fold, over it, opens and
-- closes the section and has the +/- icon on the left.
AM.SECTION_HEADER_H = 30
function AM.CreateSectionHeader(row, onChange)
	local bar = CreateFrame("Frame", nil, row)
	bar:SetPoint("TOPLEFT", 0, -2)
	bar:SetPoint("BOTTOMRIGHT", 0, 2)
	row.headerBar = bar
	row.headerArt = DrawHeaderArt(row, "BACKGROUND", bar)

	local fold = CreateFrame("Button", nil, row)
	fold:SetAllPoints(bar)
	for _, texture in ipairs(DrawHeaderArt(fold, "HIGHLIGHT", bar)) do
		texture:SetBlendMode("ADD")
		texture:SetAlpha(0.3)
	end
	fold.icon = fold:CreateTexture(nil, "ARTWORK")
	fold.icon:SetPoint("CENTER", fold, "LEFT", 16, -1)
	fold:SetScript("OnClick", function(self)
		SetSectionCollapsed(self.key, not AM.SectionCollapsed(self.key))
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		onChange()
	end)
	row.fold = fold
end

-- The game's + (closed) or - (open) of its lists
function AM.SetFoldIcon(icon, collapsed)
	-- In the atlas's own size: the minus is much wider than tall
	AM.SetAtlasOr(icon, collapsed and "common-button-list-plus" or "common-button-list-minus", true, function(texture)
		texture:SetTexture(collapsed and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
		texture:SetSize(14, 14)
	end)
end

-- isHeader: this row shows a section header now. key: its section, or nil when it cannot be closed.
-- Returns where the header's texts start, from the left of row.headerBar.
function AM.FillSectionHeader(row, isHeader, key)
	for _, texture in ipairs(row.headerArt) do texture:SetShown(isHeader) end
	local fold = row.fold
	fold.key = key
	fold:SetShown(isHeader and key ~= nil)
	if not key then return 10 end
	AM.SetFoldIcon(fold.icon, AM.SectionCollapsed(key))
	return 30
end

-- "Group by" dropdown; the choice is saved in AltMasterDB.settings[settingKey].
-- choices: { { value =, label = text or function }, ... }. dropdown:Sync(context) follows a change made
-- in the options; context: anything the labels depend on, to update them when it changes.
function AM.CreateGroupDropdown(parent, settingKey, choices, onChange)
	local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	dropdown:SetWidth(150)
	dropdown:SetSelectionTranslator(function(selection)
		return "Group by: " .. (MenuUtil.GetElementText(selection) or "")
	end)
	dropdown:SetupMenu(function(_, root)
		for _, choice in ipairs(choices) do
			root:CreateRadio(type(choice.label) == "function" and choice.label() or choice.label,
				function() return AltMasterDB.settings[settingKey] == choice.value end,
				function()
					AltMasterDB.settings[settingKey] = choice.value
					dropdown.shownValue = choice.value
					onChange()
				end)
		end
	end)
	dropdown.shownValue = AltMasterDB.settings[settingKey]
	function dropdown:Sync(context)
		local value = AltMasterDB.settings[settingKey]
		if self.shownValue == value and self.shownContext == context then return end
		self.shownValue, self.shownContext = value, context
		self:GenerateMenu()
	end
	return dropdown
end

-- Item types for "Group by: Type", in the order shown, and the game's item classes in each one
local ITEM_TYPES = {
	{ key = "equipment", label = "Equipment", classes = { 2, 4, 19 } }, -- weapons, armor, profession tools
	{ key = "consumable", label = "Consumables", classes = { 0, 8, 16 } }, -- also item enhancements, glyphs
	{ key = "material", label = "Materials", classes = { 3, 5, 7 } }, -- gems, reagents, trade goods
	{ key = "recipe", label = "Recipes", classes = { 9 } },
	{ key = "quest", label = "Quest items", classes = { 12 } },
	{ key = "container", label = "Bags and ammunition", classes = { 1, 6, 11 } },
	{ key = "other", label = "Other", classes = {} },
	{ key = "junk", label = "Junk", classes = {} }, -- poor quality, whatever its class
}
local TYPE_OF_CLASS = {}
for _, def in ipairs(ITEM_TYPES) do
	for _, class in ipairs(def.classes) do TYPE_OF_CLASS[class] = def.key end
end

local function ItemType(item)
	if item.q == 0 then return "junk" end
	local info = item.id or item.link
	-- Known by the game without asking the server, so it works for any recorded item
	local classID = info and select(6, C_Item.GetItemInfoInstant(info))
	return TYPE_OF_CLASS[classID or -1] or "other"
end

-- { { key =, label =, items = { ... } }, ... }: the types found in the list, keeping its order
function AM.GroupByType(items)
	local byKey, out = {}, {}
	for _, it in ipairs(items) do
		local key = ItemType(it)
		byKey[key] = byKey[key] or {}
		table.insert(byKey[key], it)
	end
	for _, def in ipairs(ITEM_TYPES) do
		if byKey[def.key] then table.insert(out, { key = def.key, label = def.label, items = byKey[def.key] }) end
	end
	return out
end

-- "Collapse all" button; it reads "Expand all" while every section is closed.
-- button:SetSections(rows) takes the grid's rows and hides the button when none can be closed.
-- info: the text on its right, which takes its place while it is hidden.
function AM.CreateCollapseAllButton(parent, info, onChange)
	local button
	button = AM.CreateButton(parent, "Collapse all", 90, function()
		if button.keys[1] then SetAllCollapsed(SectionTab(button.keys[1]), not button.allCollapsed) end
		onChange()
	end)
	button.keys = {}
	function button:SetSections(rows)
		self.keys, self.allCollapsed = {}, true
		for _, row in ipairs(rows) do
			if row.fold then
				table.insert(self.keys, row.fold)
				if not AM.SectionCollapsed(row.fold) then self.allCollapsed = false end
			end
		end
		self:SetShown(#self.keys > 0)
		info:SetPoint("LEFT", self, #self.keys > 0 and "RIGHT" or "LEFT", #self.keys > 0 and 8 or 2, 0)
		self:SetText(self.allCollapsed and "Expand all" or "Collapse all")
	end
	button:Hide()
	return button
end

-- Total count of a list of stacks
function AM.CountItems(items)
	local n = 0
	for _, it in ipairs(items) do n = n + (it.n or 1) end
	return n
end

-- Best quality first, then by name; bySlot puts equipped items in slot order first
function AM.SortItems(list, bySlot)
	table.sort(list, function(a, b)
		if bySlot and (a.slot or 0) ~= (b.slot or 0) then return (a.slot or 0) < (b.slot or 0) end
		if (a.q or 0) ~= (b.q or 0) then return (a.q or 0) > (b.q or 0) end
		return (AM.ItemNameFromLink(a.link) or "") < (AM.ItemNameFromLink(b.link) or "")
	end)
	return list
end

-- Splits items into grid rows of perRow buttons ({ items = { ... } }), appended to rows
function AM.AddItemRows(rows, items, perRow)
	local current
	for i, it in ipairs(items) do
		if (i - 1) % perRow == 0 then
			current = { items = {} }
			table.insert(rows, current)
		end
		table.insert(current.items, it)
	end
end

-- "Total: 57 items in 6 stacks"
function AM.TotalText(count, stacks, suffix)
	return string.format("Total: |cffffffff%s|r %s in |cffffffff%d|r %s%s", AM.FormatNumber(count),
		count == 1 and "item" or "items", stacks, stacks == 1 and "stack" or "stacks", suffix or "")
end

---------------------------------------------------------------------------
-- Character list order (Inventory tab; by level in the Guild Bank tab)
---------------------------------------------------------------------------
local CHAR_SORTS = {
	name = { label = "Sort by name", less = function() end },
	level = { label = "Sort by level", less = function(a, b)
		if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
	end },
	-- Most free bag slots first; characters whose bags are not recorded yet last
	free = { label = "Sort by free bag space", less = function(a, b)
		local fa, fb = a.bagFree or -1, b.bagFree or -1
		if fa ~= fb then return fa > fb end
	end },
}

-- Sorts the characters in place by the mode ("name", "level" or "free"), then by name
function AM.SortChars(chars, mode)
	local sort = CHAR_SORTS[mode] or CHAR_SORTS.name
	table.sort(chars, function(a, b)
		local result = sort.less(a, b)
		if result ~= nil then return result end
		return (a.name or "") < (b.name or "")
	end)
	return chars
end

-- Dropdown that picks the list order; the choice is saved in AltMasterDB.settings[settingKey].
-- dropdown:Sync() follows a change made in the options.
function AM.CreateCharSortDropdown(parent, settingKey, modes, onChange)
	local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	dropdown:SetupMenu(function(_, root)
		for _, mode in ipairs(modes) do
			root:CreateRadio(CHAR_SORTS[mode].label,
				function() return AltMasterDB.settings[settingKey] == mode end,
				function()
					AltMasterDB.settings[settingKey] = mode
					dropdown.shownValue = mode
					onChange()
				end)
		end
	end)
	dropdown.shownValue = AltMasterDB.settings[settingKey]
	function dropdown:Sync()
		local value = AltMasterDB.settings[settingKey]
		if self.shownValue == value then return end
		self.shownValue = value
		self:GenerateMenu()
	end
	return dropdown
end
