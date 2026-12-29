-- WildTarget: the small box, the boss tiles, targeting and raid marks.

local ADDON_NAME, ns = ...
local DT = ns.WildTarget
local UI = {}
DT.UI = UI

local W = 236
local TILE = 33
local GAP = 4
local PERROW = 6
local HEAD = 22
local TOPGAP = 3
local PAD = 6
local LEFT = math.floor((W - (PERROW * TILE + (PERROW - 1) * GAP)) / 2)
local UNKNOWN = "Interface\\Icons\\INV_Misc_QuestionMark"

local MSLOT, MSTEP = 22, 25
local MARKS = { 8, 7, 6, 5, 4, 3, 2, 1, 0 } -- skull .. star, then "no mark"
local MARK_W = 232
local MARK_H = MSLOT + 10

local COLOR_BORDER = { 0.58, 0.45, 0.22, 0.80 }
local COLOR_BG = { 0.055, 0.047, 0.078, 0.88 }
local COLOR_GOLD = { 1, 0.82, 0.25 }
local COLOR_RARE = { 0.35, 0.58, 0.95 }
local COLOR_OPTIONAL = { 0.60, 0.62, 0.72 }
local COLOR_BRONZE = { 0.62, 0.47, 0.20 }
local COLOR_MUTED = { 0.72, 0.68, 0.80 }

local frame, tiles, targets = nil, {}, {}
local markPop

local function inCombat()
  return InCombatLockdown and InCombatLockdown() and true or false
end

local function isShown()
  return frame and frame:IsShown()
end
UI.IsShown = isShown

local function cornerTip(owner)
  GameTooltip:SetOwner(owner, "ANCHOR_NONE")
  GameTooltip:ClearAllPoints()
  GameTooltip:SetPoint("BOTTOMLEFT", owner, "TOPRIGHT", 0, 0)
end

-- Boss portraits ------------------------------------------------------------------
-- Order: an icon from the data, a display ID learned in game, the display ID
-- from the data, else a question mark. A hidden PlayerModel asks the game for
-- the model of a boss that came without one, once per session.
local probe, probeQueue, probeBusy, probeTried = nil, {}, false, {}

