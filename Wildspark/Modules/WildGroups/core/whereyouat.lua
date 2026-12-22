-- LFGForever -- core/whereyouat.lua
--
-- The leader's current zone beside the activity name on Blizzard's own Looking
-- For Group browser rows, adapted from WhereYouAt 1.0.0 by samfoxy.
-- WildGroups's own rows show the same zone in core/listpanel.lua (UpdateZone).
-- This keeps Blizzard's browser rows useful when the player opens it directly;
-- turning WildGroups off hides the label there too.
--
-- GetSearchResultLeaderInfo is SecretInChatMessagingLockdown with the rest of
-- the search-result family, so the empty test is guarded by canaccessvalue and
-- a secret zone is handed straight to the FontString.
local _, root = ...
local LFGF = root.WildGroups

local function AreaName(entry)
	local resultID = entry and entry.resultID
	if not resultID then
		return nil
	end
	local leaderInfo = C_LFGList.GetSearchResultLeaderInfo(resultID)
	return leaderInfo and leaderInfo.areaName or nil
end

local function UpdateAreaName(entry)
	local areaLabel = entry and entry.WhereYouAtAreaName
	if LFGF.IsEnabled and not LFGF.IsEnabled() then
		if areaLabel then
			areaLabel:Hide()
		end
		return
	end
	if not entry or not entry.ActivityName or not entry.DataDisplay then
		if areaLabel then
			areaLabel:Hide()
		end
		return
	end

	if not areaLabel then
		areaLabel = entry:CreateFontString(nil, "ARTWORK")
		entry.WhereYouAtAreaName = areaLabel

		areaLabel:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
		areaLabel:SetHeight(15)
		areaLabel:SetJustifyH("LEFT")
		areaLabel:SetJustifyV("MIDDLE")
		areaLabel:SetWordWrap(false)
		areaLabel:SetPoint("LEFT", entry.ActivityName, "RIGHT", 8, 0)
		areaLabel:SetPoint("RIGHT", entry.DataDisplay, "LEFT", -8, 0)
	end

	areaLabel:SetTextColor(entry.ActivityName:GetTextColor())
	areaLabel:Hide()

	local areaName = AreaName(entry)
	if not areaName then
		return
	end
	if canaccessvalue(areaName) and areaName == "" then
		return
	end

	areaLabel:SetText(areaName)
	areaLabel:Show()
end

local hookInstalled = false

local function InstallHook()
	if hookInstalled or type(LFGBrowseSearchEntry_Update) ~= "function" then
		return
	end
	hooksecurefunc("LFGBrowseSearchEntry_Update", UpdateAreaName)
	hookInstalled = true
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", InstallHook)

InstallHook()
