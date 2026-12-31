# Working on Forever BiS Planner

## Tests

```sh
lua tests/core_test.lua
UI_TEST_CLASS=MAGE lua tests/ui_smoke_test.lua
```

The core tests can also run via `python3 tests/run_lua.py` on Linux with liblua5.4 installed. The tests use a stand-in for the game client, so changes to the window still need a check in game.

`tests/load_addon.lua` loads the files in the order of the TOC, so a new file only has to be added there.

## Where things are

Each folder only uses the ones above it. Every file adds one table to the addon's namespace, `NS`. `Util.lua` and `Cache.lua` are for all of them.

| Folder | What it does |
| --- | --- |
| `Game/` | Facts of the game: classes, stats, slots, and who the items are for (`Context`) |
| `Data/` | Items, sets and starting weights, and how to look them up |
| `Model/` | What gear is worth: score of an item, caps, set bonuses, a whole outfit; profiles and saved data |
| `Search/` | Item lists, upgrades and the BiS outfits. Long searches run a little in every frame (`Background`) |
| `Client/` | Everything that asks the game client: tooltips, talents, worn gear |
| `UI/` | The window, one file per page, and the tooltip card |
| `Main.lua` | Events and slash commands |

`Client/TooltipParser.lua` does not ask the client for anything and loads before `Data/`.

## Updating the data

With a checkout of [wowsims/forever](https://github.com/wowsims/forever):

- `python3 tools/build_items.py path/to/wowsims-forever` writes the item database, `Data/ItemData.lua`, and the enchants, `Data/EnchantData.lua`. Items without a source are not suggested; add it to `SOURCES` in the script if you know it.
- `python3 tools/build_sets.py path/to/wowsims-forever` writes the PvP sets and the small sets, `Data/PvpSets.lua`.
- `python3 tools/build_media.py` writes the window textures (needs Pillow).

### Numbers from the simulator

`tools/simulator.patch` adds commands to the simulator's `wowsimcli`; how to apply and build it is described in `tools/sim_trinkets.py`. `fbprun jobs.json` runs a character with other items or bonus stats, and other enchants (`Enchants`), and can switch off the effect of one item (`Mute`) or all set bonuses but one (`Only`, `Upto`). What was measured with it:

- `tools/trinket_dps.json`: trinket effects, by `tools/sim_trinkets.py`.
- `tools/item_dps.json`: effects of other items, the DPS with the effect minus the DPS without it. A name that ends in `Off` is for the off hand.
- `tools/enchant_dps.json`: enchants that work by chance, in the same way.
- `tools/set_dps.json`: set bonuses that are no plain stats, the DPS with the bonus minus the DPS with one step less.
- `caps` in `Data/Specs.lua`: hit and expertise added one percent at a time until the DPS stops growing.
- `weights` and `weapon` in `Data/Specs.lua`: stats added one by one at the caps, and a fit over every weapon of the level cap.

## Releases

Pushes to main and pull requests run the tests and build a ZIP. A release needs no tag by hand:

1. Describe the changes in CHANGELOG.md under `## 0.4.0`.
2. Set `## Version: 0.4.0` in the TOC. Use `0.4.0-beta` or `0.4.0-alpha` for a test version; its notes are the ones of `0.4.0`.
3. Push to main.

If the version has no tag yet and the tests pass, the workflow uploads the ZIP to CurseForge, then creates the tag and a GitHub release with the same file and notes. A failed run can be repeated; if it stopped after "Uploaded CurseForge file", delete that file on CurseForge first. New files wait for CurseForge moderation.

Settings → Secrets and variables → Actions:

- Secret `CF_API_TOKEN`: a CurseForge author upload token.
- Variable `CF_PROJECT_ID`: the numeric project ID.
- Optional variable `CF_GAME_VERSION_ID`: the numeric CurseForge ID of WoW 1.60.1, needed only if the name matches several.

Actions → Test and release → *Run workflow* tests everything and checks these settings without publishing.
