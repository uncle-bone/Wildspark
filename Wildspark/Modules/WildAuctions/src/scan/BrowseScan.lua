local _, NS = ...
local AM = NS.AuctionMaster
local addonName = AM.name

-- The fallback of the full scan (AM.Scan) when ReplicateItems gets no answer: an empty browse search, paged through to
-- the end. The server sends one row per item (BrowseResultInfo: itemKey, minPrice, totalQuantity), not the single
-- auctions, so it gives the lowest price and the quantity listed, but no market price. A few seconds on Forever.
--
-- Pages are asked for one at a time, each only once the game's message system is ready, so the search never runs into
-- the throttle. The game's own browse list shows the results too, as for any browse search. Another browse search while
-- it runs (the player searches, the game's favorites) replaces the results: the scan fails then, as it does when a
-- page gets no answer within PAGE_TIMEOUT seconds or the server reports a failure.
AM.BrowseScan = {}
local BrowseScan = AM.BrowseScan

local READY_POLL = 0.5
local PAGE_TIMEOUT = 10
local MAX_PAGES = 1000 -- a guard against a server that never says the list is complete

local run -- the running scan: { results, pages, answered (the last request has its answer), onDone, onFail }
local ownCall = false

local events = CreateFrame("Frame")

local function Stop()
  run = nil
  events:UnregisterAllEvents()
end

local function Fail(reason)
  local current = run
  Stop()
  AM.DebugLog.Log("scan", "browse failed: %s, %d rows of %d pages", reason, #current.results, current.pages)
  current.onFail(reason)
end

local function Done()
  local current = run
  Stop()
  AM.DebugLog.Log("scan", "browse complete: %d rows of %d pages", #current.results, current.pages)
  current.onDone(current.results)
end

local function Query()
  local order = Enum.AuctionHouseSortOrder
  return {
    searchString = "",
    sorts = { { sortOrder = order.Price, reverseSort = false }, { sortOrder = order.Name, reverseSort = false } },
    filters = {},
    itemClassFilters = {},
  }
end

-- Sends the next request (the search itself or the next page) once the message system is ready, and fails when its
-- answer does not come in time.
local function Request(current)
  if run ~= current then
    return
  end
  if not C_AuctionHouse.IsThrottledMessageSystemReady() then
    C_Timer.After(READY_POLL, function()
      Request(current)
    end)
    return
  end
  current.pages = current.pages + 1
  local page = current.pages
  current.answered = false
  ownCall = true
  if page == 1 then
    C_AuctionHouse.SendBrowseQuery(Query())
  else
    C_AuctionHouse.RequestMoreBrowseResults()
  end
  ownCall = false
  C_Timer.After(PAGE_TIMEOUT, function()
    if run == current and current.pages == page and not current.answered then
      Fail("no answer to page " .. page)
    end
  end)
end

local function OnPage(current)
  current.answered = true
  if C_AuctionHouse.HasFullBrowseResults() then
    Done()
  elseif current.pages >= MAX_PAGES then
    Fail("more than " .. MAX_PAGES .. " pages")
  else
    Request(current)
  end
end

events:SetScript("OnEvent", function(_, event, added)
  local current = run
  if not current then
    return
  end
  if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
    current.results = C_AuctionHouse.GetBrowseResults() or {}
    OnPage(current)
  elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
    for _, row in ipairs(added or {}) do
      current.results[#current.results + 1] = row
    end
    OnPage(current)
  else
    Fail("the server reported a failure")
  end
end)

-- A browse search of anyone else replaces our results.
local hooked = false
local function InstallHooks()
  if hooked then
    return
  end
  hooked = true
  for _, name in ipairs({ "SendBrowseQuery", "SearchForFavorites", "SearchForItemKeys" }) do
    if C_AuctionHouse[name] then
      hooksecurefunc(C_AuctionHouse, name, function()
        if run and not ownCall then
          Fail("another browse search (" .. name .. ")")
        end
      end)
    end
  end
end

-- Starts the browse scan: onDone(rows) with the BrowseResultInfo of every item, or onFail(reason). Exactly one of them
-- is called, unless BrowseScan.Cancel comes first.
function BrowseScan.Start(onDone, onFail)
  BrowseScan.Cancel()
  InstallHooks()
  run = { results = {}, pages = 0, onDone = onDone, onFail = onFail, answered = false }
  events:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
  events:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
  events:RegisterEvent("AUCTION_HOUSE_BROWSE_FAILURE")
  AM.DebugLog.Log("scan", "browse started")
  Request(run)
end

-- Stops a running browse scan without calling back.
function BrowseScan.Cancel()
  if run then
    AM.DebugLog.Log("scan", "browse cancelled after %d pages", run.pages)
    Stop()
  end
end

function BrowseScan.IsRunning()
  return run ~= nil
end

-- The rows received so far by the running browse scan, 0 if none runs.
function BrowseScan.GetCount()
  return run and #run.results or 0
end
