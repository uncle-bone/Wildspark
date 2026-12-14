local _, NS = ...
local AM = NS.AuctionMaster
local addonName = AM.name

-- The taint probe, a developer tool shipped with the addon so players can help find a taint ("AuctionMaster has been
-- blocked from an action", .claude/guidelines/tainting.md). Off by default and switched with the hidden command
-- "/am taint on|off"; turning it on turns on the debug log too, turning the log off turns it off. While it is off,
-- nothing is registered, hooked or walked.
--
-- While it is on, it walks the fields of the game's frames on the paths a taint took before (bank, bags, auction
-- house, profession window, mail, merchant, popups) once a second and on every event and step of ours below, and
-- notes each field the moment it is found tainted by AuctionMaster, once per field, next to the events, our steps
-- (markers) and the blocked actions (ADDON_ACTION_BLOCKED/FORBIDDEN). Reading a field taints nothing.
--
-- The notes go into the debug log (category "taint") and into a list in memory for the current session, which
-- "/am taint copy" shows in a window to copy from: a taint lasts until /reload, so the block and its cause are
-- always in the current session, and the player copies them from there without a /reload or the saved variables.
--
-- The switch lives in the global object "taintProbe" ({ enabled }): a developer switch like the debug log itself,
-- the same for every auction house.
AM.TaintProbe = {}
local TaintProbe = AM.TaintProbe

-- Bank and bags first: the walk stops at MAX_NODES, and they are where the blocked bag item use reads.
local ROOTS = { "BankFrame", "BankPanel", "ContainerFrameContainer", "ContainerFrameSettingsManager",
  "AuctionHouseFrame", "ProfessionsFrame", "TradeSkillFrame", "MailFrame", "MerchantFrame",
  "StaticPopup1", "StaticPopup2", "StaticPopup3", "StaticPopup4", "g_auctionHouseFilters" }
local MAX_DEPTH = 4
local MAX_NODES = 30000 -- tables visited per walk
local INTERVAL = 1
local MAX_NOTES = 5000 -- notes kept in memory; after that only blocked actions are added

local EVENTS = { "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "COMMODITY_PURCHASE_SUCCEEDED",
  "COMMODITY_PURCHASE_FAILED", "AUCTION_HOUSE_PURCHASE_COMPLETED", "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE",
  "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "MAIL_SHOW", "MAIL_CLOSED", "MERCHANT_SHOW", "MERCHANT_CLOSED",
  "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" }
local BLOCK_EVENTS = { ADDON_ACTION_BLOCKED = true, ADDON_ACTION_FORBIDDEN = true }

-- Our own steps that reach the game's frames, noted as markers: module name -> function names.
local MARKERS = {
  ShoppingList = { "SearchItem", "SearchItemName", "ClickItem", "RecordCraft" },
  DirectBuy = { "Open" },
  MainWindow = { "Show", "Hide" },
  SellForm = { "SetItem" },
  SellPanel = { "OpenRowMenu" },
}

local active = false
local started
local reported = {} -- path -> true, each tainted field is noted once
local notes = {}
local full = false
local blockShown = false -- the chat line about a block is shown once per session
local walks, walkTime, walkMax = 0, 0, 0
local ticker, events
local hooked, auctionHouseHooked = false, false
local window, editBox

local function State()
  return AM.Database.GetGlobalObject("taintProbe")
end

