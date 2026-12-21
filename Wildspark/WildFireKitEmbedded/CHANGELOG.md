## Camping Kit 1.12.2

**Fixed**
- **The kit no longer gets stuck to your mouse when a fight starts.** If you were dragging the kit just as combat began, it stayed attached to the mouse and took every click, so you couldn't click your spells or anything else until you reloaded. Now the kit drops where it is as the fight starts. The same goes for the pin that holds several kits together.

**Also new, from the shared kit code**
- The kit remembers whether you left it open: open when you log out or reload, it opens again when you're back. It's saved per character.
- A kit in a tuck box opens and closes in combat too, where it sits in the box.

## Camping Kit 1.12.1

**The kit's channels stay at the end of your channel list**
- Fixed: the kit's hidden camp channel could take /1, pushing General to /2 and every other channel down one. It happened when the kit joined before General after a login or a loading screen. Once it had /1, each new zone's channel took /1 again.
- The kit now moves its own channels behind all of your other channels, one step at a time. General gets /1 back and the rest keep their order.
- A channel you join yourself goes in front of the kit's too, so its number can drop by one or two just after you join.
- Only the kit's channels are moved, and never during combat.
- `/ck net` says whether the kit's channels are at the end of the list.
