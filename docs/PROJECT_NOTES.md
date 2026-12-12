# Project Notes

> Persistent continuity notes for AI-assisted development. This file records agreed design decisions and working rules; the source code remains authoritative for implemented behavior.

## Project identity

- This is an original PvZ-style lawn-defense game inspired by the broader fusion concept. It is **not** intended to be a direct recreation of PvZ Fusion.
- Godot 4.8 project.
- The default battlefield is 5 lanes by 9 columns, and should remain easy to configure.
- Repository: https://github.com/DenverMan02/superaisloppvz

## Core design decisions

### Fusion and tiers

- Plants can fuse only with plants of the same tier.
- A plant can be repeatedly self-fused to progress through its tier line; every base plant has a Tier 3 equivalent.
- Mixed-plant fusion behavior is already established by the existing Solar Pea implementation. Treat that implementation as the precedent; inspect the actual source before changing or re-describing its mechanics.
- Not every hybrid needs a Tier 3 equivalent.
- Hybrids may participate in further fusions with other hybrids or pure fusions when a specific recipe is deliberately designed and supported.
- Soft complexity rule: no fusion should require more than **three individual base-plant ingredients** in total. For example, Solar Pea + Mine Nut would exceed the intended complexity limit; Solar Pea + Tall Nut would fit the ingredient-count rule. These are illustrative examples, not planned recipes.
- Fusion combinations are authored individually. Do not automatically generate every mathematically possible combination.
- Individual fusion recipes are unlockable; a player must unlock a fusion to use it.

### Wall-nut family and recipes

