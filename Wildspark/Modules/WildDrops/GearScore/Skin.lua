-- Skin.lua - GearScore (Forever)
-- Interface entièrement personnalisée, sans modèle Blizzard : palette sobre tirée
-- de l'icône, fenêtres arrondies en 9-slice, animations courtes et discrètes.
-- Textures : Media/UI (blanches, teintées à l'exécution).

local addonName, addonNS = ...
local NS = addonNS.WildInfoGearScore

local S = {}
NS.Skin = S

local WHITE = "Interface\\Buttons\\WHITE8x8"
local MEDIA = "Interface\\AddOns\\WildSpark\\Modules\\WildDrops\\GearScore\\Media\\UI\\"
S.MEDIA = MEDIA

-- =========================================================
-- PALETTE
-- =========================================================
local function hex(h, a)
  return {
    tonumber(h:sub(2, 3), 16) / 255,
    tonumber(h:sub(4, 5), 16) / 255,
    tonumber(h:sub(6, 7), 16) / 255,
    a or 1,
  }
end

local C = {
  bg1     = hex("#141C28"), -- fenêtre, haut
  bg2     = hex("#0D131C"), -- fenêtre, bas
  card1   = hex("#18212E"), -- section, haut
  card2   = hex("#151D29"), -- section, bas
  well    = hex("#0B1018"), -- creux (sélecteurs, interrupteur éteint)
  border  = hex("#2A3647"),
  hover   = hex("#44597A"),
  accent  = hex("#5AA5E6"), -- le bleu de l'icône, désaturé
  accent2 = hex("#3F83C4"),
  title   = hex("#A9C6E3"),
  text    = hex("#E2E8F0"),
  muted   = hex("#8A98AA"),
  dim     = hex("#5C6A7C"),
  enchant = hex("#7CC790"),
}
S.C = C

local function color(t, a) return t[1], t[2], t[3], a or t[4] end
S.Color = color

local function lerp(a, b, p) return a + (b - a) * p end

local function lerpColor(c1, c2, p)
  return lerp(c1[1], c2[1], p), lerp(c1[2], c2[2], p), lerp(c1[3], c2[3], p), lerp(c1[4] or 1, c2[4] or 1, p)
end
S.LerpColor = lerpColor

-- Dégradé c1 -> c2, de haut en bas (de gauche à droite si horizontal).
local function gradient(tex, c1, c2, horizontal, keepTexture)
  if not keepTexture then tex:SetTexture(WHITE) end
  tex:SetVertexColor(1, 1, 1, 1)
  local orientation = horizontal and "HORIZONTAL" or "VERTICAL"
  local a, b = c1, c2
  if not horizontal then a, b = c2, c1 end -- VERTICAL va de bas en haut
  if tex.SetGradient then
    local function col(c) return { r = c[1], g = c[2], b = c[3], a = c[4] or 1 } end
    if pcall(tex.SetGradient, tex, orientation, col(a), col(b)) then return end
  end
  tex:SetVertexColor(color(c1))
end

-- =========================================================
-- THÈMES
-- =========================================================
-- « default » : l'interface de l'addon (ci-dessus). « forever » : l'interface de
-- base du jeu, comme Dungeon Quests Forever : fenêtre à portrait, parchemin,
-- zone sombre bordée d'or, cases, boutons et fenêtres de dialogue du jeu.
-- Le thème est appliqué avant la création de la fenêtre ; en changer recharge
-- l'interface. La palette est modifiée sur place (les modules gardent C).
local FOREVER = {
  title  = { 1, 0.82, 0, 1 },    -- le jaune du jeu (GameFontNormal)
  text   = { 1, 1, 1, 1 },
  muted  = { 0.66, 0.62, 0.52, 1 },
  dim    = { 0.72, 0.68, 0.58, 1 },
  border = { 0.6, 0.5, 0.2, 1 },
  hover  = { 1, 0.82, 0, 1 },
  accent = { 1, 0.82, 0, 1 },
}

function S.ApplyTheme(theme)
  S.FOREVER = theme == "forever"
  if not S.FOREVER then return end
  for key, col in pairs(FOREVER) do
    local t = C[key]
    t[1], t[2], t[3], t[4] = col[1], col[2], col[3], col[4]
  end
end

-- Couleur au format |cffRRGGBB.
function S.Hex(t)
  return string.format("|cff%02x%02x%02x", t[1] * 255, t[2] * 255, t[3] * 255)
end

-- Fond sombre à fine bordure dorée du jeu (petits panneaux, menus).
local SMALL = {
  bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
  edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
  tile = true, tileSize = 32, edgeSize = 16,
  insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local function backdrop(f, def)
  if not f.SetBackdrop then
    if not (Mixin and BackdropTemplateMixin) then return end
    Mixin(f, BackdropTemplateMixin)
    f:HookScript("OnSizeChanged", f.OnBackdropSizeChanged)
  end
  f:SetBackdrop(def)
  f:SetBackdropColor(1, 1, 1, 1)
  f:SetBackdropBorderColor(1, 1, 1, 1)
end

-- =========================================================
-- ANIMATIONS
-- =========================================================
local ease = {
  linear = function(p) return p end,
  outCubic = function(p) return 1 - (1 - p) ^ 3 end,
  inOutCubic = function(p) return p < 0.5 and 4 * p ^ 3 or 1 - (-2 * p + 2) ^ 3 / 2 end,
}

local tweens, running = {}, {}
local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(self, elapsed)
  -- copie : les rappels peuvent lancer ou remplacer des animations
  wipe(running)
  for key, t in pairs(tweens) do running[key] = t end
  for key, t in pairs(running) do
    if tweens[key] == t then
      t.t = t.t + elapsed
      local p = math.min(1, t.t / t.dur)
      t.set(lerp(t.from, t.to, t.ease(p)), p)
      if p >= 1 and tweens[key] == t then
        tweens[key] = nil
        if t.done then t.done() end
      end
    end
  end
  if not next(tweens) then self:Hide() end
end)

-- S.Tween(clé, { dur, from, to, ease, set(valeur, p), done }) ; même clé = remplace.
function S.Tween(key, a)
  a.t, a.dur = 0, a.dur or 0.2
  a.ease = ease[a.ease or "outCubic"]
  tweens[key] = a
  driver:Show()
end

function S.StopTween(key) tweens[key] = nil end

function S.FadeTo(region, alpha, dur, done)
  S.Tween(region, { dur = dur or 0.15, from = region:GetAlpha(), to = alpha,
    set = function(v) region:SetAlpha(v) end, done = done })
end

function S.HoverFade(frame, region, alpha)
  region:SetAlpha(0)
  frame:HookScript("OnEnter", function() S.FadeTo(region, alpha or 1, 0.1) end)
  frame:HookScript("OnLeave", function() S.FadeTo(region, 0, 0.2) end)
end

-- =========================================================
-- POLICE ET TEXTE
-- =========================================================
-- Police du jeu de la langue choisie : une langue forcée dans les options peut
-- demander un autre alphabet que celui du client (NS.FontPath).
local fonts = {}

function S.Font(size)
  if not fonts[size] then
    local f = CreateFont("GearscoreForeverFont" .. size)
    f:SetFont(NS.FontPath(), size, "")
    f:SetShadowColor(0, 0, 0, 0.8)
    f:SetShadowOffset(1, -1)
    fonts[size] = f
  end
  return fonts[size]
end

-- Copie d'un objet police (couleur et ombre comprises) avec un autre fichier
-- de police : pour écrire le nom d'une langue dans son propre alphabet.
local fontCopies, fontCount = {}, 0
function S.FontWithFile(base, path)
  local _, size, flags = base:GetFont()
  local key = tostring(base) .. path
  if not fontCopies[key] then
    fontCount = fontCount + 1
    local f = CreateFont("GearscoreForeverFontCopy" .. fontCount)
    f:CopyFontObject(base)
    f:SetFont(path, size or 12, flags or "")
    fontCopies[key] = f
  end
  return fontCopies[key]
end

function S.Text(parent, size, col, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  fs:SetFontObject(S.Font(size or 12))
  fs:SetTextColor(color(C[col or "text"]))
  fs:SetJustifyH("LEFT")
  return fs
end

-- =========================================================
-- BOÎTES ARRONDIES
-- =========================================================
local POINTS = {
  { "TOPLEFT", "TOP" }, { "TOP", "TOP" }, { "TOPRIGHT", "TOP" },
  { "LEFT", "MID" }, { "CENTER", "MID" }, { "RIGHT", "MID" },
  { "BOTTOMLEFT", "BOTTOM" }, { "BOTTOM", "BOTTOM" }, { "BOTTOMRIGHT", "BOTTOM" },
}

-- Texture carrée de `size` px, coins de `margin` px, affichés sur `cs` px.
-- anchor : cadre sur lequel les textures se posent (f par défaut).
local function slice9(f, file, size, margin, cs, layer, sub, anchor)
  anchor = anchor or f
  local m = margin / size
  local u = { 0, m, 1 - m, 1 }
  local tex = {}
  for i, p in ipairs(POINTS) do
    local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
    local t = f:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(file)
    t:SetTexCoord(u[col + 1], u[col + 2], u[row + 1], u[row + 2])
    t.row = p[2]
    tex[p[1]] = t
  end
  for _, k in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
    tex[k]:SetSize(cs, cs)
    tex[k]:SetPoint(k, anchor)
  end
  tex.TOP:SetPoint("TOPLEFT", tex.TOPLEFT, "TOPRIGHT")
  tex.TOP:SetPoint("BOTTOMRIGHT", tex.TOPRIGHT, "BOTTOMLEFT")
  tex.BOTTOM:SetPoint("TOPLEFT", tex.BOTTOMLEFT, "TOPRIGHT")
  tex.BOTTOM:SetPoint("BOTTOMRIGHT", tex.BOTTOMRIGHT, "BOTTOMLEFT")
  tex.LEFT:SetPoint("TOPLEFT", tex.TOPLEFT, "BOTTOMLEFT")
  tex.LEFT:SetPoint("BOTTOMRIGHT", tex.BOTTOMLEFT, "TOPRIGHT")
  tex.RIGHT:SetPoint("TOPLEFT", tex.TOPRIGHT, "BOTTOMLEFT")
  tex.RIGHT:SetPoint("BOTTOMRIGHT", tex.BOTTOMRIGHT, "TOPRIGHT")
  tex.CENTER:SetPoint("TOPLEFT", tex.TOPLEFT, "BOTTOMRIGHT")
  tex.CENTER:SetPoint("BOTTOMRIGHT", tex.BOTTOMRIGHT, "TOPLEFT")
  return tex
end

-- Deux jeux de textures, affichés au pixel près : rayon 10 ou rayon 6.
local ROUND = {
  [10] = { fill = "Round10Fill", edge = "Round10Edge", size = 64, margin = 16 },
  [6] = { fill = "Round6Fill", edge = "Round6Edge", size = 32, margin = 8 },
}

local function setBorderColor(f, r, g, b, a)
  for _, t in pairs(f.edge) do t:SetVertexColor(r, g, b, a or 1) end
end

-- Fond en dégradé (top -> bottom) et bordure de 1 px (border = false : aucune).
function S.Rounded(f, radius, top, bottom, border)
  local r = ROUND[radius]
  for _, t in pairs(slice9(f, MEDIA .. r.fill, r.size, r.margin, r.margin, "BACKGROUND", -7)) do
    if t.row == "TOP" then t:SetVertexColor(color(top))
    elseif t.row == "BOTTOM" then t:SetVertexColor(color(bottom))
    else gradient(t, top, bottom, false, true) end
  end
  if border ~= false then
    f.edge = slice9(f, MEDIA .. r.edge, r.size, r.margin, r.margin, "BORDER", 1)
    f.SetBorderColor = setBorderColor
    f:SetBorderColor(color(border or C.border))
  end
  return f
end

-- Ombre douce autour d'un cadre.
function S.Shadow(f, size, alpha)
  local holder = CreateFrame("Frame", nil, f)
  holder:SetPoint("TOPLEFT", -size, size)
  holder:SetPoint("BOTTOMRIGHT", size, -size)
  holder:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
  for _, t in pairs(slice9(holder, MEDIA .. "Shadow", 64, 16, size * 16 / 12, "BACKGROUND", -8)) do
    t:SetVertexColor(0, 0, 0, alpha)
  end
  return holder
end

-- Filet de 1 px qui s'estompe sur les deux côtés.
function S.Rule(parent, col, alpha)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetHeight(1)
  local c1, c2 = { col[1], col[2], col[3], 0 }, { col[1], col[2], col[3], alpha or 1 }
  local l = holder:CreateTexture(nil, "ARTWORK")
  l:SetPoint("TOPLEFT")
  l:SetPoint("BOTTOMRIGHT", holder, "BOTTOM")
  gradient(l, c1, c2, true)
  local r = holder:CreateTexture(nil, "ARTWORK")
  r:SetPoint("TOPLEFT", holder, "TOP")
  r:SetPoint("BOTTOMRIGHT")
  gradient(r, c2, c1, true)
  return holder
end

-- =========================================================
-- FENÊTRE
-- =========================================================
local function restoreHome(f)
  local h = f.home
  if not h then return end
  f:ClearAllPoints()
  f:SetPoint(h[1], h[2], h[3], h[4], h[5])
end

-- Réduit la fenêtre si elle dépasse la hauteur de l'écran. Les décalages de
-- `home` sont dans l'échelle de la fenêtre : convertis pour qu'elle ne bouge pas.
function S.FitScreen(f)
  local old = f:GetScale()
  -- f.baseScale : taille voulue de la fenêtre (1 = 100 %), réduite encore si besoin
  local base = f.baseScale or 1
  local scale = math.max(0.6 * base, math.min(base, (UIParent:GetHeight() - 16) / f:GetHeight()))
  if math.abs(scale - old) < 0.001 then return end
  f:SetScale(scale)
  local h = f.home
  h[4], h[5] = h[4] * old / scale, h[5] * old / scale
  restoreHome(f)
end

local function animateOpen(f)
  -- réouverture pendant la fermeture : on repart de l'opacité courante
  local from = f.closing and f:GetAlpha() or 0
  f.closing = nil
  f:SetAlpha(from) -- évite une image pleine opacité avant la première étape
  S.Tween(f, { dur = 0.18, from = from, to = 1, set = function(v)
    local h = f.home
    f:SetAlpha(v)
    f:ClearAllPoints()
    f:SetPoint(h[1], h[2], h[3], h[4], h[5] - 8 * (1 - v))
  end })
end

function S.Close(f)
  if not f:IsShown() or f.closing then return end
  f.closing = true
  S.Tween(f, { dur = 0.12, from = 0, to = 1, ease = "linear", set = function(v)
    local h = f.home
    f:SetAlpha(1 - v)
    f:ClearAllPoints()
    f:SetPoint(h[1], h[2], h[3], h[4], h[5] - 5 * v)
  end, done = function() f:Hide() end })
end

function S.Toggle(f)
  if not f:IsShown() then f:Show()
  elseif f.closing then animateOpen(f)
  else S.Close(f) end
end

local function CloseButton(parent, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(24, 24)
  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetTexture(MEDIA .. "Disc")
  bg:SetVertexColor(1, 1, 1, 0.07)
  S.HoverFade(b, bg)
  local x = b:CreateTexture(nil, "ARTWORK")
  x:SetSize(14, 14)
  x:SetPoint("CENTER")
  x:SetTexture(MEDIA .. "Close")
  x:SetVertexColor(color(C.muted))
  b:HookScript("OnEnter", function() x:SetVertexColor(color(C.text)) end)
  b:HookScript("OnLeave", function() x:SetVertexColor(color(C.muted)) end)
  b:SetScript("OnClick", onClick)
  return b
end

-- Fenêtre déplaçable par glisser, ancrée par le haut ; Échap la cache.
local function movable(f)
  f:SetFrameStrata("DIALOG")
  f:SetFrameLevel(10)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f.home = { "TOP", UIParent, "TOP", 0, -130 }
  restoreHome(f)

  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self)
    S.StopTween(self)
    self.closing = nil
    self:SetAlpha(1)
    restoreHome(self)
    self:StartMoving()
  end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    self.home = { "TOPLEFT", UIParent, "BOTTOMLEFT", self:GetLeft(), self:GetTop() }
    restoreHome(self)
  end)
  f:HookScript("OnShow", animateOpen)
  -- Échap cache directement la fenêtre : on remet tout d'aplomb.
  f:HookScript("OnHide", function(self)
    S.StopTween(self)
    self.closing = nil
    self:SetAlpha(1)
    restoreHome(self)
  end)
end

-- Thème Forever : la fenêtre à portrait du jeu, comme Dungeon Quests Forever :
-- l'icône de l'addon dans le rond, le titre dans la bande du haut, la croix
-- rouge, le parchemin et une zone sombre bordée d'or pour le contenu.
-- f.top : hauteur au-dessus du contenu. f.titleBar : rangée sous le titre, à
-- droite du portrait (contrôles).
S.FOREVER_TOP = 62

local function atlasExists(name)
  return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

local function gameWindow(name, width, height, title, icon)
  local ok, f = pcall(CreateFrame, "Frame", name, UIParent, "PortraitFrameTemplate")
  if not ok or not f then -- (modèle absent : boîte de dialogue à bordure dorée)
    f = CreateFrame("Frame", name, UIParent)
    backdrop(f, SMALL)
    f.CloseButton = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.CloseButton:SetPoint("TOPRIGHT", -4, -4)
  end
  f:SetSize(width, height)
  f.top = S.FOREVER_TOP

  -- portrait : l'icône de l'addon, découpée en rond
  local tex = (f.PortraitContainer and f.PortraitContainer.portrait) or f.portrait
  if not tex then
    tex = f:CreateTexture(nil, "OVERLAY")
    tex:SetSize(58, 58)
    tex:SetPoint("TOPLEFT", -5, 7)
  end
  tex:SetTexture(icon)
  if tex.SetMask then pcall(tex.SetMask, tex, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end

  -- titre dans la bande du haut
  f.title = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
  if not f.title then
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOP", 0, -5)
  end
  f.title:SetText(title or "")

  -- page de parchemin, puis la zone sombre bordée d'or du contenu
  local page = f:CreateTexture(nil, "BACKGROUND", nil, 2)
  page:SetPoint("TOPLEFT", 6, -S.FOREVER_TOP + 2)
  page:SetPoint("BOTTOMRIGHT", -6, 6)
  if atlasExists("spellbook-background-evergreen-left") then
    page:SetAtlas("spellbook-background-evergreen-left")
  else
    page:SetTexture("Interface\\Spellbook\\Spellbook-Page-1")
    page:SetTexCoord(0, 0.86, 0, 0.9)
  end
  local inset = CreateFrame("Frame", nil, f)
  inset:SetPoint("TOPLEFT", 8, -S.FOREVER_TOP)
  inset:SetPoint("BOTTOMRIGHT", -8, 8)
  for _, t in pairs(slice9(f, MEDIA .. "Round10Fill", 64, 16, 8, "BACKGROUND", 3, inset)) do
    t:SetVertexColor(0.03, 0.025, 0.02, 0.88)
  end
  for _, t in pairs(slice9(f, MEDIA .. "Round10Edge", 64, 16, 8, "BACKGROUND", 4, inset)) do
    t:SetVertexColor(0.6, 0.5, 0.2, 0.9)
  end

  -- rangée sous le titre, à droite du portrait
  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT", 60, -24)
  bar:SetPoint("TOPRIGHT", -8, -24)
  bar:SetHeight(S.FOREVER_TOP - 26)
  f.titleBar = bar

  -- la croix du modèle passe par HideUIPanel : on garde notre fermeture animée
  f.close = f.CloseButton
  f.close:SetScript("OnClick", function() S.Close(f) end)

  movable(f)
  f:Hide()
  return f
end

-- Fenêtre arrondie, déplaçable, ancrée par le haut (son bord haut ne bouge pas
-- quand sa hauteur change). title / icon : thème Forever seulement.
function S.Window(name, width, height, title, icon)
  if S.FOREVER then return gameWindow(name, width, height, title, icon) end
  local f = CreateFrame("Frame", name, UIParent)
  f:SetSize(width, height)
  f.top = 0

  S.Shadow(f, 18, 0.55)
  S.Rounded(f, 10, C.bg1, C.bg2)
  for _, t in pairs(slice9(f, MEDIA .. "InnerGlow", 128, 32, 32, "BACKGROUND", -5)) do
    t:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.05)
  end

  f.close = CloseButton(f, function() S.Close(f) end)
  f.close:SetPoint("TOPRIGHT", -8, -8)

  movable(f)
  f:Hide()
  return f
end

-- =========================================================
-- SECTION REPLIABLE
-- =========================================================
local SECTION_HEADER = 30

-- bodyHeight : hauteur du contenu. isOpen() / setOpen(bool) : état mémorisé.
-- onStep() est appelé à chaque image de l'animation.
function S.Section(parent, text, bodyHeight, isOpen, setOpen, onStep)
  local s = CreateFrame("Frame", nil, parent)
  if S.FOREVER then
    backdrop(s, SMALL) -- petit panneau sombre à fine bordure dorée
  else
    S.Rounded(s, 6, C.card1, C.card2)
  end

  local header = CreateFrame("Button", nil, s)
  header:SetPoint("TOPLEFT")
  header:SetPoint("TOPRIGHT")
  header:SetHeight(SECTION_HEADER)

  local chevron = header:CreateTexture(nil, "ARTWORK")
  chevron:SetSize(14, 14)
  chevron:SetPoint("LEFT", 9, 0)
  if S.FOREVER then -- bouton + / - du jeu
    chevron:SetSize(16, 16)
  else
    chevron:SetTexture(MEDIA .. "Chevron")
    chevron:SetVertexColor(color(C.dim))
  end

  local label = S.Text(header, 12, "title")
  label:SetPoint("LEFT", chevron, "RIGHT", 5, 0)
  label:SetText(text)

  header:SetScript("OnEnter", function()
    label:SetTextColor(color(C.text))
    if not S.FOREVER then chevron:SetVertexColor(color(C.accent)) end
  end)
  header:SetScript("OnLeave", function()
    label:SetTextColor(color(C.title))
    if not S.FOREVER then chevron:SetVertexColor(color(C.dim)) end
  end)
  if S.FOREVER then
    local glow = header:CreateTexture(nil, "HIGHLIGHT")
    glow:SetPoint("TOPLEFT", chevron, "TOPLEFT")
    glow:SetPoint("BOTTOMRIGHT", chevron, "BOTTOMRIGHT")
    glow:SetTexture("Interface\\Buttons\\UI-PlusButton-Hilight")
    glow:SetBlendMode("ADD")
  end

  local body = CreateFrame("Frame", nil, s)
  body:SetPoint("TOPLEFT", header, "BOTTOMLEFT")
  body:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT")
  if body.SetClipsChildren then pcall(body.SetClipsChildren, body, true) end
  s.body = body

  local shown = isOpen() and 1 or 0
  local function apply(p)
    shown = p
    if S.FOREVER then
      chevron:SetTexture(p > 0.5 and "Interface\\Buttons\\UI-MinusButton-Up"
        or "Interface\\Buttons\\UI-PlusButton-Up")
    else
      chevron:SetRotation(math.rad(90) * (1 - p)) -- bas = ouvert, droite = replié
    end
    body:SetHeight(math.max(0.01, bodyHeight * p))
    body:SetAlpha(p)
    body:SetShown(p > 0.01)
    s:SetHeight(SECTION_HEADER + bodyHeight * p)
  end
  apply(shown)

  -- contenu de hauteur variable (contrôle des enchantements) : l'appelant
  -- remet ensuite la fenêtre en page
  function s:SetBodyHeight(h)
    if h == bodyHeight then return end
    bodyHeight = h
    apply(shown)
  end

  header:SetScript("OnClick", function()
    local open = not isOpen()
    setOpen(open)
    S.Tween(s, { dur = 0.22, from = shown, to = open and 1 or 0, ease = "inOutCubic", set = function(v)
      apply(v)
      onStep()
    end })
  end)
  return s
end

-- =========================================================
-- COMMANDES
-- =========================================================
-- Interrupteur 32 x 16. Sans souris : c'est la ligne qui reçoit le clic.
-- onStep(p) : 0 = éteint, 1 = allumé, à chaque image.
-- Thème Forever : la case à cocher du jeu ; elle s'allume au survol de la ligne.
local function gameCheck(parent, onStep)
  local w = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  w:SetSize(26, 26)
  w:EnableMouse(false)
  if w.text then w.text:SetText("") end
  if w.Text then w.Text:SetText("") end
  parent:HookScript("OnEnter", function() w:LockHighlight() end)
  parent:HookScript("OnLeave", function() w:UnlockHighlight() end)
  function w:SetOn(on)
    self:SetChecked(on and true or false)
    if onStep then onStep(on and 1 or 0) end
  end
  return w
end

function S.Switch(parent, onStep)
  if S.FOREVER then return gameCheck(parent, onStep) end
  local w = CreateFrame("Frame", nil, parent)
  w:SetSize(32, 16)

  local track = w:CreateTexture(nil, "ARTWORK", nil, 0)
  track:SetAllPoints()
  track:SetTexture(MEDIA .. "PillFill")
  local edge = w:CreateTexture(nil, "ARTWORK", nil, 1)
  edge:SetAllPoints()
  edge:SetTexture(MEDIA .. "PillEdge")
  local knob = w:CreateTexture(nil, "ARTWORK", nil, 2)
  knob:SetSize(12, 12)
  knob:SetTexture(MEDIA .. "Disc")

  local shown
  local function apply(p)
    shown = p
    knob:ClearAllPoints()
    knob:SetPoint("LEFT", 2 + 16 * p, 0)
    track:SetVertexColor(lerpColor(C.well, C.accent2, p))
    edge:SetVertexColor(lerpColor(C.border, C.accent, p))
    knob:SetVertexColor(lerpColor(C.muted, C.text, p))
    if onStep then onStep(p) end
  end

  function w:SetOn(on, animate)
    local to = on and 1 or 0
    if shown == to then return end
    if animate and shown then
      S.Tween(self, { dur = 0.16, from = shown, to = to, set = apply })
    else
      S.StopTween(self)
      apply(to)
    end
  end
  return w
end

-- Bouton arrondi. primary : fond bleu.
function S.Button(parent, text, width, onClick, primary)
  if S.FOREVER then -- le bouton rouge du jeu
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(text)
    b.text = b:GetFontString()
    b:SetScript("OnClick", onClick)
    return b
  end
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width, 24)
  S.Rounded(b, 6,
    primary and C.accent2 or C.card1,
    primary and hex("#336DA6") or C.card2,
    primary and C.accent or C.border)
  local wash = b:CreateTexture(nil, "ARTWORK")
  wash:SetPoint("TOPLEFT", 2, -2)
  wash:SetPoint("BOTTOMRIGHT", -2, 2)
  wash:SetColorTexture(1, 1, 1, 0.06)
  S.HoverFade(b, wash)
  b.text = S.Text(b, 12)
  b.text:SetPoint("CENTER")
  b.text:SetText(text)
  if not primary then
    b:HookScript("OnEnter", function(self) self:SetBorderColor(color(C.hover)) end)
    b:HookScript("OnLeave", function(self) self:SetBorderColor(color(C.border)) end)
  end
  b:SetScript("OnMouseDown", function(self) self.text:SetPoint("CENTER", 0, -1) end)
  b:SetScript("OnMouseUp", function(self) self.text:SetPoint("CENTER") end)
  b:SetScript("OnClick", onClick)
  return b
