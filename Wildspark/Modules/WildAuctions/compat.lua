-- WoW Forever compatibility shims.
-- Forever runs on the modern (Mainline 12.x) client, where several globals aux
-- relied on in Classic Era were moved into C_* namespaces. Module environments
-- (libs/package.lua) look names up here before _G, so the rest of aux can keep
-- calling the old names. Nothing in here is written to _G.

local _, root = ...
local addon_table = root.WildAuctions or {}
root.WildAuctions = addon_table
addon_table.compat = addon_table.compat or {}
local compat = addon_table.compat
local _G = _G

-- The package loader owns the module environment; the game's global `require`
-- does not exist on Forever. Enter aux through its callable addon namespace so
-- the compatibility shims below can resolve C_* APIs in the module environment.
addon_table 'aux'

local function shim(name, replacement)
    if _G[name] == nil and replacement ~= nil then
        compat[name] = replacement
    end
end

-- Forever has no global GetItemInfo (12.0 moved it to C_Item). aux also passes an
-- itemstring ("item:9421::::::0"), which the new call may not take, so try the ID in it.
if _G.GetItemInfo == nil and C_Item and C_Item.GetItemInfo then
    local function get_item_info(item)
        local name, link, quality, level, requirement, class, subclass, max_stack, slot, texture, sell_price = C_Item.GetItemInfo(item)
        if name == nil and type(item) == 'string' then
            local id = string.match(item, '^item:(%d+)')
            if id then
                name, link, quality, level, requirement, class, subclass, max_stack, slot, texture, sell_price = C_Item.GetItemInfo(tonumber(id))
            end
        end
        return name, link, quality, level, requirement, class, subclass, max_stack, slot, texture, sell_price
    end
    compat.GetItemInfo = get_item_info
end
shim('GetItemQualityColor', C_Item and C_Item.GetItemQualityColor)
shim('GetCoinTextureString', C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString)
shim('PlaySound', C_Sound and C_Sound.PlaySound)
shim('NumberFont_Normal_Med', _G.NumberFontNormal or _G.GameFontHighlightSmall)

if _G.GetMerchantItemInfo == nil and C_MerchantFrame and C_MerchantFrame.GetItemInfo then
    compat.GetMerchantItemInfo = function(index)
        local info = C_MerchantFrame.GetItemInfo(index)
        if info then
            return info.name, info.texture, info.price, info.stackCount, info.numAvailable, info.isPurchasable, info.isUsable, info.hasExtendedCost
        end
    end
end

-- The auction house UI is an AddOn that loads on demand. aux reads its category
-- table (AuctionCategories) and hides its frame, so make sure it is loaded when
-- the auction house opens.
compat.compat_load_auction_house_ui = function()
    local load = C_AddOns and C_AddOns.LoadAddOn or _G.LoadAddOn
    if not AuctionHouseFrame and load then
        load('Blizzard_AuctionHouseUI')
    end
end
