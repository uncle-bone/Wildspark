local _, NS = ...
local AM = NS.AuctionMaster
local addonName = AM.name
local L = AM.L

local LOGO = "|T" .. AM.assets .. "logo:14|t"

local BIND_ON_PICKUP = 1
local QUEST_ITEM = 4

-- Whether the item could be put on the auction house. This is false for items that are
-- bound to the player or that can never be traded, and unknown (false) while the item
-- data is not loaded yet.
local function IsSellable(itemId, location)
  local bindType = select(14, C_Item.GetItemInfo(itemId))
  if not bindType or bindType == BIND_ON_PICKUP or bindType == QUEST_ITEM then
    return false
  end
  if location and C_Item.IsBound and C_Item.IsBound(location) then
    return false
  end
  return true
end

-- How much of the market data the tooltip shows: "full" (the default), "compact" (two lines) or "off".
AM.Tooltip.MARKET_MODES = { "full", "compact", "off" }
AM.Settings.Define("marketTooltip", "full")

function AM.Tooltip.GetMarketMode()
  return AM.Settings.Get("marketTooltip")
end

function AM.Tooltip.SetMarketMode(mode)
  AM.Settings.Set("marketTooltip", mode)
end

-- Which prices the tooltip shows: "stack" (the default) for the whole stack, "single" for a single item. Holding Alt
-- shows the other kind.
AM.Tooltip.PRICE_MODES = { "stack", "single" }
AM.Settings.Define("priceTooltip", "stack")

function AM.Tooltip.GetPriceMode()
  return AM.Settings.Get("priceTooltip")
end

function AM.Tooltip.SetPriceMode(mode)
  AM.Settings.Set("priceTooltip", mode)
end

-- Nothing is known of an item before the first full scan (unless it was searched): the tooltip says so, instead of
-- "No auctions found", which would be a guess.
local function HasFullScan()
  return AM.Scan.GetLastSuccess() ~= nil
end

local function AddPriceLine(tooltip, label, price, labelColor)
  AM.Tooltip.AddDoubleLine(tooltip, label, AM.FormatMoney(price, true), labelColor or HIGHLIGHT_FONT_COLOR,
    HIGHLIGHT_FONT_COLOR)
end

-- The item whose data was requested by the last tooltip fill, so the tooltip is redrawn when it arrives.
local awaitedItem
local requested = {} -- itemId -> true once its data was requested by a tooltip

