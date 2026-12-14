local _, NS = ...
local AM = NS.AuctionMaster
local addonName = AM.name

-- Which auction house is open. Forever and Classic have a neutral auction house (Booty Bay, Gadgetzan, Everlook),
-- shared by both factions and with auctions of its own, apart from the faction's. Its auctions are never stored: the
-- stored prices are those of the faction's auction house. It is told by the auctioneer when the auction house opens:
-- the faction's auctioneers belong to Horde or Alliance, the neutral ones to no faction (Booty Bay answers nil).
-- Not on Retail: whether its neutral auction house still has auctions of its own is not known.
AM.AuctionHouse = {}
local AuctionHouse = AM.AuctionHouse

-- Of the auction house opened last, kept after it closed for answers that arrive late.
local neutral = false

-- True if the auctioneer's faction (UnitFactionGroup) is that of a neutral auction house: neither Horde nor Alliance.
function AuctionHouse.IsNeutralFaction(faction)
  return faction ~= "Horde" and faction ~= "Alliance"
end

function AuctionHouse.IsNeutral()
  return neutral
end

-- Call right after our code switched the game's auction house view (SetDisplayMode, SelectBrowseResult, a click on
-- the game's tabs or rows). That stores the view mode tainted by AuctionMaster and the game keeps it while the auction
-- house is closed. The next open reads it (AuctionHouseFrameMixin:OnShow -> SetDisplayMode) and the rest of that runs
-- tainted, including OpenAllBags. The bags taint the bank, and using bag items is then blocked until /reload
-- (doc/taint-issue.md). Removing the key leaves nothing tainted to read, and the game writes the mode again itself.
-- The only write into the game's frame we allow: it takes back our own value.
-- The view stays shown, so the mode is kept here for our own views (GetDisplayMode).
local forgottenMode

function AuctionHouse.ForgetDisplayMode()
  local house = AuctionHouseFrame
  if house and house.displayMode ~= nil then
    forgottenMode = house.displayMode
    house.displayMode = nil
  end
end

-- The view the game's auction house shows (AuctionHouseFrameDisplayMode), for our views to follow; nil if it is
-- closed or the client has none. Use it instead of the game's GetDisplayMode, which answers nil after
-- ForgetDisplayMode until the game switches the view again.
function AuctionHouse.GetDisplayMode()
  local house = AuctionHouseFrame
  if not (house and house:IsShown() and house.GetDisplayMode) then
    return nil
  end
  local mode = house:GetDisplayMode()
  if mode == nil then
    return forgottenMode
  end
  return mode
end

local function OnShow()
  neutral = false
  if not AM.Client.IsRetail() and UnitExists("npc") then
    neutral = AuctionHouse.IsNeutralFaction(UnitFactionGroup("npc"))
  end
  AM.DebugLog.Log("game", "neutral auction house: %s", tostring(neutral))
end

-- A safety net for ForgetDisplayMode: the game's own view switches after one of our jumps can store the mode tainted
-- again (seen in a player's probe log: our jump, two switches by the game, then the next open ran tainted up to the
-- bags and the bank). Whatever wrote it, a mode tainted by us is removed when the auction house closes, so the next
-- OnShow -> SetDisplayMode reads nothing of ours. A secure mode is left alone.
local function OnClose()
  local house = AuctionHouseFrame
  if not (house and house.displayMode ~= nil) then
    return
  end
  local secure, taint = issecurevariable(house, "displayMode")
  if not secure and taint == AM.addonName then
    house.displayMode = nil
    AM.DebugLog.Log("game", "tainted view mode removed on close")
  end
end

local events = CreateFrame("Frame")
events:RegisterEvent("AUCTION_HOUSE_SHOW")
events:RegisterEvent("AUCTION_HOUSE_CLOSED")
events:SetScript("OnEvent", function(_, event)
  if event == "AUCTION_HOUSE_SHOW" then
    OnShow()
  else
    OnClose()
  end
end)
