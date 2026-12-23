-- Dump the ForeverDB_Full spell and nspell tables to JSON.
-- Usage: lua5.1 .github/scripts/foreverdb_to_json.lua <ForeverDB_Full dir> <output json>

local dir, out = arg[1], arg[2]
assert(dir and out, "usage: foreverdb_to_json.lua <ForeverDB_Full dir> <output json>")

local base = dir .. "/ForeverDB_Full"
assert(loadfile(base .. ".lua"))()
for i = 2, 12 do
    assert(loadfile(base .. "_" .. i .. ".lua"))()
end
local D = ForeverDBFull

local function esc(s)
    local parts = { '"' }
    for i = 1, #s do
        local b = string.byte(s, i)
        if b == 34 then
            parts[#parts + 1] = '\\"'
        elseif b == 92 then
            parts[#parts + 1] = "\\\\"
        elseif b == 10 then
            parts[#parts + 1] = "\\n"
        elseif b == 13 then
            parts[#parts + 1] = "\\r"
        elseif b == 9 then
            parts[#parts + 1] = "\\t"
        elseif b < 32 then
            parts[#parts + 1] = string.format("\\u%04x", b)
        else
            parts[#parts + 1] = string.char(b)
        end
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
    for i = 1, n do
        if t[i] == nil then return false end
    end
    return true, n
end

local function enc(v)
    local tv = type(v)
    if tv == "nil" then
        return "null"
    elseif tv == "boolean" then
        return v and "true" or "false"
    elseif tv == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return "null" end
        if v % 1 == 0 then return string.format("%d", v) end
        return string.format("%.14g", v)
    elseif tv == "string" then
        return esc(v)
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
    '{"meta":', enc(D.meta or {}),
    ',"spell":', enc(D.spell or {}),
    ',"nspell":', enc(D.nspell or {}),
    ',"dng":', enc(D.dng or {}),
    "}"
)
f:close()
print("wrote", out)