local function applyPortrait(t, b)
  if b.icon then
    t.icon:SetTexture(b.icon)
    t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return
  end
  local function showDisplay(id)
    if type(id) ~= "number" or id <= 0 or type(SetPortraitTextureFromCreatureDisplayID) ~= "function" then return false end
    t.icon:SetTexture(nil)
    local ok = pcall(SetPortraitTextureFromCreatureDisplayID, t.icon, id)
    if not ok then return false end
    local got = t.icon:GetTexture()
    return got ~= nil and got ~= 0 and got ~= ""
  end
  t.icon:SetTexCoord(0.04, 0.96, 0.04, 0.96)
  local learned = b.npc and DT.LearnedDisplay(b.npc)
  if showDisplay(learned) then return end
  if showDisplay(b.display) then return end
  t.icon:SetTexture(UNKNOWN)
  t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  if not b.display and b.npc then
    if probeTried[b.npc] then return end
    if not (C_Timer and C_Timer.After and type(SetPortraitTextureFromCreatureDisplayID) == "function") then return end
    probeTried[b.npc] = true
    probeQueue[#probeQueue + 1] = b.npc
    local function probeNext()
      local npc = table.remove(probeQueue, 1)
      if not npc then probeBusy = false; if probe then probe:Hide() end; return end
      probeBusy = true
      if DT.LearnedDisplay(npc) then return probeNext() end
      if not probe then probe = CreateFrame("PlayerModel", nil, UIParent) end
      probe:SetSize(1, 1)
      probe:ClearAllPoints()
      probe:SetPoint("TOPLEFT", UIParent, "BOTTOMRIGHT", 10, -10)
      probe:Show()
      if probe.ClearModel then pcall(probe.ClearModel, probe) end
      if not (probe.SetCreature and pcall(probe.SetCreature, probe, npc)) then return probeNext() end
      local tries = 0
      local function look()
        tries = tries + 1
        local ok, displayID = pcall(probe.GetDisplayInfo, probe)
        if ok and type(displayID) == "number" and displayID > 0 then
          DT.RememberDisplay(npc, displayID)
          probeNext()
          if frame then UI.Refresh() end
          return
        end
        if tries < 15 and C_Timer and C_Timer.After then
          C_Timer.After(0.2, look)
        else
          probeNext()
        end
      end
      look()
    end
    if not probeBusy then
      probeBusy = true
      C_Timer.After(0, probeNext)
    end
  end
end

-- the box -------------------------------------------------------------------------
local function savePosition()
  if not frame then return end
  local l, t = frame:GetLeft(), frame:GetTop()
  if l and t then DT.DB().pos = { l, t } end
end

local function getTile(i)
  local t = tiles[i]
  if t then return t end
  t = CreateFrame("Button", nil, frame)
  t:SetSize(TILE, TILE)
  t:EnableMouse(false)
  t.edge = t:CreateTexture(nil, "BACKGROUND")
  t.edge:SetAllPoints()
  t.edge:SetColorTexture(COLOR_BRONZE[1], COLOR_BRONZE[2], COLOR_BRONZE[3], 1)
  t.icon = t:CreateTexture(nil, "ARTWORK")
  t.icon:SetPoint("TOPLEFT", 1, -1)
  t.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  t.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  t.dead = t:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  t.dead:SetPoint("CENTER", 0, 0)
  t.dead:SetText("X")
  t.dead:SetTextColor(1, 0.35, 0.30)
  t.dead:Hide()
  tiles[i] = t
  return t
end

local function wingNeighbor(step)
  local s = DT.state
  local cands = s.candidates
  if not (cands and #cands > 1) then return nil end
  local idx
  for i, d in ipairs(cands) do
    if d == s.active then idx = i; break end
  end
  if not idx then return nil end
  idx = ((idx - 1 + step) % #cands) + 1
  return cands[idx]
end

local function arrowTip(self)
  local info = self.wingStep and wingNeighbor(self.wingStep)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  if info then
    GameTooltip:AddLine("Show another wing", 0.95, 0.95, 0.93)
    GameTooltip:AddLine(info.name, 1, 0.82, 0.25, true)
  end
  GameTooltip:Show()
end

local function addHeaderButton(name, text, onClick)
  local b = CreateFrame("Button", nil, frame)
  b:SetSize(15, 16)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  fs:SetPoint("CENTER", 0, 0)
  fs:SetText(text)
  fs:SetTextColor(0.72, 0.68, 0.80)
  b:SetScript("OnClick", onClick)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  frame[name] = b
  return b
end

local function build()
  frame = CreateFrame("Frame", "DungeonTrackerFrame", UIParent)
  frame:SetSize(W, 64)
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:Hide()

  frame.border = frame:CreateTexture(nil, "BACKGROUND")
  frame.border:SetAllPoints()
  frame.border:SetColorTexture(COLOR_BORDER[1], COLOR_BORDER[2], COLOR_BORDER[3], COLOR_BORDER[4])
  frame.bg = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
  frame.bg:SetPoint("TOPLEFT", 1, -1)
  frame.bg:SetPoint("BOTTOMRIGHT", -1, 1)
  frame.bg:SetColorTexture(COLOR_BG[1], COLOR_BG[2], COLOR_BG[3], COLOR_BG[4])

  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  frame.title:SetPoint("TOPLEFT", 7, -5)
  frame.title:SetJustifyH("LEFT")
  frame.title:SetWordWrap(false)
  frame.title:SetTextColor(COLOR_GOLD[1], COLOR_GOLD[2], COLOR_GOLD[3])

  frame.reset = addHeaderButton("reset", "Reset", function()
    DT.ResetDungeon()
  end)
  frame.reset:ClearAllPoints()
  frame.reset:SetSize(34, 16)
  frame.reset:SetPoint("TOPRIGHT", -20, -3)
  frame.reset:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Reset boss marks", 0.95, 0.95, 0.93)
    GameTooltip:AddLine("Clear every boss death mark for this dungeon or raid.", 0.72, 0.68, 0.80, true)
    GameTooltip:Show()
  end)

  frame.count = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  frame.count:SetPoint("TOPRIGHT", frame.reset, "TOPLEFT", -4, -2)
  frame.count:SetJustifyH("RIGHT")
  frame.count:SetTextColor(0.62, 0.78, 0.62)

  frame.close = addHeaderButton("close", "x", function()
    DT.state.closed = true
    UI.Hide()
  end)
  frame.close:ClearAllPoints()
  frame.close:SetPoint("TOPRIGHT", -2, -3)
  frame.close:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Hide for this visit", 0.95, 0.95, 0.93)
    GameTooltip:AddLine("It shows again when you enter a dungeon next time.", 0.72, 0.68, 0.80, true)
    GameTooltip:Show()
  end)

  frame.prev = addHeaderButton("prev", "<", function()
    if not inCombat() then DT.CycleWing(-1) end
  end)
  frame.prev:ClearAllPoints()
  frame.prev:SetPoint("TOPLEFT", 4, -3)
  frame.prev.wingStep = -1
  frame.prev:SetScript("OnEnter", arrowTip)

  frame.next = addHeaderButton("next", ">", function()
    if not inCombat() then DT.CycleWing(1) end
  end)
  frame.next:ClearAllPoints()
  frame.next:SetPoint("TOPLEFT", 19, -3)
  frame.next.wingStep = 1
  frame.next:SetScript("OnEnter", arrowTip)

  frame:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local d = DT.state.active
    if d then GameTooltip:AddLine(d.name, 1, 0.82, 0.25, true) end
    if DT.DB().locked then
      GameTooltip:AddLine("Locked. Use /ws target unlock to move the box.", 0.72, 0.68, 0.80, true)
    else
      GameTooltip:AddLine("Drag the title bar to move the box.", 0.72, 0.68, 0.80, true)
    end
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)

  frame:SetScript("OnDragStart", function(self)
    if DT.DB().locked then return end
    GameTooltip:Hide()
    self:StartMoving()
    self:SetScript("OnUpdate", function() UI.Sync() end)
  end)
  frame:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
    self:StopMovingOrSizing()
    local l, t = self:GetLeft(), self:GetTop()
    if l and t then
      self:ClearAllPoints()
      self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
      savePosition()
    end
    UI.Sync()
  end)

  local pos = DT.DB().pos
  if type(pos) == "table" and type(pos[1]) == "number" and type(pos[2]) == "number" then
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos[1], pos[2])
  else
    frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -200)
  end
