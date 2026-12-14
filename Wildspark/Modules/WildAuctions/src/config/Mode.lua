local _, NS = ...
local AM = NS.AuctionMaster
local addonName = AM.name

-- The mode: how the player uses the auction house, picked in the mode dialog (ModeDialog.lua), opened once by itself
-- and later from the options. A setting reads, in this order: the player's own value, the value of their mode
-- (ModePresets.lua), the global default. Picking a mode clears the player's own values of the settings of the modes,
-- so the mode's values apply; changing one of them by hand afterwards marks the mode as modified ("Crafter (*)").
-- The global object "mode" holds the id picked: a preference, the same for the whole account like the settings. No
-- id means the player never picked one and is in the default mode.
AM.Mode = {}
local Mode = AM.Mode

-- In the order shown.
Mode.IDS = { "adventurer", "crafter", "trader" }

-- The mode of a player who never picked one.
Mode.DEFAULT = "crafter"

local PRESETS = AM.ModePresets

-- Every setting some mode lists: the settings of the modes.
local modeKeys = {}
for _, id in ipairs(Mode.IDS) do
  for key in pairs(PRESETS[id]) do
    modeKeys[key] = true
  end
end

local function Stored()
  return AM.Database.GetGlobalObject("mode")
end

function Mode.GetCurrent()
  local id = Stored().id
  if PRESETS[id] then
    return id
  end
  return Mode.DEFAULT
end

-- The value the current mode gives a setting, nil when it lists none (the global default applies). Read by
-- Settings.Get.
function Mode.GetValue(key)
  return PRESETS[Mode.GetCurrent()][key]
end

-- How many settings of the modes the player changed by hand to a value other than the one of their mode, i.e. how
-- many picking a mode resets. Compares values: a setting changed and changed back counts as unchanged.
function Mode.CountModified()
  local current = PRESETS[Mode.GetCurrent()]
  local count = 0
  for key in pairs(modeKeys) do
    local expected = current[key]
    if expected == nil then
      expected = AM.Settings.GetDefault(key)
    end
    if AM.Settings.Get(key) ~= expected then
      count = count + 1
    end
  end
  return count
end

-- Whether the player changed some setting of their mode (CountModified above 0).
function Mode.IsModified()
  return Mode.CountModified() > 0
end

-- The defaults of the versions before the modes, where they differ from the value the default mode gives now. A player
-- of such a version who never chose one of them gets it stored as their own value, so nothing changes for them
-- (they show as modified). Never change these: they describe released versions.
local DEFAULTS_BEFORE_MODES = {
  ledgerTab = true,
}

-- Once per account, at load: the first time a version with modes runs (no "mode" object yet), players of earlier
-- versions keep what they had. New installs start in the default mode as it is. Must run before any setting is read.
function Mode.Init()
  if AM.Database.HasGlobalObject("mode") then
    return
  end
  Stored()
  if AM.Database.IsNewInstall() then
    return
  end
  for key, value in pairs(DEFAULTS_BEFORE_MODES) do
    if not AM.Settings.HasValue(key) then
      AM.Settings.Set(key, value)
    end
  end
end

-- Makes the mode the player's and clears their own values of the settings of the modes. Fires MODE_CHANGED for the
-- views to follow.
function Mode.Apply(id)
  if not PRESETS[id] then
    error("AuctionMaster: unknown mode " .. tostring(id), 2)
  end
  Stored().id = id
  for key in pairs(modeKeys) do
    AM.Settings.Clear(key)
  end
  AM.Events.Fire("MODE_CHANGED", id)
end