local function Note(blocked, message, ...)
  local text = ("%.1f "):format(GetTime() - started) .. message:format(...)
  AM.DebugLog.Log("taint", text)
  if not full or blocked then
    notes[#notes + 1] = text
    if #notes >= MAX_NOTES and not full then
      full = true
      notes[#notes + 1] = "... notes full, only blocked actions from here on"
    end
  end
end

-- The type and a short form of the value of a tainted field, to tell which item or view it was: numbers and booleans as
-- they are, an item link as its id and name, other strings cut short (with "|" escaped, so the copy window shows no
-- links or colors), a list of strings (the view mode) joined.
local function Describe(value)
  local kind = type(value)
  if kind == "number" or kind == "boolean" then
    return kind .. " " .. tostring(value)
  elseif kind == "string" then
    local id, name = value:match("|Hitem:(%d+).-|h%[(.-)%]|h")
    if id then
      return ("string item %s %s"):format(id, name)
    end
    return ("string %q"):format(value:sub(1, 40):gsub("|", "||"))
  elseif kind == "table" and type(value[1]) == "string" then
    return "table " .. table.concat(value, ",", 1, math.min(#value, 6))
  end
  return kind
end

local function Walk(tbl, path, depth, seen, budget)
  if seen[tbl] or budget.left <= 0 then
    return
  end
  seen[tbl] = true
  budget.left = budget.left - 1
  for key, value in next, tbl do
    local name = type(key) == "string" and key or ("[" .. tostring(key) .. "]")
    local child = path .. "." .. name
    -- the game only checks string keys. A field the game wrote securely again is noted when it is tainted once more.
    if type(key) == "string" then
      local secure, taint = issecurevariable(tbl, key)
      if not secure and taint == AM.addonName then
        if not reported[child] then
          reported[child] = true
          Note(false, "%s tainted (%s)", child, Describe(value))
        end
      elseif secure and reported[child] then
        reported[child] = nil
        Note(false, "%s secure again (%s)", child, Describe(value))
      end
    end
    if type(value) == "table" and depth < MAX_DEPTH then
      Walk(value, child, depth + 1, seen, budget)
    end
  end
end

local function Scan()
  if not active then
    return
  end
  local start = debugprofilestop()
  local seen, budget = {}, { left = MAX_NODES }
  for _, root in ipairs(ROOTS) do
    local frame = _G[root]
    if type(frame) == "table" then
      Walk(frame, root, 1, seen, budget)
    end
  end
  local spent = debugprofilestop() - start
  walks, walkTime = walks + 1, walkTime + spent
  if spent > walkMax then
    walkMax = spent
  end
end

local function Marker(text)
  if active then
    Note(false, "%s", text)
    Scan()
  end
end

-- Hooks only add a note after the call (hooksecurefunc), they change nothing. Installed on the first start, they
-- stay (hooks cannot be removed) but do nothing while the probe is off.
local function InstallHooks()
  if hooked then
    return
  end
  hooked = true
  for module, names in pairs(MARKERS) do
    for _, name in ipairs(names) do
      local tbl = AM[module]
      if tbl and type(tbl[name]) == "function" then
        hooksecurefunc(tbl, name, function()
          Marker("our " .. module .. "." .. name)
        end)
      end
    end
  end
  hooksecurefunc("StaticPopup_Show", function(which)
    Marker("StaticPopup_Show " .. tostring(which))
  end)
end

-- The auction house is load on demand: its view changes are hooked once it exists.
local function HookAuctionHouse()
  if auctionHouseHooked or not (AuctionHouseFrame and AuctionHouseFrame.SetDisplayMode) then
    return
  end
  auctionHouseHooked = true
  hooksecurefunc(AuctionHouseFrame, "SetDisplayMode", function(_, mode)
    -- a display mode is a list of the names of the frames it shows
    Marker("game SetDisplayMode " .. (type(mode) == "table" and table.concat(mode, ",") or tostring(mode)))
  end)
end

local function OnEvent(_, event, ...)
  if not active then
    return
  end
  if BLOCK_EVENTS[event] then
    local addon, func = ...
    Note(true, "BLOCKED %s %s %s", event, tostring(addon), tostring(func))
    -- the notes are lost on /reload: tell the player once to copy them now
    if addon == AM.addonName and not blockShown then
      blockShown = true
      AM.Print(addonName .. " taint probe caught a block - /am taint copy", "quiet")
    end
  else
    Note(false, "event %s %s", event, tostring((...)))
  end
  if event == "AUCTION_HOUSE_SHOW" then
    HookAuctionHouse()
  end
  Scan()
end

local function Start()
  if active then
    return
  end
  active = true
  started = started or GetTime()
  if not AM.DebugLog.IsEnabled() then
    AM.DebugLog.SetEnabled(true)
  end
  InstallHooks()
  HookAuctionHouse()
  events = events or CreateFrame("Frame")
  events:SetScript("OnEvent", OnEvent)
  for _, event in ipairs(EVENTS) do
    pcall(events.RegisterEvent, events, event)
  end
  for event in pairs(BLOCK_EVENTS) do
    pcall(events.RegisterEvent, events, event)
  end
  ticker = C_Timer.NewTicker(INTERVAL, Scan)
  Note(false, "probe on, addon %s", tostring(AM.version))
  Scan()
end

local function Stop()
  if not active then
    return
  end
  Note(false, "probe off")
  active = false
  if events then
    events:UnregisterAllEvents()
  end
  if ticker then
    ticker:Cancel()
    ticker = nil
  end
end

function TaintProbe.IsEnabled()
  return active
end

function TaintProbe.SetEnabled(on)
  State().enabled = on and true or false
  if on then
    Start()
  else
    Stop()
  end
end

-- Number of notes of this session, walks done, their average and longest time in milliseconds.
function TaintProbe.GetStatus()
  return #notes, walks, walks > 0 and walkTime / walks or 0, walkMax
end

-- Must be called once the saved variables are loaded, after DebugLog.Init: starts the probe if it was left on.
function TaintProbe.Init()
  if State().enabled == true then
    Start()
  end
end

local function BuildText()
  local version, build = GetBuildInfo()
  local count, walkCount, average, longest = TaintProbe.GetStatus()
  local lines = {
    ("AuctionMaster %s, client %s build %s, taint probe %s, %d notes, %d walks, %.1f ms average, %.1f ms longest")
      :format(tostring(AM.version), tostring(version), tostring(build), active and "on" or "off", count, walkCount,
        average, longest),
  }
  for index = 1, #notes do
    lines[#lines + 1] = notes[index]
  end
  return table.concat(lines, "\n")
end

local function CreateWindow()
  local inner
  window, inner = AM.Widgets.CreatePortraitFrame(addonName .. " taint probe", nil, true)
  window:SetSize(720, 480)
  window:SetPoint("CENTER")
  window:SetFrameStrata("DIALOG")
  local hint = inner:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  hint:SetPoint("TOPLEFT", 16, -12)
  hint:SetText("Ctrl+A, Ctrl+C to copy")
  local box = AM.Widgets.CreatePanel(inner)
  box:SetPoint("TOPLEFT", 12, -30)
  box:SetPoint("BOTTOMRIGHT", -12, 12)
  local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 8, -8)
  scroll:SetPoint("BOTTOMRIGHT", -28, 8)
  editBox = CreateFrame("EditBox", nil, scroll)
  editBox:SetMultiLine(true)
  editBox:SetAutoFocus(false)
  editBox:SetFontObject(ChatFontNormal)
  editBox:SetWidth(640)
  editBox:SetScript("OnEscapePressed", function()
    window:Hide()
  end)
  -- the text is for copying only: what the player types is replaced by it again
  editBox:SetScript("OnTextChanged", function(self, userInput)
    if userInput then
      self:SetText(window.text)
      self:HighlightText()
    end
  end)
  scroll:SetScrollChild(editBox)
  -- Escape closes it, like the windows of the game
  _G[addonName .. "TaintProbeWindow"] = window
  table.insert(UISpecialFrames, addonName .. "TaintProbeWindow")
end

-- Shows the notes of this session in a window, selected for copying.
function TaintProbe.ShowCopy()
  if not window then
    CreateWindow()
  end
  window.text = BuildText()
  editBox:SetText(window.text)
  window:Show()
  editBox:SetFocus()
  editBox:HighlightText()
end