end

function UI.ResetPosition()
  DT.DB().pos = nil
  if not frame then return end
  frame:ClearAllPoints()
  frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -200)
  if frame:IsShown() then UI.Sync() end
end

function UI.Refresh()
  if not frame then build() end
  if markPop and not inCombat() then markPop:Hide() end
  local d = DT.state.active
  if not d then
    frame:Hide()
    UI.Sync()
    return
  end

  local bosses = DT.GetBosses(d)
  local n = #bosses
  local deadN = 0
  for _, b in ipairs(bosses) do
    if DT.IsDead(d, b) then deadN = deadN + 1 end
  end

  -- title bar: "< >" only when instance wings share one instance ID
  local cands = DT.state.candidates
  local multi = cands and #cands > 1
  frame.prev:SetShown(multi and true or false)
  frame.next:SetShown(multi and true or false)
  local leftX = multi and 35 or 7
  local titleText = d.short or d.name
  if DT.IsTest and DT.IsTest() then titleText = titleText .. " (test)" end
  frame.title:SetText(titleText)
  frame.count:SetText(deadN .. "/" .. n)
  local countW = frame.count:GetStringWidth() or 24
  frame.title:ClearAllPoints()
  frame.title:SetPoint("TOPLEFT", leftX, -5)
  frame.title:SetWidth(math.max(12, (W - 58 - countW - 6) - leftX))

  local y0 = -(HEAD + TOPGAP)
  for i, b in ipairs(bosses) do
    local t = getTile(i)
    t.boss = b
    local row = math.floor((i - 1) / PERROW)
    local col = (i - 1) % PERROW
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", frame, "TOPLEFT", LEFT + col * (TILE + GAP), y0 - row * (TILE + GAP))
    applyPortrait(t, b)
    local dead = DT.IsDead(d, b)
    if dead then
      t.icon:SetDesaturated(true)
      t.icon:SetAlpha(0.35)
      t.edge:SetColorTexture(0.30, 0.30, 0.34, 1)
      t.dead:Show()
    else
      t.icon:SetDesaturated(false)
      t.icon:SetAlpha(1)
      local c = b.rare and COLOR_RARE or (b.optional and COLOR_OPTIONAL or COLOR_BRONZE)
      t.edge:SetColorTexture(c[1], c[2], c[3], 1)
      t.dead:Hide()
    end
    t:Show()
  end
  for i = n + 1, #tiles do
    tiles[i]:Hide()
    tiles[i].boss = nil
  end

  local rows = math.max(1, math.ceil(n / PERROW))
  frame:SetHeight(HEAD + TOPGAP + rows * TILE + (rows - 1) * GAP + PAD)
  UI.Sync()
