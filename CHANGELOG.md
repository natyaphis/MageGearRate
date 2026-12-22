# Changelog

## 1.0.2

- Restrict tooltip scores to equippable gear and identify items from their hyperlinks.
- Add a saved setting to show scores for all items when desired.

## 1.0.1

- Retry score after item data loads
- Remove rejected tooltip script hook
- Show scores on item comparison tooltips
- Fix spell rating score conversions
- Fix Forever item tooltip scoring hook

## 1.0.0

- Maintenance update.

## Unreleased

- Initial MageGearRate addon.
- Use Forever's TooltipDataProcessor for item scoring, with legacy tooltip hooks as a fallback.
- Convert hit, critical strike, and haste rating into spell-stat percentages before applying their score weights.
- Read the correct arcane and fire spell-damage stat keys.
- Show the score on both item tooltips and all standard item comparison tooltips, including chat-link comparisons.
- Remove an unsupported tooltip script hook that caused addon initialization errors in Forever.
- Request uncached item data and retry scoring so item tooltips can show their score once stats load.
