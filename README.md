# Forever BiS Planner

A small, standalone, open-source gear planner for World of Warcraft: Forever (1.60.1).
It is not a fork of BiS-Tooltip and does not require Pawn. It can coexist with other tooltip addons.

## Installation

Copy the `ForeverBiSPlanner` folder into `World of Warcraft/_forever_/Interface/AddOns/`, restart the client, and run `/fbp`.
If the addon fails to load, enable script errors with `/console scriptErrors 1` and report the error.

## How to use

A profile says what each stat is worth to you. Every specialization of your class has a ready one. Press **+** to add your own: pick a class and a specialization to start from. The Weights page says where the starting numbers come from; change any of them, and the name. A profile for another class shows that class's items and sets. Profiles are the buttons at the top. Right-click one to rename or delete it; each specialization keeps at least one, so its last profile can only be renamed.

- **Gear**: a paper doll with your equipped items and the total ◆ under the lower trinket. The bar under a slot shows how close the item is to the best one. Click a slot to see what your item's score is made of and which items in the game are better for you, with the gain, the score and where to get them. The dot on a slot is about its enchant: green for the best one, orange for a weaker one, red for none; the card says which one is best and where it comes from. *Find any item* searches by name, ID or link.
- **Weights**: the value of each stat. Press **Apply** to use what you typed; the BiS outfits are then worked out again. Crit, hit, haste, expertise, dodge, parry and block are per percentage point.
- **Sets**: the T0, T0.5, T1 and PvP sets of your faction made for the role of your profile, plus any other set you wear a piece of, such as Devilsaur Armor or Dal'Rend's Arms. Click a set to see it on your character. An orange number is what your weights say a bonus is worth. Type your own to use it instead; clear the field to go back.
- **BiS**: three outfits to aim for, shown on your character. *Your BiS* has the highest total with set bonuses and is the 100% that your gear is measured against; its items count as 100% on the Gear page even if another one is better alone. *With T1 set* is the best outfit with the complete T1 bonus. *Raw stats* takes the best item of every slot and ignores sets. Under each item is the enchant to put on it. Click an item to see its alternatives.

Hovering an item shows a small card under its tooltip: its score, the difference to what you wear, and the specializations that have it in their top ten, grouped by class, with the place and, in brackets, the share of the best item's score (*BiS* is the best one; for rings and trinkets, the best two). If wearing the item breaks or completes a set bonus, the card says so. Your own profile uses your weights, the others use the starting weights. The card inside the addon shows how far an item is behind the best one. Character Info (C) shows the total of your equipped gear under the lower trinket; an asterisk means an item could not be read. It is scored with the profile of your active talents.

*Primary* and *Secondary* at the top right show which profile goes with each of your talent sets; the green dot marks the active one. By default it is the specialization with the most talent points. The addon asks once when you first open it: keep *By talents* or choose a profile yourself. Click *Primary* or *Secondary* to change it later. A chosen profile stays until those talents move to another specialization. When you switch talents in the game, the profile and all numbers follow. The profile buttons at the top left only show a profile; they do not change your talents or the total in Character Info.

### Formula

```
item  = sum(stat * weight) + effect + weapon (DPS * weight + damage of one swing * weight)
total = sum(items) + enchants + reached set bonuses - hit and expertise beyond their cap
```
Your own points for an effect or a set bonus replace its calculated value.

The total of what you wear counts the enchants that are really on it. When items are compared, and on the BiS page, each one counts with its best enchant, so a new item does not look worse because yours is already enchanted.

### Where the numbers come from