AM.Tooltip.AddItemCallback(function(tooltip, itemId, location, count, itemDbKey, source)
  awaitedItem = nil
  local mode = AM.Tooltip.GetMarketMode()
  if mode == "off" then
    return
  end
  -- Without a key (the item data is not loaded yet, or the item stands for any level) nothing is known about the
  -- auctions, which is not the same as no auctions: only the vendor price is shown then.
  local listed, listedCount
  if itemDbKey then
    listed, listedCount = AM.ItemStore.Get(itemDbKey)
  end
  local stackCount = count or (location and C_Item.GetStackCount(location)) or 1
  local vendorPrice = AM.RecipeCost.GetVendorPrice(itemId)
  -- Market and lowest price are for the whole stack or for a single item (see GetPriceMode); Alt shows the other.
  local byStack = stackCount > 1 and IsAltKeyDown() == (AM.Tooltip.GetPriceMode() == "single")
  local multiplier = byStack and stackCount or 1

  local function AddVendorLine()
    if not vendorPrice then
      return
    end
    if stackCount > 1 then
      AddPriceLine(tooltip, L["TOOLTIP_VENDOR_STACK"]:format(stackCount), vendorPrice * stackCount)
    else
      AddPriceLine(tooltip, L["TOOLTIP_VENDOR"], vendorPrice)
    end
  end

  -- What a vendor pays for the item a recipe makes: the tooltips of a trainer's and a recipe item's recipe do not show
  -- it. Nil everywhere else, as the game shows the sell price itself there.
  local sellPrice
  if source == "trainer" or source == "crafted" then
    sellPrice = select(11, C_Item.GetItemInfo(itemId))
    if not sellPrice or sellPrice <= 0 then
      sellPrice = nil
    end
  end
  local function AddSellLine()
    if sellPrice then
      AddPriceLine(tooltip, L["TOOLTIP_SELL_PRICE"], sellPrice)
    end
  end

  -- The market price outlives the listings (stale ones are pruned on load), so it is shown whenever
  -- it is known, even if the item is not listed right now.
  local marketPrice = itemDbKey and AM.ItemStore.GetMarketPrice(itemDbKey)
  local marketValue = marketPrice and marketPrice.price

  if (listed or marketValue) and mode == "compact" then
    -- One line: logo, count, lowest price and market value.
    local details = {}
    if listed then
      details[#details + 1] = L["TOOLTIP_MIN_SHORT"]:format(AM.FormatMoney(listed * multiplier, true))
    end
    if marketValue then
      details[#details + 1] = L["TOOLTIP_MARKET_SHORT"]:format(AM.FormatMoney(marketValue * multiplier, true))
    end
    local text = table.concat(details, ", ")
    if listed then
      text = L["TOOLTIP_LISTED"]:format(AM.FormatCount(listedCount)) .. ": " .. text
    else
      text = L["TOOLTIP_NO_AUCTIONS"] .. ", " .. text
    end
    -- No wrapping: the tooltip widens to the line instead of breaking it.
    GameTooltip_AddHighlightLine(tooltip, LOGO .. " " .. text, false)
    AddSellLine()
  elseif listed or marketValue then
    GameTooltip_AddColoredDoubleLine(tooltip, LOGO .. " " .. L["TOOLTIP_TITLE"],
      listed and L["TOOLTIP_LISTED"]:format(AM.FormatCount(listedCount)) or L["TOOLTIP_NO_AUCTIONS"],
      NORMAL_FONT_COLOR, HIGHLIGHT_FONT_COLOR)
    AddVendorLine()
    if marketValue then
      AddPriceLine(tooltip, L["TOOLTIP_MARKET_VALUE_DAYS"], marketValue * multiplier)
    end
    if listed then
      AddPriceLine(tooltip, L["TOOLTIP_MIN_PRICE_SCAN"], listed * multiplier)
    end
    AddSellLine()
  elseif itemDbKey and C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(itemId)
      and not requested[itemId] then
    -- Whether it can be sold is not known yet (an item never seen, e.g. what a recipe at a trainer makes): ask for its
    -- data and redraw the tooltip once it is there, instead of treating it as not sellable.
    -- Once per item: if the game cannot deliver it, the tooltip is not redrawn over and over.
    requested[itemId] = true
    awaitedItem = itemId
    C_Item.RequestLoadItemDataByID(itemId)
    AddVendorLine()
  elseif itemDbKey and IsSellable(itemId, location) then
    GameTooltip_AddHighlightLine(tooltip, LOGO .. "  " .. (HasFullScan() and L["TOOLTIP_NO_AUCTIONS"] or L["TOOLTIP_NO_SCAN"]))
    AddVendorLine()
    AddSellLine()
  elseif vendorPrice or sellPrice then
    GameTooltip_AddColoredLine(tooltip, LOGO .. " " .. L["TOOLTIP_TITLE"], NORMAL_FONT_COLOR)
    AddVendorLine()
    AddSellLine()
  end
end)

-- Battle pets have a tooltip of their own that only takes plain lines; the double lines of the full mode are built by
-- AM.Tooltip.AddPetDoubleLine. The mode (full or compact) is the same as for items; a pet is always a single
-- item, so no stack prices. The auction house adds its own lines below ours.
AM.Tooltip.AddPetCallback(function(tooltip, itemDbKey)
  local mode = AM.Tooltip.GetMarketMode()
  if mode == "off" or not itemDbKey then
    return
  end
  local listed, listedCount = AM.ItemStore.Get(itemDbKey)
  local marketPrice = AM.ItemStore.GetMarketPrice(itemDbKey)
  local marketValue = marketPrice and marketPrice.price
  local function Add(text, color)
    color = color or HIGHLIGHT_FONT_COLOR
    tooltip:AddLine(text, color.r, color.g, color.b)
  end
  if not listed and not marketValue and not HasFullScan() then
    Add(LOGO .. " " .. L["TOOLTIP_NO_SCAN"])
    return
  end
  local listedText = listed and L["TOOLTIP_LISTED"]:format(AM.FormatCount(listedCount)) or L["TOOLTIP_NO_AUCTIONS"]

  if mode == "compact" then
    local details = {}
    if listed then
      details[#details + 1] = L["TOOLTIP_MIN_SHORT"]:format(AM.FormatMoney(listed, true))
    end
    if marketValue then
      details[#details + 1] = L["TOOLTIP_MARKET_SHORT"]:format(AM.FormatMoney(marketValue, true))
    end
    Add(LOGO .. " " .. listedText .. (#details > 0 and ": " .. table.concat(details, ", ") or ""))
    return
  end
  AM.Tooltip.AddPetDoubleLine(tooltip, LOGO .. " " .. L["TOOLTIP_TITLE"], listedText, NORMAL_FONT_COLOR,
    HIGHLIGHT_FONT_COLOR)
  if marketValue then
    AM.Tooltip.AddPetDoubleLine(tooltip, L["TOOLTIP_MARKET_VALUE_DAYS"], AM.FormatMoney(marketValue, true),
      HIGHLIGHT_FONT_COLOR, HIGHLIGHT_FONT_COLOR)
  end
  if listed then
    AM.Tooltip.AddPetDoubleLine(tooltip, L["TOOLTIP_MIN_PRICE_SCAN"], AM.FormatMoney(listed, true),
      HIGHLIGHT_FONT_COLOR, HIGHLIGHT_FONT_COLOR)
  end
end)

-- Pressing or releasing Alt switches between stack and single item prices, and on a recipe item between the recipe and
-- the item it makes, so redraw the open tooltip.
local altWatcher = CreateFrame("Frame")
altWatcher:RegisterEvent("MODIFIER_STATE_CHANGED")
-- The data of an item the open tooltip waits for has arrived: redraw it, now with the right lines.
altWatcher:RegisterEvent("GET_ITEM_INFO_RECEIVED")
altWatcher:SetScript("OnEvent", function(_, event, arg1)
  -- Not in combat: the game may hide parts of an item tooltip then too (a running cooldown), and a redraw from our code
  -- could not read them.
  if InCombatLockdown() or not (GameTooltip:IsShown() and GameTooltip.RefreshData
      and AM.Tooltip.ShowsItem(GameTooltip)) then
    return
  end
  if event == "MODIFIER_STATE_CHANGED" and (arg1 == "LALT" or arg1 == "RALT") then
    GameTooltip:RefreshData()
  elseif event == "GET_ITEM_INFO_RECEIVED" and arg1 == awaitedItem then
    if AM.DebugLog.IsEnabled() then
      AM.DebugLog.Log("tooltip", "item %d data arrived, bind type %s", arg1, tostring(select(14, C_Item.GetItemInfo(arg1))))
    end
    awaitedItem = nil
    GameTooltip:RefreshData()
  end
end)
