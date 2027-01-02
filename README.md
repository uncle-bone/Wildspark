# WildSpark

> **[Download WildSpark 2.15.14 - Latest Stable](https://github.com/uncle-bone/Wildspark/releases/download/v2.15.14/WildSpark-2.15.14.zip)** ([release notes](https://github.com/uncle-bone/Wildspark/releases/tag/v2.15.14))

**Latest stable release: 2.15.14 for WoW Forever 1.60.1.** The package contains one install folder, `WildSpark`. WildInfo's NPC-ability dataset (including armor, damage reduction, immunities, resistances and pet family details), WhereToGather Forever 1.0 gathering data, buff caster details adapted from NewBuffWhoDis 1.0.39, WildInfo's embedded WildGS 1.6.5 module (GearScore Forever 1.6.5 core, with a bundled level-60 GearScore database from aotc.gg snapshot 2026-12-30, 1,359,397 players) WildGroups (LFG Forever 4.6.0), WildFire (Camping Kit 1.14.1), WildRolls (ForeverLootRollMover 1.3.14), WildLayers (Layer Anarchy v0.2.9 by srhinos, with the author's permission) and WildInfo's Warcraft Logs US PvE Forever rankings (snapshot 2027-01-02, 19,899 players) are embedded and load automatically with WildSpark. The package is about 28 MB unpacked; the removed quest-drop, respawn, aotc.gg and QuestDB/QuestieDB data are no longer included.

WildSpark is a modular WoW Forever utility suite for gathering highlights, player ranking tooltips, NPC abilities, buffs, WildFire camping, group finding, layer swapping, and the WildTarget boss box with minimap target and focus tracking. Version 2.15.14 refreshes the Warcraft Logs US PvE rankings on every release build. Version 2.15.13 stops Meeting Stones and other random objects from getting the quest highlight. Version 2.15.12 removes the AutoLayer and Layer Hop networks from WildLayers, so WildLayers uses only LayerSwap and VoidNet and no longer joins AutoLayer's "layer" chat channels. Version 2.15.11 updates WildGroups to LFG Forever 4.6.0 and WildFire to Camping Kit 1.14.1, refreshes the bundled GearScore database, and makes WildLayers wait 30 seconds after login before it joins its channels and never reorder your channels or replace a channel you already joined such as /1 General. Version 2.15.10 updates WildLayers to Layer Anarchy 0.2.9 and adds password-box skipping and a 5-channel cap. Version 2.15.9 is a performance pass that cuts background work in WildFire, WildBuffs, WildInfo, WildTarget and WildSpark core to reduce lag and stuttering. Version 2.15.8 adds a WildInfo option, "Hide friendly nameplates in cities". Version 2.15.7 updates WildFire to Camping Kit 1.14.0, WildGroups to LFG Forever 4.4.0, WildGS to GearScore Forever 1.6.5 and WildRolls to ForeverLootRollMover 1.3.14, refreshes the GearScore and Warcraft Logs data, and guards the WildInfo ability tooltip preview when WildInfo is off. Version 2.15.6 fixes WildLayers duplicate help lines at login and strengthens the standalone Layer Anarchy check so two layer addons cannot swap at once. Version 2.15.5 updates WildGroups to LFG Forever 4.3.0, WildLayers to Layer Anarchy 0.2.8, WildInfo caster details to NewBuffWhoDis 1.0.38 logic, and the Lueur-based glow code with Lueur 2.3.0 fixes. Version 2.15.4 makes WildLayers turn itself off when the standalone Layer Anarchy addon is also loaded, so it no longer loads twice. Version 2.15.3 adds optional Naowh Forever and EllesmereUI integrations: LibDataBroker launchers for WildSpark and all modules in the Naowh Forever Top Bar, the Naowh minimap flyout and EllesmereUI DataBars, plus a WildSpark section in the EllesmereUI options panel. Version 2.15.2 redesigns the WildLayers box and panels with a WildSpark look and updates WildGS to GearScore Forever 1.6.4. Version 2.15.1 fixes WildLayers startup errors and the duplicate keybinding header warning. Version 2.15.0 adds the WildLayers module (Layer Anarchy v0.2.7, renamed and embedded), new module tab icons from the WildSpark artwork, WildGroups 4.2.0, and WildTarget Reset and Shift-click controls for boss marks. It includes Warcraft Logs US PvE snapshot 2026-12-25T17:43:45Z. Version 2.14.1 renames the embedded camping kit from Camping Kit to WildFire in chat, tooltips, options and menus, while it keeps sharing camps over the same Camping Kit channels and keeps existing saved settings and keybindings. Version 2.14.0 adds a bundled level-60 GearScore database (aotc.gg snapshot 2026-12-22, 1,112,185 players, US/EU/KR/TW) with automatic local updates from newer inspections and shared scores, and syncs WildGS with GearScore Forever 1.6.3 (history curve removed). It also includes Warcraft Logs US PvE snapshot 2026-12-24 (2026-12-24T02:37:05Z).

Install the `WildSpark` folder from the ZIP into `Interface/AddOns`. The ZIP is built for WoW Forever 1.60.1. WildTarget and WildLayers are modules inside WildSpark, so there is still one addon folder and one line in the addon list. Remove the standalone Layer Anarchy addon folder (or turn it off in the addon list) before you use WildLayers: Layer Anarchy is the old name of WildLayers. WildLayers turns itself off while Layer Anarchy or another layer addon is loaded. It includes minimap target and focus tracking adapted from Forever Minimap Target. Disable standalone Where You At and Where To Gather Forever when using the integrated copies. The WildMaps module is no longer in the active addon; its source and the minimap lens stay in the `archive` folder. The WildAuctions addon, the old dungeon atlas, WildGear and the old WildLayer tools are also kept in the `archive` folder of this repository for possible future work.

## Downloads

Release: https://github.com/uncle-bone/Wildspark/releases/tag/v2.15.14

Download: https://github.com/uncle-bone/Wildspark/releases/download/v2.15.14/WildSpark-2.15.14.zip

All releases: https://github.com/uncle-bone/Wildspark/releases

## Links

- Addon folder: [Wildspark/](Wildspark/)

## What's new in 2.15.14

- Warcraft Logs on every build: the release workflow now runs the Warcraft Logs rotation update before it packages the ZIP, so each build ships with the newest available rankings. It also commits the refreshed rankings and the README snapshot line back to `main`.
- README snapshot: the top README line now shows the real snapshot date and player count from the packaged rankings.
- Includes the 2.15.13 fix: Meeting Stones are always hidden, and quest matching no longer uses single shared words, so benches, chairs and other random objects do not get the quest highlight.
- Existing saved settings are kept. Package checks passed; live in-game behavior was not tested.

## What's new in 2.15.13

- Meeting Stones: all WoW Forever Meeting Stone objects are never highlighted by WildSpark, whatever the category settings. They no longer glow or get an interaction nameplate from WildSpark.
- Quest matching: single shared-word matching is removed and only pickable quest objectives are compared. A match now needs the whole object name in the objective text, or objective text that covers more than half of the object name. Words like "stone" or "wooden" no longer classify random objects as quests.
- Existing saved settings are kept. Package checks passed; live in-game behavior was not tested.

## What's new in 2.15.12

- WildLayers networks: AutoLayer and Layer Hop are removed. Swaps and hosting use LayerSwap and VoidNet only. LayerSwap's "Search more" button, its "Game cap" notice and VoidNet's channels and hourly picks are kept.
- WildLayers channels: WildLayers no longer joins AutoLayer's channels ("layer" and its daily zone channels) after login. Its only channels are now VoidNet's.
- WildLayers options and box: the "Ask AutoLayer hosts too" option and the "Ask AutoLayer" button are removed. The Options panel, the Network panel (now two rows: LayerSwap and VoidNet), "Host for others", Safe mode, hosting, Layers here, statistics and keybindings stay.
- Saved WildLayers settings: old AutoLayer and Layer Hop data and channel entries in WildLayersDB are removed on first load. Other saved settings are kept.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.15.11

- WildGroups is updated to LFG Forever 4.6.0:
  - New "Show class icons for groups" setting under Search (off by default): in a 5-player group each player's role icon gets a small class icon. Saved for each character.
  - Gamepad UI (Beta) fixes from 4.5.0: popups opened before the LFG Forever window and the settings dropdowns open as LFG Forever's own lists, so they no longer cause an action-blocked error. Controller navigation stops on every row on the settings page and starts at the top of sub-lists. Turning Gamepad UI on or off applies immediately.
- WildFire is updated to Camping Kit 1.14.1:
  - `/ck find` and a new Find button on the General settings page bring the kit back to the middle of the screen (out of combat only). The camp search command is now `/ck search`; the Search button and map menu still open it.
  - Iron Oven and Cookie's Feast no longer get mixed up in camp contents, camp pins and announcements.
  - "Close the kit by itself" and "Fade when left open" work again after the mouse position check fix.
  - WildSpark keeps its per-character kit spots (as before), its WildFire name, artwork, settings and the Camping Kit sharing channels.
- WildLayers channels:
  - WildLayers now waits 30 seconds after login before it joins its own channels (AutoLayer, VoidNet and others), so the game's global channels such as General /1 and Trade /2 join first.
  - WildLayers no longer swaps chat channels or changes channel order. It joins its channels into the next free slot and never leaves, hides, moves or replaces a channel you already joined.
  - Turning WildLayers off leaves only its own channels. WildLayers stays at Layer Anarchy 0.2.9 with its password-box skip and 5-channel cap.
- Checked the other embedded sources and found them current: NewBuffWhoDis 1.0.39, GearScore Forever 1.6.5, ForeverLootRollMover 1.3.14, Forever Minimap Target 1.1.0, Lueur 2.3.0, Classic Bestiary 2.0.20261215, Where To Gather Forever 1.0, Where You At 1.0.0, Forever NPC Abilities 1.10.1, NpcAbilities 1.2.1, ForeverLevelingBiS API v9, Layer Anarchy 0.2.9 and the aotc.gg addon code (unchanged; its data refreshes the GearScore database).
- Refresh the bundled GearScore database from aotc.gg 1.1.0-20261230 (snapshot 2026-12-30T13:05:18Z): 1,359,397 level-60 players (US 544,693; EU 729,896; KR 59,615; TW 25,193).
- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-31T02:41:03Z (16,357 US PvE players, 80,532 boss rows). aotc.gg ranking tooltips are not bundled; only the WildGS GearScore lookup table uses the aotc.gg snapshot.
- Existing saved settings are kept.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.15.10

- WildLayers is updated to Layer Anarchy 0.2.9:
  - A password box for a channel WildLayers uses no longer opens at every login. The box is closed when the game asks, and that channel is skipped for a day. With Gamepad UI on, it shows at most once a day.
  - WildLayers holds at most 5 chat channels, counting refused channels that stay in the channel list until logout.
  - The swap limit notice now says "Game cap in <zone> · reset in <time>" and wraps to a second line in zones with long names.
  - VoidNet follows "Murrathe Tinkerline" like the other founders in VoidLayer 0.6.24.
  - EZSwitchLayers, Forever Layer Atlas and LayerDrift count as other layer addons.
- WildLayers channels: WildLayers keeps its own channels (AutoLayer, VoidNet and so on) behind your channels such as General /1 and Trade /2. If one of its channels is in front of another channel, it moves back one step at a time, and it leaves its own channels only from the back. WildLayers never claims, hides, leaves or rejoins a channel you already joined that WildLayers did not join itself.
- Fix WildLayers turning off with joined channels: leaving its channels no longer errors when the keep list is missing.
- WildInfo buff casters: checked NewBuffWhoDis 1.0.39. Its caster code is the same as 1.0.38; 1.0.39 only adds an update notice for the standalone addon, which WildSpark does not include. The attribution now names 1.0.39.
- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-30T15:06:43Z (15,878 US PvE players, 76,798 boss rows).
- Existing saved settings are kept.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.15.9

- Performance pass to reduce lag and stuttering:
  - WildFire merges player aura changes into one queued refresh (0.25 seconds) instead of a full kit refresh for every aura event. In combat, the kit refreshes when combat ends.
  - WildBuffs scans every 0.5 seconds instead of every 0.25 seconds, checks only your real group members and the nameplates the game currently shows, and clears old skip and blocked records once a minute.
  - WildInfo buff casters no longer reinstall tooltip hooks or check and rewrite CVars on every aura event. Those run on login, zone-in and combat end only. Fewer temporary function closures are created on aura updates and tooltips.
  - The WildInfo "Hide friendly nameplates in cities" option registers its nameplate events and 2 second safety check only while the option is on. The check runs only while you are in a city.
  - WildTarget's Shift-click overlay for boss marks updates only while Shift is held.
  - WildSpark core stops polling CVars and targets while WildSpark is off, and skips target checks on nameplate events while it is off.
  - WildFire glow animation pauses while no kit glow is shown, and the kit edge ticker does no work when no kit is on a screen edge.
  - WildGS Nearby clears old inspection attempt records once a minute.
- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-29T09:32:10Z (13,965 US PvE players, 68,494 boss rows).
- Existing saved settings are kept.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.15.8

- Add a WildInfo option, "Hide friendly nameplates in cities" (off by default). While you are in a city or sanctuary, nameplates for friendly players, pets and NPCs are hidden. Enemy nameplates stay visible. Leaving the city or turning the option off shows them again. WildInfo does not change the game's own nameplate settings.
- Existing saved settings are kept.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.15.7

- Update WildFire to Camping Kit 1.14.0: Find a camp searches the whole zone by hidden whispers, lists every camp in the zone nearest first, and Join asks a player on another layer for a group invite. Add the new "When a player asks to join a camp" setting (Ask me, Invite them automatically, Turn them down). Keep the WildFire name, artwork, settings and Camping Kit sharing compatibility.
- Update WildGroups to LFG Forever 4.4.0: add "Hide players for" (until next reload, 1 hour, 1 day, 1 week or 1 month) and a Hidden players and groups Reset button in settings. Hidden players and groups stay hidden across reloads.
- Update WildGS to GearScore Forever 1.6.5: the talent tooltip works independently from the unit score tooltip.
- Update WildRolls to ForeverLootRollMover 1.3.14: Alt+drag uses guarded temporary mouse capture and clears the invisible mouse surface after Alt release.
- Guard the WildInfo Abilities tooltip preview when WildInfo is disabled: the preview now hides cleanly instead of raising a Lua error.
- Other embedded sources checked and already current: Forever NPC Abilities 1.10.1, NpcAbilities 1.2.1, Where To Gather Forever 1.0, Where You At 1.0.0, Forever Minimap Target 1.1.0, NewBuffWhoDis 1.0.38, Classic Bestiary 2.0.20261215, Lueur 2.3.0, Layer Anarchy 0.2.8 and ForeverLevelingBiS API v9.
- Refresh the bundled GearScore database from aotc.gg 1.1.0-20261228 (snapshot 2026-12-28T13:05:37Z): 1,293,118 level-60 players (US 519,378; EU 691,775; KR 57,729; TW 24,236).
- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-28T17:46:29Z (13,212 US PvE players, 63,560 boss rows). aotc.gg ranking tooltips are not bundled; only the WildGS GearScore lookup table uses the aotc.gg snapshot.
- Existing saved settings are kept.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.15.6

- Fix the duplicate WildLayers command list printed at login. The embedded `/ws layers` wrapper had replaced the function that registers extra `/wl` commands, so the `diag layers` and `diag pad` registrations printed the command list on startup. `/ws layers <command>`, `/wl diag layers` and `/wl diag pad` now work.
- Strengthen the standalone layer-addon check. WildLayers now matches loaded Layer Anarchy folders and titles, including folders with a version suffix or another name, so a separate Layer Anarchy install cannot run beside it and double swap actions.
- No saved settings change.
- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-27T15:44:41Z (11,579 US PvE players, 55,954 boss rows). aotc.gg ranking tooltips are not bundled; only the WildGS GearScore lookup table uses the aotc.gg snapshot.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.15.5

- Update WildGroups to upstream LFG Forever 4.3.0: the 1-star warning popup now has labelled Player, Rating and Note rows, the player's class icon and class-colored name, and clickable rating stars that save a new rating immediately. Empty popup text lines no longer take space.
- Update WildLayers to Layer Anarchy 0.2.8: channel joins wait during combat or chat lockdown and retry when the game allows them; VoidNet now uses two name-based halves, adds hourly player-picked channels from December 31, and retries a soft-refused channel at 20, 40 and 80 seconds, then every 5 minutes, instead of moving to backup channels; the conflict list adds the new layer addons and `/la diag` logs guest visibility and combat flags.
- Apply Lueur 2.3.0 fixes to WildSpark's adapted glow code: relaxed GameObject GUID parsing, profession detection through GetProfessions and GetProfessionInfo, and the silhouette camera FOV lens and camera zoom smoothing fixes. WildSpark keeps its own effect set and does not add Lueur's new Pond effect.
- Update WildInfo caster details to NewBuffWhoDis 1.0.38 logic while keeping the Forever native caster CVar: secret-table safety, combat and aura-secrecy guards, shared missing-caster retries, UNIT_AURA delta processing with full-scan fallback, duplicate tooltip line prevention with class-colored names, GetProcessingTooltipInfo support and ElvUI aura tooltip hooks.
- No saved settings change.
- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-27T14:33:39Z (11,415 US PvE players, 53,836 boss rows). aotc.gg ranking tooltips are not bundled; only the WildGS GearScore lookup table uses the aotc.gg snapshot.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.15.4

- Fix WildLayers loading twice when the standalone Layer Anarchy addon is also installed. Layer Anarchy is the old name of WildLayers. WildLayers now detects a loaded LayerAnarchy addon, turns itself off at login, prints which addon it found, and offers a button to disable LayerAnarchy.
- Remove the standalone Layer Anarchy addon folder (or turn Layer Anarchy off in the addon list) to run WildLayers inside WildSpark. WildLayers keeps the same networks, box, minimap button and commands (/wl, /wildlayers, and old /la, /layeranarchy).
- No saved settings change; old Layer Anarchy data in LayerAnarchyDB stays on disk.
- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-25T17:43:45Z (8,706 US PvE players, 36,962 boss rows). aotc.gg ranking tooltips are not bundled; only the WildGS GearScore lookup table uses the aotc.gg snapshot.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.15.3

- Add optional Naowh Forever integration. WildSpark, WildTarget, WildLayers, WildGroups, WildInfo, WildBuffs, WildRolls and WildFire each offer a LibDataBroker launcher. Naowh Forever's Top Bar lists them in its add-button menu: a left click opens the module page and a right click turns the module on or off; the tooltips show the state. Naowh Forever's Minimap Buttons flyout gathers WildSpark's minimap buttons (LibDBIcon buttons and the loose WildSpark, WildBuffs and WildGroups buttons) with no extra setup.
- Add optional EllesmereUI integration. The same broker launchers work as Broker Plugin blocks in EllesmereUI DataBars. The EllesmereUI options panel gets a WildSpark section with General, WildTarget, WildLayers, WildGroups, WildInfo, WildBuffs, WildFire and WildRolls modules. Each has its enable switch and buttons that open the matching WildSpark page; WildInfo also has tooltip, rankings and buff caster switches, and WildRolls has a Move loot rolls (Edit Mode) button.
- WildSpark keeps its own window look under EllesmereUI; no EllesmereUI skin is applied. No saved settings change, and WildSpark still works the same without either addon.
- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-25T17:43:45Z (8,706 US PvE players, 36,962 boss rows). aotc.gg ranking tooltips are not bundled; only the WildGS GearScore lookup table uses the aotc.gg snapshot.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.15.2

- Redesign the WildLayers box and its panels with a WildSpark look: dark violet background, gold-bronze border, the WildLayers mark in the box corner and every panel header, and a small violet, cyan and pink accent bar from the WildLayers mark. Swap is now the gold button; On/Off switches, sliders, tabs and section titles follow the same style. All the same information, buttons, options, panels and behavior are kept.

- Update WildGS to GearScore Forever 1.6.4, taken from the local AddOns folder after the CurseForge package could not be downloaded. The talent tooltip now shows the talent name above its description.

- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-25T17:43:45Z (8,706 US PvE players, 36,962 boss rows). aotc.gg ranking tooltips are not bundled; only the WildGS GearScore lookup table uses the aotc.gg snapshot.

- Package checks passed; live in-game behavior was not tested.

## What's new in 2.15.1

- Fix WildLayers errors on login ("attempt to call a nil value" in Net_LayerSwap.lua, Net_AutoLayer.lua, Net_VoidNet.lua, Net_FLH.lua and Stats.lua). The WildLayers network and stats files now load after the WildLayers core file, in the same order as Layer Anarchy.

- Fix the "Binding header BINDING_HEADER_WILDLAYERS was attempted to be loaded more than once" warning. The WildLayers keybindings now use one shared header.

- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-25T17:43:45Z (8,706 US PvE players, 36,962 boss rows). aotc.gg ranking tooltips are not bundled; only the WildGS GearScore lookup table uses the aotc.gg snapshot.

- Package checks passed; live in-game behavior was not tested.

## What's new in 2.15.0

- Add the WildLayers module: Layer Anarchy v0.2.7 by srhinos, with the author's permission, now lives inside WildSpark as WildLayers. It has its own tab and settings: Enable WildLayers, Host for others, Accept invites automatically, Leave the host's group automatically, Safe mode, Sound when moved, Minimap button, Open options, Layers here and Swap layer. The box, its options and network drawers, the layer list, the minimap button and the statistics stay. It uses the same layer networks (LayerSwap, VoidNet, AutoLayer and Layer Hop), so it works with other layer addons. Data is saved in WildLayersDB. Commands: /wl and /wildlayers (old /la and /layeranarchy still work), plus /ws layers. Keybindings are in the WildLayers section. Turning WildLayers off stops swaps, hosting, channels and the box; saved settings stay.

- Replace the module tab icons and the minimap button with the new WildSpark artwork (WildBuffs, WildGroups, WildInfo, WildLayers, WildRolls, WildTarget and WildSpark). The PNG files were converted to 128x128 TGA for the WoW client.

- Add WildTarget panel controls: a Reset button in the title bar clears every boss death mark of the dungeon or raid you are in, and of its wings. Shift-click a boss tile clears that boss's death mark. Tooltips show the new hints. Test mode clears only the test view.

- Update WildGroups to upstream LFG Forever 4.2.0 (Dec 24, 2026): new %class_client%, %talents_client% and %role_client% placeholders for Ask to Join in your game's client language, while %class%, %talents% and %role% stay English. The ? beside each message lists every placeholder, the Ask to Join and Invite message tooltips are shorter, and both tooltips show an example of your message as the other player would read it (Scholomance). Upstream moved the whisper text into core/whispertext.lua; WildSpark includes it.

- Check the embedded modules and other sources: Camping Kit 1.12.2 (Dec 17), ForeverLootRollMover 1.3.13 (Dec 21), Forever NPC Abilities 1.10.1 (Dec 18; embedded abilities data 1.11.0), NpcAbilities 1.2.1, Where To Gather Forever 1.0 (Nov 22), Where You At 1.0.0, Forever Minimap Target 1.1.0, NewBuffWhoDis 1.0.0, Classic Bestiary 2.0.20261215, ForeverLevelingBiS API v9 and Layer Anarchy 0.2.7 are current. GearScore Forever 1.6.4 (Dec 25, 2026) is newer than the embedded WildGS 1.6.3, but its package could not be downloaded, so WildGS stays at 1.6.3.

- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-25T17:43:45Z (8,706 US PvE players, 36,962 boss rows). aotc.gg ranking tooltips are not bundled; only the WildGS GearScore lookup table uses the aotc.gg snapshot.

- Package checks passed; live in-game behavior was not tested.

## What's new in 2.14.2

- Fix WildTarget boss marks staying after the weekly raid reset. Each saved kill now stores its time, and kills older than the last weekly reset for your realm region are dropped when you enter the dungeon or reload: Americas Tuesday 15:00 UTC, Europe Wednesday 04:00 UTC, Korea and Taiwan Wednesday 23:00 UTC.
- Old saved marks from earlier versions have no kill time, so they are cleared once on the first load after this update.
- If the weekly reset passes while you stay logged in, WildTarget clears the marks on its next dungeon check.
- Add `/ws target clear` to remove the boss marks of the dungeon you are in, or all saved marks of the character outside a dungeon.
- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-24T02:37:05Z (5,164 US PvE players, 21,971 boss rows). aotc.gg ranking data is not bundled; only the WildGS GearScore lookup table uses the aotc.gg snapshot.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.14.1

- Rename the embedded camping kit from Camping Kit to WildFire: chat announcements, the `[WildFire]` print prefix, tent and minimap tooltips, settings window, right-click menu, world map and minimap filter menus, camp search and the Kit Dock entry now show WildFire. Camp announcements now start with `WildFire:`.
- Keep sharing compatibility: WildFire still uses the Camping Kit addon-message prefix, the `CK...` zone and lookup channels and the Happy Camper relay, so it still sends and receives camps with Camping Kit users. Chat announcements from both `WildFire:` and `Camping Kit:` are skipped as kit announcements.
- Rename the sharing settings and tooltips to WildFire, and add that WildFire shares the same hidden channels as Camping Kit. Saved settings (`CampingKitDB`, `CampingKitCharDB`, `KitDockDB`) and keybindings are unchanged.
- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-23T16:37:08Z (4,768 US PvE players, 17,588 boss rows). aotc.gg ranking data is not bundled; only the WildGS GearScore lookup table uses the aotc.gg snapshot.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.14.0

- Add a bundled GearScore database of level-60 players from the aotc.gg addon data snapshot `2026-12-22T13:05:14.745Z`: 1,112,185 players with GearScore (US 446,499; EU 599,398; KR 45,496; TW 20,792). Group Finder rows and hover panels, player tooltips and `/gs group` now show a score for players you have not inspected.
- The database file is 5.7 MB, stores no player names, and uses a cached hash + binary search with no per-player loop or timer. It loads once at login.
- Scores still update themselves locally: an inspection or a score shared by a WildSpark user is newer than the snapshot and replaces the database value right away. If it matches the database value, it is saved as the current score.
- Refresh the database manually every few days with `python .github/scripts/update_wildgs_scores.py --aotc-latest` (or `--aotc <aotcgg.zip>`) and commit the regenerated `Wildspark/Modules/WildInfo/WildGS/Scores.lua`. The database covers level-60 characters only; under-60 players still need an inspection.
- Add `/gs db` for the snapshot date and player count, and show the GearScore database snapshot in `/ws diag`.
- Update embedded WildGS to GearScore Forever 1.6.3: remove the GearScore history section, save curve and `History.lua`, matching upstream 1.6.3. WildGS reports version 1.6.3.
- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-23T16:37:08Z (4,768 US PvE players, 17,588 boss rows). aotc.gg ranking data is not bundled; only the WildGS GearScore lookup table uses the aotc.gg snapshot.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.13.1

- Fix the WildGS group finder option. Rows now show "GS <score>" only for players with a known score; unknown players no longer show "GS ?" next to every listing. The game cannot inspect players at range, so scores come from saved inspections, your group and guild shares, and WildSpark users who answer a hover request.
- Refresh visible group finder rows and the hover panel right away when a new GearScore is inspected or shared. Before, new scores did not appear until the list redrew.
- Retry hover score requests after 10 minutes instead of disabling all requests for the session after one failed whisper to an offline leader.
- Update WildGroups to upstream LFG Forever 4.1.0: "View Warcraft Logs" in the right-click menus of the LFG list, Whispers tab and Player ratings tab; a "Show character links" option for both links; "Armory region" renamed to "Character link region"; and "Window scale" moved above "Found a bug or have an idea?".
- Other embedded modules checked and already current: Camping Kit 1.12.2 (Dec 17), ForeverLootRollMover 1.3.13 (Dec 21), Forever NPC Abilities 1.10.1 (Dec 18), NpcAbilities links 1.2.1, Where To Gather Forever 1.0 (Nov 22), Where You At 1.0.0, Forever Minimap Target 1.1.0, NewBuffWhoDis 1.0.0 and ForeverLevelingBiS API v9. GearScore Forever 1.6.3 (Dec 22) is newer than the embedded WildGS 1.6.2, but its CurseForge package could not be downloaded, so WildGS stays at 1.6.2.
- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-23T16:37:08Z (4,768 US PvE players, 17,588 boss rows). aotc.gg ranking data is not bundled.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.13.0

- Remove the WildInfo features that were unchecked in the options and caused stutter: quest drop tooltips (Show quest drops, Show normal drops, Show rare quest drops), respawn timers (Show respawn times) and aotc.gg ranking tooltips (Show aotc.gg rankings, Honorable Kills, BG K/D, First to 60, Onyxia's Lair / Barrow Deeps / Hyjal Summit clear). Their options, settings and code are deleted.
- Remove the bundled QuestDB, QuestieDB, quest drop, crowd rate, respawn and aotc.gg data packages. The unpacked addon goes from 156 MB to about 22 MB.
- Remove 134,722 baked QuestieDB metadata lines from `WildSpark.toc` (17.5 MB to 7.7 KB), and remove the quest log, bag and item scans that ran on tooltip use and quest/bag events.
- Keep the checked WildInfo features: Enable WildInfo, Show WildInfo on creature tooltips (now gates the NPC ability and creature detail tooltip hook), gathering sources on item tooltips, buff casters, debuff casters, casters on other units, the game caster line, player rankings, Warcraft Logs rankings, Best Avg %, per-spec Best Avg % and boss details on Shift.
- Lower stutter in the remaining code: the NPC ability tooltip hook skips player units before the reaction checks, Warcraft Logs tooltip lines use precomputed zone totals, the WildGS nearby-inspect ticker exits early when both inspect options are off, and the Warcraft Logs module now builds player names itself.
- Remove the aotc.gg and respawn GitHub workflows.
- Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-23T16:37:08Z (4,768 US PvE players, 17,588 boss rows). aotc.gg ranking data is no longer bundled.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.12.0

- Add creature details to WildInfo NPC tooltips: armor and damage reduction (cMaNGOS classic-db rows for 10,384 creatures, with level-based Wago.Tools ExpectedStat estimates when no exact row exists), school and mechanic immunities, and six resistances or weaknesses.
- Add hunter pet family details for 583 tameable beasts and 19 families from ForeverDB.net pet data: family name, tameability, attack speed and family skills. Add "Higher Rank Alert" when a tameable beast teaches a higher rank than the current pet knows.
- Add WildInfo tab controls for Armor and Damage Reduction, Immunities and Resistances, Pet Family, Higher Rank Alert, Details Show (In the Tooltip or Beside It), Also in Instances and Key Hint, plus a reset button. The description binding is labeled Details key.
- Add the "Beside It" layout: ability details appear in a separate tooltip beside the unit tooltip. The existing Always / While key is active and Under name / Inline controls remain for in-tooltip details.
- Audit all 38 dungeon and raid rosters: 1,455 unique NPCs, 1,262 with bundled abilities and 193 without a recorded ability in the available open sources (53 classic NPCs and 140 newer WoW Forever NPC IDs not present in the open ability tables). Add `.github/scripts/audit_wildinfo_abilities.py` and `.github/scripts/update_wildinfo_scout_data.py`. Only openly licensed sources were used; Naowh Forever Scout data was not copied.
- Add a daily GitHub workflow that refreshes bundled aotc.gg data from the latest CurseForge package. Warcraft Logs continues to refresh hourly. Release builds package the latest snapshots.
- Bundled aotc.gg rankings: 1.1.0-20261222 (snapshot 2026-12-22T13:05:14.745Z, US/EU/KR/TW). Bundled Warcraft Logs US PvE rankings: snapshot 2026-12-23T01:24:09Z (3,561 US PvE players, 12,621 boss rows, 55 manual players).
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.11.11

- Incorporate ForeverNPCAbilities 1.10.1 into WildInfo as the `WildInfoAbilities` submodule. NPC ability tooltips, the instance ability browser, options, and the instance window layout are in the WildInfo tab, with no standalone addon entry, minimap button or settings category. Settings are stored in `WildInfoCharDB.abilities`.
- Add ForeverDB.net build 1.60.1.71542 data: cast conditions and repeat timers, descriptions, spell schools, ranges, cast times, cooldowns and costs for 5,411 NPCs and 5,979 spells. Cast-condition details are on by default and appear as `Cast: ...` lines. Add 1,518 new NPCs and 2,848 links validated from NpcAbilities 1.2.1 (spell ID and name must both match ForeverDB).
- Keep the existing `/wia`, `/wildinfoabilities` and `/fna` commands; `/wia options` opens the WildInfo tab and `/wia dungeon` opens the instance ability browser.
- Warcraft Logs US PvE snapshot 2026-12-22 (2026-12-22T20:52:15Z; 3,315 US PvE players, 10,791 boss rows, 55 manual players) is included.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.11.10

- Fix stale minimap gathering markers. When a loot window closes, WildSpark now fades all nearby markers of the gathered profession, even when they were not held for alternate tracking. Markers kept for an inactive tracking profession expire after 20 seconds so a harvested node does not remain on the minimap.
- Reject invalid item icon values, including numeric `0`, when resolving herb and ore icons. The marker now falls back to the atlas or `Trade_Herbalism` icon instead of drawing an invisible icon.
- Warcraft Logs US PvE snapshot 2026-12-22 (2026-12-22T16:48:22Z; 2,786 US PvE players, 8,510 boss rows, 55 Entitled guild characters) is included.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.11.9

- Add leader zone display to WildGroups. Every WildGroups listing row now shows the group leader's current zone beside the activity name; solo listings fall back to the player's own zone. Blizzard's own Looking For Group browse rows show the same zone while WildGroups is enabled. Adapted from Where You At 1.0.0 by samfoxy.
- Add Where To Gather item tooltip sources to WildInfo. Hover crafting material tooltips to see where to gather the item or how it is made, using data from WhereToGather Forever 1.0 by Spiolex (Jack Thallon). The adapted hook also works on crafting-window reagent links. New WildInfo tab option "Show gathering sources on item tooltips" (on by default).
- Update WhereToGather data to 182 entries with QuestieDB Forever 1.1.16 and Everloot information: add Fel Crystal (248819), Torbernite (248820), Bauxite (249425) and Pitchblende (249426); refresh zone lists from QuestieDB spawn counts; fix Enchanted Thorium Bar (12655) to use 3 Dream Dust; keep the Elementium Ingot (18562) and Bronze Bar (2841) fixes.
- Recheck WhereToGather Forever: 1.0 (CurseForge file 9757310, 2026-11-22) is the current Forever release. No newer embedded modules or data were found: QuestieDB Forever 1.1.16, aotc.gg 1.1.0-20261222, QuestDropRates 1.4.30 with ForeverDB build 1.60.1.71542, Questionable Drops 1.5.0, LibQuestDB/QuestDB 0.2.3, GearScoreForever 1.6.2, LFG Forever 4.0.0, Camping Kit 1.12.2, ForeverLootRollMover 1.3.13, Forever Minimap Target 1.1.0, NewBuffWhoDis 1.0.0 and ForeverLevelingBiS API v9.
- Warcraft Logs US PvE snapshot 2026-12-22 (2,786 players, 8,510 boss rows, 55 Entitled guild characters) is included.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.11.8

- Update WildInfo aotc.gg rankings to 1.1.0-20261222 with format 8 data for US, EU, KR and TW (snapshot 2026-12-22T13:05:14.745Z). The adapted reader and tooltip text now decode format 8. Level 60 battleground K/D shows an exact rank inside the stored rows and a "Top N%" figure past them; the same applies to under-60 level brackets. Gear Score still comes from GearScoreForever.
- Update QuestieDB Forever to 1.1.16 (Dec 22, 2026): Forever dungeon coordinates for many NPCs and objects, updated Forever quests and items, and localization fixes.
- Refresh the Warcraft Logs US PvE snapshot from the hourly rotation (2026-12-22T16:48:22Z): 2,786 US PvE players and 8,510 boss rows (was 1,912 players and 4,508 rows). Supplemental data still includes 55 Entitled guild characters. The rotation progress is at overall boss 6 and class/spec slice job 16 of 644.
- Refresh the Everloot community drop snapshot for 2026-12-22 (07:10 UTC): 5,387 public NPC/item rates from 814 creatures, same totals with updated observations.
- Regenerate the CMaNGOS Classic respawn reference from the 2026-12-22 CMaNGOS Classic SQLite release: still 7,167 NPC records, with no data changes.
- Check other embedded modules and data; no newer upstream versions were found: QuestDropRates 1.4.30 with ForeverDB build 1.60.1.71542, Questionable Drops 1.5.0, LibQuestDB/QuestDB 0.2.3, GearScoreForever 1.6.2, LFG Forever 4.0.0, Camping Kit 1.12.2, ForeverLootRollMover 1.3.13, Forever Minimap Target 1.1.0, NewBuffWhoDis 1.0.0 and ForeverLevelingBiS API v9.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.11.7

- Add class/spec slice rotation to the hourly GitHub Warcraft Logs updater. Each hourly run refreshes up to 3 overall per-boss leaderboards and then up to 10 class/spec slice leaderboards, staying inside the Warcraft Logs hourly point budget. The 28 class/spec slices cycle through all 23 Forever encounters and repeat; progress is saved in `.github/scripts/wcl_leaderboard_us.json`, `wcl_slice_us.json`, `wcl_totals_us.json` and `wcl_rotation.json`, and the workflow commits that state with the generated Lua snapshot.
- Class/spec slices have the same Warcraft Logs limit as other ranking pages: top 2,000 per spec per boss (20 pages). This finds more US PvE players than the single overall top 2,000 page list, but very low-ranked players can still fall outside the slices. Supplemental entries from public character zone rankings can still be merged from `.github/scripts/wcl_manual_us.json`.
- Keep existing leaderboard rows that have world, class or spec ranks when merging manual entries; manual data now fills only missing encounters or rank-less rows.
- Refresh the Warcraft Logs US PvE snapshot (2026-12-22T06:21:57Z): 1,912 US PvE players and 4,508 boss rows. The supplemental data includes 55 Entitled guild characters updated from cached public character zone rankings; John Entitled now shows Onyxia 68.49%, Hyjal Summit best average 58.06% (13 bosses) and Barrow Deeps best average 31.29% (8 bosses).
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.11.6

- Fix buff caster details with EllesmereUI and other Aura Container UI mods on WoW Forever. Their aura bars and unit-frame icons use the client's engine aura buttons, whose tooltip (`AuraButtonTooltip`) is forbidden to addon code. WildInfo now turns on the game's `tooltipShowAuraCasterNames` setting while buff caster details are on, so the game draws the caster line on every aura tooltip, including EllesmereUI's aura tooltips and the default buff frame. It restores the previous value when the caster option or the new game-line option is turned off.
- Add the WildInfo tab option "Use the game caster line" (on by default).
- Fix Forever names in caster lines: join the first name and surname with a space ("Ana Vel") instead of a hyphen.
- Keep WildInfo's own "Cast by: Name" line as the fallback for clients without the game caster setting. It now accepts tooltips other than `GameTooltip`, caches caster names by GUID, reads `sourceGUID`, retries the lookup shortly after an aura appears and uses the `UNIT_AURA` added-aura list.
- `/wildinfo caster status` also reports the game CVar value, native caster line hits, non-GameTooltip callbacks, failed line adds and the last tooltip name.
- Replace four stray control characters in `Locales/enUS.lua` with `->`, so the file compiles cleanly with Lua 5.1 tools.
- Compatibility check for the 67 loaded addons: WildSpark only adds `TooltipDataProcessor` post-calls and lines to `GameTooltip`, and lets the game draw the caster line on forbidden aura-container tooltips. No tooltip hook or global-name conflict was found with EllesmereUI, Naowh Forever, RatingBuster/StatLogic, Attune, Polestar, Questie, Tank Frames, Baganator, Syndicator, DBM, StutterAlert, BugGrabber/BugSack, WildCHUD, WildMaps or the other loaded addons. WildSpark and EllesmereUI Forever Essentials both write the game's Soft Target CVars (Fishing and LootSparkles); WildSpark does not use the EllesmereUI CVar hold API for those settings.
- Warcraft Logs US PvE rankings snapshot: 2026-12-22 (1,908 US PvE players, 4,370 boss rows; includes all 56 Entitled guild-report characters; 143 roster members have no guild-report parses).
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.11.5

- Move buff caster details from WildBuffs into WildInfo. The WildInfo tab now has three options: "Show buff casters in tooltips" (on), "Show debuff casters too" (on), and "Show casters on other units" (off). WildInfo's main enable switch also stops caster lines when turned off.
- Fix caster lookup on WoW Forever buff tooltips. Forever tooltip data does not include the spell ID, so the module now reads the aura getter and arguments from `GameTooltip:GetPrimaryTooltipInfo()` and resolves the aura through `C_UnitAuras`. It keeps the GameTooltip method fallback and resolves casters from `sourceUnit` or `C_UnitAuras.GetAuraCasterGUID` with `GetPlayerInfoByGUID`.
- Replace `/wildbuffs caster` with `/wildinfo caster status|debug|scan|last`.
- Warcraft Logs US PvE rankings snapshot: 2026-12-22 (1,908 US PvE players; includes all 56 Entitled guild-report characters).
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.11.4

- Update WildRolls to ForeverLootRollMover 1.3.13: add an opacity slider (20% to 100%) and an "Always on top" option. Both affect real loot roll frames in keyboard and Gamepad UI and restore the original alpha and frame layer when turned off or WildRolls is disabled. New `/wildrolls opacity 20-100` and `/wildrolls ontop on|off` commands; both controls are also in the WildRolls tab and its Edit Mode panel.
- Refresh WildInfo rankings: Warcraft Logs US PvE snapshot 2026-12-22 (1,908 US PvE players, 4,370 boss rows). The snapshot includes all 56 Entitled guild characters found in the guild's five public Warcraft Logs attendance reports (50 added through `.github/scripts/wcl_manual_us.json`, 6 already in leaderboard data). The other 143 Entitled roster members have no parses in those guild reports.
- Refresh WildInfo drop data: Everloot community snapshot 2026-12-22 (5,387 public NPC/item rates from 814 creatures; was 5,235 on 2026-12-18).
- Regenerate the CMaNGOS Classic respawn reference from the 2026-12-21 CMaNGOS Classic SQLite release: still 7,167 NPC records, with no data changes.
- Recheck aotc.gg rankings: 1.1.0-20261220 is still the current release and the embedded US/EU/KR/TW data (snapshot 2026-12-20T13:04:27.519Z) matches it.
- Check other embedded sources and modules; no newer upstream versions were found: QuestDropRates 1.4.30 with ForeverDB build 1.60.1.71542, Questionable Drops 1.5.0, QuestieDB Forever 1.1.15, LibQuestDB 0.2.3, GearScoreForever 1.6.2, LFG Forever 4.0.0, Camping Kit 1.12.2, Forever Minimap Target 1.1.0, NewBuffWhoDis 1.0.0, and ForeverLevelingBiS API v9.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.11.3

- The "Herbs and ore without the profession" option now also stops the minimap node scan and hides WildSpark minimap node icons for a profession this character does not have. It also stops WildSpark from adding "Requires Herbalism ..." or "Requires Mining ..." tooltip lines for those nodes.
- Turning the option on or off updates the minimap icons at once. Learning a profession starts the minimap icons again without a reload.
- Warcraft Logs US PvE rankings snapshot: 2026-12-21 (1,908 US PvE players).
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.11.2

- Fix the WildRolls name in the settings window and Edit Mode title: it now reads WildRolls, not Wild Rolls.
- Remove in-game recording from WildInfo. WildInfo no longer records drop chances on loot or learns respawn times on nameplates. It shows only the data WildSpark ships (quest drops, ForeverDB rates, Everloot community rates and Classic reference respawn timers). This removes the loot-time drop-chance update work that caused stutters.
- Warcraft Logs US PvE rankings snapshot: 2026-12-21 (1,908 US PvE players).
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.11.1

- Reduce UI stutters caused by spell, equipment, cooldown and bag item-data updates. Spellbook scans run only when the new-spell helper is on, and event bursts merge into one refresh. WildFire Camping Kit and WildGS skip hidden-frame and duplicate aura/item work.
- Fix the WildFire Camping Kit `attempt to call a nil value` error in `Camping.lua` when another addon loads an older copy of the shared KitCore library first. Raise the embedded KitCore build and add a safe refresh fallback.
- Rename the WildDrops module folder to WildInfo and the Gear Score section to WildGS. Saved variable names stay the same.
- Show the Enable WildBuffs switch for all classes, including classes with no buff list. It defaults to off.
- Add the optional ForeverLevelingBiS API bridge for BiS weights, item scores, upgrade gains, spec lines and item sources. WildSpark works when ForeverLevelingBiS is not installed.
- Refresh the WildInfo Warcraft Logs US PvE rankings snapshot to 2026-12-21 (was 2026-12-19). Add a GitHub Actions workflow that refreshes the snapshot hourly.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.11.0

- Save WildSpark settings for each character instead of account-wide: general settings, menu and minimap options, module switches, WildBuffs, WildInfo and GearScore, WildRolls, WildFire Camping Kit and its Kit Dock, WildTarget and WildGroups options.
- Existing characters copy the old account-wide settings once on their first login after the update. New characters start with defaults. The old account-wide tables stay on disk so every existing character can copy them; after the one-time copy, module settings save only to the character tables.
- Keep WildGroups's shared data account-wide: raid templates, My filters, player ratings and player notes. WildInfo's observed respawn and drop-rate data stay account-wide too.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.10.0

- Make module switches stop module work in game. Turning off WildGroups, WildInfo, WildRolls, WildBuffs, WildFire or WildTarget stops its events, timers, hooks, scans and UI work; saved settings and caches stay. WildInfo also frees its large data tables and libraries; turn it back on with `/reload` after a chat message.
- Add Enable WildBuffs, Enable WildFire and Enable WildTarget switches to their WildSpark settings tabs.
- Update the embedded GearScoreForever module in WildInfo to 1.6.2 (released Dec 20, 2026): Group GearScore and enchants and GearScore history start collapsed, and the option sections follow the 1.6.2 order. The module still shares the WildInfo tab and keeps its settings in `WildDropsDB.gearScore`.
- Update WildRolls to ForeverLootRollMover 1.3.12 (released Dec 19, 2026): stable loot-history keys for vote counts and cached localized loot message patterns.
- Update WildInfo aotc.gg rankings to 1.1.0-20261220 (Dec 20, 2026 snapshot for US, EU, KR and TW): refreshed ranking data and live own-character Honorable Kills read from the client without an inspect. GearScore still comes from GearScoreForever.
- Other embedded modules checked and already current: LFG Forever 4.0.0 (WildGroups), Camping Kit 1.12.2 (WildFire), QuestDropRates 1.4.30, Questionable Drops 1.5.0, LibQuestDB 0.2.3, QuestieDB 1.1.15, Forever Minimap Target 1.1.0 and NewBuffWhoDis 1.0.0.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.9.1

- Update the embedded GearScoreForever module in WildInfo to 1.6.1 (released Dec 20, 2026; 2.9.0 still had 1.6.0). New: GearScore gain in item tooltips (+12 GS next to the score), a GearScore history curve for each character in the WildInfo settings tab, a saved player score book, sharing GearScore with guild, group and addon users, inspecting nearby players one by one out of combat, and known GearScore on Group Finder listings and tooltips.
- Add the new GearScoreForever options to the WildInfo settings tab under "Players and groups", "GearScore history" and "Tooltips", with the existing language and theme settings. The module still has no separate addon entry, minimap button or addon compartment entry, and keeps its settings in `WildDropsDB.gearScore`.
- Add `/gs announce` to post the group's GearScores to group chat. Keep the WildSpark fix for player tooltip lookup with Forever secret tokens.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.9.0

- Update WildGroups to upstream LFG Forever 4.0.0: Gamepad UI support for the window, popups, dropdowns and controller navigation; "Export ratings and notes" and "Import ratings and notes"; the "Whisper in a popup" option and whisper popup (on by default); and the "Window scale" setting (50% to 150%). WildSpark keeps its name, menu, no automatic open or close of Blizzard's Group Finder, and its taint-safe clickable whisper link when "Whisper in a popup" is off.
- Update WildFire Kit to Camping Kit 1.12.2: the kit and its dock pin no longer get stuck to the mouse when combat starts; the kit remembers whether it was left open per character; and a kit in a tuck box opens and closes in combat.
- No newer upstream versions were found for the other embedded modules: QuestDropRates v1.4.30, ForeverLootRollMover 1.3.11, Questionable Drops 1.5.0, QuestDB/LibQuestDB 0.2.3, QuestieDB 1.1.15, GearScoreForever 1.6.0 (updated to 1.6.1 in 2.9.1), aotc.gg 1.1.0-20261218, Forever Minimap Target 1.1.0 and NewBuffWhoDis 1.0.0.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.8.0

- Move minimap Target and Focus tracking from WildMaps into WildTarget. The Target and Focus checkboxes are now in the WildTarget settings tab, and existing per-character choices migrate automatically from `wildMapsTracking` to `wildTargetTracking`.
- Remove the WildMaps module from the active addon. The old `archive/WildMaps` copy stays unchanged. Forever Minimap Target's attribution and license now ship with WildTarget.
- Fix WildTarget boss-kill progress. Kills save for each character and dungeon and return after reload or dungeon re-entry. Seeing a saved-dead boss alive again clears that dungeon's saved kills. Test mode never saves progress.
- Refresh WildInfo data from ForeverDB build 1.60.1.71542: QuestDropRates v1.4.30 rates (724 quest items / 1,341 creature rates, Dec 20, 2026). The CMaNGOS Classic respawn reference stays at 7,167 NPC records, and the bundled Everloot crowd-rate snapshot stays at 2026-12-18 (5,235 public NPC/item rates).
- Refresh the Warcraft Logs US PvE Forever rankings snapshot to 2026-12-19 and add `.github/scripts/wcl_manual_us.json` support to the updater for US PvE characters outside the top-2,000 leaderboard pages.
- The Everloot crowd-rate builder now retries rate-limited requests with backoff.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.7.2

- Fix Warcraft Logs lines missing from some players' WildInfo tooltips. The Warcraft Logs snapshot only held the global top 2,000 players for each boss, so lower-ranked US PvE characters had no WCL lines even when their public Warcraft Logs profile has logs. This snapshot adds Bearries Bone's public Warcraft Logs parses.
- Shift boss details now show the parse percentage cleanly when world, class and spec rank data is not available.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.7.1

- Fix WildInfo ranking lines and GearScore player tooltip lines missing on other players. WoW Forever returns a secret unit token from `GameTooltip:GetUnit()` for units outside your party, so the addon now resolves the hovered unit from the readable tooltip GUID and readable `mouseover` / `target` / `focus` tokens, with `GetUnit()` as fallback.
- This also fixes Shift detail redraws, live rank refresh after inspection, GearScore target lines and GearScore inspect updates for those players.
- `/ws diag` now shows GearScore player-tooltip state and last tooltip errors, plus ranking tooltip errors when present.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.7.0

- Embed GearScoreForever 1.6.0 by Daeler ("GearScore (Forever)") in WildInfo. Player and item tooltips, character sheet, inspect window, enchants, enchant check, group enchants, talents button, language and theme are part of the single WildSpark addon.
- All GearScoreForever options are in a new scrollable GearScore section at the bottom of the WildInfo settings tab. Settings are stored in `WildDropsDB.gearScore`. There is no separate addon entry, no minimap button and no addon compartment button; `/gs`, `/gearscore` and `/gs config` remain and open the WildInfo tab.
- Remove the old aotc.gg Gear Score and average item level line, its settings checkbox and its live item scan from WildInfo. Honorable Kills, BG K/D, First to 60, raid clear rankings and Warcraft Logs rankings remain.
- Refresh WildInfo data: QuestDropRates v1.4.28 ForeverDB rates (913 quest items / 1,818 creature rates, Dec 18, 2026), the Everloot snapshot of 2026-12-18 (5,235 public NPC/item rates) and the CMaNGOS Classic respawn reference (7,167 NPC records). QuestieDB Forever 1.1.15 and LibQuestDB 0.2.3 remain the latest releases.
- The `wowf` API/MCP provides Blizzard item, creature and quest static data only; it has no drop-rate or respawn-timer fields, so it was not used for WildInfo rates.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.6.0

- WildInfo now shows Warcraft Logs US PvE Forever rankings in level 60 player tooltips: Best Avg % for each raid, per-spec Best Avg %, and, while holding Shift, each boss parse percentage with world, class and spec ranks.
- Adds Warcraft Logs source and line toggles to the WildInfo Rankings card. The embedded WARCRAFT LOGS US PVE data covers Onyxia's Lair, Hyjal Summit and Barrow Deeps.
- The Warcraft Logs updater is `.github/scripts/update_wildinfo_wcl.py`. It uses the public Warcraft Logs v2 API, needs your own `WCL_CLIENT_ID` and `WCL_CLIENT_SECRET`, and keeps only US PvE (Normal) players. The hourly GitHub workflow runs it with `--rotate`: each run refreshes up to 3 overall per-boss leaderboards and up to 10 class/spec slice leaderboards within the hourly API point budget, cycling through 28 class/spec slices across 23 Forever encounters, and saves progress in `.github/scripts/wcl_leaderboard_us.json`, `wcl_slice_us.json`, `wcl_totals_us.json` and `wcl_rotation.json`. Class/spec slices are also capped at the top 2,000 per spec per boss; use `--init-state` to seed state from cached pages and `--from-state` to rebuild the Lua snapshot without API calls.
- All Star Points are not included: Warcraft Logs exposes them only through per-character database-point queries, not through bulk leaderboard data.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.5.0

- WildInfo now shows aotc.gg player rankings in level 60 player tooltips: Gear Score with world and class ranks, Honorable Kills, BG K/D, First to 60 and Onyxia's Lair / Barrow Deeps / Hyjal Summit clear rankings. Hold Shift for detailed percentages; live inspect refreshes GS and HKs when available.
- The WildInfo tab has a new Rankings card with a master toggle, an aotc.gg source toggle, per-line checkboxes, per-raid checkboxes and the embedded snapshot date.
- Embedded aotc.gg addon 1.1.0-20261218 data for US, EU, KR and TW; update weekly with `.github/scripts/update_wildinfo_rankings.py --aotc <aotcgg.zip>`.
- Archon Tooltip was reviewed but is not embedded: its supplied addon and ZIP contain only a US retail Midnight dataset (zone 53, The Venomous Abyss) and no WoW Forever name or zone support, so its data cannot match Forever characters. The updater checks Archon ZIPs and refuses non-Forever packages.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.4.2

- Update WildGroups to upstream LFG Forever 3.10.0: 1-star player warning popup and setting, 40-player recent ratings history in raids, "No bosses defeated" filters, dead-boss skull markers, activity search, Apply groups in the Raid manager and other upstream changes. WildSpark keeps its name, menu, no auto-open or close of Blizzard's Group Finder, and excludes Gamepad UI code.
- Update WildInfo to QuestieDB Forever 1.1.15, LibQuestDB v0.2.3, QuestDropRates v1.4.27 (901 quest items / 1,796 creature rates) and Everloot snapshot 2026-12-18 (5,235 NPC/item rates).
- Update WildMaps attribution for Quantum Dungeon Tools v0.2.0-beta.1 and Forever Minimap Target v1.1.0; no embedded runtime code changed.
- Audited the other modules: WildFire Kit 1.12.1 (Camping Kit), WildRolls 1.3.11 (ForeverLootRollMover), WildBuffs caster details 1.0.0 (NewBuffWhoDis), WildDrops question data (Questionable Drops 1.5.0 / QuestDropRates 1.5.3) and WildTarget 1.0.0 already match current upstream sources or have no public upstream update.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.4.1

- Add the WildTarget module, the Dungeon Tracker boss box, inside WildSpark. It is not a separate addon folder and has no line of its own in the addon list.
- Shows a movable box with every boss of the dungeon or raid you are in. Left-click a boss to target it; normal bosses open the raid mark bar, and rare or optional bosses get a skull.
- Dead bosses grey out with a red X. Kills reset on a new visit. Wing arrows switch shared instances such as Scarlet Monastery, Blackrock Spire, Dire Maul and Stratholme.
- Add the WildTarget settings tab with its own icon, lock, reset and test controls.
- Use `/ws target` for the box and its lock, unlock, reset, help and test subcommands.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.4.0

- Bring back the WildRolls module (ForeverLootRollMover 1.3.11), with the author's permission. The settings window has a WildRolls tab again.

- Move Blizzard's group loot roll windows and the loot-received alert in Edit Mode. Vote counts, gamepad support, scale, spacing, stack direction and the preview controls are included. Need, Greed and Pass stay Blizzard's.

- The module is active again in the ZIP, and the package checks now fail if `LootRollMover.lua` is missing.

- Package checks passed; live in-game behavior was not tested.

## What's new in 2.3.2

- Fix the chat reply error in a dungeon, a raid or an encounter: pressing R (reply) could stop with "attempt to compare local 'value' (a secret string value, while execution tainted by 'WildSpark')".

- Ask to Join with no message and Send Message in the group list menu now print the leader's name as a clickable link in chat. Click the name to open a whisper. WildFire's camp Whisper button sends the whisper directly.

- Package checks passed; live in-game behavior was not tested.

## What's new in 2.3.1

- Remove WildAuctions from the package. WildSpark ships one folder again, and the Auctions tab is gone from the settings window.

- The new WildAuctions build is kept in `archive/WildAuctions`, with steps to bring it back. Release 2.3.0 still holds the two-folder ZIP.

- Package checks passed; live in-game behavior was not tested.

## What's new in 2.3.0

- Replace the old auction module with the AuctionMaster addon. It keeps the name WildAuctions and ships as a second folder in the same ZIP.

- WildAuctions options: the Changelog link, the Discord link and the version line are gone.

- WildAuctions: a new emblem replaces the AM circle on the auction house frame.

- WildAuctions Sell options: new "Undercut the lowest price by" setting, 0 to 50 percent. 0 turns it off.

- WildSpark settings, Auctions page: one button opens the WildAuctions options.

- Package checks passed; live in-game behavior was not tested.

## What's new in 2.2.84
- Remove the WildRolls module. Blizzard loot roll frames and the loot-received alert stay as they are. The source is kept in `archive/WildRolls`, with steps to bring it back.
- Move the settings search box to the top right corner, so it no longer covers the Preview button.
- Package checks passed; live in-game behavior was not tested.
## What's new in 2.2.83
- Add `/ws diag`: a self-check page that lists every module and version, its hooks, WildInfo data sizes, FPS, memory use and event counts. One button selects the whole report for Ctrl+C.
- Add a search box to the settings window. It finds a setting by part of its name and jumps to it.
- WildInfo now builds its quest/item index and its first quest-log and bag scans on the first creature tooltip, not at login. The data files still ship inside the addon.
- WildInfo error lines now need `/ws debug`; `/ws diag` counts them.
- Fix the broken Russian Notes text in the addon list, and describe the whole suite there in every language.
- Package checks passed; live in-game behavior was not tested.
## What's new in 2.2.82
- Update WildGroups to upstream LFG Forever 3.7.0: dungeon distance filter, players-by-class filter, shared rating stars, and the newer raid manager and settings.
- Update WildAuctions to upstream auxForever 0.10.1, with the new Ledger and 30-day price history window.
- Update WildRolls to upstream ForeverLootRollMover 1.3.11.
- Package checks passed; live in-game behavior was not tested.

## What's new in 2.2.78
- Refresh WildInfo with QuestDB 0.2.1, QuestieDB Forever 1.1.10, QuestDropRates 1.4.10 rates (764 items / 1,469 creature records), and Everloot crowd data (2,241 NPC/item rates, snapshot 2026-12-03).
- New quest and spawn records add quest content and locations; respawn-duration estimates remain Classic references and are not verified for WoW Forever.
- Package checks passed; no live-client testing was performed.

## What's new in 2.2.77
- Update WildFire Kit to Camping Kit 1.12.0: find camp objects on other layers, a search-only lookup channel, improved buff/food/weapon reminders, and updated Buttons settings.
- Happy Camper camp reports are relayed through the existing WildFire zone channel; WildFire does not join Happy Camper's channel. Optional outside camp reports remain off by default.
- Package checks passed; no live-client testing was performed.

## What's new in 2.2.74

- Integrate ForeverLootRollMover 1.3.4 as WildRolls with author permission, with Edit Mode previews and positioning, received-item alert placement, vote counts, gamepad support and the module's other roll controls. The WildSpark menu now has translated labels and controls for those features.
- Stop WildGroups from automatically opening its panel and closing Blizzard's group finder after you create or update an LFG listing.
- Package/workflow checks passed; live in-game behavior was not tested.

## What's new in 2.2.73

- Fix WildGroups startup by creating its shared namespace before loading locale and core files; keep the adapter after core initialization.
- Add package checks for the WildGroups namespace initialization file and load order. Live-client behavior was not tested.

## What's new in 2.2.72

- Update embedded WildFire Kit to 1.11.2, including paced channel joins/leaves, channel-notice filtering, latest Kit Core and Kit Dock fixes. Preserve the WildFire Settings title, custom artwork, channel ordering, and optional Happy Camper defaults.
- Update WildGroups to 2.6.0 with compact mode, listing notes, and in-place whisper location lookup.
- Update bundled QuestDB to 0.2.0 and QuestieDB Forever to 1.1.6; update WildInfo source-version notices and packaging checks.
- Package/workflow checks passed; live-client behavior was not tested.

## What's new in 2.2.71

- Rename the embedded camping settings-window heading to **WildFire Settings**. The kit's display name and internal settings remain unchanged.

## What's new in 2.2.70

- Update the embedded WildFire Kit to 1.11.1, including cleanup for stale per-zone camp channels and the updated weapon-stone actions. WildSpark's icon artwork, channel defaults, and built-in channel ordering protections are preserved.
- Update WildGroups to upstream 2.5.0: favorites, per-character filter migration, richer Quests & Zones rows, listing-aware opening, and the latest action-block fix.
- Keep module-version metadata and load order synchronized with the new embedded code. Package/workflow checks passed; live-client behavior was not tested.

## What's new in 2.2.69

- Remove WildLayer and its layer-hop tools from the active addon; preserve its licensed source in `archive/WildLayer` for possible future use.
- Remove the Leash Timer from the active addon and archive its source and license in `archive/WildLeashTimer`.
- Keep WildInfo respawn tracking attached to WildSpark's existing nameplate and world-entry events, without loading the leash timer.
- Stop automatically joining the optional Happy Camper channel by default; keep the per-zone Camping Kit sharing channel available for WildSpark kit users.
- Wait until the game's built-in chat channels are present before joining camping channels, and defer channel cleanup until combat ends.
- Remove old WildLayer `layer…` channel joins once, after the game channels appear, so retired channels do not keep occupying slots.
- Include the previously prepared soft-target and WildBuffs caster-detail updates; caster tooltip behavior with custom EllesmereUI aura bars remains unverified in the live client.
- Package and GitHub workflow checks passed. Live in-game behavior was not tested.

## What's new in 2.2.63

- Add Target and Focus tracking controls to WildMaps and Blizzard's minimap tracking menu; persist each character's choices.
- Include Forever Minimap Target v1.0.1 attribution and its GPL-3.0-or-later license.
- Remove WildGear from the active addon while preserving its source on the GitHub archive branch.
- Restore the WildMaps minimap-lens runtime so its magnifier and UI initialize correctly.
- Allow WildBuffs to consider friendly targets in battlegrounds and arenas even if PvP flags have not synchronized on a PvE realm.
- Keep the WildMaps minimap lens and settings tab; remove the dungeon atlas and tiles from the active package, with the full snapshot archived on GitHub.
- Local package contents checked; live in-game behavior and PvP targeting were not tested.

## What's new in 2.2.54

- Keep the WildSpark leash/proc timer over the game world but beneath standard dialogs such as the Auction House and WoW Settings.
- GitHub Actions package validation passed; the overlay ordering was not tested in a live client.

## What's new in 2.2.53

- Load WildInfo's respawn observer so local and shared spawn estimates can appear in creature tooltips.
- Require the respawn module in the release workflow's package checks to prevent it being omitted from the addon load list again.
- GitHub Actions package validation passed; live in-game timer display was not available for verification.

## What's new in 2.2.52

- Play the battleground queue-pop sound on incoming WildGroups group invites, with Blizzard's normal group-invite sound as a fallback.
- Use numeric sound-kit IDs with `PlaySound` so the invite cue is not silently ignored.
- GitHub Actions package validation passed; live-client audio playback was not available for verification.

## What's new in 2.2.51

- Always show the WildMaps settings tab in the WildSpark menu, even if the module has not initialized yet.
- Hold Ctrl and drag the WildMaps magnifier to reposition it around the minimap; the location is saved and can be reset from the WildMaps page.
- Use a built-in Classic-era spyglass icon for the WildMaps tab and button.
- GitHub Actions builds and checks the release package. Live in-game behavior was not validated.

## What's new in 2.2.50

- Add WildMaps as an integrated settings tab using Quantum Dungeon Tools' Minimap Lens module, adapted for WildSpark.
- Enlarge the current zone minimap in place, with size and opacity settings, drag positioning, a lock option, and safe restoration when closed or leaving the world.
- Keep the previous dungeon-catalog WildMaps implementation and WildPvP source archived in the repository.
- GitHub Actions builds and checks the release package. Live in-game behavior was not validated.

## What's new in 2.2.49

- Remove the previous WildMaps dungeon catalog and WildPvP from the active addon, load manifest, and settings tabs.
- Preserve both original modules' source, artwork, helper scripts, and notices in the repository archive.
- Reduce active addon memory use by not loading those archived modules; the live memory change has not been measured.

## What's new in 2.2.48

- Update WildLayer with AutoLayer 1.9.16's zone-scoped Forever requests and correlated wrong-zone invite handling.
- Update Spy Forever to 1.3.8-forever20. The other three supplied PvP components already match upstream.
- Make WildAuctions, WildMaps, WildGroups notifications, and WildLayer disable immediately without `/reload`.
- Keep WildMaps in its own movable, clipped Zone Map. Zoom stays inside the fixed viewport and cannot shrink below the fitted full-map view.
- Add clearly labeled local drop-rate estimates from looted-corpse observations when the database has no percentage; do not register the restricted combat-log event.
- Restore WildGroups chat notices for party/raid and guild invites, with the LFG ReadyCheck sound on incoming group invites.

## What's new in 2.2.46

- Add the WildMaps settings tab with a selectable dungeon catalog that opens only in its movable Zone Map; Shift+M toggles the Zone Map.
- Fix dragging the compact Zone Map window and stop opening or modifying Blizzard's World Map.
- Combine the four supplied PvP sources into the WildPvP module inside WildSpark, with one WildSpark install folder and its own tab.
- Keep required author credits and license notices in WildPvP's `LICENSES` folder.
- Restore WildGroups chat notices and the Blizzard invite sound for incoming and outgoing party/raid invitations.
- Keep the WildMaps dungeon catalog and the module tab rail inside their scrollable panels.

## What's new in 2.2.45

- Add the missing WildMaps settings tab with a selectable dungeon catalog, map launch controls, compact Zone Map size control, and an enable switch.
- Fix dragging the compact Zone Map window.
- Add a WildPvP tab and master switch as the home for a later PvP integration.

## What's new in 2.2.44

- Restore WildMaps with its full dungeon catalog and artwork.
- Add a movable compact dungeon map with three sizes, mouse wheel and button zoom, map browsing, and floor selection.

## What's new in 2.2.43

- Fix WildGroups crashing when opening the group finder: load the bundled whisper-log file from the addon manifest and verify it is included in the release ZIP.

## What's new in 2.2.39

- Remove WildFishing's post-loot reminder because WoW does not expose the bobber-bite event to addons.

- Embed QuestDB and QuestieDB v1.1.1 Forever data inside WildSpark's own folder; install and enable only WildSpark.
- Expand WildInfo tooltips across known quests, including objective items even when the quest is not in your log.
- Combine repeated items into one tooltip row, cap the visible list at eight unique drops, and provide separate default-on switches for quest and ordinary drops.
- Combine QuestionableDrops' quest-starter database, QuestDropRates' static item rates, QuestDB NPC drop rates, and the current QuestieDB quest/item links. Unknown rates remain labeled as unknown.

## What's new in 2.2.29

- Fix duplicate minimap profession rows, recolor the node name by gather-skill difficulty, and scan native WorldCursor tooltips after Blizzard and EllesmereUI finish building them.
- Include Classic reference respawn ranges for 7,000+ ordinary NPCs and rares, with local and peer observations taking precedence. Classic references are labeled unverified for WoW Forever; a monthly workflow refreshes the source table.
- Mark WildGroups listings with a green check after you ask to join, matching the newer upstream behavior.

## What's new in 2.2.9

- Keep WildLayer's hidden coordination channels after the channels you already use, so they no longer take slots ahead of General, Trade, or Global.

## What's new in 2.2.8

- Add a default-on WildBuffs option to pause and stop target scanning in cities and inns (rested areas), reducing its background work where buffing is less useful.

## What's new in 2.2.7

- Share confirmed WildInfo respawn observations with other WildSpark clients through Camping Kit's hidden addon-message channel. Shared observations are saved, included in estimates, identified in tooltips, and refresh open tooltips.

## What's new in 2.2.6

- Wrap WildInfo respawn text inside creature tooltips and shorten the initial learning message.

## What's new in 2.2.5

- Use `/wa` for WildAuctions slash commands and update its help text and settings hints.

## What's new in 2.2.4

- Fix WildInfo local respawn learning for repeated identical NPCs: retain multiple pending deaths per NPC type and pair later nameplate appearances instead of discarding kills when several are visible.
- Also observe confirmed deaths from existing unit-health/flag events when available, and show a clear collection status when no local timer has been learned yet.
- Temporarily remove the rare-only reference table; local respawn timing continues to be learned for NPCs you encounter.

## What's new in 2.2.3

- Originally bundled RareScanner's 75-entry respawn reference table in WildInfo; it was later removed and is restored in 2.2.29.

## What's new in 2.2.2

- Route WildInfo respawn tracking through WildSpark's existing events, fixing the ADDON_ACTION_FORBIDDEN error.
- Rename the quest-drop tooltip module to **WildInfo** while retaining existing settings.
- Add optional local NPC respawn estimates to creature tooltips. Estimates learn from observed deaths and later nameplate appearances and are approximate.
- Keep the auction-house session open when switching from WildAuctions to Blizzard UI.
- Normalize WildBuffs' bundled minimap icon path to match the `WildSpark` addon folder casing.

## Features

- Highlight nearby herbs, ore, quest objects, chests, and fishing bobbers with configurable glow effects, colors, labels, and visibility rules.
- Show gathering icons on the minimap, learn node names and profession skill requirements, and optionally alternate herb and ore tracking.
- Use the optional minimap ping when a new target is recognized, with separate visual and sound controls.
- Use WildBuffs' rotating or individual spell buttons for supported classes. Buffs are cast only on click or keybind.
- Show the caster of your own active buffs and debuffs on hover when the client exposes or WildInfo has cached that identity. Buff caster options are in the WildInfo tab.
- Use **WildFire** for camping objects, camp effects, food and Well Fed timers, camp tracking, sharing, and map pins.
- Use **WildAuctions** for auction-house tools, including selecting bag items while the auction house is open. It does not post auctions automatically.
- Use **WildGroups** from its own tab in Blizzard's Looking For Group pane. Its listings show the group leader's current zone, and Blizzard's own browse rows show the same zone while WildGroups is enabled.
- Use **WildInfo** to see known quest-starter and quest-objective item drop chances, plus locally or peer-learned NPC respawn estimates, when mousing over creatures. Crafting material tooltips show where-to-gather sources and recipes from WhereToGather Forever data. Timer sharing uses the hidden Camping Kit addon channel, not visible world-chat messages.
- Adjust Blizzard group-loot position, scale, spacing, opacity, stacking and always-on-top behavior from WildSpark's WildRolls tab.
- Open settings with `/wildspark` or `/ws`.

The main WildSpark minimap button is visible by default. Separate WildBuffs and WildFire buttons are hidden by default.

## Install

Download the ZIP, extract it, and place the included `WildSpark` folder in the Forever client's `Interface/AddOns` directory. Enable WildSpark; its embedded quest databases load with it. Disable standalone copies of integrated modules such as WildBuffs, Camping Kit, WildAuctions, LFGForever, Where You At and Where To Gather Forever to avoid running duplicate copies.

## Third-party notices

WildSpark retains license and attribution files for its embedded components in their respective folders. The original Camping Kit artwork is excluded; WildFire uses replacement artwork with its own license notice. WildInfo is included and modified with permission from the Questionable Drops author. Its data combines QuestieDB Forever, QuestDropRates, QuestDB, Wowhead, and existing WildSpark rows. WildGS 1.6.5 (based on GearScore Forever 1.6.5 by Daeler) is embedded as a WildInfo submodule; its options are in the WildInfo tab and its settings are in `WildInfoCharDB.gearScore`. Respawn estimates use local and peer-shared observations first, then a clearly labeled Classic respawn reference table for ordinary NPCs and rares. Reference times are not verified for WoW Forever.

WildInfo's buff caster details adapt NewBuffWhoDis v1.0.39 by DairyManilow with permission under the MIT License; its copyright and license notice are included in `Wildspark/Modules/WildInfo/CasterInfo-LICENSE.txt`. On WoW Forever, WildInfo turns on the game's `tooltipShowAuraCasterNames` setting while buff caster details are on so the game draws caster names on engine aura tooltips, including custom aura bars; it restores the previous value when turned off.

WildInfo's gathering source lines adapt WhereToGather Forever 1.0 by Spiolex (Jack Thallon), file 9757310 on CurseForge (2026-11-22). The adapted hook is `Wildspark/Modules/WildInfo/WhereToGather.lua` and the embedded data is `WhereToGatherData.lua`. The dataset was updated on 2026-12-22 from QuestieDB Forever 1.1.16 object spawn and drop data and Everloot observations (CC BY-SA 4.0, https://everloot.app). See `Wildspark/Modules/WildInfo/NOTICE.md`.

WildGroups's leader zone display on Blizzard's Looking For Group browse rows adapts Where You At 1.0.0 by samfoxy; the adapted file is `Wildspark/Modules/WildGroups/core/whereyouat.lua`. WildGroups's own listing rows show the zone in `core/listpanel.lua`.

WildTarget's minimap target and focus tracking adapts Forever Minimap Target v1.0.1 by Ashtar Senior under GPL-3.0-or-later; its attribution and license are included in `Wildspark/Modules/WildTarget/ForeverMinimapTarget-ATTRIBUTION.md` and `Wildspark/Modules/WildTarget/ForeverMinimapTarget-LICENSE.txt`.

WildLayers adapts Layer Anarchy v0.2.9 by srhinos under GPL-3.0, included with the author's permission. Its source lives in `Wildspark/Modules/WildLayers/`, with the GPL-3.0 license and attribution in `Wildspark/Modules/WildLayers/LICENSE` and `Wildspark/Modules/WildLayers/NOTICE.md`. Saved data uses `WildLayersDB`. The layer network protocol prefixes stay unchanged so WildLayers works with other layer addons.

WildInfo's player ranking code and embedded US/EU/KR/TW data are adapted from the aotc.gg addon 1.1.0-20261222 (https://www.aotc.gg/forever). See `Wildspark/Modules/WildInfo/NOTICE.md` and `Wildspark/Modules/WildInfo/Rankings/`. Archon Tooltip is not embedded because its current package only contains retail Midnight data and no WoW Forever support.

WildInfo's NPC ability tooltips, instance ability browser and options adapt ForeverNPCAbilities 1.10.1 by its authors (German localization by byi77), with additional links from NpcAbilities 1.2.1 by Ruben Zantingh and ForeverDB.net build 1.60.1.71542. The module lives in `Wildspark/Modules/WildInfo/Abilities/`, stores settings in `WildInfoCharDB.abilities`, and has no standalone addon entry, minimap button or settings category. Extra creature stats use cMaNGOS classic-db (GPL-3.0) creature_template armor, immunity masks, resistances and families; armor estimates use Wago.Tools ExpectedStat; tameable beast and family data use ForeverDB.net pet data via FWoW-Research Pets.jsonl (GPL-3.0 with ForeverDB.net attribution; data from ForeverDB.net, https://foreverdb.net). ForeverDB and cMaNGOS data are GPL-3.0 with attribution; see `Wildspark/Modules/WildInfo/NOTICE.md` and `ForeverDB-DropData-NOTICE.txt`.

WildInfo's Warcraft Logs Forever rankings (`Rankings/WclData_US.lua`) come from the public Warcraft Logs v2 API and cover US PvE (Normal) players only. The hourly GitHub workflow rotates overall per-boss leaderboards and class/spec slice leaderboards, storing progress in `.github/scripts/wcl_leaderboard_us.json`, `wcl_slice_us.json`, `wcl_totals_us.json` and `wcl_rotation.json`; each class/spec slice is capped at the top 2,000 per spec per boss. Supplemental entries in `.github/scripts/wcl_manual_us.json` are merged for characters outside the slices. The 2026-12-23 snapshot (2026-12-23T01:24:09Z) contains 3,561 US PvE players and 12,621 boss rows, including 55 supplemental manual players from public character zone rankings. The refresh script `.github/scripts/update_wildinfo_wcl.py` reads your own `WCL_CLIENT_ID` and `WCL_CLIENT_SECRET` from the environment or a two-line credentials file; no credentials are embedded in the addon.
