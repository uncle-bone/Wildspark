-- LFGForever -- core/gamepadnav.lua
-- The D-pad going element by element in Blizzard's Gamepad UI. Every control
-- of the window gets its four neighbours written through Blizzard's own
-- setter, so the pad moves along rows and columns instead of to the nearest
-- centre: the players list on the left, everything else on the right. A list
-- (the players list, Whispers, Player ratings) is one row per listing, the
-- listing first and its buttons after it, and scrolls one listing at a time
-- as the highlight moves; the Raid manager's scroll frame brings a selected
-- control into view. WildGroups's own popup (core/popup.lua) gets its links
-- too, a column of its own, and starts on its box. core/gamepadui.lua hands
-- it the window at every open, and the popup at every show.
-- .claude/rules/gamepad-navigation.md

local _, root = ...
local LFGF = root.WildGroups

local Nav = {}
LFGF.GamepadNav = Nav

--- How many times Rebuild ran, for the specs.
Nav.rebuilds = 0

-- Controls whose centres are within this of a row's first (top) control
-- share its row.
local ROW_TOLERANCE = 9

-- Blizzard's slot for a link, "smartNavigationOverride-" .. dirKey
-- (Blizzard_GamepadSmartNavigation/Utility.lua, AddJumpNavigationOverride).
local LINK_KEY = "smartNavigationOverride-"
local DIRECTION_KEYS = { "left", "right", "up", "down" }

-- Left out of the pad's reach: the window's drag bar and grip, and the three
-- side tabs that open Blizzard's Group Finder. WildGroups's own tab is never
-- walked, so no link reaches it.
local IGNORED_KEYS = { "DragBar", "ResizeButton", "ListingTab", "BrowsingTab", "WhoListingTab" }

-- The window from its first open, and our popup from its first show. Either
-- can come first: a popup needs no window.
local window = nil
local popup = nil

--- Blizzard's setter, and with it the directions and the helpers below: all
--- defined by one file (Blizzard_GamepadSmartNavigation/Utility.lua).
local function SettersLoaded()
	return type(SmartNavigation_AddJumpNavigationOverride) == "function"
end

-------------------------------------------------------
---------- Measuring
-------------------------------------------------------

--- A control's place: its centre, its left and right edges, and its spot,
--- the span up and down are measured from: the whole frame, but for a Button
--- whose label ends before its centre (a section header, as wide as its
--- section), its left edge to its label's end. Nil when its geometry cannot
--- be read: a secret, or no anchor.
function Nav.Measure(frame)
	local x, y = LFGF.ReadableNumbers(frame:GetCenter())
	local left, right = LFGF.ReadableNumbers(frame:GetLeft(), frame:GetRight())
	if x == nil or left == nil then
		return nil
	end
	local box = { frame = frame, x = x, y = y, left = left, right = right, spotLeft = left, spotRight = right }
	if LFGF.Readable(frame:IsObjectType("Button"), false) == true then
		local label = frame:GetFontString()
		local text = label and LFGF.Readable(label:GetText(), nil)
		if text ~= nil and text ~= "" then
			local labelRight = LFGF.ReadableNumbers(label:GetRight())
			if labelRight ~= nil and labelRight < x then
				box.spotRight = labelRight
			end
		end
	end
	return box
end

-------------------------------------------------------
---------- When to rebuild
-------------------------------------------------------

local pending = false

--- One rebuild on the next frame, however many changes ask for it.
function Nav.Schedule()
	if pending then return end
	pending = true
	C_Timer.After(0, function()
		pending = false
		Nav.Rebuild()
	end)
end

local function ScheduleFromHook()
	Nav.Schedule()
end

-- Every frame walked gets one OnShow and one OnHide hook (a tab switch, a
-- section collapsing, Compact mode, a button swapped on a row). Weak keys: a
-- frame is never collected, but nothing here should be the reason.
local hooked = setmetatable({}, { __mode = "k" })

local function Hook(frame)
	if hooked[frame] then return end
	hooked[frame] = true
	frame:HookScript("OnShow", ScheduleFromHook)
	frame:HookScript("OnHide", ScheduleFromHook)
end

-------------------------------------------------------
---------- The controls, in two columns
-------------------------------------------------------

--- A ScrollBox list (ScrollBox.lua, ScrollBoxListMixin).
local function IsList(frame)
	return type(frame.ForEachFrame) == "function" and type(frame.ScrollToElementDataIndex) == "function"
