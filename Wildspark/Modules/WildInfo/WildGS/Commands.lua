-- Commands.lua - WildGS
-- /gs and /gearscore commands.

local _, addonNS = ...
local NS = addonNS.WildGS
local L = NS.L

local OPTIONS = {
  item     = { key = "showItemTooltip", label = "GearScore in item tooltips" },
  itemilvl = { key = "showItemLevelTooltip", label = "Item level in item tooltips" },
  diff     = { key = "showItemDelta",   label = "GearScore gain in item tooltips" },
  player   = { key = "showUnitTooltip", label = "GearScore in player tooltips" },
  ilvl     = { key = "showItemLevel",   label = "Average item level" },
  spec     = { key = "showTalentTooltip", label = "Talent spec in player tooltips" },
  tot      = { key = "showTargetTooltip", label = "Target of players in their tooltips" },
  auto     = { key = "autoInspect",     label = "Auto-inspect on mouseover" },
  nearby   = { key = "inspectNearby",   label = "Inspect nearby players" },
  sheet    = { key = "showPaperDoll",   label = "GearScore on character sheet" },
  inspect  = { key = "showInspect",     label = "GearScore on inspect window" },
  enchants = { key = "showEnchants",    label = "Enchants next to equipment slots" },
  talentbutton = { key = "showTalentButton", label = "Talents button on inspect window" },
  lfg      = { key = "showGroupFinder", label = "GearScore in the group finder" },
  share    = { key = "shareScore",      label = "Share your GearScore" },
}
local OPTION_ORDER = { "item", "diff", "itemilvl", "player", "ilvl", "spec", "tot", "auto", "sheet", "inspect", "enchants", "talentbutton", "nearby", "lfg", "share" }
NS.OPTIONS, NS.OPTION_ORDER = OPTIONS, OPTION_ORDER
NS.OPTION_KEYS = OPTION_ORDER
-- Former French command names, kept as aliases.
local ALIASES = { joueur = "player", fiche = "sheet", cible = "target", groupe = "group" }

local function ClassColored(name, class)
  local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if color then return NS.ColorText(name or "?", color.r, color.g, color.b) end
  return name or "?"
end

function NS.PrintEntry(entry)
  local r, g, b, desc = NS.GetQuality(entry.score)
  local name = ClassColored(entry.name, entry.class)
  if entry.ilvl and entry.ilvl > 0 then
    NS.Print(string.format(L["%s: %s (%s) - avg iLvl %d"],
      name, NS.ColorText(tostring(entry.score), r, g, b), desc, entry.ilvl))
  else
    NS.Print(string.format("%s: %s (%s)",
      name, NS.ColorText(tostring(entry.score), r, g, b), desc))
  end
end

local function Help()
  NS.Print(L["v%s - commands:"]:format(NS.VERSION))
  print(L["  /gs  - your GearScore"])
  print(L["  /gs target  - inspect and show your target's GearScore"])
  print(L["  /gs group (party, raid)  - known GearScores of party / raid members"])
  print(L["  /gs db  - bundled GearScore database date and player count"])
  print(L["  /gs announce  - send the group's GearScores to the group chat"])
  print(L["  /gs talents  - talents of your target (yours without a target)"])
  print(L["  /gs config  - open the options window"])
  print(L["  /gs options  - show option states"])
  print(L["  /gs version [on|off]  - version and new version alert"])
  print(L["  /gs <option>  - toggle: "] .. table.concat(OPTION_ORDER, ", "))
end

