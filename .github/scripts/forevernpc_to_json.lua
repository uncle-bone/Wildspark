-- Dump ForeverNPCAbilities data tables to JSON for the WildInfo abilities generator.
-- Usage: lua5.1 .github/scripts/forevernpc_to_json.lua <ForeverNPCAbilities addon dir> <output json>

local dir, out = arg[1], arg[2]
assert(dir and out, "usage: forevernpc_to_json.lua <ForeverNPCAbilities dir> <output json>")

local addon = {
    LocaleTranslations = {},
    SpellLocaleLoaders = {},
    SpellLocaleKeys = { enUS = "en", deDE = "de" },
}
addon.L = setmetatable({}, {
    __index = function(_, key)
        local translations = addon.LocaleTranslations[addon.activeLocale]
        return (translations and translations[key]) or key
    end,
})
local function load(name)
    local path = dir .. "/" .. name
    local chunk, err = loadfile(path)
    assert(chunk, err)
    chunk("ForeverNPCAbilities", addon)
end

load("Locales.lua")
load("Locales/DE.lua")
load("Database/runtime/wowhead_npc_abilities.lua")
load("Database/runtime/EN_spell_metadata.lua")
load("Database/runtime/spell_details.lua")
load("Database/runtime/DE_spell_metadata.lua")
if addon.SpellLocaleLoaders.deDE then addon.SpellLocaleLoaders.deDE() end
load("Database/runtime/EN_spell_descriptions.lua")
load("Database/runtime/DE_spell_descriptions.lua")
load("Database/runtime/wago_extra_details.lua")
load("Database/runtime/npc_spells.lua")
load("Database/runtime/instance_npc_metadata.lua")

local function esc(s)
    local parts = { '"' }
    for i = 1, #s do
        local b = string.byte(s, i)
        if b == 34 then parts[#parts + 1] = '\\"'
        elseif b == 92 then parts[#parts + 1] = "\\\\"
        elseif b == 10 then parts[#parts + 1] = "\\n"
        elseif b == 13 then parts[#parts + 1] = "\\r"
        elseif b == 9 then parts[#parts + 1] = "\\t"
        elseif b < 32 then parts[#parts + 1] = string.format("\\u%04x", b)
        else parts[#parts + 1] = string.char(b) end
    end
    parts[#parts + 1] = '"'
    return table.concat(parts)
end

local function isarray(t)
    local n = 0
    for k in pairs(t) do
        if type(k) ~= "number" or k < 1 or k % 1 ~= 0 then return false end
        n = n + 1
    end
    for i = 1, n do if t[i] == nil then return false end end
    return true, n
end

local function enc(v)
    local tv = type(v)
    if tv == "nil" then return "null"
    elseif tv == "boolean" then return v and "true" or "false"
    elseif tv == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return "null" end
        if v % 1 == 0 then return string.format("%d", v) end
        return string.format("%.14g", v)
    elseif tv == "string" then return esc(v)
    elseif tv == "table" then
        local arr, n = isarray(v)
        if arr then
            local parts = {}
            for i = 1, n do parts[i] = enc(v[i]) end
            return "[" .. table.concat(parts, ",") .. "]"
        end
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        local parts = {}
        for _, k in ipairs(keys) do
            local key = type(k) == "number" and string.format("%d", k) or tostring(k)
            parts[#parts + 1] = esc(key) .. ":" .. enc(v[k])
        end
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return "null"
end

local f = assert(io.open(out, "wb"))
f:write(
    '{"abilities":', enc(addon.Abilities or {}),
    ',"instanceNpcMetadata":', enc(addon.InstanceNpcMetadata or {}),
    ',"npcData":', enc(ForeverNPCAbilitiesNpcData or {}),
    ',"spellData":', enc(ForeverNPCAbilitiesSpellData or {}),
    ',"spellSchools":', enc(ForeverNPCAbilitiesSpellSchools or {}),
    ',"wagoDescriptions":', enc(ForeverNPCAbilitiesWagoDescriptions or {}),
    ',"wagoExtra":', enc(ForeverNPCAbilitiesWagoExtraDetails or {}),
    "}"
)
f:close()
print("wrote", out)