The 20 damage specializations are based on the [wowsims/forever](https://github.com/wowsims/forever) simulator. It fights a level 63 boss for three minutes, thousands of times, with the talents, rotation and buffs that the specialization usually has:

- **Weights** of stats were compared with the simulator and corrected where they differed.
- **Effects** of trinkets, weapons, idols, totems and librams, and set bonuses that are no plain stats, are worth the DPS they add in the simulator. The weight *Effect DPS* turns it into points. Effects that work only once in 15 to 30 minutes or less often are not counted.
- **Enchants** count by their stats. Those that work by chance, such as Crusader, are worth the DPS they add in the simulator.
- **Weapons** count by their DPS and by the damage of one swing, because abilities hit harder with a slow weapon. What a specialization needs is known, too: two daggers for Assassination, two weapons for Fury, a two-handed one for Arms and Retribution, best a sword for Arms because of its talents. Staves of mages count the scroll they are imbued with, such as Greater Flame. An effect of a weapon counts less in the off hand.
- **Items made for others** are not offered: no strength rings for hunters, no healing swords for warriors.

Checked against the simulator, the gain of the top items in each slot is off by 2 to 7 points for most of these specializations and by up to 15 for the melee ones with the largest numbers. If your talents are unusual, change the weights.

For **healers and tanks** the simulator has no such numbers. Their effects are calculated from the spell data:

- A use effect counts as bonus × duration ÷ cooldown.
- A "chance on ..." effect assumes one cast or hit every 2 seconds.
- Damage from use and proc effects counts as average damage per second (*Effect DPS*), and restored mana as mana per 5 seconds. Proc rates are from wowsims/forever. Resistances, critical strikes and extra damage to one creature type are ignored.
- Other effects, such as absorbs or effects against one creature type, are marked and worth 0 until you enter points.
- Set bonuses that change an ability, such as a shorter cooldown, cannot be calculated for healers and tanks. They show *?* on the Sets page, and items that break them say so, until you enter points. Enter 0 for the ones that do not matter to you.

A two-handed weapon competes with the best one-handed weapon and off hand together, with the enchants of both. While you hold one, every one-handed weapon and off hand is listed with the best other half. Protection Warriors and Paladins need a shield, so two-handed weapons are not offered to them.

### Hit and expertise caps

Hit and expertise are worth nothing beyond their cap. A red minus shows what your gear loses; hover it for the reason. The cap is what your *gear* needs against a raid boss, after the usual talents and raid buffs:

| | Hit | Expertise |
|---|---|---|
| Hunter: Beast Mastery, Marksmanship / Survival | 8% / 5% | |
| Warrior: Arms, Fury | 8% | 6.5% |
| Rogue: Assassination / Combat / Subtlety | 5% / 5% / 6% | 5% / 3% / 4.5% |
| Paladin: Retribution | 5% | 6.5% |
| Shaman: Enhancement / Elemental | 7% / 12% | 6.5% / |
| Druid: Feral / Balance | 6% / 13% | 6.5% / |
| Mage: Arcane, Fire / Frost | 11% / 4.5% | |
| Warlock: Affliction / Demonology / Destruction | 12% / 16% / 11.5% | |
| Priest: Shadow | 12% | |
| Tanks | 8% | 14% |

With two weapons more hit still helps automatic attacks, for another 19%, and counts half. In lists and tooltips an item is worth less for its hit or expertise if the best gear of the specialization reaches the cap anyway.

Bonuses against one creature type or in certain places are shown as *Not counted*.

An item's own score never includes its enchant, set bonuses or caps, but gains and totals do. Scores are only comparable within one profile.

## Limits

- The simulator is a model of the game, and some effects in it still wait for a test in the game. Healers and tanks use published weights. Restoration Druid uses the author's own numbers.
- Items with a random suffix are ranked without it.
- The database holds the items of the live game. Newer items are read from their English tooltip.
- The tests use a stand-in for the game client, so changes to the window still need a check in game.

## Data references

- Item database: [wowsims/forever](https://github.com/wowsims/forever) (MIT)
- Set members and bonuses: [wowsims/forever](https://github.com/wowsims/forever), [evergear](https://github.com/BurnEmDown/evergear), [DungeonQuestAtlas](https://github.com/Pirson-s-Addons/DungeonQuestAtlas), [iteminfo-forever](https://github.com/simsekahmett/iteminfo-forever), [SharpiesGearJudge](https://github.com/Supersharpie/SharpiesGearJudge) and [OneForAll](https://github.com/smoergi/OneForAll_Forever); thresholds checked against the client tables in [UA_Forever](https://github.com/sysrover/UA_Forever)
- Starting weights: [wowsims/forever](https://github.com/wowsims/forever) (MIT), [Swing Timer](https://swingtimer.com/wow-forever/stat-weights/) and [BisBeard](https://forever.bisbeard.com/guides/stat-caps-and-weights)
- [Forever item database](https://www.wowhead.com/forever/items)
- [Grovekeeper Raiment](https://www.wowhead.com/forever/item-set=2112)
- [Restoration pre-raid item candidates](https://www.neverff.com/wow-forever/bis/druid/restoration)
- [Forever API reference](https://github.com/tjagithub/forever-addons/blob/main/docs/forever-reference.md)

Item names and stat numbers are factual reference data; no other addon's implementation or UI assets are included.
The [Manrope](https://github.com/sharanda/manrope) font is included under the SIL Open Font License.

## Development

Running the tests, updating the data and publishing a release are described in [CONTRIBUTING.md](CONTRIBUTING.md).
