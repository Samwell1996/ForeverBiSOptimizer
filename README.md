# Forever BiS Planner

A small, standalone, open-source gear planner for World of Warcraft: Forever (1.60.1).
It is not a fork of BiS-Tooltip and does not require Pawn. It can coexist with other tooltip addons.

## Installation

Copy the `ForeverBiSPlanner` folder into `World of Warcraft/_forever_/Interface/AddOns/`, restart the client, and run `/fbp`.
If the addon fails to load, enable script errors with `/console scriptErrors 1` and report the error.

## How to use

- Pick **Pre-Raid** or **Tier 1**. The profile button cycles through profiles within the phase. Enter a name and click **Duplicate profile** to make an independent variant.
- **Gear**: choose a slot, view its candidates, add an item by ID/link, choose your planned piece, or import equipped gear. The list is ranked by how much changing that slot improves the current plan; the calculation includes set bonuses.
- **Plans**: inspect saved variants in the selected phase. Tier 1 starts with Grovekeeper five-piece and the five non-set alternatives discussed for Resto Druid. Scores are comparable only under the same weights and bonus rules.
- **Weights**: change and save numerical weights independently in each profile. Crit/haste are per percentage point, not rating.
- **Set bonuses**: create/select a set, paste comma-separated member item IDs, enter the required number of pieces and the bonus's point value. Cumulative mode sums each unlocked threshold once; highest mode counts only the highest reached threshold. The seeded Grovekeeper +10 Spirit and +26 Healing automatically follow your weights unless overridden.
- Select an item and use **Effect +** to assign its custom flat points for a proc, use effect, or special ability; this is independent of its raw base stats.
- Saved plans, weights, item snapshots and bonus rules persist across reloads in account-wide SavedVariables.

### Formula

```
item value = sum(stat amount * profile weight) + custom item effect points
plan value = sum(item values) + unlocked set bonuses
upgrade delta = candidate plan value - current plan value
```

A set bonus is never charged per item. Set piece IDs are counted once. Unique items and mutually exclusive groups are checked against the selected plan. Slot replacement updates both raw stats and bonus value.

Default Resto Druid weights: Healing 1; Spirit 1.5; MP5 2; Intellect 0.7; Stamina 0.2; Crit 10 / %; Haste 7 / %. Other weights default to 0. These are configurable estimates, not measured HPS.

## Scope of v0.1

- A curated starter catalog, **not an exhaustive item database or definitive BiS list**. The Tier 1 catalog includes the pre-raid candidates for convenience. Corehound Belt and raid reputation rings appear in Tier 1 rather than strict pre-raid.
- Initial Grovekeeper Raiment pieces and rules are based on the Forever version of item set 2112. The 3-piece and 5-piece special effects default to zero until you assign a value. Feralheart membership is a starter subset; add other IDs as needed.
- Comparison is relative to the selected plan; it is **not** an exhaustive global set optimization. Build two variants and compare their totals using the same weights.
- Item data comes from a small verified base catalog and English item tooltips. Unknown or unsupported lines, randomized suffixes, non-healer stats, language localization, enchanted variants and conditional effects are not comprehensively covered. One saved snapshot per item ID per profile.
- Seeded proc-only effects may have zero raw points, which does not mean they are useless. Assign effects manually. Custom input is deliberately supported instead of inventing weights for unique effects.
- UI and WoW-specific APIs require live testing on Forever. Offline tests validate the scoring engine; this is an initial alpha.

## Data references

- [Forever item database](https://www.wowhead.com/forever/items)
- [Grovekeeper Raiment](https://www.wowhead.com/forever/item-set=2112)
- [Restoration pre-raid item candidates](https://www.neverff.com/wow-forever/bis/druid/restoration)
- [Forever API reference](https://github.com/tjagithub/forever-addons/blob/main/docs/forever-reference.md)

Item names and stat numbers are factual reference data; no other addon's implementation or UI assets are included.

## Development

```sh
lua tests/core_test.lua
```

The test suite can also run via `python3 tests/run_lua.py` on Linux with liblua5.4 installed.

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
