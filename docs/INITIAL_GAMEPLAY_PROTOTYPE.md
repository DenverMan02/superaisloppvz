# Initial gameplay prototype

This prototype uses a **tiered fusion loop**. The seed bank offers three Tier 1 base plants: Peashooter, Sunflower, and Wall-nut. Repeater, Gatling Pea, Twin Sunflower, Sun Tower, Solar Pea, and the Wall-nut hybrids are created through fusion rather than selected as ordinary seed packets.

## Seed packets and fusion recipes

| Tier | Pea line | Sun line | Nut line |
| --- | --- | --- | --- |
| 1 | Peashooter | Sunflower | Wall-nut |
| 2 | Repeater = Peashooter + Peashooter; Solar Pea = Peashooter + Sunflower; Pea-nut = Peashooter + Wall-nut | Twin Sunflower = Sunflower + Sunflower; Sunflower Seeds = Sunflower + Wall-nut | Tall-nut = Wall-nut + Wall-nut |
| 3 | Gatling Pea = Repeater + Repeater; Three-nut = Tall-nut + Pea-nut | Sun Tower = Twin Sunflower + Twin Sunflower | Jugger-nut = Tall-nut + Tall-nut |

To fuse, drag one plant and drop it directly onto another, or select a seed packet and click an existing plant to attempt a fusion using that seed. Self-fusion recipes require two identical plants of the same tier. Cross-species recipes are individually defined above; either drag direction works, and all other unlisted pairs are rejected. Drag fusion consumes the dragged plant and upgrades the receiving plant without an extra sun cost. Direct seed fusion charges the seed packet's normal sun cost and starts its recharge. Every resulting fusion starts at full health.

## Included prototype systems

- Three seed packets: Peashooter (100 sun), Sunflower (50 sun), and Wall-nut (50 sun). Packets cannot be selected while their cost is greater than the current sun supply; unaffordable cards are dimmed.
- Click-to-place on the configurable lawn. Seed packet selection toggles off when the same card/number is pressed again and clears automatically when its packet is used or enters recharge.
- Direct seed fusion: with a packet selected, click an existing plant (or its occupied tile) to attempt a recipe fusion without dragging.
- Repeater (one head with a single nozzle) fires a two-pea volley, while Gatling Pea (the Repeater design with a helmet and four-port muzzle) fires a four-pea volley; each volley uses one shooting animation. Multi-head flower production is also unlocked through fusion.
- Wall-nut, Tall-nut, and Jugger-nut defensive forms. The nut family has no stem and visibly loses shell chunks at 50% and 25% health remaining.
- Sunflower Seeds: a Wall-nut/Sunflower hybrid that produces a 25-sun pickup for each 25% of its maximum health lost.
- Pea-nut: a Wall-nut/Peashooter hybrid with 1550 prototype health and 30-damage shots. It fires simultaneously from both muzzles, only acquires targets within four tiles, and its projectiles despawn after four tiles.
- Three-nut: a Tall-nut/Pea-nut hybrid with three heads that launch a three-pea volley in one shooting animation and the same four-tile range restriction.
- Solar Pea cross-fusion: combine a Peashooter and Sunflower. It fires a normal pea for six shots, then a Solar Pea on the seventh; a Solar Pea projectile creates one 25-sun pickup when it hits a zombie.
- Pea projectiles and three lane-following zombie variants: Basic, Conehead, and Buckethead. They bite blocking plants and end the run if they reach the house. Cone and bucket armor absorb pea damage before the underlying 200-health zombie; headgear disappears when its armor is destroyed.
- Clickable sun pickups and plant-based sun production. Plant-produced sun drops vertically while keeping its emitter X position; its tile determines the landing row. Solar Pea sun instead lands near the projectile impact on the nearest lawn tile. Pickups despawn after 15 seconds.
- During daytime levels, a 25-sun pickup falls from the sky onto a random tile every 10 seconds. Set the battlefield's `is_night_level` property to disable sky-generated sun in night levels.
- Pause freezes the SceneTree while leaving the battlefield input and HUD responsive; gameplay plants, zombies, projectiles, and sun pickups are pausable.
- Sun Tower produces two 25-sun pickups and one 50-sun pickup, then attracts and automatically collects sun whose landing tiles are within its centered 3x3-cell area. Pickups land first, then fly to the tower.
- Seed packet recharge: Peashooter and Sunflower 5 seconds; Wall-nut 20 seconds. The HUD shows the remaining recharge time.
- Procedural placeholder drawings; no imported sprites or art packs.
- Keyboard shortcuts 1, 2, and 3 toggle seed selection, Escape deselects the current tool, F2 toggles the debug zombie spawner, and R restarts after game over. HUD buttons toggle normal/1.5x speed, pause/resume the game, and select the shovel; the shovel removes one clicked plant without a sun refund, then deselects itself. The debug panel spawns Basic, Conehead, or Buckethead Zombies immediately in random lanes.
- First zombie arrives after 30 seconds. Subsequent spawn intervals begin at 24 seconds and shorten gradually as the run continues, down to a 12-second minimum.
- The garden scene frames the lawn with a house on the left and a road on the right. These are procedural placeholders.

