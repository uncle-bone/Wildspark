-- WildSpark : self-check page for testers.
-- The command `/ws diag` opens it (WildSpark.lua sends the command here through
-- ns.ShowDiag). It lists the version of every module, the state of its hooks, the
-- size of WildInfo's data and live numbers (FPS, memory, events). "Copy report"
-- selects the whole text, so one Ctrl+C puts a useful bug report on the clipboard.
--
-- Everything here is read-only and guarded: a missing module or a client API that
-- this version does not have shows "?" instead of raising an error.

local ADDON_NAME, ns = ...

local EVENT_LIST = {
	"PLAYER_LOGIN",
	"PLAYER_ENTERING_WORLD",
	"ZONE_CHANGED_NEW_AREA",
	"LOOT_OPENED",
	"BAG_UPDATE_DELAYED",
	"QUEST_LOG_UPDATE",
	"UNIT_AURA",
}

local eventCounts = {}   -- [event] = count since login
local loginAt = GetTime()

-- One small frame counts the events that matter to the modules. Each event is
-- registered on its own so an event the client forbids cannot break the file.
local counter = CreateFrame("Frame")
counter:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then loginAt = GetTime() end
	if eventCounts[event] then eventCounts[event] = eventCounts[event] + 1 end
end)
for _, event in ipairs(EVENT_LIST) do
	if pcall(counter.RegisterEvent, counter, event) then
		eventCounts[event] = 0
	end
end

-- La version d'un module, lue dans le TOC de WildSpark.
local function AddonMeta(name, field)
	local getter = C_AddOns and C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata
	if type(getter) ~= "function" then return nil end
	local ok, value = pcall(getter, name, field)
	if ok and type(value) == "string" then
		value = value:gsub("^%s+", ""):gsub("%s+$", "")
		if value ~= "" and value ~= "nil" then return value end
	end
end

local function Meta(field)
	return AddonMeta(ADDON_NAME, field)
end

local function Count(t)
	if type(t) ~= "table" then return "?" end
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

local function Flag(value)
	if value == nil then return "?" end
	return value and "on" or "off"
end

local function Entry(module, ...)
	if type(module) ~= "table" then return "missing" end
	if select("#", ...) == 0 then return "" end
	for index = 1, select("#", ...) do
		local name = select(index, ...)
		if type(module[name]) == "function" then return name end
	end
	return "loaded, no entry"
end

