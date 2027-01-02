WildSpark 2.15.14
2.15.14: Every release build now refreshes the Warcraft Logs US PvE rankings before it packages the ZIP, so each build ships with the newest available rankings. The README snapshot line is updated to match. Includes the 2.15.13 fix for Meeting Stones, benches, chairs and other random objects being highlighted as quest objects.

WildSpark 2.15.13
2.15.13: Fixes Meeting Stones, benches, chairs and other random objects being highlighted as quest objects. Meeting Stones are now hidden from WildSpark, and quest matching no longer uses single shared words or a small part of an object's name, so random objects are not highlighted as quests.

WildSpark 2.15.12
2.15.12: Removes the AutoLayer and Layer Hop networks from WildLayers. WildLayers now uses LayerSwap and VoidNet only and no longer joins AutoLayer's "layer" chat channels. Removes the "Ask AutoLayer hosts too" option and the "Ask AutoLayer" button; keeps LayerSwap and VoidNet swaps, hosting, "Search more", the box, layers list, statistics and settings. Old AutoLayer and Layer Hop saved data is cleaned up.

WildSpark 2.15.11
2.15.11: Updates WildGroups to LFG Forever 4.6.0 (Show class icons for groups, saved for each character; Gamepad UI popup, dropdown and navigation fixes) and WildFire to Camping Kit 1.14.1 (/ck find brings the kit back, camp search is now /ck search, Iron Oven and Cookie's Feast mix-up fix, close and fade fix). WildLayers now waits 30 seconds after login before joining its channels, so global channels like General /1 and Trade /2 join first, and never swaps or replaces a channel you already joined or changes your channel order. Refreshes the GearScore database from aotc.gg 1.1.0-20261230 (1,359,397 players). Checks other embedded sources and finds them current. Bundles Warcraft Logs US PvE rankings snapshot 2026-12-31T02:41:03Z (16,357 players, 80,532 boss rows).

WildSpark 2.15.10
2.15.10: Updates WildLayers to Layer Anarchy 0.2.9 (password boxes for its channels close and the channel is skipped for a day, at most 5 WildLayers channels, the game cap notice wraps to two lines, VoidNet follows Murrathe Tinkerline, new conflicting layer addons) and keeps WildLayers' own channels behind the player's channels (General /1, Trade /2 and so on), moving only its own channels and never replacing a channel you already joined. Checks NewBuffWhoDis 1.0.39 (caster code is unchanged from 1.0.38; its standalone update notice is not included). Bundles Warcraft Logs US PvE rankings snapshot 2026-12-30T15:06:43Z (15,878 players, 76,798 boss rows).

WildSpark 2.15.9
2.15.9: Performance pass to reduce lag and stuttering. WildFire merges player aura changes into one queued refresh instead of a full kit refresh for every event; WildBuffs scans every 0.5 s and checks only your real group and the nameplates the game shows; WildInfo buff casters no longer reinstall hooks or rewrite CVars on aura events; the WildInfo city nameplate option registers its events and 2 s check only while it is on; WildTarget's Shift-click overlay updates only while Shift is held; WildSpark stops polling CVars and targets while it is off; WildFire glows and the kit edge ticker idle without work; old WildBuffs and WildGS Nearby session records are pruned. Bundles Warcraft Logs US PvE snapshot 2026-12-29T09:32:10Z (13,965 players, 68,494 boss rows).

WildSpark 2.15.8
2.15.8: Adds a WildInfo option, "Hide friendly nameplates in cities". Friendly player, pet and NPC nameplates are hidden in cities and sanctuaries; enemy nameplates stay visible; leaving the city or turning the option off shows them again. The game's own nameplate settings are not changed.

WildSpark 2.15.7
2.15.7: Updates WildFire to Camping Kit 1.14.0 (whole-zone camp search and Join invites), WildGroups to LFG Forever 4.4.0 (Hide players for, Hidden players and groups reset), WildGS to GearScore Forever 1.6.5 (talent tooltip option), and WildRolls to ForeverLootRollMover 1.3.14 (guarded Alt+drag capture). Guards the WildInfo ability tooltip preview when WildInfo is disabled. Refreshes the GearScore database (aotc.gg 1.1.0-20261228, 1,293,118 players) and bundles Warcraft Logs US PvE snapshot 2026-12-28T17:46:29Z (13,212 players, 63,560 boss rows).

WildSpark 2.15.6
2.15.6: Fixes duplicate WildLayers command help lines at login caused by the /ws layers wrapper replacing extra /wl command registration, and makes the standalone Layer Anarchy check match loaded folders and titles so another layer addon cannot run beside WildLayers and double swap actions. Bundles Warcraft Logs US PvE snapshot 2026-12-27T15:44:41Z (11,579 players, 55,954 boss rows).

WildSpark 2.15.5
2.15.5: Updates WildGroups to LFG Forever 4.3.0 (redesigned 1-star warning with class icon, class-colored name, labelled rows and clickable rating stars), WildLayers to Layer Anarchy 0.2.8 (lockdown-safe channel joins, split VoidNet channels with hourly picks and same-channel retries, new layer conflict entries), WildInfo caster details to NewBuffWhoDis 1.0.38 logic, and the Lueur-based glow code with Lueur 2.3.0 fixes (GUID parsing, profession detection, silhouette FOV and zoom smoothing); WildSpark keeps its own effect set and does not add the standalone Pond effect. Bundles Warcraft Logs US PvE snapshot 2026-12-27T14:33:39Z (11,415 players, 53,836 boss rows).

WildSpark 2.15.4
2.15.4: Fixes WildLayers loading twice when the standalone Layer Anarchy addon is also installed. WildLayers now detects a loaded LayerAnarchy addon, turns itself off at login with a notice, and offers to disable LayerAnarchy. Remove the Layer Anarchy addon folder or turn it off in the addon list to run WildLayers inside WildSpark. Bundles Warcraft Logs US PvE snapshot 2026-12-25T17:43:45Z (8,706 players, 36,962 boss rows).

WildSpark 2.15.3
2.15.3: Adds optional Naowh Forever and EllesmereUI compatibility for WildSpark and all modules: LibDataBroker launchers for the Naowh Forever Top Bar, the Naowh minimap button flyout and EllesmereUI DataBars broker blocks, plus a WildSpark section with module switches and page buttons in the EllesmereUI options panel. WildSpark keeps its own window look and saved settings. Bundles Warcraft Logs US PvE snapshot 2026-12-25T17:43:45Z (8,706 players, 36,962 boss rows).

WildSpark 2.15.2
2.15.2: Redesigns the WildLayers box and its panels with a WildSpark look (dark violet, gold-bronze border, WildLayers mark, violet/cyan/pink accent bar, gold Swap button) and keeps the same information and controls. Updates WildGS to GearScore Forever 1.6.4 with the talent tooltip name fix. Bundles Warcraft Logs US PvE snapshot 2026-12-25T17:43:45Z (8,706 players, 36,962 boss rows).

WildSpark 2.15.1
2.15.1: Fixes WildLayers login errors by loading the WildLayers network and stats files after its core file, and fixes the duplicate WildLayers keybinding header warning. Bundles Warcraft Logs US PvE snapshot 2026-12-25T17:43:45Z (8,706 players, 36,962 boss rows).

WildSpark 2.15.0
2.15.0: Adds the WildLayers module (Layer Anarchy v0.2.7 by srhinos, with permission), with its own tab, settings, minimap button and /wl commands; saved data is in WildLayersDB. Replaces the module tab icons and minimap button with the new WildSpark artwork. Adds a Reset button to the WildTarget panel to clear all boss marks of the current dungeon or raid, and Shift-click on a boss tile to clear its death mark. Updates WildGroups to LFG Forever 4.2.0 with client-language placeholders and message preview tooltips. Bundles Warcraft Logs US PvE snapshot 2026-12-25T17:43:45Z (8,706 players, 36,962 boss rows).

WildSpark 2.14.2
2.14.2: Fixes WildTarget boss marks staying after the weekly raid reset. Each saved kill now stores its time, and kills older than the last weekly reset for your realm region are dropped on load. Old saved marks without a time are cleared once. Adds /ws target clear. Bundles Warcraft Logs US PvE snapshot 2026-12-24T02:37:05Z (5,164 players, 21,971 boss rows).

WildSpark 2.14.1
2.14.1: Renames the embedded camping kit from Camping Kit to WildFire in chat announcements, the kit print prefix, tooltips, menus, map filters, camp search and settings. WildFire still shares camps over the Camping Kit message prefix and CK... channels, receives camps from Camping Kit users, skips chat pins starting with either WildFire: or Camping Kit:, and keeps existing saved settings and keybindings. Bundles Warcraft Logs US PvE snapshot 2026-12-23T16:37:08Z (4,768 players, 17,588 boss rows).

WildSpark 2.14.0
2.14.0: Adds a bundled GearScore database of level-60 players from the aotc.gg snapshot 2026-12-22T13:05:14Z (1,112,185 players: US, EU, KR, TW). The Group Finder, hover panels, player tooltips and /gs group show scores for players you have not inspected. Inspected and shared scores still replace the database value when they are newer. Syncs WildGS with GearScore Forever 1.6.3 (history curve removed) and adds /gs db and a /ws diag database line. Refresh the database with python .github/scripts/update_wildgs_scores.py --aotc-latest. Bundles Warcraft Logs US PvE snapshot 2026-12-23T16:37:08Z (4,768 players, 17,588 boss rows).

WildSpark 2.13.1
2.13.1: Fixes the WildGS group finder option: rows show GearScore only for players with a known score (no "GS ?" on unknown players), new scores refresh visible rows at once, and failed hover requests retry after 10 minutes. Updates WildGroups to LFG Forever 4.1.0 with View Warcraft Logs in right-click menus, a Show character links option and the renamed Character link region setting. Bundles Warcraft Logs US PvE snapshot 2026-12-23T16:37:08Z (4,768 players, 17,588 boss rows).

WildSpark 2.13.0
2.13.0: Removes the unchecked WildInfo features (quest drops, respawn times, aotc.gg rankings) and their data to fix stutter, trims WildSpark.toc and the package from 156 MB to about 22 MB unpacked, and lowers remaining tooltip overhead. Bundles Warcraft Logs US PvE snapshot 2026-12-23T16:37:08Z (4,768 players, 17,588 boss rows).

WildSpark 2.12.0
2.12.0: Adds WildInfo creature details to NPC tooltips: armor and damage reduction, school and mechanic immunities, resistances, hunter pet family and higher rank alert, a Beside It details tooltip, Also in Instances and Key Hint options. Bundles aotc.gg 1.1.0-20261222 and Warcraft Logs US PvE snapshot 2026-12-23. Use /wia options or /wia dungeon; settings are in WildInfoCharDB.abilities.

WildSpark 2.11.11
2.11.11: Incorporates ForeverNPCAbilities into WildInfo with NPC ability tooltips, an instance ability browser, and all ability options inside the WildInfo tab. Adds ForeverDB cast conditions, descriptions, schools, ranges, cast times, cooldowns and costs, plus validated NpcAbilities links. Use /wia options or /wia dungeon; settings are in WildInfoCharDB.abilities.

WildSpark 2.11.10
2.11.10: Fixes stale herb and ore minimap markers after gathering or while alternate tracking is off, and rejects invalid item icons so marker icons fall back cleanly.

WildSpark 2.0.0
2.0.0: Updates Lueur-based ignore behavior, WildLayer to AutoLayer 1.9.14 behavior, and WildAuctions SavedVariables recovery. Reworks Wild Loot Rolls to reposition Blizzard's actual group-roll frames and adds a draggable preview with scale and spacing controls.

WildSpark 1.5.18
1.5.9: Adds a Forever GUID-based local layer identifier observer to WildLayer and shows the latest observed ID below the minimap. The display marks raw GUID IDs as unverified, keeps NovaWorldBuffs integration optional, and avoids Forever's restricted IsAddOnLoaded query. NovaWorldBuffs 3.49 disables its own layer detector on Forever, so WildLayer can still show an observed ID after targeting or mousing over an NPC; it does not claim that ID is an official layer number.

WildSpark 1.5.8
1.5.8: Adds WildLayer's own minimap button and icon, plus keeps WildSpark panel tabs within the visible panel edge.

WildSpark 1.5.7
1.5.7: Integrates the WTFPL-licensed AutoLayer 1.9.13 as WildLayer, with a WildSpark panel tab, layer request tools, automatic invite toggle (off by default), and delayed safe channel joining. AutoLayerDB remains supported.

WildSpark 1.5.6
1.5.6: Adds separate minimap ping visual and sound toggles, visual strength and sound volume controls. The ping is a brighter, larger two-ring local pulse. Sound volume uses bundled 10% audio levels and does not change game sound settings.

WildSpark 1.5.5
1.5.5: Moves minimap pulse logic into its own Lua file to stay below the client chunk local limit, and adds the /ws shortcut for the WildSpark settings window.

WildSpark 1.5.4
1.5.4: Adds an optional one-shot minimap pulse for each newly recognized tracked object. The pulse is a local visual effect and does not call the protected native ping API.

WildSpark 1.5.3
1.5.3: Shows Herbalism and Mining requirements on recognized minimap node tooltips at every skill level, including when the newer Forever client blocks WildSpark custom pin scanning.

WildSpark 1.5.2
1.5.2: Enables WildAuctions by default on new installations while preserving an existing explicit module disable setting.

WildSpark 1.5.1
1.5.1: Replaces the nonfunctional LFG row enhancer with the full LFGForever 1.3.0 module. Adds a real launcher tab to Blizzard's Looking For Group pane, a WildGroups open button, a working enable switch, and a matching group-finder icon in WildSpark settings.

WildSpark 1.4.9
1.4.9: Fixes WildAuctions settings callbacks used when opening the menu.

1.4.8: Embeds the full WildAuctions auction house module as WildAuctions inside WildSpark.

WildSpark 1.4.8

1.4.7: Fixes WildAuctions bag clicks by validating either supported ItemLocation constructor form and confirming that the returned location points to the exact clicked bag slot before passing it to Blizzard's Sell form. The bag-panel selection approach is informed by the open-source WildAuctions Forever addon (Tyler Hampton; MIT-licensed Forever adaptation), especially WildAuctions/util/info.lua. No auctions are posted automatically.

1.4.5: WildAuctions now follows AuctionMaster's Sell-panel item selection flow: it uses the ItemLocation method constructor, fills the available post quantity, and refreshes Blizzard's post state after selection. It remains a Sell-tab bag selector only, with no AH scanning, price display, or automatic posting. Removed AH scanning, scan buttons, price cache display, and custom AH price tooltips. The bag list includes unbound BoE gear even when Forever IsSellItemValid rejects it; bound items remain excluded. Clicking an item loads it into Blizzard Sell form and never posts an auction.

1.4.3: Adds independent WildBuffs button controls (rotating, individual, both, or neither) and module enable switches for WildBuffs, WildAuctions, and WildFire. Module switches preserve saved settings and caches.

1.4.2: Adds a WildBuffs setting to hide individual spell buttons and keep only the rotating all-buffs button visible. Selecting it keeps the rotating button enabled.

1.3.6-test3: Improves WildAuctions readability and suppresses sell-validation warnings for filtered soulbound items. Adds WildAuctions, an Auction House Sell-tab bag list and its own full listing scan/cache. Click a bag item to load it into Blizzard's sell form; this never posts an auction. Lowest per-unit buyouts and listed quantities are saved per realm and faction and added to item tooltips. If no local price exists, prices exposed by Auctionator or Auctioneer can be shown when installed. A stack total is estimated from the per-item price multiplied by the bag stack size. Full scans obey the client throttle and 15-minute scan cooldown. Also capitalizes the addon folder and display name as WildSpark while retaining all existing SavedVariables names.

1.3.5: Detects Forever build 70862 and later's simulated-cursor minimap tooltip
regression. The addon stops futile node sweeps and explains that native tracking
dots remain available while custom herb/ore replacement icons cannot be placed.

1.3.4: Keeps only the main WildSpark minimap button visible by default.
WildBuffs and WildFire's separate minimap buttons start hidden; existing
saved visibility choices are preserved and can still be changed in settings.
1.3.3: Defers World Map camp-pin removal and acquisition to the next frame,
outside Blizzard's secure map-data-provider refresh callback. This addresses
SetPassThroughButtons action-blocked errors while opening or refreshing the map.
1.3.2: Adds queued notifications for newly learned spells. Available local Forever
API research does not establish a safe addon method for changing action slots,
so WildSpark reminds the player to drag each spell from the spellbook.
1.3.1: Prevents World Map camp-pin refreshes during combat lockdown, avoiding
Blizzard's protected SetPassThroughButtons call. Deferred pins refresh when
combat ends while the World Map is open.
WoW Forever 1.60.1

WildSpark highlights nearby gathering and useful world objects. It is based on
Lueur 1.4.0 by Armytille, with later fixes from Lueur 2.3.0 and upstream source changes credited in LICENSE.txt.
WildSpark has its own addon name and keeps its established SavedVariables.

Included features
- Glow effects, colors, size, silhouette, preview, and object labels.
- Nearby herb, ore, quest object, chest, and fishing bobber highlighting.
- Herb and ore minimap icons, learned node data, and optional alternating tracking.
- Range, arc, combat/instance, locked-object, and untrained-profession settings.
- Settings panel, minimap button, slash commands, diagnostics, and localization.
- Optional spell helper for spells learned after installation.
- WildBuffs integrated as its own tab, with class-specific spell choices,
  keybind, settings, stats, and stacked full-size spell buttons.
- WildFire, based on Camping Kit v1.8, integrated as its own tab, including
  the tent, profession objects, camp benefit and Well Fed timers, camp tracking,
  sharing, and map pins.

WildAuctions
- Full WildAuctions Forever auction house source integrated as the WildAuctions module, loaded from WildSpark’s single addon folder and TOC. Its MIT license and upstream attribution are included.
Open the Auction House Sell tab to see unbound items in your bags. Click an
item to load it into Blizzard Sell form. WildAuctions does not scan listings,
show AH price tooltips, or post auctions. Bound items are omitted. The list refreshes when bags change; use Refresh if it is stale.
Bag-to-sell selection is informed by WildAuctions: https://github.com/TylerHampton/aux-forever (MIT-licensed Forever adaptation).

WildBuffs never changes friendly nameplate CVars. Finding nearby strangers by
nameplate depends on friendly player nameplates already being enabled by the
player. It scans only friendly player units.

New-spell helper
The first login records the spells already known, without changing any bars.
After that, newly learned active spells are detected and queued with a chat
notification and a small reminder. Drag each new spell from the spellbook to
an empty action-bar slot. The Forever client API findings available for this
build do not verify a safe addon-driven placement method, so Wildspark does not
pick up spells or change action slots. The reminder can be moved with Shift-drag.
Toggle the helper under Settings > General > Notify me about new spells.
WildBuffs
Open /wildspark and select the WildBuffs tab for button visibility, minimap icon,
dungeon, combat, and glow settings. The minimap icon is hidden by default; turn on
Show minimap icon in this tab if you want it. The full settings window includes class
choices, refresh timing, button size, stats, and keybind.

The rotating all-buffs button picks the next nearby player who needs any enabled
buff. The rotating button and individual spell buttons have separate toggles: use
both, either one alone, or turn both off. The same WildBuffs tab includes an
independent module enable switch. WildAuctions and WildFire have enable
switches in their own module tabs; disabling them preserves their saved data. Each spell button shows its icon, the next player's
name, a pulsing glow, and +N for additional nearby players who need that same
spell. Clicking a spell button buffs the named player. Shift-drag a visible
button to move the group. The default and reset position is screen center.
WildBuffs casts only when you press a button or its keybind.
WildInfo
WildInfo shows quest drop chances, Classic reference respawn times, NPC
abilities, player rankings and buff casters. The WildInfo tab has switches for
buff casters, debuff casters, casters on other units and the game's caster line.
While buff casters are on, WildInfo turns on the game setting that draws caster
names on every aura tooltip, so it also works with custom aura bars and unit
frames such as EllesmereUI; it restores the old setting when turned off. Use
`/wildinfo caster status|debug|scan|last` for diagnostics.

NPC abilities come from ForeverNPCAbilities 1.10.1, enriched with ForeverDB
build 1.60.1.71542 cast conditions, descriptions, schools, ranges, cast times,
cooldowns and costs and validated NpcAbilities links. Ability options and the
instance ability browser button are in the WildInfo tab; settings are stored in
WildInfoCharDB.abilities. Use `/wia` (or `/wildinfoabilities`, `/fna`) with
status, debug, on, off, toggle, dungeon or options. `/wia options` opens the
WildInfo tab and `/wia dungeon` opens the instance ability browser.

Gathering sources on crafting material tooltips come from WhereToGather Forever
1.0 by Spiolex (Jack Thallon). The WildInfo tab option
"Show gathering sources on item tooltips" turns them on or off. The data
includes Forever mining materials and zone updates from QuestieDB Forever
1.1.16 and Everloot. Disable the standalone Where To Gather Forever addon.

Warcraft Logs US PvE rankings cover Onyxia's Lair, Hyjal Summit and Barrow
Deeps for US PvE (Normal) players. The hourly GitHub updater refreshes
overall per-boss pages and rotating class/spec slices; the bundled snapshot
is dated 2026-12-28 (13,212 players, 63,560 boss rows). The WildGS
GearScore database uses the aotc.gg snapshot from 2026-12-28.

WildGroups
WildGroups is the group finder built into the Looking For Group pane. Its rows
show the group leader's current zone beside the activity name, adapted from
Where You At 1.0.0 by samfoxy. The same zone appears on Blizzard's own browse
rows while WildGroups is enabled. Disable the standalone Where You At addon.

WildFire
Open /wildspark and select the WildFire tab to show or hide the tent, manage
its minimap button (hidden by default), open or close the tent, and reach
WildFire's full settings. Its camp pins on the map remain enabled.
The tent contains camping objects, profession tools, food and drink slots, camp
benefit timers, and nearby camp details. Disable the standalone Camping Kit
addon when using this integrated copy, so the game does not create two tents.

Druids can enable Thorns in the class settings; its separate spell button then
appears alongside Mark of the Wild. Other supported classes are Mage, Paladin,
and Priest. Use /wildbuffs (or /wb) for settings and /wildspark buffs to open the
WildBuffs settings window.

Install
1. Extract the WildSpark folder into World of Warcraft\\_classic_beta_\\Interface\\AddOns.
2. Disable Lueur before enabling WildSpark; both addons manage some game CVars.
3. Disable the older separate buff-helper addon, standalone Camping Kit, Where
   You At and Where To Gather Forever while using the integrated copies.
4. Reload the UI and enable WildSpark in the AddOns list if needed.

Commands
/wildspark             Open or close settings
/wildspark help        Show commands
/wildspark status      Show detected target and CVar status
/wildspark on|off      Enable or disable Wildspark
/wildspark preview     Open or close the effect preview
/wildspark buffs       Open WildBuffs settings
/wildfirekit           Open or close WildFire settings
/wildfire              Open or close WildFire settings
/wildbuffs             Open WildBuffs settings
/wb                   Alias for /wildbuffs
WildLayer's layer-hop tools and the Leash Timer are no longer loaded. Their
source and required license notices are preserved in the repository archive.

Credits
Made by Uncle Bone.
Bundled components retain their original copyright and license notices in their included license files.

1.5.18: Fixes WildAuctions' module-scoped duration migration and defaults new posts to 24 hours. Replaces all original CampingKit artwork, fixes the Auction House nil calls, and fits the settings panel and tabs to the screen.
