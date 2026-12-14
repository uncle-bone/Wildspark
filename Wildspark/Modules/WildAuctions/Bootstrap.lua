-- WildAuctions, kept whole inside WildSpark as a module. It has a table of its own, so the
-- module files keep their own namespace while the addon table stays WildSpark's.
local addonName, ns = ...

local AM = {}
ns.AuctionMaster = AM

AM.name = "WildAuctions"
AM.addonName = addonName
AM.embedded = true
AM.folder = "Interface\\AddOns\\WildSpark\\Modules\\WildAuctions"
AM.assets = AM.folder .. "\\assets\\"
