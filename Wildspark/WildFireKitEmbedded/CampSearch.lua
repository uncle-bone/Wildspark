local addonName, ns = ...

---------------------------------------------------------------------------
-- "Find a camp with...": pick camp objects (a Loom, a Laboratory, an Iron
-- Oven...) and see every camp in your zone that has one, on any layer. With
-- nothing picked, every camp in the zone.
--
-- Camps on your layer are already on your map, so they're listed without
-- asking anyone. For the other layers the kit asks by hidden whisper
-- (CampWhisper.lua): opening this asks the kit users it knows of, and the
-- Search button asks players all over the zone. The camps show here and as
-- faded tent pins on your maps. Joining a player's group puts you on their
-- layer: Join asks theirs to invite you (CampJoin.lua), or, for a player on
-- an older kit, Whisper fills in a message asking for one.
--
-- The kit asks those it knows again every couple of minutes while the window
-- is open, and for two more after it closes (so you can check the map or
-- whisper someone), then stops and its pins go.
--
-- Ask in General posts what you're looking for in the zone's General chat,
-- which players on every layer of the zone see (as far as is known: layers
-- split the world, not chat), so players without the kit can answer too.
-- The objects go in as item links, which each reader sees in their own
-- language.
--
-- Opened from the tent's right-click menu, the world map's filter menu
-- (the magnifying glass) and /ck search.
---------------------------------------------------------------------------

local Core = ns.Core
local U = Core.U
local MEDIA = ns.MEDIA

local Search = {}
ns.CampSearch = Search

local WIDTH = 388
local ICON, GAP = 26, 4
local ROW_H = 36
local MAX_ROWS = 8
local GREY = { 0.62, 0.62, 0.62 }
-- Columns: each profession's three camp objects (tier 3 at the top), then Cooking's.
local ORDER = { "alchemy", "blacksmithing", "enchanting", "engineering", "firstaid", "fishing",
    "herbalism", "leatherworking", "mining", "skinning", "tailoring" }

local panel
local Fill

local function L() return ns.CampLookup end
local function Camp() return ns.Camp end

local function Icon(o)
    return (o.item and U.ItemIcon(o.item)) or U.SpellIcon(o.spell) or 134400
end

local function ObjName(o) return Camp().ObjName(o) end

