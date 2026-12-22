-- aotc.gg addon: lookup of one character in a region's data package
-- (AotcGG_DB_<REGION>/Data.lua, built by scripts/build-addon-data).
--
-- Pure Lua 5.1 plus bit.bxor: no WoW API, no 64-bit integer. Every number
-- stays an exact integer below 2^53 in a double. Loading a data file only
-- allocates its strings; a lookup computes the key, binary-searches the
-- fixed-width records of the class's tables with string.byte and decodes
-- the one record found. No table is built per character.
--
-- Data layout (format 8), per region:
--   AOTCGG_DATA[region] = { format, region, computedAt, key, base,
--     hash, keyBits,                       -- key = "name" only
--     exact = { world, class },            -- exact ranks up to these places
--     pop = { hk, kd, ft },                -- colour populations (see find)
--     hk = steps,                          -- Honorable Kills count -> place
--     gsWorld = histogram,                 -- Gear Score, every class
--     gsClass = { [classId] = histogram }, -- Gear Score, one class
--     raids = { keyBits,                   -- raid clear ranks, any key mode
--       list = { { name, world, region, n, width, chunks, data }, ... } },
--     kdBrackets = { keyBits,              -- level bracket K/D ranks, any key mode
--       list = { { id, min, max, pop, rows, bands, n, width, chunks, data }, ... } },
--     classes = { [classId] = {
--       ftDates,                           -- First to 60 class colour population
--       tables = { { mask, n, width, chunks, data }, ... },
--       index = { keyBits, n, width, chunks, data } } } }  -- key "id" only
-- A class's `index` (optional: a package without it has no name lookup, see
-- Lookup.findByName) is a table of records as the class tables (mask 0):
-- key (the fingerprint, `keyBits`, of the slug of the character's name),
-- row (the character's row counted across the class's tables in order).
-- A histogram is { top, width, data }: `width` base-92 digits per count,
-- the count of value `top` first, then of every integer value down to 1;
-- Lookup.prepare turns it into prefix sums once.
-- A raid of `raids.list` is a table of records as the classes' tables
-- (mask 0): `name` the raid's, `world` the raid's stored groups and `region`
-- the region's ranked groups (the colour percentiles' populations); a record
-- is key (the fingerprint, `keyBits`, of the slug of the character's name),
-- world rank - 1, region rank - 1: the badges of the character page.
-- A bracket of `kdBrackets.list` is a table of records as the classes' tables
-- (mask 0): `id` the bracket ("20-29"), `min` and `max` its levels, `pop` the
-- board's qualified characters (the colour and "Top N%" population), `rows`
-- the board's stored rows (the ranks shown exact), `bands` the radix of the
-- band deltas; a record is key (the fingerprint, `keyBits`, of the slug of
-- the character's name), class id, value: every qualified player of the
-- bracket under 60, who is not in the class tables (see Lookup.kdBracket).
-- The value is the rank - 1 when below `rows`, else rows + figure index *
-- bands + zigzag band delta (the "Top N%" figure and band of firstToSixtyCell).
-- The HK steps are { top, n, radix, width, data }: n numbers of `width`
-- digits, each dCount * radix + dPlace, a step's drop in count and rise in
-- place from the step before (the first from count `top` and place 1).
-- Steps go by count, descending; a count's place is the one of the first
-- step whose count is <= it (population + 1 below the last). Past the
-- exact cut, a step stands for a run of places with the same "Top N%"
-- figure and colour percentile: its place is a representative.
-- key "name": the top keyBits bits of the name's MurmurHash3; key "id": the
-- Blizzard character id. A record is chunks of base-92 digits; each chunk is
-- a mixed-radix number whose radices are listed after its digit count.
-- Fields, by mask bit: key; gs (bit 1): the Gear Score value; hk (bit 2):
-- the Honorable Kills count; kd (bit 4), the level 60 K/D board rank minus
-- one, or with bit 256 the index of its "Top N%" figure (the 189 values of
-- First to 60's, then 0.1 %: see figureCell) and with bit 512 after it the
-- zigzag band delta, as First to 60's; First to
-- 60 (bit 8): the class column then the overall column, each the dense rank
-- minus one when the mask says exact (bit 16 class, bit 32 overall: fields
-- ftRank, ftAllRank), else the index of the site's "Top N%" figure (189
-- values, see firstToSixtyCell). With bit 64, after those, one zigzag delta
-- of the colour band from the one derived from the figure for each column
-- that is not exact. Bit 128 only parts the tables (a decimal figure).

local _, addonNS = ...
local ns = addonNS.WildInfoRankings or {}
addonNS.WildInfoRankings = ns

local Lookup = {}

Lookup.FORMAT = 8
Lookup.HASH = "murmur3_x86_32/seed=0"

local floor = math.floor
local byte = string.byte
local bxor = bit.bxor

local TWO16 = 65536
local TWO31 = 2147483648
local TWO32 = 4294967296

-- bit.bxor gets signed 32-bit arguments (safe in every bit library) and its
-- result is brought back to [0, 2^32).
local function s32(x)
  if x >= TWO31 then
    return x - TWO32
  end
  return x
end

local function xor32(a, b)
  return bxor(s32(a), s32(b)) % TWO32
end

-- (a * b) mod 2^32 for a, b in [0, 2^32): a split in 16-bit halves keeps
-- every product below 2^49.
local function mul32(a, b)
  local high = floor(a / TWO16)
  local low = a % TWO16
  return ((high * b) % TWO16 * TWO16 + low * b) % TWO32
end

local function rotl32(x, r)
  return (x * 2 ^ r) % TWO32 + floor(x / 2 ^ (32 - r))
end

local C1 = 3432918353 -- 0xcc9e2d51
local C2 = 461845907 -- 0x1b873593
local M1 = 2246822507 -- 0x85ebca6b
local M2 = 3266489909 -- 0xc2b2ae35
local N1 = 3864292196 -- 0xe6546b64

local function mixBlock(k)
  k = mul32(k, C1)
  k = rotl32(k, 15)
  return mul32(k, C2)
end

-- MurmurHash3_x86_32 of the bytes of s, as an integer in [0, 2^32).
function Lookup.murmur3(s, seed)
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
    -- Disjoint bytes: adding them is xoring them.
    local k = byte(s, blocks + 1)
    if tail >= 2 then
      k = k + byte(s, blocks + 2) * 256
    end
    if tail == 3 then
      k = k + byte(s, blocks + 3) * TWO16
    end
    h = xor32(h, mixBlock(k))
  end
  h = xor32(h, length % TWO32)
  h = xor32(h, floor(h / TWO16))
  h = mul32(h, M1)
  h = xor32(h, floor(h / 8192))
  h = mul32(h, M2)
  return xor32(h, floor(h / TWO16))
end

-- The name's fingerprint: the top `bits` bits of its hash. The name is the
-- exact string UnitName returns (UTF-8, as Blizzard spells it).
function Lookup.fingerprint(name, bits)
  return floor(Lookup.murmur3(name, 0) / 2 ^ (32 - bits))
end

-- Digit of each byte of the 92-symbol alphabet: printable ASCII without
-- [ \ ], in ASCII order.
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

-- Exact quotient and remainder of integers below 2^53.
local function divmod(value, radix)
  local quotient = floor(value / radix)
  local remainder = value - quotient * radix
  if remainder < 0 then
    quotient = quotient - 1
    remainder = remainder + radix
  elseif remainder >= radix then
    quotient = quotient + 1
    remainder = remainder - radix
  end
  return quotient, remainder
end

-- Every field of the record at `position`, in layout order.
local function decodeRecord(t, position)
  local fields = {}
  local count = 0
  for c = 1, #t.chunks do
    local chunk = t.chunks[c]
    local value = readNumber(t.data, position, chunk[1])
    position = position + chunk[1]
    local radices = #chunk - 1
    for f = radices, 1, -1 do
      local remainder
      value, remainder = divmod(value, chunk[f + 1])
      fields[count + f] = remainder
    end
    count = count + radices
  end
  return fields
end

-- Binary search of one table for a fingerprint; the record's fields or nil.
local function searchTable(t, key)
  local first = t.chunks[1]
  local digits = first[1]
  local below = 1
  for i = 3, #first do
    below = below * first[i]
  end
  local low, high = 0, t.n - 1
  while low <= high do
    local middle = floor((low + high) / 2)
    local position = middle * t.width + 1
    local found = divmod(readNumber(t.data, position, digits), below)
    if found == key then
      return decodeRecord(t, position)
    elseif found < key then
      low = middle + 1
    else
      high = middle - 1
    end
  end
  return nil
end

-- The site's rankToPercentile: rank 1 is 100, else the floor of the share
-- of the field beaten, from 1 to 99. Feeds the Warcraft Logs colours.
function Lookup.rankToPercentile(rank, total)
  if total <= 0 or rank <= 0 then
    return 0
  end
  if rank == 1 then
    return 100
  end
  local percentile = floor((100 * (total - rank + 1)) / total)
  if percentile < 1 then
    return 1
  end
  if percentile > 99 then
    return 99
  end
  return percentile
end

local function hasBit(mask, value)
  return floor(mask / value) % 2 == 1
end

-- The site's "Top N%" figure (a port of topPercentFigure in
-- lib/top-percent.ts): the share of `entries` at or before `place`, rounded
-- up: one decimal under 10 %, whole numbers from 10 %. Nil for place 1 and
-- within the top 0.1 %. The detailed figure, shown while Shift is held.
function Lookup.sitePercentFigure(place, entries)
  if entries <= 0 or place <= 1 or place * 1000 <= entries then
    return nil
  end
  local tenths = math.ceil((place * 1000) / entries)
  if tenths < 100 then
    return string.format("%.1f%%", tenths / 10)
  end
  return tostring(math.min(100, math.ceil((place * 100) / entries))) .. "%"
end

-- The addon's compact "Top N%" figure (its TS twin: addonTopPercentFigure
-- in scripts/build-addon-data/cells.ts). Under 1 %: one decimal, rounded up
-- ("0.4%"). From 1 %: the whole number, rounded up ("2%" for 1.2 %), at most
-- 100%; integer arithmetic so both sides agree. Equal to the site's figure
-- from 10 %. Nil for place 1 and within the top 0.1 %.
function Lookup.topPercentFigure(place, entries)
  if entries <= 0 or place <= 1 or place * 1000 <= entries then
    return nil
  end
  local tenths = math.ceil((place * 1000) / entries)
  if tenths < 10 then
    return string.format("%.1f%%", tenths / 10)
  end
  local n = floor((100 * place + entries - 1) / entries)
  return tostring(math.min(100, n)) .. "%"
