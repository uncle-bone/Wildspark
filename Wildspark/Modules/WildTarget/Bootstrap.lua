-- WildTarget: the Dungeon Tracker addon, kept inside WildSpark as a module.
-- The module keeps its own DT table so Data.lua, Core.lua and UI.lua keep
-- their own names while WildSpark passes its addon table to every file.
local addonName, ns = ...

local DT = {}
ns.WildTarget = DT

DT.name = "WildTarget"
DT.addonName = addonName
DT.embedded = true
DT.folder = "Interface\\AddOns\\WildSpark\\Modules\\WildTarget"
