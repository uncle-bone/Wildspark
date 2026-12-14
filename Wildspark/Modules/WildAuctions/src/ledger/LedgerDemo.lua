local _, NS = ...
local AM = NS.AuctionMaster
local addonName = AM.name

-- Demo mode of the ledger for recordings (hidden developer command "/am demo on|off"): replaces the ledger of the
-- current auction house with 30 days of made-up trades of about 30 items, priced around their current auctions and market
-- price, and puts the real ledger back when turned off (Ledger.StartDemo / StopDemo). Never touches market data.
AM.LedgerDemo = {}
local LedgerDemo = AM.LedgerDemo

-- itemId -> { units per auction trade = { min, max }, units per vendor purchase = { min, max }, sell = unit price of a
-- sale relative to the item's price { low, high } (purchases are BUY_LOW to BUY_HIGH), back = share of the posts that
-- come back unsold }. The mix gives every finding of the Overview: a top earner, a best seller (Silk Cloth), a loss (Firebloom sells
-- below its cost), items that never sell (Heavy Leather), stock, and days with a net below 0. The rest are items with
-- many auctions on Forever, so the Items list is long and varied.
local ITEMS = {
  [2589] = { auction = { 20, 100 }, sell = { 1.0, 1.3 }, back = 0.15 }, -- Linen Cloth
  [2592] = { auction = { 20, 100 }, sell = { 1.0, 1.25 }, back = 0.2 }, -- Wool Cloth
  [14047] = { auction = { 10, 60 }, sell = { 1.1, 1.4 }, back = 0.25 }, -- Runecloth
  [2318] = { auction = { 10, 60 }, sell = { 0.95, 1.3 }, back = 0.3 }, -- Light Leather
  [2319] = { auction = { 10, 60 }, sell = { 1.0, 1.35 }, back = 0.2 }, -- Medium Leather
  [4304] = { auction = { 10, 40 }, sell = { 1.1, 1.4 }, back = 0.1 }, -- Thick Leather
  [2835] = { auction = { 20, 100 }, sell = { 0.9, 1.2 }, back = 0.4 }, -- Rough Stone
  [2770] = { auction = { 10, 60 }, sell = { 1.0, 1.3 }, back = 0.15 }, -- Copper Ore
  [2772] = { auction = { 10, 60 }, sell = { 0.7, 0.95 }, back = 0.25 }, -- Iron Ore (sells below its cost)
  [3575] = { auction = { 5, 40 }, sell = { 1.05, 1.35 }, back = 0.2 }, -- Iron Bar
  [3860] = { auction = { 5, 40 }, sell = { 1.2, 1.5 }, back = 0.1 }, -- Mithril Bar
  [2447] = { auction = { 5, 40 }, sell = { 1.0, 1.4 }, back = 0.3 }, -- Peacebloom
  [2450] = { auction = { 5, 40 }, sell = { 1.0, 1.3 }, back = 0.2 }, -- Briarthorn
  [2452] = { auction = { 5, 20 }, sell = { 1.1, 1.5 }, back = 0.15 }, -- Swiftthistle
  [3356] = { auction = { 5, 20 }, sell = { 1.1, 1.4 }, back = 0.1 }, -- Kingsblood
  [3355] = { auction = { 5, 20 }, sell = { 1.0, 1.3 }, back = 0.35 }, -- Wild Steelbloom
  [785] = { auction = { 5, 40 }, sell = { 1.0, 1.3 }, back = 0.2 }, -- Mageroyal
  [765] = { auction = { 5, 40 }, sell = { 0.95, 1.2 }, back = 0.45 }, -- Silverleaf
  [3820] = { auction = { 5, 20 }, sell = { 1.0, 1.3 }, back = 0.2 }, -- Stranglekelp
  [10940] = { auction = { 5, 30 }, sell = { 1.1, 1.4 }, back = 0.1 }, -- Strange Dust
  [11137] = { auction = { 5, 20 }, sell = { 1.1, 1.5 }, back = 0.15 }, -- Vision Dust
  [6358] = { auction = { 10, 40 }, sell = { 1.0, 1.3 }, back = 0.3 }, -- Oily Blackmouth
  [6362] = { auction = { 10, 40 }, sell = { 1.1, 1.3 }, back = 1 }, -- Raw Rockscale Cod (never sells)
  -- the best seller: many units at a thin margin; Mithril Ore (few units, wide margin) earns more
  [4306] = { auction = { 100, 400 }, sell = { 1.0, 1.2 }, back = 0.15 }, -- Silk Cloth
  [4338] = { auction = { 20, 200 }, sell = { 1.0, 1.4 }, back = 0.35 }, -- Mageweave Cloth
  [4291] = { vendor = { 5, 20 } }, -- Silken Thread
  [8343] = { vendor = { 5, 20 } }, -- Heavy Silken Thread
  [4625] = { auction = { 5, 20 }, sell = { 0.6, 0.9 }, back = 0.3 }, -- Firebloom
  [3858] = { auction = { 10, 60 }, sell = { 1.3, 1.6 }, back = 0.1 }, -- Mithril Ore
  [4234] = { auction = { 10, 40 }, sell = { 1.2, 1.4 }, back = 1 }, -- Heavy Leather
}

local HOUR = 3600
local DAY = 24 * HOUR
-- the demo stays within the fewest days the ledger keeps every event (Ledger.KEEP_DAYS), so nothing is combined
local SPAN = 29 * DAY
-- the game's cut of a sale and the deposit of a 12 hour auction (share of the merchant's sell price)
local CUT = 0.05
local DEPOSIT_SHARE = 0.15
-- unit prices of purchases relative to the item's price
local BUY_LOW, BUY_HIGH = 0.7, 1.0
-- share of the auctions that come back which were canceled (the rest expired)
local CANCEL_SHARE = 0.3

