# Forever BiS Planner

A small, standalone, open-source gear planner for World of Warcraft: Forever (1.60.1).
It is not a fork of BiS-Tooltip and does not require Pawn. It can coexist with other tooltip addons.

## Installation

Copy the `ForeverBiSPlanner` folder into `World of Warcraft/_forever_/Interface/AddOns/`, restart the client, and run `/fbp`.
If the addon fails to load, enable script errors with `/console scriptErrors 1` and report the error.

## How to use

A profile says what each stat is worth to you. Every specialization of your class has a ready one. Press **+** to add your own: pick a class and a specialization to start from. The Weights page says where the starting numbers come from; change any of them, and the name. A profile for another class shows that class's items and sets. Profiles are the buttons at the top. Right-click one to rename or delete it; each specialization keeps at least one, so its last profile can only be renamed.

- **Gear**: a paper doll with your equipped items and the total ◆ under the lower trinket. The bar under a slot shows how close the item is to the best one. Click a slot to see what your item's score is made of and which items in the game are better for you, with the gain, the score and where to get them. Click an item to try it on; *Back to equipped* undoes that. *Find any item* searches by name, ID or link.
- **Weights**: the value of each stat, saved as you type. Crit, hit, haste, expertise, dodge, parry and block are per percentage point.
- **Sets**: the T0, T0.5, T1 and PvP sets of your faction made for the role of your profile, plus any other set you wear a piece of. Click a set to see it on your character. An orange number is what your weights say a bonus is worth. Type your own to use it instead; clear the field to go back.

Hovering an item shows a small card under its tooltip: its score, the difference to what you wear, and the specializations of all classes that have it in their top ten, with the place and, in brackets, the share of the best item's score (*BiS* is the best one; for rings and trinkets, the best two). If wearing the item breaks or completes a set bonus, the card says so. Your own profile uses your weights, the others use the starting weights. The card inside the addon shows how far an item is behind the best one. Character Info (C) shows the total of your equipped gear under the lower trinket; an asterisk means an item could not be read. It is scored with the profile of your active talents.

*Primary* and *Secondary* at the top right show which profile goes with each of your talent sets; the green dot marks the active one. By default it is the specialization with the most talent points. The addon asks once when you first open it: keep *By talents* or choose a profile yourself. Click *Primary* or *Secondary* to change it later. A chosen profile stays until those talents move to another specialization. When you switch talents in the game, the profile and all numbers follow. The profile buttons at the top left only show a profile; they do not change your talents or the total in Character Info.

### Formula

```
item  = sum(stat * weight) + average effect * weight + weapon DPS * weight
total = sum(items) + reached set bonuses (stats * weights + average effect * weight)
```
Your own points for an effect or a set bonus replace its calculated value.


- A use effect counts as bonus × duration ÷ cooldown.
- A "chance on ..." effect assumes one cast or hit every 2 seconds.
- Damage from use and proc effects counts as average damage per second (*Effect DPS*), and restored mana as mana per 5 seconds. Proc rates are from wowsims/forever. Resistances, critical strikes and extra damage to one creature type are ignored.
- Other effects, such as absorbs or effects against one creature type, are marked and worth 0 until you enter points.
- Set bonuses that change an ability, such as a shorter cooldown, cannot be calculated either. They show *?* on the Sets page, and items that break them say so, until you enter points. Enter 0 for the ones that do not matter to you.

An item's own score never includes set bonuses, but gains do. Scores are only comparable within one profile.

## Limits

- Starting weights are estimates. Most come from wowsims/forever. Mages, warlocks, Holy Paladin and Restoration Shaman have no weights there and use results published by Swing Timer and BisBeard; their haste is partly an estimate. Restoration Druid uses the author's own numbers.
- Enchants are not scored. Items with a random suffix are ranked without it.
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

```sh
lua tests/core_test.lua
UI_TEST_CLASS=MAGE lua tests/ui_smoke_test.lua
```

Update the item database with `python3 tools/build_items.py path/to/wowsims-forever`, the PvP sets with `python3 tools/build_sets.py path/to/wowsims-forever`, using a checkout of wowsims/forever, and the window textures with `python3 tools/build_media.py` (needs Pillow).

The core tests can also run via `python3 tests/run_lua.py` on Linux with liblua5.4 installed.

## GitHub Actions and CurseForge

Pull requests and pushes to main run Lua tests and build a ZIP. Only version tags upload files.
Create the WoW project in CurseForge first. In GitHub Settings → Secrets and variables → Actions, configure:

- Repository secret `CF_API_TOKEN` with a CurseForge author upload token.
- Repository variable `CF_PROJECT_ID` with the numeric project ID.
- Optional repository variable `CF_GAME_VERSION_ID` with the numeric ID for Forever 1.60.1 from the CurseForge WoW game versions API. Verify the Forever game flavor first. The TOC interface number is not a CurseForge ID. Without an override, publishing requires exactly one matching version ID. Unsupported versions block the upload.

Update CHANGELOG.md and the TOC version on main before tagging. Restrict creation of v* tags to trusted maintainers.
For the first alpha, run from the tested main commit:

```sh
git tag v0.1.0-alpha
git push origin v0.1.0-alpha
```

Use -beta for beta builds or omit the suffix for stable releases. Check the Actions upload step for the file ID and CurseForge for moderation status. Check existing files before retrying an interrupted upload.
