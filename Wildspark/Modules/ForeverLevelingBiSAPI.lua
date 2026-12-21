-- ForeverLevelingBiSAPI.lua - optional bridge to the ForeverLevelingBiS addon API.
-- ForeverLevelingBiS is an optional dependency. When it is installed, its
-- global ForeverLevelingBiS_API (version 9) supplies BiS weights, item scores,
-- upgrade gains, spec lines and item sources. When it is not installed,
-- every bridge call returns nil and WildSpark keeps working.

local _, ns = ...

local bridge = {}
ns.ForeverLevelingBiSAPI = bridge

local MIN_VERSION = 2
local changedListeners, wishListeners = {}, {}
local changedHooked, wishHooked = false, false

local function RawAPI()
  local api = rawget(_G, "ForeverLevelingBiS_API")
  if type(api) == "table" then return api end
  return nil
end

function bridge.GetRaw()
  return RawAPI()
end

function bridge.Version()
  local api = RawAPI()
  local version = api and tonumber(api.version)
  return version
end

function bridge.IsAvailable()
  local version = bridge.Version()
  return version ~= nil and version >= MIN_VERSION
end

local function Call(name, ...)
  local api = RawAPI()
  local fn = api and api[name]
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c = pcall(fn, ...)
  if not ok then return nil end
  return a, b, c
end

function bridge.IsUpgrade(link) return Call("IsUpgrade", link) end
function bridge.GetSpec() return Call("GetSpec") end
function bridge.GetSpecs(classFile) return Call("GetSpecs", classFile) end
function bridge.GetBuild(classFile, spec) return Call("GetBuild", classFile, spec) end
function bridge.GetBuildCard(classFile, spec, level, setup) return Call("GetBuildCard", classFile, spec, level, setup) end
function bridge.GetWeights(classFile, spec, level, setup) return Call("GetWeights", classFile, spec, level, setup) end
function bridge.GetStatKeys() return Call("GetStatKeys") end
function bridge.GetSpecLines() return Call("GetSpecLines") end
function bridge.GetBagSettings() return Call("GetBagSettings") end
function bridge.GetBagArrow(link) return Call("GetBagArrow", link) end
function bridge.GetWishList() return Call("GetWishList") end
function bridge.GetWishLists() return Call("GetWishLists") end
function bridge.GetSources(item) return Call("GetSources", item) end
function bridge.GetEnchantScore(classFile, spec, level, setup, spellID, offHand)
  return Call("GetEnchantScore", classFile, spec, level, setup, spellID, offHand)
end
function bridge.GetTotals(line) return Call("GetTotals", line) end
function bridge.ScoreItem(link, offHand, line) return Call("ScoreItem", link, offHand, line) end
function bridge.GetGain(link, line, opts) return Call("GetGain", link, line, opts) end
function bridge.GetHit() return Call("GetHit") end
function bridge.GetExpertise() return Call("GetExpertise") end
function bridge.GetDefense() return Call("GetDefense") end

function bridge.GetUpgradeGain()
  local api = RawAPI()
  local gain = api and tonumber(api.UPGRADE_GAIN)
  return gain or 0.05
end

local function RunListeners(list)
  for _, func in ipairs(list) do
    xpcall(func, geterrorhandler())
  end
end

local function HookChanged()
  if changedHooked then return end
  local api = RawAPI()
  if api and type(api.OnChanged) == "function" then
    changedHooked = pcall(api.OnChanged, function() RunListeners(changedListeners) end)
  end
end

local function HookWishLists()
  if wishHooked then return end
  local api = RawAPI()
  if api and type(api.OnWishListChanged) == "function" then
    wishHooked = pcall(api.OnWishListChanged, function() RunListeners(wishListeners) end)
  end
end

function bridge.OnChanged(func)
  if type(func) ~= "function" then return end
  changedListeners[#changedListeners + 1] = func
  HookChanged()
end

function bridge.OnWishListChanged(func)
  if type(func) ~= "function" then return end
  wishListeners[#wishListeners + 1] = func
  HookWishLists()
end

-- The optional addon can load after WildSpark if a user enables it late.
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function()
  HookChanged()
  HookWishLists()
end)