end

-- Sélecteur à choix unique : le repère glisse sous l'option choisie.
-- options = { { value = ..., label = ... }, ... }
-- Thème Forever : une rangée de boutons du jeu, le choix courant allumé.
local function gameSegmented(parent, options, segWidth, onSelect)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(segWidth * #options, 22)
  local buttons, current = {}, nil
  for i, o in ipairs(options) do
    local b = S.Button(f, o.label, segWidth - 2, function()
      if o.value ~= current then onSelect(o.value) end
    end)
    b:SetPoint("LEFT", (i - 1) * segWidth + 1, 0)
    buttons[o.value] = b
  end
  function f:SetValue(value)
    current = value
    for v, b in pairs(buttons) do
      if v == value then
        b:LockHighlight()
        b:SetNormalFontObject(GameFontHighlight)
      else
        b:UnlockHighlight()
        b:SetNormalFontObject(GameFontNormal)
      end
    end
  end
  return f
end

function S.Segmented(parent, options, segWidth, onSelect)
  if S.FOREVER then return gameSegmented(parent, options, segWidth, onSelect) end
  local h = 24
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(segWidth * #options, h)
  S.Rounded(f, 6, C.well, C.well)

  local marker = CreateFrame("Frame", nil, f)
  marker:SetSize(segWidth - 4, h - 4)
  S.Rounded(marker, 6, C.card1, C.card2, C.hover)

  local buttons = {}
  local current
  local x = 0
  local function place(v)
    x = v
    marker:ClearAllPoints()
    marker:SetPoint("LEFT", v + 2, 0)
  end

  local function paint()
    for value, b in pairs(buttons) do
      b.text:SetTextColor(color(value == current and C.text or C.muted))
    end
  end

  function f:SetValue(value, animate)
    if value == current then return end
    current = value
    for i, o in ipairs(options) do
      if o.value == value then
        local to = (i - 1) * segWidth
        if animate then
          S.Tween(marker, { dur = 0.18, from = x, to = to, set = place })
        else
          S.StopTween(marker)
          place(to)
        end
      end
    end
    paint()
  end

  for i, o in ipairs(options) do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(segWidth, h)
    b:SetPoint("LEFT", (i - 1) * segWidth, 0)
    b:SetFrameLevel(marker:GetFrameLevel() + 1)
    b.text = S.Text(b, 11, "muted")
    b.text:SetPoint("CENTER")
    b.text:SetText(o.label)
    b:SetScript("OnEnter", function(self) self.text:SetTextColor(color(C.text)) end)
    b:SetScript("OnLeave", paint)
    b:SetScript("OnClick", function()
      if o.value ~= current then onSelect(o.value) end
    end)
    buttons[o.value] = b
  end
  return f
end

-- Question posée par-dessus une fenêtre : voile sombre et petite carte.
-- Renvoie un objet avec :Ask(texte, onAccept, onCancel).
function S.Confirm(window, acceptLabel, cancelLabel)
  if S.FOREVER then -- la fenêtre de dialogue du jeu
    local onAccept, onCancel
    StaticPopupDialogs.GEARSCOREFOREVER_CONFIRM = {
      text = "", button1 = acceptLabel, button2 = cancelLabel,
      OnAccept = function() if onAccept then onAccept() end end,
      OnCancel = function() if onCancel then onCancel() end end,
      timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
    local dialog = {}
    function dialog:Ask(text, acceptFn, cancelFn)
      onAccept, onCancel = acceptFn, cancelFn
      StaticPopupDialogs.GEARSCOREFOREVER_CONFIRM.text = text
      StaticPopup_Show("GEARSCOREFOREVER_CONFIRM")
    end
    return dialog
  end
  local veil = CreateFrame("Frame", nil, window)
  veil:SetAllPoints()
  veil:SetFrameLevel(window:GetFrameLevel() + 40)
  veil:EnableMouse(true)
  local black = { 0, 0, 0, 0.55 }
  S.Rounded(veil, 10, black, black, false)

  local card = CreateFrame("Frame", nil, veil)
  card:SetSize(300, 104)
  card:SetFrameLevel(veil:GetFrameLevel() + 2)
  S.Shadow(card, 12, 0.5)
  S.Rounded(card, 10, C.bg1, C.bg2, C.hover)

  local msg = S.Text(card, 12)
  msg:SetPoint("TOPLEFT", 18, -18)
  msg:SetPoint("TOPRIGHT", -18, -18)
  msg:SetJustifyH("CENTER")

  local onAccept, onCancel
  -- L'action part pendant le clic : ReloadUI() est protégé et refusé s'il est
  -- appelé plus tard (fin de l'animation).
  local function dismiss(fn)
    if fn then fn() end
    S.FadeTo(veil, 0, 0.12, function() veil:Hide() end)
  end
  local accept = S.Button(card, acceptLabel, 110, function() dismiss(onAccept) end, true)
  accept:SetPoint("BOTTOMRIGHT", card, "BOTTOM", -4, 16)
  local cancel = S.Button(card, cancelLabel, 110, function() dismiss(onCancel) end)
  cancel:SetPoint("BOTTOMLEFT", card, "BOTTOM", 4, 16)

  -- Fenêtre fermée pendant la question (Échap) : vaut annulation.
  veil:SetScript("OnHide", function(self)
    S.StopTween(self)
    self:SetAlpha(1)
  end)
  window:HookScript("OnHide", function()
    if veil:IsShown() then
      veil:Hide()
      if onCancel then onCancel() end
    end
  end)
  veil:Hide()

  local dialog = {}
  function dialog:Ask(text, acceptFn, cancelFn)
    onAccept, onCancel = acceptFn, cancelFn
    msg:SetText(text)
    veil:SetAlpha(0)
    veil:Show()
    S.Tween(veil, { dur = 0.16, from = 0, to = 1, set = function(v)
      veil:SetAlpha(v)
      card:ClearAllPoints()
      card:SetPoint("CENTER", 0, -6 * (1 - v))
    end })
  end
  return dialog
end

-- =========================================================
-- MENU DÉROULANT
-- =========================================================
-- Bouton avec une flèche qui pivote, menu qui glisse et apparaît en fondu ;
-- un clic ailleurs le ferme. options = { { value = ..., label = ... }, ... }
-- getValue() : choix courant. onSelect(value) : choix d'une autre option.
local MENU_ROW, MENU_PAD = 22, 5

function S.Dropdown(parent, options, width, getValue, onSelect)
  local b = S.Button(parent, "", width)
  b.text:ClearAllPoints()
  b.text:SetPoint("CENTER", -7, 0)
  if not S.FOREVER then
    b:SetScript("OnMouseDown", nil)
    b:SetScript("OnMouseUp", nil)
  end

  local arrow = b:CreateTexture(nil, "OVERLAY")
  arrow:SetSize(12, 12)
  arrow:SetPoint("RIGHT", -8, 0)
  arrow:SetTexture(MEDIA .. "Chevron") -- pointe vers le bas
  arrow:SetVertexColor(color(S.FOREVER and C.title or C.muted))
  local angle = 0
  local function turn(to)
    S.Tween(arrow, { dur = 0.18, from = angle, to = to, set = function(v)
      angle = v
      arrow:SetRotation(math.rad(v))
    end })
  end

  local menu, catcher, rows

  -- o.font : fichier de police propre à l'option (nom d'une langue écrit
  -- dans son alphabet). Thème Forever : le bouton du jeu change d'objet
  -- police au survol, on remplace donc ses objets police.
  local baseNormal = S.FOREVER and b:GetNormalFontObject()
  local baseHighlight = S.FOREVER and b:GetHighlightFontObject()
  local function setLabelFont(path)
    if S.FOREVER then
      if not (baseNormal and baseHighlight) then return end
      b:SetNormalFontObject(path and S.FontWithFile(baseNormal, path) or baseNormal)
      b:SetHighlightFontObject(path and S.FontWithFile(baseHighlight, path) or baseHighlight)
    else
      b.text:SetFontObject(path and S.FontWithFile(S.Font(12), path) or S.Font(12))
      b.text:SetTextColor(color(C.text))
    end
  end

  local function refreshLabel()
    local v = getValue()
    for _, o in ipairs(options) do
      if o.value == v then
        setLabelFont(o.font)
        if S.FOREVER then b:SetText(o.label) else b.text:SetText(o.label) end
      end
    end
  end

  local function refreshRows()
    local v = getValue()
    for _, row in ipairs(rows) do
      local on = row.value == v
      row.mark:SetShown(on)
      row.text:SetTextColor(color(on and C.title or C.text))
    end
  end

  local function close(instant)
    if not (menu and menu:IsShown()) then return end
    catcher:Hide()
    turn(0)
    S.StopTween(menu)
    if instant then
      menu:Hide()
      menu:SetAlpha(1)
    else
      S.FadeTo(menu, 0, 0.1, function() menu:Hide(); menu:SetAlpha(1) end)
    end
  end

  local function build()
    catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("TOOLTIP")
    catcher:SetFrameLevel(10)
    catcher:RegisterForClicks("AnyUp")
    catcher:SetScript("OnClick", function() close() end)
    catcher:Hide()

    menu = CreateFrame("Frame", nil, UIParent)
    menu:SetFrameStrata("TOOLTIP")
    menu:SetFrameLevel(20)
    menu:SetSize(math.max(width, 120), #options * MENU_ROW + 2 * MENU_PAD)
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    if S.FOREVER then
      backdrop(menu, SMALL)
    else
      S.Shadow(menu, 10, 0.55)
      S.Rounded(menu, 6, C.bg1, C.bg2, C.hover)
    end
    menu:Hide()

    rows = {}
    for i, o in ipairs(options) do
      local row = CreateFrame("Button", nil, menu)
      row:SetPoint("TOPLEFT", MENU_PAD, -MENU_PAD - (i - 1) * MENU_ROW)
      row:SetPoint("TOPRIGHT", -MENU_PAD, -MENU_PAD - (i - 1) * MENU_ROW)
      row:SetHeight(MENU_ROW)
      row.value = o.value
      local wash = row:CreateTexture(nil, "BACKGROUND")
      wash:SetAllPoints()
      wash:SetColorTexture(1, 1, 1, 0.08)
      S.HoverFade(row, wash)
      row.mark = row:CreateTexture(nil, "OVERLAY")
      row.mark:SetSize(6, 6)
      row.mark:SetPoint("LEFT", 7, 0)
      row.mark:SetTexture(MEDIA .. "Disc")
      row.mark:SetVertexColor(color(C.title))
      row.text = S.Text(row, 12)
      if o.font then row.text:SetFontObject(S.FontWithFile(S.Font(12), o.font)) end
      row.text:SetPoint("LEFT", 19, 0)
      row.text:SetText(o.label)
      row:SetScript("OnClick", function()
        close()
        if o.value ~= getValue() then onSelect(o.value) end
        refreshLabel()
      end)
      rows[i] = row
    end
  end

  b:SetScript("OnClick", function()
    if not menu then build() end
    if menu:IsShown() and catcher:IsShown() then close() return end
    refreshRows()
    catcher:Show()
    menu:SetAlpha(0)
    menu:Show()
    turn(180)
    S.Tween(menu, { dur = 0.16, from = 0, to = 1, set = function(v)
      menu:SetAlpha(v)
      menu:ClearAllPoints()
      menu:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", 0, -2 - 6 * (1 - v))
    end })
  end)
  b:HookScript("OnHide", function() close(true) end)
  b.Refresh = refreshLabel
  refreshLabel()
  return b
end
