-- ScoreDatabase.lua - WildGS
-- Bundled GearScore database of level-60 players (aotc.gg snapshot).
--
-- Scores.lua (written by .github/scripts/update_wildgs_scores.py) holds, for
-- each region and class, a sorted fingerprint -> GearScore table packed in
-- base-92 strings. A lookup hashes the player's name slug with MurmurHash3,
-- binary-searches the block starts, then scans at most 64 entries. No loop
-- runs over players, no table is built, and results are cached, so the
-- database stays cheap during play.
--
-- A newer local inspection or shared score still wins: Players.lua compares
-- the database snapshot time with the saved entry time.

local _, addonNS = ...
local NS = addonNS.WildGS
local Data = addonNS.WildGSData

local floor = math.floor
local byte = string.byte
local bitlib = rawget(_G, "bit")
local bxor = bitlib and bitlib.bxor

local TWO16 = 65536
local TWO31 = 2147483648
local TWO32 = 4294967296

if type(bxor) ~= "function" then
  bxor = function(a, b)
    a, b = a % TWO32, b % TWO32
    local result, place = 0, 1
    for _ = 1, 32 do
      local x, y = a % 2, b % 2
      if x ~= y then result = result + place end
      a, b, place = (a - x) / 2, (b - y) / 2, place * 2
    end
    return result
  end
end

-- bit.bxor takes signed 32-bit arguments; the result is brought back to
-- [0, 2^32) (same code as the aotc.gg addon Lookup.lua).
local function s32(x)
  if x >= TWO31 then return x - TWO32 end
  return x
end

local function xor32(a, b)
  return bxor(s32(a), s32(b)) % TWO32
end

local function mul32(a, b)
  local high = floor(a / TWO16)
  local low = a % TWO16
  return ((high * b) % TWO16 * TWO16 + low * b) % TWO32
end

local function rotl32(x, r)
  return x * 2 ^ r % TWO32 + floor(x / 2 ^ (32 - r))
end

local C1 = 3432918353
local C2 = 461845907
local M1 = 2246822507
local M2 = 3266489909
local N1 = 3864292196

local function mixBlock(k)
  k = mul32(k, C1)
  k = rotl32(k, 15)
  return mul32(k, C2)
end

-- MurmurHash3_x86_32 of the UTF-8 bytes of s, as an integer in [0, 2^32).
local function murmur3(s, seed)
  local h = (seed or 0) % TWO32
  local length = #s
  local blocks = length - length % 4
  for i = 1, blocks, 4 do
    local b1, b2, b3, b4 = byte(s, i, i + 3)
    h = xor32(h, mixBlock(b1 + b2 * 256 + b3 * TWO16 + b4 * 16777216))
    h = rotl32(h, 13)
    h = (mul32(h, 5) + N1) % TWO32
  end
  local tail = length - blocks
  if tail > 0 then
    local k = byte(s, blocks + 1)
    if tail >= 2 then k = k + byte(s, blocks + 2) * 256 end
    if tail == 3 then k = k + byte(s, blocks + 3) * TWO16 end
    h = xor32(h, mixBlock(k))
  end
  h = xor32(h, length % TWO32)
  h = xor32(h, floor(h / TWO16))
  h = mul32(h, M1)
  h = xor32(h, floor(h / 8192))
  h = mul32(h, M2)
  return xor32(h, floor(h / TWO16))
end

-- Digit value of each byte of the 92-symbol alphabet (printable ASCII
-- without [ \ ]), in ASCII order.
local DIGIT = {}
do
  local digit = 0
  for code = 32, 126 do
    if code ~= 91 and code ~= 92 and code ~= 93 then
      DIGIT[code] = digit
      digit = digit + 1
    end
  end
end
local BASE = 92

local function readNumber(data, position, digits)
  local value = 0
  for i = position, position + digits - 1 do
    value = value * BASE + DIGIT[byte(data, i)]
  end
  return value
end

local CLASS_ID = {
  WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5,
  SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11,
}
local CLASS_TOKEN = {}
for token, id in pairs(CLASS_ID) do CLASS_TOKEN[id] = token end
local CLASS_ORDER = { 1, 2, 3, 4, 5, 7, 8, 9, 11 }