-- Module table, in menu order. `version` is read from the TOC of WildSpark.
local function ModuleLines(lines)
	local groups = ns.WildGroups or _G.LFGForever
	local rolls = ns.WildLootRolls
	local info = ns.WildInfo
	local target = ns.WildTarget
	local buffs = _G.WildBuffs
	local kit = ns.kit
	local layer = _G.WildLayer

	local list = {
		{ "WildGroups", Meta("X-WildGroups-Version"), groups, "OpenSettings" },
		{ "WildRolls", Meta("X-WildRolls-Version"), rolls, "TogglePlacement" },
		{ "WildInfo", nil, info, "IsEnabled" },
		{ "WildGS", Meta("X-WildGS-Version"), ns.WildGS, "GetOption" },
		{ "WildTarget", Meta("X-WildTarget-Version"), target, "Command" },
		{ "WildBuffs", nil, buffs, "OpenOptions" },
		{ "WildFire Kit", Meta("X-WildFireKit-Version"), kit, "OpenSettings" },
		{ "WildLayer", nil, layer, "GetName" },
	}
	lines[#lines + 1] = "Modules"
	for _, row in ipairs(list) do
		local name, version, module, entry = row[1], row[2], row[3], row[4]
		local loaded = type(module) == "table"
		lines[#lines + 1] = ("  %-13s %-18s %-9s %s"):format(
			name,
			version or (loaded and "version unknown" or "-"),
			loaded and "loaded" or "missing",
			loaded and (entry and Entry(module, entry) or "loaded") or "-"
		)
	end
end

local function HookLines(lines)
	local core = ns.WildInfoCore
	lines[#lines + 1] = "Hooks"
	if type(core) ~= "table" then
		lines[#lines + 1] = "  WildInfo: not loaded"
		return
	end
	lines[#lines + 1] = "  WildInfo tooltip hook  : " .. tostring(core.tooltipHook or "?")
	lines[#lines + 1] = "  WildInfo index         : " .. tostring(ns.questIndexState or "?")
	lines[#lines + 1] = "  WildInfo player state  : " .. (ns.playerStateReady and "ready" or "not ready")
	lines[#lines + 1] = "  WildInfo settings      : tooltip " .. Flag(core.db and core.db.tooltip)
		.. ", quest drops " .. Flag(core.db and core.db.showQuestDrops)
		.. ", normal drops " .. Flag(core.db and core.db.showNormalDrops)
		.. ", rankings " .. Flag(core.db and core.db.rankings)
		.. ", aotc.gg " .. Flag(core.db and core.db.rankingsAotc)
	lines[#lines + 1] = "  WildInfo errors        : " .. tostring(core.errorCount or 0)
		.. " (last: " .. tostring(core.lastError or "none") .. ")"
	local gs = addonNS.WildGS
	if type(gs) == "table" then
		local playerLine = "?"
		if type(gs.GetOption) == "function" then playerLine = Flag(gs.GetOption("showUnitTooltip")) end
		lines[#lines + 1] = "  WildGS tooltip       : player " .. playerLine
			.. ", errors " .. tostring(gs.errorCount or 0)
			.. " (last: " .. tostring(gs.lastError or "none") .. ")"
	end
	local flb = ns.ForeverLevelingBiSAPI
	if flb then
		local version = flb.Version()
		lines[#lines + 1] = "  ForeverLevelingBiS API: " .. (version and ("v" .. version) or "not installed")
	end
	local aotc, wcl = addonNS.WildInfoAotc, addonNS.WildInfoWcl
	if (aotc and aotc.lastError) or (wcl and wcl.lastError) then
		lines[#lines + 1] = "  Rankings errors      : aotc.gg " .. tostring(aotc and aotc.lastError or "none")
			.. ", WCL " .. tostring(wcl and wcl.lastError or "none")
	end
	lines[#lines + 1] = "  Debug output           : " .. Flag(ns.db and ns.db.debug) .. " (/ws debug)"
end

local function DataLines(lines)
	local core = ns.WildInfoCore
	local stats = type(ns.InfoStats) == "function" and ns.InfoStats() or nil
	if type(stats) ~= "table" then
		stats = {
			items = Count(core and core.Items),
			quests = Count(core and core.Quests),
			drops = Count(core and core.Drops),
			questItemDropsByNpc = Count(core and core.questItemDropsByNpc),
		}
	end
	lines[#lines + 1] = "WildInfo data"
	lines[#lines + 1] = ("  items %s, quests %s, mobs with drops %s, quest links %s, respawn rows %s"):format(
		tostring(stats.items), tostring(stats.quests), tostring(stats.drops),
		tostring(stats.questItemDropsByNpc), tostring(stats.respawnRows or "?")
	)
	local version = core and core.DataVersion
	if type(version) == "table" then
		lines[#lines + 1] = ("  QuestieDB %s (%s), generated %s"):format(
			tostring(version.questie or "?"), tostring(version.questieDate or "?"),
			tostring(version.generated or "?")
		)
	end
end

local function EventLines(lines)
	lines[#lines + 1] = "Events since login"
	local first = true
	for _, event in ipairs(EVENT_LIST) do
		if eventCounts[event] ~= nil then
			lines[#lines + 1] = ("  %-22s %d"):format(event, eventCounts[event])
			first = false
		end
	end
	if first then lines[#lines + 1] = "  none registered" end
end

local function Memory()
	local update, get = UpdateAddOnMemoryUsage, GetAddOnMemoryUsage
	if type(update) ~= "function" or type(get) ~= "function" then return "?" end
	pcall(update)
	local ok, value = pcall(get, ADDON_NAME)
	if not ok or type(value) ~= "number" then return "?" end
	return ("%.1f MB"):format(value / 1024)
end

local function HeaderLines(lines)
	local version, build = GetBuildInfo()
	local level = UnitLevel and UnitLevel("player") or "?"
	-- UnitClass/UnitRace return the name first and the token second; the token is shorter.
	local class, race
	if UnitClass then local _, token = UnitClass("player"); class = token end
	if UnitRace then local _, token = UnitRace("player"); race = token end
	local uptime = math.max(0, GetTime() - (loginAt or GetTime()))

	lines[#lines + 1] = "WildSpark diagnostics"
	lines[#lines + 1] = "---------------------"
	lines[#lines + 1] = "Addon    : " .. tostring(Meta("Version") or "?")
	lines[#lines + 1] = ("Client   : %s build %s (%s)"):format(tostring(version), tostring(build), tostring(GetLocale()))
	lines[#lines + 1] = ("Player   : level %s %s %s"):format(tostring(level), tostring(race), tostring(class))
	lines[#lines + 1] = ("Uptime   : %.0f s since login"):format(uptime)
	lines[#lines + 1] = ("FPS      : %s"):format(("%.0f"):format(GetFramerate and GetFramerate() or 0))
	lines[#lines + 1] = "Memory   : " .. Memory()
	local switches = ns.db and ns.db.modules
	if type(switches) == "table" then
		local parts = {}
		for name, value in pairs(switches) do parts[#parts + 1] = name .. " " .. Flag(value) end
		table.sort(parts)
		if #parts > 0 then lines[#lines + 1] = "Switches : " .. table.concat(parts, ", ") end
	end
end

-- The whole report as one string, also used by a chat summary if wanted.
function ns.DiagReport()
	local lines = {}
	local ok, err = pcall(function()
		HeaderLines(lines)
		ModuleLines(lines)
		HookLines(lines)
		DataLines(lines)
		EventLines(lines)
	end)
	if not ok then lines[#lines + 1] = "Report error: " .. tostring(err) end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "Press Copy report, then Ctrl+C, then paste the text to the WildSpark author."
	return table.concat(lines, "\n")
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------

local frame, box, note

local function Refresh()
	if not box then return end
	box:SetText(ns.DiagReport())
	box:SetCursorPosition(0)
end

local function CopyReport()
	if not box then return end
	Refresh()
	box:SetFocus()
	box:HighlightText()
	if note then note:SetText("Text selected. Press Ctrl+C to copy it.") end
end

local function CreateBasicFrame()
	local f = CreateFrame("Frame", "WildsparkDiagFrame", UIParent)
	f:SetSize(620, 540)
	f:SetPoint("CENTER")
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	local back = f:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0.06, 0.05, 0.04, 0.95)
	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOP", 0, -12)
	title:SetText("WildSpark diagnostics")
	f.title = title
	local made, close = pcall(CreateFrame, "Button", nil, f, "UIPanelCloseButton")
	if made and close then
		close:SetPoint("TOPRIGHT", -4, -4)
		close:SetScript("OnClick", function() f:Hide() end)
	end
	table.insert(UISpecialFrames, "WildsparkDiagFrame")
	f:Hide()
	return f
end

local function CreateDiagFrame()
	local skin = ns.Skin
	local f
	if skin and type(skin.Window) == "function" then
		local ok, window = pcall(skin.Window, "WildsparkDiagFrame", 620, 540)
		if ok and window then f = window end
	end
	f = f or CreateBasicFrame()
	if f.title and f.title.SetText then f.title:SetText("WildSpark diagnostics") end

	local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 18, -40)
	scroll:SetPoint("BOTTOMRIGHT", -38, 64)

	box = CreateFrame("EditBox", nil, scroll)
	box:SetMultiLine(true)
	box:SetAutoFocus(false)
	box:SetWidth(540)
	box:SetHeight(2400)
	if ChatFontNormal then box:SetFontObject(ChatFontNormal) end
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	scroll:SetScrollChild(box)
	f.scroll, f.box = scroll, box

	local refresh = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	refresh:SetSize(110, 22)
	refresh:SetPoint("BOTTOMLEFT", 18, 20)
	refresh:SetText("Refresh")
	refresh:SetScript("OnClick", function()
		if SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION) end
		Refresh()
	end)

	local copy = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	copy:SetSize(130, 22)
	copy:SetPoint("BOTTOMRIGHT", -38, 20)
	copy:SetText("Copy report")
	copy:SetScript("OnClick", function()
		if SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION) end
		CopyReport()
	end)
	f.copy = copy

	note = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	note:SetPoint("BOTTOMLEFT", refresh, "TOPRIGHT", 10, 4)
	note:SetPoint("BOTTOMRIGHT", copy, "TOPLEFT", -10, 4)
	note:SetJustifyH("CENTER")
	note:SetText("")
	f.note = note
	f:Hide()
	return f
end

-- Opens the page (creating it once). `/ws diag` lands here.
function ns.ShowDiag()
	if not frame then frame = CreateDiagFrame() end
	frame:Show()
	if frame.box then frame.box:SetWidth(math.max(200, frame.scroll:GetWidth())) end
	Refresh()
	if frame.box then frame.box:SetCursorPosition(0) end
end
