-- LFGForever -- core/gamepadui.lua
--
-- Puts the WildGroups window on Blizzard's Gamepad UI (Beta) list of open
-- windows, so Blizzard's own controller navigation moves over its controls:
-- the D-pad moves Blizzard's highlight, A presses, B closes.
--
-- Blizzard's gamepad manager follows UI panels by itself (it listens to
-- ShowUIPanel and HideUIPanel, Blizzard_GamepadSharedUtility/
-- FrameControlsManager.lua). This window is a plain frame, not a panel
-- (.claude/rules/groupfinder-window.md), so it tells the manager itself, from
-- its OnShow and OnHide, as Blizzard's own non-panel frames do: only while
-- Gamepad UI is on (FloatingChatFrame.lua, SetGamepadFocus / ClearGamepadFocus).
--
-- Never during the combat restriction: FrameShown and FrameHidden go through
-- Blizzard's barrier, which refuses an addon then and prints "Interface action
-- blocked" (Blizzard_GamepadSmartNavigation/SecureHelper.lua). So when combat
-- starts the window leaves the list while the restriction-state event still
-- allows it, which gives the D-pad and face buttons back to the game, and it
-- comes back after combat if it is still open.
--
-- With Gamepad UI on, any Blizzard menu an addon opens taints the manager,
-- and Blizzard's own code then raises ADDON_ACTION_FORBIDDEN
-- 'SetPreferredGamepadInteractTarget()' when its last window closes (the
-- chain: .claude/rules/gamepad-ui.md). So with Gamepad UI on, WildGroups's
-- dropdowns and the Raid groups grid's cell menu open a list of our own
-- instead (core/dropdown.lua), which this file puts on the manager's list as
-- it does the window. The player rows' right-click menus stay Blizzard's, and
-- still taint (.claude/rules/gamepad-dropdown.md).
--
-- Blizzard's popups taint the same way, through their own gamepad handler,
-- so WildGroups's popups open as a popup of our own then too
-- (core/popup.lua), put on the list the same way. It stays open when the
-- window closes, as Blizzard's popups do, and opens with no window at all
-- from the settings page or on a join (.claude/rules/gamepad-popup.md).

local _, root = ...
local LFGF = root.WildGroups

local COMBAT = Enum.AddOnRestrictionType.Combat

-- The window, our list (core/dropdown.lua) and our popup (core/popup.lua),
-- each from its first show, in any order.
local window, list, popup

local function Manager()
	local mode = _G.GamepadMode
	local manager = type(mode) == "table" and mode.FrameControlsManager or nil
	return type(manager) == "table" and manager or nil
end

--- Whether the manager may be told now. Off with Gamepad UI off: the manager
--- does nothing then, but its barrier would still refuse in combat and print
--- Blizzard's message, since it validates before its function runs. Off during
--- the combat restriction, which is exactly what the barrier refuses
--- (IsSecureOrOutOfCombatRestriction); IsAddOnRestrictionActive answers false
--- during the restriction-state event's dispatch, so a leave as combat starts
--- is allowed (RestrictedActionsDocumentation.lua).
local function CanTell()
	if not LFGF.GamepadUIOn() then
		return false
	end
	return not C_RestrictedActions.IsAddOnRestrictionActive(COMBAT)
end

--- Tell Blizzard's manager whether `frame` (the window, our list or our
--- popup) is open, and answer whether it was told. Both calls are safe to
--- repeat: FrameShown adds a frame once, and FrameHidden does nothing for a
--- frame it does not hold.
local function Tell(frame, shown)
	if not CanTell() then
		return false
	end
	local manager = Manager()
	if not manager then
		return false
	end
	if shown then
		manager:FrameShown(frame)
	else
		manager:FrameHidden(frame)
	end
	return true
end

--- Our popup on the manager's list, and the highlight on its box (or first
--- button): only once told, since the manager's focus is what gives the
--- popup its navigation state (core/gamepadnav.lua, FocusPopup).
local function TellPopupShown()
	if Tell(popup, true) then
		LFGF.GamepadNav.FocusPopup(popup)
	end
end

--- Called by the window's OnShow, once it is placed: Blizzard sorts its
--- windows by where they are on screen (FrameControlsManager.lua, FrameShown).
function LFGF.GamepadUIWindowShown(frame)
	window = frame
	LFGF.GamepadNav.WindowShown(frame)
	Tell(window, true)
end

--- Called by the window's OnHide. Our list closes first, so the manager
--- counts the window out last.
function LFGF.GamepadUIWindowHidden(frame)
	window = frame
	LFGF.CloseOwnMenu()
	Tell(window, false)
end

--- Called by core/dropdown.lua when our list opens: the pad moves into it,
--- as into any window the manager is told of (FrameShown focuses it).
function LFGF.GamepadUIListShown(frame)
	list = frame
	Tell(list, true)
end

--- Called by core/dropdown.lua when our list closes: the pad goes back to
--- the window (FrameHidden of the focused frame focuses the first left).
function LFGF.GamepadUIListHidden(frame)
	list = frame
	Tell(list, false)
end

--- Called by core/popup.lua when our popup opens: the pad moves into it,
--- starting on its box, and its D-pad links follow.
function LFGF.GamepadUIPopupShown(frame)
	popup = frame
	TellPopupShown()
	LFGF.GamepadNav.PopupShown(popup)
end

--- Called by core/popup.lua when our popup closes: the pad goes back to the
--- window, when it is open.
function LFGF.GamepadUIPopupHidden(frame)
	popup = frame
	Tell(popup, false)
end

--- Combat starting: everything of ours leaves the manager's list; ending:
--- what is still open goes back. Tell does nothing with Gamepad UI off.
local function OnRestrictionChanged(restrictionType, state)
	if restrictionType ~= COMBAT then
		return
	end
	if state == Enum.AddOnRestrictionState.Activating then
		-- Fired before the restriction is enforced: the last moment to leave.
		-- Our list closes first, as when the window closes.
		LFGF.CloseOwnMenu()
		if window then
			Tell(window, false)
		end
		-- Our popup stays open through combat, as Blizzard's do, off the list.
		if popup and popup:IsShown() then
			Tell(popup, false)
		end
	elseif state == Enum.AddOnRestrictionState.Inactive then
		-- Fired after it is lifted: back on the list if still open. A window
		-- closed in combat is told again too, which changes nothing. A list
		-- opened in combat joins after the window, so the pad goes to it.
		if window then
			Tell(window, window:IsShown())
		end
		if list and list:IsShown() then
			Tell(list, true)
		end
		-- Last, so the pad goes to it, as when it opens over the window.
		if popup and popup:IsShown() then
			TellPopupShown()
		end
		-- The D-pad's links missed during combat, which refuses every write.
		LFGF.GamepadNav.Schedule()
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
-- (newMode, oldMode): Gamepad UI turned on or off in the options while the
-- game runs (InputDocumentation.lua, InputDeviceInterfaceTransition). A
-- dropdown made with it already on is armed as it is made.
events:RegisterEvent("INPUT_DEVICE_INTERFACE_TRANSITION")
events:SetScript("OnEvent", function(_, event, ...)
	if event == "ADDON_RESTRICTION_STATE_CHANGED" then
		if LFGF.IsEnabled and not LFGF.IsEnabled() then return end
		OnRestrictionChanged(...)
	elseif (...) == Enum.InputDeviceInterfaceType.Gamepad then
		LFGF.ArmDropdowns()
	end
end)
