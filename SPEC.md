# ForeverBiSPlanner — Tooltip-first redesign

## Item scoring
- Score any item dynamically from native game item data and English tooltips, without requiring a manually curated item catalog. Cache discovered data; handle missing data without inventing stats.
- Preserve the original game tooltip. Attach a separate compact tooltip below it showing active profile, item score, and signed point and percentage difference versus equipped gear (e.g. ▲ +16.5 pts (+22%) vs equipped). Green for upgrades, red for downgrades, gray for equal. Handle zero baseline and multiple eligible slots correctly.
- Include gained/lost set bonuses in replacement comparisons. Shift reveals detailed breakdown. Custom flat points for unique effects and trinkets.

## Native Character Info
- Display the total equipped score as a small gold numeric label next to the lower trinket slot in the native Character Info panel (C). No surrounding frame or Total Score caption.
- Hover reveals breakdown. Refresh on equipment, profile, weight, effect and set rule changes. Include all equipped items, custom effects and active set bonuses exactly once.

## Addon UI
- Gear: all equipment slots, real native item icons for every item (not only sets), quality-colored names, item scores, original item tooltips, equipped import and item replacement. Show total near trinkets.
- Weights: independent editable profiles per class/spec; persistent SavedVariables. Preserve existing profiles and weights on migration.
- Set Bonuses: class selector for all nine classes, tier selector T0/T0.5/T1, set/spec variant selector, real native item icons and item tooltips, piece thresholds and editable bonus values. Automatically score raw-stat bonuses using active weights; allow manual values for special effects and overrides.
- Plans: retain optional Pre-Raid/Tier 1 planning and independent variants, secondary to dynamic item scoring.

## Data
- Ship a complete verified set membership and bonus catalog for T0, T0.5 and T1 for every Forever class and applicable spec variant. Verify against Forever-specific sources, record provenance and identify gaps explicitly. Do not silently substitute Classic data. Do not claim completeness until audited.
- Ordinary item stats should be discovered dynamically rather than manually maintained. Use actual game textures, not generic icon placeholders.

## Validation
- Verify client API compatibility on Forever 1.60.1 before selecting hooks or frame names. Preserve original tooltip behavior and avoid duplicate overlays.
- Test scoring, set thresholds, replacement deltas, unique constraints, zero baselines, saved profile migration and cache behavior. Live-test native Character Info, tooltip placement and icons; offline tests alone do not establish UI compatibility.
- This document specifies the agreed target behavior, not implemented functionality.
