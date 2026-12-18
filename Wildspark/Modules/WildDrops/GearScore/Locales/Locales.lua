-- Locales.lua - GearScore (Forever)
-- Textes en anglais par défaut (ils servent de clés) ; chaque fichier
-- Locales\xxXX.lua remplit la table de sa langue. Une traduction manquante
-- retombe sur le texte anglais.
-- La langue se choisit dans les options (auto = langue du client) ; elle est
-- lue à chaque appel, donc valable dès que les variables sont chargées.

local _, addonNS = ...
local NS = addonNS.WildInfoGearScore

-- Code de langue du jeu, nom de la langue écrit dans sa propre langue.
NS.LANGUAGES = {
  { "enUS", "English" },
  { "frFR", "Français" },
  { "deDE", "Deutsch" },
  { "esES", "Español" },
  { "itIT", "Italiano" },
  { "ptBR", "Português" },
  { "ruRU", "Русский" },
  { "koKR", "한국어" },
  { "zhCN", "简体中文" },
  { "zhTW", "繁體中文" },
}

-- Remplies par Locales\*.lua (l'anglais n'a pas de table : ce sont les clés).
NS.LOCALES = {}
for _, lang in ipairs(NS.LANGUAGES) do
  if lang[1] ~= "enUS" then NS.LOCALES[lang[1]] = {} end
end

-- Clients sans traduction propre : la langue la plus proche.
local CLIENT_ALIASES = { enGB = "enUS", esMX = "esES", ptPT = "ptBR" }

function NS.ClientLanguage()
  local locale = GetLocale()
  locale = CLIENT_ALIASES[locale] or locale
  return NS.LOCALES[locale] and locale or "enUS"
end

function NS.GetLanguage()
  local lang = NS.DB and NS.DB().language
  if lang == "enUS" or NS.LOCALES[lang or ""] then return lang end
  return NS.ClientLanguage()
end

NS.L = setmetatable({}, { __index = function(_, key)
  local strings = NS.LOCALES[NS.GetLanguage()]
  return strings and strings[key] or key
end })

-- Police du jeu pour écrire une langue : une langue choisie à la main peut
-- demander un autre alphabet que celui du client (cyrillique, coréen, chinois).
local SCRIPT_FONTS = {
  ruRU = "Fonts\\FRIZQT___CYR.TTF",
  koKR = "Fonts\\2002.TTF",
  zhCN = "Fonts\\ARKai_T.ttf",
  zhTW = "Fonts\\bLEI00D.ttf",
}

function NS.FontPath(lang)
  lang = lang or NS.GetLanguage()
  local client = NS.ClientLanguage()
  if lang == client then return STANDARD_TEXT_FONT end
  if SCRIPT_FONTS[lang] then return SCRIPT_FONTS[lang] end
  -- langue à alphabet latin : la police du client convient, sauf si le
  -- client lui-même écrit dans un autre alphabet
  if SCRIPT_FONTS[client] then return "Fonts\\FRIZQT__.TTF" end
  return STANDARD_TEXT_FONT
end
