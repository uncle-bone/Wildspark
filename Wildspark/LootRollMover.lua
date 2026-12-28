-- WildRolls 1.3.14 - WoW Forever 1.60.1 / Interface 16001
-- Native loot windows support Alt+drag through guarded temporary mouse capture.
-- Edit Mode, the controller loot UI and Blizzard native roll actions remain intact.
-- Built from the working 1.2.6 positioning path; saved positions are preserved.

local ADDON_NAME, root = ...
local MOD = root.WildLootRolls or {}
root.WildLootRolls = MOD
_G.WildLootRolls = MOD
local ADDON_VERSION = "1.3.14"

WildLootRollCharDB = WildLootRollCharDB or {}

local defaults = {
    enabled = true, point = "CENTER", relativePoint = "CENTER", x = 0, y = -170,
    locked = true, spacing = 4, scale = 1.0, showVoteCounts = true, showRollCountdown = true,
    showEditPreviews = true, showReceivedPreview = true, previewCount = 3, stackUpwards = false,
    popupCustom = false, popupPoint = "CENTER", popupRelativePoint = "CENTER",
    popupX = 0, popupY = 0,
    opacity = 100, alwaysOnTop = false,
}
local MIN_SCALE, MAX_SCALE = 0.70, 1.40
local MIN_SPACING, MAX_SPACING = 0, 24
local MAX_LOOT_FRAMES = 8
local editModeActive = false
local editModeReady = false

local function Enabled()
    return type(WildLootRollCharDB) == "table" and WildLootRollCharDB.enabled ~= false
end

local function Print(s)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99WildRolls|r: " .. tostring(s))
    end
end

-- Report failures without leaving a refresh lock set. Throttle repeated errors.
local lastErrorAt = {}
local function ReportFailure(scope, err)
    local now = GetTime and GetTime() or 0
    if lastErrorAt[scope] and now - lastErrorAt[scope] < 10 then return end
    lastErrorAt[scope] = now
    if type(geterrorhandler) == "function" then
        local handler = geterrorhandler()
        if type(handler) == "function" then pcall(handler, "WildRolls (" .. scope .. "): " .. tostring(err)) end
    end
end
local function SafeCall(scope, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then ReportFailure(scope, err) end
    return ok
end
local function InCombat()
    return type(InCombatLockdown) == "function" and InCombatLockdown()
end

local function Finite(value, fallback)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then
        return fallback
    end
    return value
end

local function Clamp(value, minimum, maximum, fallback)
    return math.max(minimum, math.min(maximum, Finite(value, fallback)))
end

local function CopyValue(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, item in pairs(value) do copy[key] = CopyValue(item) end
    return copy
end

local function MigrateDB()
    if type(WildLootRollCharDB) ~= "table" then WildLootRollCharDB = {} end
    if WildLootRollCharDB.settingsMigrated ~= nil then return end
    local root = rawget(_G, "WildsparkCharDB")
    local existing = type(root) == "table"
        and ((root.settingsMigrationBase and root.legacyCharacter == true) or (not root.settingsMigrationBase and (root.categories ~= nil or root.bodyScale ~= nil)))
    local legacy = rawget(_G, "WildLootRollDB")
    if existing and type(legacy) == "table" then
        for key, value in pairs(legacy) do
            WildLootRollCharDB[key] = CopyValue(value)
        end
    end
    WildLootRollCharDB.settingsMigrated = true
end

local validPoints = {
    CENTER=true, TOP=true, BOTTOM=true, LEFT=true, RIGHT=true,
    TOPLEFT=true, TOPRIGHT=true, BOTTOMLEFT=true, BOTTOMRIGHT=true,
}

local function InitDB()
    if type(WildLootRollCharDB) ~= "table" then WildLootRollCharDB = {} end
    local db = WildLootRollCharDB
    if db.placement ~= nil and db.schemaVersion == nil then
        -- Old WildRolls spacing was a full frame-to-frame distance (100 by default);
        -- the new schema stores only the gap between native 67-pixel frames.
        db.spacing = math.max(0, math.min(24, (tonumber(db.spacing) or 100) - 67))
        db.schemaVersion = 2
    end
    for k, value in pairs(defaults) do
        if db[k] == nil then db[k] = value end
    end
    db.scale = Clamp(db.scale, MIN_SCALE, MAX_SCALE, defaults.scale)
    db.spacing = Clamp(db.spacing, MIN_SPACING, MAX_SPACING, defaults.spacing)
    db.opacity = math.floor(Clamp(db.opacity, 20, 100, defaults.opacity) / 5 + 0.5) * 5
    if type(db.alwaysOnTop) ~= "boolean" then db.alwaysOnTop = defaults.alwaysOnTop end
    for _, key in ipairs({"point", "relativePoint", "popupPoint", "popupRelativePoint"}) do
        if not validPoints[db[key]] then db[key] = defaults[key] end
    end
    for _, key in ipairs({"x", "y", "popupX", "popupY"}) do
        db[key] = Finite(db[key], defaults[key])
    end
    if type(db.popupCustom) ~= "boolean" then db.popupCustom = false end
    if type(db.enabled) ~= "boolean" then db.enabled = true end
    if type(db.showVoteCounts) ~= "boolean" then db.showVoteCounts = true end
    if type(db.showRollCountdown) ~= "boolean" then db.showRollCountdown = true end
    if type(db.showEditPreviews) ~= "boolean" then db.showEditPreviews = true end
    if type(db.showReceivedPreview) ~= "boolean" then db.showReceivedPreview = true end
    if type(db.stackUpwards) ~= "boolean" then db.stackUpwards = false end
    db.previewCount = math.floor(Clamp(db.previewCount, 1, 5, defaults.previewCount) + 0.5)
    -- Legacy unlock state is intentionally discarded: only Edit Mode can drag.
    db.locked = true
end

-- The two HUD movers are invisible input anchors, not substitute skins.
-- Previews draw the actual Blizzard textures and atlases using FrameXML
-- sizes and offsets; they never depend on hidden XML template instances.
local function Text(parent, value, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fs:SetText(value)
    return fs
end

local function CreateMover(name, width, height, heading)
    local frame = CreateFrame("Frame", name, UIParent)
    frame:SetSize(width, height)
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:Hide()
    local title = Text(frame, heading .. " - Drag to move", "GameFontNormal")
    title:SetPoint("BOTTOM", frame, "TOP", 0, height > 60 and 16 or 5)
    frame.dragTitle = title
    return frame
end

-- Keep mover sizes unchanged from 1.2.8 so existing saved positions retain
-- the exact TOPLEFT (roll) / CENTER (toast) they already had in-game.
local anchor = CreateMover("WildRollsAnchor", 335, 38, "Loot Roll")
local popupAnchor = CreateMover("WildRollsPopupAnchor", 340, 76, "Loot Received Popup")
local rollPreview = nil
local rollPreviews = {}
local popupPreview = nil
local RefreshPreviewLayout
local SelectEditFrame -- Native-like selection: click a preview to open its settings.

-- Blizzard positions the FIRST queued loot alert with its BOTTOM 10 units
-- above AlertFrame's TOP. AlertFrame is 10 high and LootWonAlertFrame is 96
-- high: the real toast CENTER is 5 + 10 + 48 = 63 units ABOVE the host center.
-- Both the cosmetic preview and its Edit Mode selection must share that exact
-- offset. The popupAnchor represents the native host, not the toast itself.
-- This preserves Blizzard's own notification stacking and saved host anchors.
local RECEIVED_TOAST_CENTER_OFFSET_Y = 63

-- Edit Mode artwork: reproduce the game's exact GroupLootFrameTemplate and
-- LootWonAlertFrameTemplate layout using the same Blizzard textures/atlases.
-- Never instantiate a hidden XML alert or roll template: on Forever 70790 the
-- inherited models can stay invisible and some template aliases are absent.
-- These purely visual examples have no rollID, event handlers or loot buttons.
local function SkinTexture(parent, layer, path, width, height, point, relative, relativePoint, x, y, texCoords)
    local texture = parent:CreateTexture(nil, layer or "ARTWORK")
    texture:SetTexture(path)
    if width and height then texture:SetSize(width, height) end
    if point then texture:SetPoint(point, relative or parent, relativePoint or point, x or 0, y or 0) end
    if texCoords then texture:SetTexCoord(unpack(texCoords)) end
    return texture
end

local function AtlasTexture(parent, layer, atlas, width, height, point, relative, relativePoint, x, y)
    local texture = parent:CreateTexture(nil, layer or "ARTWORK")
    if texture.SetAtlas then texture:SetAtlas(atlas, false) end
    if width and height then texture:SetSize(width, height) end
    if point then texture:SetPoint(point, relative or parent, relativePoint or point, x or 0, y or 0) end
    return texture
end

local function CosmeticText(parent, value, font, width, height, point, relative, relativePoint, x, y)
    local text = Text(parent, value, font)
    if width and height then text:SetSize(width, height) end
    text:SetPoint(point, relative or parent, relativePoint or point, x or 0, y or 0)
    return text
end

local function CreateRollPreview()
    -- 277x67 is exactly the native GroupLootFrameTemplate size in Forever's
    -- Mainline-family FrameXML; texture coordinates and offsets match its XML.
    local frame = CreateFrame("Frame", nil, anchor)
    frame:SetSize(277, 67)
    frame:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, 0)
    SkinTexture(frame, "BACKGROUND", "Interface\\LootFrame\\LootToast", 277, 67,
        "CENTER", frame, "CENTER", 0, 0,
        {0.28222656, 0.55273438, 0.30859375, 0.57031250})
    local border = SkinTexture(frame, "BORDER", "Interface\\LootFrame\\LootToast", 286, 76,
        "CENTER", frame, "CENTER", 0, 0,
        {0.00097656, 0.28027344, 0.43750000, 0.73437500})
    border:SetVertexColor(0.25, 0.95, 0.25, 1)

    local name = CosmeticText(frame, "Test Loot", "GameFontNormal", 125, 30,
        "TOPLEFT", frame, "TOPLEFT", 60, -15)
    if name.SetJustifyH then name:SetJustifyH("LEFT") end
    local icon = SkinTexture(frame, "ARTWORK", "Interface\\Icons\\INV_Chest_Chain_05",
        34, 34, "TOPLEFT", frame, "TOPLEFT", 10, -13)
    AtlasTexture(frame, "OVERLAY", "loottoast-itemborder-green", 42, 42,
        "CENTER", icon, "CENTER", 0, 0)

    local need = AtlasTexture(frame, "ARTWORK", "lootroll-toast-icon-need-up", 32, 32,
        "TOPRIGHT", frame, "TOPRIGHT", -44, -6)
    local pass = AtlasTexture(frame, "ARTWORK", "lootroll-toast-icon-pass-up", 32, 32,
        "LEFT", need, "RIGHT", 6, 2)
    local greed = AtlasTexture(frame, "ARTWORK", "lootroll-toast-icon-greed-up", 32, 32,
        "TOP", need, "BOTTOM", 0, 5)
    local needCount = CosmeticText(frame, "2", "GameFontNormalSmall", 14, 12,
        "LEFT", need, "RIGHT", 1, 0)
    if needCount.SetJustifyH then needCount:SetJustifyH("LEFT") end
    local greedCount = CosmeticText(frame, "4", "GameFontNormalSmall", 14, 12,
        "LEFT", greed, "RIGHT", 1, 0)
    if greedCount.SetJustifyH then greedCount:SetJustifyH("LEFT") end

    local timer = CreateFrame("StatusBar", nil, frame)
    timer:SetSize(190, 8)
    timer:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 3, 2)
    SkinTexture(timer, "BACKGROUND", "Interface\\Buttons\\WHITE8X8", 190, 8,
        "CENTER", timer, "CENTER", 0, 0):SetVertexColor(0, 0, 0, 0.95)
    timer:SetStatusBarTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar")
    timer:SetStatusBarColor(1, 1, 0, 1)
    timer:SetMinMaxValues(0, 100)
    timer:SetValue(70)
    frame.countdownPreviewBar = timer
    frame.needCount = needCount
    frame.greedCount = greedCount
    frame.itemName = name
    return frame
end

local function CreateReceivedPreview(liveToast)
    -- Reuses the genuine LootWonAlertFrameTemplate skin, with its precise
    -- 276x96 background texture region and LootItemExtended icon placement.
    local frame = CreateFrame("Frame", nil, popupAnchor)
    frame:SetSize(276, 96)
    frame:SetPoint("CENTER", popupAnchor, "CENTER", 0, RECEIVED_TOAST_CENTER_OFFSET_Y)
    SkinTexture(frame, "BACKGROUND", "Interface\\LootFrame\\LootToast", 276, 96,
        "CENTER", frame, "CENTER", 0, 0,
        {0.28222656, 0.55175781, 0.57812500, 0.95312500})
    local icon = SkinTexture(frame, "BORDER", "Interface\\Icons\\INV_Misc_Bag_10",
        52, 52, "TOPLEFT", frame, "TOPLEFT", 22, -23)
    local border = AtlasTexture(frame, "ARTWORK", "loottoast-itemborder-green", 64, 64,
        "CENTER", icon, "CENTER", 0, 0)
    CosmeticText(frame, "You received", "GameFontNormal", 167, 16,
        "TOPLEFT", icon, "TOPRIGHT", 7, 0)
    local name = CosmeticText(frame, "Example item", "GameFontNormalMed3", 167, 33,
        "TOPLEFT", icon, "TOPRIGHT", 10, -19)
    if name.SetJustifyH then name:SetJustifyH("LEFT") end
    if name.SetTextColor then name:SetTextColor(0.12, 1.0, 0.12) end
    SkinTexture(frame, "ARTWORK", "Interface\\Buttons\\UI-GroupLoot-Dice-Up", 22, 22,
        "TOPRIGHT", frame, "TOPRIGHT", -20, -18)
    if liveToast then
        frame.receivedIcon, frame.receivedName, frame.receivedBorder = icon, name, border
        frame:Hide()
    end
    return frame
end

local BeginEditDrag, EndEditDrag
local function EnablePreviewDragging(preview, mover)
    preview:EnableMouse(true)
    preview:RegisterForDrag("LeftButton")
    -- Selecting and dragging are separate, just like Blizzard Edit Mode.
    -- MouseDown selects immediately, while a real drag still moves the anchor.
    preview:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" and editModeActive and SelectEditFrame then
            SelectEditFrame(mover == anchor and "roll" or "received")
        end
    end)
    preview:SetScript("OnDragStart", function()
        if editModeActive then BeginEditDrag(mover) end
    end)
    preview:SetScript("OnDragStop", function()
        EndEditDrag(mover)
    end)
end

local PositionAnchor, PositionPopupAnchor, PositionLootFrames, PositionLootWonAlerts, PositionGamepadLoot
local SaveRollPosition, SavePopupPosition

