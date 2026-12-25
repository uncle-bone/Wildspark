-- WildLayers: Layer Anarchy, kept inside WildSpark as a module.
-- The module keeps its own LA table so Core.lua, UI.lua and the network files
-- keep their own names while WildSpark passes its addon table to every file.
local addonName, ns = ...

local WL = {}
ns.WildLayers = WL
_G.WildLayers = WL

WL.name = "WildLayers"
WL.addonName = addonName
WL.embedded = true
WL.folder = "Interface\\AddOns\\WildSpark\\Modules\\WildLayers"
