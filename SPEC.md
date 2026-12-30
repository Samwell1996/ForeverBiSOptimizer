# ForeverBiSPlanner specification

## Item scoring
- Score items from native game data and English tooltips. Never invent stats.
- One line in the original item tooltip: an orange Item Score. Shift adds the comparison with equipped gear, including set bonus changes.
- Users give points to procs, use effects and set bonuses.

## Native Character Info
- The equipped total in orange next to the lower trinket, with a breakdown on hover.

## Addon UI
- Minimal: three pages (Gear, Weights, Sets). Every profile is a button at the top; "+" adds one.
- The paper doll stays on the left on every page, laid out like Character Info.
- Gear: items for the selected slot. Weights: only stats the class can use. Sets: click a set to see it on the character, with points for each bonus.
- Everything saves immediately. The profile follows class and talents until the user picks one.

## Data
- Ship a complete verified set membership and bonus catalog for T0, T0.5 and T1 for every Forever class and applicable spec variant. Verify against Forever-specific sources, record provenance and identify gaps explicitly. Do not silently substitute Classic data. Do not claim completeness until audited.
- Ordinary item stats should be discovered dynamically rather than manually maintained. Use actual game textures, not generic icon placeholders.

## Validation
- Verify client API compatibility on Forever 1.60.1 before selecting hooks or frame names. Preserve original tooltip behavior and avoid duplicate overlays.
- Test scoring, set thresholds, replacement deltas, unique constraints, zero baselines, saved profile migration and cache behavior. Live-test native Character Info, tooltip placement and icons; offline tests alone do not establish UI compatibility.
- This document specifies the agreed target behavior, not implemented functionality.