## Temporary prototype tuning

These are playtest defaults, not locked balance:

- Peashooter: 100 sun; one 20-damage pea per attack.
- Repeater: launches a two-pea volley in one shooting animation.
- Gatling Pea: launches a four-pea volley in one shooting animation.
- Solar Pea: normal pea shots except every seventh shot is a Solar Pea; the special projectile creates 25 sun on a zombie hit.
- Sunflower: 50 sun; one 25-sun pickup about every 12 seconds.
- Twin Sunflower: two separate 25-sun pickups about every 6 seconds (one per head).
- Sun Tower: two 25-sun pickups and one 50-sun pickup about every 10 seconds (one per head).
- Basic zombie: 200 health, 24 pixels/second, and 60 damage every 0.85 seconds while biting.
- Conehead zombie: 200 base health plus 360 cone armor (560 total durability).
- Buckethead zombie: 200 base health plus 1100 bucket armor (1300 total durability).
- Spawn mix: Basic only for the first 60 seconds; a 30% Conehead chance from 60–120 seconds; then 55% Basic, 30% Conehead, and 15% Buckethead.
- Wall-nut family maximum health placeholders: Wall-nut 1200, Tall-nut 1900, Jugger-nut 2800, Sunflower Seeds 1400, Pea-nut 1550, and Three-nut 2300.
- Repeater and Gatling Pea volley projectiles are spaced farther apart for visibility.
- Pea-nut and Three-nut are shifted slightly upward to keep their full silhouettes within their tile.
- Damaged nut polygons are triangulated before filling, keeping shell color visible around transparent missing sections.
- Conehead and Buckethead headgear is lowered and made taller so it covers the upper part of the zombie face slightly.
- Wall-nut damage states at 50% and 25% health use irregular, transparent notches built into the shell contour. No tile-colored overlay is painted over the nut.
- Starting sun: 150.

The board defaults to 5 lanes by 9 columns and reserves side margins for the house and road. The garden backdrop is drawn procedurally with a coordinated grass palette. Plant and zombie visuals remain temporary placeholders and are expected to receive a dedicated design pass.

## Still open

- Final costs, cooldowns, damage, production rates, and zombie balance.
- Whether Tier 3 plants can fuse into anything else, and the wider fusion recipe table.
- The Sun Tower's final identity and ability.
- The elemental matchup chart and each species' final element assignment. Elements remain empty until the chart is agreed.
- Waves, further zombie types beyond Basic/Conehead/Buckethead, projectile special effects, and win conditions.
- Final balancing of the Wall-nut family health values, Sunflower Seeds damage-to-sun threshold, and nut-shooter damage/range.