end

-- raid mark bar and boss target buttons -------------------------------------------
-- Marking and targeting are protected actions. `SetRaidTarget` is blocked on this
-- client, so secure macro buttons use the chat commands `/targetmarker` and
-- `/targetexact`. The buttons lie on UIParent above the tiles and are moved only
-- out of combat, so the box can still be dragged freely.
local function ensureMarks()
  if markPop or inCombat() then return markPop end
  markPop = CreateFrame("Frame", "DungeonTrackerMarks", UIParent, "SecureHandlerBaseTemplate")
  markPop:Hide()
  markPop:SetSize(MARK_W, MARK_H)
  markPop:SetFrameStrata("DIALOG")
  markPop:SetToplevel(true)
  markPop:SetClampedToScreen(true)
  markPop:EnableMouse(true)

  local border = markPop:CreateTexture(nil, "BACKGROUND")
  border:SetAllPoints()
  border:SetColorTexture(0.58, 0.45, 0.22, 0.90)
  local bg = markPop:CreateTexture(nil, "BACKGROUND", nil, 1)
  bg:SetPoint("TOPLEFT", 1, -1)
  bg:SetPoint("BOTTOMRIGHT", -1, 1)
  bg:SetColorTexture(0.055, 0.047, 0.078, 0.94)

  local idle, since = 0, 0
  markPop:SetScript("OnShow", function()
    GameTooltip:Hide()
    idle, since = 0, 0
  end)
  markPop:SetScript("OnMouseUp", function(self, button)
    if button == "RightButton" and not inCombat() then self:Hide() end
  end)
  markPop:SetScript("OnUpdate", function(self, elapsed)
    idle = idle + (elapsed or 0)
    if idle < 0.5 then return end
    idle = 0
    if not self:IsMouseOver() and not inCombat() then
      since = since + 0.5
    else
      since = 0
    end
    if since >= 5 and not inCombat() then
      since = 0
      self:Hide()
    end
  end)

  for i, mark in ipairs(MARKS) do
    local b = CreateFrame("Button", nil, markPop, "SecureActionButtonTemplate")
    b:SetSize(MSLOT, MSLOT)
    b:SetPoint("TOPLEFT", 4 + (i - 1) * MSTEP + (mark == 0 and 2 or 0), -5)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type1", "macro")
    b:SetAttribute("macrotext1", "/targetmarker " .. mark)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b.border = b:CreateTexture(nil, "BACKGROUND")
    b.border:SetAllPoints()
    b.border:SetColorTexture(0.30, 0.27, 0.22, 0.90)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    if mark > 0 then
      b.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. mark)
    else
      b.icon:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
    end
    local thisMark = mark
    b:SetScript("OnEnter", function(self)
      cornerTip(self)
      local name = thisMark > 0 and (_G["RAID_TARGET_" .. thisMark] or ("Mark " .. thisMark)) or (_G["RAID_TARGET_NONE"] or "Clear mark")
      GameTooltip:AddLine(name, 1, 0.82, 0.2)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if SecureHandlerWrapScript then
      -- hide the bar with the mouse-up click (the buttons react to down and up)
      SecureHandlerWrapScript(b, "OnClick", markPop, [[ if not down then return nil, "close" end ]], [[ owner:Hide() ]])
    end
    markPop["btn" .. i] = b
  end
  if frame then markPop:SetScale((frame:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)) end
  return markPop
end

local function bossTip(self)
  local bb = self.bb
  local b = bb and bb.boss
  if not b then return end
  local d = DT.state.active
  local dead = d and DT.IsDead(d, b)
  cornerTip(self)
  GameTooltip:AddLine(b.name, b.rare and 0.45 or 1, b.rare and 0.68 or 0.82, b.rare and 1 or 0.25, true)
  local kind = b.rare and "Rare boss" or (b.optional and "Optional boss" or "Boss")
  if dead then kind = kind .. " - defeated" end
  GameTooltip:AddLine(kind, 0.72, 0.68, 0.80)
  GameTooltip:AddLine("Shift-click: clear the death mark.", 0.72, 0.68, 0.80, true)
  if dead then
    if b.rare or b.optional then
      GameTooltip:AddLine("Left-click: target the corpse.", 0.95, 0.95, 0.93)
    else
      GameTooltip:AddLine("Left-click: target the corpse and choose a raid mark.", 0.95, 0.95, 0.93, true)
    end
  elseif b.rare or b.optional then
    GameTooltip:AddLine("Left-click: target it and put a skull on it.", 0.95, 0.95, 0.93, true)
  else
    GameTooltip:AddLine("Left-click: target it and choose a raid mark.", 0.95, 0.95, 0.93, true)
  end
  GameTooltip:Show()
end

local function targetButton(i)
  local t = targets[i]
  if t then return t end
  t = CreateFrame("Button", "DungeonTrackerTarget" .. i, UIParent, "SecureActionButtonTemplate")
  t:RegisterForClicks("AnyUp", "AnyDown")
  t:SetAttribute("type1", "macro")
  t:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  t:SetScript("OnEnter", bossTip)
  t:SetScript("OnLeave", function() GameTooltip:Hide() end)
  t:SetScript("OnHide", function() GameTooltip:Hide() end)
  local mp = ensureMarks()
  if mp and SecureHandlerWrapScript then
    -- left-click on a normal boss opens the mark bar under it (works in combat);
    -- a second click on the same boss closes it again
    SecureHandlerWrapScript(t, "OnClick", mp, [[
      if not down and button == "LeftButton" and self:GetAttribute("dtmarks") and not IsModifierKeyDown() then
        if owner:IsShown() and owner:GetAttribute("dtfrom") == self:GetName() then
          owner:Hide()
        else
          owner:ClearAllPoints()
          owner:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2)
          owner:SetAttribute("dtfrom", self:GetName())
          owner:Show()
        end
      end
    ]])
  end
  targets[i] = t
  return t