-- { label, icon, objects = { tier 3, tier 2, tier 1 } } per column.
local function Columns()
    local cols = {}
    for _, key in ipairs(ORDER) do
        local p = ns.PROFESSIONS[key]
        local col = { label = p.label, icon = p.icon, objects = {} }
        for i, spell in ipairs(p.recipes) do
            local o = Camp().ObjectBySpell(spell)
            if o then col.objects[i] = o end
        end
        cols[#cols + 1] = col
    end
    local cook = ns.PROFESSIONS.cooking
    local col = { label = cook.label, icon = cook.icon, objects = {} }
    for i, c in ipairs(ns.COOKING_OBJECTS) do
        local o = Camp().ObjectBySpell(c.spell)
        if o then col.objects[i] = o end
    end
    cols[#cols + 1] = col
    return cols
end

local function TierText(o)
    return o.tier and ("Tier " .. o.tier) or nil
end

---------------------------------------------------------------------------
-- Whispering for an invite
---------------------------------------------------------------------------

local function Coords(f)
    if not (f.mx and f.my) then return nil end
    return ("%d, %d"):format(math.floor(f.mx * 100 + 0.5), math.floor(f.my * 100 + 0.5))
end

-- The objects at a camp you're looking for, by name.
local function WantedHere(f)
    local names = {}
    for _, spell in ipairs(f.spells or {}) do
        if L().Picked(spell) then
            local o = Camp().ObjectBySpell(spell)
            if o then names[#names + 1] = ObjName(o) end
        end
    end
    return names
end

---------------------------------------------------------------------------
-- Asking in General
---------------------------------------------------------------------------

-- An object for chat: its item link if the game has it, else its name.
local function ChatName(o)
    if o.item and C_Item and C_Item.GetItemInfo then
        local ok, _, link = pcall(C_Item.GetItemInfo, o.item)
        if ok and type(link) == "string" and not U.Sealed(link) then return link end
        if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, o.item) end
    end
    return ObjName(o)
end

-- "a Loom", "an Iron Oven or Loom", "a Loom, Laboratory or Anvil" (the
-- article goes by the first name as you see it).
local function Joined(names, first)
    local list = names[1] or ""
    if #names > 1 then
        list = table.concat(names, ", ", 1, #names - 1) .. " or " .. names[#names]
    end
    local article = (first or ""):match("^[AEIOUaeiou]") and "an " or "a "
    return article .. list
end

-- The message Ask in General sends, or nil if nothing's picked.
function Search.AskText()
    local objs = {}
    for _, spell in ipairs(L().PickedList()) do
        local o = Camp().ObjectBySpell(spell)
        if o then objs[#objs + 1] = o end
    end
    if #objs == 0 then return nil end
    local firstName = ObjName(objs[1])
    local function Build(n)
        local names = {}
        for i = 1, n do names[i] = ChatName(objs[i]) end
        return ("Looking for a camp with %s. If you have one going, could you invite me?"):format(Joined(names, firstName))
    end
    -- Chat takes 255 bytes: drop objects off the end until it fits.
    for n = #objs, 1, -1 do
        local text = Build(n)
        if #text <= 255 then return text end
    end
    return Build(1):sub(1, 255)
end

function Search.Ask()
    local text = Search.AskText()
    if not text then return false end
    local id = ns.CampNet.GeneralChannel and ns.CampNet.GeneralChannel()
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if not (id and send) then
        if ns.kit then ns.kit:Print("Couldn't find General chat to ask in.", true) end
        return false
    end
    send(text, "CHANNEL", nil, id)
    return true
end

local function Whisper(f)
    if not f.contact or U.Sealed(f.contact) then return end
    local names = WantedHere(f)
    local what = #names > 0 and table.concat(names, " and ") or "camp"
    local where = Coords(f)
    local text = ("Hi! Could you invite me to your layer? I'd like to use the %s at the camp%s."):format(what,
        where and (" near " .. where) or "")
    -- SENT, NOT PREFILLED: opening the chat box from addon code writes
    -- LAST_ACTIVE_CHAT_EDIT_BOX on our stack, and that global stays insecure
    -- until /reload; the reply key then errors on a secret whisper target
    -- (ChatFrameUtil.GetLastTellTarget).
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if not (send and pcall(send, text, "WHISPER", nil, f.contact)) and ns.kit then
        ns.kit:Print(("/w %s %s"):format(f.contact, text), true)
    end
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local function MakeButton(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    local mask = b:CreateMaskTexture()
    mask:SetTexture(MEDIA .. "circle_mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(b.icon)
    b.icon:AddMaskTexture(mask)
    b.ring = b:CreateTexture(nil, "OVERLAY")
    b.ring:SetAllPoints()
    b.ring:SetTexture(MEDIA .. "ring_prof_64", nil, nil, "LINEAR")
    return b
end

local function ObjectTooltip(self)
    local o = self.object
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ObjName(o))
    local p = ns.PROFESSIONS[o.key]
    local tier = TierText(o)
    GameTooltip:AddLine((p and p.label or "") .. (tier and (p and ", " or "") .. tier or ""), GREY[1], GREY[2], GREY[3])
    local effect = Camp().Effect(o)
    if effect then GameTooltip:AddLine(effect, 1, 1, 1, true) end
    GameTooltip:AddLine(L().Picked(o.spell) and "Click: stop looking for it" or "Click: look for camps with it",
        0.3, 1, 0.4, true)
    GameTooltip:Show()
end

local function MakeRow(i)
    local r = CreateFrame("Frame", nil, panel)
    r:SetSize(WIDTH - 28, ROW_H)
    r.icons = {}
    for k = 1, 5 do
        local t = r:CreateTexture(nil, "ARTWORK")
        t:SetSize(18, 18)
        t:SetPoint("TOPLEFT", (k - 1) * 20, -2)
        local mask = r:CreateMaskTexture()
        mask:SetTexture(MEDIA .. "circle_mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(t)
        t:AddMaskTexture(mask)
        r.icons[k] = t
    end
    r.more = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r.top = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.top:SetJustifyH("LEFT")
    r.top:SetWordWrap(false)
    r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r.sub:SetPoint("TOPLEFT", 0, -22)
    r.sub:SetPoint("RIGHT", -84, 0)
    r.sub:SetJustifyH("LEFT")
    r.sub:SetWordWrap(false)
    r.whisper = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    r.whisper:SetSize(76, 22)
    r.whisper:SetPoint("RIGHT", 0, 0)
    r.whisper:SetText("Whisper")
    r.whisper:SetScript("OnClick", function()
        if not r.fire then return end
        if r.join then ns.CampJoin.Ask(r.fire) else Whisper(r.fire) end
    end)
    r.whisper:SetScript("OnEnter", function(self)
        local f = r.fire
        if not f then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if r.join then
            GameTooltip:AddLine("Join this camp")
            GameTooltip:AddLine(("Asks %s's WildFire for a group invite, which puts you on their layer. They get a window with an Invite button; nothing shows in chat."):format(f.from or "?"),
                1, 1, 1, true)
            GameTooltip:Show()
            return
        end
        GameTooltip:AddLine("Ask for an invite")
        GameTooltip:AddLine(("Sends a whisper to %s asking to join their group, which puts you on their layer."):format(f.from or "?"),
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    r.whisper:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self) if self.fire and ns.CampMap then ns.CampMap.Tooltip(self.fire, self) end end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    panel.rows[i] = r
    return r
end

local function MakePanel()
    panel = CreateFrame("Frame", "CampingKitSearchPanel", UIParent, "BackdropTemplate")
    panel:Hide() -- (before its OnShow/OnHide are set)
    panel:SetSize(WIDTH, 300)
    panel:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
    Camp().MenuSkin(panel)
    panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    panel.title:SetPoint("TOPLEFT", 14, -12)
    panel.title:SetText("Find a camp with…")
    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    panel.intro = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.intro:SetPoint("TOPLEFT", 14, -32)
    panel.intro:SetWidth(WIDTH - 28)
    panel.intro:SetJustifyH("LEFT")

    -- The grid: a column per profession, its tier 3 object at the top.
    panel.buttons = {}
    local top = -88 -- under the intro's two lines and the column heads
    for c, col in ipairs(Columns()) do
        local x = 14 + (c - 1) * (ICON + GAP)
        local head = panel:CreateTexture(nil, "ARTWORK")
        head:SetSize(16, 16)
        head:SetPoint("TOPLEFT", x + (ICON - 16) / 2, top + 20)
        head:SetTexture(U.SpellIcon(col.icon) or 134400)
        head:SetAlpha(0.8)
        for t = 1, 3 do
            local o = col.objects[t]
            if o then
                local b = MakeButton(panel, ICON)
                b.object = o
                b:SetPoint("TOPLEFT", x, top - (t - 1) * (ICON + GAP))
                b.icon:SetTexture(Icon(o))
                b:SetHighlightTexture(MEDIA .. "glow_ring", "ADD")
                b:RegisterForClicks("LeftButtonUp")
                b:SetScript("OnClick", function(self)
                    L().SetPicked(self.object.spell, not L().Picked(self.object.spell))
                    ObjectTooltip(self)
                end)
                b:SetScript("OnEnter", ObjectTooltip)
                b:SetScript("OnLeave", function() GameTooltip:Hide() end)
                panel.buttons[#panel.buttons + 1] = b
            end
        end
    end
    panel.gridBottom = top - 3 * (ICON + GAP)

    panel.clear = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    panel.clear:SetSize(60, 22)
    panel.clear:SetPoint("TOPRIGHT", -14, panel.gridBottom - 4)
    panel.clear:SetText("Clear")
    panel.clear:SetScript("OnClick", function() L().ClearPicked() end)

    panel.status = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    panel.status:SetPoint("TOPLEFT", 14, panel.gridBottom - 34)
    panel.status:SetWidth(WIDTH - 28)
    panel.status:SetJustifyH("LEFT")
    panel.rows = {}
    panel.more = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    panel.more:SetJustifyH("LEFT")
    panel.search = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    panel.search:SetSize(90, 22)
    panel.search:SetPoint("TOPLEFT", 14, panel.gridBottom - 4)
    panel.search:SetText("Search")
    panel.search:SetMotionScriptsWhileDisabled(true)
    panel.search:SetScript("OnClick", function() L().Search() Fill() end) -- (a /who only goes out on a real click)
    panel.search:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Search every layer")
        GameTooltip:AddLine("Asks up to 50 players in your zone, whatever layer they're on, if they know of a camp. Only players with WildFire answer; the others see nothing. In a busy zone, search again to ask more of them.", 1, 1, 1, true)
        local ok, why = ns.CampWhisper.CanSearch()
        if not ok then GameTooltip:AddLine(why, 1, 0.5, 0.25, true) end
        GameTooltip:Show()
    end)
    panel.search:SetScript("OnLeave", function() GameTooltip:Hide() end)
    panel.ask = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    panel.ask:SetSize(120, 22)
    panel.ask:SetPoint("LEFT", panel.search, "RIGHT", 6, 0)
    panel.ask:SetText("Ask in General")
    panel.ask:SetScript("OnClick", function(self)
        Search.Ask()
        if self:IsMouseOver() and self:GetScript("OnEnter") then self:GetScript("OnEnter")(self) end
    end)
    panel.ask:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Ask in General")
        GameTooltip:AddLine("Posts in the zone's General chat, which players on every layer of the zone see, so someone with a camp can invite you to theirs:", 1, 1, 1, true)
        local text = Search.AskText()
        GameTooltip:AddLine(text or "Pick something first.", 1, 0.82, 0, true)
        GameTooltip:Show()
    end)
    panel.ask:SetScript("OnLeave", function() GameTooltip:Hide() end)
    panel.hint = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    panel.hint:SetWidth(WIDTH - 28)
    panel.hint:SetJustifyH("LEFT")
    panel.hint:SetText("Joining a player's group puts you on their layer, and leaving it may put you back. Camps on other layers also show as faded tent pins on your map while you look.")

    panel:SetScript("OnShow", function() L().Opened() Fill() end)
    panel:SetScript("OnHide", function() L().Closed() end)
    local acc = 0
    panel:SetScript("OnUpdate", function(_, elapsed)
        local kit = ns.kit
        if kit and kit.IsEnabled and not kit:IsEnabled() then return end
        acc = acc + elapsed
        if acc < 1 then return end
        acc = 0
        Fill()
    end)
    if UISpecialFrames then table.insert(UISpecialFrames, "CampingKitSearchPanel") end
    L().onChange = function() if panel:IsShown() then Fill() end end
end

local function ZoneName()
    local zone = L().Zone()
    local info = zone and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(zone)
    return info and info.name or nil
end

local function Status()
    local Net, Look = ns.CampNet, L()
    if not Net.Enabled() then
        return "Turn on Share camps with other WildFire users in the kit's settings to look on other layers."
    end
    local info = Look.SearchInfo()
    if info and info.stopped then
        return info.idle and "Stopped looking after 10 minutes. Click Search to look again." or "Stopped looking. Click Search to look again."
    end
    local name = Look.Channel()
    if not name then return "Waiting for your layer: look at or target any NPC." end
    local Whispers = ns.CampWhisper
    local n = #Look.Found()
    if Whispers.Searching() then return "Looking for players in the zone…" end
    if n > 0 then return ("%d on other layers."):format(n) end
    if not (info and info.clicked) then return "Click Search to ask other layers." end
    if info.backup then
        local c = Net.Channel(name)
        if not info.channelAt then
            if c and c.refusedUntil and c.refusedUntil > GetTime() then return "Nobody answered. Try Ask in General." end
            return "Nobody yet. Trying the kit's search channel…"
        end
        if GetTime() - info.channelAt < 6 then return "Nobody yet. Trying the kit's search channel…" end
    elseif Whispers.QuietFor(GetTime()) < 6 then
        return ("Asking %d players…"):format(Whispers.Reached())
    end
    local last = Whispers.lastSearch
    local layers = Whispers.LayersHeard()
    local text = layers > 0 and ("None found on the %d other layer%s that answered."):format(layers, layers == 1 and "" or "s")
        or "No kit users answered from other layers."
    return text .. ((last and last.more) and " Search again to ask more players." or " Search again in a while, or ask in General.")
end

local function FillRow(r, f, yours)
    r.fire = f
    -- What you're looking for first, then the rest.
    local list, seen = {}, {}
    for _, spell in ipairs(f.spells or {}) do
        if L().Picked(spell) and not seen[spell] then list[#list + 1], seen[spell] = spell, true end
    end
    for _, spell in ipairs(f.spells or {}) do
        if not seen[spell] then list[#list + 1], seen[spell] = spell, true end
    end
    local shown = math.min(#list, #r.icons)
    for k, t in ipairs(r.icons) do
        local o = list[k] and Camp().ObjectBySpell(list[k])
        if k <= shown and o then
            t:SetTexture(Icon(o))
            local on = L().Picked(o.spell)
            t:SetDesaturated(not on)
            t:SetAlpha(on and 1 or 0.6)
            t:Show()
        else
            t:Hide()
        end
    end
    r.more:ClearAllPoints()
    r.more:SetPoint("LEFT", r.icons[math.max(1, shown)], "RIGHT", 4, 0)
    r.more:SetText(#list > shown and ("+" .. (#list - shown)) or "")
    r.top:ClearAllPoints()
    r.top:SetPoint("TOPLEFT", shown * 20 + (#list > shown and 22 or 4), -4)
    r.top:SetPoint("RIGHT", -84, 0)
    local parts = {}
    local names = WantedHere(f)
    if #names > 0 then parts[#parts + 1] = table.concat(names, ", ") end
    local where = Coords(f)
    if where then parts[#parts + 1] = where end
    local left = not f.noLeft and ns.CampNet.Left(f)
    if left then parts[#parts + 1] = U.FormatLeft(left) .. " left" end
    r.top:SetText(table.concat(parts, "  ·  "))
    if yours then
        r.sub:SetText("|cff40d14aYour layer:|r it's on your map")
        r.whisper:Hide()
    elseif f.hereNow then
        r.sub:SetText("|cff40d14aOn your layer now|r")
        r.whisper:Hide()
    else
        local code, busy, say = ns.CampJoin.State(f.contact)
        r.join = ns.CampJoin.CanAsk(f.contact) and (not code or busy ~= nil)
        r.whisper:SetText(r.join and (busy or "Join") or "Whisper")
        r.whisper:SetEnabled(not busy)
        r.sub:SetText(say or ("Another layer: ask %s for an invite"):format(f.from or "?"))
        r.whisper:Show()
    end
end

Fill = function()
    if not panel then return end
    local Look = L()
    local zone = ZoneName()
    panel.intro:SetText(("Pick what you need, or leave it empty for any camp. Search asks players on every layer of %s."):format(zone or "your zone"))
    for _, b in ipairs(panel.buttons) do
        local on = Look.Picked(b.object.spell)
        b.icon:SetDesaturated(not on)
        b.icon:SetAlpha(on and 1 or 0.55)
        b.ring:SetVertexColor(on and 1 or 0.55, on and 0.82 or 0.55, on and 0.3 or 0.55)
    end
    panel.clear:SetShown(#Look.PickedList() > 0)
    panel.status:SetText(Status())
    panel.search:SetEnabled((ns.CampWhisper.CanSearch()))

    -- Your layer's first (no invite needed), then the others: longest burning
    -- first, or nearest first when you're after any camp.
    local any = #Look.PickedList() == 0
    local here = any and ns.CampNet.Here()
    local function Away(f)
        if not (here and f.wx) then return 0 end
        return (f.wx - here.wx) ^ 2 + (f.wy - here.wy) ^ 2
    end
    local list = {}
    for _, f in ipairs(Look.OnYourLayer()) do list[#list + 1] = { f = f, yours = true } end
    local others = {}
    if Look.Searching() then
        ns.CampNet.Visible() -- prunes the results
        for _, f in ipairs(Look.Found()) do others[#others + 1] = { f = f } end
    end
    if any then table.sort(list, function(a, b) return Away(a.f) < Away(b.f) end) end
    table.sort(others, function(a, b)
        if any then return Away(a.f) < Away(b.f) end
        local la = not a.f.noLeft and ns.CampNet.Left(a.f) or 0
        local lb = not b.f.noLeft and ns.CampNet.Left(b.f) or 0
        return la > lb
    end)
    for _, e in ipairs(others) do list[#list + 1] = e end

    local y = panel.gridBottom - 34 - math.max(12, panel.status:GetStringHeight() or 12) - 8
    local n = math.min(#list, MAX_ROWS)
    for i = 1, math.max(n, #panel.rows) do
        local r = panel.rows[i] or (i <= n and MakeRow(i))
        if r then
            if i <= n then
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", 14, y - (i - 1) * ROW_H)
                FillRow(r, list[i].f, list[i].yours)
                r:Show()
            else
                r:Hide()
                r.fire = nil
            end
        end
    end
    y = y - n * ROW_H
    panel.more:ClearAllPoints()
    panel.more:SetPoint("TOPLEFT", 14, y - 2)
    if #list > n then
        panel.more:SetText(("and %d more on the map"):format(#list - n))
        y = y - 16
    else
        panel.more:SetText("")
    end
    panel.ask:SetEnabled(not any)
    panel.hint:ClearAllPoints()
    panel.hint:SetPoint("TOPLEFT", 14, y - 8)
    panel:SetHeight(-y + 8 + (panel.hint:GetStringHeight() or 12) + 16)
end

function Search.Open(kit)
    if not panel then MakePanel() end
    if panel:IsShown() then Fill() else panel:Show() end
end

function Search.Toggle(kit)
    if panel and panel:IsShown() then panel:Hide() else Search.Open(kit) end
end
