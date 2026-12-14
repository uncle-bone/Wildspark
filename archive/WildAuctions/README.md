# WildAuctions (removed in WildSpark 2.3.1)

This is the AuctionMaster 11.9.3 auction house addon, renamed WildAuctions and built into WildSpark 2.3.0.

What was changed against upstream AuctionMaster:
- The Changelog link, the Discord link and the version line are gone from the options window.
- The changelog window, the Discord popup, the update chat message and the `/am changelog` and `/am announce` commands are removed.
- The AM circle on the auction house frame is replaced by a gold gavel and coin emblem.
- The Sell options have a new "Undercut the lowest price by" setting, 0 to 50 percent. 0 turns it off. The sell form starts its price that much below the lowest auction of the item.

The saved variables of the addon are `AuctionMasterDB`.

To bring it back:
1. Copy this folder to `Interface/AddOns/WildAuctions`. The TOC inside is `WildAuctions.toc`, so the folder name must stay `WildAuctions`.
2. The addon then loads on its own. Open its options with `/am options`, with the cogwheel in the auction house title bar, or from the game's AddOns settings.
3. WildSpark 2.3.1 has no Auctions tab. If you want that tab back, take `Wildspark/Menu.lua`, `Wildspark/Diag.lua`, `Wildspark/Locales/enUS.lua` and the TOC notes from the tag `v2.3.0`.

The whole two-folder package is still in the release `v2.3.0`.