local function Between(low, high)
  return low + math.random() * (high - low)
end

local function SellPrice(itemId)
  return select(11, C_Item.GetItemInfo(itemId))
end

-- The unit price the item trades at now: its market price, else its lowest auction; nil if neither is known.
local function AuctionPrice(key)
  local market = AM.ItemStore.GetMarketPrice(key)
  if market and market.price > 0 then
    return market.price
  end
  local low = AM.ItemStore.Get(key)
  return low
end

-- The unit price a merchant sells the item at: as seen at a merchant, else four times its sell price.
local function VendorPrice(itemId)
  local price = AM.MerchantScanner.GetPrice(itemId)
  if price then
    return price
  end
  local sellPrice = SellPrice(itemId)
  return sellPrice and sellPrice > 0 and sellPrice * 4 or nil
end

-- Auction purchases and posts every 6 to 30 hours; a post only of what was bought before, so every sale has a cost.
-- The stock of an item stays below two of its largest trades.
-- A post sells, or comes back (canceled or expired, losing its deposit) and its units stay in stock.
local function AddAuctionTrades(trades, key, itemId, spec, now)
  local base = AuctionPrice(key)
  if not base then
    AM.DebugLog.Log("ledger", "demo: no price for %s, left out", key)
    return
  end
  local minCount, maxCount = spec.auction[1], spec.auction[2]
  local sellPrice = SellPrice(itemId) or 0
  local stock = 0
  local at = now - SPAN + math.random(0, 12 * HOUR)
  while at < now - HOUR do
    -- buys again only while less than one full post is in stock, so units that come back do not pile up
    if stock < minCount or (stock < maxCount and math.random() < 0.45) then
      local count = math.random(minCount, maxCount)
      trades[#trades + 1] = { at = at, type = AM.Ledger.BOUGHT, item = key, count = count,
        price = math.floor(base * Between(BUY_LOW, BUY_HIGH) * count) }
      stock = stock + count
    else
      local count = math.random(minCount, math.min(maxCount, stock))
      local price = math.floor(base * Between(spec.sell[1], spec.sell[2]) * count)
      local deposit = math.floor(sellPrice * count * DEPOSIT_SHARE)
      if math.random() < spec.back then
        -- an expired auction ran its 12 hours, a canceled one was taken down earlier
        local canceled = math.random() < CANCEL_SHARE
        local type = canceled and AM.Ledger.CANCELED or AM.Ledger.EXPIRED
        local createdAt = canceled and at - math.random(HOUR, 11 * HOUR) or at - 12 * HOUR
        trades[#trades + 1] = { at = at, type = type, item = key, count = count, price = price, deposit = deposit,
          createdAt = createdAt }
      else
        trades[#trades + 1] = { at = at, type = AM.Ledger.SOLD, item = key, count = count, price = price,
          deposit = deposit, fee = math.floor(price * CUT), createdAt = at - math.random(HOUR, 11 * HOUR) }
        stock = stock - count
      end
    end
    at = at + math.random(6 * HOUR, 30 * HOUR)
  end
end

-- Merchant purchases every 2 to 5 days.
local function AddVendorTrades(trades, key, itemId, spec, now)
  local minCount, maxCount = spec.vendor[1], spec.vendor[2]
  local unit = VendorPrice(itemId)
  if not unit then
    AM.DebugLog.Log("ledger", "demo: no vendor price for %s, left out", key)
    return
  end
  local at = now - SPAN + math.random(0, DAY)
  while at < now - HOUR do
    local count = math.random(minCount, maxCount)
    trades[#trades + 1] = { at = at, type = AM.Ledger.VENDOR_BOUGHT, item = key, count = count, price = unit * count }
    at = at + math.random(2 * DAY, 5 * DAY)
  end
end

local function Build()
  local now = time()
  local trades = {}
  for itemId, spec in pairs(ITEMS) do
    local key = AM.ItemDbKey.ForItem(itemId)
    if key then
      if spec.auction then
        AddAuctionTrades(trades, key, itemId, spec, now)
      end
      if spec.vendor then
        AddVendorTrades(trades, key, itemId, spec, now)
      end
    end
  end
  AM.Ledger.StartDemo(UnitGUID("player"), trades)
end

-- Shows the demo ledger (built anew if it is shown already), once the data of every demo item is loaded (sell prices).
function LedgerDemo.Start()
  local waiting = 0
  for itemId in pairs(ITEMS) do
    waiting = waiting + 1
  end
  for itemId in pairs(ITEMS) do
    Item:CreateFromItemID(itemId):ContinueOnItemLoad(function()
      waiting = waiting - 1
      if waiting == 0 then
        Build()
      end
    end)
  end
end

-- Puts the real ledger back.
function LedgerDemo.Stop()
  AM.Ledger.StopDemo()
end

-- A demo left on stops all recording and cannot be marked in the ledger itself (it is shown for screenshots), so the
-- developer is reminded in the chat at every login while it is on. English only: the demo is a hidden developer
-- command. Level "quiet" so no chat setting hides it; players never see it, as they never start the demo.
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self)
  self:UnregisterEvent("PLAYER_LOGIN")
  -- later than the login messages of other addons, which would push it out of sight
  C_Timer.After(3, function()
    if AM.Ledger.IsDemo() then
      AM.Print("|cffff2020DEMO LEDGER IS ON: nothing is recorded. Type /am demo off to end it.|r", "quiet")
    end
  end)
end)
