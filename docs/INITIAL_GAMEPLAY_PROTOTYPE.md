# Initial gameplay prototype

This prototype uses a **tiered fusion loop**. The seed bank offers the two Tier 1 base plants; Repeater, Gatling Pea, Twin Sunflower, Sun Tower, and Solar Pea are created through fusion rather than selected as ordinary seed packets. Solar Pea is the first specifically approved cross-species recipe.

## Seed packets and fusion recipes

| Tier | Pea line | Sun line |
| --- | --- | --- |
| 1 | Peashooter | Sunflower |
| 2 | Repeater = Peashooter + Peashooter; Solar Pea = Peashooter + Sunflower (cross-fusion) | Twin Sunflower = Sunflower + Sunflower |
| 3 | Gatling Pea = Repeater + Repeater | Sun Tower = Twin Sunflower + Twin Sunflower |

To fuse, drag one plant and drop it directly onto another. Self-fusion recipes require two identical plants of the same tier. The one approved cross-species exception is Peashooter + Sunflower = Solar Pea; either drag direction works. All other unlisted pairs are rejected. The dragged plant is consumed and the receiving plant upgrades in place. Fusion itself costs no additional sun; each original plant was already purchased. Tier 3 plants have no further fusion recipe yet.

## Included prototype systems

- Two seed packets: Peashooter (100 sun) and Sunflower (50 sun).
- Click-to-place on the configurable lawn.
- Repeater (one head with a single nozzle and a two-pea burst) and Gatling Pea (the Repeater design with a helmet and four-port muzzle) attack patterns, plus multi-head flower production, unlocked through fusion.
- Solar Pea cross-fusion: combine a Peashooter and Sunflower. It fires a normal pea for six shots, then a Solar Pea on the seventh; a Solar Pea projectile creates one 25-sun pickup when it hits a zombie.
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
- Solar Pea: normal pea shots except every seventh shot is a Solar Pea; the special projectile creates 25 sun on a zombie hit.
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
