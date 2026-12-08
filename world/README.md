# Procedural World Engine

Phase 8 builds `Fractured Lands` from a deterministic abstract graph before any
physics nodes are created. `WorldGraphGenerator` owns its own
`RandomNumberGenerator`; combat, enemy and critical-hit random calls therefore
cannot change the generated layout.

The current generator version is `1`. Reproducibility is guaranteed only for
the same Godot build, generator version, configuration and module resources.
Changing selection order, RNG call order, module weights, placement rules or
floating-point behavior can intentionally change a seed's result. Save both the
seed and generator/config version when persistence is added.

## Runtime layers

- `WorldConfig`, `BiomeData`, `WorldModuleData`, and `TraversalProfile` contain data.
- `WorldGraphGenerator` creates and validates nodes and edges with bounded attempts.
- `WorldModuleBuilder` creates reusable graybox meshes and simple box collisions.
- `WorldSpawnRegistry` exposes authored/generated enemy surfaces.
- `WorldNavigationService` supplies cached module routes for ground enemies.
- `WorldGenerator` owns lifecycle, fall recovery, cleanup and debug visualization.

The module graph is deliberately ready for future chunk ownership, but this
phase keeps all 30 modules resident because streaming has no measured benefit
at the current 300 x 300 metre target.

Phase 8.1 extends every graph edge with direction, endpoints, length, height
difference, minimum width, capability, and cost. Ground enemies filter cached
routes through their immutable `EnemyData` traversal limits. Local forward
ground probes remain active every physics frame so a cached global route can
never authorize blindly walking over an unprotected edge.

## Traversal assumptions

The profile mirrors the current controller: walk 7 m/s, sprint 11 m/s, jump
impulse 9 m/s, gravity 22 m/s², one double jump, a 28 m/s dash for 0.22 s, and
14 m/s wallrun for up to 1.8 s. Mandatory graph edges are continuous 3.5 m-wide
bridges with no upgrade requirement. Orange optional/parkour geometry is only a
conservative estimate and must be play-tested; the automated graph test does
not prove that a human can execute a jump, dash or wallrun.

## Headless tests

Run the graph suite with the installed Godot 4.7 console executable:

`godot --headless --path . --script res://development/world_generation_test.gd`

Run the integrated lifecycle suite with:

`godot --headless --path . res://development/run_engine_test.tscn`

Manual checks: traverse inclined bridges at every height delta, exercise ruin
wallruns from both camera directions, test parkour shortcuts without upgrades,
watch ground enemies cross bridges/ramps, verify SpringArm collision, fall twice
in quick succession, switch instant-death fall mode, and regenerate repeatedly
from the F3 debug overlay.

The reproducible `development/traversal_test.tscn` contains 0.4/0.8/1.3 metre
vault obstacles, 1.5/2.0/2.5 metre mantle ledges, opposing wallrun walls,
stairs, a ramp, gap platforms, a bridge, and a live Flyer.

## Phase 8.2 enemy pursuit

Enemy routing now uses a cached, capability-filtered Dijkstra search. Traversal
costs deliberately penalise jumps, drops and narrow margins, so a longer bridge
route wins over a shorter unreliable gap. Alternate graph loops are routing
edges; only actual optional-area gates remain optional.

Ground enemies monitor movement and target progress in one-second windows. A
stalled enemy temporarily avoids its current edge, requests a fresh route, and
tries a bounded fan of safe local detours. Dynamic jump searches sample seven
directions and three distances, then validate landing width, slope, height,
fall distance, clearance and a six-segment ballistic arc. Once launched, the
horizontal jump vector is locked until landing.

`Sky Stalker` is the melee dive flyer. `Wisp` is a ranged orbit flyer using
slow ray-swept energy projectiles. Projectiles are globally capped, expire, hit
world geometry, use `HealthComponent`, and are cleared with run state.

## Phase 8.3 ramp transitions

Ramp connections now begin and end at the actual module boundaries instead of
the module centres. Their visible and collision boxes use the exact endpoint
distance; the former extra two metres could push the inclined collision above
the upper platform and create a small blocking lip. Both endpoints are buried
four centimetres into their platform surfaces so the join remains continuous.

Ground enemies configure `floor_max_angle` and `floor_snap_length` from their
own traversal profile and keep constant speed on slopes. Edge probes remain
active. A small ledge uses a collision-checked step-up only when the upper ray
is clear and the landing normal, rise and profile limit are valid. Other
enemies trigger a local side-step instead of a jump, preventing narrow-ramp
queues from becoming permanent locks.

Run the focused physical regression with:

`godot --headless --path . res://development/ramp_traversal_test.tscn`

It covers uphill and downhill traversal for Grunt, Runner, Brute and Jumper,
long/shallow and short/steep ramps, pursuit after knockback, and ten enemies
sharing one ramp.