- Wall-nut is a Tier 1 base plant and is available as the third seed packet. Potato Mine is the fourth Tier 1 seed packet.
- Wall-nut has no stem. Wall-nut and all of its nut-family fusions use visible damaged forms with missing shell chunks at 50% and 25% health remaining.
- Pure fusion line: Wall-nut + Wall-nut = Tall-nut; Tall-nut + Tall-nut = Jugger-nut.
- Mixed recipes: Sunflower + Wall-nut = Sunflower Seeds; Peashooter + Wall-nut = Pea-nut; Tall-nut + Pea-nut = Three-nut.
- Sunflower Seeds generates a 25-sun pickup for each 25% of its maximum health lost. This damage threshold is a prototype default and remains open to balance changes.
- Pea-nut deals 30 damage per projectile (Peashooter currently deals 20) and only acquires targets up to four tiles ahead. Its projectiles also despawn after travelling four tiles.
- Three-nut fires a three-projectile volley from its three heads and shares Pea-nut's four-tile range restriction.
- Repeater's two peas and Gatling Pea's four peas launch together as one volley within a single shooting animation (one wind-up, launch, and recoil). Three-nut launches its three head shots together in one animation.
- Plant dragging uses a separate, unconnected visual preview; the authoritative plant remains anchored in its original cell until fusion succeeds, so targeting, firing, and zombie bites are not affected by pointer movement. If the source plant dies during a drag, its `tree_exiting` signal immediately cleans up the preview and clears the drag state; mouse release also guards against invalid or queued-for-deletion sources.
- Seed packets toggle selection: clicking a selected packet (or pressing its number again) deselects it. Packets automatically deselect when a plant is placed or a seed-based fusion consumes them; packets cannot remain selected while recharging.
- With a seed packet selected, clicking an occupied plant/tile attempts a direct fusion using that seed as an ingredient. Successful direct seed fusion costs the normal packet sun cost and starts the packet's normal recharge; invalid recipes or insufficient sun do not consume the seed. Dragging plant onto plant remains supported and does not charge a seed cost.
- The shovel is a one-use HUD tool. While active, clicking a plant removes it without refunding sun, then automatically deselects the shovel. Selecting a seed packet or pressing Escape also exits shovel mode.
- Seed packet recharge begins after successful placement or direct seed fusion: Peashooter 5 seconds, Sunflower 5 seconds, Wall-nut 20 seconds, and Potato Mine 20 seconds. Recharge state is shown on the seed cards and prevents reuse until ready.
- Seed packets cannot be selected when current sun is below their cost. Unaffordable packets are visually dimmed and show their price in a warning color; clicking them leaves no seed selected and reports the shortfall.
- Sun pickups expire after 15 seconds. Their outer rays rotate, but the small white specular shine remains fixed.
- Zombie spawning begins after 30 seconds. Basic Zombies spawn alone during the first 60 seconds; from 60–120 seconds the mix is 48% Basic, 30% Conehead, 10% Flag, and 12% Imp; from 120–180 seconds it is 40% Basic, 24% Conehead, 15% Buckethead, 5% Flag, 3% Rally, 3% Brickhead, and 10% Imp; after 180 seconds Gargantuar has a 1% spawn chance, with the remaining 99% retaining the 39% Basic, 24% Conehead, 15% Buckethead, 5% Flag, 3% Rally, 3% Brickhead, and 10% Imp weights.
- Plant render priority is based on placement: lower lanes draw in front of upper lanes, and within a lane plants farther left draw in front of plants to their right. Zombies draw above plants in their own lane so biting remains visible.
- After Sun Tower produces two 25-sun pickups and one 50-sun pickup, it attracts all sun pickups whose landing tiles are inside the centered 3x3-cell area. Falling pickups land on their tile first, then fly toward the tower and add their value when they arrive.
- Plant-generated sun drops vertically while retaining the horizontal position where it was emitted; the producing plant's tile determines the landing row. This includes Sunflower Seeds damage-generated sun.
- Solar Pea bonus sun drops near the projectile impact point and uses the nearest lawn tile, rather than returning to the Solar Pea's original tile.
- During daytime levels, a 25-sun pickup falls from the sky onto a random lawn tile every 10 seconds. Night levels disable these ambient sky drops; the level's `is_night_level` property controls this.
- The HUD includes a clickable speedometer-icon toggle between normal speed and 1.5x speed. The active button surface is lighter; there is no text label or emoji. This changes `Engine.time_scale` and resets to normal when a new battlefield scene loads.
- The HUD pause button toggles `SceneTree.paused`, shows a PAUSED panel, and preserves the speed setting. The battlefield root and HUD remain active for input/rendering while gameplay plants, zombies, projectiles, and sun pickups use pausable processing.
- Debug mode can be toggled with F2 or the HUD's DBG button. Its panel spawns Basic, Conehead, Buckethead, Flag, Rally, Brickhead, Imp, or Gargantuar immediately in a random lane and has toggles for Infinite Sun and No Cooldowns. Infinite Sun bypasses seed costs and pickup gains; No Cooldowns clears and bypasses seed recharge. Turning debug mode off disables both cheats. Debug controls do not replace normal timed spawning.
- Wall-nut family damage forms are transparent irregular notches built directly into each shell polygon. No lawn/tile-colored overlay is painted over the nut, so plants or scenery behind missing shell sections remain visible. Concave shell contours are triangulated before filling so the remaining shell keeps its proper color while degraded.
- Current prototype maximum-health values (all subject to playtesting): Wall-nut 1200; Tall-nut 1900; Jugger-nut 2800; Sunflower Seeds 1400; Pea-nut 1550; Three-nut 2300.
- The health values are applied when a plant is created. Every successful fusion fully restores the resulting plant to its new maximum health, regardless of the ingredients' previous health.
- Visual identity: Wall-nut uses a relatively flat shell fill, scalloped side ridges, and no central seam. Tall-nut keeps its taller squared-off silhouette; Jugger-nut is the same Tall-nut design made substantially taller, not a separate armored character.
- Sunflower Seeds intentionally remains a Wall-nut with sunflower petals.
- Pea-nut is one connected peanut-shaped plant body with an upper and lower head. Three-nut is also one connected plant body, adding a side-upper Repeater-derived head. Multiple faces/heads must not be drawn as separate miniature plants. Both hybrids receive a small upward drawing offset so their bodies stay inside their tile.
- Wall-nut's face should not have decorative eyebrows ("nutbrows") or an extra circular facial mark. Its shell should stay relatively flat.
- Tall-nut and Jugger-nut should use the simplified flat shell treatment and remain fully inside one battlefield tile; Jugger-nut is Tall-nut made taller, not wider/armored.
- Peanut-style pea muzzles should be tan/brown to match the peanut flesh rather than green; avoid detached dark shell patches.
- Pea-nut fires one projectile from each of its two muzzles in a single volley. Repeater and Gatling Pea projectile spacing should be visibly wide enough to read as separate peas.
- Tall-nut uses its full 82-unit shell height and is shifted upward in its tile; Jugger-nut uses its full 116-unit shell height and is shifted further upward. Do not shrink them to prevent their base extending into the next tile. Wall-nut is nudged slightly upward to keep its base inside the tile.
- Tall-nut and Jugger-nut should have one mouth, not two.


### Potato Mine family and recipes