local function PrintGroup()
  local prefix, count
  if IsInRaid() then prefix, count = "raid", GetNumGroupMembers()
  elseif IsInGroup() then prefix, count = "party", GetNumSubgroupMembers()
  else NS.Print(L["You are not in a group."]) return end

  local rows = { NS.GetPlayerEntry() }
  local unknown = 0
  for i = 1, count do
    local unit = prefix .. i
    local guid = NS.GUID(unit)
    if guid and guid ~= NS.GUID("player") then
      local entry = NS.GetKnownByName(NS.FullName(unit), NS.UnitClassToken(unit)) or NS.GetKnown(guid)
      if entry then rows[#rows + 1] = entry else unknown = unknown + 1 end
    end
  end
  table.sort(rows, function(a, b) return a.score > b.score end)
  NS.Print(L["Group GearScore:"])
  for _, entry in ipairs(rows) do NS.PrintEntry(entry) end
  if unknown > 0 then
    print(string.format(L["  %d member(s) not inspected yet: mouse over them while in range."], unknown))
  end
end

-- Envoie le classement du groupe dans son canal de discussion.
local ANNOUNCE_GAP = 15
local lastAnnounce = -ANNOUNCE_GAP
function NS.AnnounceGroup()
  local channel = NS.GroupChannel()
  if not channel then NS.Print(L["You are not in a group."]) return end
  if GetTime() - lastAnnounce < ANNOUNCE_GAP then return end

  local units, rows, total = NS.GroupUnits(), {}, 0
  local me = NS.GUID("player")
  for _, unit in ipairs(units) do
    local guid = NS.GUID(unit)
    local entry = guid and (guid == me and NS.GetPlayerEntry()
      or NS.GetKnownByName(NS.FullName(unit), NS.UnitClassToken(unit)) or NS.GetKnown(guid))
    if entry and entry.score > 0 then
      rows[#rows + 1] = { name = NS.FullName(unit) or entry.name or "?", score = entry.score }
      total = total + entry.score
    end
  end
  if #rows == 0 then return end
  lastAnnounce = GetTime()
  table.sort(rows, function(a, b) return a.score > b.score end)

  local messages = { L["GearScore: group average %d (%d/%d players known)"]
    :format(math.floor(total / #rows + 0.5), #rows, #units) }
  local line = ""
  for i, row in ipairs(rows) do
    local part = ("%d. %s %d"):format(i, row.name, row.score)
    if line ~= "" and #line + #part > 200 then
      messages[#messages + 1] = line
      line = ""
    end
    line = line == "" and part or line .. "  -  " .. part
  end
  messages[#messages + 1] = line

  local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
  for i, text in ipairs(messages) do
    C_Timer.After((i - 1) * 0.3, function() pcall(send, text, channel) end)
  end
end

local function RefreshDisplays()
  if NS.UpdatePaperDoll then NS.UpdatePaperDoll() end
  if NS.UpdateInspect then NS.UpdateInspect() end
  if NS.UpdateEnchants then NS.UpdateEnchants() end
  if NS.RefreshGroupFinder then NS.RefreshGroupFinder() end
  if NS.UpdateTalentButton then NS.UpdateTalentButton() end
  if NS.UpdateOptionsPanel then NS.UpdateOptionsPanel() end
end
NS.RefreshDisplays = RefreshDisplays

local function OnOff(value)
  return value and "|cff00ff00" .. L["enabled"] .. "|r" or "|cffff0000" .. L["disabled"] .. "|r"
end

SLASH_WILDGS1 = "/gs"
SLASH_WILDGS2 = "/gearscore"
SlashCmdList.WILDGS = function(msg)
  local cmd = strlower(strtrim(msg or ""))
  cmd = ALIASES[cmd] or cmd
  local db = NS.DB()

  if cmd == "" then
    NS.PrintEntry(NS.GetPlayerEntry())
  elseif cmd == "target" then
    if not UnitExists("target") or not UnitIsPlayer("target") then
      NS.Print(L["Target a player."])
    elseif UnitIsUnit("target", "player") then
      NS.PrintEntry(NS.GetPlayerEntry())
    elseif not NS.RequestInspect("target", true, true) then
      local entry = NS.GetKnown(NS.GUID("target"))
      if entry then
        NS.PrintEntry(entry)
      else
        NS.Print(L["Cannot inspect (out of range, in combat or too soon)."])
      end
    end
  elseif cmd == "talents" or cmd == "talent" then
    NS.ShowTalents("target")
  elseif cmd == "group" or cmd == "party" or cmd == "raid" then
    PrintGroup()
  elseif cmd == "announce" then
    NS.AnnounceGroup()
  elseif cmd == "options" then
    for _, name in ipairs(OPTION_ORDER) do
      local opt = OPTIONS[name]
      print(string.format("  %s: %s  |cff888888(/gs %s)|r", L[opt.label], OnOff(db[opt.key]), name))
    end
    print(string.format(L["  Automatic color bracket: %d points (best GS seen: %d)"],
      NS.GetBracket(), tonumber(db.maxScoreSeen) or 0))
  elseif cmd:match("^version") then
    NS.VersionCommand(cmd:match("^version%s+(%S+)"))
  elseif cmd == "db" or cmd == "database" then
    local text, updatedAt, count, total, region = NS.GetDatabaseInfo and NS.GetDatabaseInfo()
    if not text then
      NS.Print(L["Score database not loaded."])
    else
      NS.Print((L["Score database: %s, %d %s players (%d all regions), refresh by updating the addon"])
        :format(text, count, region:upper(), total))
    end
  elseif cmd == "config" or cmd == "menu" then
    NS.ToggleOptions()
  elseif cmd == "debug" then
    NS.debug = not NS.debug
    NS.Print("Debug " .. (NS.debug and "enabled" or "disabled"))
    NS.DebugFrames()
    if NS.DebugTalentTabs then NS.DebugTalentTabs() end
  elseif OPTIONS[cmd] then
    local opt = OPTIONS[cmd]
    db[opt.key] = not db[opt.key]
    NS.Print(L[opt.label] .. ": " .. OnOff(db[opt.key]))
    RefreshDisplays()
  else
    Help()
  end
end