end

-- A histogram's prefix sums: above[v] = values strictly above v, for v
-- from 0 to top, and the population.
local function decodeHistogram(spec)
  local top, width, data = spec.top, spec.width, spec.data
  local above = {}
  local running = 0
  for v = top, 1, -1 do
    above[v] = running
    running = running + readNumber(data, (top - v) * width + 1, width)
  end
  above[0] = running
  return { top = top, above = above, population = running }
end

-- A histogram from counts (counts[i]: characters with value top - i + 1),
-- as Lookup.prepare decodes one, for a table built in Lua.
function Lookup.histogram(counts)
  local top = #counts
  local above = {}
  local running = 0
  for v = top, 1, -1 do
    above[v] = running
    running = running + counts[top - v + 1]
  end
  above[0] = running
  return { top = top, above = above, population = running }
end

-- 1 + characters of the histogram with a value strictly above `value`.
local function placeIn(histogram, value)
  if value >= histogram.top then
    return 1
  end
  if value < 0 then
    return histogram.population + 1
  end
  return histogram.above[floor(value)] + 1
end

-- The HK steps' counts and places, decoded.
local function decodeHkSteps(spec)
  local counts, places = {}, {}
  local count, place = spec.top, 1
  for i = 1, spec.n do
    local dCount, dPlace = divmod(readNumber(spec.data, (i - 1) * spec.width + 1, spec.width), spec.radix)
    count = count - dCount
    place = place + dPlace
    counts[i] = count
    places[i] = place
  end
  return { counts = counts, places = places }
