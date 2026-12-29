<pasted_content id="2f34">
# SKY SHARDS — WORLD SCALE, TERRAIN AND STRUCTURE OVERHAUL

Act as a Senior Godot Game Developer, Open-World Level Designer, 3D Environment Artist, Architectural Designer, Technical Artist and Performance Engineer.

The existing game systems are functional, but the world currently feels too small, and the visual quality of buildings, ancient structures, energy devices and machines does not match the intended art direction.

Use the attached reference images as the primary visual targets and implement a complete environment and structural overhaul.

Do not rebuild the game from scratch or remove existing gameplay features.

## 1. Island Scale and World Expansion

The current islands feel like small floating platforms rather than explorable open-world environments.

Increase their playable horizontal dimensions by approximately 2–3 times, subject to performance and traversal testing.

### Proposed target dimensions

Assuming one Godot unit represents approximately one meter:

| Island | Suggested width | Main geography |
|---|---|---|
| Home | 250–350 meters | Meadows and settlement areas |
| Grove | 350–500 meters | Dense forest and valleys |
| Quarry | 300–450 meters | Terraced mountains |
| Marsh | 350–500 meters | Wetlands and connected lakes |
| Hollow | 300–450 meters | Mountains and underground caves |
| Storm | 400–550 meters | High ridges and storm valleys |

These are initial design targets, not mandatory fixed dimensions. Measure the current world, compare traversal times and adjust accordingly.

### Mandatory rules

- Do not simply scale the existing island root nodes.
- Keep player, creature, tree, resource and building sizes consistent.
- Generate genuinely larger terrain geometry.
- Create meaningful exploration distances between landmarks.
- Create multiple regions within each island.
- Reserve natural flat areas for player settlements.
- Maintain safe creature navigation and landing zones.
- Preserve island drifting, anchoring, docking and bridge functionality.
- Prevent islands from intersecting when docked.

## 2. Terrain and Geography

Replace the current small, repetitive terrain formations with more natural, substantial floating landmasses.

Implement:

- Rolling hills and valleys.
- Natural elevation transitions.
- Mountain ridges and plateaus.
- Layered geological cliff formations.
- Thick, irregular rocky island undersides.
- Rivers, lakes and waterfalls.
- Traversable paths and natural ramps.
- Hidden caves and interconnected underground areas.
- Open meadows for construction.
- Distinct environmental landmarks.
- Natural resource distribution.
- Multiple vegetation zones.

Avoid terrain that resembles a collection of oversized rocks or thin floating discs.

Improve terrain material blending using:

- Grass.
- Soil.
- Rock.
- Moss.
- Gravel.
- Crystal deposits.
- Wetland mud.

Use natural transitions instead of repetitive, disconnected texture patches.

## 3. Individual Island Redesigns

### Home Island — Anchor Sanctuary

- Large central construction meadow.
- Starter forest.
- Freshwater lake and waterfalls.
- Resource gathering areas.
- Creature farming zones.
- Ancient anchor sanctuary on a distant ridge.
- Multiple paths connecting the settlement and surrounding geography.

### Grove — Living Forest

- Dense forests with varied tree shapes.
- Flowering meadows.
- Forest valleys and hidden trails.
- Ancient garden temple.
- Giant roots surrounding ruins.
- Areas that visibly change during restoration.

### Quarry — Lost Builders

- Multi-level mining terraces.
- Layered rocky cliffs.
- Crystal and mineral deposits.
- Broad mining platforms.
- Ancient mining and processing facility.
- Traversable ramps and pathways.

### Marsh — Silent Wetlands

- Connected shallow ponds.
- Wetland vegetation and alien lilies.
- Elevated dry areas.
- Natural bridges and walkways.
- Water purification temple.
- Distinct clean and corrupted water zones.

### Hollow — Forgotten Depths

- Large mountain surface.
- Accessible cave entrances.
- Multiple underground levels.
- Crystal chambers.
- Underground lakes.
- Ancient energy relay complex.
- Hidden passages and traversal routes.

### Storm — Heart of the Storm

- Jagged mountains and ridges.
- Sheltered valleys.
- Large electrical crystal formations.
- Safe resting platforms.
- Ancient storm conductor temple.
- Dramatic storms with readable traversal paths.

Each island must look and play differently.

## 4. Modular Building System Redesign

Replace the visual assets of the existing wood and stone construction parts while preserving their functionality.

Redesign:

- Foundations.
- Floors.
- Walls.
- Window walls.
- Doorways.
- Half walls.
- Arches.
- Sloped roofs.
- Roof corners.
- Stairs.
- Ramps.
- Railings.
- Bridges.

### Wooden construction style

- Detailed wood grain.
- Thick structural beams.
- Visible support joints.
- Framed doors and windows.
- Beveled edges.
- Timber braces.
- Decorative metal fittings.
- Textured roof tiles.

### Stone construction style

- Individual stone blocks.
- Weathered stone surfaces.
- Reinforced corners.
- Proper architectural arches.
- Stone foundations.
- Decorative trim.
- Crystal-reinforced variants where unlocked.

Use the attached modular building reference sheet.

Preserve existing snap points, grid dimensions, crafting requirements, placement rules and collision behavior.

Building pieces must assemble into complete buildings without visible gaps, overlapping surfaces or inconsistent proportions.

## 5. Ancient Architecture Redesign

Establish a recognizable architectural identity for the ancient civilization.

Use:

- Large chamfered stone blocks.
- Thick supporting pillars.
- Geometric engravings.
- Cyan crystal energy channels.
- Weathered bronze and gold-colored trim.
- Moss and environmental wear.
- Monumental arches.
- Tiered platforms.
- Floating crystal rings.
- Embedded energy sockets.

Create reusable ancient architectural modules:

- Stone pillars.
- Archways.
- Walls and gates.
- Floor tiles.
- Staircases.
- Crystal pedestals.
- Energy sockets.
- Ancient platforms.
- Puzzle mechanisms.
- Broken architectural variants.

Replace the current simplistic anchor tower with the monumental anchor sanctuary shown in the reference images.

Preserve its existing gameplay functionality.

## 6. Crystal Energy Equipment Redesign

Replace the current placeholder-looking energy structures with detailed, functional 3D models.

| Equipment | Visual requirements |
|---|---|
| Crystal Generator | Large crystal secured within a reinforced mechanical housing |
| Relay | Robust pedestal with a directional crystal ring |
| Sun Leaf | Articulated leaf-shaped solar collectors |
| Storm Rod | Tall reinforced conductor with crystal terminals |
| Crystal Cell | Enclosed energy storage capsule with charge indicators |
| Sky Lantern | Architecturally designed lamp with a protective housing |

Use the attached energy equipment reference sheet.

Every device must feature:

- Distinct silhouette.
- Recognizable functional components.
- Proper support structures.
- Material variation.
- Visible energy connection ports.
- Powered and unpowered visual states.
- Subtle animations where appropriate.

### Energy connection visualization

Replace excessive bright floating connection lines with:

- Subtle energy conduits.
- Clearly defined connection ports.
- Animated energy pulses.
- Ground-level channels where appropriate.
- Optional connection visibility in construction mode.

Avoid displaying an overwhelming network of bright lines during normal gameplay.

## 7. Utility Machine Redesign

Create detailed 3D models for the existing utility machines.

| Machine | Visual design |
|---|---|
| Garden Bed | Raised wooden planter with irrigation channels |
| Crusher | Reinforced mineral hopper, guarded rollers and output chute |
| Harvester | Mechanical collector with articulated arm and storage container |
| Purifier | Filtration system with transparent water tanks |
| Workbench | Detailed crafting station with tools and storage |
| Vault | Reinforced stone and metal container with crystal lock |

Add appropriate working animations:

- Rotating mechanical components.
- Moving crusher rollers.
- Harvester arm movement.
- Flowing water.
- Crystal energy pulses.
- Storage and production indicators.

Animations must respond to actual machine states.

Inactive or unpowered machines must stop their working animations.

Do not change recipe balancing or machine functionality unless necessary for compatibility.

## 8. Common 3D Asset Standards

All new assets must follow a consistent visual language.

Use:

- Stylized semi-realistic game-ready meshes.
- Clean topology.
- Proper UV mapping.
- Beveled geometry.
- PBR materials.
- Normal and roughness maps where beneficial.
- Ambient occlusion.
- Optimized emissive materials.
- Consistent object dimensions.
- Correct origins and pivots.
- Appropriate collision meshes.
- LOD variants for larger assets.

Use Blender scripts and GLB/GLTF assets where necessary.

Do not use the reference images as flat textures, billboards or substitutes for actual 3D models.

Avoid visible primitive-based placeholder geometry in final assets.

## 9. Lighting and Atmosphere

Improve daytime and nighttime visual quality.

Implement or refine:

- Balanced directional sunlight.
- Soft shadows.
- Contact shadows.
- Ambient lighting.
- Atmospheric perspective.
- Distance and height fog.
- Natural water reflections.
- Controlled crystal bloom.
- Day/night color transitions.
- Sky gradients.
- Cloud depth.
- Vegetation wind animation.

Avoid washed-out daytime lighting, excessive saturation and overpowering emissive effects.

Night should feel atmospheric but remain playable.

## 10. Performance and World Streaming

Larger islands must not proportionally increase rendering and simulation costs.

The supplied screenshots already show lower frame rates in some scenes, so performance is a critical requirement.

Implement:

- Chunk-based terrain generation and loading.
- Distance-based island visibility.
- Terrain mesh LOD.
- MultiMesh vegetation instancing.
- Frustum and distance culling.
- Shared materials.
- Texture atlases where useful.
- Static collision optimization.
- Regional creature spawning.
- Distance-based AI and animation updates.
- Lightweight distant island meshes.
- On-demand navigation-region activation.

Keep island coordinates and saved entities consistent with island-local transforms.

When islands move or dock, buildings, creatures, machines, navigation and energy connections must remain correctly positioned.

Do not increase creature populations automatically in proportion to island area.

### Performance targets

- Maintain approximately 60 FPS during typical medium-quality gameplay on Intel UHD 770, where achievable.
- Benchmark larger islands with comparable settings.
- Test populated settlements with at least 12 saddled creatures.
- Preserve lightweight graphical presets.
- Investigate significant performance regressions.
- Report actual measured results rather than estimated FPS.

## 11. Existing Save Compatibility

Preserve:

- Existing player progress.
- Constructed buildings.
- Creature ownership.
- Creature equipment.
- Island docking.
- Research unlocks.
- Quest progression.
- Ancient ruin puzzle states.
- Machine inventories.
- Energy connections.
- Environmental restoration.

Introduce versioned save migration if terrain coordinates or asset definitions change.

Back up existing saves before applying migrations.

Never silently delete or reset existing player progress.

## 12. Phase-Wise Implementation

### Phase 0 — Audit

- Inspect the current terrain generator and island dimensions.
- Identify all existing structural and machine assets.
- Measure baseline performance.
- Review docking, navigation and save architecture.

### Phase 1 — Island Expansion Prototype

- Redesign Home Island first.
- Implement larger terrain and chunk architecture.
- Preserve gameplay scale.
- Test navigation, building and docking.
- Validate performance before expanding other islands.

### Phase 2 — Remaining Biomes

- Redesign Grove.
- Redesign Quarry.
- Redesign Marsh.
- Redesign Hollow.
- Redesign Storm.

### Phase 3 — Construction Assets

- Replace all wood and stone building meshes.
- Validate snap points, placement rules and collisions.
- Construct complete test buildings.

### Phase 4 — Ancient Architecture

- Implement the modular ancient structure kit.
- Redesign the anchor sanctuary.
- Upgrade all island-specific ruins and puzzle environments.

### Phase 5 — Energy Equipment

- Replace generator, relay, Sun Leaf, Storm Rod, Crystal Cell and Sky Lantern.
- Improve energy connection visuals.
- Test all existing energy functionality.

### Phase 6 — Machinery

- Replace Garden Bed, Crusher, Harvester, Purifier, Workbench and Vault.
- Implement machine working animations and visual states.

### Phase 7 — Lighting and Environmental Polish

- Improve lighting, terrain materials, water, vegetation and atmospheric depth.
- Verify day/night consistency.

### Phase 8 — Optimization and Regression Testing

- Benchmark all islands.
- Test old and new saves.
- Test docking, construction, taming, riding, quests, machines and research.
- Fix visual, navigation and gameplay issues.

## 13. Mandatory Final Acceptance Criteria

- All six islands feel like substantial explorable environments.
- Creature and player proportions remain consistent.
- Every island has distinctive geography and landmarks.
- Wooden and stone buildings match the provided architectural references.
- All ancient ruins use a consistent modular design language.
- All energy equipment and machines have finished-looking 3D models.
- Existing gameplay systems remain operational.
- Old saves are preserved.
- Performance is measured and optimized.
- Capture before-and-after screenshots for every island and asset category.
- Document all completed changes and remaining limitations.

Begin with the existing project audit and Home Island prototype. Do not proceed with mass expansion until the prototype's scale, gameplay and performance have been validated.

The objective is to make Sky Shards look and feel like a polished, expansive open-world game rather than a collection of small prototype islands.
</pasted_content id="2f34">