local LOCALE_REGION = {
  enUS = "us", esMX = "us", ptBR = "us",
  enGB = "eu", deDE = "eu", frFR = "eu", esES = "eu", itIT = "eu",
  ptPT = "eu", ruRU = "eu",
  koKR = "kr", zhCN = "tw", zhTW = "tw",
}

local Rankings = addonNS.WildInfoRankings
local Text = Rankings and Rankings.Text

-- Region of the client (Forever realms are US/EU/KR/TW).
function NS.DatabaseRegion()
  local locale = GetLocale and GetLocale() or "enUS"
  return LOCALE_REGION[locale] or "us"
end

local function LookupClass(t, key)
  local blocks = t.blocks
  if not blocks or blocks <= 0 then return nil end
  local bw = t.blockWidth
  local low, high, found = 0, blocks - 1, nil
  while low <= high do
    local middle = floor((low + high) / 2)
    local start = readNumber(t.blockData, middle * bw + 1, bw)
    if start <= key then
      found = middle
      low = middle + 1
    else
      high = middle - 1
    end
  end
  if not found then return nil end

  local start = readNumber(t.blockData, found * bw + 1, bw)
  local first = found * t.blockSize
  local last = first + t.blockSize
  if last > t.count then last = t.count end
  local width, shift = t.width, t.shift
  local scoreBits = 2 ^ shift
  local previous = start
  for i = first, last - 1 do
    local value = readNumber(t.data, i * width + 1, width)
    local delta = floor(value / scoreBits)
    local score = value - delta * scoreBits
    previous = previous + delta
    if previous == key then return score end
    if previous > key then return nil end
  end
  return nil
end

local cache, cacheCount = {}, 0
local CACHE_MAX = 4096

local function CachedLookup(t, key, cacheKey)
  local hit = cache[cacheKey]
  if hit ~= nil then
    return hit or nil
  end
  local score = LookupClass(t, key)
  if cacheCount >= CACHE_MAX then
    cache = {}
    cacheCount = 0
  end
  cache[cacheKey] = score or false
  cacheCount = cacheCount + 1
  return score
end

-- GearScore of a player in the bundled database, or nil.
-- `class` can be a class token ("DRUID"), a class id (11) or nil.
function NS.GetDatabaseScore(name, class)
  if type(Data) ~= "table" or not Data.regions then return nil end
  if type(Text) ~= "table" or type(Text.slug) ~= "function" then return nil end
  local key = NS.NameKey(name)
  if not key then return nil end
  local slug = Text.slug(key)
  if slug == "" then return nil end
  local region = NS.DatabaseRegion()
  local regionData = Data.regions[region]
  if type(regionData) ~= "table" or type(regionData.classes) ~= "table" then return nil end
  local fingerprint = murmur3(slug, 0)

  local classId = type(class) == "number" and class or CLASS_ID[class]
  if classId then
    local t = regionData.classes[classId]
    if not t then return nil end
    return CachedLookup(t, fingerprint, region .. ":" .. classId .. ":" .. fingerprint)
  end
  for _, id in ipairs(CLASS_ORDER) do
    local t = regionData.classes[id]
    if t then
      local score = CachedLookup(t, fingerprint, region .. ":" .. id .. ":" .. fingerprint)
      if score then return score end
    end
  end
  return nil
end

-- Entry shaped like a saved local score, dated at the snapshot time.
function NS.GetDatabaseEntry(name, class)
  local score = NS.GetDatabaseScore(name, class)
  if not score or score <= 0 or type(Data) ~= "table" then return nil end
  local classToken = type(class) == "string" and class or CLASS_TOKEN[class] or nil
  return {
    score = score,
    ilvl = 0,
    name = NS.NameKey(name),
    class = classToken,
    seen = Data.updatedAt,
    database = true,
  }
end

-- Snapshot date, epoch, region count and total count (for /gs db and diag).
function NS.GetDatabaseInfo(region)
  if type(Data) ~= "table" or type(Data.regions) ~= "table" then return nil end
  region = region or NS.DatabaseRegion()
  local selected = Data.regions[region]
  local total = 0
  for _, r in pairs(Data.regions) do
    total = total + (tonumber(r.count) or 0)
  end
  return Data.updatedText, Data.updatedAt, selected and selected.count or 0, total, region
end