end

-- Decodes a package's histograms and HK steps once (Lookup.find,
-- Lookup.gsCells and Lookup.hkCell call it; AotcGG.lua right after
-- loading). Returns the package.
function Lookup.prepare(data)
  if data and not data.histograms and data.gsWorld then
    local class = {}
    for classId, spec in pairs(data.gsClass or {}) do
      class[classId] = decodeHistogram(spec)
    end
    data.histograms = { world = decodeHistogram(data.gsWorld), class = class }
  end
  if data and not data.hkSteps and data.hk then
    data.hkSteps = decodeHkSteps(data.hk)
  end
  return data
end

-- A column's cell: { exact = true, place } up to `cut` places (or when the
-- figure would be nil), else { top = "3%", topDetailed = "3.4%", place }
-- (the compact figure, and the site's for Shift); with the colour
-- percentile and the population.
local function rankCell(place, population, cut)
  local top = place > cut and Lookup.topPercentFigure(place, population) or nil
  return {
    exact = top == nil or nil,
    place = place,
    top = top,
    topDetailed = top and Lookup.sitePercentFigure(place, population) or nil,
    percentile = Lookup.rankToPercentile(place, population),
    population = population,
  }
end

Lookup.rankCell = rankCell

-- The Gear Score cells of any Gear Score value > 0 for a class (the
-- package's, or a live one): { value, world, class? }, `world` the All
-- column (exact up to exact.world), `class` the class column (exact up to
-- exact.class; nil for a class without a histogram), each a cell as
-- rankCell writes it. `data` is a prepared package (Lookup.prepare) or a
-- table of the same shape. Nil without a Gear Score.
function Lookup.gsCells(data, gs, classId)
  if type(gs) ~= "number" or gs <= 0 or not data then
    return nil
  end
  local histograms = Lookup.prepare(data).histograms
  if not histograms then
    return nil
  end
  local world = histograms.world
  local cells = {
    value = gs,
    world = rankCell(placeIn(world, gs), world.population, data.exact.world),
  }
  local class = histograms.class[classId]
  if class then
    cells.class = rankCell(placeIn(class, gs), class.population, data.exact.class)
  end
  return cells
end

-- The Honorable Kills entry of any count > 0 (the package's, or a live
-- one): { value = count, exact?, place?, top?, percentile, population },
-- the All column's cell as rankCell writes it, the site's rule: the world
-- place (1 + characters with more HKs) exact up to exact.world, else
-- "Top N%"; no place past the cut (the steps hold a representative). `data`
-- is a package (prepared here) or a table of the same shape. Nil without a
-- count or steps.
function Lookup.hkCell(data, count)
  if type(count) ~= "number" or count <= 0 or not data then
    return nil
  end
  local steps = Lookup.prepare(data).hkSteps
  if not steps then
    return nil
  end
  local counts = steps.counts
  -- The first step whose count is <= count (counts descending).
  local low, high = 1, #counts
  while low <= high do
    local middle = floor((low + high) / 2)
    if counts[middle] > count then
      low = middle + 1
    else
      high = middle - 1
    end
  end
  local population = data.pop.hk
  local place = steps.places[low] or population + 1
  local cell = rankCell(place, population, data.exact.world)
  cell.value = count
  if not cell.exact then
    cell.place = nil
  end
  return cell
end

-- The colour bands of the percentile ramp, the lowest percentile of each,
-- best first (Text.lua's PERCENTILE_COLORS; encode.ts's PERCENTILE_BANDS).
local BAND_FLOORS = { 100, 99, 95, 75, 50, 25, 0 }

local function bandOf(percentile)
  for i = 1, #BAND_FLOORS do
    if percentile >= BAND_FLOORS[i] then
      return i
    end
  end
  return #BAND_FLOORS
end

-- The site's "Top N%" figures past an exact cut, in tenths of a percent:
-- 100, 110, ... 1,000 (index 0 to 90), then 2 to 99 (index 91 to 188), then
-- the K/D's "Top 0.1%" (index 189: tenth 1, which the site has no figure
-- for), for a place past the stored board's rows.
local WHOLE_FIGURES = 91
local TENTH_FIGURE = 189

-- A "Top N%" cell from a stored figure `index` and the band's `zigzag` delta
-- from the one derived from the figure (nil for 0): the compact figure
-- (whole number from 1 %), the site's for Shift, and the band's lowest
-- percentile (the colour is the band's), over `population`.
local function figureCell(population, index, zigzag)
  local tenths
  if index == TENTH_FIGURE then
    tenths = 1
  elseif index < WHOLE_FIGURES then
    tenths = (index + 10) * 10
  else
    tenths = index - WHOLE_FIGURES + 2
  end
  local top, detailed
  if tenths < 10 then
    top = string.format("%.1f%%", tenths / 10)
  else
    top = tostring(math.ceil(tenths / 10)) .. "%"
  end
  if tenths < 100 then
    detailed = string.format("%.1f%%", tenths / 10)
  else
    detailed = tostring(floor(tenths / 10)) .. "%"
  end
  local band = bandOf(floor((2001 - 2 * tenths) / 20))
  if zigzag and zigzag > 0 then
    band = band + (zigzag % 2 == 1 and (zigzag + 1) / 2 or -zigzag / 2)
  end
  return {
    top = top,
    topDetailed = detailed,
    percentile = BAND_FLOORS[band],
    population = population,
  }
end

-- A First to 60 column's cell. Exact (`rank` the dense rank): rank, colour
-- percentile over `population` (the class's or every class entry's dates).
-- Else `index` (the figure's) and `zigzag` (the band's delta from the one
-- derived from the figure, nil for 0): the compact "Top N%" (whole number
-- from 1 %), the site's for Shift, and the band's lowest percentile (the
-- colour is the band's).
local function firstToSixtyCell(population, rank, index, zigzag)
  if rank then
    return {
      exact = true,
      place = rank,
      percentile = Lookup.rankToPercentile(rank, population),
      population = population,
    }
  end
  return figureCell(population, index, zigzag)
end

local function entriesOf(data, class, classId, mask, fields)
  local pop = data.pop
  local entries = {}
  local i = 2
  if hasBit(mask, 1) then
    entries.gs = Lookup.gsCells(data, fields[i], classId)
    i = i + 1
  end
  if hasBit(mask, 2) then
    entries.hk = Lookup.hkCell(data, fields[i])
    i = i + 1
  end
  if hasBit(mask, 4) then
    local value = fields[i]
    i = i + 1
    if hasBit(mask, 256) then
      local band
      if hasBit(mask, 512) then
        band, i = fields[i], i + 1
      end
      entries.kd = figureCell(pop.kd, value, band)
    else
      entries.kd = { rank = value + 1, percentile = Lookup.rankToPercentile(value + 1, pop.kd) }
    end
  end
  if hasBit(mask, 8) then
    local classExact, overallExact = hasBit(mask, 16), hasBit(mask, 32)
    local classValue, overallValue = fields[i], fields[i + 1]
    i = i + 2
    local classBand, overallBand
    if hasBit(mask, 64) then
      if not classExact then
        classBand, i = fields[i], i + 1
      end
      if not overallExact then
        overallBand, i = fields[i], i + 1
      end
    end
    entries.ft = {
      class = firstToSixtyCell(
        class.ftDates,
        classExact and classValue + 1 or nil,
        classValue,
        classBand
      ),
      overall = firstToSixtyCell(pop.ft, overallExact and overallValue + 1 or nil, overallValue, overallBand),
    }
  end
  return entries
end

-- The Blizzard character id of a player GUID ("Player-<server>-<hex>"), or
-- nil.
function Lookup.guidId(guid)
  if type(guid) ~= "string" then
    return nil
  end
  local hex = guid:match("^Player%-%d+%-(%x+)$")
  return hex and tonumber(hex, 16) or nil
end

-- The format of a region's loaded package, or nil when none is loaded.
function Lookup.format(all, region)
  local data = all and all[region]
  return data and data.format or nil
end

-- The key mode of a region's package: "name", "id", or nil when no usable
-- package is loaded (none, or one of another format).
function Lookup.keyMode(all, region)
  local data = all and all[region]
  if not data or data.format ~= Lookup.FORMAT or data.base ~= BASE then
    return nil
  end
  if data.key == "name" and data.hash == Lookup.HASH then
    return "name"
  end
  if data.key == "id" then
    return "id"
  end
  return nil
end

-- The rankings of a level 60 character, or nil when the package does not
-- hold it. `all` is the table the data files fill (AOTCGG_DATA), `region`
-- "us", "eu", "kr" or "tw", `classId` the unit's class id (UnitClass),
-- `name` its UnitName and `id` its character id (Lookup.guidId): the
-- package's key mode picks one. Entries, each present only when shown:
--   gs = { value, world, class? }               Lookup.gsCells of its value
--   hk = { value, exact?, place?, top?,         Lookup.hkCell of its count:
--          percentile, population }             the world place or "Top N%"
--   kd = { rank, percentile }                   battleground K/D, level 60s: the
--     or { top, topDetailed, percentile,        rank on the stored board (top
--          population }                         100), else "Top N%" of its
--                                               population (a colour band)
--   ft = { class, overall }                     First to 60, every region: two
--                                               cells as gsCells', each an
--                                               exact dense rank or "Top N%"
-- A cell's percentile (its colour) is over its column's population: the
-- world's or the class's Gear Score histogram, the world's Honorable Kills;
-- the K/D one is over the board's
-- qualified characters, the First to 60 ones over the class entry's dates
-- and the dates of every class entry (the character page header's).
function Lookup.find(all, region, classId, name, id)
  local mode = Lookup.keyMode(all, region)
  if not mode then
    return nil
  end
  local data = all[region]
  local class = data.classes[classId]
  if not class then
    return nil
  end
  local key
  if mode == "name" then
    if type(name) ~= "string" or name == "" then
      return nil
    end
    key = Lookup.fingerprint(name, data.keyBits)
  else
    if type(id) ~= "number" then
      return nil
    end
    key = id
  end
  for t = 1, #class.tables do
    local tbl = class.tables[t]
    local fields = searchTable(tbl, key)
    if fields then
      return entriesOf(data, class, classId, tbl.mask, fields)
    end
  end
  return nil
end

-- The rankings of a character by the name the game shows (the group finder
-- gives a name and a class, no GUID): exactly what Lookup.find returns for
-- that character, or nil when the package has no name index (key "name"
-- packages, or none loaded), the class is unknown, `name` is not a
-- non-empty string, or the name's key is absent or was left out for being
-- shared (two names of the class, which would be ambiguous). `name` is the
-- full name as shown ("First Surname"); it is slugged here with Text.slug
-- (ns.Text, loaded after this file: resolved at call time, so this file does
-- not depend on it at load) and hashed as the raid clears' slugs are.
function Lookup.findByName(all, region, classId, name)
  if Lookup.keyMode(all, region) ~= "id" or type(name) ~= "string" or name == "" then
    return nil
  end
  local data = all[region]
  local class = data.classes[classId]
  local index = class and class.index
  local Text = type(ns) == "table" and ns.Text
  if not index or not Text then
    return nil
  end
  local slug = Text.slug(name)
  if slug == "" then
    return nil
  end
  local found = searchTable(index, Lookup.fingerprint(slug, index.keyBits))
  if not found then
    return nil
  end
  local row = found[2]
  for t = 1, #class.tables do
    local tbl = class.tables[t]
    if row < tbl.n then
      return entriesOf(data, class, classId, tbl.mask, decodeRecord(tbl, row * tbl.width + 1))
    end
    row = row - tbl.n
  end
  return nil
end

-- The raid clear badges of a character, in raid order, or nil with none:
-- the character page's (`slug`: Text.slug of the character's name, which
-- matches a group's members as the site does), in the loaded region's
-- package, whether or not Lookup.find holds the character. Each:
--   { name, region = "EU", worldRank, worldTotal, worldPercentile,
--     regionRank, regionTotal, regionPercentile }
-- Percentiles are the ranks' over their totals (the colours).
function Lookup.raidClears(all, region, slug)
  if not Lookup.keyMode(all, region) or type(slug) ~= "string" or slug == "" then
    return nil
  end
  local raids = all[region].raids
  if not raids or not raids.list or #raids.list == 0 then
    return nil
  end
  local key = Lookup.fingerprint(slug, raids.keyBits)
  local clears = {}
  for i = 1, #raids.list do
    local raid = raids.list[i]
    local fields = searchTable(raid, key)
    if fields then
      local worldRank, regionRank = fields[2] + 1, fields[3] + 1
      clears[#clears + 1] = {
        name = raid.name,
        region = region:upper(),
        worldRank = worldRank,
        worldTotal = raid.world,
        worldPercentile = Lookup.rankToPercentile(worldRank, raid.world),
        regionRank = regionRank,
        regionTotal = raid.region,
        regionPercentile = Lookup.rankToPercentile(regionRank, raid.region),
      }
    end
  end
  return #clears > 0 and clears or nil
end

-- The battleground K/D rank of a player under 60 in the level bracket they
-- are in: { rank, percentile, bracket = "20-29" } for a rank on the stored
-- board (its top rows), else { top, topDetailed, percentile, population,
-- bracket } for a "Top N%" of the bracket's qualified characters, or nil.
-- All of these must hold: the package holds a record with the name's key in a
-- bracket, its class id is `classId`, and `level` is a number inside that
-- bracket's [min, max] (the character's current level: a rank is never shown
-- without it, nor once the player has left the bracket). `name` is the full
-- name as shown, slugged here as Lookup.findByName does. The percentile is
-- over the board's qualified characters, as the level 60 K/D one.
function Lookup.kdBracket(all, region, classId, name, level)
  if not Lookup.keyMode(all, region) or type(level) ~= "number" or type(classId) ~= "number" then
    return nil
  end
  if type(name) ~= "string" or name == "" then
    return nil
  end
  local brackets = all[region].kdBrackets
  local Text = type(ns) == "table" and ns.Text
  if not brackets or not brackets.list or not Text then
    return nil
  end
  local slug = Text.slug(name)
  if slug == "" then
    return nil
  end
  local key = Lookup.fingerprint(slug, brackets.keyBits)
  for i = 1, #brackets.list do
    local bracket = brackets.list[i]
    if level >= bracket.min and level <= bracket.max then
      local fields = searchTable(bracket, key)
      if fields and fields[2] == classId then
        local value = fields[3]
        local exact = bracket.rows or 0
        if value < exact then
          local rank = value + 1
          return { rank = rank, percentile = Lookup.rankToPercentile(rank, bracket.pop), bracket = bracket.id }
        end
        local bands = bracket.bands or 1
        local index, band = divmod(value - exact, bands)
        local cell = figureCell(bracket.pop, index, band)
        cell.bracket = bracket.id
        return cell
      end
    end
  end
  return nil
end

-- The data date (ISO 8601, UTC) of a region's usable package, or nil.
function Lookup.dataDate(all, region)
  if not Lookup.keyMode(all, region) then
    return nil
  end
  return all[region].computedAt
end

if type(ns) == "table" then
  ns.Lookup = Lookup
end

return Lookup