end

local function hideTargets(from)
  if inCombat() then return end
  if not from and markPop then markPop:Hide() end
  for i = from or 1, #targets do
    local t = targets[i]
    if t:IsShown() then t:Hide() end
    t.bb, t.boss = nil, nil
  end
end

-- Shift-click clear ------------------------------------------------------------------
-- Plain buttons laid over the boss tiles while Shift is held, so a Shift-click
-- clears that boss's death mark instead of targeting it. They stay hidden in
-- combat, where only the secure target buttons work.
local shiftClicks, shiftDriver, shiftAge, shiftActive

local function shiftButton(i)
  if not shiftClicks then shiftClicks = {} end
  local b = shiftClicks[i]
  if b then return b end
  b = CreateFrame("Button", nil, UIParent)
  b:RegisterForClicks("LeftButtonUp")
  b:SetScript("OnClick", function(self)
    local boss, dungeon = self.dtBoss, self.dtDungeon
    if boss and dungeon and not inCombat() then DT.ClearBoss(dungeon, boss) end
  end)
  b:SetScript("OnEnter", bossTip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnHide", function() GameTooltip:Hide() end)
  shiftClicks[i] = b
  return b
end

local function hideShiftClicks()
  for _, b in ipairs(shiftClicks or {}) do
    if b:IsShown() then b:Hide() end
    b.bb, b.boss, b.dtBoss, b.dtDungeon = nil, nil, nil, nil
  end
end

local function updateShiftClicks()
  if not (frame and frame:IsShown() and DT.state.active) or inCombat() or not IsShiftKeyDown() then
    hideShiftClicks()
    return
  end
  local us = UIParent:GetEffectiveScale() or 1
  local n = 0
  for _, bb in ipairs(tiles) do
    local b = bb:IsShown() and bb.boss
    local cx, cy = bb:GetCenter()
    if b and cx then
      n = n + 1
      local sb = shiftButton(n)
      sb.bb, sb.boss = bb, b
      sb.dtBoss, sb.dtDungeon = b, DT.state.active
      local fs = (bb:GetEffectiveScale() or 1) / us
      sb:ClearAllPoints()
      sb:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx * fs, cy * fs)
      sb:SetSize((bb:GetWidth() or TILE) * fs, (bb:GetHeight() or TILE) * fs)
      sb:SetFrameStrata(frame:GetFrameStrata() or "MEDIUM")
      sb:SetFrameLevel((frame:GetFrameLevel() or 1) + 22)
      if not sb:IsShown() then sb:Show() end
    end
  end
  for i = n + 1, #(shiftClicks or {}) do
    local sb = shiftClicks[i]
    if sb:IsShown() then sb:Hide() end
    sb.bb, sb.boss, sb.dtBoss, sb.dtDungeon = nil, nil, nil, nil
  end
