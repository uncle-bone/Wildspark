-- LFGForever -- core/dropdown.lua
--
-- WildGroups's dropdowns, and the plain list of its own that they, and the
-- Raid groups grid's cell menu, open instead of Blizzard's menu while
-- Blizzard's Gamepad UI (Beta) is on.
--
-- With Gamepad UI on, every Blizzard menu an addon opens taints Blizzard's
-- gamepad manager, and closing the window then raises ADDON_ACTION_FORBIDDEN
-- (.claude/rules/gamepad-ui.md, the chain). The list is drawn from the menu
-- description each menu's own generator builds, the same in both modes, and
-- picks a row through the row's own Pick, so no Blizzard menu opens at all.
-- Gamepad UI is read at every open of a menu (LFGF.GamepadUIOn).
-- .claude/rules/gamepad-dropdown.md

local _, root = ...
local LFGF = root.WildGroups

local ROW_HEIGHT = 20
-- Blizzard's menu: the rows sit 8 in from the sides and the top, 15 off the
-- bottom (MenuStyle1Mixin:GetInset), and the art reaches 10 out and 3 up past
-- them (MenuStyle1Mixin:Generate, Mainline/MenuTemplates.lua).
local LIST_INSET_SIDE, LIST_INSET_TOP, LIST_INSET_BOTTOM = 8, 8, 15
-- A tick's room left of the text, and a sub-list arrow's or a row button's
-- at the right (MenuVariants.CreateCheckbox / CreateSubmenuArrow).
local TICK_ROOM, ARROW_ROOM = 20, 16

-- Every dropdown LFGF.CreateDropdown made, to arm when Gamepad UI is turned on.
local dropdowns = setmetatable({}, { __mode = "k" })
-- [dropdown] = Blizzard's own four methods, kept when ours went on. Also how
-- the list tells a dropdown from a context menu's handle.
local armed = setmetatable({}, { __mode = "k" })
-- [menu row description] = its own button in our list (LFGF.AddMenuRowButton).
-- Kept here, not on Blizzard's description.
local rowButtons = setmetatable({}, { __mode = "k" })
-- The list frame, built on the first open. Each open sets `owner` (the frame
-- it hangs under), `pages` (the open description, then each sub-list), and
-- `source`: the armed dropdown it is open for, or a context menu's handle.
-- They are read only while the list is shown, so a close leaves them.
local list

local function OwnsList(dropdown)
	return list ~= nil and list:IsShown() and list.source == dropdown
end

--- Hide the list and tell Blizzard's manager. A dropdown's own CloseMenu
--- calls this first, then Blizzard's, which brings the dropdown's text up to
--- date (DropdownButtonMixin:CloseMenu: SignalUpdate).
local function HideList()
	if not (list and list:IsShown()) then
		return
	end
	list:UnregisterEvent("GLOBAL_MOUSE_DOWN")
	list:Hide()
	LFGF.GamepadUIListHidden(list)
end

--- Close the open list, if any: a dropdown's through its CloseMenu, as
--- Blizzard's menu closing does.
local function Close()
	if not (list and list:IsShown()) then
		return
	end
	local source = list.source
	if armed[source] then
		source:CloseMenu()
	else
		HideList()
	end
end