end

--- A scroll bar (ScrollBar.lua, ScrollBarMixin): its steppers and thumb are
--- Buttons, and the lists scroll with the highlight instead.
local function IsScrollBar(frame)
	return type(frame.GetThumb) == "function" and type(frame.GetTrack) == "function"
end

local function IsScrollFrame(frame)
	return LFGF.Readable(frame:IsObjectType("ScrollFrame"), false) == true
end

--- What Blizzard's own search would stop on (SmartNavigation_CanFocusFrame,
--- Utility.lua), shown and not left out.
local function Focusable(frame)
	return frame:IsVisible() and SmartNavigation_CanFocusFrame(frame)
		and not SmartNavigation_IsFrameIgnored(frame)
end

local Walk

--- A list as rows: one per listing it shows, in its order (Blizzard sorts its
--- frames by their data index, ScrollBoxListView.lua, SortFrames), the
--- listing itself first and its controls after it, left to right. The first
--- row is marked when listings lie above it, the last when they lie below:
--- the highlight stays there until the list has scrolled (OnSelect). The
--- list tells us when the rows it holds change (new results, a scroll):
--- registered at every walk, as Blizzard's registry keeps one callback per
--- owner (CallbackRegistry.lua, RegisterCallback).
local function ListBlock(list, seen)
	list:RegisterCallback(ScrollBoxListMixin.Event.OnDataRangeChanged, ScheduleFromHook, Nav)
	local rows, first, last = {}, nil, nil
	list:ForEachFrame(function(element)
		local index = type(element.GetElementDataIndex) == "function" and element:GetElementDataIndex() or nil
		if type(index) == "number" then
			first = first and math.min(first, index) or index
			last = last and math.max(last, index) or index
		end
		local row = {}
		if Focusable(element) then
			row[1] = Nav.Measure(element)
		end
		local inner = {}
		for _, child in ipairs({ element:GetChildren() }) do
			Walk(child, inner, {}, seen)
		end
		table.sort(inner, function(a, b) return a.x < b.x end)
		for _, box in ipairs(inner) do
			row[#row + 1] = box
		end
		if #row > 0 then
			rows[#rows + 1] = row
		end
	end)
	if #rows > 0 and first ~= nil then
		if first > 1 then
			rows[1].moreAbove = true
		end
		if list:FindElementData(last + 1) ~= nil then
			rows[#rows].moreBelow = true
		end
	end
	return { container = list, rows = rows }
end

--- Every control under `frame` into `fixed`; a list or a scroll frame met on
--- the way becomes a block of rows of its own. Walks every child, hidden ones
--- too, so each gets its hooks.
function Walk(frame, fixed, blocks, seen)
	if seen[frame] then return end
	seen[frame] = true
	Hook(frame)
	if IsScrollBar(frame) then
		return
	end
	if IsList(frame) then
		blocks[#blocks + 1] = ListBlock(frame, seen)
		return
	end
	if IsScrollFrame(frame) then
		local inner = {}
		for _, child in ipairs({ frame:GetChildren() }) do
			Walk(child, inner, blocks, seen)
		end
		blocks[#blocks + 1] = { container = frame, rows = Nav.Rows(inner) }
		return
	end
	if Focusable(frame) then
		local box = Nav.Measure(frame)
		if box then
			fixed[#fixed + 1] = box
		end
	end
	for _, child in ipairs({ frame:GetChildren() }) do
		Walk(child, fixed, blocks, seen)
	end
end

--- The controls in rows: top to bottom, each left to right; a control joins
--- a row when its centre is within ROW_TOLERANCE of the row's first.
function Nav.Rows(boxes)
	local sorted = {}
	for index, box in ipairs(boxes) do
		sorted[index] = box
	end
	table.sort(sorted, function(a, b)
		if a.y ~= b.y then return a.y > b.y end
		return a.x < b.x
	end)
	local rows, row = {}, nil
	for _, box in ipairs(sorted) do
		if row == nil or row[1].y - box.y > ROW_TOLERANCE then
			row = { box }
			rows[#rows + 1] = row
		else
			row[#row + 1] = box
		end
	end
	for _, each in ipairs(rows) do
		table.sort(each, function(a, b) return a.x < b.x end)
	end
	return rows
end

--- One column: the rows of the controls under `roots`, top to bottom, each
--- block of a list or a scroll frame kept whole, where its frame's centre is.
local function Column(roots, seen)
	local fixed, blocks = {}, {}
	for _, root in ipairs(roots) do
		Walk(root, fixed, blocks, seen)
	end
	local entries = {}
	for _, row in ipairs(Nav.Rows(fixed)) do
		entries[#entries + 1] = { y = row[1].y, rows = { row } }
	end
	for _, block in ipairs(blocks) do
		if #block.rows > 0 then
			local box = Nav.Measure(block.container)
			local y = box and box.y or block.rows[1][1].y
			entries[#entries + 1] = { y = y, rows = block.rows }
		end
	end
	table.sort(entries, function(a, b) return a.y > b.y end)
	local rows = {}
	for _, entry in ipairs(entries) do
		for _, row in ipairs(entry.rows) do
			rows[#rows + 1] = row
		end
	end
	return rows
end

--- The window's controls in two columns of rows: `left`, the players list;
--- `right`, the filter panel (its tabs and whichever tab shows), the search
--- row, Report a bug, the Compact mode toggle, the Raid manager line and the
--- close button. The search row stays on the right in Compact mode too, over
--- the list.
function Nav.Columns(frame)
	local columns = { left = {}, right = {} }
	if frame == nil or not SettersLoaded() then
		return columns
	end
	local content = frame.Content
	local panel = content.FilterPanel
	local seen = {}
	columns.left = Column({ content.ListPanel }, seen)
	columns.right = Column({ panel, panel.SearchRow, content.ReportBug, frame.CompactToggle,
		frame.AutoRespondIndicator, frame.CloseButton }, seen)
	return columns
end

-------------------------------------------------------
---------- The links
-------------------------------------------------------

--- The control in `row` closest to `box`: the one whose frame is nearest the
--- box's spot (0 if they overlap), then the one whose centre is nearest the
--- spot's, then the leftmost.
local function Closest(box, row)
	local spotCentre = (box.spotLeft + box.spotRight) / 2
	local best, bestGap, bestDistance
	for _, target in ipairs(row) do
		local gap = math.max(0, math.max(box.spotLeft, target.left) - math.min(box.spotRight, target.right))
		local distance = math.abs(target.x - spotCentre)
		if best == nil or gap < bestGap or (gap == bestGap and distance < bestDistance) then
			best, bestGap, bestDistance = target, gap, distance
		end
	end
	return best
end

local function Span(row)
	local left, right = row[1].left, row[1].right
	for _, box in ipairs(row) do
		left = math.min(left, box.left)
		right = math.max(right, box.right)
	end
	return left, right
end

--- The row of `other` nearest above `row` (below, when `below`) whose span
--- overlaps it: where up and down go from a column's top and bottom, so the
--- moved search row and the list in Compact mode reach each other, and two
--- columns side by side do not.
local function Stacked(row, other, below)
	local rowLeft, rowRight = Span(row)
	local best
	for _, candidate in ipairs(other) do
		local y = candidate[1].y
		local left, right = Span(candidate)
		local onSide = (below and y < row[1].y) or (not below and y > row[1].y)
		if onSide and left < rowRight and rowLeft < right then
			if best == nil or (below and y > best[1].y) or (not below and y < best[1].y) then
				best = candidate
			end
		end
	end
	return best
end

--- The row of `other` closest in height to `row` that lies wholly to its
--- right (`toRight`) or left: where left and right go from a row's ends, so
--- the players list and the filters reach each other.
local function Beside(row, other, toRight)
	local rowLeft, rowRight = Span(row)
	local best, bestGap
	for _, candidate in ipairs(other) do
		local left, right = Span(candidate)
		local onSide = (toRight and left >= rowRight) or (not toRight and right <= rowLeft)
		if onSide then
			local gap = math.abs(candidate[1].y - row[1].y)
			if best == nil or gap < bestGap then
				best, bestGap = candidate, gap
			end
		end
	end
	return best
end

--- Each control's four links, by its frame: { left, right, up, down }, each
--- a frame or true (the highlight stays put). Along a row, left and right;
--- up and down to the closest spot in the next row of its column. Past a
--- row's end, the other column's row closest in height that lies wholly on
--- that side: right from a listing's + to the filters, left from a filter
--- row's start to a listing's +. Above a column's top and below its bottom,
--- the other column only when it lies above or below (Compact mode). Above
--- the first listing a list shows and below its last, while it holds more,
--- the highlight stays.
function Nav.Links(left, right)
	local links = {}
	local function Fill(rows, other)
		for r, row in ipairs(rows) do
			for i, box in ipairs(row) do
				local link = {}
				if i > 1 then
					link.left = row[i - 1].frame
				else
					local target = Beside(row, other, false)
					link.left = target and target[#target].frame or true
				end
				if i < #row then
					link.right = row[i + 1].frame
				else
					local target = Beside(row, other, true)
					link.right = target and target[1].frame or true
				end
				if row.moreAbove then
					link.up = true
				elseif r > 1 then
					link.up = Closest(box, rows[r - 1]).frame
				else
					local target = Stacked(row, other, false)
					link.up = target and Closest(box, target).frame or true
				end
				if row.moreBelow then
					link.down = true
				elseif r < #rows then
					link.down = Closest(box, rows[r + 1]).frame
				else
					local target = Stacked(row, other, true)
					link.down = target and Closest(box, target).frame or true
				end
				links[box.frame] = link
			end
		end
	end
	Fill(left, right)
	Fill(right, left)
	return links
end

-------------------------------------------------------
---------- Writing them
-------------------------------------------------------

local function Direction(dirKey)
	return SMART_NAV_INPUT_DIRECTION[string.upper(dirKey)]
end

--- Write the drag bar, the grip and the three Blizzard side tabs off the
--- pad's reach, each once: a frame already marked is left alone.
local function MarkIgnored(frame)
	for _, key in ipairs(IGNORED_KEYS) do
		local ignored = frame[key]
		if ignored and ignored.smartNavigationIgnored ~= true then
			SmartNavigation_MarkFrameIgnored(ignored)
		end
	end
end

--- Write every link that differs from its slot, through Blizzard's setter,
--- a frame reference or true, never a function: Blizzard calls a function
--- link outside its protected call on purpose (Utility.lua,
--- SmartNavigation_GetNavigationOverrideFrame).
local function Write(links)
	for frame, link in pairs(links) do
		for _, dirKey in ipairs(DIRECTION_KEYS) do
			local value = link[dirKey]
			if frame[LINK_KEY .. dirKey] ~= value then
				SmartNavigation_AddJumpNavigationOverride(frame, Direction(dirKey), value)
			end
		end
	end
end

--- Our popup's controls in rows: its own frame for the pad (Blizzard's
--- manager focuses it apart from the window), so one column, its edges
--- staying put. Its box sits centred over two buttons side by side, each
--- further to the side than below, out of Blizzard's 45-degree search.
function Nav.PopupRows(frame)
	return Column({ frame }, {})
end

--- The window's links while it is shown, and our popup's while it is, each
--- on its own: the pad moves in one of them at a time. Nothing while
--- LFGF.CanWriteGamepadNavigation says no.
function Nav.Rebuild()
	Nav.rebuilds = Nav.rebuilds + 1
	if not LFGF.CanWriteGamepadNavigation() then
		return
	end
	if window ~= nil and window:IsShown() then
		MarkIgnored(window)
		local columns = Nav.Columns(window)
		Write(Nav.Links(columns.left, columns.right))
	end
	if popup ~= nil and popup:IsShown() then
		Write(Nav.Links(Nav.PopupRows(popup), {}))
	end
end

-------------------------------------------------------
---------- Scrolling with the highlight
-------------------------------------------------------

--- A listing selected: the list brings the next listing, the previous one,
--- and last the selected one into view, the least it can, at once, so a
--- jump link always finds its target shown. Blizzard scrolls only after its
--- own search (SmartNavigation.lua, Navigate, HandleScroll), never after a
--- jump link.
local function ScrollList(list, element)
	local index = element:GetElementDataIndex()
	if type(index) ~= "number" then
		return
	end
	local nearest, now = ScrollBoxConstants.AlignNearest, ScrollBoxConstants.NoScrollInterpolation
	list:ScrollToElementDataIndex(index + 1, nearest, nil, now)
	list:ScrollToElementDataIndex(index - 1, nearest, nil, now)
	list:ScrollToElementDataIndex(index, nearest, nil, now)
	Nav.Schedule()
end

--- A control selected in a scroll frame (the Raid manager): scrolled the
--- least that shows it whole. Blizzard's wiring (core/raidmanager.lua) keeps
--- the offset within the range: the bar saturates the percentage and sets the
--- frame's scroll back from it (ScrollUtil.lua:215-269,
--- InitScrollFrameWithScrollBar; ScrollBar.lua:155-179; ScrollController.lua:176).
local function ScrollFrameTo(scrollFrame, button)
	local top, bottom = LFGF.ReadableNumbers(scrollFrame:GetTop(), scrollFrame:GetBottom())
	local buttonTop, buttonBottom = LFGF.ReadableNumbers(button:GetTop(), button:GetBottom())
	local offset = LFGF.ReadableNumbers(scrollFrame:GetVerticalScroll())
	if top == nil or buttonTop == nil or offset == nil then
		return
	end
	local target = offset
	if buttonBottom < bottom then
		target = offset + (bottom - buttonBottom)
	elseif buttonTop > top then
		target = offset - (buttonTop - top)
	end
	scrollFrame:SetVerticalScroll(target)
end

--- Blizzard's select hook: SelectButton calls the active window's
--- SmartNavigationOnSelect(window, button) inside a protected call
--- (SmartNavigation.lua, SelectButton; SecureHelper.SecureCallOptionalFunction),
--- so nothing here reaches Blizzard's navigation.
local function OnSelect(self, button)
	local element
	local frame = button
	while frame ~= nil and frame ~= self do
		if type(frame.GetElementDataIndex) == "function" then
			element = frame
		elseif IsList(frame) then
			if element ~= nil then
				ScrollList(frame, element)
			end
			return
		elseif IsScrollFrame(frame) then
			ScrollFrameTo(frame, button)
			return
		end
		frame = frame:GetParent()
	end
end

-------------------------------------------------------
---------- The window, our popup and our list
-------------------------------------------------------

--- Put the pad's highlight on `button` of `frame`, if the pad is on that
--- frame; nothing without Blizzard's navigation. Out of combat only, where
--- SetTargetButtonForFrame's wrapper refuses addon code (SmartNavigation.lua).
local function SetHighlight(frame, button)
	local navigation = _G.SmartNavigation
	if type(navigation) ~= "table" or type(navigation.SetTargetButtonForFrame) ~= "function" then
		return
	end
	navigation:SetTargetButtonForFrame(frame, button)
end

--- Called by core/gamepadui.lua at every open of the window: its links on the
--- next frame. No timer for a player with Gamepad UI off.
function Nav.WindowShown(frame)
	window = frame
	frame.SmartNavigationOnSelect = OnSelect
	if LFGF.GamepadUIOn() then
		Nav.Schedule()
	end
end

--- Called by core/gamepadui.lua at every show of our popup: its links on the
--- next frame, after core/popup.lua has laid it out again.
function Nav.PopupShown(frame)
	popup = frame
	Nav.Schedule()
end

--- Where the highlight starts in our popup: its box when it shows one, else
--- its first button, even where that button acts (the Reset popups' Okay,
--- the 1-star warning's Send to chat; gamepad-navigation.md, N13). Called by core/gamepadui.lua
--- only right after Blizzard's manager was told of the popup, which gives
--- the popup its navigation state and makes it the active frame
--- (FrameControlsManager.lua, EnableNavigation; SmartNavigation.lua,
--- HandlePanelOpen), so out of combat with Gamepad UI on. Blizzard's own
--- pick, the top-left control (FindTopLeftButton), lands on the box or on
--- Okay depending on the order it lists them.
function Nav.FocusPopup(frame)
	-- Every WildGroups popup has a first button (gamepad-navigation.md, A13).
	local target = frame.EditBox:IsShown() and frame.EditBox or frame.Buttons[1]
	SetHighlight(frame, target)
end

--- Called by core/dropdown.lua when our open list was drawn again, whose rows
--- are reused: the highlight goes to `first` when the list `moved` to another
--- sub-list, or when the button it is on is no longer shown. Blizzard's
--- navigation leaves it there, and A then presses the hidden button
--- (SmartNavigation.lua, Click). Otherwise it stays where it is.
function Nav.MoveOnRedraw(list, first, moved)
	if not LFGF.CanWriteGamepadNavigation() or type(_G.SmartNavigation) ~= "table" then
		return
	end
	local current = _G.SmartNavigation:GetCurrentButton()
	if moved or (current and not current:IsVisible()) then
		SetHighlight(list, first)
	end
end
