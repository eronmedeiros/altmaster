# Changelog

## 1.0.4 - 2026-12-25

- "Reagents from Other Characters" is now called **Reagents from All Characters**, since the totals include the logged-in character.
- Characters tab and window total: amounts start at the highest coin that is not zero (`11c` instead of `0g 00s 11c`) and no longer have leading zeros (`2g 0s 3c` instead of `2g 00s 03c`).

## 1.0.3 - 2026-12-24

- Fixed a Lua error ("attempt to index local 'color', a secret table value") when pressing Shift with a creature or map pin tooltip open.

## 1.0.2 - 2026-12-23

- **Respec cost**: the Talents and Legacy windows show how much gold the next respec will cost, and the Characters tab has a Respec column next to each of them (can be hidden in the options). Prices start as an estimate (`~`) and are corrected with the real price when the class trainer asks to confirm a respec.

## 1.0.1 - 2026-12-22

- **Mail**: an arrow in the "To:" box of the Send Mail tab lists your other characters of the same realm and faction, the last one you mailed first.
- Files reorganized into Core, UI, Windows and Integrations folders.

## 1.0.0 - 2026-12-21

First public release.

- **Characters**: level, XP and rested XP (time until fully rested), gold, location, last login, mail waiting, talents, Legacy and transmog for every character.
- **Professions**: profession levels, and the profession window of offline characters rebuilt from their saved recipes (filters, reagents, Track Recipe, Auctionator prices).
- **Reagents from Other Characters**: reagent totals over all characters, in AltMaster's and in the game's profession window.
- **Inventory**: bags, bank, mail, auctions and equipped items of every character, with search across all alts.
- **Guild Bank**: every tab, as last seen by any character of the guild.
- **Character Info, Talents and Legacy windows** for any character.
- **Tooltips**: who owns an item (the top owner and "+N"; hold Shift for the full list) and recipe status per character.
- **World map**: the other characters' faces where each one was last seen.
- Options in the game's Options window and in the Settings side tab: each module (General, Professions, Inventory, Guild Bank) can be turned off, each Characters tab column can be hidden, and each window has its own scale.
