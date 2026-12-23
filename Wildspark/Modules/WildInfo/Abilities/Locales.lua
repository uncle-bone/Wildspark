local _, addonNS = ...
local addon = addonNS.WildInfoAbilities or {}
addonNS.WildInfoAbilities = addon

addon.LocaleTranslations = {}
addon.SpellLocaleLoaders = {}
addon.SpellLocaleKeys = {enUS = "en", deDE = "de"}
addon.L = setmetatable({}, {
    __index = function(_, key)
        local translations = addon.LocaleTranslations[addon.activeLocale]
        return (translations and translations[key]) or key
    end,
})

function addon.InitializeLocale()
    local database = addon.DB()
    local language = type(database) == "table" and database.language
    addon.isGerman = language == "deDE" or (language ~= "enUS" and GetLocale() == "deDE")
    addon.activeLocale = addon.isGerman and "deDE" or "enUS"
    addon.spellLocale = addon.SpellLocaleKeys[addon.activeLocale]
    local loader = addon.SpellLocaleLoaders[addon.activeLocale]
    if loader then
        loader()
    end
end

local germanDispelTypes = {
    Magic = "Magie",
    Curse = "Fluch",
    Poison = "Gift",
    Disease = "Krankheit",
    Enrage = "Wut",
}

local function germanDecimal(text)
    return (text:gsub("(%d)%.(%d)", "%1,%2"))
end

-- Translates a bundled English detail value ("30 yards ", "1.5 seconds", "Instant", "Magic").
-- inline = true returns the short form used on the ability name line.
function addon.LocalizeDetail(value, inline)
    if not addon.isGerman or type(value) ~= "string" then
        return nil
    end

    local text = value:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "Instant" then
        return "Spontan"
    elseif text == "Channeled" then
        return "Kanalisiert"
    elseif germanDispelTypes[text] then
        return germanDispelTypes[text]
    end

    text = text:gsub("(%d+) milliseconds?", function(ms)
        return tostring(tonumber(ms) / 1000) .. " seconds"
    end)
    local units = inline
        and {yard = "m", second = "Sek.", minute = "Min.", hour = "Std.", day = "Tg."}
        or {yard = "Meter", second = "Sek.", minute = "Min.", hour = "Std.", day = "Tage"}
    text = text:gsub("(%a+)", function(word)
        local unit = string.lower(word):gsub("s$", "")
        return units[unit] or word
    end)
    return germanDecimal(text)
end
