# MageGearRate

World of Warcraft Forever addon that displays a spell-power-equivalent item score on the right side of the item name in the tooltip. The score is shown as `X-Y`, where `X` is the weighted sum of supported stats and `Y` is stamina.

## Weights

| Stat | Score per point |
| --- | ---: |
| Spell power / spell damage | 1 |
| Spell hit | 15 per 1% |
| Spell critical strike | 10 per 1% |
| Spell haste | 10 per 1% |
| Spell penetration | 2.3 |
| Intellect | 0.7 |
| Spirit | 0.5 |
| Arcane damage | 0.65 |
| Fire damage | 0.35 |

Hit, critical strike, and haste rating are converted to their spell-stat
percentages using Forever's level-aware combat-rating API before applying the
weights. Other stats do not contribute to `X`. Stamina is shown as `Y`.

## Install

Copy this folder to `World of Warcraft/_forever_/Interface/AddOns/MageGearRate`, then reload the UI.
