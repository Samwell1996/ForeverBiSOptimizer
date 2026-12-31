# Forever BiS Optimizer specification

## Item scoring
- Score items from the built-in database; items missing from it are read from English tooltips. Never invent stats.
- Use and proc effects count by their average stats, damage and mana. Users give points to effects that do not translate into stats, and to set bonuses.
- Never change the original item tooltip. A card below it shows the score, the difference to equipped gear and the specializations that have the item in their top ten. It also says when the item breaks a set bonus.

## Native Character Info
- The equipped total in orange with the ◆ symbol under the lower trinket, with a breakdown on hover.

## Addon UI
- Minimal: three pages (Gear, Weights, Sets). Every profile is a button at the top; "+" adds one.
- Every specialization of the class gets a ready profile, before "+". The last profile of a specialization cannot be deleted. Without a profile, no scores are shown, only the specializations that want an item.
- The paper doll stays on the left on every page, laid out like Character Info.
- Gear: the item in the selected slot, better items for it, and search. Weights: only stats the class can use. Sets: click a set to see it on the character, with points for each bonus.
- Everything saves immediately.

## Data
- Ship a complete verified set membership and bonus catalog for T0, T0.5 and T1 for every Forever class and applicable spec variant. Verify against Forever-specific sources, record provenance and identify gaps explicitly. Do not silently substitute Classic data. Do not claim completeness until audited.
- The item database is generated from wowsims/forever and holds only the items of the live game, without raids that are not in Forever. Use actual game textures, not generic icon placeholders.

## Validation
- Verify client API compatibility on Forever 1.60.1 before selecting hooks or frame names. Preserve original tooltip behavior and avoid duplicate overlays.
- Test scoring, set thresholds, replacement deltas, unique constraints, zero baselines, saved profile migration and cache behavior. Live-test native Character Info, tooltip placement and icons; offline tests alone do not establish UI compatibility.
- This document specifies the agreed target behavior, not implemented functionality.
