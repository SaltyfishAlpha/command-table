# Command Table

A visionOS tabletop sandbox for line-of-sight analysis and fire planning. The terrain sits on a table in your room; you decide where an observer stands, see at once what that position reveals and what stays hidden, and for each target choose between a low and a high arc over the terrain with scarce rounds.

It is a small decision tool rather than a game to win: every choice trades limited observer moves and limited rounds for information, and the table shows the consequence of each choice straight away — fog lifts where the observer can see, an arc that clips a ridge is reported blocked, and the scenario ends when the plan has worked or the rounds are gone.

| Question on the table | What answers it |
|---|---|
| Where should the observer stand? | The viewshed, baked into the terrain texture: full colour where the observer can see, grey fog elsewhere. |
| Can this target be engaged, and how? | The firing solution: up to two arcs, low and high, solved for the target. With no solution the order is refused and nothing is spent; an arc that meets terrain first is fired and reported blocked. |
| What did that cost, and what is left? | Turn, rounds and observer moves on the panel, updated only once the shell has landed. |

Every scenario is generated from a seed and fully reproducible, so a plan can be replayed and compared step by step.

![Autoplay on seed 42: the observer repositions, three rounds land, all targets hit](assets/demo.gif)

Full recording (35 s, `-autoplay` on seed 42): [assets/demo.mp4](assets/demo.mp4)

| Start: fog everywhere the observer (cyan) cannot see | Round in flight: arc trail, inputs locked | Plan complete: all targets hit ("Victory") |
|---|---|---|
| ![Start](assets/screenshot-start.png) | ![Round in flight](assets/screenshot-shell-in-flight.png) | ![Plan complete](assets/screenshot-victory.png) |

## Architecture

Two layers. 

**CommandCore** is a pure Swift package with no UI framework: terrain, line of sight, ballistics, the game rules, and the data the App draws. It is deterministic (a seed fully decides a game) and tested on its own. 

**App** is a thin visionOS layer that turns events and state into entities, and taps into actions.

```mermaid
flowchart LR
    subgraph core["CommandCore — pure Swift, deterministic, 226 tests"]
        direction TB
        S["Scenario.generate(seed:)"] --> R["Rules.apply(action, state)"]
        R --> E["new GameState + [Event]"]
        E --> P["ShotReport · ArcPolyline<br/>TerrainMesh · terrainColors"]
    end
    subgraph app["App — visionOS, no game logic"]
        direction TB
        M["GameModel<br/>state / shownState"] --> T["TableScene<br/>entities, shell animation"]
        C["ControlPanel"] --> M
    end
    C -- "tap / button → Action" --> R
    P -- "meshes, textures, polylines" --> T
    E --> M
```

| Layer | Where | What it owns |
|---|---|---|
| core | `Sources/CommandCore` | terrain generation, viewshed, ballistics and firing solutions, `Rules`, `Autoplay`, presentation data (`TerrainMesh`, `terrainColors`, `ArcPolyline`, `ShotReport`) |
| CLI | `Sources/commandcli` | ASCII map, single shots, `--autoplay`; a second front end that proves core needs no App |
| App | `App/CommandTableApp` | `GameModel` (the only game state), `TableScene` (RealityKit entities), `ControlPanel`, `Bridge/` (core arrays → RealityKit resources) |

Coordinates are right-handed with y+ up. Core works in map world coordinates (metres), the same space as `HeightMap.surfacePoint`; the App uses them directly as the table root's local coordinates and only scales (0.003) and turns the root.

## Running

Core tests and the CLI (macOS, or Windows/Linux with a Swift toolchain):

```sh
swift test
swift run commandcli --autoplay            # seed 42: won in 4 turns, digest 0x8fbba87e75ce1821
swift run commandcli --autoplay --seed 4
swift run commandcli --help
```

The App (macOS with Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen)):

```sh
cd App
xcodegen generate                          # writes CommandTable.xcodeproj from project.yml
xcodebuild -project CommandTable.xcodeproj -scheme CommandTable \
  -destination "generic/platform=visionOS Simulator" -derivedDataPath build build
```

Or open `App/CommandTable.xcodeproj` in Xcode and run on the Apple Vision Pro simulator. In the app, press **Open Table**, tap the terrain to move the observer, tap a red target to select it, then **Fire Low** or **Fire High**.

Autoplay in the App: the launch argument `-autoplay` opens the table and plays the whole game step by step, waiting for each shell to land, and asserts that every step matches core's replay.

```sh
xcrun simctl install booted App/build/Build/Products/Debug-xrsimulator/CommandTable.app
xcrun simctl launch --console-pty booted com.alia.CommandTable -autoplay
# … autoplay done, digest fab7d7d1e6039432
```

`--console-pty` matters: with `--stdout=<file>` the output is fully buffered and only appears when the app exits. The App's digest differs from the CLI's because the App gives the observer 6 moves instead of the standard 3.

## Technical notes

- **Terrain.** fBm over value noise: each octave interpolates hashed lattice values with a smoothstep, and the octaves are summed with `persistence` and `lacunarity`, then normalised to `0…maxHeight`. Lattice values come from hashing `(seed, ix, iz, octave)` through SplitMix64, with no RNG stream, so a cell's height does not depend on the order in which cells are generated.
- **Height interpolation.** Each cell is split along its (0,0)–(1,1) diagonal into two triangles, and `height(at:z:)` interpolates barycentrically inside the triangle containing the point. That is exactly the surface `TerrainMesh` renders (same diagonal), so what you see, what blocks a shell and what blocks a line of sight are one surface.
- **Ray vs terrain.** `firstHit` clips the ray to the map, then cuts it at every grid line in i, in j and on the diagonal i − j = k. Inside each piece the terrain is one plane, so the height gap along the ray is linear and the crossing is found exactly by interpolating between two samples: no step size, no missed thin ridges.
- **Viewshed.** One ray per cell, from the observer's eye (`eyeHeight` above ground) to a point `targetHeight` above that cell.
- **Ballistics.** Classic RK4 on `a(v) = (0, −g, 0) − k·(v − wind)` (linear drag, 0 by default, so the default arc is an exact parabola) with `dt = 0.02 s`. Impact is the first trajectory segment the ray test hits, with its time interpolated within the segment.
- **Firing solution.** The launch direction is a slope `s` (rise per metre of run) at fixed muzzle speed. The height of the shell over the target, as a function of `s`, rises to a peak and falls; golden-section search finds the peak `s*`, and if even that falls short the target is out of range. Otherwise bisection on each side of `s*` gives the low and the high arc, each kept only if it lands within 1 mm of the target height. `Rules` then checks the arc against the terrain: it is clear only if its first impact is within `hitRadius` of the target.
- **Determinism.** Everything runs in `Double` with a fixed step and no wall clock or system RNG. `GameState.digest()` hashes the state in a fixed field order through SplitMix64 (sets by count, then sorted elements, never `hashValue`), which is what the golden digests in the tests and in this README compare.

## Environment

| | Version |
|---|---|
| Xcode | 27.2 (27B52) |
| Swift (macOS) | 6.4.2 |
| Swift (Windows, core and CLI only) | 6.4.3 |
| visionOS deployment target | 27.0 |
| visionOS simulator runtime | 27.2 |
| macOS | 26.7.3 |
| XcodeGen | 2.48.0 |
| swift-tools-version | 6.0 |