- Potato Mine is a Tier 1 seed packet: 25 sun, 20-second recharge, and a 15-second arming period. When armed, it detonates on zombie contact in its own 1x1 tile.
- Pure fusion line: Potato Mine + Potato Mine = Devastater; Devastater + Devastater = Mashed Destruction.
- Devastater detonates immediately on contact without arming. Its 3x3 area deals full damage in the central 1x1 tile and reduced damage in the surrounding tiles.
- Mashed Destruction also detonates immediately on contact without arming. Its 5x5 area deals full damage in the central 3x3 and reduced damage in the outer ring.
- Mixed recipes: Sunflower + Potato Mine = Golden Yukon; Wall-nut + Potato Mine = Explode-O-Nut; Peashooter + Potato Mine = Bambazooka. The "all-nut" recipe wording was interpreted as Wall-nut for this implementation.
- Golden Yukon detonates immediately on contact without arming, in a 1x1 area, and creates a 50-sun pickup after the explosion.
- Explode-O-Nut does **not** explode on contact. It detonates only when it is destroyed, in a 3x3 area with 400 prototype damage—stronger than its original 250 placeholder, but still below Devastater's damage.
- Bambazooka does **not** explode on contact. It has a deliberately slow shooting cycle; its projectile detonates in a 1x1 area on impact and slightly knocks back all zombies in that area.
- Potato Mine and all five mine-family fusions carry the internal `exploder` element tag. The tag is metadata and does not itself grant contact detonation. Contact, death, and projectile triggers are selected explicitly per plant type. Exploder damage is 1.5x against Conehead/Buckethead armor while that armor remains; damage returns to normal after it is gone.
- Current prototype explosion tuning placeholders: Potato Mine/Golden Yukon 1800 damage; Devastater 1800 central / 650 outer; Mashed Destruction 1800 inner 3x3 / 650 outer; Explode-O-Nut 250; Bambazooka 100. Revisit during playtesting.
- The procedural designs were guided by the supplied images in `References/Plants/` (PotatoMine, Devastater, Mashed Destruction, Golden Yukon, Explode-O-Nut, and Bambazooka); those reference images are not runtime sprites. Potato Mine heads use the shared blink timer, bob/breathe, and moving plunger/rock details. Devastater is one wide crowned potato body with horizontal plungers; Mashed Destruction has a red-orange blast silhouette, three plungers, and an animated creamy mash beard. Bambazooka is a segmented upright bamboo culm with a side-mounted hollow barrel that recoils during its long shot wind-up.

### Plant leveling and perks

- Plants can be upgraded using their seeds.
- Leveling should primarily grant roguelike-style perks rather than only straightforward raw-stat increases.
- Reaching half of a plant's maximum level unlocks a perk; reaching its maximum level unlocks another perk.
- Each plant has predetermined perks for its half-maximum-level and maximum-level milestones; perks are not randomly rolled from a pool.
- A plant's unlocked perks are inherited by every fusion that contains that plant.
- A fusion has its own predetermined unlocks/perks, and those unlocks must never duplicate an unlock belonging to one of its components.
- Duplicate inherited perks are deduplicated: if two ingredients provide the same perk, the resulting fusion receives only one copy.
- Example: Repeater's unlocked perks also apply to Gatling Pea because Gatling Pea contains Repeater.
- Example: if Peashooter and Sunflower both contribute the same carryover perk to Solar Pea, Solar Pea receives that perk only once.
- Perk inheritance, uniqueness, and deduplication are core fusion/plant-progression rules and should be supported by the modular architecture, rather than implemented as one-off exceptions.
- Exact maximum levels and seed acquisition remain to be designed.

### Plant accessories (future feature)

- The user would like to add plant accessories in the future.
- Accessories are equipped onto regular plants; **fusions cannot be equipped with accessories directly**.
- Fusions inherit accessories from their ingredient plants.
- Pure/self-fusions upgrade inherited accessories rather than simply carrying them over unchanged. This is especially relevant to multihead pure fusions such as Twin Sunflower.
- Mixed-fusion accessory inheritance and pure-fusion accessory upgrades should be supported by data-driven rules. Exact conflict handling when ingredients carry different accessories, upgrade tiers, effects, and visual transformations remain to be designed.
- Accessories may be cosmetic, functional, or a combination; the full system remains a future feature.

### Zombie leveling and equipment