--- The rows a page shows: Back first in a sub-list, then the sub-list's own
--- row when it can be picked itself (an activity group's tick), then its
--- rows. A row with no text is a divider or a spacer, and is left out.
local function Entries(page, isSubList)
	local entries = {}
	if isSubList then
		entries[1] = { back = true }
		if page:HasResponder() then
			entries[#entries + 1] = { element = page, leaf = true }
		end
	end
	for _, element in page:EnumerateElementDescriptions() do
		if MenuUtil.GetElementText(element) ~= nil then
			entries[#entries + 1] = { element = element }
		end
	end
	return entries
end

local function IsTitle(entry)
	local element = entry.element
	return element ~= nil and not entry.leaf and not element:HasResponder() and not element:CanOpenSubmenu()
end

local Redraw, OnRowClick

--- A row's own button: shows its tooltip with the mouse, runs its click and
--- draws the list again where it is. Hidden, it does nothing (OnRowClick).
local function BuildRowButton(row)
	local extra = CreateFrame("Button", nil, row)
	extra:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	extra:Hide()
	extra:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		self.info.tooltip(GameTooltip)
		GameTooltip:Show()
	end)
	extra:SetScript("OnLeave", function(self)
		if GameTooltip:IsOwned(self) then
			GameTooltip:Hide()
		end
	end)
	extra:SetScript("OnClick", function(self)
		if not self:IsVisible() then
			return
		end
		if GameTooltip:IsOwned(self) then
			GameTooltip:Hide()
		end
		self.info.onClick()
		if list:IsShown() then
			Redraw()
		end
	end)
	return extra
end

--- Dress a row's button from its info, or hide it.
local function DrawRowButton(extra, info)
	extra.info = info
	if not info then
		extra:Hide()
		return
	end
	extra:SetSize(info.width, info.height)
	if info.atlas then
		local atlas = type(info.atlas) == "function" and info.atlas() or info.atlas
		extra:SetNormalAtlas(atlas)
		extra:SetHighlightAtlas(atlas, "ADD")
	else
		extra:SetNormalTexture(info.texture)
		extra:SetHighlightTexture(info.texture, "ADD")
	end
	extra:Show()
end

--- A pickable row: a Button, so Blizzard's pad navigation stops on it
--- (SmartNavigation_CanFocusFrame).
local function Button(index)
	local row = list.Buttons[index]
	if row then
		return row
	end
	row = CreateFrame("Button", nil, list)
	row:SetHeight(ROW_HEIGHT)
	-- Blizzard's menu row highlight (MenuVariants.CreateHighlight).
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.Box = row:CreateTexture(nil, "ARTWORK")
	row.Box:SetPoint("LEFT")
	row.Tick = row:CreateTexture(nil, "OVERLAY")
	row.Tick:SetPoint("CENTER", row.Box, "CENTER")
	row.Arrow = row:CreateTexture(nil, "ARTWORK")
	row.Arrow:SetSize(ARROW_ROOM, ARROW_ROOM)
	row.Arrow:SetPoint("RIGHT")
	row.Arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
	row.Text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.Extra = BuildRowButton(row)
	row:SetScript("OnClick", function(self) OnRowClick(self) end)
	-- A row's own tooltip and hover handlers: with the mouse, and with the pad,
	-- whose focus runs these scripts too (FocusEnter, FocusExit). So a row must
	-- not come from a menu helper that expects Blizzard's own frame, such as
	-- CreateHighlightRadio.
	-- No OnEnter METHOD on the row, or Blizzard's HandleOnEnter calls it.
	row:SetScript("OnEnter", function(self)
		if self.entry.element then
			self.entry.element:HandleOnEnter(self)
		end
	end)
	row:SetScript("OnLeave", function(self)
		if self.entry.element then
			self.entry.element:HandleOnLeave(self)
		end
	end)
	list.Buttons[index] = row
	return row
end

--- A title: a plain Frame, so the pad never stops on it.
local function Label(index)
	local label = list.Labels[index]
	if label then
		return label
	end
	label = CreateFrame("Frame", nil, list)
	label:SetHeight(ROW_HEIGHT)
	label.Text = label:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	label.Text:SetPoint("LEFT", label, "LEFT", 0, 0)
	list.Labels[index] = label
	return label
end

local function DrawButton(row, entry)
	local element = entry.element
	local check = element ~= nil and element:IsCheckbox()
	local radio = element ~= nil and element:IsRadio()
	row.Box:SetShown(check or radio)
	row.Tick:SetShown((check or radio) and element:IsSelected())
	if check then
		row.Box:SetAtlas("common-dropdown-ticksquare", true)
		row.Tick:SetAtlas("common-dropdown-icon-checkmark-yellow", true)
	elseif radio then
		row.Box:SetAtlas("common-dropdown-tickradial", true)
		row.Tick:SetAtlas("common-dropdown-icon-radialtick-yellow", true)
	end
	row.Arrow:SetShown(element ~= nil and not entry.leaf and element:CanOpenSubmenu())
	local enabled = element == nil or element:IsEnabled()
	row:SetEnabled(enabled)
	row.Text:SetFontObject(enabled and GameFontHighlight or GameFontDisable)
	row.textLeft = (check or radio) and TICK_ROOM or 0
	row.Text:ClearAllPoints()
	row.Text:SetPoint("LEFT", row, "LEFT", row.textLeft, 0)
	if entry.back then
		row.Text:SetText(BACK)
	else
		row.Text:SetText(MenuUtil.GetElementText(element))
	end
	DrawRowButton(row.Extra, element ~= nil and rowButtons[element] or nil)
end

--- The room a row's text needs, or 0 when its width cannot be read.
local function RowWidth(row)
	local textWidth = LFGF.ReadableNumbers(row.Text:GetStringWidth()) or 0
	if not row.Box then
		return textWidth
	end
	return row.textLeft + textWidth + ARROW_ROOM
end

--- The owner's width in the list's units: the list keeps the UI's scale
--- while the window may have another (Window scale, window-scale.md).
local function OwnerWidth(owner)
	local width, ownerScale, listScale = LFGF.ReadableNumbers(owner:GetWidth(),
		owner:GetEffectiveScale(), list:GetEffectiveScale())
	if not width or listScale <= 0 then
		return 0
	end
	return width * ownerScale / listScale
end

local function Draw()
	local pages = list.pages
	local page = pages[#pages]
	for _, row in ipairs(list.Buttons) do
		row:Hide()
	end
	for _, label in ipairs(list.Labels) do
		label:Hide()
	end
	list.shownRows = {}
	local buttons, labels, width = 0, 0, OwnerWidth(list.owner) - 2 * LIST_INSET_SIDE
	for index, entry in ipairs(Entries(page, #pages > 1)) do
		local row
		if IsTitle(entry) then
			labels = labels + 1
			row = Label(labels)
			row.Text:SetText(MenuUtil.GetElementText(entry.element))
		else
			buttons = buttons + 1
			row = Button(buttons)
		end
		row.entry = entry
		if row.Box then
			DrawButton(row, entry)
		end
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", list, "TOPLEFT", LIST_INSET_SIDE, -LIST_INSET_TOP - (index - 1) * ROW_HEIGHT)
		row:SetPoint("RIGHT", list, "RIGHT", -LIST_INSET_SIDE, 0)
		row:Show()
		list.shownRows[index] = row
		width = math.max(width, RowWidth(row))
	end
	list.drawnDepth = #pages
	list:SetSize(width + 2 * LIST_INSET_SIDE, #list.shownRows * ROW_HEIGHT + LIST_INSET_TOP + LIST_INSET_BOTTOM)
end

--- The row the pad's highlight goes to: the first that can be picked, else
--- the first the pad can stop on.
local function FirstRow()
	for _, row in ipairs(list.shownRows) do
		if row.Box and row:IsEnabled() then
			return row
		end
	end
	return list.Buttons[1]
end

--- Draw the open list again. The rows are the same frames whatever they show,
--- so the pad's highlight would stay where it was: on another row's words, or
--- on a row now hidden. It goes to the first row when a sub-list opened or
--- closed, or when its own row is gone (core/gamepadnav.lua, MoveOnRedraw).
function Redraw()
	local depth = list.drawnDepth
	Draw()
	LFGF.GamepadNav.MoveOnRedraw(list, FirstRow(), list.drawnDepth ~= depth)
end

--- A press on a row, by the pad's A or the mouse: Back and a sub-list move
--- in place; anything else is picked with no menu open, through the row's
--- own Pick (MenuElementDescriptionProxyMixin:Pick, Menu.lua), which answers
--- what Blizzard's menu would do next: Refresh or Open keep it open, drawn
--- again (AttributeRespond); anything else closes it. A dropdown hears of
--- the pick as from Blizzard's menu, through its own OnMenuResponse with the
--- row (DropdownButtonMixin:RegisterMenu, Menu.lua's
--- ExecuteMenuReponseCallbacks): a pick with no menu sends it nothing.
--- A hidden row does nothing: the pad's A presses the highlighted button
--- without asking whether it is shown (SmartNavigation.lua, Click).
function OnRowClick(row)
	if not row:IsVisible() then
		return
	end
	local entry, pages = row.entry, list.pages
	if entry.back then
		pages[#pages] = nil
		Redraw()
		return
	end
	local element = entry.element
	if not entry.leaf and element:CanOpenSubmenu() then
		pages[#pages + 1] = element
		Redraw()
		return
	end
	local source = list.source
	local responded, response = element:Pick(MenuInputContext.MouseButton, "LeftButton")
	if not responded then
		return
	end
	if armed[source] then
		source:OnMenuResponse(nil, element)
	end
	-- The pick, or the dropdown's rebuild, may have closed the list or
	-- opened another in its place.
	local stillOurs = list:IsShown() and list.source == source
	if response == MenuResponse.Refresh or response == MenuResponse.Open then
		if stillOurs then
			Redraw()
		end
	elseif stillOurs then
		Close()
	end
end

local function BuildList()
	-- On UIParent and FULLSCREEN_DIALOG, as Blizzard's menus are
	-- (MenuManagerMixin:AcquireMenu), so it keeps the game's size whatever
	-- the Window scale (window-scale.md, S6). Named for /framestack.
	list = CreateFrame("Frame", "LFGForeverDropdownList", UIParent)
	list:SetFrameStrata("FULLSCREEN_DIALOG")
	list:SetToplevel(true)
	list:SetClampedToScreen(true)
	list:EnableMouse(true)
	list:Hide()
	local background = list:CreateTexture(nil, "BACKGROUND")
	background:SetAtlas("common-dropdown-bg")
	background:SetPoint("TOPLEFT", list, "TOPLEFT", -10, 3)
	background:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", 10, -3)
	background:SetAlpha(0.925)
	list.Buttons, list.Labels, list.shownRows = {}, {}, {}
	-- B on the pad: Blizzard's navigation asks the focused frame for this
	-- first, behind its own barrier (SmartNavigationMixin:AttemptClose), so B
	-- closes the list and leaves the window open.
	list.SmartNavigationCloseHandler = function()
		Close()
		return true
	end
	-- A mouse down outside the list and its owner closes it, as one outside
	-- every menu closes Blizzard's (MenuManagerMixin:HandleGlobalMouseEvent).
	-- Registered only while the list is open.
	list:SetScript("OnEvent", function(self)
		if self:IsMouseOver() or (self.owner and self.owner:IsMouseOver()) then
			return
		end
		Close()
	end)
end

--- Open our list under `owner`, from `description`, for `source`: an armed
--- dropdown or a context menu's handle. Any list already open closes first.
local function Open(owner, description, source)
	if list == nil then
		BuildList()
	end
	Close()
	list.owner, list.source = owner, source
	list.pages = { description }
	Draw()
	list:ClearAllPoints()
	list:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
	list:Show()
	list:RegisterEvent("GLOBAL_MOUSE_DOWN")
	LFGF.GamepadUIListShown(list)
end

--- Put our four methods on a dropdown, keeping Blizzard's. Only OpenMenu asks
--- whether Gamepad UI is on: the other three act on our list only while it is
--- open, and otherwise run Blizzard's own. A method written onto a frame stays
--- until /reload, so a dropdown is armed once, and only once Gamepad UI has
--- been on: Blizzard's own methods drive the menu system every addon shares,
--- and a mouse player's clicks must not run it through ours.
local function Arm(dropdown)
	if armed[dropdown] then
		return
	end
	local blizzard = {
		OpenMenu = dropdown.OpenMenu,
		CloseMenu = dropdown.CloseMenu,
		IsMenuOpen = dropdown.IsMenuOpen,
		GenerateMenu = dropdown.GenerateMenu,
	}
	armed[dropdown] = blizzard

	-- The pad's A and the mouse both arrive here, through the dropdown's own
	-- OnMouseDown_Intrinsic (DropdownButton.lua).
	function dropdown:OpenMenu()
		if not LFGF.GamepadUIOn() then
			return blizzard.OpenMenu(self)
		end
		if not self:IsEnabled() or self:IsMenuOpen() then
			return
		end
		self:GenerateMenu()
		local description = self:GetMenuDescription()
		if description and description:HasElements() then
			Open(self, description, self)
		end
	end
	function dropdown:CloseMenu()
		if OwnsList(self) then
			HideList()
		end
		return blizzard.CloseMenu(self)
	end
	function dropdown:IsMenuOpen()
		return OwnsList(self) or blizzard.IsMenuOpen(self)
	end
	-- A rebuild of an open list (a My filters row deleted, the activities
	-- arriving late) draws it again, from the top; one that leaves nothing to
	-- show, or disables the dropdown, closes it.
	function dropdown:GenerateMenu()
		blizzard.GenerateMenu(self)
		if not OwnsList(self) then
			return
		end
		local description = self:GetMenuDescription()
		if self:IsEnabled() and description and description:HasElements() then
			list.pages = { description }
			Redraw()
		else
			self:CloseMenu()
		end
	end
end

-------------------------------------------------------
---------- What other files call
-------------------------------------------------------

--- Make one of WildGroups's dropdowns: `CreateFrame("DropdownButton", nil,
--- parent, template)`, `template` nil for one with no template. Armed at
--- once with Gamepad UI on; otherwise when it is turned on.
function LFGF.CreateDropdown(parent, template)
	local dropdown = CreateFrame("DropdownButton", nil, parent, template)
	dropdowns[dropdown] = true
	if LFGF.GamepadUIOn() then
		Arm(dropdown)
	end
	return dropdown
end

--- Arm every dropdown made so far: called by core/gamepadui.lua when Gamepad
--- UI is turned on. Turning it off needs nothing: an armed dropdown runs
--- Blizzard's own menu then.
function LFGF.ArmDropdowns()
	for dropdown in pairs(dropdowns) do
		Arm(dropdown)
	end
end

--- Close our list if one is open. core/gamepadui.lua calls it before the
--- window leaves Blizzard's manager, so the list leaves first.
LFGF.CloseOwnMenu = Close

--- A context menu on `owner` from `generator(owner, rootDescription, ...)`.
--- Blizzard's (MenuUtil.CreateContextMenu, its menu returned) with Gamepad UI
--- off; with it on, our list under `owner`, built as Blizzard builds a
--- context menu's description (CreateRootMenuDescription, then
--- PopulateDescription: the generator and the menu modifiers of its tag),
--- and a handle whose Close closes that list only, and does nothing once it
--- is closed or another took its place. Nil for a menu with no rows. Our
--- list runs none of the root's released callbacks: a handle kept after its
--- list closed is harmless to close.
function LFGF.OpenContextMenu(owner, generator, ...)
	if not LFGF.GamepadUIOn() then
		return MenuUtil.CreateContextMenu(owner, generator, ...)
	end
	local description = MenuUtil.CreateRootMenuDescription(MenuVariants.GetDefaultContextMenuMixin())
	Menu.PopulateDescription(generator, owner, description, ...)
	if not description:HasElements() then
		return nil
	end
	local handle = {}
	function handle:Close()
		if list:IsShown() and list.source == self then
			HideList()
		end
	end
	Open(owner, description, handle)
	return handle
end

--- A button at the right end of one menu row, in our list: a Button, so the
--- pad stops on it too. Blizzard's menu draws its own from the row's
--- initializer; this only records it for our list, keyed by the row's
--- description (nothing is written onto it). `info`:
---   atlas    the art's atlas, or a function answering it at each draw;
---   texture  a file, when there is no atlas;
---   width, height;
---   tooltip  function(tooltip) that fills GameTooltip, shown with the mouse;
---   onClick  function() run on a click; the list is drawn again after it,
---            where it is, unless the click closed it.
function LFGF.AddMenuRowButton(description, info)
	rowButtons[description] = info
end
