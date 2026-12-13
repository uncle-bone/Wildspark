# WildRolls (removed in WildSpark 2.2.84)

WildSpark shipped ForeverLootRollMover as the WildRolls module, with the author's permission, from 2.2.74 to 2.2.83. The maintainer asked to take it out of the package and keep the source here in case it comes back.

Files kept here:
- `LootRollMover.lua` - the module, version 1.3.11.
- `NOTICE.md` - the upstream notice and licence.

To bring it back:
1. Copy `LootRollMover.lua` to `Wildspark/LootRollMover.lua`.
2. Add `LootRollMover.lua` to `Wildspark/WildSpark.toc` in the same place as before: at the end of the module list, after `Modules\WildGroupsInit.lua`.
3. Add `## X-WildRolls-Version: 1.3.11` to the TOC header and `WildLootRollDB` to the `## SavedVariables:` line.
4. Restore the WildRolls tab in `Wildspark/Menu.lua`: the `lootrolls` entry in `PAGE_TITLES`, the tab line in `CreateMenu`, and the `pages.lootrolls` block.
5. Restore the row in `Wildspark/Diag.lua` if you want the module in the self-check page.

The module also needs the `WILDLOOTROLLS_*` locale keys. They are still in `Wildspark/Locales/*.lua`.
