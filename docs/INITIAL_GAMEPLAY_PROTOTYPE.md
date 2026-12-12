# Initial gameplay prototype

This prototype uses a **tiered fusion loop**. The seed bank offers four Tier 1 base plants: Peashooter, Sunflower, Wall-nut, and Potato Mine. Repeater, Gatling Pea, Twin Sunflower, Sun Tower, Solar Pea, the Wall-nut hybrids, and the Potato Mine hybrids are created through fusion rather than selected as ordinary seed packets.

## Seed packets and fusion recipes

| Tier | Pea line | Sun line | Nut line | Mine line |
| --- | --- | --- | --- | --- |
| 1 | Peashooter | Sunflower | Wall-nut | Potato Mine |
| 2 | Repeater = Peashooter + Peashooter; Solar Pea = Peashooter + Sunflower; Pea-nut = Peashooter + Wall-nut; Bambazooka = Peashooter + Potato Mine | Twin Sunflower = Sunflower + Sunflower; Sunflower Seeds = Sunflower + Wall-nut; Golden Yukon = Sunflower + Potato Mine | Tall-nut = Wall-nut + Wall-nut; Explode-O-Nut = Wall-nut + Potato Mine | Devastater = Potato Mine + Potato Mine |
| 3 | Gatling Pea = Repeater + Repeater; Three-nut = Tall-nut + Pea-nut | Sun Tower = Twin Sunflower + Twin Sunflower | Jugger-nut = Tall-nut + Tall-nut | Mashed Destruction = Devastater + Devastater |

To fuse, drag one plant and drop it directly onto another, or select a seed packet and click an existing plant to attempt a fusion using that seed. Self-fusion recipes require two identical plants of the same tier. Cross-species recipes are individually defined above; either drag direction works, and all other unlisted pairs are rejected. Drag fusion consumes the dragged plant and upgrades the receiving plant without an extra sun cost. Direct seed fusion charges the seed packet's normal sun cost and starts its recharge. Every resulting fusion starts at full health.

## Included prototype systems

