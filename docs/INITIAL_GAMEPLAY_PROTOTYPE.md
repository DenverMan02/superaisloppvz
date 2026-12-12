# Initial gameplay prototype

This prototype uses a **tiered, same-plant fusion loop**. The seed bank only offers the two Tier 1 plants; Repeater, Gatling Pea, Twin Sunflower, and Sun Tower are created through fusion rather than selected as ordinary seed packets.

## Seed packets and fusion recipes

| Tier | Pea line | Sun line |
| --- | --- | --- |
| 1 | Peashooter | Sunflower |
| 2 | Repeater = Peashooter + Peashooter | Twin Sunflower = Sunflower + Sunflower |
| 3 | Gatling Pea = Repeater + Repeater | Sun Tower = Twin Sunflower + Twin Sunflower |

To fuse, drag one plant and drop it directly onto an identical plant. Both plants must be the same species and tier. The dragged plant is consumed and the receiving plant upgrades in place. Fusion itself costs no additional sun; each original plant was already purchased. Cross-species and cross-tier fusions are rejected. Tier 3 plants have no further fusion recipe yet.

## Included prototype systems

- Two seed packets: Peashooter (100 sun) and Sunflower (50 sun).
- Click-to-place on the configurable lawn.
- Repeater (one head with a single nozzle and a two-pea burst) and Gatling Pea (an armored one-head design with a four-port muzzle and a four-pea burst) attack patterns, plus multi-head flower production, unlocked through fusion.
- Pea projectiles and a basic zombie that walks down a lane, bites a blocking plant, and ends the run if it reaches the house.
- Clickable sun pickups and plant-based sun production.
- Procedural placeholder drawings; no imported sprites or art packs.
- Keyboard shortcuts 1 and 2 for seed selection, Escape to deselect, and R to restart after game over.
- First zombie arrives after 30 seconds; subsequent zombies arrive every 24 seconds.
- The garden scene frames the lawn with a house on the left and a road on the right. These are procedural placeholders.

## Temporary prototype tuning

These are playtest defaults, not locked balance:

- Peashooter: 100 sun; one 20-damage pea per attack.
- Repeater: two peas in a short burst.
- Gatling Pea: four peas in a short burst.
- Sunflower: 50 sun; one 25-sun pickup about every 12 seconds.
- Twin Sunflower: two separate 25-sun pickups about every 6 seconds (one per head).
- Sun Tower: three separate 50-sun pickups about every 10 seconds (one per head).
- Basic zombie: 200 health, 24 pixels/second, and 60 damage every 0.85 seconds while biting.
- Starting sun: 150.

The board defaults to 5 lanes by 9 columns and reserves side margins for the house and road. The garden backdrop is drawn procedurally with a coordinated grass palette. Plant and zombie visuals remain temporary placeholders and are expected to receive a dedicated design pass.

## Still open

- Final costs, cooldowns, damage, production rates, and zombie balance.
- Whether Tier 3 plants can fuse into anything else, and the wider fusion recipe table.
- The Sun Tower's final identity and ability.
- The elemental matchup chart and each species' final element assignment. Elements remain empty until the chart is agreed.
- Waves, additional zombie types, projectile special effects, and win conditions.