local function EnsureNativePreviews()
    if not rollPreview then
        rollPreview = CreateRollPreview()
        EnablePreviewDragging(rollPreview, anchor)
    end
    if not popupPreview then
        popupPreview = CreateReceivedPreview()
        EnablePreviewDragging(popupPreview, popupAnchor)
    end
    -- Additional visual-only rolls reuse the same artwork, with no rollID or loot actions.
    local count = WildLootRollCharDB.previewCount or 3
    for i = 2, count do
        if not rollPreviews[i] then
            local extra = CreateRollPreview()
            rollPreviews[i] = extra
            EnablePreviewDragging(extra, anchor)
        end
    end
    rollPreviews[1] = rollPreview
    if RefreshPreviewLayout then RefreshPreviewLayout() end
    -- The received-item sample is independent of the Loot Roll preview toggle.
    -- Never hide or otherwise touch real Blizzard LootWonAlertFrame windows.
    popupPreview:SetAlpha(1)
    popupPreview:SetShown(editModeActive and WildLootRollCharDB.showReceivedPreview)
end

RefreshPreviewLayout = function()
    if not WildLootRollCharDB then return end
    local db = WildLootRollCharDB
    local count, scale = db.previewCount or 3, db.scale or 1
    local step = 67 * scale + (db.spacing or 4)
    local direction = db.stackUpwards and 1 or -1
    for index, preview in ipairs(rollPreviews) do
        preview:SetScale(scale)
        preview:SetAlpha(db.opacity / 100)
        preview:ClearAllPoints()
        preview:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, (index - 1) * step * direction)
        if preview.itemName then preview.itemName:SetText("Test Loot " .. index) end
        if preview.needCount then preview.needCount:SetShown(db.showVoteCounts) end
        if preview.greedCount then preview.greedCount:SetShown(db.showVoteCounts) end
        preview:SetShown(editModeActive and db.showEditPreviews and index <= count)
    end
end

-- Compute saved popup geometry from anchors, not GetCenter/GetTop immediately
-- after SetPoint: the client can still report the previous layout on reload.
-- Recovery is display-only; never overwrite a user's saved location on login.
local function PopupPointFactors(point)
    local x = point:find("LEFT", 1, true) and 0 or (point:find("RIGHT", 1, true) and 1 or 0.5)
    local y = point:find("BOTTOM", 1, true) and 0 or (point:find("TOP", 1, true) and 1 or 0.5)
    return x, y
end

PositionAnchor = function()
    if InCombat() and editModeReady then return end
    local db = WildLootRollCharDB
    if anchor.SetClampedToScreen then anchor:SetClampedToScreen(false) end
    anchor:ClearAllPoints()
    anchor:SetPoint(db.point, UIParent, db.relativePoint, db.x, db.y)
    local left, top = anchor:GetLeft(), anchor:GetTop()
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local scale = db.scale or 1
    if left and top and sw and sh and sw > 0 and sh > 0 then
        local width, height = 277 * scale, 67 * scale
        if left + width < 24 or left > sw - 24 or top < 24 or top - height > sh - 24 then
            db.point, db.relativePoint, db.x, db.y = defaults.point, defaults.relativePoint, defaults.x, defaults.y
            anchor:ClearAllPoints()
            anchor:SetPoint(db.point, UIParent, db.relativePoint, db.x, db.y)
        end
    end
end

PositionPopupAnchor = function()
    if InCombat() and editModeReady then return end
    local db = WildLootRollCharDB
    if popupAnchor.SetClampedToScreen then popupAnchor:SetClampedToScreen(false) end
    popupAnchor:ClearAllPoints()
    if db.popupCustom then
        popupAnchor:SetPoint(db.popupPoint, UIParent, db.popupRelativePoint, db.popupX, db.popupY)
        local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
        if sw and sh and sw > 0 and sh > 0 then
            local px, py = PopupPointFactors(db.popupPoint)
            local rx, ry = PopupPointFactors(db.popupRelativePoint)
            local cx = sw * rx + db.popupX + (0.5 - px) * popupAnchor:GetWidth()
            local cy = sh * ry + db.popupY + (0.5 - py) * popupAnchor:GetHeight()
            local toastY = cy + RECEIVED_TOAST_CENTER_OFFSET_Y
            -- Recover only when less than 24 units of the actual toast are
            -- visible. Keep valid edge positions and the original saved data.
            local safeX = Clamp(cx, 24 - 138, sw + 138 - 24, sw / 2)
            local safeY = Clamp(toastY, 24 - 48, sh + 48 - 24, sh / 2)
            if safeX ~= cx or safeY ~= toastY then
                popupAnchor:ClearAllPoints()
                popupAnchor:SetPoint(db.popupPoint, UIParent, db.popupRelativePoint,
                    db.popupX + safeX - cx, db.popupY + safeY - toastY)
            end
        end
    else
        -- Legacy installs without a chosen popup location keep the native
        -- default until the user moves the simulated alert in Edit Mode.
        if AlertFrame and AlertFrame.GetCenter then
            local x, y = AlertFrame:GetCenter()
            local ux, uy = UIParent:GetCenter()
            if x and y and ux and uy then
                popupAnchor:SetPoint("CENTER", UIParent, "CENTER", x - ux, y - uy)
                return
            end
        end
        popupAnchor:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 165)
    end
end

SaveRollPosition = function()
    local point, _, relative, x, y = anchor:GetPoint(1)
    if point then
        WildLootRollCharDB.point = point
        WildLootRollCharDB.relativePoint = relative or point
        WildLootRollCharDB.x = Finite(x, defaults.x)
        WildLootRollCharDB.y = Finite(y, defaults.y)
    end
end

SavePopupPosition = function()
    local db = WildLootRollCharDB
    -- StartMoving/StopMovingOrSizing may change the anchor point. Persist
    -- the actual UIParent-relative anchor directly; do not depend on a
    -- potentially stale or not-yet-resolved GetCenter after a drag.
    local point, relative, relativePoint, x, y = popupAnchor:GetPoint(1)
    if validPoints[point] and validPoints[relativePoint] and (relative == UIParent or relative == nil)
        and Finite(x, nil) and Finite(y, nil) then
        db.popupPoint, db.popupRelativePoint = point, relativePoint
        db.popupX, db.popupY = x, y
    else
        local cx, cy = popupAnchor:GetCenter()
        local ux, uy = UIParent:GetCenter()
        if not cx or not cy or not ux or not uy then return end
        db.popupPoint, db.popupRelativePoint = "CENTER", "CENTER"
        db.popupX, db.popupY = cx - ux, cy - uy
    end
    db.popupCustom = true
end

-- One lifecycle for the mover, the cosmetic preview and the Edit Mode outline.
local editDragMover
BeginEditDrag = function(mover)
    if not editModeActive or (InCombatLockdown and InCombatLockdown()) then return end
    if editDragMover == mover then return end
    if editDragMover then EndEditDrag(editDragMover) end
    editDragMover = mover
    if mover.SetClampedToScreen then mover:SetClampedToScreen(true) end
    mover:StartMoving()
end
EndEditDrag = function(mover)
    if editDragMover ~= mover then return end
    editDragMover = nil
    mover:StopMovingOrSizing()
    if mover == anchor then
        SaveRollPosition(); PositionAnchor(); PositionLootFrames(); PositionGamepadLoot()
    else
        SavePopupPosition(); PositionPopupAnchor(); PositionLootWonAlerts()
    end
end

-- Respect only active, configured EllesmereUI owners, not mere installation.
local function EUIReplacesRolls()
    local module = EllesmereUI and EllesmereUI._LootRolls
    if module and type(module.InUse) == "function" then
        local ok, active = pcall(module.InUse)
        return ok and active == true
    end
    return false
end
local function EUIOwnsLootPosition(name)
    local db = EllesmereUIDB
    return EllesmereUI and type(db) == "table" and db.shifterLootUnlock
        and type(db.shifterLootPositions) == "table"
        and type(db.shifterLootPositions[name]) == "table" or false
end
local function EUIOwnsKeyboardRolls()
    return EUIReplacesRolls() or EUIOwnsLootPosition("GroupLootContainer")
end

-- Keep loot windows in stable slots even if Blizzard recycles its native frames.
local positioning = false
local rollSlots = {}
local anonymousSlots = {}
local nativeScales = setmetatable({}, {__mode = "k"})
local function GetLootFrame(i)
    return _G["GroupLootFrame" .. i]
end
local function CanPositionLootFrame(frame)
    if not frame or not frame.ClearAllPoints or not frame.SetPoint then return false end
    if type(InCombatLockdown) == "function" and InCombatLockdown()
        and frame.IsProtected and frame:IsProtected() then return false end
    return true
end
-- Only explicit appearance settings alter real native rolls. Remember each
-- property separately, so a reset or ownership change restores just our changes.
-- Do not touch the received-item toast, container, buffs, or other UI elements.
local RollAppearance = {original = setmetatable({}, {__mode = "k"})}
do
    local raisedStrata = "FULLSCREEN_DIALOG" -- leaves TOOLTIP above loot
    local strataOrder = {BACKGROUND=1, LOW=2, MEDIUM=3, HIGH=4, DIALOG=5,
        FULLSCREEN=6, FULLSCREEN_DIALOG=7, TOOLTIP=8}
    local function SameValue(a, b)
        if type(a) == "number" and type(b) == "number" then return math.abs(a-b) < 0.0001 end
        return a == b
    end
    local function SetProperty(frame, state, key, getter, setter, enabled, wanted)
        if type(frame[getter]) ~= "function" or type(frame[setter]) ~= "function" then return end
        local current = frame[getter](frame)
        if current == nil then return end
        local record = state[key]
        if not enabled then
            -- Do not overwrite a newer value supplied by Blizzard or another addon.
            if record and SameValue(current, record.applied) and not SameValue(current, record.original) then
                frame[setter](frame, record.original)
            end
            state[key] = nil
            return
        end
        local original = record and SameValue(current, record.applied) and record.original or current
        local target = wanted(original)
        if not SameValue(current, target) then frame[setter](frame, target) end
        if record then
            record.original, record.applied = original, target
        else
            state[key] = {original = original, applied = target}
        end
    end
    function RollAppearance.Apply(frame, enabled)
        if not frame or (InCombat() and frame.IsProtected and frame:IsProtected()) then return end
        local db = WildLootRollCharDB
        if not db then return end
        enabled = enabled and db.enabled ~= false
        local opacityEnabled = enabled and db.opacity < 100
        local topEnabled = enabled and db.alwaysOnTop
        local state = RollAppearance.original[frame]
        if not state then
            if not opacityEnabled and not topEnabled then return end
            state = {}
            RollAppearance.original[frame] = state
        end
        SetProperty(frame, state, "alpha", "GetAlpha", "SetAlpha", opacityEnabled, function(original)
            return Clamp(original, 0, 1, 1) * db.opacity / 100
        end)
        SetProperty(frame, state, "strata", "GetFrameStrata", "SetFrameStrata", topEnabled, function(original)
            -- Never lower an already higher-priority frame.
            if (strataOrder[original] or 0) >= strataOrder[raisedStrata] then return original end
            return raisedStrata
        end)
        if not next(state) then RollAppearance.original[frame] = nil end
    end
    function RollAppearance.Refresh()
        local db = WildLootRollCharDB
        if not db then return end
        local enabled = db.enabled ~= false
        if enabled and db.opacity == 100 and not db.alwaysOnTop and not next(RollAppearance.original) then return end
        local active = {}
        local gamepad = InputUtil and type(InputUtil.IsGamepadUIEnabled) == "function"
            and InputUtil.IsGamepadUIEnabled() == true
        -- Shifter owns positioning only; its native frames may still use our
        -- appearance settings. A replacement Loot Rolls module stays untouched.
        if enabled then
            if not gamepad and not EUIReplacesRolls() then
                for i = 1, MAX_LOOT_FRAMES do
                    local frame = GetLootFrame(i)
                    if frame and frame.IsShown and frame:IsShown() then
                        active[frame] = true
                        SafeCall("roll display", RollAppearance.Apply, frame, true)
                    end
                end
            elseif gamepad then
                local frame = _G.GamepadGroupLootRollFrame
                if frame and frame.IsShown and frame:IsShown() then
                    active[frame] = true
                    SafeCall("controller display", RollAppearance.Apply, frame, true)
                end
            end
        end
        -- Release hidden/recycled frames and restore any previous native owner.
        for frame in pairs(RollAppearance.original) do
            if not active[frame] then SafeCall("restore roll display", RollAppearance.Apply, frame, false) end
        end
    end
end

local function CurrentRollKey(frame)
    if frame.rollID ~= nil then return "roll:" .. tostring(frame.rollID) end
    return frame
