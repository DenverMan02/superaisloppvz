# Initial gameplay prototype

This branch adds the first playable gameplay layer to the procedural battlefield.

## Included

- Six selectable plant packets: Peashooter, Repeater, Gatling Pea, Sunflower, Twin Sunflower, and Sun Tower.
- Click-to-place controls on the existing configurable lawn.
- Pea projectiles and a basic zombie that walks down a lane, bites a blocking plant, and ends the run if it reaches the house.
- Clickable sun pickups and plant-based sun production.
- Procedural plant and zombie drawings; no imported sprites or art packs.
- Keyboard shortcuts 1-6 for packet selection, Escape to deselect, and R to restart after game over.

## Temporary prototype tuning

These values are intentionally easy to change and have not been treated as final balance:

| Plant | Sun cost | Prototype behavior |
| --- | ---: | --- |
| Peashooter | 100 | One 20-damage pea per attack |
| Repeater | 200 | Two peas in a short burst |
| Gatling Pea | 300 | Four peas in a short burst |
| Sunflower | 50 | 25 sun about every 12 seconds |
| Twin Sunflower | 150 | 25 sun about every 6 seconds |
| Sun Tower | 250 | 50 sun about every 10 seconds |

The basic zombie starts with 200 health, moves at 24 pixels/second, and deals 60 damage every 0.85 seconds while biting a plant. The player starts with 150 sun. These are playtest defaults, not locked design decisions.

## Still open

- Exact costs, firing/production rates, zombie health/speed, and starting sun.
- The Sun Tower's final identity and ability.
- The elemental matchup chart and each species' final element assignment. The new plant script exposes an elements field but leaves it empty until the chart is agreed.
- The exact plant fusion interaction and broader recipe table. The seed bank currently makes the six requested plants directly selectable as a prototype convenience; this is not a claim that every combination or tier progression is finalized.
- Waves, additional zombie types, projectile special effects, and win conditions.