- Four seed packets: Peashooter (100 sun), Sunflower (50 sun), Wall-nut (50 sun), and Potato Mine (25 sun). Packets cannot be selected while their cost is greater than the current sun supply; unaffordable cards are dimmed.
- Click-to-place on the configurable lawn. Seed packet selection toggles off when the same card/number is pressed again and clears automatically when its packet is used or enters recharge.
- Direct seed fusion: with a packet selected, click an existing plant (or its occupied tile) to attempt a recipe fusion without dragging.
- Repeater (one head with a single nozzle) fires a two-pea volley, while Gatling Pea (the Repeater design with a helmet and four-port muzzle) fires a four-pea volley; each volley uses one shooting animation. Multi-head flower production is also unlocked through fusion.
- Wall-nut, Tall-nut, and Jugger-nut defensive forms. The nut family has no stem and visibly loses shell chunks at 50% and 25% health remaining.
- Sunflower Seeds: a Wall-nut/Sunflower hybrid that produces a 25-sun pickup for each 25% of its maximum health lost.
- Pea-nut: a Wall-nut/Peashooter hybrid with 1550 prototype health and 30-damage shots. It fires simultaneously from both muzzles, only acquires targets within four tiles, and its projectiles despawn after four tiles.
- Three-nut: a Tall-nut/Pea-nut hybrid with three heads that launch a three-pea volley in one shooting animation and the same four-tile range restriction.
- Potato Mine: 25 sun and 20-second recharge; it must arm for 15 seconds before detonating in its 1x1 tile on contact. Devastater and Mashed Destruction self-fuse into larger immediate-contact explosions; their central zones deal more damage than their outer zones.
- Golden Yukon: Sunflower + Potato Mine; detonates immediately on contact in a 1x1 area and creates 50 sun after the explosion.
- Explode-O-Nut: Wall-nut + Potato Mine; does not detonate on contact, but explodes in a 3x3 area when destroyed, dealing 400 prototype damage (buffed from 250 while remaining weaker than Devastater).
- Bambazooka: Peashooter + Potato Mine; a slow-firing bamboo launcher whose impact deals 1x1 splash damage and lightly knocks back all zombies in that tile.
- Potato Mine and all five of these fusions carry the internal `exploder` element tag. This tag does not imply contact detonation: only Potato Mine, Devastater, Mashed Destruction, and Golden Yukon detonate on contact; Explode-O-Nut detonates on death; Bambazooka detonates on projectile impact. Exploder damage deals 1.5x damage against cone/bucket armor while that armor remains, then returns to normal.
- Solar Pea cross-fusion: combine a Peashooter and Sunflower. It fires a normal pea for six shots, then a Solar Pea on the seventh; a Solar Pea projectile creates one 25-sun pickup when it hits a zombie.
- Pea projectiles and eight lane-following zombie variants: Basic, Conehead, Buckethead, Flag, Rally, Brickhead, Imp, and Gargantuar. They bite blocking plants and end the run if they reach the house. Cone, bucket, and brick armor absorb damage before the underlying zombie and visibly degrade before disappearing. Exploder-type damage deals 1.5x damage only to remaining armor; any overflow to the zombie's body stays normal.
- Clickable sun pickups and plant-based sun production. Plant-produced sun drops vertically while keeping its emitter X position; its tile determines the landing row. Solar Pea sun instead lands near the projectile impact on the nearest lawn tile. Pickups despawn after 15 seconds.
- During daytime levels, a 25-sun pickup falls from the sky onto a random tile every 10 seconds. Set the battlefield's `is_night_level` property to disable sky-generated sun in night levels.
- Pause freezes the SceneTree while leaving the battlefield input and HUD responsive; gameplay plants, zombies, projectiles, and sun pickups are pausable.
- Sun Tower produces two 25-sun pickups and one 50-sun pickup, then attracts and automatically collects sun whose landing tiles are within its centered 3x3-cell area. Pickups land first, then fly to the tower.
- Seed packet recharge: Peashooter and Sunflower 5 seconds; Wall-nut and Potato Mine 20 seconds. The HUD shows the remaining recharge time.
- Procedural placeholder drawings; no imported sprites or art packs. Potato Mine plants blink and animate their bodies, rocks, plungers, and (for Mashed Destruction) mash details. Mashed Destruction's red-orange face no longer has the scattered potato-colored spots. Devastater and Mashed Destruction use fused multi-part silhouettes, while Bambazooka is a segmented bamboo stalk with a hollow side cannon that recoils when firing.
- Keyboard shortcuts 1, 2, 3, and 4 toggle seed selection (Potato Mine is 4), Escape deselects the current tool, F2 toggles the debug panel, and R restarts after game over. HUD buttons toggle normal/1.5x speed, pause/resume the game, and select the shovel; the shovel removes one clicked plant without a sun refund, then deselects itself. The debug panel spawns Basic, Conehead, Buckethead, Flag, Rally, Brickhead, Imp, or Gargantuar Zombies immediately in random lanes and has Infinite Sun and No Cooldowns toggles. Turning debug mode off also turns those cheats off.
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
- Flag Zombie: 200 health, no armor, and 28 pixels/second. It pauses for a 1.1-second flag swing every 7–9 seconds, then boosts all zombies in its lane (including itself) to 1.5x movement speed for 5 seconds. Its wooden pole and waving red brain banner are guided by `References/Zombies/FlagZombie.png`.
- Rally Zombie: 260 health, 30 pixels/second, purple-and-gold flag. Swings for 1 second every 5.5–6.5 seconds, then boosts its entire lane to 2x movement speed for 6 seconds. Visual reference: `References/Zombies/RallyZombie.png`.
- Brickhead Zombie: 200 base health plus 2000 brick armor, 20 pixels/second. Its headgear is scaled to 70% around the face and drawn as compact staggered orange-brick courses framing an open eye slit, with a hammer and visible armor damage stages. Visual reference: `References/Zombies/BrickheadZombie.png`.
- Imp: 100 health and 48 pixels/second (twice Basic Zombie speed). Drawn at 62% body size with its head enlarged to 128% relative to that body scale, and its feet aligned to the same ground line. The Gargantuar's carried Imp is also a complete recognizable miniature Imp rather than a floating head/body blob. Visual reference: `References/Zombies/Imp.png`.
- Gargantuar: 4000 health, 12 pixels/second, and a giant wooden telephone-pole hammer. Its custom silhouette has a forward-set head, massive green arms/body, ragged brown vest and harness, purple trousers, and large boots. A recognizable Imp with a large green head, red shirt, blue shorts, legs and shoes rides on its back. Gargantuar pauses for a 0.82-second smash wind-up, then deals exactly 1200 damage to its blocking plant. This one-shots a full-health Wall-nut (1200 HP), but not a Tall-nut (1900 HP) or any other plant with more health than a Wall-nut. After its health crosses 50%, it throws the Imp riding on its back exactly once; the Imp follows an X/Y flight arc and lands in the center of the third column in the same lane. While airborne, it cannot attack and cannot be hit by peas, splash damage, mine explosions or other plant attacks; it becomes interactive only after landing, then continues as a normal Imp. Visual reference: `References/Zombies/Gargantuar.png`.
- Conehead zombie: 200 base health plus 360 cone armor (560 total durability). Cone armor becomes visibly crushed/chipped as armor falls below roughly 66% and 33% remaining.
- Buckethead zombie: 200 base health plus 1100 bucket armor (1300 total durability). Bucket armor gains visible dents, creases, and torn sections as armor falls below roughly 66% and 33% remaining.
- Brickhead zombie: 200 base health plus 2000 brick armor (2200 total durability). Brick armor visibly loses sections and gains cracks as it is damaged.
- Spawn mix: Basic only for the first 60 seconds; from 60–120 seconds: 48% Basic, 30% Conehead, 10% Flag, 12% Imp; from 120–180 seconds: 40% Basic, 24% Conehead, 15% Buckethead, 5% Flag, 3% Rally, 3% Brickhead, 10% Imp; after 180 seconds: 39% Basic, 24% Conehead, 15% Buckethead, 5% Flag, 3% Rally, 3% Brickhead, 10% Imp, and 1% Gargantuar.
- Wall-nut family maximum health placeholders: Wall-nut 1200, Tall-nut 1900, Jugger-nut 2800, Sunflower Seeds 1400, Pea-nut 1550, and Three-nut 2300.
- Potato Mine family maximum health placeholders: Potato Mine 300, Devastater 650, Mashed Destruction 950, Golden Yukon 550, Explode-O-Nut 1200, and Bambazooka 450.
- Explosion damage placeholders: Potato Mine/Golden Yukon 1800; Devastater and Mashed Destruction 1800 in their inner zones and 650 in outer zones; Explode-O-Nut 400 (buffed from 250); Bambazooka 100.
- Repeater and Gatling Pea volley projectiles are spaced farther apart for visibility.
- Pea-nut and Three-nut are shifted slightly upward to keep their full silhouettes within their tile.
- Damaged nut polygons are triangulated before filling, keeping shell color visible around transparent missing sections.
- Conehead and Buckethead headgear is lowered and made taller so it covers the upper part of the zombie face slightly.
- Wall-nut damage states at 50% and 25% health use irregular, transparent notches built into the shell contour. No tile-colored overlay is painted over the nut.
- Starting sun: 150.

The board defaults to 5 lanes by 9 columns and reserves side margins for the house and road. The garden backdrop is drawn procedurally with a coordinated grass palette. Plant and zombie visuals remain temporary placeholders and are expected to receive a dedicated design pass.

## Still open

- Final costs, cooldowns, damage, production rates, and zombie balance.
- Whether Tier 3 plants can fuse into anything else, and the wider fusion recipe table beyond the current curated roster.
- The Sun Tower's final identity and ability.
- The elemental matchup chart and most species' final element assignments. Potato Mine and its fusions are tagged `exploder`, but elemental matchup effects remain unimplemented.
- Waves, any future zombie types beyond the current eight, additional projectile special effects, and win conditions.
- Final balancing of the Wall-nut family health values, Sunflower Seeds damage-to-sun threshold, and nut-shooter damage/range.