end
local function PositionLootFramesImpl()
    if not WildLootRollCharDB or WildLootRollCharDB.enabled == false then return end
    if EUIOwnsKeyboardRolls() then
        -- Hand back only frames we previously moved; never change EUI settings.
        local restore = false
        if not (InCombatLockdown and InCombatLockdown()) then
            for i = 1, MAX_LOOT_FRAMES do
                local frame = GetLootFrame(i)
                if frame and CanPositionLootFrame(frame) then
                    local _, relative = frame:GetPoint(1)
                    if relative == anchor and frame:IsShown() then restore = true end
                    if nativeScales[frame] then
                        if frame.SetScale then frame:SetScale(nativeScales[frame]) end
                        nativeScales[frame] = nil
                    end
                end
            end
            if restore and GroupLootContainer and type(GroupLootContainer_Update) == "function" then
                GroupLootContainer_Update(GroupLootContainer)
            end
        end
        return
    end
    local visible, active = {}, {}
    for i = 1, MAX_LOOT_FRAMES do
        local frame = GetLootFrame(i)
        if frame and frame.IsShown and frame:IsShown() then
            local key = CurrentRollKey(frame)
            visible[#visible + 1] = {frame = frame, key = key}
            active[key] = true
            -- Keep a temporary frame slot alive until its new roll ID can
            -- inherit it; otherwise it gets purged before the transfer.
            if type(key) == "string" and anonymousSlots[frame] and not rollSlots[key] then
                active[frame] = true
            end
        end
    end
    for key in pairs(rollSlots) do if not active[key] then rollSlots[key] = nil end end
    for key in pairs(anonymousSlots) do if not active[key] then anonymousSlots[key] = nil end end
    local occupied = {}
    for _, slot in pairs(rollSlots) do occupied[slot] = true end
    for _, slot in pairs(anonymousSlots) do occupied[slot] = true end
    for _, item in ipairs(visible) do
        local key = item.key
        local slots = type(key) == "string" and rollSlots or anonymousSlots
        if not slots[key] then
            local temporary = anonymousSlots[item.frame]
            if temporary and not occupied[temporary] then
                slots[key] = temporary
                anonymousSlots[item.frame] = nil
                occupied[temporary] = true
            elseif temporary and type(key) == "string" then
                -- Transfer the slot from an anonymous frame to its new rollID.
                slots[key] = temporary
                anonymousSlots[item.frame] = nil
                occupied[temporary] = true
            else
                for slot = 1, MAX_LOOT_FRAMES do
                    if not occupied[slot] then
                        slots[key], occupied[slot] = slot, true
                        break
                    end
                end
            end
        end
    end
    local scale = WildLootRollCharDB.scale or 1
    local spacing = WildLootRollCharDB.spacing or 4
    local direction = WildLootRollCharDB.stackUpwards and 1 or -1
    for _, item in ipairs(visible) do
        local frame, key = item.frame, item.key
        local slot = type(key) == "string" and rollSlots[key] or anonymousSlots[key]
        if slot and CanPositionLootFrame(frame) then
            if frame.SetScale and frame:GetScale() ~= scale then
                if not nativeScales[frame] then nativeScales[frame] = frame:GetScale() end
                frame:SetScale(scale)
            end
            local frameHeight = frame.GetHeight and frame:GetHeight() or 67
            if not frameHeight or frameHeight <= 0 then frameHeight = 67 end
            local x, y = 0, direction * (slot - 1) * (frameHeight * scale + spacing)
            local point, relative, relativePoint, oldX, oldY = frame:GetPoint(1)
            if point ~= "TOPLEFT" or relative ~= anchor or relativePoint ~= "TOPLEFT"
                or oldX ~= x or oldY ~= y then
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", anchor, "TOPLEFT", x, y)
            end
        end
    end
end
PositionLootFrames = function()
    if positioning or not WildLootRollCharDB or WildLootRollCharDB.enabled == false or not editModeReady then return end
    positioning = true
    local ok, err = pcall(PositionLootFramesImpl)
    positioning = false
    if not ok then ReportFailure("roll positioning", err) end
    SafeCall("roll appearance refresh", RollAppearance.Refresh)
end

-- Forever uses a separate native, scrollable loot roll window in Gamepad UI.
-- The keyboard's GroupLootFrame1..N are not displayed in that mode.
-- Both UI paths share the existing Edit Mode loot position and roll scale.
-- Never replace the controller's native window/buttons or its input handlers.
local gamepadPositioning = false
local gamepadFrameHooked = nil
local function IsGamepadLootMode()
    return InputUtil and type(InputUtil.IsGamepadUIEnabled) == "function"
        and InputUtil.IsGamepadUIEnabled() == true
end

local function PositionGamepadLootImpl()
    if not IsGamepadLootMode() or not WildLootRollCharDB or WildLootRollCharDB.enabled == false then return end
    local frame = _G.GamepadGroupLootRollFrame
    if not frame or not frame.ClearAllPoints or not frame.SetPoint then return end
    if type(InCombatLockdown) == "function" and InCombatLockdown()
        and frame.IsProtected and frame:IsProtected() then return end

    -- Check the current anchor so polling does not continuously disturb
    -- Blizzard's scroll list or its controller focus/selection state.
    local point, relative, relativePoint, x, y = frame:GetPoint(1)
    local scale = WildLootRollCharDB.scale or 1
    local atTarget = point == "TOPLEFT" and relative == anchor
        and relativePoint == "TOPLEFT" and x == 0 and y == 0
    if atTarget and (not frame.GetScale or frame:GetScale() == scale) then return end

    if frame.SetScale then frame:SetScale(scale) end
    if not atTarget then
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, 0)
    end
end
PositionGamepadLoot = function()
    if gamepadPositioning or not WildLootRollCharDB or WildLootRollCharDB.enabled == false or not editModeReady then return end
    gamepadPositioning = true
    local ok, err = pcall(PositionGamepadLootImpl)
    gamepadPositioning = false
    if not ok then ReportFailure("gamepad positioning", err) end
end

-- Standalone cosmetic preview for controller players. This must never
-- show the real GamepadGroupLootRollFrame: it owns live roll state and focus.
-- Toggle with /wildrolls testpad, independently of Edit Mode. The preview is
-- deliberately not clickable and cannot submit Need/Greed/Pass rolls.
local gamepadTestPreview
local RegisterGamepadTestSurface
local QueueRefresh, RefreshAltInput
local function EnsureGamepadTestPreview()
    if gamepadTestPreview then return gamepadTestPreview end
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(305, 104)
    frame:SetFrameStrata("DIALOG")
    frame:SetScale(1)
    frame:EnableMouse(false)
    frame:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, 0)
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(frame)
    bg:SetColorTexture(0.055, 0.065, 0.08, 0.94)
    local border = frame:CreateTexture(nil, "BORDER")
    border:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    border:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
    border:SetHeight(2)
    border:SetColorTexture(0.7, 0.55, 0.24, 1)
    CosmeticText(frame, "Controller Loot Roll - TEST", "GameFontNormal", 270, 17,
        "TOPLEFT", frame, "TOPLEFT", 9, -7)
    SkinTexture(frame, "ARTWORK", "Interface\\Icons\\INV_Chest_Chain_05", 34, 34,
        "TOPLEFT", frame, "TOPLEFT", 11, -34)
    CosmeticText(frame, "Example item (visual preview)", "GameFontHighlightSmall", 235, 16,
        "TOPLEFT", frame, "TOPLEFT", 53, -35)
    frame.sampleVotes = CosmeticText(frame, "Need 2     Greed 4     Pass", "GameFontNormalSmall", 240, 18,
        "TOPLEFT", frame, "TOPLEFT", 53, -57)
    CosmeticText(frame, "No real roll or controller input", "GameFontDisableSmall", 275, 16,
        "BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 6)
    frame:Hide()
    gamepadTestPreview = frame
    return frame
end

local function UpdateGamepadTestPreview()
    if not gamepadTestPreview or not gamepadTestPreview:IsShown() then return end
    gamepadTestPreview:SetScale(WildLootRollCharDB.scale or 1)
    gamepadTestPreview:SetAlpha(WildLootRollCharDB.opacity / 100)
    gamepadTestPreview:SetFrameStrata(WildLootRollCharDB.alwaysOnTop and "FULLSCREEN_DIALOG" or "DIALOG")
    gamepadTestPreview.sampleVotes:SetText(WildLootRollCharDB.showVoteCounts and "Need 2     Greed 4     Pass" or "Need     Greed     Pass")
    -- Read the same saved Edit Mode anchor used by the real controller window.
    -- No repositioning of live Blizzard frames is performed by this preview.
    local point, relative, relpoint, x, y = gamepadTestPreview:GetPoint(1)
    if point ~= "TOPLEFT" or relative ~= anchor or relpoint ~= "TOPLEFT" or x ~= 0 or y ~= 0 then
        gamepadTestPreview:ClearAllPoints()
        gamepadTestPreview:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, 0)
    end
end

local function ToggleGamepadTestPreview()
    local frame = EnsureGamepadTestPreview()
    if frame:IsShown() then
        frame:Hide()
        if RefreshAltInput then RefreshAltInput() end
        Print("controller preview hidden. /wildrolls testpad to show it again.")
        return
    end
    if editModeActive then
        Print("close Edit Mode before using /wildrolls testpad.")
        return
    end
    UpdateGamepadTestPreview()
    frame:Show()
    UpdateGamepadTestPreview()
    if RegisterGamepadTestSurface then RegisterGamepadTestSurface(frame) end
    if RefreshAltInput then RefreshAltInput() end
    Print("controller visual test shown at the Loot Roll Edit Mode position. /wildrolls testpad hides it.")
    if not IsGamepadLootMode() then
        Print("Gamepad UI is currently disabled. Enable it for a real controller-mode check.")
    end
    Print("This is a visual preview only; verify an actual group loot roll to confirm native Gamepad placement.")
end

local function HookGamepadLoot()
    local frame = _G.GamepadGroupLootRollFrame
    if not frame or frame == gamepadFrameHooked then return end
    gamepadFrameHooked = frame
    if frame.HookScript then
        frame:HookScript("OnShow", function() QueueRefresh(true, true, false); RefreshAltInput() end)
        frame:HookScript("OnHide", function() QueueRefresh(true, true, false); RefreshAltInput() end)
    end
    if type(hooksecurefunc) == "function" and frame.SetPoint then
        hooksecurefunc(frame, "SetPoint", function()
            if not gamepadPositioning then QueueRefresh(true, false, false) end
        end)
    end
    if type(hooksecurefunc) == "function" and type(frame.DoFullRefresh) == "function" then
        hooksecurefunc(frame, "DoFullRefresh", function() QueueRefresh(true, true, false) end)
    end
    PositionGamepadLoot()
end

-- The 1.2.6 bug: moving only named LootWonAlertFrame instances misses
-- Forever's AlertFrame / newer alert-system host. Handle the host as well,
-- without creating, hiding, replacing or reskinning a genuine alert.
local popupPositioning = false
local hostPositioning = false
local savedHostPoint, savedHostFrame = nil, nil
local hostHookInstalled = false
local function CanMove(frame)
    if not frame or not frame.ClearAllPoints or not frame.SetPoint then return false end
    if type(InCombatLockdown) == "function" and InCombatLockdown()
       and frame.IsProtected and frame:IsProtected() then return false end
    return true
end

