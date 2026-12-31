## Camping Kit 1.14.1

**Changed**
- **Each character keeps its own spots.** Where the kit sits is now saved per character: its place on your screen, the pin, screen edges and tuck boxes. Moving or docking it on one character no longer moves it on the others. Characters you already play start from where things are now; a new one starts at the kit's usual spot.

**New**
- **Lost the kit?** Type `/ck find` and it's back in the middle of your screen, wherever it had got to. There's a button for it too, on the settings' General page. Out of combat only.

**Fixed**
- **An Iron Oven showed as Cookie's Feast** in the list of what's at the camp, on camp pins and in announcements, and a Cookie's Feast you placed could show as an Iron Oven. The kit had the two items mixed up.
- **Close the kit by itself** and **Fade when left open** could stop working until a reload, with the kit staying open though the mouse was nowhere near it. It now checks where the mouse really is.

## Camping Kit 1.14.0

**New**
- **Find a camp searches the whole zone.** Its new Search button asks up to 50 players in your zone, on every layer, and those with Camping Kit answer with the camps on their map. Search again in a busy zone to ask more. Nothing shows in anyone's chat, and it adds no channel to your list.
- **See every camp in the zone.** Pick nothing in Find a camp and it lists them all, on any layer, nearest first.
- **Join a camp on another layer.** The Join button asks a player there for a group invite, which puts you on their layer. They get a small window with an Invite button. Settings can have your kit invite players who ask automatically, or turn them down.
  - Search and Join only reach players who also have 1.14 or later. Older versions of the kit are still asked, through the kit's search channel, when a search finds nothing.

## Camping Kit 1.13.0

**New**
- **"Your pick" slots remind you by what's in them.** Put an elixir or a flask in a slot and it reminds you while that buff isn't on you, the way food and weapon buffs already did. Change what's in the slot and the reminder changes with it. The time left on the buff shows below the slot, and the tooltip says whether you have it.
  - Any flask on you counts for a flask. Rumsey Rum and Blessed Sunfruit remind you too.
  - Healing potions, combat potions and bandages never remind you.
  - An item the kit doesn't know, such as a stat scroll, starts reminding you once you've used it while it's in a slot.
  - Elixirs, flasks, potions and scrolls have to be allowed in the slots first: settings, Your pick slots. Each slot's Remind and Glow boxes turn its reminder off.
- **Remind before buffs run out.** On the Buttons page of the settings: your slots, Camp Benefits and Well Fed can remind you from 30 seconds to 5 minutes before they run out, with the time left on them. Off to start with. Click a button's name to give it a time of its own.
  - With a weapon in each hand, a stone, oil or poison goes by the one that runs out first.
  - If you hide the kit while you have Camp Benefits, it comes back in time for this reminder.
- In dungeons and raids, where the game hides your buffs from addons, the kit goes by the last time it saw them and what you've used since.

**Fixed**
- **Reminders for buffs you already have when you enter a battleground.** Zoning in could make the kit tell you Camp Benefits or Well Fed was missing with it still on, for the whole match. Your buffs come back a moment after the loading screen, and in a battleground the game then hides them, so the first empty look stuck. The kit now remembers what you had on when you zoned, and gives your buffs a few seconds to come back.
