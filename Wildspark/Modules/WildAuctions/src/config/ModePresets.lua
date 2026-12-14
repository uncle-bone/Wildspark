local _, NS = ...
local AM = NS.AuctionMaster
local addonName = AM.name

-- What each mode (AM.Mode) changes: per mode, the settings whose value differs from their global default
-- (Settings.Define in the feature's file). The global defaults are the leanest values, those of a player who wants
-- the least, so a mode only lists what it adds. A mode does not inherit from another: each lists all its values.
--
-- For every new setting decide: what is its global default, and which modes override it? A setting that some mode
-- lists here is "of the mode": picking a mode resets it, and changing it by hand marks the mode as modified.
AM.ModePresets = {
  adventurer = {
    craftPanel = true,
    leveling = true,
  },
  crafter = {
    recipesTab = true,
    craftPanel = true,
    leveling = true,
    disenchantTooltip = true,
  },
  trader = {
    recipesTab = true,
    craftPanel = true,
    leveling = true,
    disenchantTooltip = true,
    ledgerTab = true,
    autoScan = true,
  },
}