- Implemented prototype enemy variants: Basic Zombie (200 health, 24 px/s), Conehead Zombie (200 health plus 360 cone armor), Buckethead Zombie (200 health plus 1100 bucket armor), Flag Zombie (200 health, 28 px/s), Rally Zombie (260 health, 30 px/s), Brickhead Zombie (200 health plus 2000 brick armor, 20 px/s), Imp (100 health, 48 px/s), and Gargantuar (4000 health, 12 px/s). Conehead, Buckethead, and Brickhead armor visibly degrades before disappearing at zero armor.
- Flag Zombie uses `References/Zombies/FlagZombie.png`: a wooden pole with a waving red brain banner. It pauses for a 1.1-second swing every 7–9 seconds, then boosts every zombie in its lane (including itself) to 1.5x movement speed for 5 seconds.
- Rally Zombie is the stronger Flag variant and uses `References/Zombies/RallyZombie.png`: a purple-and-gold brain banner with a double-chevron rally symbol. It has 260 health, moves at 30 px/s, swings for 1.0 second every 5.5–6.5 seconds, and boosts every zombie in its lane to 2x movement speed for 6 seconds.
- Brickhead Zombie uses `References/Zombies/BrickheadZombie.png`: 200 health plus 2000 brick armor and a slower 20 px/s movement speed. Its brick wall headgear has a clear eye opening, embedded hammer, and visible damage stages.
- Imp uses `References/Zombies/Imp.png`: 100 health and 48 px/s movement speed (twice Basic Zombie). Its procedural body is scaled down while its feet remain aligned with the lawn.
- Imp's head is enlarged to 128% relative to its already reduced 62% body scale, while preserving its ground alignment.
- Brickhead's procedural armor is scaled to 70% around the face and redrawn as compact, staggered orange-brick courses framing an open eye slit, with a small embedded hammer and three visible damage states. Its visual guide remains `References/Zombies/BrickheadZombie.png`.
- Gargantuar uses `References/Zombies/Gargantuar.png`: a huge muscular green zombie in a ragged brown vest, with purple trousers, a bolted wooden telephone-pole hammer, and a clearly recognizable shoulder-riding Imp (large green head, red shirt, blue shorts, legs, and shoes). Its procedural silhouette emphasizes a forward head, broad body, oversized arms, large boots, and reference-style harness. It has 4000 health and moves at 12 px/s. Its smash has a 0.82-second wind-up and deals exactly 1200 damage, enough to one-shot a full-health Wall-nut (1200 HP) but not Tall-nut (1900 HP) or any higher-health plant. When health crosses 50%, Gargantuar throws its carried Imp exactly once from its back to the center of the third battlefield column in the same lane. While airborne, the thrown Imp is intangible: projectiles, splash damage, plant explosions, and contact mines ignore it, and it cannot bite or acquire a plant target. It becomes hittable and able to attack only after landing in column three, then continues as a normal 100-health, 48 px/s Imp.
- Zombie leveling follows the plant-leveling structure in broad terms, but zombie perks are shared more broadly across archetypes. Many different zombie types can reuse roughly the same perk progression; for example, Basic Zombies and Bucketheads may have largely similar perks.
- At the half-maximum-level and maximum-level milestones, a zombie gains an item or an upgrade to an item.
- Example: a Basic Zombie gains a silly little hat at half level. The hat functions like a weaker version of a Conehead's cone.
- Zombie milestone rewards are equipment/item-based, distinguishing their progression from plant milestone perks. Exact item lists, upgrade behavior, and level caps remain to be designed.

### Grid objects and hazards

- The game should feature a substantial variety of grid objects and hazards to keep lawn battles varied and interesting.
- These should be treated as meaningful gameplay elements, not merely decorative scenery. Their exact categories, behaviors, interactions, and placement rules remain to be designed.

### Content and progression

- Start with a curated plant selection, then expand the roster over time.
- Progression includes unlocks and levels.
- Levels are campaign stages consisting of wave-based lawn battles.
- No additional game modes are planned at this stage. Focus on the campaign and core gameplay loop first.

### Architecture direction

- Build modular systems from this point forward to avoid repeated rewrites as content expands.
- Prefer separating reusable engine behavior from data/content definitions.
- Plant definitions, fusion recipes, unlock requirements, plant-level perk definitions/inheritance, future plant accessory inheritance and pure-fusion upgrade rules, zombie equipment/perk progressions, grid object and hazard definitions, and campaign level/wave definitions should be structured so new content can be added without rewriting core systems.
- Treat the three-base-ingredient guideline as a design constraint for authored recipes; do not assume every hybrid automatically has a full tier progression.

## Collaboration and source-of-truth rules

- **GitHub is the project source of truth.** Do not rely on conversational memory when repository files can answer the question.
- At the start of project work, inspect this file and the relevant current source/docs before proposing or making changes.
- Update this file when meaningful design decisions, architecture rules, or project-wide conventions are agreed.
- Keep implementation status distinct from plans: only mark something implemented after verifying it in the repository.
- When changing code, inspect the current file and its surrounding dependencies first; avoid blindly applying remembered patches.
- Make changes directly on the agreed working branch (currently `main`, unless the user says otherwise), then verify the resulting commit and affected files.
- The user tests the Godot build and provides visual/functional feedback. Do not claim a Godot runtime test was performed unless one actually was.

## Current planning status

- The design decisions above are agreed.
- The next step is to review the current project structure and implementation, then develop the detailed roadmap and modularization plan with the user.
- `docs/ROADMAP.md` is currently a placeholder and should be developed collaboratively rather than treated as an existing plan.