end

local function ensureShiftDriver()
  if shiftDriver then return shiftDriver end
  shiftDriver = CreateFrame("Frame", nil, UIParent)
  shiftDriver:Hide()
  shiftDriver:SetScript("OnUpdate", function(_, elapsed)
    if not IsShiftKeyDown() then
      if shiftActive then
        shiftActive = nil
        hideShiftClicks()
      end
      return
    end
    shiftActive = true
    shiftAge = (shiftAge or 0) + (elapsed or 0)
    if shiftAge < 0.05 then return end
    shiftAge = 0
    updateShiftClicks()
  end)
  return shiftDriver
end

function UI.Sync()
  if inCombat() then return end
  if not (frame and frame:IsShown() and DT.state.active) then
    hideTargets()
    return
  end
  local us = UIParent:GetEffectiveScale() or 1
  local n = 0
  for _, bb in ipairs(tiles) do
    local b = bb:IsShown() and bb.boss
    local cx, cy = bb:GetCenter()
    if b and cx then
      n = n + 1
      local t = targetButton(n)
      t.bb, t.boss = bb, b
      local fs = (bb:GetEffectiveScale() or 1) / us
      t:ClearAllPoints()
      t:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx * fs, cy * fs)
      t:SetSize((bb:GetWidth() or TILE) * fs, (bb:GetHeight() or TILE) * fs)
      t:SetFrameStrata(frame:GetFrameStrata() or "MEDIUM")
      t:SetFrameLevel((frame:GetFrameLevel() or 1) + 20)
      local dead = DT.IsDead(DT.state.active, b)
      local macro = DT.TargetMacro(b, dead)
      if t.dtMacro ~= macro then
        t.dtMacro = macro
        t:SetAttribute("macrotext1", macro)
      end
      local canMark = DT.CanMark(b)
      if t.dtCanMark ~= canMark then
        t.dtCanMark = canMark
        t:SetAttribute("dtmarks", canMark or nil)
      end
      if not t:IsShown() then t:Show() end
    end
  end
  hideTargets(n + 1)
  if markPop then
    markPop:SetScale((frame:GetEffectiveScale() or 1) / us)
  end
end

function UI.Show()
  if not DT.IsEnabled() or not DT.state.active then return end
  if not frame then build() end
  if not frame:IsShown() then frame:Show() end
  ensureShiftDriver():Show()
  UI.Refresh()
end

function UI.Hide()
  if frame then
    if markPop and not inCombat() then markPop:Hide() end
    frame:Hide()
  end
  shiftActive = nil
  hideShiftClicks()
  if shiftDriver then shiftDriver:Hide() end
  GameTooltip:Hide()
  UI.Sync()
end
