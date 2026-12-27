-- LFGForever -- core/popup.lua
--
-- Every WildGroups popup opens through LFGF.ShowPopup, from its
-- StaticPopupDialogs definition. While the window last opened with Blizzard's
-- Gamepad UI (Beta) off, that is Blizzard's StaticPopup; while it opened with
-- Gamepad UI on, a popup of our own that runs the same definition.
--
-- Why: a StaticPopup an addon shows runs Blizzard's gamepad popup handler as
-- that addon (Blizzard_StaticPopup/StaticPopupGamepad.lua, its PopupOpened
-- and PopupClosed callbacks, fired by StaticPopup_Show and StaticPopup_OnHide,
-- both reading our definition). The handler binds and unbinds the pad's
-- buttons outside Blizzard's secure wrapper, so the binding manager's table
-- of active buttons ends up written by WildGroups (a client probe showed it),
-- and closing the window then raises ADDON_ACTION_FORBIDDEN
-- 'SetPreferredGamepadInteractTarget()'. Our popup is no StaticPopup, so that
-- handler never hears of it; Blizzard's manager is told of it as of the
-- window (core/gamepadui.lua). .claude/rules/gamepad-popup.md

local _, root = ...
local LFGF = root.WildGroups

-- Blizzard's first popup: 320 wide, 135 under the top of the screen
-- (StaticPopupBaseTemplate, GameDialog.xml; StaticPopup_SetUpPosition), its
-- buttons 128 by 21 and 10 apart, its box 130 wide by default
-- (StaticPopupButtonTemplate, the EditBox's baseWidth).
local WIDTH, TOP_OFFSET = 320, -135
local SIDE, TOP, BOTTOM, GAP = 16, 16, 16, 8
local EDITBOX_WIDTH, EDITBOX_HEIGHT = 130, 20
local BUTTON_WIDTH, BUTTON_HEIGHT, BUTTON_GAP = 128, 21, 10
-- A line's height when the text's cannot be read.
local LINE_HEIGHT = 12

-- Whether popups open as ours, read when the window opens (core/gamepadui.lua).
local ownPopups = false
-- Our popup, built on its first show. One at a time, by the author's decision.
local popup

--- Whether LFGF.ShowPopup opens our popup (true) or Blizzard's, until the
--- next call. core/gamepadui.lua calls it each time the window opens, with
--- whether Gamepad UI is on.
function LFGF.UseOwnPopups(on)
	ownPopups = on == true
end

--- The height a line of text takes, or LINE_HEIGHT when it cannot be read.
local function LineHeight(fontString)
	return LFGF.ReadableNumbers(fontString:GetStringHeight()) or LINE_HEIGHT
end

--- Lay out what the popup shows, from the top, in Blizzard's order (the text,
--- the second line, the frame handed in, the box, the buttons;
--- GameDialogMixin:SetupElementAnchoring), and size it to that. Definitions
--- call it too, after changing the second line, as on Blizzard's popup.
local function Resize(self)
	local inserted, box = self.insertedFrame, self.EditBox
	local width = WIDTH
	if inserted then
		width = math.max(width, (LFGF.ReadableNumbers(inserted:GetWidth()) or 0) + 2 * SIDE)
	end
	if box:IsShown() then
		width = math.max(width, (LFGF.ReadableNumbers(box:GetWidth()) or 0) + 2 * SIDE)
	end
	self:SetWidth(width)
	self.Text:SetWidth(width - 2 * SIDE)
	self.SubText:SetWidth(width - 2 * SIDE)

	local y = TOP
	local function Place(region, height)
		region:ClearAllPoints()
		region:SetPoint("TOP", self, "TOP", 0, -y)
		y = y + height + GAP
	end
	if self.Text:IsShown() then
		Place(self.Text, LineHeight(self.Text))
	end
	if self.SubText:IsShown() then
		Place(self.SubText, LineHeight(self.SubText))
	end
	if inserted then
		Place(inserted, LFGF.ReadableNumbers(inserted:GetHeight()) or 0)
	end
	if box:IsShown() then
		Place(box, EDITBOX_HEIGHT)
	end
	local shown = {}
	for _, button in ipairs(self.Buttons) do
		if button:IsShown() then
			shown[#shown + 1] = button
		end
	end
	if #shown > 0 then
		local left = -(#shown * BUTTON_WIDTH + (#shown - 1) * BUTTON_GAP) / 2
		for index, button in ipairs(shown) do
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", self, "TOP", left + (index - 1) * (BUTTON_WIDTH + BUTTON_GAP), -y)
		end
		y = y + BUTTON_HEIGHT + GAP
	end
	self:SetHeight(y - GAP + BOTTOM)
end

--- The first button: OnAccept with the popup's data, then closed unless it
--- answered true, or opened another popup in its place (StaticPopup_OnClick).
local function Accept(button)
	local self = button:GetParent()
	if not self:IsShown() then
		return
	end
	local which, onAccept = self.which, self.dialogInfo.OnAccept
	local keepOpen = onAccept and onAccept(self, self.data)
	if not keepOpen and self.which == which then
		self:Hide()
	end
end

--- A box script that hands the box and the popup's data to the definition's
--- handler of that name, as Blizzard's box does (StaticPopupEditBoxMixin).
local function BoxHandler(name)
	return function(box)
		local handler = popup.dialogInfo[name]
		if handler then
			handler(box, popup.data)
		end
	end
end

local function Build()
	popup = CreateFrame("Frame", "LFGForeverPopup", UIParent)
	popup:SetFrameStrata("DIALOG")
	popup:SetToplevel(true)
	popup:SetClampedToScreen(true)
	popup:EnableMouse(true)
	popup:SetSize(WIDTH, BUTTON_HEIGHT)
	popup:SetPoint("TOP", UIParent, "TOP", 0, TOP_OFFSET)
	-- Hidden before its scripts are attached, so building it runs no OnHide.
	popup:Hide()

	-- Blizzard's dialog box art. Not the template Blizzard's own popup uses
	-- (DefaultDialogPanelTemplate): that one carries a gamepad focus mixin.
	local border = CreateFrame("Frame", nil, popup, "DialogBorderTemplate")
	border:SetAllPoints()

	popup.Text = popup:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	popup.SubText = popup:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")

	-- The box's parent is the popup, as on Blizzard's popup: definitions reach
	-- the popup through editBox:GetParent().
	local box = CreateFrame("EditBox", nil, popup, "InputBoxInstructionsTemplate")
	box:SetSize(EDITBOX_WIDTH, EDITBOX_HEIGHT)
	box:SetScript("OnEnterPressed", BoxHandler("EditBoxOnEnterPressed"))
	box:SetScript("OnEscapePressed", BoxHandler("EditBoxOnEscapePressed"))
	local TextChanged = BoxHandler("EditBoxOnTextChanged")
	box:SetScript("OnTextChanged", function(self)
		TextChanged(self)
		self.Instructions:SetShown(self:GetText() == "")
	end)
	popup.EditBox = box

	popup.Buttons = {}
	for index = 1, 2 do
		local button = CreateFrame("Button", nil, popup, "UIPanelButtonTemplate")
		button:SetSize(BUTTON_WIDTH, BUTTON_HEIGHT)
		popup.Buttons[index] = button
	end
	popup.Buttons[1]:SetScript("OnClick", Accept)
	popup.Buttons[2]:SetScript("OnClick", function()
		popup:Hide()
	end)

	popup.Resize = Resize
	function popup:GetEditBox()
		return self.EditBox
	end
	function popup:GetButton1()
		return self.Buttons[1]
	end
	function popup:GetButton2()
		return self.Buttons[2]
	end
	-- B closes it, as Cancel does (SmartNavigationMixin:AttemptClose asks the
	-- focused frame first); true tells Blizzard it was handled.
	function popup:SmartNavigationCloseHandler()
		self:Hide()
		return true
	end

	-- The order of Blizzard's StaticPopup_OnShow and StaticPopup_OnHide: the
	-- definition's handler, then the box emptied and the frame handed in let go.
	-- No Raise, which Blizzard's StaticPopup_OnShow has: one popup at a time,
	-- in the DIALOG strata, is above the window already, and a toplevel frame
	-- comes to the front when clicked.
	popup:SetScript("OnShow", function(self)
		local onShow = self.dialogInfo.OnShow
		if onShow then
			onShow(self, self.data)
		end
		PlaySound(SOUNDKIT.IG_MAINMENU_OPEN)
		LFGF.GamepadUIPopupShown(self)
	end)
	popup:SetScript("OnHide", function(self)
		local onHide = self.dialogInfo.OnHide
		if onHide then
			onHide(self, self.data)
		end
		self.EditBox:SetText("")
		local inserted = self.insertedFrame
		if inserted then
			inserted:Hide()
			inserted:SetParent(nil)
			self.insertedFrame = nil
		end
		PlaySound(SOUNDKIT.IG_MAINMENU_CLOSE)
		LFGF.GamepadUIPopupHidden(self)
	end)

	-- Escape closes it, as every WildGroups popup sets hideOnEscape.
	table.insert(UISpecialFrames, "LFGForeverPopup")
end

--- Open the popup `which` (a StaticPopupDialogs key) with StaticPopup_Show's
--- arguments: the text's two format arguments, the data every handler is
--- given, and a frame to place inside. Answers the dialog. Blizzard's
--- StaticPopup unless the window last opened with Gamepad UI on; then ours,
--- which closes an open one first (its OnHide runs) and takes its place.
function LFGF.ShowPopup(which, text1, text2, data, insertedFrame)
	if not ownPopups then
		return StaticPopup_Show(which, text1, text2, data, insertedFrame)
	end
	if popup == nil then
		Build()
	end
	popup:Hide()

	local info = StaticPopupDialogs[which]
	popup.which, popup.dialogInfo, popup.data, popup.insertedFrame = which, info, data, insertedFrame

	-- An empty line of text takes no room: the frame handed in has its own.
	popup.Text:SetShown(info.text ~= "" or LFGF.Readable(text1, nil) ~= "")
	if info.text == "" then
		popup.Text:SetText(text1)
	else
		popup.Text:SetFormattedText(info.text, text1, text2)
	end
	popup.SubText:SetShown(info.subText ~= nil)
	if info.subText then
		popup.SubText:SetText(info.subText)
	end

	if insertedFrame then
		insertedFrame:SetParent(popup)
		insertedFrame:Show()
	end

	-- Every value is written for every popup, so none is left from the last.
	local box = popup.EditBox
	box:SetShown(info.hasEditBox and true or false)
	box:SetMaxLetters(info.maxLetters or 0)
	box:SetCountInvisibleLetters(info.countInvisibleLetters == true)
	box:SetWidth(info.editBoxWidth or EDITBOX_WIDTH)
	box.Instructions:SetText(info.editBoxInstructions or "")
	box.Instructions:SetShown(box:GetText() == "")

	for index, button in ipairs(popup.Buttons) do
		local label = info["button" .. index]
		button:SetShown(label ~= nil)
		if label then
			button:SetText(label)
			button:Enable()
		end
	end

	popup:Resize()
	popup:Show()
	-- Again, for what OnShow wrote, as StaticPopup_Show does after Show.
	popup:Resize()
	return popup
end