local function PositionAlertHost()
    if hostPositioning or not WildLootRollCharDB.enabled or not WildLootRollCharDB.popupCustom or EUIOwnsLootPosition("AlertFrame") then return end
    local host = AlertFrame
    if type(InCombatLockdown) == "function" and InCombatLockdown() then return end
    if not CanMove(host) then return end
    if savedHostFrame ~= host then savedHostPoint, savedHostFrame = nil, nil end
    if not savedHostPoint then
        local points = {}
        for i = 1, (host.GetNumPoints and host:GetNumPoints() or 1) do
            local point, relativeTo, relativePoint, x, y = host:GetPoint(i)
            if point then points[#points+1] = {point, relativeTo, relativePoint, x, y} end
        end
        if #points == 0 then return end -- never move a host we cannot restore
        savedHostPoint, savedHostFrame = points, host
    end
    local point, relativeTo, relativePoint, x, y = host:GetPoint(1)
    if point == "CENTER" and relativeTo == popupAnchor and relativePoint == "CENTER" and x == 0 and y == 0 then return end
    hostPositioning = true
    local ok, err = pcall(function()
        host:ClearAllPoints()
        host:SetPoint("CENTER", popupAnchor, "CENTER", 0, 0)
    end)
    hostPositioning = false
    if not ok then ReportFailure("alert positioning", err) end
end

local function GetLootWonFrames()
    local frames, seen = {}, {}
    local function Add(frame)
        if frame and frame.IsShown and not seen[frame] then
            frames[#frames+1] = frame
            seen[frame] = true
        end
    end
    if type(LOOT_WON_ALERT_FRAMES) == "table" then
        for _, frame in ipairs(LOOT_WON_ALERT_FRAMES) do Add(frame) end
    end
    for i = 1, 10 do Add(_G["LootWonAlertFrame" .. i]) end
    return frames
end

local function RestoreAlertHost()
    if not savedHostPoint or hostPositioning or InCombat() then return end
    local host = AlertFrame
    if host ~= savedHostFrame or EUIOwnsLootPosition("AlertFrame") then
        savedHostPoint, savedHostFrame = nil, nil
        return
    end
    if not CanMove(host) then return end
    local _, relative = host:GetPoint(1)
    if relative ~= popupAnchor and (not host.GetNumPoints or host:GetNumPoints() > 0) then
        savedHostPoint, savedHostFrame = nil, nil
        return -- Blizzard or another owner already restored the host
    end
    hostPositioning = true
    local ok, err = pcall(function()
        host:ClearAllPoints()
        for _, point in ipairs(savedHostPoint) do
            host:SetPoint(point[1], point[2], point[3], point[4], point[5])
        end
    end)
    hostPositioning = false
    if ok then savedHostPoint, savedHostFrame = nil, nil
    else ReportFailure("alert restoration", err) end
end
PositionLootWonAlerts = function()
    if not WildLootRollCharDB.enabled or not WildLootRollCharDB.popupCustom or EUIOwnsLootPosition("AlertFrame") then
        RestoreAlertHost()
        return
    end
    -- AlertFrame manages the alert stack. Moving each child individually
    -- fights Blizzard's anchor updates and may move alerts off-screen.
    -- Leave every LootWonAlertFrame under Blizzard control.
    PositionAlertHost()
end

-- Forever 1.60.1 uses the encounter-based C_LootHistory API rather than
-- the obsolete C_LootHistory.GetItem/GetPlayerInfo pair. Match the native
-- roll's item link to an active history drop. Never fabricate a vote count.
local voteLabels = {}
local rollHistoryKeys = {}
local votes = {}

local function GetItemIdentity(link)
    if type(link) ~= "string" then return nil end
    -- Item links can differ in formatting while referring to the same item.
    return link:match("|Hitem:(%d+)") or link:match("^item:(%d+)")
end

local function GetVoteButtons(frame)
    if not frame then return end
    local container = frame.LootButtonContainer
    local frameName = frame.GetName and frame:GetName() or nil
    local need = (container and container.NeedButton) or frame.NeedButton
        or (frameName and _G[frameName .. "NeedButton"])
    local greed = (container and container.GreedButton) or frame.GreedButton
        or (frameName and _G[frameName .. "GreedButton"])
    return need, greed
end

local function IsOpenDrop(drop)
    return type(drop) == "table" and not drop.winner and not drop.allPassed
        and type(drop.rollInfos) == "table"
end

local function CountDropVotes(drop)
    if not IsOpenDrop(drop) then return nil end
    local need, greed = 0, 0
    for _, player in ipairs(drop.rollInfos) do
        local state = type(player) == "table" and player.state or nil
        -- Forever: NeedMainSpec=0, NeedOffSpec=1, Greed=3.
        if state == 0 or state == 1 then
            need = need + 1
        elseif state == 3 then
            greed = greed + 1
        end
    end
    return {need = need, greed = greed}
end

local function GetGamepadCards()
    local frame = _G.GamepadGroupLootRollFrame
    if not IsGamepadLootMode() or not frame or not frame:IsShown() or not frame.ScrollBox then return {} end
    local box, cards = frame.ScrollBox, {}
    if type(box.GetFrames) == "function" then
        local frames = box:GetFrames()
        if type(frames) == "table" then
            for _, card in pairs(frames) do
                if card and card.IsShown and card:IsShown() and card.rollID then cards[#cards + 1] = card end
            end
        end
    elseif type(box.ForEachFrame) == "function" then
        box:ForEachFrame(function(card)
            if card and card.IsShown and card:IsShown() and card.rollID then cards[#cards + 1] = card end
        end)
    end
    return cards
end

local WakeCountdown
-- Cosmetic countdown only: the native roll clock remains authoritative.
-- Never change the native timer value, native scripts, input or loot actions.
do
    local overlays = setmetatable({}, {__mode = "k"})
    local previewStarts = setmetatable({}, {__mode = "k"})
    local driver = CreateFrame("Frame")
    local elapsed = 0

    local function FindBar(frame)
        local name = frame.GetName and frame:GetName()
        local candidates = {frame.Timer, frame.timer, frame.RollTimer, frame.TimerBar,
            name and _G[name .. "Timer"]}
        for i = 1, 5 do
            local bar = candidates[i]
            if (type(bar) == "table" or type(bar) == "userdata") and bar.GetStatusBarTexture
                and bar.CreateFontString and bar.IsVisible and bar:IsVisible() then
                return bar
            end
        end
    end

    local function Hide(bar)
        local o = overlays[bar]
        if o then o.label:Hide(); o.tint:Hide() end
    end

    local function Draw(bar, seconds, now)
        local o = overlays[bar]
        if not o then
            local label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall", 7)
            label:SetPoint("CENTER", bar, "CENTER", 0, 0)
            local font = label:GetFont()
            if font then label:SetFont(font, 10, "OUTLINE") end
            label:SetShadowColor(0, 0, 0, 1)
            label:SetShadowOffset(1, -1)
            local tint = bar:CreateTexture(nil, "ARTWORK", nil, 7)
            tint:SetColorTexture(0.9, 0.06, 0.06, 0.85)
            tint:Hide()
            o = {label = label, tint = tint}
            overlays[bar] = o
        end
        local rounded = math.ceil(seconds)
        if o.seconds ~= rounded then
            o.label:SetText(rounded .. "s")
            o.seconds = rounded
        end
        local urgent = seconds <= 5
        if urgent then
            o.label:SetTextColor(1, 0.34, 0.34, 1)
            local fill = bar:GetStatusBarTexture()
            if fill then
                if o.fill ~= fill then
                    o.tint:ClearAllPoints()
                    o.tint:SetAllPoints(fill)
                    o.fill = fill
                end
                o.tint:Show()
            else o.tint:Hide() end
        else
            o.label:SetTextColor(1, 1, 1, 1)
            o.tint:Hide()
        end
        local pulse = seconds <= 3 and (0.78 + 0.22 * math.cos(now * 10)) or 1
        o.label:SetAlpha(pulse)
        o.tint:SetAlpha(pulse)
        o.label:Show()
    end

    local function Tick(now)
        local seen = {}
        if not Enabled() then
            for bar in pairs(overlays) do Hide(bar) end
            return false
        end
        local enabled = WildLootRollCharDB.showRollCountdown
        local function Live(frame)
            if not frame or not frame.IsVisible or not frame:IsVisible() or not frame.rollID then return end
            local bar = FindBar(frame)
            if not bar then return end
            if type(GetLootRollTimeLeft) ~= "function" then return end
            local ok, ms = pcall(GetLootRollTimeLeft, frame.rollID)
            if not ok or type(ms) ~= "number" or ms ~= ms or ms <= 0 or ms == math.huge then return end
            seen[bar] = true
            Draw(bar, ms / 1000, now)
        end
        if enabled then
            if IsGamepadLootMode() then
                for _, card in ipairs(GetGamepadCards()) do Live(card) end
            elseif not EUIReplacesRolls() then
                for i = 1, MAX_LOOT_FRAMES do Live(GetLootFrame(i)) end
            end
        end
        -- Repeating 15-second, visual-only Edit Mode preview; no real roll.
        for i, preview in ipairs(rollPreviews) do
            local bar = preview.countdownPreviewBar
            if bar then
                if enabled and editModeActive and preview:IsVisible() then
                    if not previewStarts[preview] then previewStarts[preview] = now - ((i - 1) * 5 % 15) end
                    local left = 15 - ((now - previewStarts[preview]) % 15)
                    bar:SetValue(left / 15 * 100)
                    seen[bar] = true
                    Draw(bar, left, now)
                elseif previewStarts[preview] then
                    previewStarts[preview] = nil
                    bar:SetValue(70)
                end
            end
        end
        for bar in pairs(overlays) do if not seen[bar] then Hide(bar) end end
        return next(seen) ~= nil
    end

    local active, wake = false, false
    -- Native refresh events wake the idle scanner on the next frame.
    -- Keep a slow fallback for late-created or recycled native frames.
    WakeCountdown = function()
        if not active then wake = true end
    end
    driver:SetScript("OnUpdate", function(_, dt)
        if not editModeReady or not Enabled() then return end
        elapsed = elapsed + dt
        local interval = active and 0.08 or (editModeActive and 0.25 or 1)
        if not wake and elapsed < interval then return end
        elapsed, wake = 0, false
        local ok, result = pcall(Tick, GetTime())
        active = ok and result or false
        if not ok then ReportFailure("countdown", result) end
    end)
end

local function ReadVoteHistory()
    local history = C_LootHistory
    votes = {}
    if not WildLootRollCharDB.showVoteCounts then return end
    if type(history) ~= "table" or type(history.GetAllEncounterInfos) ~= "function"
        or type(history.GetSortedDropsForEncounter) ~= "function" then return end
    if type(GetLootRollItemLink) ~= "function" then return end

    -- Build the list of visible rolls. Never assign one encounter drop to
    -- two simultaneously displayed rolls of the same item.
    local active, seen = {}, {}
    local function AddRoll(rollID)
        if not rollID or seen[rollID] then return end
        local good, link = pcall(GetLootRollItemLink, rollID)
        local itemID = good and GetItemIdentity(link)
        if itemID then
            seen[rollID] = true
            active[#active + 1] = {rollID = rollID, link = link, itemID = itemID}
        end
    end
    if IsGamepadLootMode() then
        local pad = _G.GamepadGroupLootRollFrame
        if pad and pad:IsShown() then
            for _, data in ipairs(pad.waitingRolls or {}) do AddRoll(data.rollID) end
            for _, card in ipairs(GetGamepadCards()) do AddRoll(card.rollID) end
        end
    elseif not EUIReplacesRolls() then
        for i = 1, MAX_LOOT_FRAMES do
            local frame = GetLootFrame(i)
            if frame and frame.IsShown and frame:IsShown() then AddRoll(frame.rollID) end
        end
    end
    local activeIDs = {}
    for _, roll in ipairs(active) do activeIDs[roll.rollID] = true end
    for id in pairs(rollHistoryKeys) do if not activeIDs[id] then rollHistoryKeys[id] = nil end end
    if #active == 0 then return end
    local ok, encounters = pcall(history.GetAllEncounterInfos)
    if not ok or type(encounters) ~= "table" then return end

    local drops = {}
    for idx = 1, math.min(#encounters, 25) do
        local encounter = encounters[idx]
        if type(encounter) == "table" and type(encounter.encounterID) == "number" then
            local success, list = pcall(history.GetSortedDropsForEncounter, encounter.encounterID)
            if success and type(list) == "table" then
                for _, drop in ipairs(list) do
                    if IsOpenDrop(drop) and drop.lootListKey ~= nil then
                        local itemID = GetItemIdentity(drop.itemHyperlink)
                        if itemID then
                            drops[#drops + 1] = {
                                historyKey = tostring(encounter.encounterID) .. ":" .. tostring(drop.lootListKey),
                                itemID = itemID, link = drop.itemHyperlink,
                                startTime = Finite(drop.startTime, 0), data = drop}
                        end
                    end
                end
            end
        end
    end

    local claimed = {}
    local function Assign(roll, candidate)
        if not candidate then return false end
        local key = candidate.historyKey
        if claimed[key] then return false end
        local result = CountDropVotes(candidate.data)
        if not result then return false end
        claimed[key] = true
        rollHistoryKeys[roll.rollID] = key
        votes[roll.rollID] = result
        return true
    end
    -- Prefer cached mapping. A historic identical item must not steal a roll
    -- from a newer drop while both records remain in Blizzard's loot history.
    for _, roll in ipairs(active) do
        local cached = rollHistoryKeys[roll.rollID]
        if cached then
            for _, drop in ipairs(drops) do
                local key = drop.historyKey
                if key == cached and drop.itemID == roll.itemID then
                    Assign(roll, drop)
                    break
                end
            end
        end
    end
    for _, roll in ipairs(active) do
        if not votes[roll.rollID] then
            local best, exactCount, itemCount = nil, 0, 0
            for _, drop in ipairs(drops) do
                local key = drop.historyKey
                if not claimed[key] and drop.itemID == roll.itemID then
                    itemCount = itemCount + 1
                    if drop.link == roll.link then exactCount = exactCount + 1 end
                    if not best or (drop.link == roll.link and best.link ~= roll.link)
                        or ((drop.link == roll.link) == (best.link == roll.link)
                            and drop.startTime > best.startTime) then
                        best = drop
                    end
                end
            end
            -- No reliable correlation for identical links without a cached key.
            -- Hide the counter instead of displaying another player's roll.
            local competing = 0
            for _, other in ipairs(active) do
                if not votes[other.rollID] and other.itemID == roll.itemID
                    and (exactCount == 0 or other.link == roll.link) then competing = competing + 1 end
            end
            if competing == 1 and (exactCount == 1 or (exactCount == 0 and itemCount == 1)) then
                Assign(roll, best)
            end
        end
    end
end

local function EnsureVoteLabel(button)
    if not button then return nil end
    if not button.__WildRollsVoteLabel then
        local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        -- Overlay the outer right edge, without covering the actual button.
        label:SetPoint("LEFT", button, "RIGHT", 1, 0)
        if label.SetJustifyH then label:SetJustifyH("LEFT") end
        if label.SetTextColor then label:SetTextColor(1, 0.84, 0.35, 1) end
        button.__WildRollsVoteLabel = label
    end
    return button.__WildRollsVoteLabel
end

local function HideVoteLabelSet(labels)
    if not labels then return end
    if labels.need then labels.need:Hide() end
    if labels.greed then labels.greed:Hide() end
end

local gamepadVoteLabels = setmetatable({}, {__mode = "k"})
local function UpdateVoteLabels()
    local function Update(frame, labels, allowed)
        local count = allowed and WildLootRollCharDB.showVoteCounts and frame and frame.rollID and votes[frame.rollID]
        local needButton, greedButton = GetVoteButtons(frame)
        if count and needButton and greedButton then
            labels = labels or {}
            local need, greed = EnsureVoteLabel(needButton), EnsureVoteLabel(greedButton)
            if labels.need ~= need or labels.greed ~= greed then HideVoteLabelSet(labels) end
            labels.need, labels.greed = need, greed
            if need then need:SetText(tostring(count.need)); need:Show() end
            if greed then greed:SetText(tostring(count.greed)); greed:Show() end
        else
            HideVoteLabelSet(labels)
        end
        return labels
    end
    local padMode = IsGamepadLootMode()
    for i = 1, MAX_LOOT_FRAMES do
        local frame = GetLootFrame(i)
        voteLabels[i] = Update(frame, voteLabels[i], not padMode and not EUIReplacesRolls()
            and frame and frame.IsShown and frame:IsShown())
    end
    local visible = {}
    if padMode then
        for _, card in ipairs(GetGamepadCards()) do
            visible[card] = true
            gamepadVoteLabels[card] = Update(card, gamepadVoteLabels[card], true)
        end
    end
    for card, labels in pairs(gamepadVoteLabels) do
        if not visible[card] then HideVoteLabelSet(labels) end
    end
end

local function PositionAll()
    PositionLootFrames()
    PositionGamepadLoot()
    PositionLootWonAlerts()
end

anchor:SetScript("OnMouseDown", function(_, button)
    if editModeActive and button == "LeftButton" and SelectEditFrame then SelectEditFrame("roll") end
end)
popupAnchor:SetScript("OnMouseDown", function(_, button)
    if editModeActive and button == "LeftButton" and SelectEditFrame then SelectEditFrame("received") end
end)

anchor:SetScript("OnDragStart", function(self) BeginEditDrag(self) end)
anchor:SetScript("OnDragStop", function(self) EndEditDrag(self) end)
popupAnchor:SetScript("OnDragStart", function(self) BeginEditDrag(self) end)
popupAnchor:SetScript("OnDragStop", function(self) EndEditDrag(self) end)

-- Alt+drag uses a temporary mouse surface. Never leave an invisible
-- mouse catcher active after Alt release, even if a modifier event is lost.
local altDragging = false
local dragCursorX, dragCursorY = nil, nil
local dragStartX, dragStartY = nil, nil
local dragPoint, dragRelativePoint = nil, nil
local dragDriver = CreateFrame("Frame")
local altDragSurfaces = {}
local MouseGuard = {driver = CreateFrame("Frame"), elapsed = 0}

function MouseGuard.Visible(frame)
    if not frame or not frame.IsShown or not frame:IsShown() then return false end
    if frame.IsVisible and not frame:IsVisible() then return false end
    if frame.GetEffectiveAlpha and frame:GetEffectiveAlpha() <= 0 then return false end
    return true
end

function MouseGuard.Disable(surface)
    -- Separate calls so a failed mouse update cannot prevent hiding.
    pcall(surface.EnableMouse, surface, false)
    pcall(surface.Hide, surface)
end

local function StopAltDragging()
    if not altDragging then return end
    local target = MouseGuard.target
    altDragging = false
    MouseGuard.target, MouseGuard.owner = nil, nil
    dragDriver:SetScript("OnUpdate", nil)
    dragCursorX, dragCursorY = nil, nil
    -- The diagnostic sample is entirely isolated from saved loot positions.
    if target ~= anchor then return end
    SafeCall("save drag", SaveRollPosition)
    if not InCombat() then
        SafeCall("roll anchor", PositionAnchor)
        PositionLootFrames()
        PositionGamepadLoot()
    end
end

local function CanAltMove()
    if not WildLootRollCharDB or WildLootRollCharDB.enabled == false then return false end
    if editModeActive then return false end
    if type(InCombatLockdown) == "function" and InCombatLockdown() then
        return false
    end
    return type(GetCursorPosition) == "function"
        and type(IsAltKeyDown) == "function"
        and type(IsMouseButtonDown) == "function"
end

local UpdateAltDrag
local function StartAltDragging(cursorX, cursorY, owner)
    if not CanAltMove() or not IsAltKeyDown() or altDragging or not MouseGuard.Visible(owner) then return end
    local target = owner == MouseGuard.testFrame and owner or anchor
    local point, _, relativePoint, x, y = target:GetPoint(1)
    if not point then return end
    MouseGuard.target, MouseGuard.owner = target, owner
    dragPoint, dragRelativePoint = point, relativePoint or point
    dragStartX, dragStartY = Finite(x, 0), Finite(y, 0)
    dragCursorX, dragCursorY = cursorX, cursorY
    altDragging = true
    dragDriver:SetScript("OnUpdate", function()
        if not SafeCall("Alt drag", UpdateAltDrag) then
            for _, surface in pairs(altDragSurfaces) do MouseGuard.Disable(surface) end
            StopAltDragging()
        end
    end)
end

UpdateAltDrag = function()
    if not altDragging then return end
    if not CanAltMove() or not IsAltKeyDown() or not MouseGuard.Visible(MouseGuard.owner) then
        RefreshAltInput()
        return
    end
    if not IsMouseButtonDown("LeftButton") then
        StopAltDragging()
        return
    end
    local rawX, rawY = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    if not scale or scale == 0 then scale = 1 end
    local x = dragStartX + rawX / scale - dragCursorX
    local y = dragStartY + rawY / scale - dragCursorY
    local target = MouseGuard.target
    local _, _, _, oldX, oldY = target:GetPoint(1)
    if x ~= oldX or y ~= oldY then
        target:ClearAllPoints()
        target:SetPoint(dragPoint, UIParent, dragRelativePoint, x, y)
    end
end

-- The guard is idle unless a capture surface was armed. In particular,
-- it covers a missed MODIFIER_STATE_CHANGED even before a drag starts.
function MouseGuard.Wake()
    if MouseGuard.watching then return end
    MouseGuard.watching = true
    MouseGuard.elapsed = 0
    MouseGuard.driver:SetScript("OnUpdate", function(_, dt)
        MouseGuard.elapsed = MouseGuard.elapsed + dt
        if MouseGuard.elapsed < 0.05 then return end
        MouseGuard.elapsed = 0
        RefreshAltInput()
    end)
end

function MouseGuard.Sleep()
    MouseGuard.watching = false
    MouseGuard.driver:SetScript("OnUpdate", nil)
end

local function RegisterAltDrag(frame)
    if not frame or not frame.CreateFontString or not frame.GetFrameLevel then return end
    if altDragSurfaces[frame] then return end
    local surface = CreateFrame("Frame", nil, frame)
    surface:SetAllPoints(frame)
    surface:SetFrameLevel(frame:GetFrameLevel() + 30)
    surface:EnableMouse(false)
    surface:RegisterForDrag("LeftButton")
    local function Begin()
        if not CanAltMove() or not IsAltKeyDown() then
            RefreshAltInput()
            return
        end
        local x, y = GetCursorPosition()
        local scale = UIParent:GetEffectiveScale()
        if not scale or scale == 0 then scale = 1 end
        StartAltDragging(x / scale, y / scale, frame)
    end
    surface:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then Begin() end
    end)
    surface:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" then StopAltDragging(); RefreshAltInput() end
    end)
    surface:SetScript("OnDragStart", function()
        if not altDragging then Begin() end
    end)
    surface:SetScript("OnDragStop", function() StopAltDragging(); RefreshAltInput() end)
    surface:Hide()
    altDragSurfaces[frame] = surface
    if frame.HookScript then
        frame:HookScript("OnHide", function()
            MouseGuard.Disable(surface)
            if MouseGuard.owner == frame then StopAltDragging() end
            RefreshAltInput()
        end)
    end
    if RefreshAltInput then RefreshAltInput() end
end
RegisterGamepadTestSurface = RegisterAltDrag

function MouseGuard.Allowed(frame)
    return MouseGuard.Visible(frame) and
        (frame == _G.GamepadGroupLootRollFrame or frame == gamepadTestPreview
        or frame == MouseGuard.testFrame or not EUIOwnsKeyboardRolls())
end

local function UpdateAltDragSurfaces()
    local active = CanAltMove() and IsAltKeyDown()
    local anyActive = false
    for frame, surface in pairs(altDragSurfaces) do
        if active and MouseGuard.Allowed(frame) then
            local desired = frame:GetFrameLevel() + 30
            if surface:GetFrameLevel() ~= desired then surface:SetFrameLevel(desired) end
            if not surface.IsMouseEnabled or not surface:IsMouseEnabled() then
                surface:EnableMouse(true)
            end
            if not surface:IsShown() then surface:Show() end
            anyActive = true
        else
            MouseGuard.Disable(surface)
        end
    end
    -- Do the input cleanup before any position-saving code can fail.
    if anyActive then MouseGuard.Wake() else MouseGuard.Sleep() end
    if altDragging and (not active or not MouseGuard.Allowed(MouseGuard.owner)) then
        StopAltDragging()
    end
    if MouseGuard.testPending and not active then
        local test = altDragSurfaces[MouseGuard.testFrame]
        if test then
            local disabled = not test:IsShown() and
                (not test.IsMouseEnabled or not test:IsMouseEnabled())
            MouseGuard.testPending = false
            MouseGuard.testStatus:SetText(disabled and "Stale overlay: PASS" or "Stale overlay: FAIL")
            Print(disabled and "PASS: stale capture cleared automatically." or "FAIL: stale capture remains.")
        end
    end
end

RefreshAltInput = function()
    if not SafeCall("Alt input", UpdateAltDragSurfaces) then
        for _, surface in pairs(altDragSurfaces) do MouseGuard.Disable(surface) end
        MouseGuard.Sleep()
        StopAltDragging()
        if MouseGuard.testPending then
            MouseGuard.testPending = false
            MouseGuard.testStatus:SetText("Stale overlay: ERROR")
            Print("Mouse capture test encountered an error.")
        end
    end
end

-- Solo diagnostic: a fake window uses the very same mouse surface as real
-- rolls. A real clickable button verifies normal input after Alt release.
-- A deliberately stale capture is armed only on this sample, then the
-- watchdog must clear it without relying on a modifier event.
function MouseGuard.ToggleTest()
    if MouseGuard.testFrame and MouseGuard.testFrame:IsShown() then
        MouseGuard.testPending = false
        MouseGuard.testFrame:Hide()
        RefreshAltInput()
        Print("mouse test closed.")
        return
    end
    if not CanAltMove() or IsAltKeyDown() then
        Print("close Edit Mode, leave combat and release Alt before starting the mouse test.")
        return
    end
    local frame = MouseGuard.testFrame
    if not frame then
        frame = CreateFrame("Frame", "WildRollsMouseTest", UIParent)
        MouseGuard.testFrame = frame
        frame:SetSize(277, 100)
        frame:SetFrameStrata("DIALOG")
        frame:SetClampedToScreen(true)
        frame:EnableMouse(false)
        local bg = frame:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(frame)
        bg:SetColorTexture(0.06, 0.07, 0.08, 0.95)
        CosmeticText(frame, "Loot roll - mouse test", "GameFontNormal", 260, 18,
            "TOP", frame, "TOP", 0, -6)
        MouseGuard.testStatus = CosmeticText(frame, "Stale overlay: checking...", "GameFontHighlightSmall", 260, 18,
            "TOP", frame, "TOP", 0, -27)
        local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        button:SetSize(210, 26)
        button:SetPoint("BOTTOM", frame, "BOTTOM", 0, 9)
        MouseGuard.testButton, MouseGuard.testClicks = button, 0
        button:SetScript("OnClick", function(self)
            MouseGuard.testClicks = MouseGuard.testClicks + 1
            self:SetText("Click OK (" .. MouseGuard.testClicks .. ")")
        end)
        frame:Hide()
    end
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    MouseGuard.testClicks = 0
    MouseGuard.testButton:SetText("Click test (0)")
    MouseGuard.testStatus:SetText("Stale overlay: checking...")
    frame:Show()
    RegisterAltDrag(frame)
    local surface = altDragSurfaces[frame]
    MouseGuard.testPending = true
    surface:EnableMouse(true)
    surface:Show()
    MouseGuard.Wake()
    Print("click the test button, then Alt+drag the sample. Release Alt and click again.")
    Print("The counter should increase on every normal click. /wildrolls testclick closes the sample.")
end

local hookRoll = false
local hookCardSetup = false
local hookContainer = false
local hookFix = false
local hookPopupAnchor = false
local hookPopupShow = false

local function HookLootFrames()
    for i = 1, MAX_LOOT_FRAMES do
        local frame = GetLootFrame(i)
        if frame and not frame.__WildRollsFrameHooked then
            frame.__WildRollsFrameHooked = true
            if frame.HookScript then
                frame:HookScript("OnShow", function() QueueRefresh(true, true, false); RefreshAltInput() end)
                frame:HookScript("OnHide", function() QueueRefresh(true, true, false); RefreshAltInput() end)
            end
            if type(hooksecurefunc) == "function" then
                hooksecurefunc(frame, "SetPoint", function()
                    if not positioning and not EUIOwnsKeyboardRolls() then QueueRefresh(true, false, false) end
                end)
            end
        end
        if frame then
            RegisterAltDrag(frame)
            local n = frame:GetName()
            for _, key in ipairs({"NeedButton", "GreedButton", "PassButton", "DisenchantButton"}) do
                local button = (n and _G[n .. key]) or nil
                if button and button.HookScript and not button.__WildRollsHooked then
                    button.__WildRollsHooked = true
                    button:HookScript("OnClick", function() QueueRefresh(true, true, false) end)
                end
            end
        end
    end
end

local function InstallGlobalHooks()
    if not hooksecurefunc then return end
    if not hookCardSetup and type(GroupLootFrame_SetupItemDisplay) == "function" then
        hooksecurefunc("GroupLootFrame_SetupItemDisplay", function(frame)
            if frame and _G.GamepadGroupLootRollFrame and frame.rollListFrame == _G.GamepadGroupLootRollFrame then
                -- Recycled cards may still have labels from their old roll until the next tick.
                HideVoteLabelSet(gamepadVoteLabels[frame])
                QueueRefresh(false, true, false)
            end
        end)
        hookCardSetup = true
    end
    if not hookContainer and type(GroupLootContainer_Update) == "function" then
        hooksecurefunc("GroupLootContainer_Update", function() QueueRefresh(true, false, false) end)
        hookContainer = true
    end
    if not hookFix and type(AlertFrame_FixAnchors) == "function" then
        hooksecurefunc("AlertFrame_FixAnchors", function()
            QueueRefresh(true, false, true)
        end)
        hookFix = true
    end
    if not hookRoll and type(GroupLootFrame_OpenNewFrame) == "function" then
        hooksecurefunc("GroupLootFrame_OpenNewFrame", function() QueueRefresh(true, true, false, true) end)
        hookRoll = true
    end
    if not hookPopupAnchor and type(AlertFrame_SetLootWonAnchors) == "function" then
        hooksecurefunc("AlertFrame_SetLootWonAnchors", function() QueueRefresh(false, false, true) end)
        hookPopupAnchor = true
    end
    if not hookPopupShow and type(LootWonAlertFrame_ShowAlert) == "function" then
        hooksecurefunc("LootWonAlertFrame_ShowAlert", function() QueueRefresh(false, false, true) end)
        hookPopupShow = true
    end
    if not hostHookInstalled and AlertFrame and type(hooksecurefunc) == "function" then
        -- Reassert the user's Edit Mode position when Blizzard reanchors the
        -- alert host. The recursion guard ensures our own SetPoint is ignored.
        hooksecurefunc(AlertFrame, "SetPoint", function()
            if not hostPositioning and WildLootRollCharDB.popupCustom and not EUIOwnsLootPosition("AlertFrame") then QueueRefresh(false, false, true) end
        end)
        hostHookInstalled = true
    end
end

-- Contextual settings attached to Blizzard's own Edit Mode manager.
-- They open only after clicking a movable preview, not when opening Edit Mode.
local settingsPanel, settingsControls
local editSelection = nil -- nil, "roll", or "received" (session-only)
local ApplyEditPreviews

-- Blizzard's Edit Mode selection artwork is reused verbatim.  This is a
-- cosmetic selection, not a registered Blizzard system: registering fake
-- system IDs in the protected manager would taint layouts on WoW Forever.
local nativeSelections = {}
local function CreateNativeSelection(mover, kind, title)
    local ok, selection = pcall(CreateFrame, "Frame", nil, mover, "EditModeSystemSelectionTemplate")
    local supportsTemplate = ok and selection and type(selection.ShowSelected) == "function"
        and type(selection.ShowHighlighted) == "function" and type(selection.SetSystem) == "function"
    if not supportsTemplate then
        -- Old Forever clients without that optional template still get a
        -- selectable hit area; avoid custom colored borders or fake skins.
        if not ok or not selection then selection = CreateFrame("Frame", nil, mover) end
        local label = selection:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        label:SetPoint("CENTER", selection, "CENTER", 0, 0)
        label:SetText(title)
        selection.simpleLabel = label
    else
        -- The selection mixin expects only GetSystemName for its label.
        selection:SetSystem({GetSystemName = function() return title end})
    end
    selection:SetFrameStrata("DIALOG")
    selection:SetFrameLevel(mover:GetFrameLevel() + 30)
    selection:EnableMouse(true)
    selection:RegisterForDrag("LeftButton")
    selection:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" and editModeActive and SelectEditFrame then
            SelectEditFrame(kind)
        end
    end)
    selection:SetScript("OnDragStart", function() BeginEditDrag(mover) end)
    selection:SetScript("OnDragStop", function() EndEditDrag(mover) end)
    if supportsTemplate then
        selection:SetScript("OnEnter", function(self)
            if self.ShowEditInstructions then self:ShowEditInstructions(true) end
        end)
        selection:SetScript("OnLeave", function(self)
            if self.ShowEditInstructions then self:ShowEditInstructions(false) end
        end)
    end
    selection:Hide()
    nativeSelections[kind] = {frame = selection, native = supportsTemplate, title = title}
end

local function UpdateSelectionGeometry()
    local roll = nativeSelections.roll and nativeSelections.roll.frame
    local received = nativeSelections.received and nativeSelections.received.frame
    if roll then
        local db = WildLootRollCharDB
        local count = db.showEditPreviews and db.previewCount or 1
        local scale = db.scale or 1
        local step = 67 * scale + (db.spacing or 4)
        local topOffset = db.stackUpwards and (count - 1) * step or 0
        roll:ClearAllPoints()
        roll:SetPoint("TOPLEFT", anchor, "TOPLEFT", -8, topOffset + 8)
        roll:SetSize(277 * scale + 16, 67 * scale + (count - 1) * step + 16)
    end
    if received then
        received:ClearAllPoints()
        received:SetPoint("CENTER", popupAnchor, "CENTER", 0, RECEIVED_TOAST_CENTER_OFFSET_Y)
        received:SetSize(292, 112)
    end
end

local function UpdateSelectionOutlines()
    -- Defer template creation until Blizzard Edit Mode is loaded; otherwise
    -- a slash command before first opening Edit Mode could freeze the fallback.
    if not editModeActive and not nativeSelections.roll then return end
    if not nativeSelections.roll then
        CreateNativeSelection(anchor, "roll", "Loot Roll")
        CreateNativeSelection(popupAnchor, "received", "Loot Received")
    end
    UpdateSelectionGeometry()
    for kind, data in pairs(nativeSelections) do
        local selection = data.frame
        if not editModeActive then
            selection:Hide()
        else
            if data.native then
                if editSelection == kind then
                    selection:ShowSelected()
                    selection:SetAlpha(1)
                else
                    selection:ShowHighlighted()
                    local shown = kind == "roll" and WildLootRollCharDB.showEditPreviews
                        or kind == "received" and WildLootRollCharDB.showReceivedPreview
                    selection:SetAlpha(shown and 0.25 or 0.75)
                end
            else
                local shown = kind == "roll" and WildLootRollCharDB.showEditPreviews
                    or kind == "received" and WildLootRollCharDB.showReceivedPreview
                selection.simpleLabel:SetShown(not shown or editSelection == kind)
            end
            selection:Show()
        end
    end
    -- Blizzard's selection template already draws its own text and borders;
    -- these old custom labels are no longer required.
    if anchor.dragTitle then anchor.dragTitle:Hide() end
    if popupAnchor.dragTitle then popupAnchor.dragTitle:Hide() end
end
local function ResetRollLocation()
    local db = WildLootRollCharDB
    db.point, db.relativePoint, db.x, db.y = defaults.point, defaults.relativePoint, defaults.x, defaults.y
    PositionAnchor()
    PositionLootFrames()
    PositionGamepadLoot()
    UpdateGamepadTestPreview()
end
local function ResetReceivedLocation()
    local db = WildLootRollCharDB
    db.popupCustom = false
    db.popupPoint, db.popupRelativePoint = defaults.popupPoint, defaults.popupRelativePoint
    db.popupX, db.popupY = defaults.popupX, defaults.popupY
    -- Restore Blizzard's native alert host anchor when available. This host
    -- also controls unrelated notifications, so never leave it at our old spot.
    RestoreAlertHost()
    PositionPopupAnchor()
end
ApplyEditPreviews = function()
    if not editModeActive then return end
    -- Keep both edit handles accessible even when cosmetic previews are off.
    -- Otherwise disabling previews would make the controls impossible to reopen.
    anchor:Show()
    popupAnchor:Show()
    anchor:EnableMouse(true)
    popupAnchor:EnableMouse(true)
    if anchor.dragTitle then anchor.dragTitle:Hide() end
    if popupAnchor.dragTitle then popupAnchor.dragTitle:Hide() end
    -- Both sample families are initialized, even when one is hidden, so a
    -- checkbox never makes the other frame disappear or become unselectable.
    EnsureNativePreviews()
    if rollPreview and RefreshPreviewLayout then RefreshPreviewLayout() end
    if popupPreview then
        popupPreview:SetShown(WildLootRollCharDB.showReceivedPreview)
    end
    UpdateSelectionOutlines()
end

local function EnsureEditSettings()
    if settingsPanel then return end
    local manager = EditModeManagerFrame
    if not manager then return end

    -- Same frame structure and skin Blizzard uses for the native per-system
    -- Edit Mode settings dialog. Do not modify the actual Blizzard dialog.
    local panel = CreateFrame("Frame", "WildRollsEditSettings", UIParent)
    panel:SetSize(355, 490)
    panel:SetFrameStrata("DIALOG")
    panel:SetFrameLevel(205)
    panel:EnableMouse(true)
    if panel.SetClampedToScreen then panel:SetClampedToScreen(true) end
    local borderOk, border = pcall(CreateFrame, "Frame", nil, panel, "DialogBorderTranslucentTemplate")
    if not borderOk or not border then
        borderOk, border = pcall(CreateFrame, "Frame", nil, panel, "DialogBorderTemplate")
    end
    if borderOk and border then border:SetAllPoints(panel) end
    settingsPanel = panel
    settingsControls = {}

    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 0)
    close:SetScript("OnClick", function()
        editSelection = nil
        panel:Hide()
        UpdateSelectionOutlines()
    end)

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
    title:SetPoint("TOP", panel, "TOP", 0, -15)
    settingsControls.title = title
    local rollView = CreateFrame("Frame", nil, panel)
    rollView:SetAllPoints(panel)
    local receivedView = CreateFrame("Frame", nil, panel)
    receivedView:SetAllPoints(panel)
    settingsControls.rollView = rollView
    settingsControls.receivedView = receivedView

    local function PlacePanel()
        panel:ClearAllPoints()
        local left, right = manager:GetLeft(), manager:GetRight()
        local screen = UIParent:GetWidth() or 1280
        if right and screen - right >= 367 then
            panel:SetPoint("TOPLEFT", manager, "TOPRIGHT", 12, 0)
        elseif left and left >= 367 then
            panel:SetPoint("TOPRIGHT", manager, "TOPLEFT", -12, 0)
        else
            panel:SetPoint("TOP", UIParent, "TOP", 0, -260)
        end
    end
    panel.PlacePanel = PlacePanel

    local function Label(parent, value, x, y, font)
        local fs = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightMedium")
        fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
        fs:SetText(value)
        return fs
    end

    -- Vertical rows match the controls in EditModeSystemSettingsDialog, using
    -- Blizzard checkboxes and the modern MinimalSliderWithSteppers template.
    local function Check(y, text, key, fn)
        local cb = CreateFrame("CheckButton", nil, rollView, "UICheckButtonTemplate")
        cb:SetSize(32, 32)
        cb:SetPoint("TOPLEFT", rollView, "TOPLEFT", 22, y)
        local label = rollView:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
        label:SetPoint("LEFT", cb, "RIGHT", 3, 0)
        label:SetText(text)
        cb:SetScript("OnClick", function(self)
            WildLootRollCharDB[key] = self:GetChecked() and true or false
            if fn then fn() end
        end)
        settingsControls[key] = cb
    end
    Check(-49, "Show Loot Roll previews", "showEditPreviews", ApplyEditPreviews)
    Check(-80, "Show Need / Greed counts", "showVoteCounts", function()
        ReadVoteHistory()
        UpdateVoteLabels()
        if RefreshPreviewLayout then RefreshPreviewLayout() end
    end)
    Check(-111, "Stack upwards", "stackUpwards", function()
        PositionLootFrames()
        if RefreshPreviewLayout then RefreshPreviewLayout() end
        UpdateSelectionOutlines()
    end)

    Check(-142, "Show roll countdown", "showRollCountdown", WakeCountdown)
    Check(-173, "Always on top", "alwaysOnTop", function()
        SafeCall("roll appearance refresh", RollAppearance.Refresh)
        UpdateGamepadTestPreview()
    end)

    local function Slider(y, titleText, key, lo, hi, step, formatValue, callback)
        local row = CreateFrame("Frame", nil, rollView)
        row:SetSize(310, 39)
        row:SetPoint("TOPLEFT", rollView, "TOPLEFT", 24, y)
        local name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
        name:SetPoint("LEFT", row, "LEFT", 0, 0)
        name:SetWidth(95)
        name:SetJustifyH("LEFT")
        name:SetText(titleText)
        local value = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        value:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        local function Changed(raw)
            local normalized = Clamp(math.floor(raw / step + 0.5) * step, lo, hi, lo)
            WildLootRollCharDB[key] = normalized
            value:SetText(formatValue(normalized))
            if callback then callback() end
        end
        local modern = nil
        if type(MinimalSliderWithSteppersMixin) == "table"
            and type(MinimalSliderWithSteppersMixin.Event) == "table" then
            local ok, created = pcall(CreateFrame, "Frame", nil, row, "MinimalSliderWithSteppersTemplate")
            if ok and created and type(created.Init) == "function"
                and type(created.RegisterCallback) == "function" then modern = created end
        end
        if modern then
            modern:SetSize(160, 32)
            modern:SetPoint("LEFT", row, "LEFT", 107, 0)
            modern:Init(WildLootRollCharDB[key], lo, hi,
                math.floor((hi - lo) / step + 0.5), {})
            -- CallbackRegistry passes (owner, value). Using the first argument
            -- instead of the actual value made every slider jump or get stuck.
            modern:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged,
                function(_, raw) Changed(raw) end)
            settingsControls[key] = {slider = modern, modern = true,
                set = function(v) modern:SetValue(v); value:SetText(formatValue(v)) end}
        else
            local bar = CreateFrame("Slider", nil, row, "OptionsSliderTemplate")
            bar:SetSize(165, 17)
            bar:SetPoint("LEFT", row, "LEFT", 105, 0)
            bar:SetMinMaxValues(lo, hi)
            bar:SetValueStep(step)
            if bar.SetObeyStepOnDrag then bar:SetObeyStepOnDrag(true) end
            bar:SetScript("OnValueChanged", function(_, raw) Changed(raw) end)
            settingsControls[key] = {slider = bar, modern = false,
                set = function(v) bar:SetValue(v); value:SetText(formatValue(v)) end}
        end
        value:SetText(formatValue(WildLootRollCharDB[key]))
    end

    local function UpdateRollLayout()
        PositionLootFrames()
        PositionGamepadLoot()
        UpdateGamepadTestPreview()
        if RefreshPreviewLayout then RefreshPreviewLayout() end
        UpdateSelectionOutlines()
    end
    Slider(-224, "Size", "scale", MIN_SCALE, MAX_SCALE, 0.05,
        function(v) return tostring(math.floor(v * 100 + 0.5)) .. "%" end,
        UpdateRollLayout)
    Slider(-270, "Spacing", "spacing", MIN_SPACING, MAX_SPACING, 1,
        function(v) return tostring(math.floor(v + 0.5)) .. " px" end,
        UpdateRollLayout)
    Slider(-316, "Previews", "previewCount", 1, 5, 1,
        function(v) return tostring(math.floor(v + 0.5)) end,
        function()
            if WildLootRollCharDB.showEditPreviews then EnsureNativePreviews() end
            UpdateRollLayout()
        end)

    Slider(-362, "Opacity", "opacity", 20, 100, 5,
        function(v) return tostring(math.floor(v + 0.5)) .. "%" end,
        function()
            SafeCall("roll appearance refresh", RollAppearance.Refresh)
            UpdateGamepadTestPreview()
            if RefreshPreviewLayout then RefreshPreviewLayout() end
        end)

    local function MakeBlizzardDialogButton(parent)
        local ok, button = pcall(CreateFrame, "Button", nil, parent,
            "EditModeSystemSettingsDialogButtonTemplate")
        if ok and button then return button end
        return CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    end
    local resetRoll = MakeBlizzardDialogButton(rollView)
    resetRoll:SetSize(235, 28)
    resetRoll:SetPoint("TOP", rollView, "TOP", 0, -425)
    resetRoll:SetText("Reset Position")
    resetRoll:SetScript("OnClick", ResetRollLocation)

    Label(receivedView, "Drag the loot notification to move it.", 26, -63, "GameFontHighlightMedium")
    local receivedPreviewToggle = CreateFrame("CheckButton", nil, receivedView, "UICheckButtonTemplate")
    receivedPreviewToggle:SetSize(32, 32)
    receivedPreviewToggle:SetPoint("TOPLEFT", receivedView, "TOPLEFT", 22, -91)
    local receivedPreviewLabel = receivedView:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
    receivedPreviewLabel:SetPoint("LEFT", receivedPreviewToggle, "RIGHT", 3, 0)
    receivedPreviewLabel:SetText("Show preview")
    receivedPreviewToggle:SetScript("OnClick", function(self)
        WildLootRollCharDB.showReceivedPreview = self:GetChecked() and true or false
        ApplyEditPreviews()
    end)
    settingsControls.showReceivedPreview = receivedPreviewToggle
    local receivedStatus = Label(receivedView, "Blizzard default position", 26, -146,
        "GameFontDisableSmall")
    settingsControls.receivedStatus = receivedStatus
    local resetReceived = MakeBlizzardDialogButton(receivedView)
    resetReceived:SetSize(235, 28)
    resetReceived:SetPoint("TOP", receivedView, "TOP", 0, -189)
    resetReceived:SetText("Reset Position")
    resetReceived:SetScript("OnClick", function()
        ResetReceivedLocation()
        receivedStatus:SetText("Blizzard default position")
        UpdateSelectionOutlines()
    end)

    rollView:Hide()
    receivedView:Hide()
    panel:Hide()
    -- Never compete with another Blizzard Edit Mode selection.
    if type(hooksecurefunc) == "function" and type(manager.SelectSystem) == "function" then
        hooksecurefunc(manager, "SelectSystem", function()
            if editModeActive and editSelection then
                editSelection = nil
                panel:Hide()
                UpdateSelectionOutlines()
            end
        end)
    end
end

local function RefreshEditSettings()
    if not settingsControls then return end
    local db = WildLootRollCharDB
    for _, key in ipairs({"showEditPreviews", "showReceivedPreview", "showVoteCounts", "showRollCountdown", "stackUpwards", "alwaysOnTop"}) do
        settingsControls[key]:SetChecked(db[key])
    end
    -- Setting values can trigger callbacks, but these only update the visual
    -- preview and the safe native positioning methods.
    for _, key in ipairs({"scale", "spacing", "previewCount", "opacity"}) do
        settingsControls[key].set(db[key])
    end
    settingsControls.receivedStatus:SetText(db.popupCustom and
        "Custom position" or "Blizzard default position")
end

SelectEditFrame = function(which)
    if not editModeActive or (which ~= "roll" and which ~= "received") then return end
    if not settingsPanel then EnsureEditSettings() end
    if not settingsPanel then return end
    editSelection = which
    -- Deselect native Blizzard systems when the addon preview is selected.
    local nativeDialog = _G.EditModeSystemSettingsDialog
    if nativeDialog and nativeDialog.IsShown and nativeDialog:IsShown() then
        if EditModeManagerFrame and type(EditModeManagerFrame.ClearSelectedSystem) == "function" then
            pcall(EditModeManagerFrame.ClearSelectedSystem, EditModeManagerFrame)
        end
        nativeDialog:Hide()
    end
    settingsPanel:SetHeight(which == "roll" and 490 or 265)
    settingsControls.title:SetText(which == "roll" and "Loot Roll" or "Loot Received")
    settingsControls.rollView:SetShown(which == "roll")
    settingsControls.receivedView:SetShown(which == "received")
    settingsPanel.PlacePanel()
    RefreshEditSettings()
    settingsPanel:Show()
    UpdateSelectionOutlines()
end

local function UpdateEditMode()
    if not editModeReady then return end
    local manager = EditModeManagerFrame
    local active = manager and manager.IsShown and manager:IsShown() and true or false
    if active == editModeActive then return end
    editModeActive = active
    WakeCountdown()
    if active then
        StopAltDragging()
        UpdateAltDrag()
        if gamepadTestPreview then gamepadTestPreview:Hide() end
        if MouseGuard.testFrame then
            MouseGuard.testPending = false
            MouseGuard.testFrame:Hide()
        end
        PositionAnchor()
        PositionPopupAnchor()
        EnsureEditSettings()
        editSelection = nil
        if settingsPanel then settingsPanel:Hide() end
        ApplyEditPreviews() -- previews are visible, but no settings until selected
        RefreshAltInput()
    else
        if editDragMover then EndEditDrag(editDragMover) end
        editSelection = nil
        if settingsPanel then settingsPanel:Hide() end
        for _, preview in ipairs(rollPreviews) do preview:Hide() end
        if popupPreview then popupPreview:Hide() end
        if anchor.dragTitle then anchor.dragTitle:Hide() end
        if popupAnchor.dragTitle then popupAnchor.dragTitle:Hide() end
        anchor:EnableMouse(false)
        popupAnchor:EnableMouse(false)
        anchor:Show()
        popupAnchor:Show() -- keep native alert host reference available; no mouse or artwork
        UpdateSelectionOutlines()
        PositionAll()
        RefreshAltInput()
    end
end

SLASH_WILDROLLS1 = "/wildrolls"
SlashCmdList["WILDROLLS"] = function(message)
    local command, argument = tostring(message or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if command == "reset" then
        if editDragMover then EndEditDrag(editDragMover) end
        StopAltDragging()
        if argument == "received" then
            WildLootRollCharDB.showReceivedPreview = true
            ResetReceivedLocation()
        elseif argument == "" or argument == "roll" or argument == "all" then
            WildLootRollCharDB.showEditPreviews = true
            ResetRollLocation()
            if argument == "all" then
                WildLootRollCharDB.showReceivedPreview = true
                ResetReceivedLocation()
            end
        else Print("usage: /wildrolls reset [roll|received|all]"); return end
        ApplyEditPreviews()
        RefreshEditSettings()
        Print("Position reset. Open Edit Mode to move the preview again.")
    elseif command == "scale" then
        local value = tonumber(argument)
        if not value then Print("usage: /wildrolls scale 0.70-1.40") return end
        WildLootRollCharDB.scale = Clamp(value, MIN_SCALE, MAX_SCALE, 1)
        if RefreshPreviewLayout then RefreshPreviewLayout() end
        UpdateSelectionOutlines()
        PositionLootFrames()
        PositionGamepadLoot()
        UpdateGamepadTestPreview()
        Print("roll scale: " .. string.format("%.2f", WildLootRollCharDB.scale))
    elseif command == "opacity" then
        local value = tonumber(argument)
        if not value or value ~= value or value < 20 or value > 100 then
            Print("usage: /wildrolls opacity 20-100"); return
        end
        WildLootRollCharDB.opacity = math.floor(value / 5 + 0.5) * 5
        SafeCall("roll appearance refresh", RollAppearance.Refresh)
        if RefreshPreviewLayout then RefreshPreviewLayout() end
        UpdateGamepadTestPreview()
        if settingsControls and settingsControls.opacity then settingsControls.opacity.set(WildLootRollCharDB.opacity) end
        Print("roll opacity: " .. WildLootRollCharDB.opacity .. "%")
    elseif command == "ontop" then
        if argument == "on" then WildLootRollCharDB.alwaysOnTop = true
        elseif argument == "off" then WildLootRollCharDB.alwaysOnTop = false
        else Print("usage: /wildrolls ontop on|off"); return end
        SafeCall("roll appearance refresh", RollAppearance.Refresh)
        UpdateGamepadTestPreview()
        if settingsControls and settingsControls.alwaysOnTop then settingsControls.alwaysOnTop:SetChecked(WildLootRollCharDB.alwaysOnTop) end
        Print("Always on top " .. (WildLootRollCharDB.alwaysOnTop and "enabled" or "disabled"))
    elseif command == "spacing" or command == "space" then
        local value = tonumber(argument)
        if not value then Print("usage: /wildrolls spacing 0-24") return end
        WildLootRollCharDB.spacing = math.floor(Clamp(value, MIN_SPACING, MAX_SPACING, 4) + 0.5)
        PositionLootFrames()
        if RefreshPreviewLayout then RefreshPreviewLayout() end
        UpdateSelectionOutlines()
        Print("roll spacing: " .. WildLootRollCharDB.spacing)
    elseif command == "timer" then
        if argument == "on" then WildLootRollCharDB.showRollCountdown = true
        elseif argument == "off" then WildLootRollCharDB.showRollCountdown = false
        else Print("usage: /wildrolls timer on|off") return end
        if settingsControls and settingsControls.showRollCountdown then
            settingsControls.showRollCountdown:SetChecked(WildLootRollCharDB.showRollCountdown)
        end
        WakeCountdown()
        Print("Roll countdown " .. (WildLootRollCharDB.showRollCountdown and "enabled" or "disabled"))
    elseif command == "counts" then
        if argument == "on" then WildLootRollCharDB.showVoteCounts = true
        elseif argument == "off" then WildLootRollCharDB.showVoteCounts = false
        else Print("usage: /wildrolls counts on|off") return end
        ReadVoteHistory()
        UpdateVoteLabels()
        if RefreshPreviewLayout then RefreshPreviewLayout() end
        UpdateGamepadTestPreview()
        Print("Need/Greed counters " .. (WildLootRollCharDB.showVoteCounts and "enabled" or "disabled"))
    elseif command == "preview" or command == "previews" then
        if argument == "on" then WildLootRollCharDB.showEditPreviews = true
        elseif argument == "off" then WildLootRollCharDB.showEditPreviews = false
        elseif argument == "toggle" or argument == "" then
            WildLootRollCharDB.showEditPreviews = not WildLootRollCharDB.showEditPreviews
        else Print("usage: /wildrolls preview on|off|toggle") return end
        ApplyEditPreviews()
        Print("Edit Mode loot previews " .. (WildLootRollCharDB.showEditPreviews and "enabled" or "hidden"))
    elseif command == "stack" then
        if argument ~= "up" and argument ~= "down" then Print("usage: /wildrolls stack up|down") return end
        WildLootRollCharDB.stackUpwards = argument == "up"
        PositionLootFrames()
        if RefreshPreviewLayout then RefreshPreviewLayout() end
        Print("loot roll stacking: " .. argument)
    elseif command == "testclick" then
        MouseGuard.ToggleTest()
    elseif command == "testpad" or command == "testgamepad" then
        ToggleGamepadTestPreview()
    elseif command == "status" then
        if EUIReplacesRolls() then Print("EllesmereUI Loot Rolls is active; native keyboard rolls are replaced. Disable its Loot Rolls feature and reload to use the native mover.")
        elseif EUIOwnsLootPosition("GroupLootContainer") then Print("EllesmereUI Shifter controls the keyboard loot position; vote counts remain enabled if selected.") end
        if EUIOwnsLootPosition("AlertFrame") then Print("EllesmereUI Shifter controls the received popup position.") end
        Print("v" .. ADDON_VERSION .. "; Edit Mode or Alt+drag native loot rolls; popup " ..
            (WildLootRollCharDB.popupCustom and "custom" or "native") .. "; roll scale " ..
            string.format("%.2f", WildLootRollCharDB.scale) .. "; spacing " .. WildLootRollCharDB.spacing ..
            "; opacity " .. WildLootRollCharDB.opacity .. "%; always on top " ..
            (WildLootRollCharDB.alwaysOnTop and "on" or "off"))
    else
        -- Legacy unlock/lock commands remain retired; no unlock toggle required.
        Print("Use Esc > Edit Mode, or hold Alt and drag a real loot-roll window to reposition it.")
        Print("Options: /wildrolls reset [roll|received|all], /wildrolls preview on|off, /wildrolls stack up|down, /wildrolls testpad, /wildrolls testclick, /wildrolls scale 0.70-1.40, /wildrolls spacing 0-24, /wildrolls counts on|off, /wildrolls timer on|off, /wildrolls opacity 20-100, /wildrolls ontop on|off, /wildrolls status")
    end
end

-- Batch native hooks/events once on the next UI tick, never from inside SetPoint.
local refreshDriver = CreateFrame("Frame")
local pendingRoll, pendingVotes, pendingPopup, pendingHooks = false, false, false, false
local refreshScheduled = false
local function FlushRefresh()
    refreshScheduled = false
    refreshDriver:SetScript("OnUpdate", nil)
    if not editModeReady then return end
    if not Enabled() then
        pendingRoll, pendingVotes, pendingPopup, pendingHooks = false, false, false, false
        return
    end
    local roll, votesDirty, popup, hooks = pendingRoll, pendingVotes, pendingPopup, pendingHooks
    pendingRoll, pendingVotes, pendingPopup, pendingHooks = false, false, false, false
    if hooks then
        SafeCall("loot hooks", HookLootFrames)
        SafeCall("gamepad hooks", HookGamepadLoot)
        SafeCall("gamepad drag hook", RegisterAltDrag, _G.GamepadGroupLootRollFrame)
        SafeCall("global hooks", InstallGlobalHooks)
    end
    if roll then PositionLootFrames(); PositionGamepadLoot() end
    if votesDirty then
        if not SafeCall("vote history", ReadVoteHistory) then votes = {} end
        SafeCall("vote labels", UpdateVoteLabels)
    end
    if popup then SafeCall("loot alerts", PositionLootWonAlerts) end
    if roll or hooks then RefreshAltInput() end
end
QueueRefresh = function(roll, votesDirty, popup, hooks)
    if not editModeReady or not Enabled() then return end
    if roll or votesDirty or hooks then WakeCountdown() end
    pendingRoll = pendingRoll or roll
    pendingVotes = pendingVotes or votesDirty
    pendingPopup = pendingPopup or popup
    pendingHooks = pendingHooks or hooks
    if not refreshScheduled then
        refreshScheduled = true
        refreshDriver:SetScript("OnUpdate", FlushRefresh)
    end
end

local hookedManager
local function HookEditManager()
    local manager = EditModeManagerFrame
    if manager and manager ~= hookedManager and manager.HookScript then
        hookedManager = manager
        manager:HookScript("OnShow", UpdateEditMode)
        manager:HookScript("OnHide", UpdateEditMode)
    end
    UpdateEditMode()
end

local eventFrame = CreateFrame("Frame")
for _, event in ipairs({"ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT", "START_LOOT_ROLL", "CANCEL_LOOT_ROLL",
    "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "MODIFIER_STATE_CHANGED", "UI_SCALE_CHANGED",
    "DISPLAY_SIZE_CHANGED", "LOOT_HISTORY_UPDATE_DROP", "LOOT_HISTORY_UPDATE_ENCOUNTER",
    "LOOT_HISTORY_CLEAR_HISTORY", "LOOT_HISTORY_ROLL_CHANGED", "LOOT_ITEM_ROLL_WON",
    "CHAT_MSG_LOOT", "LOOT_CLOSED", "GAME_PAD_ACTIVE_CHANGED", "GAME_PAD_CONNECTED", "CANCEL_ALL_LOOT_ROLLS"}) do
    pcall(eventFrame.RegisterEvent, eventFrame, event)
end
eventFrame:SetScript("OnEvent", function(self, event, arg)
    if event == "ADDON_LOADED" and arg == ADDON_NAME then
        MigrateDB()
        InitDB()
        editModeReady = true
        PositionAnchor()
        PositionPopupAnchor()
        anchor:EnableMouse(false)
        popupAnchor:EnableMouse(false)
        if anchor.dragTitle then anchor.dragTitle:Hide() end
        if popupAnchor.dragTitle then popupAnchor.dragTitle:Hide() end
        if Enabled() then
            anchor:Show()
            popupAnchor:Show()
        else
            anchor:Hide()
            popupAnchor:Hide()
        end
        HookEditManager()
        QueueRefresh(true, true, true, true)
    elseif not editModeReady then return
    elseif not Enabled() then
        if event == "PLAYER_REGEN_ENABLED" and not WildLootRollCharDB.popupCustom then SafeCall("restore alert host", RestoreAlertHost) end
        return
    elseif event == "PLAYER_LOGOUT" then
        if editDragMover == popupAnchor then
            popupAnchor:StopMovingOrSizing()
            SavePopupPosition()
            editDragMover = nil
        end
    elseif event == "ADDON_LOADED" or event == "PLAYER_ENTERING_WORLD" then
        if event == "PLAYER_ENTERING_WORLD" and not editDragMover and not altDragging then
            PositionAnchor(); PositionPopupAnchor()
        end
        HookEditManager()
        QueueRefresh(true, true, true, true)
    elseif event == "START_LOOT_ROLL" or event == "CANCEL_LOOT_ROLL" or event == "CANCEL_ALL_LOOT_ROLLS" then
        QueueRefresh(true, true, false, true)
    elseif event:find("^LOOT_HISTORY_") then
        if event == "LOOT_HISTORY_CLEAR_HISTORY" then rollHistoryKeys = {}; votes = {} end
        if WildLootRollCharDB.showVoteCounts then QueueRefresh(false, true, false) end
    elseif event == "MODIFIER_STATE_CHANGED" or event == "PLAYER_REGEN_DISABLED" then
        RefreshAltInput()
        if event == "PLAYER_REGEN_DISABLED" and editDragMover then SafeCall("end edit drag", EndEditDrag, editDragMover) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if not WildLootRollCharDB.popupCustom then SafeCall("restore alert host", RestoreAlertHost) end
        if not editDragMover and not altDragging then
            SafeCall("roll anchor", PositionAnchor)
            SafeCall("popup anchor", PositionPopupAnchor)
        end
        QueueRefresh(true, true, true, true)
    elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
        if not altDragging and not editDragMover then PositionAnchor(); PositionPopupAnchor() end
        QueueRefresh(true, false, true)
    elseif event == "GAME_PAD_ACTIVE_CHANGED" or event == "GAME_PAD_CONNECTED" then
        QueueRefresh(true, true, false, true)
    else -- loot notification events: native Blizzard remains responsible for showing alerts
        if WildLootRollCharDB.popupCustom then QueueRefresh(false, false, true, true) end
    end
end)


-- WildSpark settings-module API.
function MOD.IsEnabled()
    return WildLootRollCharDB and WildLootRollCharDB.enabled ~= false
end

function MOD.SetEnabled(value)
    if not WildLootRollCharDB then return end
    WildLootRollCharDB.enabled = value and true or false
    if not WildLootRollCharDB.enabled then
        pendingRoll, pendingVotes, pendingPopup, pendingHooks = false, false, false, false
        refreshScheduled = false
        refreshDriver:SetScript("OnUpdate", nil)
        if altDragging then SafeCall("stop alt drag", StopAltDragging) end
        if editDragMover then SafeCall("end edit drag", EndEditDrag, editDragMover) end
        if settingsPanel then settingsPanel:Hide() end
        if anchor then anchor:Hide() end
        if popupAnchor then popupAnchor:Hide() end
        SafeCall("clear previews", ApplyEditPreviews)
        SafeCall("roll appearance refresh", RollAppearance.Refresh)
        if type(_G.GroupLootContainer_Update) == "function" then
            pcall(_G.GroupLootContainer_Update, _G.GroupLootContainer)
        end
        if savedHostPoint and CanMove(AlertFrame) then
            hostPositioning = true
            AlertFrame:ClearAllPoints()
            AlertFrame:SetPoint(unpack(savedHostPoint))
            hostPositioning = false
        end
        return
    end
    anchor:Show()
    popupAnchor:Show()
    anchor:EnableMouse(false)
    popupAnchor:EnableMouse(false)
    if anchor.dragTitle then anchor.dragTitle:Hide() end
    if popupAnchor.dragTitle then popupAnchor.dragTitle:Hide() end
    QueueRefresh(true, true, true, true)
end

function MOD.TogglePlacement()
    if EditModeManagerFrame and not EditModeManagerFrame:IsShown() then
        if ShowUIPanel then ShowUIPanel(EditModeManagerFrame) else EditModeManagerFrame:Show() end
    elseif not EditModeManagerFrame then
        Print("Open Edit Mode to move loot rolls and the loot-received alert.")
    end
end

function MOD.AdjustScale(delta)
    if not WildLootRollCharDB then return end
    WildLootRollCharDB.scale = Clamp((WildLootRollCharDB.scale or defaults.scale) + delta, MIN_SCALE, MAX_SCALE, defaults.scale)
    PositionLootFrames(); PositionGamepadLoot()
    if RefreshPreviewLayout then RefreshPreviewLayout() end
end

function MOD.AdjustSpacing(delta)
    if not WildLootRollCharDB then return end
    WildLootRollCharDB.spacing = math.floor(Clamp((WildLootRollCharDB.spacing or defaults.spacing) + delta, MIN_SPACING, MAX_SPACING, defaults.spacing) + 0.5)
    PositionLootFrames()
    if RefreshPreviewLayout then RefreshPreviewLayout() end
end

function MOD.AdjustOpacity(delta)
    if not WildLootRollCharDB then return end
    WildLootRollCharDB.opacity = math.floor(Clamp((WildLootRollCharDB.opacity or defaults.opacity) + delta, 20, 100, defaults.opacity) / 5 + 0.5) * 5
    SafeCall("roll appearance refresh", RollAppearance.Refresh)
    UpdateGamepadTestPreview()
    if RefreshPreviewLayout then RefreshPreviewLayout() end
    if settingsControls and settingsControls.opacity then settingsControls.opacity.set(WildLootRollCharDB.opacity) end
end

function MOD.SetAlwaysOnTop(value)
    if not WildLootRollCharDB then return end
    WildLootRollCharDB.alwaysOnTop = value and true or false
    SafeCall("roll appearance refresh", RollAppearance.Refresh)
    UpdateGamepadTestPreview()
    if settingsControls and settingsControls.alwaysOnTop then settingsControls.alwaysOnTop:SetChecked(WildLootRollCharDB.alwaysOnTop) end
end

function MOD.GetAlwaysOnTop()
    return WildLootRollCharDB and WildLootRollCharDB.alwaysOnTop == true
end

function MOD.SetVoteCounts(value)
    if not WildLootRollCharDB then return end
    WildLootRollCharDB.showVoteCounts = value and true or false
    QueueRefresh(false, true, false)
end

function MOD.GetVoteCounts()
    return WildLootRollCharDB and WildLootRollCharDB.showVoteCounts == true
end

function MOD.SetEditPreviews(value)
    if not WildLootRollCharDB then return end
    WildLootRollCharDB.showEditPreviews = value and true or false
    ApplyEditPreviews()
end

function MOD.GetEditPreviews()
    return WildLootRollCharDB and WildLootRollCharDB.showEditPreviews == true
end

function MOD.SetReceivedPreview(value)
    if not WildLootRollCharDB then return end
    WildLootRollCharDB.showReceivedPreview = value and true or false
    ApplyEditPreviews()
end

function MOD.GetReceivedPreview()
    return WildLootRollCharDB and WildLootRollCharDB.showReceivedPreview == true
end

function MOD.SetStackUpwards(value)
    if not WildLootRollCharDB then return end
    WildLootRollCharDB.stackUpwards = value and true or false
    PositionLootFrames()
    if RefreshPreviewLayout then RefreshPreviewLayout() end
end

function MOD.GetStackUpwards()
    return WildLootRollCharDB and WildLootRollCharDB.stackUpwards == true
end

function MOD.AdjustPreviewCount(delta)
    if not WildLootRollCharDB then return end
    WildLootRollCharDB.previewCount = math.floor(Clamp((WildLootRollCharDB.previewCount or defaults.previewCount) + delta, 1, 5, defaults.previewCount) + 0.5)
    if WildLootRollCharDB.showEditPreviews then EnsureNativePreviews() end
    ApplyEditPreviews()
    if RefreshPreviewLayout then RefreshPreviewLayout() end
end

-- Received-item recovery: do not depend on Blizzard creating an alert.
-- Keep native alerts and their positioning untouched; a separate visual-only
-- toast is used only when a confirmed local win has no visible native alert.
do
    local records, nativeAlerts, observed = {}, {}, setmetatable({}, {__mode="k"})
    local chatWins, chatReceipts, live = {}, {}, {}
    local hooked = {}
    local WAIT, MATCH, LIFE = 1.5, 15, 5
    local driver = CreateFrame("Frame")
    local WakeReceived
    local function ItemKey(link)
        return type(link) == "string" and (link:match("|H(item:[^|]+)|h") or link:match("^item:(%d+)") or GetItemIdentity(link)) or nil
    end
    local function Same(a, b)
        if a == b then return true end
        -- Full payloads distinguish variants. Fall back to the ID only when
        -- one source supplies a bare ID, not for two different full links.
        if not a or not b then return false end
        local ai = a:match("^item:(%d+)") or a
        local bi = b:match("^item:(%d+)") or b
        return ai == bi and (a == ai or b == bi)
    end
    local function Visible(frame)
        if not frame or not frame.IsVisible or not frame:IsVisible() then return false end
        if frame.GetEffectiveAlpha and frame:GetEffectiveAlpha() < 0.1 then return false end
        if frame.GetRect then
            local x,y,w,h = frame:GetRect()
            if not x or not y or not w or not h or w <= 0 or h <= 0 then return false end
            local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
            if (x+w)*ratio <= 0 or (y+h)*ratio <= 0 or x*ratio >= UIParent:GetWidth() or y*ratio >= UIParent:GetHeight() then return false end
        end
        return true
    end
    local function Place()
        for i, toast in ipairs(live) do
            local frame = toast.frame
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", popupAnchor, "CENTER", 0, RECEIVED_TOAST_CENTER_OFFSET_Y + (i-1)*96)
        end
    end
    local function ShowFallback(record, now)
        if editModeActive then return false end
        if WildLootRollCharDB and WildLootRollCharDB.enabled == false then return false end -- WildRolls switched off: native behaviour only
        if EUIOwnsLootPosition("AlertFrame") then return false end
        local frame = driver.free and table.remove(driver.free) or CreateReceivedPreview(true)
        frame:SetParent(UIParent)
        frame:SetFrameStrata("HIGH")
        frame:EnableMouse(false)
        frame:SetClampedToScreen(true)
        local link = record.link
        local name, quality, texture
        local info = GetItemInfo or (C_Item and C_Item.GetItemInfo)
        if type(info) == "function" then
            local ok,n,_,q,_,_,_,_,_,_,t = pcall(info, link)
            if ok then name, quality, texture = n,q,t end
        end
        if not texture then
            local getIcon = GetItemIcon or (C_Item and C_Item.GetItemIconByID)
            if type(getIcon) == "function" then
                local ok,t = pcall(getIcon, tonumber(GetItemIdentity(link) or link:match("item:(%d+)")))
                if ok then texture = t end
            end
        end
        frame.receivedIcon:SetTexture(texture or "Interface\\Icons\\INV_Misc_QuestionMark")
        name = name or link:match("|h%[(.-)%]|h") or ("Item " .. tostring(GetItemIdentity(link) or link:match("item:(%d+)") or "?"))
        frame.receivedName:SetText(name .. (record.quantity > 1 and (" x" .. record.quantity) or ""))
        local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
        if color then frame.receivedName:SetTextColor(color.r,color.g,color.b) else frame.receivedName:SetTextColor(1,1,1) end
        local atlas = ({[0]="white",[1]="white",[2]="green",[3]="blue",[4]="purple",[5]="orange"})[quality or 1]
        if frame.receivedBorder.SetAtlas then
            pcall(frame.receivedBorder.SetAtlas, frame.receivedBorder, "loottoast-itemborder-green", false)
            if atlas then pcall(frame.receivedBorder.SetAtlas, frame.receivedBorder, "loottoast-itemborder-" .. atlas, false) end
        end
        record.frame = frame
        live[#live+1] = {frame=frame, record=record, expires=now+LIFE}
        Place()
        frame:Show()
        return true
    end
    local function HideToast(i)
        local toast = table.remove(live, i)
        toast.frame:Hide()
        toast.frame:ClearAllPoints()
        toast.record.frame = nil
        -- Reuse the same artwork frame on subsequent wins.
        driver.free = driver.free or {}
        driver.free[#driver.free+1] = toast.frame
        Place()
    end
    local function NoteNative(frame, link)
        local key = ItemKey(link)
        if not frame or not key then return end
        local old = observed[frame]
        if old and Same(old.key,key) and not old.hidden and GetTime()-old.time<0.1 then return end
        observed[frame] = {key=key, time=GetTime(), seen=false}
        if WakeReceived then WakeReceived() end
    end
    local function Install()
        for _, name in ipairs({"LootWonAlertFrame_SetUp", "LootWonAlertFrame_ShowAlert"}) do
            if not hooked[name] and type(_G[name]) == "function" and type(hooksecurefunc) == "function" then
                local ok = pcall(hooksecurefunc, name, function(frame, link)
                    if (type(frame)=="table" or type(frame)=="userdata") and frame.IsVisible then NoteNative(frame, link) end
                end)
                hooked[name] = ok
            end
        end
    end
    local function ScanNative(now)
        local function Inspect(frame)
            if not frame or not frame.IsVisible then return end
            local link = frame.itemLink or frame.hyperlink or frame.itemHyperlink
            local key = ItemKey(link)
            local old = observed[frame]
            if key and (not old or not Same(old.key,key) or (old.hidden and Visible(frame))) then NoteNative(frame, link) end
            local info = observed[frame]
            if info then
                if Visible(frame) then
                    if not info.seen and now-info.time <= MATCH then
                        info.seen = true
                        nativeAlerts[#nativeAlerts+1] = {key=info.key,time=now}
                    end
                else
                    if info.seen then info.hidden = true end
                end
            end
        end
        for _, frame in ipairs(GetLootWonFrames()) do Inspect(frame) end
        for _, system in pairs({_G.LootAlertSystem, _G.LootWonAlertSystem}) do
            local pool = system.alertFramePool or system.framePool
            if pool and type(pool.EnumerateActive) == "function" then
                for frame in pool:EnumerateActive() do Inspect(frame) end
            end
        end
        for frame, info in pairs(observed) do
            Inspect(frame)
            if now-info.time > MATCH and not Visible(frame) then observed[frame] = nil end
        end
    end
    local function MatchNative()
        for _, native in ipairs(nativeAlerts) do
            if not native.used then
                for _, record in ipairs(records) do
                    if not record.native and Same(native.key,record.key) and native.time >= record.time-1 and native.time-record.time<=MATCH then
                        native.used, record.native = true,true
                        break
                    end
                end
            end
        end
    end
    local function Tick()
        local now = GetTime()
        if #records>0 or next(observed) then ScanNative(now); MatchNative() end
        for i=#live,1,-1 do
            local toast = live[i]
            if toast.record.native or now>=toast.expires then HideToast(i) end
        end
        for i=#records,1,-1 do
            if now-records[i].time > MATCH then table.remove(records,i) end
        end
        for _, record in ipairs(records) do
            if not record.native and not record.shown and now-record.time>=WAIT then
                record.shown = ShowFallback(record, now)
            end
        end
        for _, list in ipairs({nativeAlerts,chatWins,chatReceipts}) do
            for i=#list,1,-1 do if now-list[i].time>MATCH then table.remove(list,i) end end
        end
    end
    local function Confirm(link, quantity, source)
        local key=ItemKey(link)
        if not key then return end
        local now=GetTime()
        -- Pair independent sources once per win, not once per item ID.
        -- Two genuine wins of identical items must still produce two alerts.
        for _, record in ipairs(records) do
            if not record[source] and Same(key,record.key) and now-record.time<=MATCH then
                record[source]=true
                return
            end
        end
        local record={key=key,link=link,quantity=math.max(1, math.floor(Finite(quantity, 1))),time=now}
        record[source]=true
        records[#records+1]=record
        if WakeReceived then WakeReceived() end
    end
    -- Only three localized loot templates are used. Rebuild a pattern if
    -- its template changes; bound the cache in case another addon replaces it.
    local formatPatterns, formatPatternCount = {}, 0
    local function FormatMatches(message, template)
        if type(template)~="string" then return false end
        local pattern = formatPatterns[template]
        if pattern then return message:match(pattern)~=nil end
        local parts, pos = {"^"}, 1
        while pos<=#template do
            local a,b,kind=template:find("%%(%d*%$?[sd])",pos)
            local literal=template:sub(pos,a and a-1 or #template)
            parts[#parts+1]=literal:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])","%%%1")
            if not a then break end
            parts[#parts+1]=kind:sub(-1)=="d" and "%d+" or ".-"
            pos=b+1
        end
        parts[#parts+1]="$"
        pattern = table.concat(parts)
        if formatPatternCount >= 8 then
            formatPatterns, formatPatternCount = {}, 0
        end
        formatPatterns[template] = pattern
        formatPatternCount = formatPatternCount + 1
        return message:match(pattern)~=nil
    end
    local function Chat(message)
        if type(message)~="string" then return end
        local link=message:match("(|c%x%x%x%x%x%x%x%x|Hitem:.-|h.-|h|r)") or message:match("(|Hitem:.-|h.-|h)")
        local key=ItemKey(link)
        if not key then return end
        local now=GetTime()
        local win=FormatMatches(message,_G.LOOT_ROLL_YOU_WON)
        local receipt=FormatMatches(message,_G.LOOT_ITEM_SELF) or FormatMatches(message,_G.LOOT_ITEM_SELF_MULTIPLE)
        if not win and not receipt then return end
        local own, opposite=win and chatWins or chatReceipts, win and chatReceipts or chatWins
        local quantity=tonumber(message:match("|h|rx(%d+)")) or 1
        for i, other in ipairs(opposite) do
            if Same(key,other.key) and now-other.time<=MATCH then
                table.remove(opposite,i)
                Confirm(link,win and other.quantity or quantity,"chat")
                return
            end
        end
        own[#own+1]={key=key,time=now,quantity=quantity}
        if WakeReceived then WakeReceived() end
    end
    for _, event in ipairs({"ADDON_LOADED","PLAYER_ENTERING_WORLD","LOOT_ITEM_ROLL_WON","CHAT_MSG_LOOT"}) do
        pcall(driver.RegisterEvent,driver,event)
    end
    driver:SetScript("OnEvent",function(_,event,arg,quantity)
        if not Enabled() then return end
        if event=="ADDON_LOADED" or event=="PLAYER_ENTERING_WORLD" then Install()
        elseif event=="LOOT_ITEM_ROLL_WON" then Confirm(arg,quantity,"event")
        elseif event=="CHAT_MSG_LOOT" then Chat(arg) end
    end)
    local elapsed=0
    local running = false
    local function HasWork()
        if #records>0 or #live>0 or #nativeAlerts>0 or #chatWins>0 or #chatReceipts>0 then return true end
        local now = GetTime()
        for _, info in pairs(observed) do
            if now-info.time <= MATCH then return true end
        end
        return false
    end
    local function Update(_,dt)
        if not editModeReady or not Enabled() then return end
        elapsed=elapsed+dt
        if elapsed<0.15 then return end
        elapsed=0
        SafeCall("received alerts", Tick)
        if not HasWork() then
            running = false
            driver:SetScript("OnUpdate", nil)
        end
    end
    WakeReceived = function()
        if not Enabled() or running then return end
        running, elapsed = true, 0
        driver:SetScript("OnUpdate", Update)
    end
end
